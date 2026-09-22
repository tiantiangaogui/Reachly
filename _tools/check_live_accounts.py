"""检查线上邮箱测试注册的账号是否真的在 Firestore 落库 + 拿到邀请码。

上一轮浏览器验证已经证明「注册成功并走到年龄门」，但那只说明 Firebase Auth
建了账号。真正要证的是**数据层**：
  users/{uid}          有 nickname + inviteCode
  invite_codes/{code}  索引反过来指回 uid

没有这两条，「用邀请码加好友」就是空中楼阁。

用 REST（本机 gRPC 被中断），只读，不做任何写入或清理 ——
这些是真实注册产生的账号，留给用户自己用。
"""

import requests
from google.oauth2 import service_account

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
PROJECT = "emouse-b2ee7"
NS = "reachly"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"

_cred = service_account.Credentials.from_service_account_file(
    CRED, scopes=["https://www.googleapis.com/auth/datastore"]
)


def headers():
    import google.auth.transport.requests

    _cred.refresh(google.auth.transport.requests.Request())
    return {"Authorization": f"Bearer {_cred.token}"}


def to_python(fields):
    out = {}
    for k, v in (fields or {}).items():
        if "stringValue" in v:
            out[k] = v["stringValue"]
        elif "integerValue" in v:
            out[k] = int(v["integerValue"])
        elif "booleanValue" in v:
            out[k] = v["booleanValue"]
        elif "arrayValue" in v:
            out[k] = [to_python({"x": x})["x"] for x in v["arrayValue"].get("values", [])]
        elif "mapValue" in v:
            out[k] = to_python(v["mapValue"].get("fields", {}))
        else:
            out[k] = None
    return out


def list_collection(name):
    r = requests.get(f"{BASE}/apps/{NS}/{name}", headers=headers(), timeout=30)
    if r.status_code == 404:
        return []
    r.raise_for_status()
    return [
        {"_id": d["name"].split("/")[-1], **to_python(d.get("fields", {}))}
        for d in r.json().get("documents", [])
    ]


print("=== apps/reachly/users ===")
users = list_collection("users")
print(f"共 {len(users)} 条")
for u in users:
    print(f"  uid={u.get('uid')}  nickname={u.get('nickname')!r}  "
          f"inviteCode={u.get('inviteCode')!r}  email={u.get('email')!r}")

print("\n=== apps/reachly/invite_codes ===")
codes = list_collection("invite_codes")
print(f"共 {len(codes)} 条")
for c in codes:
    print(f"  code={c.get('code') or c.get('_id')}  ->  uid={c.get('uid')}")

print("\n=== apps/reachly/friendships ===")
fr = list_collection("friendships")
print(f"共 {len(fr)} 条")
for f in fr:
    print(f"  {f.get('_id')}  members={f.get('members')}  names={f.get('names')}")

# 一致性交叉校验
print("\n=== 交叉校验 ===")
user_codes = {u.get("inviteCode") for u in users if u.get("inviteCode")}
index_codes = {c.get("code") or c.get("_id") for c in codes}
print(f"users 侧邀请码：{sorted(user_codes)}")
print(f"索引侧邀请码：{sorted(index_codes)}")
missing = user_codes - index_codes
orphan = index_codes - user_codes
print(f"  {'PASS' if not missing else 'FAIL'} | 每个用户档案的邀请码都有对应索引"
      + (f"  缺：{missing}" if missing else ""))
print(f"  {'PASS' if not orphan else 'FAIL'} | 索引没有指向不存在用户的孤儿"
      + (f"  孤儿：{orphan}" if orphan else ""))

# 校验索引指向的 uid 确实是该用户
uid_by_code = {u.get("inviteCode"): u.get("uid") for u in users if u.get("inviteCode")}
mismatch = []
for c in codes:
    code = c.get("code") or c.get("_id")
    if uid_by_code.get(code) and uid_by_code[code] != c.get("uid"):
        mismatch.append((code, c.get("uid"), uid_by_code[code]))
print(f"  {'PASS' if not mismatch else 'FAIL'} | 索引指向的 uid 与档案一致"
      + (f"  不一致：{mismatch}" if mismatch else ""))
