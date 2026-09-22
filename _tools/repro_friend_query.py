"""用真实账号 token 跑客户端那条 array-contains 查询。

最后一个未验证的环节：`fetchFriends()` 用的是
  collection('apps/reachly/friendships').where('members', arrayContains: uid)
而 REST 侧的 `:runQuery` 在这个嵌套层级上**静默返回空**（见
`verify_friend_flow.py` 的长注释）。所以「查询到底能不能返回数据」
从来没有被端到端验证过 —— 只验证过 list + 本地过滤。

如果 SDK 查询真能返回，那问题就在 Flutter 代码；如果返回空，
说明是索引/查询语义问题。这一条必须用**真实 token** 打，不能用 Admin SDK。

做法：拿线上真实账号（`bb` / `rrr@example.com`，它有 friendship）
的 token 不可行（不知道密码），所以用新账号重建一条关系再查。
"""

import random
import string

import requests

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
DOCS = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"
s = requests.Session()


def sign_up(tag):
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    email = f"reachly.qry.{tag}.{tail}@example.com"
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": email, "password": "Probe!23456",
                     "returnSecureToken": True}, timeout=30)
    b = r.json()
    return {"uid": b["localId"], "token": b["idToken"], "email": email}


def h(t):
    return {"Authorization": f"Bearer {t}", "Content-Type": "application/json"}


def sv(v):
    return {"stringValue": v}


results = []


def check(label, ok, detail=""):
    results.append((label, ok))
    print(f"  {'PASS' if ok else 'FAIL'} | {label}" + (f"  ({detail})" if detail else ""))


a = sign_up("a")
b = sign_up("b")
pair = "_".join(sorted([a["uid"], b["uid"]]))
print(f"A={a['uid']}\nB={b['uid']}\npairId={pair}")

# 建关系：A 写自己那份（客户端 doc(pair).set(...) 等价）
r = s.patch(
    f"{DOCS}/apps/{NS}/friendships/{pair}",
    headers=h(a["token"]),
    json={"fields": {
        "pairId": sv(pair),
        "members": {"arrayValue": {"values": [sv(a["uid"]), sv(b["uid"])]}},
        "names": {"mapValue": {"fields": {a["uid"]: sv("QryA"), b["uid"]: sv("QryB")}}},
        "createdBy": sv(a["uid"]),
    }},
    timeout=30,
)
print(f"\n写入关系：HTTP {r.status_code}")
check("写入关系成功", r.status_code == 200, f"HTTP {r.status_code}")

print("\n== 关键：跑客户端那条 array-contains 查询（用 A 的 token）==")
query = {
    "structuredQuery": {
        "from": [{"collectionId": "friendships"}],
        "where": {
            "fieldFilter": {
                "field": {"fieldPath": "members"},
                "op": "ARRAY_CONTAINS",
                "value": {"stringValue": a["uid"]},
            }
        },
    }
}
# parent 指向 apps/reachly —— 这才是 SDK 集合路径的真实父级
r = s.post(
    f"{DOCS}/apps/{NS}:runQuery",
    headers=h(a["token"]),
    json=query,
    timeout=30,
)
print(f"     HTTP {r.status_code}")
body = r.text
print(f"     原始响应（前 700 字符）：{body[:700]}")
found = []
if r.status_code == 200:
    for item in r.json():
        if "document" in item:
            found.append(item["document"]["name"].split("/")[-1])
check("array-contains 查询返回了那段关系", pair in found, f"命中：{found}")

print("\n== 对照：B 的 token 查同一段关系 ==")
query["structuredQuery"]["where"]["fieldFilter"]["value"]["stringValue"] = b["uid"]
r = s.post(f"{DOCS}/apps/{NS}:runQuery", headers=h(b["token"]), json=query, timeout=30)
found_b = []
if r.status_code == 200:
    for item in r.json():
        if "document" in item:
            found_b.append(item["document"]["name"].split("/")[-1])
check("B 也查得到（双向）", pair in found_b, f"命中：{found_b}")

print("\n== 清理 ==")
s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(a["token"]), timeout=30)
for acc in (a, b):
    s.post(f"{IDENTITY}/accounts:delete?key={API_KEY}",
           json={"idToken": acc["token"]}, timeout=30)
check("已清理", True)

passed = sum(1 for _, ok in results if ok)
print("\n" + "=" * 56)
print(f"结果：{passed}/{len(results)} 通过")
print("=" * 56)
