"""判定 2：array-contains 查询在**当前线上读规则**下是否被拒。

上一步 repro_nonexistent_read.py 里 E) 段（array-contains 查询）打印
`查询 HTTP 403`，但当时文档**确实存在**、A 也确实是成员 —— 那条本该 200。

这个脚本把查询单独、干净地测一遍，排除「文档刚写完没生效」的时序干扰：
  1. Admin 先写好 friendships 文档（真实 members）；
  2. 等 5s；
  3. A 用真实 token 打 array-contains 查询；
  4. 同时用 Admin 打同一查询（对照：证明数据在）；
  5. 单文档 GET 对照。
"""

import random
import string
import time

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
               json={"email": f"reachly.q.{tag}.{tail}@example.com",
                     "password": "Probe!23456", "returnSecureToken": True}, timeout=30)
    b = r.json()
    return {"uid": b["localId"], "token": b["idToken"]}


a = sign_up("a")
b = sign_up("b")
pair = "_".join(sorted([a["uid"], b["uid"]]))
print(f"A = {a['uid']}\nB = {b['uid']}\npairId = {pair}\n")

s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=admin_h(), json={
    "fields": {
        "pairId": {"stringValue": pair},
        "members": {"arrayValue": {"values": [{"stringValue": a["uid"]},
                                              {"stringValue": b["uid"]}]}},
        "createdBy": {"stringValue": a["uid"]},
    }}, timeout=30)
print("Admin 已写入关系文档，等 5s 让索引/规则缓存稳定...")
time.sleep(5)

q = {"structuredQuery": {
    "from": [{"collectionId": "friendships"}],
    "where": {"fieldFilter": {
        "field": {"fieldPath": "members"},
        "op": "ARRAY_CONTAINS",
        "value": {"stringValue": a["uid"]}}},
}}

r = s.post(f"{DOCS}:runQuery", headers=admin_h(), json=q, timeout=30)
print(f"Admin 查询  : HTTP {r.status_code}  body={r.text[:200]}")

r = s.post(f"{DOCS}:runQuery",
           headers={"Authorization": f"Bearer {a['token']}", "Content-Type": "application/json"},
           json=q, timeout=30)
print(f"A 查询      : HTTP {r.status_code}  body={r.text[:300]}")

r = s.get(f"{DOCS}/apps/{NS}/friendships/{pair}",
          headers={"Authorization": f"Bearer {a['token']}"}, timeout=30)
print(f"A 单文档GET : HTTP {r.status_code}")

s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=admin_h(), timeout=30)
for acc in (a, b):
    s.post(f"{IDENTITY}/accounts:delete?key={API_KEY}",
           json={"idToken": acc["token"]}, timeout=30)
print("\n清理完成")
