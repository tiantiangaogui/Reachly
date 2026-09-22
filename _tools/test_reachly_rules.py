"""Reachly 规则回归测试（用线上真实规则集 + firebaserules:test）。

【关键语义，踩过两次坑，务必记住】
  `testResults[].state` 不是「规则放行/拒绝」，而是「这条用例是否通过」：
      expectation=ALLOW  且规则放行  → state=SUCCESS
      expectation=ALLOW  但规则拒绝  → state=FAILURE
      expectation=DENY   且规则拒绝  → state=FAILURE   ← 注意！拒绝时是 FAILURE
      expectation=DENY   但规则放行  → state=SUCCESS   ← 注意！放行时是 SUCCESS
  换句话说：DENY 用例「通过」的表现是 FAILURE，不是 SUCCESS。
  最早的脚本直接把 state 当成原始判定来读，于是得出「所有拒绝用例都放行」
  这种荒谬结论。本脚本改为把期望值翻译成 ALLOW/DENY 交给 API，
  再用 state==SUCCESS 判定「这条用例是否达到预期」。

其余约定：
  - ATTACKER 与 VICTIM 必须是两个不同的 uid，否则跨用户用例写的是自己
    的路径，会被正常放行，从而误判为「兜底失效」。
"""
from __future__ import annotations

import json
import os
import sys
import urllib.error
import urllib.request

import google.auth
import google.auth.transport.requests

PROJECT = "emouse-b2ee7"
CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
RULES_API = f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}"

ATTACKER = "ATTACKER_UID"
VICTIM = "VICTIM_UID"
D = "/databases/(default)/documents/apps/reachly"


def token() -> str:
    os.environ["GOOGLE_APPLICATION_CREDENTIALS"] = CRED
    creds, _ = google.auth.default(
        scopes=["https://www.googleapis.com/auth/cloud-platform"]
    )
    creds.refresh(google.auth.transport.requests.Request())
    return creds.token


def header(tk: str) -> dict[str, str]:
    return {
        "Authorization": f"Bearer {tk}",
        "Content-Type": "application/json",
        "x-goog-user-project": PROJECT,
    }


def get_json(url: str, tk: str) -> dict:
    req = urllib.request.Request(url, headers=header(tk))
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read())


def live_rules(tk: str) -> str:
    rels = get_json(f"{RULES_API}/releases", tk)
    for rel in rels.get("releases", []):
        if rel.get("name", "").endswith("cloud.firestore"):
            # rulesetName 是相对资源名（projects/p/rulesets/id），
            # 不能直接喂给 urlopen —— 必须补全 host。
            name = rel["rulesetName"]
            if not name.startswith("http"):
                name = f"https://firebaserules.googleapis.com/v1/{name}"
            rs = get_json(name, tk)
            return rs["source"]["files"][0]["content"]
    raise SystemExit("找不到 cloud.firestore release")


def req(method: str, path: str, uid: str, data: dict | None = None) -> dict:
    r: dict = {
        "auth": {"uid": uid, "token": {"sub": uid}},
        "method": method,
        "path": path,
    }
    if data is not None:
        r["resource"] = {"data": data}
    return r


# (说明, 请求, 期望的规则判定: ALLOW / DENY)
def cases() -> list[tuple[str, dict, str]]:
    A, V = ATTACKER, VICTIM
    return [
        # ── 好友子集合（本次修复的目标）──────────────────────
        ("本人写好友子集合", req("create", f"{D}/users/{A}/friends/f_tom", A,
                             {"id": "f_tom", "name": "Tom"}), "ALLOW"),
        ("本人读好友子集合", req("get", f"{D}/users/{A}/friends/f_tom", A), "ALLOW"),
        ("他人写好友子集合", req("create", f"{D}/users/{V}/friends/f_x", A,
                             {"id": "f_x"}), "DENY"),
        ("他人读好友子集合", req("get", f"{D}/users/{V}/friends/f_tom", A), "DENY"),
        # ── users 主文档 ──────────────────────────────────
        ("本人写 users 文档", req("create", f"{D}/users/{A}", A, {"x": 1}), "ALLOW"),
        ("他人写 users 文档", req("create", f"{D}/users/{V}", A, {"x": 1}), "DENY"),
        # ── 统计 / 进度 / 成就 ─────────────────────────────
        ("本人写 stats", req("create", f"{D}/user_stats/{A}", A, {"totalCalls": 1}),
         "ALLOW"),
        ("他人写 stats", req("create", f"{D}/user_stats/{V}", A, {"totalCalls": 9}),
         "DENY"),
        ("本人写 quest_progress",
         req("create", f"{D}/quest_progress/{A}_daily_hello_2026-09-20", A,
             {"completedCount": 1}), "ALLOW"),
        ("他人写 quest_progress",
         req("create", f"{D}/quest_progress/{V}_daily_hello_2026-09-20", A,
             {"completedCount": 9}), "DENY"),
        ("本人写成就", req("create", f"{D}/user_achievements/{A}_first_call", A,
                        {"code": "first_call"}), "ALLOW"),
        ("他人写成就", req("create", f"{D}/user_achievements/{V}_first_call", A,
                        {"code": "first_call"}), "DENY"),
        # ── 通话记录：可创建不可改 ──────────────────────────
        ("本人创建通话记录", req("create", f"{D}/call_records/{A}_1789884504246", A,
                           {"durationSec": 300}), "ALLOW"),
        ("本人改通话记录", req("update", f"{D}/call_records/{A}_1789884504246", A,
                          {"durationSec": 9999}), "DENY"),
        ("他人创建通话记录", req("create", f"{D}/call_records/{V}_1789884504246", A,
                           {"durationSec": 300}), "DENY"),
        # ── 模板集合：登录可读，不可写 ──────────────────────
        ("登录读模板 quests", req("get", f"{D}/quests/daily_hello", A), "ALLOW"),
        ("登录写模板 quests", req("create", f"{D}/quests/hacked", A, {"x": 1}), "DENY"),
        # ── 兜底：未知集合必须拒绝 ─────────────────────────
        ("未知集合读", req("get", f"{D}/evil/x", A), "DENY"),
        ("未知集合写", req("create", f"{D}/evil/x", A, {"a": 1}), "DENY"),
        ("嵌套未知集合写", req("create", f"{D}/users/{A}/unknown/x", A, {"a": 1}),
         "DENY"),
        # ── 未登录 ────────────────────────────────────────
        ("未登录读模板", {"method": "get", "path": f"{D}/quests/daily_hello"},
         "DENY"),
    ]


def main() -> int:
    tk = token()
    src = live_rules(tk)
    print(f"线上规则集：{len(src.splitlines())} 行")

    cs = cases()
    body = json.dumps({
        "source": {"files": [{"name": "firestore.rules", "content": src}]},
        "testSuite": {
            "testCases": [
                {"expectation": "ALLOW" if exp == "ALLOW" else "DENY",
                 "request": r}
                for _, r, exp in cs
            ]
        },
    }).encode()

    request = urllib.request.Request(
        f"{RULES_API}:test", data=body, headers=header(tk)
    )
    try:
        with urllib.request.urlopen(request, timeout=60) as r:
            out = json.loads(r.read())
    except urllib.error.HTTPError as e:
        print("ERR", e.code, e.read().decode()[:800])
        return 2

    passed = 0
    print(f"\n{'结果':<6} {'期望':<7} {'用例状态':<9} 用例")
    print("-" * 76)
    for i, rep in enumerate(out.get("testResults", [])):
        label, _, exp = cs[i]
        state = rep.get("state", "?")
        # state==SUCCESS 表示「这条用例达到了 expectation」，
        # 不表示「规则放行了」。见模块 docstring。
        ok = state == "SUCCESS"
        passed += 1 if ok else 0
        verdict = "达到预期" if ok else "不符预期"
        print(f"{'PASS' if ok else 'FAIL':<6} {exp:<7} {verdict:<9} {label}")
    print("-" * 76)
    print(f"SCORE pass={passed}/{len(cs)}")
    return 0 if passed == len(cs) else 1


if __name__ == "__main__":
    os.environ.setdefault("HTTPS_PROXY", "http://127.0.0.1:7897")
    sys.exit(main())
