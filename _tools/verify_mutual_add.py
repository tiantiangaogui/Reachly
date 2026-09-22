"""用「修正后的客户端顺序」建两个账号，然后**互相**用对方的码加好友。

这与 E2E 的区别是：这里我能看见每一步的 HTTP 真相。
要回答的是 E2E 里那个反常现象：
  - 单账号填**假码** → 立刻 "No one has that code"（onTap 正常）
  - 双账号填**真码** → 页面毫无反应（既不报错也没离开）
"毫无反应" 在客户端只有一种可能：`addFriendByCode` 返回了成功语义，
但关系**没建立**（或者建立了却查不到）。

所以重点验证两个环节：
  ① 对方的码能不能反查到 uid   ← 若这里是 null，客户端会返回 codeNotFound，会有报错
  ② friendship 写入能否成功     ← 若这里静默失败，就完全符合"毫无反应"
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
AL = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


def sign_up(tag):
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    email = f"reachly.mutual.{tag}.{tail}@example.com"
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": email, "password": "Probe!23456", "returnSecureToken": True}, timeout=30)
    b = r.json()
    if "idToken" not in b:
        raise SystemExit(f"signUp 失败：{b}")
    return {"uid": b["localId"], "token": b["idToken"], "email": email}


def h(t):
    return {"Authorization": f"Bearer {t}", "Content-Type": "application/json"}


def setup(tag, nickname):
    u = sign_up(tag)
    # 1. 先落档案
    s.patch(f"{DOCS}/apps/{NS}/users/{u['uid']}", headers=h(u["token"]),
            json={"fields": {"uid": {"stringValue": u["uid"]},
                             "nickname": {"stringValue": nickname}}}, timeout=30)
    # 2. 再领码
    code = None
    for _ in range(8):
        c = "".join(random.choice(AL) for _ in range(6))
        r = s.post(f"{DOCS}/apps/{NS}/invite_codes", headers=h(u["token"]),
                   params={"documentId": c},
                   json={"fields": {"code": {"stringValue": c},
                                    "uid": {"stringValue": u["uid"]},
                                    "nickname": {"stringValue": nickname}}}, timeout=30)
        if r.status_code == 200:
            code = c
            break
    # 3. 记回档案
    if code:
        s.patch(f"{DOCS}/apps/{NS}/users/{u['uid']}", headers=h(u["token"]),
                json={"fields": {"inviteCode": {"stringValue": code}}}, timeout=30)
    u["code"] = code
    u["nick"] = nickname
    return u


def lookup(code, token):
    r = s.get(f"{DOCS}/apps/{NS}/invite_codes/{code}", headers=h(token), timeout=30)
    if r.status_code != 200:
        return None, r.status_code, r.text[:150]
    f = r.json().get("fields", {})
    return {k: list(v.values())[0] for k, v in f.items()}, 200, ""


def add_by_code(self_u, code, token):
    """复刻 addFriendByCode：反查 → 探测 → 写入。"""
    entry, st, err = lookup(code, token)
    print(f"    反查 {code}: HTTP {st} uid={(entry or {}).get('uid')}")
    if not entry or not entry.get("uid"):
        return f"codeNotFound (HTTP {st} {err})"
    peer = entry["uid"]
    if peer == self_u["uid"]:
        return "selfCode"

    pair = sorted([self_u["uid"], peer])
    pair_id = f"{pair[0]}_{pair[1]}"

    # 存在性探测
    pr = s.get(f"{DOCS}/apps/{NS}/friendships/{pair_id}", headers=h(token), timeout=30)
    print(f"    存在性探测 HTTP {pr.status_code} (404=不存在，符合预期)")

    body = {"fields": {
        "pairId": {"stringValue": pair_id},
        "members": {"arrayValue": {"values": [{"stringValue": self_u["uid"]}, {"stringValue": peer}]}},
        "names": {"mapValue": {"fields": {
            self_u["uid"]: {"stringValue": self_u["nick"]},
            peer: {"stringValue": entry.get("nickname") or "Friend"}}}},
        "createdBy": {"stringValue": self_u["uid"]},
    }}
    w = s.patch(f"{DOCS}/apps/{NS}/friendships/{pair_id}", headers=h(token), json=body, timeout=30)
    print(f"    写入关系 HTTP {w.status_code} {'OK' if w.status_code == 200 else w.text[:200]}")
    return "added" if w.status_code == 200 else f"failed HTTP {w.status_code}"


def my_friends(uid, token):
    q = {"structuredQuery": {
        "from": [{"collectionId": "friendships"}],
        "where": {"fieldFilter": {"field": {"fieldPath": "members"}, "op": "ARRAY_CONTAINS",
                                  "value": {"stringValue": uid}}},
    }}
    r = s.post(f"{DOCS}/apps/{NS}:runQuery", headers=h(token), json=q, timeout=30)
    out = []
    if r.status_code == 200:
        for it in r.json():
            if "document" in it:
                d = it["document"]
                f = d.get("fields", {})
                names = {}
                if "names" in f:
                    names = {k: list(v.values())[0] for k, v in f["names"]["mapValue"]["fields"].items()}
                out.append({"pairId": d["name"].split("/")[-1], "names": names})
    return r.status_code, out


print("=" * 72)
A = setup("A", "AliceMutual")
B = setup("B", "BobbyMutual")
print(f"A: uid={A['uid']} code={A['code']}")
print(f"B: uid={B['uid']} code={B['code']}")
print()

print("[1] A 用 B 的码加 B")
r1 = add_by_code(A, B["code"], A["token"])
print(f"    → {r1}")
print()
print("[2] B 用 A 的码加 A")
r2 = add_by_code(B, A["code"], B["token"])
print(f"    → {r2}")
print()

print("[3] 双方好友列表")
sta, fa = my_friends(A["uid"], A["token"])
stb, fb = my_friends(B["uid"], B["token"])
print(f"    A: HTTP {sta} → {fa}")
print(f"    B: HTTP {stb} → {fb}")
print()
print(f"  ★ A 看到 B 的名字: {'PASS' if any('AliceMutual' not in (x['names'] or {}) and 'BobbyMutual' in (x['names'] or {}).values() for x in fa) else 'FAIL'}")
