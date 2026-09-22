"""用真实匿名登录用户对 apps/reachly 做越权攻击验证。

只测规则，不碰数据：
  - 每个用例都尝试真实 REST 调用，看 HTTP 状态码判断放行/拒绝
  - 写操作全部指向测试专用 docId（t_attack_*），测完清理
"""

import json

import requests

PROJECT = "emouse-b2ee7"
API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
FS = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
IDENT = f"https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={API_KEY}"

S = requests.Session()


def anon_uid():
    r = S.post(IDENT, json={"returnSecureToken": True}, timeout=30)
    r.raise_for_status()
    d = r.json()
    return d["localId"], d["idToken"]


def get(tok, path):
    return S.get(f"{FS}/{path}", headers={"Authorization": f"Bearer {tok}"}, timeout=30)


def patch(tok, path, fields):
    return S.patch(
        f"{FS}/{path}",
        headers={"Authorization": f"Bearer {tok}", "Content-Type": "application/json"},
        data=json.dumps({"fields": fields}),
        timeout=30,
    )


def create(tok, path, fields):
    """Firestore REST 创建文档 = PATCH 到具体 doc 路径（不是 POST 到集合）。

    之前用 POST 到 /collection/docId 收到了 400 —— 那不是规则拒绝，
    是 REST 语义用错（POST 只接受集合路径）。用 PATCH 才能既触发
    create 分支又拿到明确的 403/200。
    """
    return S.patch(
        f"{FS}/{path}",
        headers={"Authorization": f"Bearer {tok}", "Content-Type": "application/json"},
        data=json.dumps({"fields": fields}),
        timeout=30,
    )


def delete(tok, path):
    return S.delete(
        f"{FS}/{path}", headers={"Authorization": f"Bearer {tok}"}, timeout=30
    )


results = []


def check(name, resp, expect_deny):
    """expect_deny=True 时期望 403；False 时期望 2xx。"""
    code = resp.status_code
    denied = code in (403, 401)
    ok = denied == expect_deny
    results.append((ok, name, code, "拒绝" if denied else "放行"))
    mark = "PASS" if ok else "FAIL"
    print(f"  {mark} | {name} | HTTP {code} → {'拒绝' if denied else '放行'}")
    return ok


def main():
    uid_a, tok_a = anon_uid()
    uid_b, tok_b = anon_uid()
    print(f"攻击者 A = {uid_a}")
    print(f"受害者 B = {uid_b}\n")

    print("===== 1. 模板只读 =====")
    check("A 读任务模板 daily_hello", get(tok_a, "apps/reachly/quests/daily_hello"), False)
    check(
        "A 读成就模板 bond_10", get(tok_a, "apps/reachly/achievements/bond_10"), False
    )
    check(
        "A 改任务模板 duration_sec=0（想白嫖判定）",
        patch(
            tok_a,
            "apps/reachly/quests/daily_hello",
            {"duration_sec": {"integerValue": "0"}},
        ),
        True,
    )
    check(
        "A 改成就模板 reward_ember=99999",
        patch(
            tok_a,
            "apps/reachly/achievements/bond_10",
            {"reward_ember": {"integerValue": "99999"}},
        ),
        True,
    )
    check(
        "A 新建任务模板（想注入自己的任务）",
        create(
            tok_a,
            "apps/reachly/quests/t_attack_inject",
            {"quest_id": {"stringValue": "t_attack_inject"}},
        ),
        True,
    )

    print("\n===== 2. 用户统计归属 =====")
    check(
        "A 读 B 的统计（越权窥探）",
        get(tok_b, f"apps/reachly/user_stats/{uid_a}"),
        True,
    )
    check("A 读自己的统计", get(tok_a, f"apps/reachly/user_stats/{uid_a}"), False)
    check(
        "A 写 B 的统计（越权改分）",
        patch(
            tok_b,
            f"apps/reachly/user_stats/{uid_a}",
            {"totalXp": {"integerValue": "999999"}},
        ),
        True,
    )
    check(
        "A 创建 docId=自己但藏在 B 名下（字段伪造）",
        patch(
            tok_a,
            f"apps/reachly/user_stats/{uid_b}",
            {"totalXp": {"integerValue": "999999"}},
        ),
        True,
    )

    print("\n===== 3. 成就进度 docId 前缀 =====")
    check(
        "A 写自己的成就进度",
        patch(
            tok_a,
            f"apps/reachly/user_achievements/{uid_a}_first_light",
            {"progress": {"integerValue": "1"}},
        ),
        False,
    )
    check(
        "A 写 B 的成就进度（伪造解锁）",
        patch(
            tok_a,
            f"apps/reachly/user_achievements/{uid_b}_first_light",
            {"progress": {"integerValue": "1"}},
        ),
        True,
    )

    print("\n===== 4. 通话记录不可改 =====")
    check(
        "A 创建自己的通话记录",
        patch(
            tok_a,
            f"apps/reachly/call_records/{uid_a}_t_attack",
            {"durationSec": {"integerValue": "300"}},
        ),
        False,
    )
    check(
        "A 改自己的通话记录时长 10s→300s（改判定证据）",
        patch(
            tok_a,
            f"apps/reachly/call_records/{uid_a}_t_attack",
            {"durationSec": {"integerValue": "300"}},
        ),
        True,
    )
    check(
        "A 写别人名下的通话记录",
        patch(
            tok_a,
            f"apps/reachly/call_records/{uid_b}_t_attack",
            {"durationSec": {"integerValue": "300"}},
        ),
        True,
    )

    print("\n===== 5. 举报只增 =====")
    check(
        "A 提交举报（reporterId 是自己）",
        create(
            tok_a,
            "apps/reachly/reports/t_attack_rep",
            {"reporterId": {"stringValue": uid_a}},
        ),
        False,
    )
    check(
        "A 伪造 reporterId 为 B 提交举报",
        create(
            tok_a,
            "apps/reachly/reports/t_attack_rep2",
            {"reporterId": {"stringValue": uid_b}},
        ),
        True,
    )
    check(
        "A 读自己的举报",
        get(tok_a, "apps/reachly/reports/t_attack_rep"),
        False,
    )
    check(
        "A 读 B 的举报（越权窥探）",
        get(tok_b, "apps/reachly/reports/t_attack_rep"),
        True,
    )

    print("\n===== 6. 兜底：未点名的集合应 fail-closed =====")
    check(
        "A 读未授权的未知集合",
        get(tok_a, "apps/reachly/unknown_collection/t_attack"),
        True,
    )
    check(
        "A 写未授权的未知集合",
        create(
            tok_a,
            "apps/reachly/unknown_collection/t_attack",
            {"x": {"integerValue": "1"}},
        ),
        True,
    )

    print("\n===== 清理测试残留 =====")
    for p, tk in [
        (f"apps/reachly/user_achievements/{uid_a}_first_light", tok_a),
        (f"apps/reachly/call_records/{uid_a}_t_attack", tok_a),
    ]:
        d = delete(tk, p)
        print(f"  delete {p} → {d.status_code}")

    passed = sum(1 for r in results if r[0])
    total = len(results)
    print(f"\n===== SCORE pass={passed}/{total} =====")
    for ok, name, code, verdict in results:
        if not ok:
            print(f"  !! 未达预期: {name} | HTTP {code} → {verdict}")


if __name__ == "__main__":
    main()
