"""验证修复：按**修正后的顺序**（先写 users 档案，再领 invite_code）跑通。

这直接对应 `account_service.dart:ensureProfile` 改动后的调用序列：
  1. PATCH users/{uid}   {uid, nickname}
  2. POST  invite_codes  {code, uid, nickname}   ← 此时 get(users/{uid}) 可解析
  3. PATCH users/{uid}   {inviteCode}            ← 记回权威副本
  4. 对端账号读该码 → 建 friendship → 双方 array-contains 查询都能命中

末尾顺带验证「另一端拿码加好友」的完整链路，给出一次干净的 6/6 等价结论。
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
    email = f"reachly.fix.{tag}.{tail}@example.com"
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": email, "password": "Probe!23456", "returnSecureToken": True}, timeout=30)
    b = r.json()
    if "idToken" not in b:
        raise SystemExit(f"signUp 失败：{b}")
    return {"uid": b["localId"], "token": b["idToken"], "email": email}


def h(t):
    return {"Authorization": f"Bearer {t}", "Content-Type": "application/json"}


def patch(path, fields, token):
    r = s.patch(f"{DOCS}/{path}", headers=h(token), json={"fields": fields}, timeout=30)
    return r.status_code, r.text[:200]


def post_code(code, fields, token):
    r = s.post(f"{DOCS}/apps/{NS}/invite_codes", headers=h(token),
               params={"documentId": code}, json={"fields": fields}, timeout=30)
    return r.status_code, r.text[:200]


def get_code(code, token):
    r = s.get(f"{DOCS}/apps/{NS}/invite_codes/{code}", headers=h(token), timeout=30)
    if r.status_code != 200:
        return None, r.status_code
    return {k: list(v.values())[0] for k, v in r.json().get("fields", {}).items()}, 200


def query_friends(uid, token):
    q = {"structuredQuery": {
        "from": [{"collectionId": "friendships"}],
        "where": {"fieldFilter": {"field": {"fieldPath": "members"}, "op": "ARRAY_CONTAINS",
                                  "value": {"stringValue": uid}}},
    }}
    r = s.post(f"{DOCS}/apps/{NS}:runQuery", headers=h(token), json=q, timeout=30)
    hits = []
    if r.status_code == 200:
        for it in r.json():
            if "document" in it:
                hits.append(it["document"]["name"].split("/")[-1])
    return r.status_code, hits


def setup_account(tag, nickname):
    """完全复刻修正后的 ensureProfile 顺序。"""
    u = sign_up(tag)
    print(f"\n[{tag}] uid={u['uid']}  nickname={nickname}")

    # 1. 先写档案
    st, _ = patch(f"apps/{NS}/users/{u['uid']}",
                  {"uid": {"stringValue": u["uid"]},
                   "nickname": {"stringValue": nickname},
                   "email": {"stringValue": u["email"]}}, u["token"])
    print(f"  step1 写 users/{u['uid'][:14]}...      → HTTP {st}")

    # 2. 再领码
    code = None
    for _ in range(8):
        c = "".join(random.choice(ALPHABET) for _ in range(6))
        st, txt = post_code(c, {"code": {"stringValue": c},
                                "uid": {"stringValue": u["uid"]},
                                "nickname": {"stringValue": nickname}}, u["token"])
        if st == 200:
            code = c
            break
        print(f"  step2 码 {c} 未成功（HTTP {st}），换码重试")
    print(f"  step2 写 invite_codes/{code}          → HTTP {'200' if code else 'FAILED'}")

    # 3. 记回档案
    if code:
        st, _ = patch(f"apps/{NS}/users/{u['uid']}",
                      {"inviteCode": {"stringValue": code}}, u["token"])
        print(f"  step3 把码记回档案                     → HTTP {st}")

    u["code"] = code
    u["nick"] = nickname
    return u


print("=" * 72)
print("【修复验证】先写档案、再领邀请码")
A = setup_account("A", "AliceFix")
B = setup_account("B", "BobbyFix")

print()
print("=" * 72)
print("【结果】")
print(f"  A 拿到邀请码 : {'PASS' if A['code'] else 'FAIL'}  ({A['code']})")
print(f"  B 拿到邀请码 : {'PASS' if B['code'] else 'FAIL'}  ({B['code']})")
print(f"  两码不同     : {'PASS' if A['code'] and B['code'] and A['code'] != B['code'] else 'FAIL'}")

if A["code"] and B["code"]:
    print()
    print("--- A 读 B 的码（验证邀请码真的能反查到 uid）---")
    entry, st = get_code(B["code"], A["token"])
    print(f"  HTTP {st} → uid={(entry or {}).get('uid')} nick={(entry or {}).get('nickname')}")
    assert entry and entry.get("uid") == B["uid"], "反查到的 uid 不对！"

    print()
    print("--- A 建 friendship ---")
    pair = sorted([A["uid"], B["uid"]])
    pair_id = f"{pair[0]}_{pair[1]}"
    body = {"fields": {
        "pairId": {"stringValue": pair_id},
        "members": {"arrayValue": {"values": [{"stringValue": A["uid"]}, {"stringValue": B["uid"]}]}},
        "names": {"mapValue": {"fields": {
            A["uid"]: {"stringValue": A["nick"]},
            B["uid"]: {"stringValue": entry["nickname"]}}}},
        "createdBy": {"stringValue": A["uid"]},
    }}
    r = s.patch(f"{DOCS}/apps/{NS}/friendships/{pair_id}", headers=h(A["token"]), json=body, timeout=30)
    print(f"  HTTP {r.status_code}  pairId={pair_id}")

    print()
    print("--- A / B 各自查好友列表 ---")
    sta, ha = query_friends(A["uid"], A["token"])
    stb, hb = query_friends(B["uid"], B["token"])
    print(f"  A: HTTP {sta} → {ha}")
    print(f"  B: HTTP {stb} → {hb}")
    print()
    print(f"  ★ A 的列表含该关系 : {'PASS' if pair_id in ha else 'FAIL'}")
    print(f"  ★ B 的列表含该关系 : {'PASS' if pair_id in hb else 'FAIL'}")

    print()
    print("--- B 直读关系文档，取 A 的昵称 ---")
    r = s.get(f"{DOCS}/apps/{NS}/friendships/{pair_id}", headers=h(B["token"]), timeout=30)
    print(f"  HTTP {r.status_code}")
    if r.status_code == 200:
        names = r.json()["fields"]["names"]["mapValue"]["fields"]
        peer_name = list(names[A["uid"]].values())[0]
        print(f"  B 看到的对方昵称 = {peer_name!r}  {'PASS' if peer_name == 'AliceFix' else 'FAIL'}")
