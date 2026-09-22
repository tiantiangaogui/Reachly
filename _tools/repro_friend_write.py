"""用**真实 Auth 身份 + 线上规则**复现「加好友写不进去」。

为什么要这个脚本：
  `verify_friend_flow.py` 走 Admin SDK，**绕过规则** —— 它证明了数据模型
  正确，但对「客户端到底能不能写」一无所知。用户报的正是后者。

做法：
  用 Firebase Auth REST 的 `signUp` 拿两个真实账号（@example.com，
  用完即删），再用它们的 idToken 直接 PATCH `friendships/{pairId}`，
  即客户端 SDK 的 `doc(pairId).set(...)` 在 HTTP 层的等价物。
  规则会像对真实客户端一样裁定。

同时对比两种 payload：
  A) 带 `'//'` 注释键 + createdAt/updatedAt 的**完整 payload**（当前实现）
  B) 去掉 `'//'` 的 payload
这样能直接看出是哪个字段被规则拒了。
"""

import json
import random
import string

import requests

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"

s = requests.Session()


def rand_email(tag: str) -> str:
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    return f"reachly.probe.{tag}.{tail}@example.com"


def sign_up(email: str) -> dict:
    r = s.post(
        f"{IDENTITY}/accounts:signUp?key={API_KEY}",
        json={"email": email, "password": "Probe!23456", "returnSecureToken": True},
        timeout=30,
    )
    body = r.json()
    if "idToken" not in body:
        raise SystemExit(f"signUp 失败：{body}")
    return {"uid": body["localId"], "token": body["idToken"], "email": email}


def delete_account(token: str) -> None:
    s.post(
        f"{IDENTITY}/accounts:delete?key={API_KEY}",
        json={"idToken": token},
        timeout=30,
    )


def fs_headers(token: str) -> dict:
    return {"Authorization": f"Bearer {token}", "Content-Type": "application/json"}


def patch(pair_id: str, payload: dict, token: str) -> tuple[int, str]:
    """模拟客户端 `doc(pairId).set(payload)`（无 updateMask = 整体替换）。"""
    r = s.patch(
        f"{BASE}/apps/{NS}/friendships/{pair_id}",
        headers=fs_headers(token),
        json={"fields": payload},
        timeout=30,
    )
    return r.status_code, r.text


def sv(v):
    return {"stringValue": v}


def av(vs):
    return {"arrayValue": {"values": [sv(v) for v in vs]}}

def mv(d):
    return {"mapValue": {"fields": {k: sv(v) for k, v in d.items()}}}


def del_doc(pair_id: str, token: str) -> None:
    s.delete(f"{BASE}/apps/{NS}/friendships/{pair_id}",
             headers=fs_headers(token), timeout=30)


results = []


def check(label, ok, detail=""):
    results.append((label, ok))
    print(f"  {'PASS' if ok else 'FAIL'} | {label}" + (f"  ({detail})" if detail else ""))


print("== 准备：建两个真实账号（走 Auth REST，拿到可用的 idToken）==")
a = sign_up(rand_email("a"))
b = sign_up(rand_email("b"))
print(f"  A uid={a['uid']}\n  B uid={b['uid']}")

pair = "_".join(sorted([a["uid"], b["uid"]]))

# 先各写一个 users 档案 + 邀请码索引，让流程与真实一致
for who, acc, name in (("A", a, "ProbeAlice"), ("B", b, "ProbeBob")):
    s.patch(f"{BASE}/apps/{NS}/users/{acc['uid']}", headers=fs_headers(acc["token"]),
            json={"fields": {"uid": sv(acc["uid"]), "nickname": sv(name)}}, timeout=30)

print("\n== 1) 完整 payload（含 '//' 注释键），A 写入 ==")
full = {
    "pairId": sv(pair),
    "members": av([a["uid"], b["uid"]]),
    "//": sv("uidA_uidB，排序后拼接，两端一致"),
    "names": mv({a["uid"]: "ProbeAlice", b["uid"]: "ProbeBob"}),
    "createdBy": sv(a["uid"]),
}
code, text = patch(pair, full, a["token"])
ok = code == 200
check("A 写 friendships 成功", ok, f"HTTP {code}" + ("" if ok else f"  {text[:220]}"))
if not ok:
    # 规则拒绝时 REST 返回 403 PERMISSION_DENIED
    print(f"     └─ 原始响应：{text[:400]}")

print("\n== 2) 去掉 '//' 注释键 ==")
del_doc(pair, a["token"])
no_comment = {k: v for k, v in full.items() if k != "//"}
code2, text2 = patch(pair, no_comment, a["token"])
ok2 = code2 == 200
check("去掉 '//' 后能写入", ok2, f"HTTP {code2}" + ("" if ok2 else f"  {text2[:220]}"))

print("\n== 3) 对端 B 也能读到这条关系（array-contains 语义）==")
# 用 B 的 token 直接读文档（规则：pairId 的一方即可读）
r = s.get(f"{BASE}/apps/{NS}/friendships/{pair}", headers=fs_headers(b["token"]), timeout=30)
check("B 读得到这段关系", r.status_code == 200, f"HTTP {r.status_code}")

print("\n== 4) 外人 C 读不到（fail-closed 回归）==")
c = sign_up(rand_email("c"))
r = s.get(f"{BASE}/apps/{NS}/friendships/{pair}", headers=fs_headers(c["token"]), timeout=30)
check("C 读不到", r.status_code == 403, f"HTTP {r.status_code}")

print("\n== 5) 清理 ==")
del_doc(pair, a["token"])
for acc in (a, b, c):
    s.delete(f"{BASE}/apps/{NS}/users/{acc['uid']}",
             headers=fs_headers(acc["token"]), timeout=30)
    delete_account(acc["token"])
leftover = s.get(f"{BASE}/apps/{NS}/friendships/{pair}",
                 headers=fs_headers(a["token"]), timeout=30)
check("测试数据已清干净", leftover.status_code == 404, f"HTTP {leftover.status_code}")

passed = sum(1 for _, ok in results if ok)
print("\n" + "=" * 56)
print(f"结果：{passed}/{len(results)} 通过")
print("=" * 56)
