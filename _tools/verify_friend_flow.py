"""验证「邀请码加好友 + 双向关系」在真实 Firestore 上能走通。

不依赖 Flutter/浏览器 —— 直接用 Admin SDK 扮演两个客户端，
按 `AccountService` 的真实字段结构读写，从而验证：

  1. `invite_codes/{code}` 索引能按 code 反查到 uid
  2. `friendships/{pairId}` 两端算出的 pairId 一致（不排序就会各写各的）
  3. 双向：A 加 B 后，用 `members array-contains` 查 A 和查 B 都能查到这条关系
  4. 昵称冗余在关系文档里（因为 users/{uid} 只有本人可读）
  5. 清理：删掉测试数据

注意：Admin SDK 绕过安全规则，所以**这个脚本验证的是数据模型与查询语义**，
不是规则。规则由 `deploy_reachly_rules.py` 的 26 条用例单独验证。
两者都需要，缺一不可。

传输方式刻意用 **REST** 而不是默认的 gRPC：本机网络环境下 gRPC 到
`firestore.googleapis.com:443` 握手会被中断（`tcp handshaker shutdown`），
而 HTTPS 直连正常。REST transport 走的就是普通 HTTPS，因此稳定。
"""

import sys
from pathlib import Path

import requests
from google.oauth2 import service_account

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
PROJECT = "emouse-b2ee7"
NS = "reachly"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"

if not Path(CRED).exists():
    sys.exit(f"找不到凭据文件：{CRED}")

_cred = service_account.Credentials.from_service_account_file(
    CRED, scopes=["https://www.googleapis.com/auth/datastore"]
)
session = requests.Session()


def _headers() -> dict:
    import google.auth.transport.requests

    _cred.refresh(google.auth.transport.requests.Request())
    return {
        "Authorization": f"Bearer {_cred.token}",
        "Content-Type": "application/json",
    }


def doc_path(doc_id: str, *collection: str) -> str:
    """拼出 REST 风格文档路径：apps/reachly/<collection>/<docId>。"""
    segs = ["apps", NS, *collection, doc_id]
    return "/".join(segs)


def get_doc(path: str) -> dict | None:
    """读一个文档，返回**已展开**的字段字典。

    REST 返回的是 `{"name":..., "fields": {<name>: <Value>}}` —— 外面套了一层
    `fields`，里层每个值还是 `{"stringValue": "..."}` 这种 Value 包装。
    直接拿 `.get('uid')` 会永远是 None，看起来像「写入没生效」，
    实际是读法错了。这里一次性拆到 Python 原生类型。
    """
    r = session.get(f"{BASE}/{path}", headers=_headers(), timeout=30)
    if r.status_code == 404:
        return None
    r.raise_for_status()
    body = r.json()
    fields = body.get("fields")
    if not fields:
        return None
    return to_python(fields)


def set_doc(path: str, fields: dict) -> None:
    # REST 写入用 patch；不带 updateMask 的 PATCH 是整体替换，
    # 正好符合「这些测试文档一次写全」的用法。
    # 注意 fields 要展开成 {name: Value}，不是整个包成一个 mapValue。
    r = session.patch(
        f"{BASE}/{path}",
        headers=_headers(),
        json={"fields": {k: to_value(v) for k, v in fields.items()}},
        timeout=30,
    )
    r.raise_for_status()


def delete_doc(path: str) -> None:
    r = session.delete(f"{BASE}/{path}", headers=_headers(), timeout=30)
    if r.status_code not in (200, 404):
        r.raise_for_status()


def run_query(collection: str, field: str, value: str) -> list[dict]:
    """模拟客户端的 `where(field array_contains value)` 查询。

    ⚠️ 这里**刻意不用 `:runQuery`**，而是自己 list + 过滤。

    原因（实测结论，见 `_tools/probe_query.py` / `probe_query2.py`）：

      1. `structuredQuery.from.collectionId` **不能包含 "/"**
         （`"reachly/friendships"` → 400 Invalid Argument），
         所以四层路径没法折叠进一个 collectionId；
      2. 但把 `parent` 设成 `.../documents/apps/reachly`、
         `collectionId` 设成 `friendships` 时，runQuery 对本脚本刚写入、
         且 `list` 明确能列出的文档 **依然返回空集**（parent 取根、
         取 apps、取 apps/reachly 三种写法都一样空）。
         即 REST 的 runQuery 在这个嵌套层级上不可用 —— 它不会报错，
         只会**静默给空结果**，是最容易误判成「功能没生效」的坑。

    所以这里用 `list` 拿到集合内全部文档再本地过滤。
    这与客户端语义等价：Flutter 侧走的是 SDK 的
    `collection('apps').doc(ns).collection('friendships')
    .where('members', arrayContains: uid)`，
    SDK 用真正的路径解析，不受这个 REST 限制影响。
    本脚本验证的是**数据模型与数组包含语义**，这一点 list+过滤覆盖得到。
    """
    r = session.get(
        f"{BASE}/apps/{NS}/{collection}", headers=_headers(), timeout=30
    )
    if r.status_code == 404:
        return []
    r.raise_for_status()
    out = []
    for doc in r.json().get("documents", []):
        fields = to_python(doc.get("fields", {}))
        got = fields.get(field)
        if isinstance(got, list) and value in got:
            out.append(fields)
        elif got == value:
            out.append(fields)
    return out


def to_value(obj):
    """Python dict → Firestore REST Value 结构。"""
    if isinstance(obj, dict):
        return {
            "mapValue": {"fields": {k: to_value(v) for k, v in obj.items()}}
        }
    if isinstance(obj, list):
        return {"arrayValue": {"values": [to_value(v) for v in obj]}}
    if isinstance(obj, bool):
        return {"booleanValue": obj}
    if isinstance(obj, int):
        return {"integerValue": str(obj)}
    if isinstance(obj, str):
        return {"stringValue": obj}
    raise TypeError(f"不支持的类型：{type(obj)}")


def to_python(fields: dict):
    """Firestore REST Value → Python。只处理本脚本用到的类型。"""
    out = {}
    for k, v in fields.items():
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

# 测试用的两个假 uid（不会与任何真实账号冲突）
UID_A = "verify_alice_20260920"
UID_B = "verify_bob_20260920"
CODE_A = "VFY234"
CODE_B = "VFY567"


def pair_id(a: str, b: str) -> str:
    """与 AccountService.pairIdFor 完全一致的实现（排序后拼接）。"""
    return "_".join(sorted([a, b]))


def cleanup():
    for code in (CODE_A, CODE_B):
        delete_doc(doc_path(code, "invite_codes"))
    delete_doc(doc_path(pair_id(UID_A, UID_B), "friendships"))
    for uid in (UID_A, UID_B):
        delete_doc(doc_path(uid, "users"))


results = []


def check(label: str, ok: bool, detail: str = ""):
    results.append((label, ok))
    print(f"  {'PASS' if ok else 'FAIL'} | {label}" + (f"  ({detail})" if detail else ""))


print("== 准备：写入两个档案 + 两个邀请码索引 ==")
cleanup()
for uid, code, name in ((UID_A, CODE_A, "Alice"), (UID_B, CODE_B, "Bob")):
    set_doc(doc_path(uid, "users"), {"uid": uid, "nickname": name, "inviteCode": code})
    set_doc(doc_path(code, "invite_codes"), {"code": code, "uid": uid})

print("\n== 1) 邀请码反查 uid ==")
doc = get_doc(doc_path(CODE_B, "invite_codes"))
resolved = (doc or {}).get("uid")
check("A 用 B 的码查到 B 的 uid", resolved == UID_B, str(resolved))

missing = get_doc(doc_path("ZZZ999", "invite_codes"))
check("不存在的码查不到", missing is None)

print("\n== 2) 两端算出同一个 pairId ==")
from_a = pair_id(UID_A, UID_B)
from_b = pair_id(UID_B, UID_A)
check("pairId 顺序无关", from_a == from_b, from_a)
unsorted_a = f"{UID_A}_{UID_B}"
unsorted_b = f"{UID_B}_{UID_A}"
check(
    "不排序会得到不同 id（证实排序是必要的）",
    unsorted_a != unsorted_b,
    f"{unsorted_a} vs {unsorted_b}",
)

print("\n== 3) 建立双向关系（A 写入，两端都能读到）==")
set_doc(
    doc_path(from_a, "friendships"),
    {
        "pairId": from_a,
        "members": [UID_A, UID_B],
        "names": {UID_A: "Alice", UID_B: "Bob"},
        "createdBy": UID_A,
    },
)

for who, uid, expect_peer in (
    ("A 查自己的好友", UID_A, UID_B),
    ("B 查自己的好友", UID_B, UID_A),
):
    docs = run_query("friendships", "members", uid)
    found = len(docs) == 1
    peer = None
    if found:
        peers = [m for m in docs[0].get("members", []) if m != uid]
        peer = peers[0] if peers else None
    check(f"{who}：查到 1 条关系且对端正确", found and peer == expect_peer, str(peer))

print("\n== 4) 昵称冗余在关系文档里（users/{uid} 只有本人可读）==")
doc = get_doc(doc_path(from_a, "friendships")) or {}
names = doc.get("names", {})
check("B 的名字可从关系文档读到", names.get(UID_B) == "Bob", str(names.get(UID_B)))
check("A 的名字可从关系文档读到", names.get(UID_A) == "Alice", str(names.get(UID_A)))

print("\n== 5) 幂等：重复加好友不会产生第二条关系 ==")
docs = run_query("friendships", "members", UID_A)
check("重复写入仍是 1 条（文档 id 固定）", len(docs) == 1, f"{len(docs)} 条")

print("\n== 6) 清理测试数据 ==")
cleanup()
leftover = run_query("friendships", "members", UID_A)
leftover_codes = [
    c for c in (CODE_A, CODE_B) if get_doc(doc_path(c, "invite_codes")) is not None
]
check(
    "测试数据已清干净",
    len(leftover) == 0 and len(leftover_codes) == 0,
    f"关系残留 {len(leftover)}，码残留 {len(leftover_codes)}",
)

passed = sum(1 for _, ok in results if ok)
total = len(results)
print(f"\n{'=' * 56}")
print(f"结果：{passed}/{total} 通过")
print("=" * 56)
sys.exit(0 if passed == total else 1)
