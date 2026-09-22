"""确认 invite_codes create 403 的成因是否是 `get(users/{uid})` 求值失败。

假设：新注册账号在写 invite_codes 时，`users/{uid}` 文档还不存在（或还没有
nickname 字段），于是 create 条件里的
    request.resource.data.nickname == get(...users/$(auth.uid)).data.nickname
求值报错 → 规则整体判拒 → 403。

分三个变量逐一验证（每个假设单独打一发）：
  V1  不写 nickname 字段        → 若 200，说明问题就出在 get() 那条比较
  V2  先建 users/{uid} 带 nickname，再写码带同名 → 若 200，确认是 users 文档缺失
  V3  users/{uid} 有 nickname，但码里写**不同**的昵称 → 预期 403（防冒充仍生效）
  V4  码的 code 字段与 documentId 不一致 → 预期 403（那条约束还在）
"""
import random
import string

import requests

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
DOCS = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"
s = requests.Session()
ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


def sign_up(tag):
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    email = f"reachly.ic.{tag}.{tail}@example.com"
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": email, "password": "Probe!23456", "returnSecureToken": True}, timeout=30)
    b = r.json()
    if "idToken" not in b:
        raise SystemExit(f"signUp 失败：{b}")
    return {"uid": b["localId"], "token": b["idToken"], "email": email}


def h(t):
    return {"Authorization": f"Bearer {t}", "Content-Type": "application/json"}


def new_code(**kw):
    code = "".join(random.choice(ALPHABET) for _ in range(6))
    fields = {"code": {"stringValue": kw.pop("_code", code)}}
    for k, v in kw.items():
        if k == "nickname":
            fields[k] = {"stringValue": v}
        elif k == "uid":
            fields[k] = {"stringValue": v}
    return code, {"fields": fields}


def create_code(user, code, fields):
    r = s.post(f"{DOCS}/apps/{NS}/invite_codes", headers=h(user["token"]),
               params={"documentId": code}, json=fields, timeout=30)
    return r.status_code, r.text[:220]


def ensure_user_doc(user, nickname):
    body = {"fields": {"nickname": {"stringValue": nickname},
                       "email": {"stringValue": user["email"]}}}
    r = s.patch(f"{DOCS}/apps/{NS}/users/{user['uid']}", headers=h(user["token"]),
                json=body, timeout=30)
    return r.status_code, r.text[:160]


print("=" * 72)
U = sign_up("ic")
print(f"uid={U['uid']}")
print()

# --- V0 基线：完全复刻客户端首次写码（无 users 文档，带 nickname）---
c, f = new_code(uid=U["uid"], nickname="Nick0")
st, txt = create_code(U, c, f)
print(f"V0 无 users 文档 + 带 nickname        → HTTP {st}   code={c}")
if st != 200:
    print(f"     {txt}")

# --- V1 不写 nickname 字段 ---
c, f = new_code(**{"uid": U["uid"]})
st, txt = create_code(U, c, f)
print(f"V1 无 users 文档 + 不带 nickname      → HTTP {st}   code={c}")
if st != 200:
    print(f"     {txt}")

# --- 建 users/{uid}，带 nickname ---
st, txt = ensure_user_doc(U, "NickUser")
print(f"\n写入 users/{U['uid'][:12]}... nickname=NickUser → HTTP {st}")
if st != 200:
    print(f"     {txt}")

# --- V2 users 文档存在 + 码里昵称一致（预期 200）---
c, f = new_code(uid=U["uid"], nickname="NickUser")
st, txt = create_code(U, c, f)
print(f"V2 users 存在 + 昵称一致              → HTTP {st}   code={c}   （预期 200）")
if st != 200:
    print(f"     {txt}")

# --- V3 users 文档存在 + 码里昵称不一致（预期 403，防冒充）---
c, f = new_code(uid=U["uid"], nickname="Imposter")
st, txt = create_code(U, c, f)
print(f"V3 users 存在 + 昵称冒充              → HTTP {st}   code={c}   （预期 403）")

# --- V4 code 字段 != documentId（预期 403）---
c2, f = new_code(uid=U["uid"], nickname="NickUser", _code="AAAAAA")
st, txt = create_code(U, c2, f)
print(f"V4 code 字段与 docId 不一致           → HTTP {st}   code={c2}   （预期 403）")

# --- V5 uid 写成别人（预期 403）---
c, f = new_code(uid="someoneElseUid1234567890", nickname="NickUser")
st, txt = create_code(U, c, f)
print(f"V5 uid 不是自己                       → HTTP {st}   code={c}   （预期 403）")

print()
print("=" * 72)
print("结论要看 V0/V1 与 V2 的对比：")
print("  V0=403 且 V1=200              → 元凶是 `get(users/{uid})` 那条昵称比较")
print("  V0=403 且 V1=403，V2=200      → 元凶是 users 文档缺失（更本质）")
print("  V0=200                        → 该路径本身没问题，需另找 E2E 失败原因")
