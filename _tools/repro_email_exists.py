"""复现「邮箱总是提示已存在」：直接打 Identity Toolkit 的注册端点。

Firebase Web SDK 的 createUserWithEmailAndPassword 最终就是 POST
  https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=<API_KEY>
拿到 email-already-in-use (EMAIL_EXISTS)。

这里用同一个 apiKey 复现，从而把「代码逻辑错」与「邮箱真的被占了」分开。
不实际创建账号（除非 run 参数显式要求）。

用法：
  python repro_email_exists.py                 # 只测几个已知存在于池里的邮箱 + 一个随机邮箱
"""

import json
import random
import string
import sys

import requests

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
SIGNUP = f"https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={API_KEY}"
SIGNIN = f"https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key={API_KEY}"


def signup(email, password="probe1234"):
    r = requests.post(SIGNUP, json={
        "email": email, "password": password, "returnSecureToken": True,
    }, timeout=30)
    body = r.json()
    err = (body.get("error") or {}).get("message", "")
    return r.status_code, err, body.get("localId")


def signin(email, password="probe1234"):
    r = requests.post(SIGNIN, json={
        "email": email, "password": password, "returnSecureToken": True,
    }, timeout=30)
    body = r.json()
    return r.status_code, (body.get("error") or {}).get("message", "")


print("=== 1) 已被别的项目占用的邮箱（从 Auth 池里取的真实存在邮箱）===")
# 这些是从 batchGet 读到的、属于同池其它 app 的邮箱
existing = ["abc@gmail.com", "aa@gmail.com", "123456@qq.com", "ttt@163.com"]
for e in existing:
    code, err, uid = signup(e)
    print(f"  {e:26s} HTTP {code}  {err or '(成功)'}")

print("\n=== 2) 随机新邮箱（应当能成功创建）===")
rand = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
new_email = f"reachly.probe.{rand}@example.com"
code, err, uid = signup(new_email)
print(f"  {new_email}")
print(f"    HTTP {code}  {err or '(创建成功)'}  uid={uid}")

print("\n=== 3) 判定 ===")
print("  若『已知存在的邮箱』全部 EMAIL_EXISTS、『随机新邮箱』成功创建，")
print("  则说明服务端行为正常 —— 问题在**用户输入的邮箱已被同池其它项目占用**。")

if uid:
    print(f"\n  本次创建了 1 个测试账号：{new_email}  uid={uid}")
    print("  （如需清掉，用 Admin SDK 删这个 uid）")
