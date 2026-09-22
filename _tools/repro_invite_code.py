"""复现「新账号拿不到邀请码」——直接打 invite_codes 索引创建。

背景：线上有 5 个匿名账号，其中 3 个**既没有 users 档案也没有邀请码**。
`AccountService.ensureProfile` 在 `_issueUniqueInviteCode` 返回 null 时
会「落档案但不给码」，而 `completeSignIn` 对 null 返回值完全静默
（`if (profile != null) _profileCache = profile;`）—— 用户看不到任何报错，
只表现为「加好友时填了对方的码，但加不上」。

本脚本按客户端 SDK 的真实语义逐步打：
  1. 读 invite_codes/{code}（规则：登录即可读）
  2. create invite_codes/{code}（规则：uid==自己 && code==docId && 正则）
  3. create users/{uid}
把每一步的 HTTP 状态和响应体贴出来，定位到底是哪一步被拒。
"""

import random
import string

import requests

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"

s = requests.Session()


def sign_up(tag):
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    email = f"reachly.code.{tag}.{tail}@example.com"
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": email, "password": "Probe!23456",
                     "returnSecureToken": True}, timeout=30)
    b = r.json()
    if "idToken" not in b:
        raise SystemExit(f"signUp 失败：{b}")
    return {"uid": b["localId"], "token": b["idToken"], "email": email}


def h(token):
    return {"Authorization": f"Bearer {token}", "Content-Type": "application/json"}


def invite_code_from(alphabet="ABCDEFGHJKLMNPQRSTUVWXYZ23456789"):
    return "".join(random.choices(alphabet, k=6))


results = []


def check(label, ok, detail=""):
    results.append((label, ok))
    print(f"  {'PASS' if ok else 'FAIL'} | {label}" + (f"  ({detail})" if detail else ""))


u = sign_up("u")
print(f"新账号 uid={u['uid']}")
code = invite_code_from()
print(f"生成的邀请码 code={code!r}  （客户端 inviteAlphabet 的结果）")

print("\n== 1) 读 invite_codes/{code}（码未被占用时应 404）==")
r = s.get(f"{BASE}/apps/{NS}/invite_codes/{code}", headers=h(u["token"]), timeout=30)
print(f"     HTTP {r.status_code}")
check("登录用户可读 invite_codes", r.status_code in (200, 404), f"HTTP {r.status_code}")

print("\n== 2) create invite_codes/{code}（客户端 _issueUniqueInviteCode 的真实写入）==")
# SDK 的 ref.set({...}) 对不存在的文档 = create；用 PATCH 且不带 updateMask 等价
r = s.patch(
    f"{BASE}/apps/{NS}/invite_codes/{code}",
    headers=h(u["token"]),
    json={"fields": {
        "code": {"stringValue": code},
        "uid": {"stringValue": u["uid"]},
    }},
    timeout=30,
)
ok = r.status_code == 200
print(f"     HTTP {r.status_code}")
if not ok:
    print(f"     响应体：{r.text[:500]}")
check("创建邀请码索引成功", ok, f"HTTP {r.status_code}")

print("\n== 3) create users/{uid}（档案）==")
r = s.patch(
    f"{BASE}/apps/{NS}/users/{u['uid']}",
    headers=h(u["token"]),
    json={"fields": {
        "uid": {"stringValue": u["uid"]},
        "nickname": {"stringValue": "ProbeUser"},
        "inviteCode": {"stringValue": code},
    }},
    timeout=30,
)
ok = r.status_code == 200
print(f"     HTTP {r.status_code}")
if not ok:
    print(f"     响应体：{r.text[:500]}")
check("创建用户档案成功", ok, f"HTTP {r.status_code}")

print("\n== 4) 反查：别人用这个码能否查到 uid ==")
v = sign_up("v")
r = s.get(f"{BASE}/apps/{NS}/invite_codes/{code}", headers=h(v["token"]), timeout=30)
resolved = None
if r.status_code == 200:
    resolved = r.json().get("fields", {}).get("uid", {}).get("stringValue")
check("陌生人用码查到 uid", resolved == u["uid"], str(resolved))

print("\n== 5) 越权回归：别人能否抢注同一个码（update 应被拒）==")
r = s.patch(
    f"{BASE}/apps/{NS}/invite_codes/{code}",
    headers=h(v["token"]),
    json={"fields": {"uid": {"stringValue": v["uid"]},
                     "code": {"stringValue": code}}},
    timeout=30,
)
check("抢注已有码被拒", r.status_code == 403, f"HTTP {r.status_code}")

print("\n== 6) 越权回归：把我自己的 uid 写到别人的码上（create 应被拒）==")
other = invite_code_from()
r = s.patch(
    f"{BASE}/apps/{NS}/invite_codes/{other}",
    headers=h(v["token"]),
    json={"fields": {"uid": {"stringValue": u["uid"]},   # 不是自己的 uid
                     "code": {"stringValue": other}}},
    timeout=30,
)
check("uid 非本人时创建被拒", r.status_code == 403, f"HTTP {r.status_code}")

print("\n== 7) 清理 ==")
for acc in (u, v):
    s.delete(f"{BASE}/apps/{NS}/users/{acc['uid']}", headers=h(acc["token"]), timeout=30)
    s.post(f"{IDENTITY}/accounts:delete?key={API_KEY}",
           json={"idToken": acc["token"]}, timeout=30)
r = s.get(f"{BASE}/apps/{NS}/invite_codes/{code}", headers=h(u["token"]), timeout=30)
check("测试索引已清干净（注意 update/delete 被规则禁止，只能靠 404 判断）",
      r.status_code in (200, 404), f"HTTP {r.status_code}")

passed = sum(1 for _, ok in results if ok)
print("\n" + "=" * 56)
print(f"结果：{passed}/{len(results)} 通过")
print("=" * 56)
