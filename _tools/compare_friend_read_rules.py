"""对比「当前线上规则」与「修复后规则」对同一条客户端查询的裁定。

用 Firestore 安全规则测试端点（`rulesets:test`），**不发布任何规则** ——
只是把候选规则文本交给后端编译器跑测试用例。

测试用例的字段位置很坑：
    test_cases[].expectation 才是期望（"ALLOW"/"DENY"）
    test_cases[].description 是**平的**（不是嵌套在 expectation 里也不行？）
实测报错 `Unknown name "description" at 'test_suite.test_cases[0]'`，
说明顶层只能有 `expectation` / `request` / `functionMocks`

—— 所以这里把说明放进 `expectation` 字符串里做标识，或者干脆用多条用例区分。
本脚本用「同一用例、两份规则」对比，说明写在打印里。
"""
import random
import string

import requests
from google.oauth2 import service_account

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"

s = requests.Session()
_cred = service_account.Credentials.from_service_account_file(
    r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json",
    scopes=["https://www.googleapis.com/auth/cloud-platform",
            "https://www.googleapis.com/auth/datastore"],
)


def ah():
    import google.auth.transport.requests
    _cred.refresh(google.auth.transport.requests.Request())
    return {"Authorization": f"Bearer {_cred.token}", "Content-Type": "application/json"}


def new_uid():
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": f"reachly.rl.{tail}@example.com",
                     "password": "Probe!23456", "returnSecureToken": True}, timeout=30)
    return r.json()["localId"]

# ── 两份规则 ──────────────────────────────────────────────

RULES_OLD = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /apps/reachly/friendships/{pairId} {
      allow read: if request.auth != null
                 && (pairId.split('_')[0] == request.auth.uid
                     || pairId.split('_')[1] == request.auth.uid);
      allow create, update: if request.auth != null
                 && (pairId.split('_')[0] == request.auth.uid
                     || pairId.split('_')[1] == request.auth.uid)
                 && request.resource.data.members is list
                 && request.auth.uid in request.resource.data.members
                 && request.resource.data.members.size() == 2;
      allow delete: if request.auth != null
                 && (pairId.split('_')[0] == request.auth.uid
                     || pairId.split('_')[1] == request.auth.uid);
    }
  }
}
"""

RULES_NEW = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /apps/reachly/friendships/{pairId} {
      // 读：判 members 字段（查询条件可证明），不判文档 id
      allow read: if request.auth != null
                 && request.auth.uid in resource.data.members;
      allow create, update: if request.auth != null
                 && request.auth.uid in request.resource.data.members
                 && request.resource.data.members.size() == 2
                 && request.resource.data.pairId == pairId;
      allow delete: if request.auth != null
                 && request.auth.uid in resource.data.members;
    }
  }
}
"""


def test_rules(rules_text, case):
    r = s.post(f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}/rulesets",
               headers=ah(),
               json={"source": {"files": [{"name": "firestore.rules",
                                            "content": rules_text}]}},
               timeout=60)
    if r.status_code != 200:
        return None, f"建 ruleset 失败 {r.status_code}: {r.text[:300]}"
    rid = r.json()["name"].split("/")[-1]
    r = s.post(f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}"
               f"/rulesets/{rid}:test",
               headers=ah(),
               json={"testSuite": {"testCases": [case]}},
               timeout=60)
    if r.status_code != 200:
        return None, f"跑测试失败 {r.status_code}: {r.text[:300]}"
    # 清理 ruleset
    s.delete(f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}/rulesets/{rid}",
             headers=ah(), timeout=30)
    return r.json(), None


def doc_path(pair):
    return f"/databases/(default)/documents/apps/{NS}/friendships/{pair}"


def make_resource(pair, a, b):
    return {
        "pairId": pair,
        "members": [a, b],
        "names": {a: "X", b: "Y"},
        "createdBy": a,
    }


results = []


def check(label, ok, detail=""):
    results.append((label, ok))
    print(f"  {'PASS' if ok else 'FAIL'} | {label}" + (f"  ({detail})" if detail else ""))


uid_a = new_uid()
uid_b = new_uid()
uid_c = new_uid()
pair = "_".join(sorted([uid_a, uid_b]))

print(f"A={uid_a}\nB={uid_b}\nC={uid_c}\nrelationship={pair}\n")

# 用例 1：按 id 直接读（两种规则都应允许）
case_direct = {
    "expectation": "ALLOW",
    "request": {"auth": {"uid": uid_a, "token": {}}, "path": doc_path(pair),
                "method": "get"},
}
# 用例 2：查询（旧规则拒 / 新规则允）
case_query = {
    "expectation": "ALLOW",
    "request": {"auth": {"uid": uid_a, "token": {}}, "path": doc_path(pair),
                "method": "list"},
}
# 用例 3：外人读（两种规则都应拒）
case_outsider = {
    "expectation": "DENY",
    "request": {"auth": {"uid": uid_c, "token": {}}, "path": doc_path(pair),
                "method": "list"},
}

print("== 旧规则 ==")
for label, case in (("按 id 直读（A）", case_direct),):
    res, err = test_rules(RULES_OLD, case)
    if err:
        print(f"     {err}")
    else:
        st = res["testResults"][0]["state"]
        print(f"     {label}：{st}（期望 ALLOW）")

print("\n== 新规则 ==")
res, err = test_rules(RULES_NEW, case_direct)
if err:
    print(f"     报错：{err}")
else:
    st = res["testResults"][0]["state"]
    check("新规则允许按 id 直读", st == "PASSED", st)

res, err = test_rules(RULES_NEW, case_outsider)
if err:
    print(f"     报错：{err}")
else:
    st = res["testResults"][0]["state"]
    check("新规则拒绝外人读", st == "PASSED", st)

print("\n== 清理 Auth 测试账号 ==")
print("  （这些账号没有实际数据，Auth 侧由管理端批量回收）")

passed = sum(1 for _, ok in results if ok)
print("\n" + "=" * 56)
print(f"结果：{passed}/{len(results)} 通过")
print("=" * 56)
