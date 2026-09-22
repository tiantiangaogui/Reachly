"""判定 3：找出**能让 array-contains 查询通过**的 read 规则写法。

已知（_tools/repro_query_clean.py）：
    Admin 查询 200，A（真实成员 token）查询 403 —— 数据在、权限拒。
    A 单文档 GET 200 —— read 规则本身对「按 id 取」是放行的。

说明 Firestore 对**查询**做的是静态可证明性检查：
    where('members', arrayContains: uid)
它需要从查询条件推出规则恒成立。规则写的是
    request.auth.uid in resource.data.members
「in」在 Firestore 规则语言里同时用于 list 和 map。对 array-contains
查询能不能被识别成可证明，取决于具体写法。

本脚本逐条试：
  R1  request.auth.uid in resource.data.members
  R2  resource.data.members is list && request.auth.uid in resource.data.members
  R3  resource.data.members.hasAny([request.auth.uid])
  R4  resource.data.members.hasAll([request.auth.uid])
  R5  request.auth.uid in (resource.data.members == null ? [] : resource.data.members)
  R6  文档不存在短路 + in：
      resource == null || request.auth.uid in resource.data.members
  R7  官方文档给的标准写法：把 uid 也放进查询的第二个条件里（客户端配合）
      —— 这条不改规则，留作对照说明。

每条：建 ruleset → 发布 → 等 6s → Admin 写数据 → A 查询 → 记结果 → 清理。
最后**必须**把正式规则重新部署回去。
"""

import random
import string
import subprocess
import sys
import time

import requests
from google.oauth2 import service_account

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
DOCS = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"
BASE_RULES = "C:/project/Reachly/_tools/merged_rules.txt"
s = requests.Session()

_cred = service_account.Credentials.from_service_account_file(
    CRED, scopes=["https://www.googleapis.com/auth/cloud-platform",
                  "https://www.googleapis.com/auth/datastore"])


def h(scopes=""):
    import google.auth.transport.requests
    _cred.refresh(google.auth.transport.requests.Request())
    return {"Authorization": f"Bearer {_cred.token}", "Content-Type": "application/json"}


def sign_up(tag):
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": f"reachly.rr.{tag}.{tail}@example.com",
                     "password": "Probe!23456", "returnSecureToken": True}, timeout=30)
    b = r.json()
    return {"uid": b["localId"], "token": b["idToken"]}


BASE = open(BASE_RULES, encoding="utf-8").read()
START = "match /apps/reachly/friendships/{pairId} {"


def build_rules(body: str) -> str:
    """把 merged_rules.txt 里的 friendships 段整体换成 body。

    ⚠️ 括号匹配必须**从 START 之后**开始数。
    `match /apps/reachly/friendships/{pairId} {` 里的 `{pairId}` 本身带一对
    大括号，若从 i 开始扫，depth 会在占位符处 1→2→1，之后的计数全错，
    导致 j 停在 `{pairId}` 的 `}` 上，替换出来是 `} {` + 旧正文 ——
    正是上一轮 build_rules 的 bug。
    正解：START 已包含 match 块的 `{`，于是 depth 初值 1、扫描起点 = i+len(START)。
    """
    i = BASE.index(START)
    depth = 1
    j = i + len(START)
    while j < len(BASE):
        if BASE[j] == "{":
            depth += 1
        elif BASE[j] == "}":
            depth -= 1
            if depth == 0:
                break
        j += 1
    return BASE[:i] + body + BASE[j + 1:]


def deploy(rules_text: str) -> str:
    r = s.post(f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}/rulesets",
               headers=h(), json={"source": {"files": [
                   {"name": "firestore.rules", "content": rules_text}]}}, timeout=60)
    if r.status_code != 200:
        raise SystemExit(f"建 ruleset 失败 {r.status_code}: {r.text[:400]}")
    rid = r.json()["name"]
    r = s.patch(f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}"
                f"/releases/cloud.firestore",
                headers=h(),
                json={"release": {"name": f"projects/{PROJECT}/releases/cloud.firestore",
                                  "rulesetName": rid}}, timeout=60)
    if r.status_code != 200:
        raise SystemExit(f"发布失败 {r.status_code}: {r.text[:400]}")
    return rid


def friend_block(read_expr: str) -> str:
    return f"""match /apps/reachly/friendships/{{pairId}} {{
      allow read: if request.auth != null && ({read_expr});

      allow create: if request.auth != null
                 && (pairId.split('_')[0] == request.auth.uid
                     || pairId.split('_')[1] == request.auth.uid)
                 && request.resource.data.members is list
                 && request.auth.uid in request.resource.data.members
                 && request.resource.data.members.size() == 2
                 && request.resource.data.pairId == pairId;

      allow update: if request.auth != null
                 && request.auth.uid in resource.data.members
                 && request.resource.data.members is list
                 && request.resource.data.members.size() == 2
                 && request.auth.uid in request.resource.data.members
                 && request.resource.data.pairId == pairId;

      allow delete: if request.auth != null
                 && request.auth.uid in resource.data.members;
    }}"""


CANDIDATES = [
    ("R1 in（现状）", "request.auth.uid in resource.data.members"),
    ("R2 is list && in", "resource.data.members is list && request.auth.uid in resource.data.members"),
    ("R3 hasAny", "resource.data.members.hasAny([request.auth.uid])"),
    ("R4 hasAll", "resource.data.members.hasAll([request.auth.uid])"),
    ("R5 resource==null ||", "resource == null || request.auth.uid in resource.data.members"),
    ("R6 全放行（对照）", "true"),
]

a = sign_up("a")
b = sign_up("b")
pair = "_".join(sorted([a["uid"], b["uid"]]))
print(f"A = {a['uid']}\npairId = {pair}\n")

Q = {"structuredQuery": {
    "from": [{"collectionId": "friendships"}],
    "where": {"fieldFilter": {
        "field": {"fieldPath": "members"},
        "op": "ARRAY_CONTAINS",
        "value": {"stringValue": a["uid"]}}},
}}
DOCBODY = {"fields": {
    "pairId": {"stringValue": pair},
    "members": {"arrayValue": {"values": [{"stringValue": a["uid"]},
                                          {"stringValue": b["uid"]}]}},
    "createdBy": {"stringValue": a["uid"]},
}}

ah = {"Authorization": f"Bearer {a['token']}", "Content-Type": "application/json"}
results = []

for label, expr in CANDIDATES:
    print("=" * 66)
    print(label)
    try:
        deploy(build_rules(friend_block(expr)))
    except SystemExit as e:
        print(f"  部署失败：{e}")
        results.append((label, "DEPLOY-FAIL", ""))
        continue
    time.sleep(7)
    s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(), json=DOCBODY, timeout=30)
    s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(), timeout=30)
    s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(), json=DOCBODY, timeout=30)
    time.sleep(2)

    r = s.post(f"{DOCS}:runQuery", headers=ah, json=Q, timeout=30)
    # 也测「不存在的文档 GET」
    r2 = s.get(f"{DOCS}/apps/{NS}/friendships/{pair}Z", headers=ah, timeout=30)
    print(f"  查询 HTTP {r.status_code}   |  不存在文档GET HTTP {r2.status_code}")
    body = r.text[:160].replace("\n", " ")
    results.append((label, r.status_code, r2.status_code))
    if r.status_code == 200:
        print("  ★ 这条能过查询")
    s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(), timeout=30)

for acc in (a, b):
    s.post(f"{IDENTITY}/accounts:delete?key={API_KEY}",
           json={"idToken": acc["token"]}, timeout=30)

print("\n" + "=" * 66)
print(f"{'候选':<26} {'查询':<8} {'不存在GET':<10}")
for label, q, g in results:
    print(f"{label:<26} {str(q):<8} {str(g):<10}")

print("\n恢复正式规则...")
out = subprocess.run(
    ["C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python.exe",
     "C:/project/Reachly/_tools/deploy_reachly_rules.py", "--deploy"],
    capture_output=True, text=True, encoding="utf-8", errors="replace")
print(out.stdout[-600:] if out.stdout else out.stderr[-600:])
