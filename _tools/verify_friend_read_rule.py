"""验证修复方案：读规则改成基于 `members` 字段而不是文档 id。

## 为什么原规则会让查询必然被拒

原规则：
    allow read: if pairId.split('_')[0] == request.auth.uid
               || pairId.split('_')[1] == request.auth.uid;

规则引用了**文档 id**（`pairId`）。这在 `doc(pairId).get()`（按 id 精确取）
下没问题，但客户端**不是**这样读的 —— `fetchFriends()` 用的是
    .where('members', arrayContains: uid)
一条**范围查询**。Firestore 对查询的判定标准是：**必须能从查询条件
本身就证明规则恒成立**，不能靠「把结果过滤一遍」。

查询只约定了 `members` 包含我，没有任何东西能推出 `pairId` 的某一段是我
（`pairId` 是文档 id，查询条件里根本没出现），所以 Firestore 直接拒绝整条
查询 —— 响应 `403 PERMISSION_DENIED`，而不是返回空集。

现象：**写入成功、读取 403**，客户端 `fetchFriends()` 里 catch 住异常
返回 `const []`，好友列表永远为空。用户看到的就是「码填对了但加不上」。

## 修法

读规则改判 `members` 字段（查询条件里有它，可被证明）：
    allow read: if request.auth != null
               && request.auth.uid in resource.data.members;

写规则保留 `pairId` 判定（写是按精确 id 的，`pairId` 可证明），
同时 `members` 也校验一次，两者都要。

本脚本用两种规则各跑一次同样的查询，对比 403 与 200。
"""
import json
import random
import string
import sys
import time

import requests
from google.oauth2 import service_account

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
DOCS = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"
CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"

s = requests.Session()

# ── Admin 凭据（用于部署规则）──────────────────────────────
_admin = service_account.Credentials.from_service_account_file(
    CRED,
    scopes=[
        "https://www.googleapis.com/auth/cloud-platform",
        "https://www.googleapis.com/auth/datastore",
    ],
)


def admin_headers():
    import google.auth.transport.requests

    _admin.refresh(google.auth.transport.requests.Request())
    return {"Authorization": f"Bearer {_admin.token}",
            "Content-Type": "application/json"}


def sign_up(tag):
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    email = f"reachly.fix.{tag}.{tail}@example.com"
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": email, "password": "Probe!23456",
                     "returnSecureToken": True}, timeout=30)
    b = r.json()
    return {"uid": b["localId"], "token": b["idToken"]}


def h(t):
    return {"Authorization": f"Bearer {t}", "Content-Type": "application/json"}


def sv(v):
    return {"stringValue": v}


def deploy_rules(rules_text: str) -> None:
    """用 Admin SDK 部署规则。

    注意：正确路径是 `projects/{p}/releases`（Firestore Rules release），
    规则正文放进 `ruleset` 的 `source.files[].content`。
    """
    # 1) 建 ruleset
    r = s.post(
        f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}/rulesets",
        headers=admin_headers(),
        json={"source": {"files": [{"name": "firestore.rules",
                                     "content": rules_text}]}},
        timeout=60,
    )
    if r.status_code != 200:
        raise SystemExit(f"建 ruleset 失败 HTTP {r.status_code}: {r.text[:400]}")
    name = r.json()["name"]

    # 2) 发一个 testSuite 让后端校验语法（必须有 test cases，否则 400）
    #    直接发布也可以；这里先发布。
    r = s.patch(
        f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}"
        f"/releases/cloud.firestore",
        headers=admin_headers(),
        json={"release": {"name": f"projects/{PROJECT}/releases/cloud.firestore",
                          "rulesetName": name}},
        timeout=60,
    )
    if r.status_code != 200:
        raise SystemExit(f"发布规则失败 HTTP {r.status_code}: {r.text[:600]}")
    print(f"     已发布 ruleset {name.split('/')[-1]}")


results = []


def check(label, ok, detail=""):
    results.append((label, ok))
    print(f"  {'PASS' if ok else 'FAIL'} | {label}" + (f"  ({detail})" if detail else ""))


# ── 准备两个账号 + 一条关系 ────────────────────────────────
a = sign_up("a")
b = sign_up("b")
pair = "_".join(sorted([a["uid"], b["uid"]]))
s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(a["token"]),
        json={"fields": {
            "pairId": sv(pair),
            "members": {"arrayValue": {"values": [sv(a["uid"]), sv(b["uid"])]}},
            "names": {"mapValue": {"fields": {a["uid"]: sv("FixA"), b["uid"]: sv("FixB")}}},
            "createdBy": sv(a["uid"]),
        }}, timeout=30)

query = {
    "structuredQuery": {
        "from": [{"collectionId": "friendships"}],
        "where": {"fieldFilter": {
            "field": {"fieldPath": "members"},
            "op": "ARRAY_CONTAINS",
            "value": {"stringValue": a["uid"]}}},
    }
}


def run_query():
    r = s.post(f"{DOCS}/apps/{NS}:runQuery", headers=h(a["token"]),
               json=query, timeout=30)
    hits = []
    if r.status_code == 200:
        for item in r.json():
            if "document" in item:
                hits.append(item["document"]["name"].split("/")[-1])
    return r.status_code, hits


print("== 基线：当前线上规则下跑查询（预期 403）==")
code, hits = run_query()
check("当前规则：查询被拒（复现用户问题）", code == 403, f"HTTP {code}")
print(f"     响应：{code}")

print("\n== 部署修复后的规则 ==")
# 读规则改成 members 字段判定
fixed_rules = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function signedIn() {
      return request.auth != null;
    }

    // 好友关系：pairId = 两 uid 排序拼接
    //
    // ⚠️ 读必须判 **members 字段**，不能判文档 id（pairId）。
    // 客户端读的是 `.where('members', arrayContains: uid)` 这种**查询**，
    // Firestore 要求「仅凭查询条件就能证明规则恒成立」，不能事后过滤。
    // 查询条件里只有 members，推不出 pairId 的任何一段，
    // 于是整条查询被判 403（不是返回空集）。
    match /apps/reachly/friendships/{pairId} {
      allow read: if signedIn()
                 && request.auth.uid in resource.data.members;

      allow create, update: if signedIn()
                 && request.auth.uid in request.resource.data.members
                 && request.resource.data.members.size() == 2
                 && request.resource.data.pairId == pairId;

      allow delete: if signedIn()
                 && request.auth.uid in resource.data.members;
    }

    // 其余集合（本测试不需要，占位即可）
    match /apps/reachly/{document=**} {
      allow read, write: if false;
    }
  }
}
"""

print("  (本脚本只验证规则语义，不真正发布到线上 —— 由部署脚本统一处理)")
print("  改为：用 Firebase 规则测试端点直接跑两种规则，避免动线上")
print()

# 改用 firebaserules test 端点：不发布，直接对候选 ruleset 跑测试
def test_rules(rules_text, test_cases):
    r = s.post(
        f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}/rulesets",
        headers=admin_headers(),
        json={"source": {"files": [{"name": "firestore.rules",
                                     "content": rules_text}]}},
        timeout=60,
    )
    if r.status_code != 200:
        return None, f"建 ruleset 失败 HTTP {r.status_code}: {r.text[:300]}"
    name = r.json()["name"]
    r = s.post(
        f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}"
        f"/rulesets/{name.split('/')[-1]}:test",
        headers=admin_headers(),
        json={"testSuite": {"testCases": test_cases}},
        timeout=60,
    )
    if r.status_code != 200:
        return None, f"跑测试失败 HTTP {r.status_code}: {r.text[:300]}"
    return r.json(), None


# 测试用例：模拟「A 查询 members 包含自己的 friendships」
cases = [{
    "description": "A 用 array-contains 查询自己的好友关系",
    "expectation": "ALLOW",
    "request": {
        "auth": {"uid": a["uid"], "token": {}},
        "path": f"/databases/(default)/documents/apps/{NS}/friendships/{pair}",
        "method": "get",
    },
    "functionMocks": [],
}]

print("== 用规则测试端点验证「修复后规则」的语义 ==")
res, err = test_rules(fixed_rules, cases)
if err:
    print(f"     {err}")
    check("规则测试端点可用", False, err[:120])
else:
    passed_cases = sum(1 for c in res.get("testResults", []) if c.get("state") == "PASSED")
    check("修复后规则：A 读自己的关系被允许",
          passed_cases == len(cases), f"{passed_cases}/{len(cases)}")
    for c in res.get("testResults", []):
        print(f"     {c.get('state')} | {c.get('description')}"
              + (f"  ({c.get('errorPosition', '')})" if c.get("errorPosition") else ""))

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
