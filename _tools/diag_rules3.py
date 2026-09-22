"""最小对照实验：docId 在子段里到底绑定了什么？

实验 C 出现了诡异的反转：U1 写 U1_x 被拒、U1 写 U2_x 通过。
若 docId 在子段里被重绑定成子段的通配符（callId），
那么 docId.matches('U1_.*') 判断的就是 'U1_abc'.matches('U1_.*') ——
U1_abc 能匹配，U1_abc 应该 ALLOW 才对。反转说明 docId 拿到了别的值。

逐一验证 docId 在子段的实际值。
"""

import json

import google.auth.transport.requests
import requests
from google.oauth2 import service_account

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
PROJECT = "emouse-b2ee7"
BASE = "https://firebaserules.googleapis.com/v1"
SCOPES = ["https://www.googleapis.com/auth/cloud-platform"]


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
        return None, f"HTTP {r.status_code}: {r.text[:500]}"
    js = r.json()
    hard = [i for i in js.get("issues", []) if i.get("severity") == "ERROR"]
    if hard:
        return None, "编译错误 " + json.dumps(hard, ensure_ascii=False)[:600]
    return [x.get("state") for x in js.get("testResults", [])], None


def req(uid, path, method="get"):
    return {
        "auth": {"uid": uid},
        "path": f"/databases/(default)/documents/{path}",
        "method": method,
    }


print("===== 1. 子段里 docId 是父段变量还是子段通配符？=====")
# 如果 docId 仍指向 'U1_abc'，则两个判断都应通过
src1 = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /apps/reachly/{collection}/{docId} {
      match /call_records/{callId} {
        allow read: if docId == 'U1_abc';
        allow write: if callId == 'U1_abc';
      }
      allow read, write: if false;
    }
  }
}
"""
cases1 = [
    {"expectation": "ALLOW", "request": req("U1", "apps/reachly/call_records/U1_abc"), "functionMocks": []},
]
st, err = call(src1, cases1)
print("   docId=='U1_abc' AND callId=='U1_abc' → 期望 ALLOW")
print("   实际:", st, err)

print("\n===== 2. 分开测：只用 docId 判断 =====")
src2 = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /apps/reachly/{collection}/{docId} {
      match /call_records/{callId} {
        allow read: if docId == 'U1_abc';
      }
      allow read, write: if false;
    }
  }
}
"""
st, err = call(src2, cases1)
print("   docId=='U1_abc' → 期望 ALLOW, 实际:", st, err)

print("\n===== 3. 分开测：只用 callId 判断 =====")
src3 = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /apps/reachly/{collection}/{docId} {
      match /call_records/{callId} {
        allow read: if callId == 'U1_abc';
      }
      allow read, write: if false;
    }
  }
}
"""
st, err = call(src3, cases1)
print("   callId=='U1_abc' → 期望 ALLOW, 实际:", st, err)

print("\n===== 4. 子段 allow 是否被父段 if false 吃掉？（父段只有 write false）=====")
src4 = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /apps/reachly/{collection}/{docId} {
      match /quests/{questId} {
        allow read: if true;
      }
      allow write: if false;
    }
  }
}
"""
st, err = call(src4, [{"expectation": "ALLOW", "request": req("U1", "apps/reachly/quests/daily_hello"), "functionMocks": []}])
print("   期望 ALLOW, 实际:", st, err)

print("\n===== 5. 父段完全没有任何 allow，仅子段 =====")
src5 = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /apps/reachly/{collection}/{docId} {
      match /quests/{questId} {
        allow read: if true;
      }
    }
  }
}
"""
st, err = call(src5, [{"expectation": "ALLOW", "request": req("U1", "apps/reachly/quests/daily_hello"), "functionMocks": []}])
print("   期望 ALLOW, 实际:", st, err)

print("\n===== 6. 完全不嵌套：match /apps/reachly/quests/{questId} 直接用 =====")
src6 = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /apps/reachly/quests/{questId} {
      allow read: if true;
    }
  }
}
"""
st, err = call(src6, [{"expectation": "ALLOW", "request": req("U1", "apps/reachly/quests/daily_hello"), "functionMocks": []}])
print("   期望 ALLOW, 实际:", st, err)

print("\n===== 7. 直接用完整路径 + 通用块判 appId（不加 exclude）=====")
src7 = """rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /apps/{appId}/{collection}/{docId} {
      allow read: if request.auth != null;
    }
    match /apps/reachly/quests/{questId} {
      allow read: if request.auth != null;
      allow write: if false;
    }
  }
}
"""
st, err = call(src7, [{"expectation": "ALLOW", "request": req("U1", "apps/reachly/quests/daily_hello"), "functionMocks": []}])
print("   期望 ALLOW, 实际:", st, err)
