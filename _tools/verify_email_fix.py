"""验证修复逻辑：模拟 EmailAuth.register 的补偿路径。

修复后 register 遇到 EMAIL_EXISTS 会尝试用同一凭据登录。
这里直接对真实后端验证这个策略成立：

  1. 先建一个账号（随机邮箱，保证成功）
  2. 再次 register（同邮箱同密码）→ 应得到 EMAIL_EXISTS
  3. 换成 signIn（同邮箱同密码）→ 应成功   ← 这就是补偿路径的依据
  4. signIn 用错误密码 → 应失败，从而不会把别人的账号登进来

第 3、4 条一起证明：**「已存在 + 密码对」等价于「自己的账号」这个推断是安全的**。
"""

import random
import string
import sys

import requests

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
SIGNUP = f"https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={API_KEY}"
SIGNIN = f"https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key={API_KEY}"


def call(url, email, password):
    r = requests.post(url, json={
        "email": email, "password": password, "returnSecureToken": True,
    }, timeout=30)
    b = r.json()
    return (b.get("error") or {}).get("message", ""), b.get("localId"), b.get("idToken")


rand = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
email = f"reachly.comp.{rand}@example.com"
PW = "probe1234"
WRONG = "wrongpass999"

results = []

print(f"测试邮箱：{email}\n")

print("步骤 1：首次注册")
err, uid, _ = call(SIGNUP, email, PW)
ok1 = err == "" and uid
results.append(("首次注册成功", bool(ok1)))
print(f"  {err or '(成功)'}  uid={uid}")

print("\n步骤 2：再次注册同邮箱（预期 EMAIL_EXISTS）")
err2, _, _ = call(SIGNUP, email, PW)
ok2 = err2 == "EMAIL_EXISTS"
results.append(("重复注册得到 EMAIL_EXISTS", ok2))
print(f"  {err2}")

print("\n步骤 3：改用 signIn，同邮箱同密码（补偿路径，预期成功）")
err3, uid3, tok3 = call(SIGNIN, email, PW)
ok3 = err3 == "" and uid3 == uid
results.append(("已存在 + 密码正确 → 能登进去（补偿成立）", bool(ok3)))
print(f"  {err3 or '(成功)'}  uid={uid3}  与首次一致={uid3 == uid}")

print("\n步骤 4：signIn 用错误密码（预期失败，确保不会登进别人的号）")
err4, _, _ = call(SIGNIN, email, WRONG)
ok4 = err4 != ""
results.append(("密码错误 → 登录失败（补偿不会越权）", ok4))
print(f"  {err4}")

print("\n=== 结果 ===")
for label, ok in results:
    print(f"  {'PASS' if ok else 'FAIL'} | {label}")
passed = sum(1 for _, ok in results if ok)
print(f"\n{passed}/{len(results)} 通过")

# 清理
from google.oauth2 import service_account
import google.auth.transport.requests

c = service_account.Credentials.from_service_account_file(
    r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json",
    scopes=["https://www.googleapis.com/auth/identitytoolkit"],
)
c.refresh(google.auth.transport.requests.Request())
r = requests.post(
    "https://identitytoolkit.googleapis.com/v1/projects/emouse-b2ee7/accounts:delete",
    headers={"Authorization": f"Bearer {c.token}", "Content-Type": "application/json"},
    json={"localId": uid}, timeout=30,
)
print(f"\n清理测试账号：HTTP {r.status_code}")

sys.exit(0 if passed == len(results) else 1)
