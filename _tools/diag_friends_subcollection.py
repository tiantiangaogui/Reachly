"""用 firebaserules :test 端点验证诊断：
  `match /apps/reachly/users/{userId} { allow write: if userId == uid }`
  是否覆盖子集合 `users/{uid}/friends/{friendId}`？

预期：不覆盖。子集合文档需要自己的 match 块，否则写入被拒。
"""
from __future__ import annotations

import json
import os
import urllib.request

import google.auth
import google.auth.transport.requests

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
PROJECT = "emouse-b2ee7"

os.environ["GOOGLE_APPLICATION_CREDENTIALS"] = CRED
os.environ["HTTPS_PROXY"] = "http://127.0.0.1:7897"

UID = "USER_A"

RULESET = """
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    // 当前线上写法：只有 users/{userId} 的文档级授权
    match /apps/reachly/users/{userId} {
      allow read, write: if request.auth != null
                        && userId == request.auth.uid;
    }
  }
}
"""


def token() -> str:
    creds, _ = google.auth.default(
        scopes=["https://www.googleapis.com/auth/cloud-platform"]
    )
    creds.refresh(google.auth.transport.requests.Request())
    return creds.token


def main() -> None:
    tk = token()
    cases = [
        {
            "description": "写 users/{uid}/friends/{friendId} 子集合文档（诊断目标）",
            "expectation": "DENY",
            "request": {
                "auth": {"uid": UID, "token": {"sub": UID}},
                "method": "create",
                "path": f"/databases/(default)/documents/apps/reachly/users/{UID}/friends/f_tom",
                "resource": {"data": {"id": "f_tom", "name": "Tom"}},
            },
        },
        {
            "description": "读 users/{uid}/friends/{friendId} 子集合文档",
            "expectation": "DENY",
            "request": {
                "auth": {"uid": UID, "token": {"sub": UID}},
                "method": "get",
                "path": f"/databases/(default)/documents/apps/reachly/users/{UID}/friends/f_tom",
            },
        },
        {
            "description": "写 users/{uid} 文档本身（对照组，应放行）",
            "expectation": "ALLOW",
            "request": {
                "auth": {"uid": UID, "token": {"sub": UID}},
                "method": "create",
                "path": f"/databases/(default)/documents/apps/reachly/users/{UID}",
                "resource": {"data": {"x": 1}},
            },
        },
    ]

    body = json.dumps({
        "source": {"files": [{"name": "firestore.rules", "content": RULESET}]},
        "testSuite": {"testCases": cases},
    }).encode()

    req = urllib.request.Request(
        f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}:test",
        data=body,
        headers={
            "Authorization": f"Bearer {tk}",
            "Content-Type": "application/json",
            "x-goog-user-project": PROJECT,
        },
    )
    with urllib.request.urlopen(req, timeout=60) as r:
        out = json.loads(r.read())

    print(f"{'期望':<8} {'实际':<8} 结论   用例")
    print("-" * 88)
    ok = 0
    for rep in out.get("testResults", []):
        state = rep.get("state", "?")
        idx = rep.get("testCase", {}).get("description", "")
        idx = idx or cases[rep.get("testCase", {}).get("index", 0) if False else 0]
        print(f"{'':<8} {state:<8}")
    print("\n原始返回:")
    print(json.dumps(out, ensure_ascii=False, indent=2)[:2000])


if __name__ == "__main__":
    main()
