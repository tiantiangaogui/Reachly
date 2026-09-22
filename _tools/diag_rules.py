"""用 firebaserules:test 逐条定位 Reachly 规则段的匹配问题。

test 接口支持指定 request.path + auth.uid，返回 ALLOW/DENY，
不需要真实数据，是最快的诊断手段。
"""

import json
import sys

import google.auth.transport.requests
import requests
from google.oauth2 import service_account

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
PROJECT = "emouse-b2ee7"
BASE = "https://firebaserules.googleapis.com/v1"
SCOPES = ["https://www.googleapis.com/auth/cloud-platform"]

CUR = {
    "auth": {"uid": "U1"},
    "path": "/databases/(default)/documents/apps/reachly/quests/daily_hello",
    "method": "get",
}


def get_ruleset():
    sa = service_account.Credentials.from_service_account_file(CRED, scopes=SCOPES)
    sa.refresh(google.auth.transport.requests.Request())
    h = {"Authorization": f"Bearer {sa.token}"}
    r = requests.get(f"{BASE}/projects/{PROJECT}/releases/cloud.firestore", headers=h, timeout=30)
    rs = r.json()["rulesetName"]
    r2 = requests.get(f"{BASE}/{rs}", headers=h, timeout=30)
    return r2.json()["source"]["files"][0]["content"]


def make_source(inner: str) -> str:
    return f"""rules_version = '2';
service cloud.firestore {{
  match /databases/{{database}}/documents {{
    match /apps/{{appId}}/{{collection}}/{{docId}} {{
      allow read, write: if false;
    }}
{inner}
  }}
}}
"""


def test(source, cases, label):
    sa = service_account.Credentials.from_service_account_file(CRED, scopes=SCOPES)
    sa.refresh(google.auth.transport.requests.Request())
    h = {"Authorization": f"Bearer {sa.token}", "Content-Type": "application/json"}
    body = {
        "source": {"files": [{"name": "firestore.rules", "content": source}]},
        "testSuite": {"testCases": cases},
    }
    r = requests.post(f"{BASE}/projects/{PROJECT}:test", headers=h, data=json.dumps(body), timeout=60)
    if not r.ok:
        print(f"[{label}] test HTTP {r.status_code}: {r.text[:800]}")
        return None
    js = r.json()
    issues = js.get("issues", [])
    hard = [i for i in issues if i.get("severity") == "ERROR"]
    if hard:
        print(f"[{label}] 编译错误:")
        for i in hard:
            print("   ", json.dumps(i, ensure_ascii=False)[:500])
        return None
    res = js.get("testResults", [])
    print(f"[{label}] 编译通过，用例结果:")
    for rr in res:
        print("   ", rr.get("state"), "|", rr.get("debugMessages"))
    return js


print("========== 实验 1：当前写法（嵌套 match /quests/{questId} + allow read）==========")
inner1 = """
    match /apps/reachly/quests/{questId} {
      allow read: if request.auth != null;
    }
"""
test(
    make_source(inner1),
    [
        {
            "expectation": "ALLOW",
            "request": CUR,
            "functionMocks": [],
        }
    ],
    "嵌套 match 写法",
)

print("\n========== 实验 2：父段 + 内层相对 match ==========")
inner2 = """
    match /apps/reachly/{collection}/{docId} {
      match /quests/{questId} {
        allow read: if request.auth != null;
      }
      allow read, write: if false;
    }
"""
test(
    make_source(inner2),
    [{"expectation": "ALLOW", "request": CUR, "functionMocks": []}],
    "相对嵌套",
)

print("\n========== 实验 3：直接用完整路径匹配 quests ==========")
inner3 = """
    match /apps/reachly/quests/{questId} {
      allow read: if true;
    }
    match /apps/reachly/{collection}/{docId} {
      allow read, write: if false;
    }
"""
test(
    make_source(inner3),
    [{"expectation": "ALLOW", "request": CUR, "functionMocks": []}],
    "完整路径先后顺序",
)

print("\n========== 实验 4：不嵌套，单层完整路径 + 通配变量 ==========")
inner4 = """
    match /apps/reachly/{collection}/{docId} {
      allow read: if collection == 'quests' && request.auth != null;
      allow write: if false;
    }
"""
test(
    make_source(inner4),
    [
        {"expectation": "ALLOW", "request": CUR, "functionMocks": []},
        {
            "expectation": "DENY",
            "request": {
                "auth": {"uid": "U1"},
                "path": "/databases/(default)/documents/apps/reachly/user_stats/U2",
                "method": "get",
            },
            "functionMocks": [],
        },
    ],
    "单层变量判断",
)
