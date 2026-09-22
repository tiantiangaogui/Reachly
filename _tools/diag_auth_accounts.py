"""诊断「邮箱总是提示已存在」：列出 Firebase Auth 里到底有哪些账号。

用户报「邮箱登陆的时候 总是显示邮箱已存在 无法创建登陆账号登陆」。
`email-already-in-use` 只会在 FirebaseAuth 真的存在该邮箱时抛出，所以先确认
Auth 侧到底有什么 —— 这一步能把「真重复」和「代码在说谎」分开。

用 Identity Toolkit REST（admin 凭据换 token 太绕，这里用 Admin SDK 的
auth 模块，它走 HTTPS 不受本机 gRPC 影响）。
"""

import json
import sys
from pathlib import Path

import requests
from google.oauth2 import service_account

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
PROJECT = "emouse-b2ee7"

if not Path(CRED).exists():
    sys.exit(f"找不到凭据：{CRED}")

_cred = service_account.Credentials.from_service_account_file(
    CRED,
    scopes=["https://www.googleapis.com/auth/identitytoolkit",
            "https://www.googleapis.com/auth/cloud-platform"],
)


def headers():
    import google.auth.transport.requests

    _cred.refresh(google.auth.transport.requests.Request())
    return {"Authorization": f"Bearer {_cred.token}", "Content-Type": "application/json"}


# 列出全部用户（含匿名）。分页拉全。
url = f"https://identitytoolkit.googleapis.com/v1/projects/{PROJECT}/accounts:batchGet?maxResults=200"
users = []
token = None
while True:
    u = url + (f"&pageToken={token}" if token else "")
    r = requests.get(u, headers=headers(), timeout=30)
    if r.status_code != 200:
        print(f"HTTP {r.status_code}  {r.text[:400]}")
        sys.exit(1)
    body = r.json()
    users.extend(body.get("users", []))
    token = body.get("nextPageToken")
    if not token:
        break

print(f"Firebase Auth 账号总数：{len(users)}\n")

with_email = []
anon = []
for u in users:
    local = u.get("localId", "")
    email = u.get("email", "")
    providers = u.get("providerUserInfo", [])
    pids = [p.get("providerId") for p in providers]
    created = u.get("createdAt")
    entry = (local, email, u.get("displayName", ""), pids, created)
    if email:
        with_email.append(entry)
    else:
        anon.append(entry)

print(f"=== 有邮箱的账号（{len(with_email)} 个）===")
for local, email, name, pids, created in with_email:
    print(f"  {email}")
    print(f"    uid={local}  name={name!r}  providers={pids}  createdAt={created}")

print(f"\n=== 匿名账号（{len(anon)} 个）===")
for local, email, name, pids, created in anon[:30]:
    print(f"  uid={local}  name={name!r}  providers={pids}  createdAt={created}")
if len(anon) > 30:
    print(f"  … 另有 {len(anon) - 30} 个")

# 按邮箱分组，看有没有同一邮箱多账号（重复注册的痕迹）
print("\n=== 邮箱去重检查 ===")
from collections import Counter

c = Counter(e.lower() for _, e, _, _, _ in with_email)
dup = {k: v for k, v in c.items() if v > 1}
print(f"  重复邮箱：{dup if dup else '无'}")

# 看邮箱提供商是否启用
print("\n=== 邮箱/密码提供商是否启用 ===")
r = requests.get(
    f"https://identitytoolkit.googleapis.com/v1/projects/{PROJECT}/config",
    headers=headers(), timeout=30,
)
if r.status_code == 200:
    cfg = r.json()
    print(f"  signupEnabled = {cfg.get('signupEnabled')}")
    print(f"  emailPassword 相关字段：")
    for k in ("emailPrivacyConfig", "passwordPolicyConfig"):
        if k in cfg:
            print(f"    {k} = {json.dumps(cfg[k], ensure_ascii=False)}")
else:
    print(f"  HTTP {r.status_code}  {r.text[:300]}")
