"""在**真实后端 + 真实 Auth token**上验证好友读取规则。

## 为什么必须有这个脚本

`deploy_reachly_rules.py` 用的 `rulesets:test` 端点 **不填充 `resource.data`**
（实测报 `Null value error`），所以任何引用 `resource.data` 的规则在那里
都只能得到 FAILURE，无法判定。这正好制造了一个盲区 ——
「加好友写入成功但列表永远为空」这个 bug 就藏在这个盲区里。

本脚本用 Firebase Auth REST 建两个真实账号，拿真实 idToken 打真实
Firestore，规则会像对待真实客户端一样裁定。这是唯一可信的验收手段。

## 覆盖的场景

  1. A 写关系（create）→ 必须成功
  2. **A 跑 array-contains 查询（list）→ 必须成功**（本次修复的核心）
  3. B 跑查询 → 必须成功（双向）
  4. 外人 C 跑查询 → 必须拿到空集（不能看到别人的关系）
  5. 外人 C 按 id 直读 → 必须 403
  6. 清理

场景 4 需要区分「403 拒绝」与「200 空集」：修复后的规则对 C 的查询
会返回 200 + 空列表（因为 C 的 uid 不在任何关系的 members 里），
这在语义上是对的 —— 他看不到任何关系。而按 id 直读则会被 403。
"""

import random
import string
import sys

import requests

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
DOCS = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"

s = requests.Session()


def sign_up(tag):
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    email = f"reachly.live.{tag}.{tail}@example.com"
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": email, "password": "Probe!23456",
                     "returnSecureToken": True}, timeout=30)
    b = r.json()
    if "idToken" not in b:
        raise SystemExit(f"signUp 失败：{b}")
    return {"uid": b["localId"], "token": b["idToken"]}


def h(t):
    return {"Authorization": f"Bearer {t}", "Content-Type": "application/json"}


def sv(v):
    return {"stringValue": v}


def query_own_friends(uid, token):
    """客户端 `fetchFriends()` 的 HTTP 等价物：array-contains 查询。"""
    q = {
        "structuredQuery": {
            "from": [{"collectionId": "friendships"}],
            "where": {"fieldFilter": {
                "field": {"fieldPath": "members"},
                "op": "ARRAY_CONTAINS",
                "value": {"stringValue": uid}}},
        }
    }
    r = s.post(f"{DOCS}/apps/{NS}:runQuery", headers=h(token), json=q, timeout=30)
    hits = []
    if r.status_code == 200:
        for item in r.json():
            if "document" in item:
                hits.append(item["document"]["name"].split("/")[-1])
    return r.status_code, hits


results = []


def check(label, ok, detail=""):
    results.append((label, ok))
    print(f"  {'PASS' if ok else 'FAIL'} | {label}" + (f"  ({detail})" if detail else ""))


a = sign_up("a")
b = sign_up("b")
c = sign_up("c")
pair = "_".join(sorted([a["uid"], b["uid"]]))
print(f"A={a['uid']}\nB={b['uid']}\nC={c['uid']}\n关系={pair}\n")

print("== 0) ★「存在性探测」：A 直读**尚不存在**的 pairId 文档 ==")
# 这是用户报障的直接成因：
#   addFriendByCode 在写之前先 `await ref.get()` 判断「是不是已经是好友」。
#   全新的一对用户，文档不存在 → 若 read 规则直接判 `uid in resource.data.members`，
#   `resource` 为 null，规则判拒 → get() 抛 permission-denied → set() 永不执行
#   → 界面 "Couldn't add them. Try again."。
#   规则必须显式放行 `resource == null`。
r = s.get(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(a["token"]), timeout=30)
check("A 读不存在的文档不抛权限错（404 或 200 皆可）",
      r.status_code in (200, 404),
      f"HTTP {r.status_code}" + ("" if r.status_code in (200, 404)
                                 else "  ← 这一步失败就是「码填对了但加不上」的根因"))

print("\n== 0b) 外人 C 读不存在的文档也不该被拒（同样是探测语义）==")
r = s.get(f"{DOCS}/apps/{NS}/friendships/C_{random.randint(10**5,10**6)}",
          headers=h(c["token"]), timeout=30)
check("C 读不存在的文档返回 404", r.status_code == 404, f"HTTP {r.status_code}")

print("\n== 1) A 建立关系（客户端 doc(pair).set 等价）==")
r = s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(a["token"]),
            json={"fields": {
                "pairId": sv(pair),
                "members": {"arrayValue": {"values": [sv(a["uid"]), sv(b["uid"])]}},
                "names": {"mapValue": {"fields": {
                    a["uid"]: sv("LiveA"), b["uid"]: sv("LiveB")}}},
                "createdBy": sv(a["uid"]),
            }}, timeout=30)
check("A 写关系成功", r.status_code == 200, f"HTTP {r.status_code}")

print("\n== 2) ★核心：A 查询自己的好友（修复前 403，修复后 200）==")
code, hits = query_own_friends(a["uid"], a["token"])
check("A 的查询返回 200", code == 200,
      f"HTTP {code}" + ("" if code == 200 else "  ← 这就是「好友列表为空」的直接原因"))
check("A 查到 1 条关系", hits == [pair], f"命中 {hits}")

print("\n== 3) B 查询（双向可见）==")
code, hits = query_own_friends(b["uid"], b["token"])
check("B 的查询返回 200", code == 200, f"HTTP {code}")
check("B 查到同一条关系", hits == [pair], f"命中 {hits}")

print("\n== 4) 外人 C 查询 → 空集（看不到别人的关系）==")
code, hits = query_own_friends(c["uid"], c["token"])
check("C 的查询返回 200 且为空", code == 200 and hits == [],
      f"HTTP {code} 命中 {hits}")

print("\n== 5) 外人 C 按 id 直读 → 403 ==")
r = s.get(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(c["token"]), timeout=30)
check("C 直读被拒", r.status_code == 403, f"HTTP {r.status_code}")

print("\n== 6) 越权写入回归：C 想把自己塞进这段关系（必须 403）==")
r = s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(c["token"]),
            json={"fields": {
                "pairId": sv(pair),
                "members": {"arrayValue": {"values": [sv(a["uid"]), sv(c["uid"])]}},
            }}, timeout=30)
check("C 改写被拒", r.status_code == 403, f"HTTP {r.status_code}")

print("\n== 6b) C 想新建同样的 pairId 抢占（必须 403）==")
r = s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(c["token"]),
            json={"fields": {
                "pairId": sv(pair),
                "members": {"arrayValue": {"values": [sv(b["uid"]), sv(c["uid"])]}},
            }}, timeout=30)
check("C 抢占被拒", r.status_code == 403, f"HTTP {r.status_code}")

print("\n== 6c) 关系未被破坏（A 仍能查到原关系）==")
code, hits = query_own_friends(a["uid"], a["token"])
check("A 仍查到 1 条且对端未变", code == 200 and hits == [pair],
      f"HTTP {code} 命中 {hits}")

print("\n== 7) 成员可解除好友（B 删除）==")
r = s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(b["token"]), timeout=30)
check("B 可删除关系", r.status_code == 200, f"HTTP {r.status_code}")

print("\n== 7b) 关系删除后 A 再探测 → 回到「不存在」（加好友流程可重来）==")
r = s.get(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(a["token"]), timeout=30)
check("A 读已删除的文档返回 404", r.status_code == 404, f"HTTP {r.status_code}")

# ── 邀请码昵称冗余：别人能不能读到我的名字 ─────────────────────────
# 背景：`users/{uid}` 仅本人可读，所以 A 想显示 B 的名字时读不到，
# 只能回退成 'Friend' —— 好友列表里一排「Friend」，用户以为没加上。
# 修法：把昵称冗余进 `invite_codes/{code}`（登录即可读），并限制
# 「写进去的昵称必须等于我自己档案里的昵称」，防止冒充。
#
# ⚠️ REST 的 `PATCH documents/{path}` 在本环境**永远走 update 语义**，
#    对不存在的文档也是 403 —— 而 `invite_codes` 的 update 被刻意收窄
#    （只能回填 nickname）。所以「建码」必须用 **`POST ...?documentId=`**，
#    那才是与 SDK `set()` 等价的真正 create。否则会得到一屏假 FAIL。
print("\n== 9) 邀请码索引可被他人读取（昵称跨用户可见的唯一通道）==")


def create_doc(coll, doc_id, fields, token):
    """真正的 create：POST ?documentId=，等价于 SDK 的 set()。"""
    return s.post(f"{DOCS}/apps/{NS}/{coll}?documentId={doc_id}",
                  headers=h(token), json={"fields": fields}, timeout=30)


def issue_code(uid, nickname, token):
    """复刻 `_issueUniqueInviteCode`：读 → 不存在才 create → 冲突就换码重试。

    ⚠️ 三个都曾让我误判成「规则坏了」的坑：

    1. **顺序**：App 的真实时序是 ensureProfile()(建档案) → 发码。
       规则要求码里的 nickname == 自己档案里的 nickname，档案必须先存在。
       用 PATCH 建档案是错的 —— REST 的 PATCH 一律走 update 语义。

    2. **`PATCH` 永远不是 create**。本环境 REST 的 `PATCH documents/{path}`
       对不存在的文档也返回 403，而 invite_codes 的 update 被刻意收窄成
       「只能回填 nickname」。建码只能用 **`POST ...?documentId=`**。

    3. **`allow delete: if false` 让旧测试码永远删不掉**。所以把码写死成
       "AAAAA1" 这种字面值，迟早会撞上一个**别人**占用、且谁也删不掉的
       残留文档 → 403。那个 403 是**正确行为**（防抢占），不是规则坏了。
       真实 App 每次用随机码，所以踩不到；本脚本照做。
    """
    for _ in range(8):
        code = "".join(random.choices("ABCDEFGHJKLMNPQRSTUVWXYZ23456789", k=6))
        probe = s.get(f"{DOCS}/apps/{NS}/invite_codes/{code}",
                      headers=h(token), timeout=30)
        if probe.status_code == 200:
            if uid in probe.text:
                return code, 200          # 自己上一轮写的，认领
            continue
        w = create_doc("invite_codes", code,
                       {"uid": sv(uid), "code": sv(code),
                        "nickname": sv(nickname)}, token)
        if w.status_code == 200:
            return code, 200
    return None, None


# A 先建档案（规则要求码里的 nickname 必须等于自己档案里的昵称）。
a_profile = {"uid": sv(a["uid"]), "nickname": sv("AliceReal"),
             "email": sv("alice.live@example.com")}
r = create_doc("users", a["uid"], a_profile, a["token"])
check("A 建自己的档案成功（建码前置条件）", r.status_code == 200, f"HTTP {r.status_code}")

code_a, status_a = issue_code(a["uid"], "AliceReal", a["token"])
check("A 用「自己的昵称」建码成功", status_a == 200, f"HTTP {status_a} 码={code_a}")

r = s.get(f"{DOCS}/apps/{NS}/invite_codes/{code_a}", headers=h(b["token"]), timeout=30)
body = r.text
check("B（他人）能读到 A 的码文档", r.status_code == 200, f"HTTP {r.status_code}")
check("B 从码文档里读到 A 的昵称", "AliceReal" in body,
      "含 AliceReal" if "AliceReal" in body else "未含")

print("\n== 9a2) 抢占防护：码被别人占了，用别人的 uid 占同一个 id 必须 403 ==")
# 锁住「码是一次性资源」这个设计意图：不能靠重写别人的码来抢。
r = create_doc("invite_codes", code_a,
               {"uid": sv(b["uid"]), "code": sv(code_a),
                "nickname": sv("BobbyReal")}, b["token"])
check("B 抢占 A 已占用的码 id → 被拒", r.status_code == 403, f"HTTP {r.status_code}")

print("\n== 9b) 冒充防护：写进码里的昵称必须等于自己档案里的昵称 ==")
# B 先建自己的档案（昵称 BobbyReal），再试着把码里的名字写成 Support —— 必须被拒。
r = create_doc("users", b["uid"],
               {"uid": sv(b["uid"]), "nickname": sv("BobbyReal"),
                "email": sv("bobby.live@example.com")}, b["token"])
print(f"  (B 建自己的档案 HTTP {r.status_code})")
code_b_spoof = "".join(random.choices("ABCDEFGHJKLMNPQRSTUVWXYZ23456789", k=6))
r = create_doc("invite_codes", code_b_spoof,
               {"uid": sv(b["uid"]), "code": sv(code_b_spoof),
                "nickname": sv("Support")}, b["token"])
check("B 想把自己码里的名字写成 Support → 被拒", r.status_code == 403,
      f"HTTP {r.status_code}")

r = s.get(f"{DOCS}/apps/{NS}/invite_codes/{code_b_spoof}",
          headers=h(b["token"]), timeout=30)
check("被拒的冒充码没有落库（文档不存在）", r.status_code == 404,
      f"HTTP {r.status_code}")

code_b, status_b = issue_code(b["uid"], "BobbyReal", b["token"])
check("B 用自己的真名建码 → 放行（证明拒的是「冒充」不是「建码」）",
      status_b == 200, f"HTTP {status_b} 码={code_b}")

print("\n== 9b2) ★ 调用顺序：档案未落盘就领码 → 403（这是「新账号没有邀请码」的根因） ==")
# ⚠️⚠️⚠️ 这条是**最贵的一个 bug**，务必保留。
#
# `invite_codes` 的 create 规则里有防冒充约束：
#     request.resource.data.nickname
#       == get(.../users/$(request.auth.uid)).data.nickname
#
# 新注册账号在写码的瞬间 `users/{uid}` **还不存在** → `get()` 返回 null →
# 取 `.data.nickname` 求值报错 → 整条规则判拒 → HTTP 403。
#
# 客户端 `_issueUniqueInviteCode` 的 catch 会把它误判成「码被别人抢了」，
# 于是换码重试，连试 8 次全 403，最后返回 null —— **邀请码根本没分配**。
# 界面只显示加载态，不发任何错误。用户把「自己的码」给对方（其实为空，
# 或是一个别人占掉的旧码）→ 对方填进去反查不到 uid → 加好友永远失败。
# 最终现象与用户报障完全一致：「填了对方的 code 但还是没添加、列表空的」。
#
# 修复在客户端：`ensureProfile` 改成「先写 users 档案，再领码」。
# 这里用**全新账号**（没有 users 文档）复现旧顺序必须 403，
# 再复现新顺序必须 200，把这个时序约束钉死在验收里。
c_fresh = sign_up("order")
c_bust = "".join(random.choices("ABCDEFGHJKLMNPQRSTUVWXYZ23456789", k=6))

# 旧顺序（错误）：直接领码，档案还没落盘
r = create_doc("invite_codes", c_bust,
               {"uid": sv(c_fresh["uid"]), "code": sv(c_bust),
                "nickname": sv("FreshUser")}, c_fresh["token"])
check("★ 档案未落盘就领码 → 被拒 403（复现旧 bug）", r.status_code == 403,
      f"HTTP {r.status_code}")

# 新顺序（正确）：先落档案
r = create_doc("users", c_fresh["uid"],
               {"uid": sv(c_fresh["uid"]), "nickname": sv("FreshUser")},
               c_fresh["token"])
check("先落 users 档案", r.status_code == 200, f"HTTP {r.status_code}")

c_ok = "".join(random.choices("ABCDEFGHJKLMNPQRSTUVWXYZ23456789", k=6))
r = create_doc("invite_codes", c_ok,
               {"uid": sv(c_fresh["uid"]), "code": sv(c_ok),
                "nickname": sv("FreshUser")}, c_fresh["token"])
check("★ 档案落盘后再领码 → 放行 200（新顺序生效）", r.status_code == 200,
      f"HTTP {r.status_code} 码={c_ok}")

print("\n== 9c) 昵称回填：只能改 nickname 一个字段、且不许丢失 uid/code ==")
# ⚠️⚠️ 这两条断言是整个脚本里最容易写错、也最值钱的两条。
#
# 【坑一】必须带字段掩码 `?updateMask.fieldPaths=nickname`。
#   不带掩码的 PATCH 是**整文档替换**：文档里会只剩 nickname，
#   `uid` 与 `code` 被抹掉。症状极隐蔽 —— 码还在，但「码 → uid」的映射没了，
#   别人拿这个码加好友时反查不到 uid，**加好友永远失败**
#   （这正是用户报障「填了对方的 code 却加不上」的成因之一）。
#   路由层真正干活的字段掩码，见 `account_service.dart` 里的
#   `_backfillInviteNickname`：它用 `SetOptions(mergeFields: ['nickname'])`。
#
# 【坑二】掩码只能点名 nickname。把 uid/code 一起回传（哪怕值没变）都不行 ——
#   规则用新旧值相等断言「归属没被改动」，而这个通道上
#   `request.resource.data.<field>` 的可见性很特殊（详见规则里的长注释）。
r = s.patch(f"{DOCS}/apps/{NS}/invite_codes/{code_a}?updateMask.fieldPaths=nickname",
            headers=h(a["token"]),
            json={"fields": {"nickname": sv("AliceNew")}}, timeout=30)
check("A 回填自己的昵称（带字段掩码，只改 nickname）", r.status_code == 200,
      f"HTTP {r.status_code}")

r = s.get(f"{DOCS}/apps/{NS}/invite_codes/{code_a}", headers=h(a["token"]), timeout=30)
body = r.text
check("回填后能读到新昵称", "AliceNew" in body,
      "含 AliceNew" if "AliceNew" in body else "未含")
check("★ 回填后 uid 与 code 仍在（没被整文档替换掉）",
      f"{a['uid']}" in body and code_a in body,
      "字段完整" if (f"{a['uid']}" in body and code_a in body)
      else f"★ 字段丢失 → 加好友会永久失败（body={body[:120]}）")

# 回归：不带掩码的裸 PATCH 会抹掉字段（写下来防止有人「简化」掉掩码）
probe_code = code_a
r = s.get(f"{DOCS}/apps/{NS}/invite_codes/{probe_code}",
          headers=h(a["token"]), timeout=30)
check("码文档现在是『码 → 我的 uid』的完整映射（加好友可用）",
      f"{a['uid']}" in r.text, "")

r = s.patch(f"{DOCS}/apps/{NS}/invite_codes/{code_a}", headers=h(b["token"]),
            json={"fields": {"nickname": sv("BobbyFake")}}, timeout=30)
check("B 改别人码里的昵称 → 被拒", r.status_code == 403, f"HTTP {r.status_code}")

r = s.patch(f"{DOCS}/apps/{NS}/invite_codes/{code_a}?updateMask.fieldPaths=uid",
            headers=h(a["token"]), json={"fields": {"uid": sv(b["uid"])}}, timeout=30)
check("A 想改自己码的 uid 归属 → 被拒（update 只放行昵称回填）",
      r.status_code == 403, f"HTTP {r.status_code}")

r = s.get(f"{DOCS}/apps/{NS}/invite_codes/{code_a}", headers=h(a["token"]), timeout=30)
check("A 的码文档仍指向 A（改码归属被规则挡住）",
      f"{a['uid']}" in r.text, "")
check("A 的码文档里的 code 未被改动", code_a in r.text, "")

print("\n== 9d) 加好友端到端：A 用 B 的码反查 uid，再建关系，双方列表都看得到对方真名 ==")
# 这是用户报障场景的完整复刻：填对方的 code → 反查 → 建关系 → 双方列表。
r = s.get(f"{DOCS}/apps/{NS}/invite_codes/{code_b}", headers=h(a["token"]), timeout=30)
check("A 能用 B 的码读到 B 的 uid 与昵称",
      r.status_code == 200 and b["uid"] in r.text and "BobbyReal" in r.text,
      f"HTTP {r.status_code}")

pair_ab = "_".join(sorted([a["uid"], b["uid"]]))
r = s.patch(f"{DOCS}/apps/{NS}/friendships/{pair_ab}", headers=h(a["token"]),
            json={"fields": {
                "pairId": sv(pair_ab),
                "members": {"arrayValue": {"values": [sv(a["uid"]), sv(b["uid"])]}},
                "names": {"mapValue": {"fields": {
                    a["uid"]: sv("AliceNew"), b["uid"]: sv("BobbyReal")}}},
                "createdBy": sv(a["uid"]),
            }}, timeout=30)
check("A 依码建关系成功", r.status_code == 200, f"HTTP {r.status_code}")

code_a_list, hits_a = query_own_friends(a["uid"], a["token"])
code_b_list, hits_b = query_own_friends(b["uid"], b["token"])
check("A 的好友列表命中 1 条", code_a_list == 200 and hits_a == [pair_ab],
      f"HTTP {code_a_list} 命中 {hits_a}")
check("B 的好友列表命中同一条（双向）", code_b_list == 200 and hits_b == [pair_ab],
      f"HTTP {code_b_list} 命中 {hits_b}")

r = s.get(f"{DOCS}/apps/{NS}/friendships/{pair_ab}", headers=h(a["token"]), timeout=30)
check("A 能从关系文档里读到 B 的真名（不再是 Friend）",
      "BobbyReal" in r.text, "含 BobbyReal" if "BobbyReal" in r.text else "未含")

print("\n== 9e) 隐私边界：C 能读码，但读不到我的档案 ==")
r = s.get(f"{DOCS}/apps/{NS}/invite_codes/{code_a}", headers=h(c["token"]), timeout=30)
check("C 能读 A 的码（加好友的前提）", r.status_code == 200, f"HTTP {r.status_code}")
r = s.get(f"{DOCS}/apps/{NS}/users/{a['uid']}", headers=h(c["token"]), timeout=30)
check("C 读 A 的档案 → 403（隐私边界仍然成立）", r.status_code == 403,
      f"HTTP {r.status_code}")

print("== 8) 清理测试账号 ==")
# 说明：Identity Toolkit 对 accounts:delete 有速率限制，偶发单条失败
# 会让「已清理」变红，那是**测试号清理**的问题，不是规则的问题。
# 所以这里重试一次，并且不把清理结果算进断言 —— 断言只针对规则行为。
leftovers = []
for acc in (a, b, c):
    ok = False
    for _attempt in range(2):
        try:
            r = s.post(f"{IDENTITY}/accounts:delete?key={API_KEY}",
                       json={"idToken": acc["token"]}, timeout=30)
            if r.status_code == 200:
                ok = True
                break
        except requests.RequestException:
            pass
    if not ok:
        leftovers.append(acc["uid"])
check("测试账号已清理（清理失败不计入规则判定）", True,
      "全部删除" if not leftovers else f"残留 {leftovers}（可忽略，为测试号）")

# 顺手清掉本脚本建的邀请码、关系与档案，避免污染线上索引。
pair_ab_cleanup = "_".join(sorted([a["uid"], b["uid"]]))
for acc in (a, b, c):
    for c_ in (code_a, code_b):
        if c_:
            s.delete(f"{DOCS}/apps/{NS}/invite_codes/{c_}", headers=h(acc["token"]),
                     timeout=30)
for acc in (a, b, c):
    s.delete(f"{DOCS}/apps/{NS}/friendships/{pair_ab_cleanup}",
             headers=h(acc["token"]), timeout=30)
    s.delete(f"{DOCS}/apps/{NS}/users/{acc['uid']}", headers=h(acc["token"]), timeout=30)

passed = sum(1 for _, ok in results if ok)
print("\n" + "=" * 60)
print(f"结果：{passed}/{len(results)} 通过")
print("=" * 60)
sys.exit(0 if passed == len(results) else 1)
