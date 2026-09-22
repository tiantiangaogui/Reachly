"""复现客户端 `addFriendByCode` 的**精确** payload 写入。

上一轮 `repro_friend_write.py` 用「近似」payload 测通了（HTTP 200），
但真实浏览器里客户端报 `Couldn't add them. Try again.`
（即 `AddFriendResult.failed` —— 说明 `ref.set()` 抛了异常）。

差异点就在这个脚本要打的几个字段：
  1. `'//': 'uidA_uidB，排序后拼接，两端一致'`  —— **键名是 `//`，值是中文**
     Firestore 的字段名允许 `/`？REST 里字段名作为 JSON key 没问题，
     但 SDK 侧或规则求值可能对非法/保留字符有额外限制。
  2. `createdAt` / `updatedAt` 用 `FieldValue.serverTimestamp()`
     —— 请求里表现为 `{"timestampValue": ...}` 或 `{"nullValue": null}`
     配合 transform。规则里没有校验这两个字段，但 `serverTimestamp` 走的是
     **transform/commit** 路径而不是普通写，判定时机不同。
  3. 写入时的**认证必须是 Flutter 客户端拿到的那个 token**。

本脚本逐步加字段，定位到底哪个字段导致失败。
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
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": f"reachly.p.{tag}.{tail}@example.com",
                     "password": "Probe!23456", "returnSecureToken": True},
               timeout=30)
    b = r.json()
    return {"uid": b["localId"], "token": b["idToken"]}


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
print(f"A={a['uid']}\nB={b['uid']}\npairId={pair}\n")


def try_write(label, fields, *, use_commit=False):
    """用 PATCH（等价 set 无 mask）或 commit(transform) 写。"""
    if use_commit:
        # SDK 的 set() 带 serverTimestamp 时走 commit + updateTransforms。
        # ⚠️ commit 端点在 **数据库** 层级，不是 /documents：
        #   https://firestore.googleapis.com/v1/projects/{p}/databases/(default):commit
        doc_path = f"projects/{PROJECT}/databases/(default)/documents/apps/{NS}/friendships/{pair}"
        body = {"writes": [{
            "update": {"name": doc_path, "fields": fields},
            "updateTransforms": [
                {"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"},
                {"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
            ],
        }]}
        r = s.post(f"https://firestore.googleapis.com/v1/projects/{PROJECT}"
                   f"/databases/(default):commit",
                   headers=h(a["token"]), json=body, timeout=30)
    else:
        r = s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}",
                    headers=h(a["token"]), json={"fields": fields}, timeout=30)
    ok = r.status_code == 200
    print(f"     HTTP {r.status_code}")
    if not ok:
        print(f"     响应：{r.text[:400]}")
    # 清掉，好让下一个变体可以重新 create
    s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}",
             headers=h(a["token"]), timeout=30)
    check(label, ok, f"HTTP {r.status_code}")
    return ok


print("== 变体 1：最简 payload（previous 已证可写）==")
try_write("最简：pairId + members + createdBy", {
    "pairId": sv(pair),
    "members": {"arrayValue": {"values": [sv(a["uid"]), sv(b["uid"])]}},
    "createdBy": sv(a["uid"]),
})

print("\n== 变体 2：加 names map ==")
try_write("含 names map", {
    "pairId": sv(pair),
    "members": {"arrayValue": {"values": [sv(a["uid"]), sv(b["uid"])]}},
    "names": {"mapValue": {"fields": {a["uid"]: sv("Alice"), b["uid"]: sv("Bobby")}}},
    "createdBy": sv(a["uid"]),
})

print("\n== 变体 3：★ 加 '//' 键（中文注释值）—— 客户端真实 payload 的关键差异 ==")
try_write("含 '//' 中文注释键", {
    "pairId": sv(pair),
    "members": {"arrayValue": {"values": [sv(a["uid"]), sv(b["uid"])]}},
    "//": sv("uidA_uidB，排序后拼接，两端一致"),
    "names": {"mapValue": {"fields": {a["uid"]: sv("Alice"), b["uid"]: sv("Bobby")}}},
    "createdBy": sv(a["uid"]),
})

print("\n== 变体 4：含 serverTimestamp（走 commit + updateTransforms）==")
try_write("含 createdAt/updatedAt serverTimestamp", {
    "pairId": sv(pair),
    "members": {"arrayValue": {"values": [sv(a["uid"]), sv(b["uid"])]}},
    "//": sv("uidA_uidB，排序后拼接，两端一致"),
    "names": {"mapValue": {"fields": {a["uid"]: sv("Alice"), b["uid"]: sv("Bobby")}}},
    "createdBy": sv(a["uid"]),
}, use_commit=True)

print("\n== 变体 5：完整 payload（= 客户端 addFriendByCode 的真实写法）==")
doc_path = f"projects/{PROJECT}/databases/(default)/documents/apps/{NS}/friendships/{pair}"
body = {"writes": [{
    "update": {"name": doc_path, "fields": {
        "pairId": sv(pair),
        "members": {"arrayValue": {"values": [sv(a["uid"]), sv(b["uid"])]}},
        "//": sv("uidA_uidB，排序后拼接，两端一致"),
        "names": {"mapValue": {"fields": {a["uid"]: sv("Alice"), b["uid"]: sv("Bobby")}}},
        "createdBy": sv(a["uid"]),
    }},
    "updateTransforms": [
        {"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"},
        {"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
    ],
}]}
r = s.post(f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default):commit",
           headers=h(a["token"]), json=body, timeout=30)
ok = r.status_code == 200
print(f"     HTTP {r.status_code}")
if not ok:
    print(f"     响应：{r.text[:600]}")
check("完整 payload 通过 commit 写入", ok, f"HTTP {r.status_code}")

print("\n== 清理 ==")
s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(a["token"]), timeout=30)
for acc in (a, b):
    s.post(f"{IDENTITY}/accounts:delete?key={API_KEY}",
           json={"idToken": acc["token"]}, timeout=30)
check("已清理", True)

passed = sum(1 for _, ok in results if ok)
print("\n" + "=" * 60)
print(f"结果：{passed}/{len(results)} 通过")
print("=" * 60)
