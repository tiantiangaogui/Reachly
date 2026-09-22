"""判定 4：为什么 `allow read: if true` 都过不了 array-contains 查询？

上一轮（find_query_provable_read_rule.py）最反常的一条：
    R6 全放行（allow read: if true）→ 查询仍然 403
    → 说明** friendships 那段 match 根本没有参与求值**。

规则集里 apps/reachly/ 下有两条**路径形状不同的** match：
    match /apps/reachly/friendships/{pairId}    ← 具体（4 段）
    match /apps/reachly/{unlisted}/{docId}      ← 兜底（4 段，但 {unlisted} 是通配）
两者都匹配 apps/reachly/friendships/<id>。Firestore 语义是「任一 match 放行即可见」，
所以兜底的 `if false` 不该压过具体段 —— 除非**具体段压根没被匹配上**。

本脚本直接对照测**读**行为，把变量缩到最小：
  1) 只 GET 单文档（已知：成员 200 / 不存在 403）
  2) 只跑 array-contains 查询（已知：403）
  3) 换成**普通 where 等值查询**（where('pairId', isEqualTo: pairId)）
     看是不是「array-contains 这个算子」特有问题
  4) 查一个**同层但不存在**的集合：apps/reachly/nope_<rand> —— 若也是 403，
     说明 403 是**集合级**的（缺索引/兜底规则），与 friendships 无关
  5) 查 apps/reachly/quests（一条 `allow read: if request.auth != null` 的
     简单段）—— 若 200，证明「段匹配」机制本身没问题
  6) 查 friendships 时**带上 pairId 条件**（模拟按 id 收窄）

结论用来决定：是改规则路径形状，还是补复合索引，还是改客户端查询。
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
               json={"email": f"reachly.qz.{tag}.{tail}@example.com",
                     "password": "Probe!23456", "returnSecureToken": True}, timeout=30)
    b = r.json()
    return {"uid": b["localId"], "token": b["idToken"]}


a = sign_up("a")
b = sign_up("b")
pair = "_".join(sorted([a["uid"], b["uid"]]))
ah = {"Authorization": f"Bearer {a['token']}", "Content-Type": "application/json"}
print(f"A = {a['uid']}\npairId = {pair}\n")

# 准备数据
s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=admin_h(), json={"fields": {
    "pairId": {"stringValue": pair},
    "members": {"arrayValue": {"values": [{"stringValue": a["uid"]},
                                          {"stringValue": b["uid"]}]}},
    "createdBy": {"stringValue": a["uid"]}}}, timeout=30)
s.patch(f"{DOCS}/apps/{NS}/quests/daily_hello", headers=admin_h(), json={"fields": {
    "title": {"stringValue": "Say hi"}}}, timeout=30)
print("Admin 已写入 friendships + quests 样例，等 5s...")
import time
time.sleep(5)


def rq(label, coll, where=None):
    q = {"from": [{"collectionId": coll}]}
    if where:
        q["where"] = {"fieldFilter": where}
    r = s.post(f"{DOCS}:runQuery", headers=ah, json={"structuredQuery": q}, timeout=30)
    n = 0
    try:
        n = len([x for x in r.json() if "document" in x])
    except Exception:
        pass
    txt = "" if r.status_code == 200 else "| " + r.text[:120].replace("\n", " ")
    print(f"  HTTP {r.status_code}  命中 {n}  -> {label} {txt}")
    return r.status_code


print("── 1) 单文档 GET ──")
r = s.get(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=ah, timeout=30)
print(f"  HTTP {r.status_code}  (成员读存在的文档)")

print("\n── 2) array-contains 查询（现状） ──")
rq("friendships where members array-contains me", "friendships",
   {"field": {"fieldPath": "members"}, "op": "ARRAY_CONTAINS",
    "value": {"stringValue": a["uid"]}})

print("\n── 3) 等值查询 pairId ──")
rq("friendships where pairId == pair", "friendships",
   {"field": {"fieldPath": "pairId"}, "op": "EQUAL",
    "value": {"stringValue": pair}})

print("\n── 4) 无 where 的整集合查询 ──")
rq("friendships 全量", "friendships", None)

print("\n── 5) 同层陌生集合 ──")
rq(f"nope_{random.randint(100,999)} 全量", f"nope_{random.randint(100,999)}", None)

print("\n── 6) quests（简单 allow read） ──")
rq("quests 全量", "quests", None)

print("\n── 7) invite_codes 全量（同样有 2 段兜底覆盖） ──")
rq("invite_codes 全量", "invite_codes", None)

# 清理 friendship / quests
s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=admin_h(), timeout=30)
s.delete(f"{DOCS}/apps/{NS}/quests/daily_hello", headers=admin_h(), timeout=30)
for acc in (a, b):
    s.post(f"{IDENTITY}/accounts:delete?key={API_KEY}",
           json={"idToken": acc["token"]}, timeout=30)

print("\n解读：")
print("  6 若 200 而 2/4 若 403 → 403 是 friendships 这条**查询**特有")
print("  5 若 403 → 403 是 apps/reachly 这层的通用行为（非 friendships 专属）")
print("  7 若 200 → 兜底段 {unlisted} 不会压过具体段")
