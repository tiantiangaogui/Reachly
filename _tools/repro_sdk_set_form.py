"""用**真实账号的真实 idToken** 复现 SDK 的 set() 写入，并对照规则逐条排查。

浏览器实测异常：
    [cloud_firestore/permission-denied] Missing or insufficient permissions.

而 REST PATCH 用同样的 payload 却 200。差异只能在「请求形态」上：

  Flutter SDK 的 `doc(pairId).set({...})` 在文档**不存在**时发出的是一次
  `commit`，其中的写操作是：
      {"update": {"name": ..., "fields": {...}}, "updateTransforms": [...],
       "currentDocument": {"exists": false}}
  区别有两个：
    1. **`currentDocument.exists: false`** —— 这不是一个普通 PATCH，
       规则引擎会把这次写判定为 `create`。
    2. `updateTransforms` 让 `createdAt`/`updatedAt` 在**规则求值之后**
       才被赋值；规则求值时它们在 `request.resource.data` 里是 **不存在的**。
       我的 create 规则没有引用它们，所以理论上无影响 —— 要实测确认。

**关键怀疑点**：`'//'` 这个字段名。Firestore REST/SDK 对字段名有额外校验，
`/` 是**文档路径分隔符**，虽然字段名层面允许，但在写规则求值时
`request.resource.data` 的键集合包含 `//`。若规则里做了
`request.resource.data.keys()` 之类的检查会被拒 —— 但我们没有。

真正要试的是：**用 `currentDocument.exists:false` 的 commit 形态**打。

本脚本用 Firebase Auth REST 建两个真账号，然后用 commit + currentDocument
形式写入，逐条对比「带/不带 currentDocument」「带/不带 transform」。
"""

import random
import string

import requests

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
DOCS = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
ALL = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"
s = requests.Session()


def sign_up(tag):
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": f"reachly.cm.{tag}.{tail}@example.com",
                     "password": "Probe!23456", "returnSecureToken": True}, timeout=30)
    b = r.json()
    return {"uid": b["localId"], "token": b["idToken"]}


def h(t):
    return {"Authorization": f"Bearer {t}", "Content-Type": "application/json"}


def sv(v):
    return {"stringValue": v}


a = sign_up("a")
b = sign_up("b")
pair = "_".join(sorted([a["uid"], b["uid"]]))
docpath = f"projects/{PROJECT}/databases/(default)/documents/apps/{NS}/friendships/{pair}"
print(f"A={a['uid']}\nB={b['uid']}\npairId={pair}\n")

fields = {
    "pairId": sv(pair),
    "members": {"arrayValue": {"values": [sv(a["uid"]), sv(b["uid"])]}},
    "//": sv("uidA_uidB，排序后拼接，两端一致"),
    "names": {"mapValue": {"fields": {a["uid"]: sv("Alice"), b["uid"]: sv("Bobby")}}},
    "createdBy": sv(a["uid"]),
}
transforms = [
    {"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"},
    {"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
]


def commit(label, write):
    r = s.post(f"{ALL}/(default):commit", headers=h(a["token"]),
               json={"writes": [write]}, timeout=30)
    ok = r.status_code == 200
    print(f"     HTTP {r.status_code}")
    if not ok:
        print(f"     响应前 400 字符：{r.text[:400]}")
    # 清文档，让下一个变体仍是 create
    s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(a["token"]), timeout=30)
    print(f"  {'PASS' if ok else 'FAIL'} | {label}")
    return ok


print("== 形态 A：纯 update（无 mask、无 currentDocument）＝ 等价 PATCH ==")
commit("update 无 currentDocument", {"update": {"name": docpath, "fields": fields}})

print("\n== 形态 B：update + updateTransforms（无 currentDocument）==")
commit("update + transforms", {"update": {"name": docpath, "fields": fields},
                               "updateTransforms": transforms})

print("\n== 形态 C：★ update + transforms + currentDocument.exists=false（SDK set 的真实形态）==")
commit("update + transforms + exists:false",
       {"update": {"name": docpath, "fields": fields},
        "updateTransforms": transforms,
        "currentDocument": {"exists": False}})

print("\n== 形态 D：形态 C 去掉 '//' 字段（验证是不是 '//' 的问题）==")
no_comment = {k: v for k, v in fields.items() if k != "//"}
commit("exists:false 且无 '//'",
       {"update": {"name": docpath, "fields": no_comment},
        "updateTransforms": transforms,
        "currentDocument": {"exists": False}})

print("\n== 形态 E：形态 C 去掉 transform ==")
commit("exists:false 且无 transform",
       {"update": {"name": docpath, "fields": fields},
        "currentDocument": {"exists": False}})

print("\n== 清理 ==")
for acc in (a, b):
    s.post(f"{IDENTITY}/accounts:delete?key={API_KEY}",
           json={"idToken": acc["token"]}, timeout=30)
print("  完成")
