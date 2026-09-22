"""给线上规则集补上「好友子集合」授权块，然后部署并回归验证。

为什么另写一个脚本而不是复用 deploy_reachly_rules.py：
  那个脚本以 `current_rules.txt` 为基准做文本替换，而 current_rules.txt 是
  **首次部署前**的快照。线上规则集现在已经包含 reachly 段了，再跑那个脚本
  会插入第二份重复的 reachly 块 → 同一路径两个 match → 编译失败。
  本脚本改为先拉**线上生效**的规则集，做幂等补丁，因此可以反复执行。

补丁内容：
  在 `match /apps/reachly/users/{userId}` 之后插入
  `match /apps/reachly/users/{userId}/friends/{friendId}`。
  不加这一条时，末尾 `match /apps/reachly/{unlisted}/{docId}` 的
  `allow: if false` 会遮蔽子集合，导致客户端写好友全部被拒 ——
  而客户端是 fire-and-forget，失败只打 debugPrint，
  表现就是「界面有好友、云端一行都没有」。
"""

from __future__ import annotations

import json
import sys
import urllib.error
import urllib.request

import google.auth
import google.auth.transport.requests

PROJECT = "emouse-b2ee7"
CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
BASE = f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}"

ANCHOR = """    match /apps/reachly/users/{userId} {
      allow read, write: if request.auth != null
                        && userId == request.auth.uid;
    }
"""

PATCH = ANCHOR + """
    // ---- 好友子集合 ----
    // 必须单独成块：末尾的 `match /apps/reachly/{unlisted}/{docId}`
    // 兜底（allow: if false）会把 users/{uid}/friends/{friendId} 整条遮蔽掉。
    match /apps/reachly/users/{userId}/friends/{friendId} {
      allow read, write: if request.auth != null
                        && userId == request.auth.uid;
    }
"""


def token() -> str:
    import os
    os.environ["GOOGLE_APPLICATION_CREDENTIALS"] = CRED
    creds, _ = google.auth.default(
        scopes=["https://www.googleapis.com/auth/cloud-platform"]
    )
    creds.refresh(google.auth.transport.requests.Request())
    return creds.token


def call(method: str, url: str, tk: str, body: dict | None = None) -> dict:
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        url,
        data=data,
        method=method,
        headers={
            "Authorization": f"Bearer {tk}",
            "Content-Type": "application/json",
            "x-goog-user-project": PROJECT,
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=90) as r:
            return json.loads(r.read() or "{}")
    except urllib.error.HTTPError as e:
        raise SystemExit(f"HTTP {e.code} on {method} {url}\n{e.read().decode()[:2000]}")


def live_source(tk: str) -> str:
    rels = call("GET", f"{BASE}/releases", tk)
    for rel in rels.get("releases", []):
        if rel.get("name", "").endswith("cloud.firestore"):
            name = rel["rulesetName"]
            if not name.startswith("http"):
                name = f"https://firebaserules.googleapis.com/v1/{name}"
            return call("GET", name, tk)["source"]["files"][0]["content"]
    raise SystemExit("找不到 cloud.firestore release")


def test_rules(tk: str, source: str) -> list[tuple[str, str]]:
    """跑一组判定用例。返回 (标签, state) 列表。"""
    D = "/databases/(default)/documents/apps/reachly"
    A, V = "ATTACKER", "VICTIM"

    def rq(method, path, uid=None, data=None):
        r = {"method": method, "path": path}
        if uid:
            r["auth"] = {"uid": uid, "token": {"sub": uid}}
        if data is not None:
            r["resource"] = {"data": data}
        return r

    cases = [
        ("本人写好友子集合", rq("create", f"{D}/users/{A}/friends/f_tom", A,
                           {"id": "f_tom"}), "ALLOW"),
        ("本人读好友子集合", rq("get", f"{D}/users/{A}/friends/f_tom", A), "ALLOW"),
        ("他人写好友子集合", rq("create", f"{D}/users/{V}/friends/f_x", A,
                           {"id": "f_x"}), "DENY"),
        ("他人读好友子集合", rq("get", f"{D}/users/{V}/friends/f_tom", A), "DENY"),
        ("本人写 users 文档", rq("create", f"{D}/users/{A}", A, {"x": 1}), "ALLOW"),
        ("本人写 stats", rq("create", f"{D}/user_stats/{A}", A, {"totalCalls": 1}), "ALLOW"),
        ("他人写 stats", rq("create", f"{D}/user_stats/{V}", A, {"totalCalls": 9}), "DENY"),
        ("本人写 quest_progress",
         rq("create", f"{D}/quest_progress/{A}_daily_hello_2026-09-20", A, {}), "ALLOW"),
        ("他人写 quest_progress",
         rq("create", f"{D}/quest_progress/{V}_daily_hello_2026-09-20", A, {}), "DENY"),
        ("本人写成就", rq("create", f"{D}/user_achievements/{A}_x", A, {}), "ALLOW"),
        ("他人写成就", rq("create", f"{D}/user_achievements/{V}_x", A, {}), "DENY"),
        ("本人建通话记录", rq("create", f"{D}/call_records/{A}_1", A, {}), "ALLOW"),
        ("本人改通话记录", rq("update", f"{D}/call_records/{A}_1", A, {}), "DENY"),
        ("他人建通话记录", rq("create", f"{D}/call_records/{V}_1", A, {}), "DENY"),
        ("读模板 quests", rq("get", f"{D}/quests/daily_hello", A), "ALLOW"),
        ("写模板 quests", rq("create", f"{D}/quests/hacked", A, {}), "DENY"),
        ("未知集合写", rq("create", f"{D}/evil/x", A, {}), "DENY"),
        ("嵌套未知集合写", rq("create", f"{D}/users/{A}/unknown/x", A, {}), "DENY"),
        ("未登录读模板", rq("get", f"{D}/quests/daily_hello"), "DENY"),
    ]
    body = {
        "source": {"files": [{"name": "firestore.rules", "content": source}]},
        "testSuite": {
            "testCases": [
                {"expectation": exp, "request": r} for _, r, exp in cases
            ]
        },
    }
    out = call("POST", f"{BASE}:test", tk, body)
    hard = [i for i in out.get("issues", []) if i.get("severity") == "ERROR"]
    if hard:
        print("!! 编译错误")
        for i in hard:
            print("   ", json.dumps(i, ensure_ascii=False)[:500])
        raise SystemExit(1)
    return [(cases[i][0], rep.get("state", "?"))
            for i, rep in enumerate(out.get("testResults", []))]


def main() -> int:
    tk = token()
    src = live_source(tk)
    print(f"线上规则集：{len(src.splitlines())} 行")

    print("\n=== 打补丁前 ===")
    before = test_rules(tk, src)
    for lb, st in before:
        print(f"  {'PASS' if st == 'SUCCESS' else 'FAIL'} | {lb}")
    bad_before = sum(1 for _, st in before if st != "SUCCESS")

    already = "/friends/{friendId}" in src
    if already:
        print("\n好友子集合块已存在，无需补丁。")
        return 0 if bad_before == 0 else 1

    if ANCHOR not in src:
        print("ERROR: 未找到 users 锚点，规则结构可能已变。中止。")
        return 2

    merged = src.replace(ANCHOR, PATCH, 1)
    print(f"\n补丁后规则集：{len(merged.splitlines())} 行")

    print("\n=== 打补丁后 ===")
    after = test_rules(tk, merged)
    ok = 0
    for lb, st in after:
        good = st == "SUCCESS"
        ok += 1 if good else 0
        print(f"  {'PASS' if good else 'FAIL'} | {lb}")
    print(f"  --- {ok}/{len(after)} ---")

    if ok != len(after):
        print("!! 仍有用例未达预期，不部署。")
        return 1

    if "--deploy" not in sys.argv:
        print("\n（dry-run）加 --deploy 才会真正部署")
        return 0

    rs = call("POST", f"{BASE}/rulesets", tk,
              {"source": {"files": [{"name": "firestore.rules", "content": merged}]}})
    print("\n新建 ruleset:", rs["name"])
    call("PATCH", f"{BASE}/releases/cloud.firestore", tk, {
        "release": {
            "name": f"projects/{PROJECT}/releases/cloud.firestore",
            "rulesetName": rs["name"],
        },
        "updateMask": "rulesetName",
    })
    print("release 已更新")

    print("\n=== 部署后回读线上规则并复测 ===")
    after_deploy = test_rules(tk, live_source(tk))
    ok2 = sum(1 for _, st in after_deploy if st == "SUCCESS")
    print(f"  --- {ok2}/{len(after_deploy)} ---")
    return 0 if ok2 == len(after_deploy) else 1


if __name__ == "__main__":
    import os
    os.environ.setdefault("HTTPS_PROXY", "http://127.0.0.1:7897")
    sys.exit(main())
