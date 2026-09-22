"""只读探针：把最近的 calls 文档拉出来，看「挂断有没有写进服务端」。

判断方式：
  - status 停在 accepted / ringing，且没有 endedBy  → 写入侧失败（A 那一端根本没写成）
  - status = ended 且 endedBy 非空                  → 写入侧成功，问题在 B 的订阅/收尾

不改任何数据，纯 GET。
"""

import json
import sys

import requests
from google.oauth2 import service_account
import google.auth.transport.requests as tr

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
PROJECT = "emouse-b2ee7"
NS = "reachly"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
PROXY = {"http": "http://127.0.0.1:7897", "https": "http://127.0.0.1:7897"}


def make_headers():
    c = service_account.Credentials.from_service_account_file(
        CRED, scopes=["https://www.googleapis.com/auth/datastore"]
    )
    c.refresh(tr.Request())
    return {"Authorization": f"Bearer {c.token}"}


def to_py(fields):
    out = {}
    for k, v in (fields or {}).items():
        if "stringValue" in v:
            out[k] = v["stringValue"]
        elif "integerValue" in v:
            out[k] = int(v["integerValue"])
        elif "booleanValue" in v:
            out[k] = v["booleanValue"]
        elif "arrayValue" in v:
            out[k] = [to_py({"x": x})["x"] for x in v["arrayValue"].get("values", [])]
        elif "mapValue" in v:
            out[k] = to_py(v["mapValue"].get("fields", {}))
        elif "timestampValue" in v:
            out[k] = v["timestampValue"]
        elif "nullValue" in v:
            out[k] = None
        else:
            out[k] = None
    return out


H = make_headers()


def get(url):
    try:
        return requests.get(url, headers=H, timeout=40)
    except requests.exceptions.ProxyError:
        return requests.get(url, headers=H, timeout=40, proxies={"http": None, "https": None})


print("=" * 78)
print("拉取最近的 calls 文档")
print("=" * 78)
r = get(f"{BASE}/apps/{NS}/calls?pageSize=300")
if r.status_code != 200:
    print(f"取列表失败 HTTP {r.status_code}: {r.text[:300]}")
    sys.exit(1)

docs = r.json().get("documents", [])
print(f"共 {len(docs)} 份通话文档\n")


def ts_of(d):
    return d.get("createdAt") or ""


rows = []
for d in docs:
    doc = to_py(d.get("fields", {}))
    doc["_id"] = d["name"].split("/")[-1]
    rows.append(doc)
rows.sort(key=ts_of, reverse=True)

print(f"{'#':>3} {'status':<10} {'endedBy':<12} {'reason':<10} "
      f"{'caller':<12} {'callee':<12} {'createdAt':<22}")
print("-" * 100)
for i, c in enumerate(rows[:40], 1):
    print(f"{i:>3} {str(c.get('status')):<10} "
          f"{str(c.get('endedBy') or '-')[:11]:<12} "
          f"{str(c.get('endedReason') or '-')[:9]:<10} "
          f"{str(c.get('callerId'))[:11]:<12} "
          f"{str(c.get('calleeId'))[:11]:<12} "
          f"{str(c.get('createdAt') or '-')[:21]:<22}")

# 统计
from collections import Counter
cnt = Counter(str(c.get("status")) for c in rows)
print()
print("状态分布：", dict(cnt))

terminal = {"ended", "declined", "cancelled", "timeout"}
acc = [c for c in rows if c.get("status") == "accepted"]
end = [c for c in rows if c.get("status") in terminal]
print()
print(f"accepted（还挂在通话中，可能没写成终态）：{len(acc)}")
print(f"终态：{len(end)}")
if acc:
    print()
    print("⚠️ 停在 accepted 的文档（最可疑）：")
    for c in acc[:15]:
        print(f"   {c['_id']}  endedBy={c.get('endedBy')!r}  "
              f"updatedAt={c.get('updatedAt')}")
if end:
    print()
    print("终态文档里 endedBy 是否有值：")
    empty = [c["_id"] for c in end if not c.get("endedBy")]
    print(f"   endedBy 为空的有 {len(empty)} 份 {empty[:5]}")

# 打印最近一份的完整字段，便于核对 uid 与 participants
if rows:
    print()
    print("=" * 78)
    print("最近一份文档的全部字段")
    print("=" * 78)
    print(json.dumps(rows[0], ensure_ascii=False, indent=2))
