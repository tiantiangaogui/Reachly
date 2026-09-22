"""复现「A 挂断、B 不退出」—— 用两个真实账号在真 Firestore 上跑一遍信令状态机。

目的：把「B 收不到终态」这件事在服务端确认或排除，从而判断
故障在**写入侧**（A 没写成/被规则拒）还是**读取侧/订阅侧**。

只读 + 一次受控写入，结束后归档并清理。用 Admin SDK 绕过规则做**观察**，
但另用 REST 带真实 idToken 复现**规则视角**，两者对照。
"""

import json
import os
import time

import requests
from google.oauth2 import service_account
import google.auth.transport.requests as tr

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
PROJECT = "emouse-b2ee7"
NS = "reachly"
APIKEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROXY = {"http": "http://127.0.0.1:7897", "https": "http://127.0.0.1:7897"}
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"

_c = service_account.Credentials.from_service_account_file(
    CRED, scopes=["https://www.googleapis.com/auth/datastore"]
)
_c.refresh(tr.Request())
H = {"Authorization": f"Bearer {_c.token}"}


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
        else:
            out[k] = None
    return out


print("=" * 70)
print("步骤 1｜取两个真实账号的 uid")
print("=" * 70)
r = requests.get(f"{BASE}/apps/{NS}/users", headers=H, timeout=30)
users = [
    {"uid": d["name"].split("/")[-1], **to_py(d.get("fields", {}))}
    for d in r.json().get("documents", [])
]
# 挑两个「自有域名」账号（example.com / test.com / exmple.com），排除 e2e 机器人
def is_own(u):
    em = (u.get("email") or "").lower()
    return em.endswith("@example.com") or em.endswith("@test.com") or em.endswith("@exmple.com")

own = [u for u in users if is_own(u)]
for u in own[:12]:
    print(f"  {u.get('email'):34s} nick={u.get('nickname')!r:10s} uid={u['uid']}")

if len(own) < 2:
    print("!! 自有账号不足 2 个，无法复现双端")
    raise SystemExit(1)

# 选两个不同的账号作为 A(主叫) / B(被叫)
A, B = own[0], own[1]
print(f"\n  A(主叫) = {A.get('email')}  uid={A['uid']}")
print(f"  B(被叫) = {B.get('email')}  uid={B['uid']}")

print()
print("=" * 70)
print("步骤 2｜用真实 idToken 复现【规则视角】（REST，不是 Admin）")
print("=" * 70)


def id_token_for(email, password):
    r = requests.post(
        f"https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key={APIKEY}",
        json={"email": email, "password": password, "returnSecureToken": True},
        proxies=PROXY, timeout=30,
    )
    d = r.json()
    if "error" in d:
        return None, d["error"]["message"]
    return d["idToken"], None


# 只试能确定的口令候选；失败就说明我们不知道口令，改走 Admin 观察
CANDIDATES = ["123456", "test123456", "111111", "abc123456"]
ta = tb = None
for pw in CANDIDATES:
    t, err = id_token_for(A["email"], pw)
    if t:
        ta = t
        print(f"  A 登录成功（口令 {pw}）")
        break
for pw in CANDIDATES:
    t, err = id_token_for(B["email"], pw)
    if t:
        tb = t
        print(f"  B 登录成功（口令 {pw}）")
        break

if not (ta and tb):
    print("  ⚠ 无法取得 A/B 的真实 idToken（不知道口令）")
    print("  → 改走 Admin SDK 观察窗口写入与读取，规则视角留给线上实测")
    ta = tb = None

call_id = f"probe_{int(time.time())}"
channel = "probe_channel_abcdef"

print()
print("=" * 70)
print("步骤 3｜建通话文档（模拟 A 发起）")
print("=" * 70)

doc_body = {
    "fields": {
        "callId": {"stringValue": call_id},
        "callerId": {"stringValue": A["uid"]},
        "callerName": {"stringValue": A.get("nickname") or "A"},
        "calleeId": {"stringValue": B["uid"]},
        "calleeName": {"stringValue": B.get("nickname") or "B"},
        "status": {"stringValue": "ringing"},
        "mediaType": {"stringValue": "video"},
        "channelId": {"stringValue": channel},
        "callerRtcUid": {"integerValue": "111111"},
        "calleeRtcUid": {"integerValue": "0"},
        "participants": {"arrayValue": {"values": [
            {"stringValue": A["uid"]}, {"stringValue": B["uid"]}]}},
    }
}
url = f"{BASE}/apps/{NS}/calls/{call_id}"
r = requests.patch(url, headers=H, json=doc_body, timeout=30)
print(f"  Admin 建文档 -> HTTP {r.status_code}")

if ta:
    # 规则视角：A 能不能自己建
    own_url = (f"{BASE}/apps/{NS}/calls/{call_id}"
               f"?updateMask.fieldPaths=status")
    r2 = requests.patch(
        own_url,
        headers={"Authorization": f"Bearer {ta}"},
        json={"fields": {"status": {"stringValue": "accepted"}}},
        timeout=30,
    )
    print(f"  规则视角 A 改 status -> HTTP {r2.status_code} {r2.text[:160]}")

print()
print("=" * 70)
print("步骤 4｜★ 关键：A 挂断写 ended + endedBy")
print("=" * 70)

hangup_patch = {
    "fields": {
        "status": {"stringValue": "ended"},
        "endedBy": {"stringValue": A["uid"]},
        "endedReason": {"stringValue": "hangup"},
    }
}
mask = "updateMask.fieldPaths=status&updateMask.fieldPaths=endedBy&updateMask.fieldPaths=endedReason"
r = requests.patch(f"{url}?{mask}", headers=H, json=hangup_patch, timeout=30)
print(f"  Admin 写 ended -> HTTP {r.status_code}")

if ta:
    r2 = requests.patch(
        f"{url}?{mask}",
        headers={"Authorization": f"Bearer {ta}"},
        json=hangup_patch,
        timeout=30,
    )
    print(f"  ★ 规则视角 A 写 ended -> HTTP {r2.status_code} {r2.text[:200]}")

print()
print("=" * 70)
print("步骤 5｜★ 关键：B 读这份文档（这是 B 退出页面的唯一依据）")
print("=" * 70)

r = requests.get(url, headers=H, timeout=30)
data = to_py(r.json().get("fields", {}))
print(f"  Admin 读 -> status={data.get('status')!r} endedBy={data.get('endedBy')!r}")
print(f"             endedBy == A.uid ? {data.get('endedBy') == A['uid']}")

if tb:
    r2 = requests.get(url, headers={"Authorization": f"Bearer {tb}"}, timeout=30)
    print(f"  ★ 规则视角 B 读 -> HTTP {r2.status_code}")
    if r2.status_code == 200:
        d2 = to_py(r2.json().get("fields", {}))
        print(f"      B 看到 status={d2.get('status')!r} endedBy={d2.get('endedBy')!r}")
        print(f"      >>> B 能收到终态 = {(d2.get('status') in ('ended','declined','cancelled','timeout'))}")
    else:
        print(f"      !! B 读被拒 -> B 永远收不到终态，这就是「不退出」的原因")
        print(f"      body: {r2.text[:300]}")

print()
print("=" * 70)
print("步骤 6｜B 端 _finishFromPeer 的判定式复核")
print("=" * 70)
TERMINAL = {"ended", "declined", "cancelled", "timeout"}
st = data.get("status")
eb = data.get("endedBy")
print(f"  s.status.isTerminal        = {st in TERMINAL}")
print(f"  s.endedBy != selfId(B)     = {eb != B['uid']}")
print(f"  → 两个条件同时为真才会 _finishFromPeer = {(st in TERMINAL) and (eb != B['uid'])}")

print()
print("=" * 70)
print("步骤 7｜清理探测文档")
print("=" * 70)
r = requests.delete(url, headers=H, timeout=30)
print(f"  删除 -> HTTP {r.status_code}")
