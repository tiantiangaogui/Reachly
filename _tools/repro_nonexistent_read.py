"""判定：**读取一个不存在的 friendships 文档**会不会被 read 规则拒。

现象（浏览器 CDP 抓包，diag_write_shape.js）：
    A 用 B 的码加好友时，客户端对
      apps/reachly/friendships/<uidA>_<uidB>
    发起了 Listen/channel addTarget，响应 `[1,6,7]` —— 没有任何文档数据，
    紧接着界面就报 `Couldn't add them. Try again.`

对应源码 account_service.dart:239 的
    final snap = await ref.get();   // ← 就是这一步
    if (snap.exists) return alreadyFriends;
    await ref.set({...});

当前 read 规则：
    allow read: if request.auth != null
               && request.auth.uid in resource.data.members;

**假设**：文档不存在时没有 `resource`，`resource.data.members` 求值即错，
规则判为「拒」，于是 `get()` 抛 permission-denied —— 加好友在**读**这一步就死了，
根本走不到 `set()`。

本脚本用真实 idToken 打：
  A) GET 不存在的 friendships 文档          → 期望 403
  B) 由 Admin 写入该文档后，A GET 它         → 期望 200（证明 read 规则本身对）
  C) A 再次 GET（已存在）                    → 期望 200
  D) A GET 一个完全无关的不存在文档          → 期望 403
  E) A 发起 array-contains 查询（已存在文档） → 期望 200
最后清理。

若 A 是 403 而 B/C 是 200 —— 假设成立：**必须给 read 规则加「文档不存在时放行」**
的短路，或者让客户端不要先 get。
"""

import random
import string

import requests
from google.oauth2 import service_account

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
DOCS = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"
s = requests.Session()

_adm = service_account.Credentials.from_service_account_file(
    CRED, scopes=["https://www.googleapis.com/auth/datastore"])


def admin_h():
    import google.auth.transport.requests
    _adm.refresh(google.auth.transport.requests.Request())
    return {"Authorization": f"Bearer {_adm.token}", "Content-Type": "application/json"}


def sign_up(tag):
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": f"reachly.nx.{tag}.{tail}@example.com",
                     "password": "Probe!23456", "returnSecureToken": True}, timeout=30)
    b = r.json()
    return {"uid": b["localId"], "token": b["idToken"]}


def uh(a):
    return {"Authorization": f"Bearer {a['token']}", "Content-Type": "application/json"}


a = sign_up("a")
b = sign_up("b")
pair = "_".join(sorted([a["uid"], b["uid"]]))
print(f"A = {a['uid']}\nB = {b['uid']}\npairId = {pair}\n")

results = []


def check(label, expect, got, detail=""):
    ok = expect == got
    results.append(ok)
    print(f"  {'PASS' if ok else 'FAIL'} | {label}  期望 {expect} 实得 {got} {detail}")


# ── A) GET 尚不存在的 friendships 文档 ───────────────────────
r = s.get(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=uh(a), timeout=30)
detail = ""
if r.status_code != 200:
    detail = "| " + r.text[:180].replace("\n", " ")
check("A) 成员 GET 不存在的 pairId 文档", 403, r.status_code, detail)

# ── B) Admin 写入该文档 ─────────────────────────────────────
body = {
    "fields": {
        "pairId": {"stringValue": pair},
        "members": {"arrayValue": {"values": [{"stringValue": a["uid"]},
                                              {"stringValue": b["uid"]}]}},
        "createdBy": {"stringValue": a["uid"]},
    }
}
r = s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=admin_h(), json=body, timeout=30)
print(f"  (Admin 写入 {r.status_code})")

# ── C) 现在 A GET 同一路径 ──────────────────────────────────
r = s.get(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=uh(a), timeout=30)
check("C) 成员 GET 已存在的 pairId 文档", 200, r.status_code,
      "" if r.status_code == 200 else "| " + r.text[:180])

# ── D) A GET 一个完全无关的不存在文档 ───────────────────────
r = s.get(f"{DOCS}/apps/{NS}/friendships/zzz_nonexistent_{random.randint(1000,9999)}",
          headers=uh(a), timeout=30)
check("D) GET 无关的不存在文档", 403, r.status_code)

# ── E) array-contains 查询（文档已存在） ────────────────────
r = s.post(f"{DOCS}:runQuery", headers=uh(a), timeout=30, json={
    "structuredQuery": {
        "from": [{"collectionId": "friendships"}],
        "where": {"fieldFilter": {
            "field": {"fieldPath": "members"},
            "op": "ARRAY_CONTAINS",
            "value": {"stringValue": a["uid"]}}},
    }})
print(f"  (查询 HTTP {r.status_code})")

# ── F) 关键对照：GET 一个**存在但不是我的**文档 ─────────────
other = "_".join(sorted([b["uid"], "outsider_" + a["uid"][:4]]))
r = s.patch(f"{DOCS}/apps/{NS}/friendships/{other}", headers=admin_h(), json={
    "fields": {
        "pairId": {"stringValue": other},
        "members": {"arrayValue": {"values": [{"stringValue": b["uid"]},
                                              {"stringValue": "outsider_" + a["uid"][:4]}]}},
    }}, timeout=30)
r = s.get(f"{DOCS}/apps/{NS}/friendships/{other}", headers=uh(a), timeout=30)
check("F) GET 存在但我不是成员的文档", 403, r.status_code)

# ── 清理 ────────────────────────────────────────────────────
s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=admin_h(), timeout=30)
s.delete(f"{DOCS}/apps/{NS}/friendships/{other}", headers=admin_h(), timeout=30)
for acc in (a, b):
    s.post(f"{IDENTITY}/accounts:delete?key={API_KEY}",
           json={"idToken": acc["token"]}, timeout=30)

print(f"\n{sum(results)}/{len(results)} 通过")
print("\n结论解读：")
print("  若 A=403 而 C=200 → **不存在的文档读不了**，客户端 `ref.get()` 直接抛错。")
print("  修法：read 规则加 `resource == null ||` 短路；或者客户端改用 try/catch 吞掉。")
