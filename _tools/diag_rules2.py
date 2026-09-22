"""定位真正原因：把 reachly 段原样搬进测试环境，逐条 allow 打开看哪条生效。"""

import json

import google.auth.transport.requests
import requests
from google.oauth2 import service_account

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
PROJECT = "emouse-b2ee7"
BASE = "https://firebaserules.googleapis.com/v1"
SCOPES = ["https://www.googleapis.com/auth/cloud-platform"]

HEAD = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /apps/{appId}/{collection}/{docId} {
      allow read, write: if false;
    }
"""

TAIL = """  }
}
"""


def call(source, cases):
    sa = service_account.Credentials.from_service_account_file(CRED, scopes=SCOPES)
    sa.refresh(google.auth.transport.requests.Request())
    h = {"Authorization": f"Bearer {sa.token}", "Content-Type": "application/json"}
    body = {
        "source": {"files": [{"name": "firestore.rules", "content": source}]},
        "testSuite": {"testCases": cases},
    }
    r = requests.post(f"{BASE}/projects/{PROJECT}:test", headers=h, data=json.dumps(body), timeout=60)
    if not r.ok:
        return None, f"HTTP {r.status_code}: {r.text[:600]}"
    js = r.json()
    hard = [i for i in js.get("issues", []) if i.get("severity") == "ERROR"]
    if hard:
        return None, "编译错误: " + json.dumps(hard, ensure_ascii=False)[:800]
    return [x.get("state") for x in js.get("testResults", [])], None


def req(uid, path, method="get", data=None):
    r = {
        "auth": {"uid": uid},
        "path": f"/databases/(default)/documents/{path}",
        "method": method,
    }
    if data:
        r["resource"] = {"data": data}
    return r


print("===== A. 只有 quests 段，没有兜底段 =====")
a = (
    HEAD
    + """
    match /apps/reachly/{collection}/{docId} {
      match /quests/{questId} {
        allow read: if request.auth != null;
      }
      allow read, write: if false;
    }
"""
    + TAIL
)
states, err = call(a, [{"expectation": "ALLOW", "request": req("U1", "apps/reachly/quests/daily_hello"), "functionMocks": []}])
print("  ", states, err)

print("\n===== B. quests 段 + 内层兜底 match /{document=**} =====")
b = (
    HEAD
    + """
    match /apps/reachly/{collection}/{docId} {
      match /quests/{questId} {
        allow read: if request.auth != null;
      }
      match /{document=**} {
        allow read, write: if false;
      }
    }
"""
    + TAIL
)
states, err = call(b, [{"expectation": "ALLOW", "request": req("U1", "apps/reachly/quests/daily_hello"), "functionMocks": []}])
print("  ", states, err)

print("\n===== C. 用 docId.matches 校验前缀 =====")
c = (
    HEAD
    + """
    match /apps/reachly/{collection}/{docId} {
      match /call_records/{callId} {
        allow read, create: if request.auth != null
                           && docId.matches(request.auth.uid + '_.*');
      }
      allow read, write: if false;
    }
"""
    + TAIL
)
cases = [
    {"expectation": "ALLOW", "request": req("U1", "apps/reachly/call_records/U1_abc"), "functionMocks": []},
    {"expectation": "DENY", "request": req("U1", "apps/reachly/call_records/U2_abc"), "functionMocks": []},
]
states, err = call(c, cases)
print("   U1 读写自己的 →", states[0] if states else None, "| U1 写别人的 →", states[1] if states else None, err)

print("\n===== D. quests 段只读、外面通用块用 appId 条件放行 =====")
d = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /apps/{appId}/{collection}/{docId} {
      allow read: if request.auth != null
                  && appId != 'babybloom'
                  && appId != 'reachly';
      allow write: if false;
    }
    match /apps/reachly/{collection}/{docId} {
      match /quests/{questId} {
        allow read: if request.auth != null;
      }
      allow read, write: if false;
    }
  }
}
"""
states, err = call(d, [{"expectation": "ALLOW", "request": req("U1", "apps/reachly/quests/daily_hello"), "functionMocks": []}])
print("  ", states, err)

print("\n===== E. 复现：完整 reachly 段（含所有子段+内层兜底）读 quests =====")
e = (
    HEAD
    + """
    match /apps/reachly/{collection}/{docId} {
      match /quests/{questId} {
        allow read: if request.auth != null;
        allow write: if false;
      }
      match /achievements/{achievementId} {
        allow read: if request.auth != null;
        allow write: if false;
      }
      match /user_stats/{userId} {
        allow read, write: if request.auth != null
                          && request.auth.uid == userId
                          && docId == request.auth.uid;
      }
      match /user_achievements/{achId} {
        allow read, write: if request.auth != null
                          && docId.matches(request.auth.uid + '_.*');
      }
      match /{document=**} {
        allow read, write: if false;
      }
    }
"""
    + TAIL
)
cases = [
    {"expectation": "ALLOW", "request": req("U1", "apps/reachly/quests/daily_hello"), "functionMocks": []},
    {"expectation": "ALLOW", "request": req("U1", "apps/reachly/achievements/bond_10"), "functionMocks": []},
    {"expectation": "ALLOW", "request": req("U1", "apps/reachly/user_stats/U1"), "functionMocks": []},
    {"expectation": "DENY", "request": req("U1", "apps/reachly/user_stats/U2"), "functionMocks": []},
    {"expectation": "ALLOW", "request": req("U1", "apps/reachly/user_achievements/U1_first_light"), "functionMocks": []},
    {"expectation": "DENY", "request": req("U1", "apps/reachly/user_achievements/U2_first_light"), "functionMocks": []},
]
states, err = call(e, cases)
labels = [
    "读 quests (期望 ALLOW)",
    "读 achievements (期望 ALLOW)",
    "读自己 user_stats (期望 ALLOW)",
    "读别人 user_stats (期望 DENY)",
    "写自己成就进度 (期望 ALLOW)",
    "写别人成就进度 (期望 DENY)",
]
if states:
    for lb, st in zip(labels, states):
        print(f"   {st:8s} | {lb}")
else:
    print("  ", err)
