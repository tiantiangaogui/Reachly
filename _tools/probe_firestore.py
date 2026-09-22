"""勘察 emouse-b2ee7 的 Firestore 现状（只读）。"""

import json
import sys

import firebase_admin
from firebase_admin import credentials, firestore

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"

if not firebase_admin._apps:
    firebase_admin.initialize_app(credentials.Certificate(CRED))

db = firestore.client()


def dump(path, limit=5):
    print(f"\n===== {path} =====")
    try:
        docs = list(db.collection(path).limit(limit).stream())
        print(f"  count(sample) = {len(docs)}")
        for d in docs:
            data = d.to_dict() or {}
            keys = list(data.keys())
            print(f"  - {d.id}: keys={keys}")
    except Exception as e:  # noqa: BLE001
        print(f"  ERROR: {type(e).__name__}: {e}")


print("===== 顶层集合 =====")
for c in db.collections():
    print("  ", c.id)

dump("apps")
dump("apps/reachly/quests")
dump("apps/reachly/achievements")

print("\n===== apps/reachly 元数据文档 =====")
meta = db.document("apps/reachly").get()
print("exists:", meta.exists)
if meta.exists:
    print(json.dumps(meta.to_dict(), ensure_ascii=False, indent=2)[:800])

print("\n===== 现有规则 =====")
try:
    import google.auth
    import google.auth.transport.requests
    import requests

    scopes = ["https://www.googleapis.com/auth/cloud-platform"]
    creds_obj = credentials.Certificate(CRED)
    from google.oauth2 import service_account

    sa = service_account.Credentials.from_service_account_file(CRED, scopes=scopes)
    sa.refresh(google.auth.transport.requests.Request())
    url = "https://firebaserules.googleapis.com/v1/projects/emouse-b2ee7/releases"
    r = requests.get(url, headers={"Authorization": f"Bearer {sa.token}"}, timeout=30)
    print("releases status:", r.status_code)
    if r.ok:
        for rel in r.json().get("releases", []):
            print("  release:", rel.get("name"), "->", rel.get("rulesetName"))
        ruleset = r.json()["releases"][0]["rulesetName"]
        r2 = requests.get(
            f"https://firebaserules.googleapis.com/v1/{ruleset}",
            headers={"Authorization": f"Bearer {sa.token}"},
            timeout=30,
        )
        if r2.ok:
            for f in r2.json().get("source", {}).get("files", []):
                print("\n----- rules file:", f.get("name"))
                print(f.get("content", "")[:4000])
except Exception as e:  # noqa: BLE001
    print("rules ERROR:", type(e).__name__, e)

sys.exit(0)
