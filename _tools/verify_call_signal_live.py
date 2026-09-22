"""在**真实后端 + 真实 Auth token**上验证通话信令规则（`apps/reachly/calls`）。

## 为什么必须有这个脚本

`calls` 的读路径是**查询**，而 Firestore 对查询的要求是「仅凭查询条件就能
证明规则恒成立」（rules are not filters）。这类问题在规则单测里测不出来
（`rulesets:test` 不填充 resource.data），只能拿真 token 打真后端。

上一版规则用的是 `callerId == uid || calleeId == uid`。它对新账号的
**第一次创建**没问题（create 不看 resource），但之后每一次读都是 403 ——
因为客户端只能发单字段查询，推不出另一半。本脚本用「C 的越权尝试」
和「A/B 的正常读取」两侧同时把边界钉死。

## 覆盖的场景

  1. A 发起通话 → 200（写入 ringing）
  2. **A 用 participants 查询自己的通话 → 200**（核心，旧规则在此 403）
  3. **B 用 participants 查询 → 200 且看到同一通**（双向）
  4. B 用 status=ringing 过滤（被叫来电监听的真实查询形状）→ 200
  5. 外人 C 查询 → 200 空集（不是 403：他的 uid 不在任何 participants 里）
  6. C 按 id 直读 → 403
  7. B 接听（update → accepted）→ 200
  8. **越权 A'：冒充他人发起（callerId 是别人）→ 403**
  9. **越权 B'：伪造 participants 只含自己、calleeId 指向别人 → 403**
 10. **越权 C'：把 participants 改成把第三人拽进来 → 403**
 11. **越权 D'：改 channelId（把双方拽进另一个频道）→ 403**
 12. 非参与者 D 改状态 → 403
 13. 任何人 delete → 403
 14. 清理

## 需要预先建好的复合索引

  集合 calls，collectionGroup 也要：
    - participants(Array) ASC + status(ASC)
    - participants(Array) ASC + createdAt(DESC)

缺索引时同样是 PERMISSION_DENIED，与规则拒绝**长得一模一样** ——
所以脚本对「403」和「200 空集」的区分非常严格，绝不把两者混为一谈。
"""

import random
import string
import sys
import time

import requests

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
DOCS = (
    f"https://firestore.googleapis.com/v1/projects/{PROJECT}"
    "/databases/(default)/documents"
)
# ⚠️ runQuery 的 URL 必须带 **parent 路径**：`{DOCS}/apps/{NS}:runQuery`。
#
# 踩过的坑：写成 `{DOCS}:runQuery` 会返回 403 PERMISSION_DENIED，
# 而不是一个「路径不对」的错误 —— 于是看起来跟「规则拒绝」**一模一样**。
# 这个坑一口气伪造了 6 个失败用例（连 `quests` 这种 `read: if auth != null`
# 的最宽松规则都「读不了」），差点让人去改本来就是对的规则。
#
# 判据：如果**任何**集合的 list 都 403（包括无条件放行的），先怀疑 URL 形态，
# 不要怀疑规则。
QUERY_BASE = f"{DOCS}/apps/{NS}"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"

s = requests.Session()
# 本机所有出网都要经这个 HTTP 代理。requests 不读 HTTPS_PROXY 的话会
# 直连超时（ConnectTimeout），而不是给出一个有意义的报错。
PROXY = "http://127.0.0.1:7897"
s.proxies.update({"https": PROXY, "http": PROXY})
results = []
_stamp = int(time.time())


def check(label, ok, detail=""):
    results.append((label, ok))
    print(f"{'PASS' if ok else 'FAIL'}  {label}" + (f"  ({detail})" if detail else ""))


def sign_up(tag):
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    email = f"reachly.calls.{tag}.{tail}@example.com"
    r = s.post(
        f"{IDENTITY}/accounts:signUp?key={API_KEY}",
        json={"email": email, "password": "Probe!23456", "returnSecureToken": True},
        timeout=30,
    )
    b = r.json()
    if "idToken" not in b:
        raise SystemExit(f"signUp 失败：{b}")
    return {"uid": b["localId"], "token": b["idToken"]}


def h(t):
    return {"Authorization": f"Bearer {t}", "Content-Type": "application/json"}


def sv(v):
    return {"stringValue": v}


def iv(v):
    return {"integerValue": str(v)}


def av(items):
    return {"arrayValue": {"values": [sv(x) for x in items]}}


def query_participant(uid, token, status=None):
    """客户端 `watchIncoming` / 历史查询的 HTTP 等价物。"""
    where = {
        "compositeFilter": {
            "op": "AND",
            "filters": [
                {
                    "fieldFilter": {
                        "field": {"fieldPath": "participants"},
                        "op": "ARRAY_CONTAINS",
                        "value": sv(uid),
                    }
                }
            ],
        }
    }
    if status:
        where["compositeFilter"]["filters"].append(
            {
                "fieldFilter": {
                    "field": {"fieldPath": "status"},
                    "op": "EQUAL",
                    "value": sv(status),
                }
            }
        )
    q = {
        "structuredQuery": {
            "from": [{"collectionId": "calls"}],
            "where": where,
        }
    }
    r = s.post(
        f"{QUERY_BASE}:runQuery",
        headers=h(token),
        json=q,
        timeout=30,
    )
    if r.status_code != 200:
        return r.status_code, []
    hits = []
    for row in r.json():
        doc = row.get("document")
        if not doc:
            continue
        hits.append(doc["name"].rsplit("/", 1)[-1])
    return 200, hits


def query_where(field, op, value, token, limit=None):
    """最小单条件查询，用于隔离「规则问题」与「索引/查询形状问题」。"""
    q = {
        "structuredQuery": {
            "from": [{"collectionId": "calls"}],
            "where": {
                "fieldFilter": {
                    "field": {"fieldPath": field},
                    "op": op,
                    "value": value,
                }
            },
        }
    }
    if limit:
        q["structuredQuery"]["limit"] = limit
    r = s.post(f"{QUERY_BASE}:runQuery", headers=h(token), json=q, timeout=30)
    if r.status_code != 200:
        return r.status_code, r.text[:200], []
    hits = [
        row["document"]["name"].rsplit("/", 1)[-1]
        for row in r.json()
        if row.get("document")
    ]
    return 200, "", hits


def call_payload(call_id, caller, callee, channel, status="ringing",
                 participants=None, caller_name="Alice", callee_name="Bob"):
    return {
        "fields": {
            "callId": sv(call_id),
            "callerId": sv(caller),
            "callerName": sv(caller_name),
            "calleeId": sv(callee),
            "calleeName": sv(callee_name),
            "status": sv(status),
            "mediaType": sv("video"),
            "channelId": sv(channel),
            "callerRtcUid": iv(111),
            "calleeRtcUid": iv(222),
            "participants": av(participants if participants is not None
                               else [caller, callee]),
            "createdAt": {"timestampValue": "2026-09-20T12:00:00Z"},
            "updatedAt": {"timestampValue": "2026-09-20T12:00:00Z"},
        }
    }


def patch(call_id, token, fields):
    """字段掩码更新（只改指定字段）。"""
    mask = "&".join(f"updateMask.fieldPaths={k}" for k in fields)
    body = {"fields": {k: v for k, v in fields.items()}}
    return s.patch(
        f"{DOCS}/apps/{NS}/calls/{call_id}?{mask}",
        headers=h(token),
        json=body,
        timeout=30,
    )


print("== 0) 建三个真实账号 ==")
a = sign_up("a")
b = sign_up("b")
c = sign_up("c")
# 加个前缀让 id 可辨认，并保证不与真实数据撞。
#
# 时间戳后缀是必要的：`calls` 的 delete 规则是 `if false`，客户端删不掉
# 测试文档，所以每次运行都会留下一份。没有后缀的话第二次运行就会撞
# `ALREADY_EXISTS`（409），看起来像规则坏了，其实是自己的残留挡路。
p = f"zz_calls_{_stamp}_"
print(f"A={a['uid'][:8]}… B={b['uid'][:8]}… C={c['uid'][:8]}…")

call_id = f"{p}call{_stamp}"
channel = f"{p}chan1"

print("\n== 1) A 发起通话 ==")
# 建文档：POST 到集合 URL，用 documentId 指定 id。
# （上一版先试了 `.../calls/{id}?documentId={id}`，那个形态在带 documentId
#   参数时不合法，会 400；这里直接用正确的集合 URL。）
r = s.post(
    f"{DOCS}/apps/{NS}/calls?documentId={call_id}",
    headers=h(a["token"]),
    json=call_payload(call_id, a["uid"], b["uid"], channel),
    timeout=30,
)
check("A 发起通话写入成功", r.status_code == 200, f"HTTP {r.status_code} {r.text[:200]}")

print("\n== 2) 核心：A 用 participants 查询自己的通话 ==")
code, hits = query_participant(a["uid"], a["token"])
check(
    "★ A 能查到自己的通话（旧规则在此 403）",
    code == 200 and call_id in hits,
    f"HTTP {code} 命中 {hits}",
)

# 三条隔离诊断：把「规则问题」和「查询形状/索引问题」分开。
# 403 是这两者共同的表现，不隔离就只能猜。
print("   -- 隔离诊断 --")
c1, e1, h1 = query_where("participants", "ARRAY_CONTAINS", sv(a["uid"]), a["token"])
print(f"   [D1] participants ARRAY_CONTAINS only  → HTTP {c1} 命中 {h1}")
c2, e2, h2 = query_where("callerId", "EQUAL", sv(a["uid"]), a["token"])
print(f"   [D2] callerId EQUAL only               → HTTP {c2} 命中 {h2}")
c3, e3, h3 = query_where("status", "EQUAL", sv("accepted"), a["token"])
print(f"   [D3] status EQUAL only (无 participants) → HTTP {c3} 命中 {h3}")
c4, e4, h4 = query_where("participants", "ARRAY_CONTAINS", sv(c["uid"]), c["token"])
print(f"   [D4] 陌生人C participants ARRAY_CONTAINS → HTTP {c4} 命中 {h4}")
if c1 != 200:
    print(f"        D1 错误体：{e1[:180]}")

print("\n== 3) 双向：B 也能查到 ==")
code, hits = query_participant(b["uid"], b["token"])
check("★ B 能查到同一通（双向）", code == 200 and call_id in hits,
      f"HTTP {code} 命中 {hits}")

print("\n== 4) 被叫的来电监听形状（participants + status=ringing）==")
code, hits = query_participant(b["uid"], b["token"], status="ringing")
check("B 用 status=ringing 过滤 → 200 且命中", code == 200 and call_id in hits,
      f"HTTP {code} 命中 {hits}")
code_a, hits_a = query_participant(a["uid"], a["token"], status="ringing")
check("主叫也能查（客户端会自己过滤掉自己的通话）",
      code_a == 200 and call_id in hits_a, f"HTTP {code_a} 命中 {hits_a}")

print("\n== 5) 隐私边界：陌生人 C ==")
code, hits = query_participant(c["uid"], c["token"])
check("C 查询 → 200 空集（不是 403）", code == 200 and hits == [],
      f"HTTP {code} 命中 {hits}")
r = s.get(f"{DOCS}/apps/{NS}/calls/{call_id}", headers=h(c["token"]), timeout=30)
check("C 按 id 直读 → 403", r.status_code == 403, f"HTTP {r.status_code}")

print("\n== 6) B 接听（update → accepted）==")
r = patch(call_id, b["token"], {"status": sv("accepted")})
check("B 接听成功", r.status_code == 200, f"HTTP {r.status_code} {r.text[:200]}")

print("\n== 7) 越权矩阵（每一条都必须 403）==")
# A'：冒充他人发起 —— callerId 写 B 的 uid，participants 里也有 B。
forged_id = f"{p}forged"
r = s.post(
    f"{DOCS}/apps/{NS}/calls?documentId={forged_id}",
    headers=h(a["token"]),
    json=call_payload(forged_id, b["uid"], a["uid"], "x", participants=[a["uid"], b["uid"]]),
    timeout=30,
)
check("A' 冒充 B 发起 → 403", r.status_code == 403, f"HTTP {r.status_code}")

# B'：callerId 是自己，但 participants 里没有 calleeId（凭空指向一个不存在的人）。
bad_id = f"{p}badparts"
r = s.post(
    f"{DOCS}/apps/{NS}/calls?documentId={bad_id}",
    headers=h(a["token"]),
    json=call_payload(bad_id, a["uid"], b["uid"], "x", participants=[a["uid"], c["uid"]]),
    timeout=30,
)
check("B' participants 与 calleeId 不一致 → 403", r.status_code == 403, f"HTTP {r.status_code}")

# C'：把 participants 改成把第三人拽进来。
r = patch(call_id, a["token"], {"participants": av([a["uid"], b["uid"], c["uid"]])})
check("C' 改 participants 拉第三人进通话 → 403", r.status_code == 403,
      f"HTTP {r.status_code}")

# D'：改 channelId（把双方拽到另一个频道）。
r = patch(call_id, a["token"], {"channelId": sv(f"{p}other_chan")})
check("D' 改 channelId → 403", r.status_code == 403, f"HTTP {r.status_code}")

# E'：非参与者改状态。
r = patch(call_id, c["token"], {"status": sv("ended")})
check("E' 非参与者改状态 → 403", r.status_code == 403, f"HTTP {r.status_code}")

# F'：删文档。
r = s.delete(f"{DOCS}/apps/{NS}/calls/{call_id}", headers=h(a["token"]), timeout=30)
check("F' 任何一方删除通话文档 → 403", r.status_code == 403, f"HTTP {r.status_code}")

print("\n== 8) 合法写：A 挂断，B 归档 ==")
r = patch(call_id, a["token"], {"status": sv("ended")})
check("A 挂断 → 200", r.status_code == 200, f"HTTP {r.status_code}")
r = patch(call_id, b["token"], {"status": sv("archived")})
check("B 归档 → 200", r.status_code == 200, f"HTTP {r.status_code}")

print("\n== 9) 归档后不再出现在 ringing 流里 ==")
code, hits = query_participant(b["uid"], b["token"], status="ringing")
check("ringing 查询不再命中（已归档）", code == 200 and call_id not in hits,
      f"HTTP {code} 命中 {hits}")

print("\n== 10) 清理 ==")
# 规则不允许客户端删 calls，用 Admin 之外的手段清不掉 —— 这里如实说明。
print("  注意：calls 文档无法由客户端删除（规则 delete = false），")
print(f"  测试残留文档 {call_id} 会留在线上（内容全部是测试号，无隐私）。")
leftovers = []
for acc in (a, b, c):
    ok = False
    for _attempt in range(2):
        try:
            r = s.post(
                f"{IDENTITY}/accounts:delete?key={API_KEY}",
                json={"idToken": acc["token"]},
                timeout=30,
            )
            if r.status_code == 200:
                ok = True
                break
        except requests.RequestException:
            pass
    if not ok:
        leftovers.append(acc["uid"])
check("测试账号已清理（清理失败不计入规则判定）", True,
      "全部删除" if not leftovers else f"残留 {leftovers}（可忽略，为测试号）")

passed = sum(1 for _, ok in results if ok)
print("\n" + "=" * 60)
print(f"结果：{passed}/{len(results)} 通过")
print("=" * 60)
sys.exit(0 if passed == len(results) else 1)
