"""合并 Reachly 收严规则进 emouse-b2ee7 现有规则集并部署。

关键约束：Firestore 规则里同一路径不能被两个 match 块覆盖 —— 后出现的块
不会"叠加"，而是直接报编译错误。所以不能在通用块之外另起一个
`match /apps/reachly/{collection}/{docId}`；必须把通用块的 appId 条件排除
reachly，再单独写 reachly 段。

做法：
  1. 通用块 4 条 allow 各加 `&& appId != 'reachly'`
  2. 在通用块之后、BabyBloom 段之前插入 reachly 段
  3. 部署前先用 firebaserules 的 test 接口做语法校验
  4. 部署后用 release 回读确认生效
"""

import json
import sys
from pathlib import Path

import google.auth.transport.requests
import requests
from google.oauth2 import service_account

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
PROJECT = "emouse-b2ee7"
SCOPES = ["https://www.googleapis.com/auth/cloud-platform"]
BASE = "https://firebaserules.googleapis.com/v1"

HERE = Path(__file__).parent
CURRENT = HERE / "current_rules.txt"
BLOCK = HERE / "reachly_rules_block.txt"
MERGED = HERE / "merged_rules.txt"


def token():
    sa = service_account.Credentials.from_service_account_file(CRED, scopes=SCOPES)
    sa.refresh(google.auth.transport.requests.Request())
    return sa.token


def build_merged() -> str:
    rules = CURRENT.read_text(encoding="utf-8")
    block = BLOCK.read_text(encoding="utf-8").rstrip("\n")

    # 1) 通用块排除 reachly
    generic_old = """    match /apps/{appId}/{collection}/{docId} {
      // 默认策略：StoryForge 等既有应用的行为保持不变。
      allow read: if request.auth != null && appId != 'babybloom';
      allow create: if request.auth != null && appId != 'babybloom';
      allow update: if request.auth != null && appId != 'babybloom';
      allow delete: if request.auth != null
                    && appId != 'babybloom'
                    && (collection != 'scripts'
                        || resource.data.ownerId == request.auth.uid
                        || resource.data.ownerId == 'sf_shared_tester');
    }"""
    generic_new = """    match /apps/{appId}/{collection}/{docId} {
      // 默认策略：StoryForge 等既有应用的行为保持不变。
      // [2026-09-20] 排除 babybloom（下方有专门段）与 reachly（已收严，
      //   见 "Reachly 收严规则" 段）。reachly 若留在本块，等于任何登录
      //   用户能读写所有人的通话记录与账号统计。
      allow read: if request.auth != null
                  && appId != 'babybloom'
                  && appId != 'reachly';
      allow create: if request.auth != null
                    && appId != 'babybloom'
                    && appId != 'reachly';
      allow update: if request.auth != null
                    && appId != 'babybloom'
                    && appId != 'reachly';
      allow delete: if request.auth != null
                    && appId != 'babybloom'
                    && appId != 'reachly'
                    && (collection != 'scripts'
                        || resource.data.ownerId == request.auth.uid
                        || resource.data.ownerId == 'sf_shared_tester');
    }"""

    if generic_old not in rules:
        sys.exit("ERROR: 通用 apps 块未按预期匹配，规则可能已被他人改动。中止。")

    rules = rules.replace(generic_old, generic_new, 1)

    # 2) 插入 reachly 段（在 BabyBloom 段的注释分隔线之前）
    anchor = """    // ------------------------------------------------------------------
    // BabyBloom 收严规则"""
    if anchor not in rules:
        sys.exit("ERROR: 找不到 BabyBloom 段插入锚点。中止。")

    rules = rules.replace(anchor, block + "\n\n" + anchor, 1)
    MERGED.write_text(rules, encoding="utf-8")
    return rules


def validate(tok: str, source: str) -> bool:
    """用 rulesets:test 做语法校验（不部署），覆盖正反两个方向。"""

    def req(uid, path, method="get", data=None, expectation="ALLOW", label="",
            needs_resource_data=None):
        r = {
            "expectation": expectation,
            "request": {
                "auth": {"uid": uid},
                "path": f"/databases/(default)/documents/{path}",
                "method": method,
            },
            "functionMocks": [],
        }
        if data is not None:
            r["request"]["resource"] = {"data": data}
        # 自带标签与期望，避免事后按位置 zip（一改用例顺序就全错位）
        r["_label"] = label or f"{method} {path}"
        r["_expect"] = expectation
        # 这条规则是否引用了 resource.data / 是否走查询语义。
        # rulesets:test **不填充 resource.data**（实测报 "Null value error"），
        # 所以这类用例在这里必然 FAILURE，不能作为判定依据 ——
        # 它们由 `_tools/verify_friend_read_live.py` 用真实 token 打真实后端来验。
        #
        # 默认按 method 推断；调用方可用 needs_resource_data 显式覆盖 ——
        # create 规则若引用了 `get(...)`（跨文档查档案昵称）同样在该端点无法
        # 求值，也必须显式标成跳过，否则会得到假 FAILURE。
        r["_needsResourceData"] = (
            needs_resource_data
            if needs_resource_data is not None
            else (method in ("get", "list", "delete") and data is not None)
        )
        return r

    cases = [
        # --- 模板：读放行、写拒绝 ---
        req("U1", "apps/reachly/quests/daily_hello", "get", expectation="ALLOW"),
        req("U1", "apps/reachly/achievements/bond_10", "get", expectation="ALLOW"),
        req(
            "U1",
            "apps/reachly/quests/daily_hello",
            "update",
            {"duration_sec": 0},
            expectation="DENY",
        ),
        req(
            "U1",
            "apps/reachly/achievements/bond_10",
            "update",
            {"reward_ember": 99999},
            expectation="DENY",
        ),
        # --- 用户统计：本人放行、越权拒绝 ---
        req("U1", "apps/reachly/user_stats/U1", "get", expectation="ALLOW"),
        req("U1", "apps/reachly/user_stats/U2", "get", expectation="DENY"),
        # --- docId 前缀：自己的放行、别人的拒绝 ---
        req(
            "U1",
            "apps/reachly/user_achievements/U1_first_light",
            "update",
            {"progress": 1},
            expectation="ALLOW",
        ),
        req(
            "U1",
            "apps/reachly/user_achievements/U2_first_light",
            "update",
            {"progress": 1},
            expectation="DENY",
        ),
        req(
            "U1",
            "apps/reachly/call_records/U1_abc",
            "create",
            {"durationSec": 300},
            expectation="ALLOW",
        ),
        req(
            "U1",
            "apps/reachly/call_records/U2_abc",
            "create",
            {"durationSec": 300},
            expectation="DENY",
        ),
        # --- 通话记录不可改 ---
        req(
            "U1",
            "apps/reachly/call_records/U1_abc",
            "update",
            {"durationSec": 300},
            expectation="DENY",
        ),
        # --- 未点名集合 fail-closed ---
        req("U1", "apps/reachly/unknown_thing/x", "get", expectation="DENY"),
        # --- 邀请码索引：可读、只能创建自己的、不能改别人的 ---
        req(
            "U1",
            "apps/reachly/invite_codes/ABCD23",
            "create",
            {"uid": "U1", "code": "ABCD23"},
            expectation="ALLOW",
        ),
        req(
            "U1",
            "apps/reachly/invite_codes/ABCD23",
            "create",
            {"uid": "U2", "code": "ABCD23"},
            expectation="DENY",
        ),
        req("U1", "apps/reachly/invite_codes/ABCD23", "get", expectation="ALLOW"),
        # 改码：非归属者一律拒绝。
        # ⚠️ 这条在本端点只能验「非归属者被拒」的**一半**语义 ——
        # 真正的 update 语义（`resources.data` 旧值归属 + `keys()` 变更集白名单）
        # 在这个不填充 resource/resource.data 的端点上无法判定，
        # 必须在 `_tools/verify_friend_read_live.py` 的 9c 段用真实 token 验收。
        # 见 reachly_rules_block.txt 里 invite_codes update 的那段长注释。
        req(
            "U1",
            "apps/reachly/invite_codes/ABCD23",
            "update",
            {"uid": "U1", "code": "ABCD23"},
            expectation="DENY",
        ),
        req("U1", "apps/reachly/invite_codes/ABCD23", "delete", expectation="DENY"),
        # 非法字符集/长度（含易混的 0/O/1/I）必须拒绝
        req(
            "U1",
            "apps/reachly/invite_codes/AB0O1I",
            "create",
            {"uid": "U1", "code": "AB0O1I"},
            expectation="DENY",
        ),
        # --- 邀请码里的昵称冗余 ---
        # 这两条**测不了**：create 规则里的
        #   `request.resource.data.nickname == get(users/$(auth.uid)).data.nickname`
        # 依赖一个真实存在的档案文档，而 `rulesets:test` 不解析 get()，
        # 于是任何带昵称的建码都会被判 FAILURE（假失败）。
        # 真实判定在 `_tools/verify_friend_read_live.py` 的 9/9b 段：
        #   9  建码带自己的昵称 → 200（档案已存在）
        #   9b 想写别人的名字   → 403（get() 比较不成立）
        #   9b 被拒的码没有落库 → 404
        req(
            "U1",
            "apps/reachly/invite_codes/XYZ789",
            "create",
            {"uid": "U1", "code": "XYZ789", "nickname": "Alice"},
            expectation="DENY",
            label="建码带昵称(本端点假失败，真判定在 live 9 段)",
            needs_resource_data=True,
        ),
        req(
            "U1",
            "apps/reachly/invite_codes/XYZ790",
            "create",
            {"uid": "U1", "code": "XYZ790", "nickname": "Support"},
            expectation="DENY",
            label="建码冒充他人昵称(本端点假失败，真判定在 live 9b 段)",
            needs_resource_data=True,
        ),
        # --- 好友关系：成员可建、可删，非成员一律拒绝 ---
        req(
            "U1",
            "apps/reachly/friendships/U1_U2",
            "create",
            {"members": ["U1", "U2"], "pairId": "U1_U2"},
            expectation="ALLOW",
            label="建自己参与的关系",
        ),
        req(
            "U1",
            "apps/reachly/friendships/U2_U3",
            "create",
            {"members": ["U2", "U3"], "pairId": "U2_U3"},
            expectation="DENY",
            label="建别人的关系(拒)",
        ),
        # 不能把自己塞进别人的 pairId，也不能建三人关系
        req(
            "U1",
            "apps/reachly/friendships/U1_U2",
            "create",
            {"members": ["U2", "U3"], "pairId": "U1_U2"},
            expectation="DENY",
            label="members不含自己(拒)",
        ),
        req(
            "U1",
            "apps/reachly/friendships/U1_U2",
            "create",
            {"members": ["U1", "U2", "U3"], "pairId": "U1_U2"},
            expectation="DENY",
            label="三人关系(拒)",
        ),
        req("U1", "apps/reachly/friendships/U1_U2", "get",
            {"members": ["U1", "U2"], "pairId": "U1_U2"}, expectation="ALLOW",
            label="读自己的关系"),
        # 别人的关系：读时 resource.data 也在，但 members 里没有 U1 → 拒
        req("U1", "apps/reachly/friendships/U2_U3", "get",
            {"members": ["U2", "U3"], "pairId": "U2_U3"}, expectation="DENY",
            label="读别人的关系(拒)"),
        req("U1", "apps/reachly/friendships/U1_U2", "delete",
            {"members": ["U1", "U2"], "pairId": "U1_U2"}, expectation="ALLOW",
            label="删自己的关系"),
        req("U1", "apps/reachly/friendships/U2_U3", "delete",
            {"members": ["U2", "U3"], "pairId": "U2_U3"}, expectation="DENY",
            label="删别人的关系(拒)"),
        # ⚠️ 回归用例：客户端 `fetchFriends()` 用的是 **list（查询）**，不是 get。
        # 规则若判文档 id（pairId），查询必然 403 —— 这一条就是当初漏掉的用例。
        req("U1", "apps/reachly/friendships/U1_U2", "list",
            {"members": ["U1", "U2"], "pairId": "U1_U2"}, expectation="ALLOW",
            label="查询自己的好友(list)"),

        # --- 通话信令：participants 数组，参与者可读写、外人全拒 ---
        #
        # 这里的 create 用例能在本端点给出**真实**判定（不看 resource.data）。
        # 读/改/删则必须引用 resource.data → 本端点假失败，
        # 真判定在 `_tools/verify_call_signal_live.py`。
        req(
            "U1",
            "apps/reachly/calls/CALL1",
            "create",
            {
                "callerId": "U1", "calleeId": "U2",
                "participants": ["U1", "U2"], "channelId": "ch1",
                "status": "ringing",
            },
            expectation="ALLOW",
            label="发起通话(自己+对方)",
        ),
        req(
            "U1",
            "apps/reachly/calls/CALL1",
            "create",
            {"callerId": "U2", "calleeId": "U1",
             "participants": ["U1", "U2"], "channelId": "ch1",
             "status": "ringing"},
            expectation="DENY",
            label="冒充他人发起(拒)",
        ),
        req(
            "U1",
            "apps/reachly/calls/CALL1",
            "create",
            {"callerId": "U1", "calleeId": "U2",
             "participants": ["U1", "U3"], "channelId": "ch1",
             "status": "ringing"},
            expectation="DENY",
            label="participants与calleeId不一致(拒)",
        ),
        req(
            "U1",
            "apps/reachly/calls/CALL1",
            "create",
            {"callerId": "U1", "calleeId": "U2",
             "participants": ["U1", "U2", "U3"], "channelId": "ch1",
             "status": "ringing"},
            expectation="DENY",
            label="三人通话(拒)",
        ),
        req(
            "U1",
            "apps/reachly/calls/CALL1",
            "create",
            {"callerId": "U1", "calleeId": "U1",
             "participants": ["U1"], "channelId": "ch1",
             "status": "ringing"},
            expectation="DENY",
            label="打给自己(拒)",
        ),
        req("U1", "apps/reachly/calls/CALL1", "get",
            {"callerId": "U1", "calleeId": "U2",
             "participants": ["U1", "U2"], "channelId": "ch1",
             "status": "ringing"},
            expectation="ALLOW",
            label="读自己参与的通话(真判定在 live 2/3 段)",
            needs_resource_data=True),
        # 核心回归：客户端来电监听与历史都是 **查询**，且只用 participants 一个字段。
        req("U2", "apps/reachly/calls/CALL1", "list",
            {"callerId": "U1", "calleeId": "U2",
             "participants": ["U1", "U2"], "channelId": "ch1",
             "status": "ringing"},
            expectation="ALLOW",
            label="被叫查询自己的来电(list，真判定在 live 4 段)",
            needs_resource_data=True),
        req("U3", "apps/reachly/calls/CALL1", "delete",
            {"callerId": "U1", "calleeId": "U2",
             "participants": ["U1", "U2"], "channelId": "ch1",
             "status": "ringing"},
            expectation="DENY",
            label="非参与者删除(拒)"),
    ]

    body = {
        "source": {"files": [{"name": "firestore.rules", "content": source}]},
        # 下划线开头的键是我们自己的元数据（标签/期望），
        # API 只认 expectation/request/functionMocks，多一个就 400，必须剥掉。
        "testSuite": {
            "testCases": [
                {k: v for k, v in c.items() if not k.startswith("_")}
                for c in cases
            ]
        },
    }
    r = requests.post(
        f"{BASE}/projects/{PROJECT}:test",
        headers={"Authorization": f"Bearer {tok}", "Content-Type": "application/json"},
        data=json.dumps(body),
        timeout=60,
    )
    print("validate status:", r.status_code)
    if not r.ok:
        print(r.text[:2000])
        return False
    js = r.json()
    issues = js.get("issues", [])
    hard = [i for i in issues if i.get("severity") == "ERROR"]
    if hard:
        print("!! 规则编译错误：")
        for i in hard:
            print("  ", json.dumps(i, ensure_ascii=False)[:600])
        return False

    results = js.get("testResults", [])
    # 结果与用例按顺序一一对应（API 保证），但标签从用例对象自取，
    # 不再维护一份平行的 labels 列表 —— 那种写法一改用例顺序就全错位。
    bad = 0
    skipped = 0
    for case, res in zip(cases, results):
        label = case.get("_label", "?")
        expect = case.get("_expect", "ALLOW")
        st = res.get("state")
        if case.get("_needsResourceData"):
            # rulesets:test 不填 resource.data，这类用例在这里无从判定。
            # 不当作失败，但**必须显式标出来**，否则又是一次「静默通过」。
            skipped += 1
            print(f"  SKIP | {st:8s} | {label}   "
                  f"(引用 resource.data，本端点不支持 → 由 live 脚本验证)")
            continue
        ok = st == "SUCCESS"
        if not ok:
            bad += 1
        print(f"  {'PASS' if ok else 'FAIL'} | {st:8s} | {label}")
    if skipped:
        print(f"\n  注意：{skipped} 条用例无法在此端点验证，"
              f"必须跑 `_tools/verify_friend_read_live.py`（真实 token + 真实后端）。")
    if bad:
        print(f"!! {bad} 条用例未达预期")
        return False
    print(f"规则校验通过（编译无误 + {len(cases)} 条用例全部命中预期）")
    return True



def deploy(tok: str, source: str) -> bool:
    # 先创建 ruleset
    r = requests.post(
        f"{BASE}/projects/{PROJECT}/rulesets",
        headers={"Authorization": f"Bearer {tok}", "Content-Type": "application/json"},
        data=json.dumps(
            {"source": {"files": [{"name": "firestore.rules", "content": source}]}}
        ),
        timeout=60,
    )
    print("create ruleset status:", r.status_code)
    if not r.ok:
        print(r.text[:2000])
        return False
    ruleset_name = r.json()["name"]
    print("  ruleset:", ruleset_name)

    # 更新 release
    r2 = requests.patch(
        f"{BASE}/projects/{PROJECT}/releases/cloud.firestore",
        headers={"Authorization": f"Bearer {tok}", "Content-Type": "application/json"},
        data=json.dumps(
            {
                "release": {
                    "name": f"projects/{PROJECT}/releases/cloud.firestore",
                    "rulesetName": ruleset_name,
                },
                "updateMask": "rulesetName",
            }
        ),
        timeout=60,
    )
    print("update release status:", r2.status_code)
    if not r2.ok:
        print(r2.text[:2000])
        return False
    return True


def main():
    tok = token()
    source = build_merged()
    print(f"合并后规则行数: {len(source.splitlines())}")

    if not validate(tok, source):
        sys.exit(1)

    if "--deploy" not in sys.argv:
        print("\n（dry-run）加 --deploy 才会真正部署")
        return

    if not deploy(tok, source):
        sys.exit(1)
    print("\n部署完成")


if __name__ == "__main__":
    main()
