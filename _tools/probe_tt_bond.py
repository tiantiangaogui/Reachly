"""只读排查：ttt 与 tt 之间到底有多少次「算数」的通话。

背景：用户 ttt 说自己跟 tt 通话超过 10 次，但 tt 没进 Close 列表。
等级门槛是 `totalCallCount >= 10`（BondRules.closeFriendCalls），
而 `totalCallCount` **只在判定通过时 +1**（`logFailedCall` 刻意不碰它）。

所以关键问题是：那 10+ 次通话里，有几次是**通过判定**的？

数据来源（全部只读 GET，不写任何东西）：
  - `apps/reachly/users`                → 昵称 → uid
  - `apps/reachly/call_records`         → docId = `{uid}_{startedAtMs}`，
                                          每条都带 passed，可直接数
  - `apps/reachly/friendships`          → 关系文档（names / availability）
  - `apps/reachly/calls`                → 信令文档（status / endedBy）

用法：python probe_tt_bond.py [昵称A] [昵称B]   默认 ttt tt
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

NAME_A = sys.argv[1] if len(sys.argv) > 1 else "ttt"
NAME_B = sys.argv[2] if len(sys.argv) > 2 else "tt"


def headers():
    c = service_account.Credentials.from_service_account_file(
        CRED, scopes=["https://www.googleapis.com/auth/datastore"]
    )
    c.refresh(tr.Request())
    return {"Authorization": f"Bearer {c.token}"}


def to_py(v):
    if not isinstance(v, dict):
        return v
    if "stringValue" in v:
        return v["stringValue"]
    if "integerValue" in v:
        return int(v["integerValue"])
    if "booleanValue" in v:
        return v["booleanValue"]
    if "doubleValue" in v:
        return float(v["doubleValue"])
    if "timestampValue" in v:
        return v["timestampValue"]
    if "nullValue" in v:
        return None
    if "arrayValue" in v:
        return [to_py(x) for x in v["arrayValue"].get("values", [])]
    if "mapValue" in v:
        return {k: to_py(x) for k, x in (v["mapValue"].get("fields") or {}).items()}
    return v


def doc_id(doc):
    return doc["name"].rsplit("/", 1)[-1]


def list_all(collection, page=300):
    """翻页拉全量（只读）。"""
    out, token = [], None
    h = headers()
    while True:
        url = f"{BASE}/apps/{NS}/{collection}?pageSize={page}"
        if token:
            url += f"&pageToken={token}"
        r = requests.get(url, headers=h, proxies=PROXY, timeout=60)
        if r.status_code != 200:
            print(f"  ⚠️ 读 {collection} 失败 {r.status_code}: {r.text[:200]}")
            return out
        j = r.json()
        out.extend(j.get("documents", []))
        token = j.get("nextPageToken")
        if not token:
            return out


print("=" * 66)
print(f"排查 {NAME_A} ↔ {NAME_B} 的 bond 等级")
print("=" * 66)

users = list_all("users")
by_name = {}
for d in users:
    f = {k: to_py(v) for k, v in (d.get("fields") or {}).items()}
    nick = (f.get("nickname") or f.get("displayName") or "").strip()
    if nick:
        by_name.setdefault(nick, []).append((doc_id(d), f))

print(f"\n【1】账号匹配（users 共 {len(users)} 个）")
ua = by_name.get(NAME_A, [])
ub = by_name.get(NAME_B, [])
for nick, rows in ((NAME_A, ua), (NAME_B, ub)):
    if not rows:
        print(f"  ⚠️ 找不到昵称「{nick}」")
    for uid, f in rows:
        print(f"  {nick:6s} uid={uid}  email={f.get('email','-')}  xp={f.get('totalXp','-')}")

if not ua or not ub:
    print("\n昵称对不上，把 users 里前 20 个昵称列出来供核对：")
    for nick in list(by_name)[:20]:
        print("   ", repr(nick))
    sys.exit(0)

uid_a, uid_b = ua[0][0], ub[0][0]

print(f"\n【2】call_records（docId = 通话方uid_时间戳）")
recs = list_all("call_records")
mine = [d for d in recs if doc_id(d).startswith(f"{uid_a}_")]
theirs = [d for d in recs if doc_id(d).startswith(f"{uid_b}_")]
print(f"  {NAME_A} 名下有 {len(mine)} 条；{NAME_B} 名下有 {len(theirs)} 条")

rows = []
for d in mine:
    f = {k: to_py(v) for k, v in (d.get("fields") or {}).items()}
    rows.append(f)
rows.sort(key=lambda r: r.get("startedAt", 0))

to_b = [r for r in rows if r.get("friendId") == uid_b]
print(f"\n  其中 {NAME_A} → {NAME_B} 的：{len(to_b)} 条")
passed = [r for r in to_b if r.get("passed") is True]
failed = [r for r in to_b if r.get("passed") is not True]
print(f"    ✅ 判定通过（会 +1 累计次数）：{len(passed)}")
print(f"    ❌ 未通过（不计入）：           {len(failed)}")

print("\n  逐条明细（前 40 条）：")
for r in to_b[:40]:
    mark = "✅" if r.get("passed") is True else "❌"
    secs = r.get("durationSec", 0) or 0
    print(f"    {mark} {secs//60:3d}分{secs%60:02d}秒  {r.get('mediaType','-'):5s}  "
          f"quest={r.get('questId','-')}")

print(f"\n【3】关系文档 friendships")
rels = list_all("friendships")
for d in rels:
    f = {k: to_py(v) for k, v in (d.get("fields") or {}).items()}
    members = f.get("members") or []
    if uid_a in members and uid_b in members:
        print(f"  ✅ 找到 pairId={doc_id(d)}")
        print(f"     names       = {f.get('names')}")
        print(f"     availability= {f.get('availability')}")
        has_bond = [k for k in f if 'bond' in k.lower() or 'call' in k.lower()]
        print(f"     含 bond/call 字段: {has_bond or '（无）'}")

print(f"\n【4】信令文档 calls（status=ended 的算一次通话尝试）")
calls = list_all("calls")
pair = [
    d for d in calls
    if uid_a in ({k: to_py(v) for k, v in (d.get("fields") or {}).items()}
                 .get("participants") or [])
    and uid_b in ({k: to_py(v) for k, v in (d.get("fields") or {}).items()}
                  .get("participants") or [])
]
print(f"  参与双方的通话文档：{len(pair)} 条")
from collections import Counter
print("  status 分布:", dict(Counter(
    {k: to_py(v) for k, v in (d.get("fields") or {}).items()}.get("status", "-")
    for d in pair)))

print("\n" + "=" * 66)
print("结论线索")
print("=" * 66)
if not to_b:
    print("  ⚠️ 一条 call_records 都没有 —— 说明通话**从未走到「结算」**这一步")
    print("     （call_records 是结算时推送的，未通过判定的也会推，passed=false）")
else:
    print(f"  判定通过 {len(passed)} 次 / 共 {len(to_b)} 次")
    print(f"  ⇒ 本地 totalCallCount ≈ {len(passed)}"
          f"（不足 10 就还停在 Friend，进不了 Close）")
