"""达标通话后，逐集合回读 Firestore 断言行数。

为什么用 Admin SDK 而不是浏览器 console：
  Web SDK 走 gRPC-Web，所有写复用一条 POST /Write/channel，
  网络面板里看不到具体文档路径。只有服务端回读才能证明
  「哪些集合真的落库了」。

用法：
  python assert_pass_path.py <uid>
  python assert_pass_path.py <uid> --lists   # 额外打印文档内容
"""
from __future__ import annotations

import argparse
import os
import sys
from typing import Any

import firebase_admin
from firebase_admin import credentials, firestore

CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
NS = "apps/reachly"


def init() -> Any:
    if not firebase_admin._apps:
        firebase_admin.initialize_app(credentials.Certificate(CRED))
    return firestore.client()


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("uid")
    ap.add_argument("--lists", action="store_true", help="打印文档内容")
    args = ap.parse_args()
    uid: str = args.uid

    db = init()

    # 每个集合的「应然」判据
    checks: list[tuple[str, str, list[Any]]] = []

    # 1) 统计主文档（文档 ID 就是 uid）
    stats_doc = db.document(f"{NS}/user_stats/{uid}").get()
    checks.append(("user_stats", "文档存在且 totalCalls >= 1",
                   [stats_doc.exists, (stats_doc.to_dict() or {}).get("totalCalls", 0)]))

    # 2) 任务进度（docId = {uid}_{questId}_{periodKey}）
    qp = db.collection(f"{NS}/quest_progress").stream()
    qp_docs = [d for d in qp if d.id.startswith(f"{uid}_")]
    checks.append(("quest_progress", "至少 1 行且 completedCount >= 1",
                   [len(qp_docs) >= 1,
                    max((d.to_dict().get("completedCount", 0) for d in qp_docs), default=0)]))

    # 3) 通话记录
    cr = [d for d in db.collection(f"{NS}/call_records").stream()
          if d.id.startswith(f"{uid}_")]
    passed_rows = [d for d in cr if d.to_dict().get("passed") is True]
    checks.append(("call_records", "至少 1 行 passed=true",
                   [len(cr) >= 1, len(passed_rows) >= 1]))

    # 4) 频控计数器（docId = {uid}_daily_{periodKey}）
    ct = [d for d in db.collection(f"{NS}/counters").stream()
          if d.id.startswith(f"{uid}_")]
    checks.append(("counters", "至少 1 行且 userDailyQuests >= 1",
                   [len(ct) >= 1,
                    max((d.to_dict().get("userDailyQuests", 0) for d in ct), default=0)]))

    # 5) 成就进度
    ach = [d for d in db.collection(f"{NS}/user_achievements").stream()
           if d.id.startswith(f"{uid}_")]
    checks.append(("user_achievements", "至少 1 行",
                   [len(ach) >= 1, len(ach)]))

    # 6) 好友子集合
    fr = list(db.collection(f"{NS}/users/{uid}/friends").stream())
    checks.append(("users/*/friends", "至少 1 行",
                   [len(fr) >= 1, len(fr)]))

    # 7) 反例：模板集合不应被客户端改写（这里只确认存在）
    tpl = [d for d in db.collection(f"{NS}/quests").limit(1).stream()]
    checks.append(("quests(模板)", "存在种子数据（只读）",
                   [len(tpl) >= 1, len(tpl)]))

    print(f"uid = {uid}")
    print(f"{'集合':<24} {'结果':<6} {'判据':<32} 实测")
    print("-" * 92)
    passed = 0
    for name, desc, vals in checks:
        ok = bool(vals[0]) and (len(vals) < 2 or bool(vals[1]))
        passed += 1 if ok else 0
        detail = " / ".join(str(v) for v in vals)
        print(f"{name:<24} {'PASS' if ok else 'FAIL':<6} {desc:<32} {detail}")
    print("-" * 92)
    print(f"SCORE pass={passed}/{len(checks)}")

    if args.lists:
        print("\n===== 文档内容 =====")
        if stats_doc.exists:
            print("[user_stats]")
            for k, v in (stats_doc.to_dict() or {}).items():
                print(f"    {k} = {v}")
        for label, docs in (("quest_progress", qp_docs), ("call_records", cr),
                            ("counters", ct), ("user_achievements", ach),
                            ("friends", fr)):
            if not docs:
                continue
            print(f"\n[{label}] {len(docs)} 行")
            for d in docs[:6]:
                body = d.to_dict()
                print(f"    {d.id}")
                print(f"        { {k: body[k] for k in list(body)[:8]} }")

    return 0 if passed == len(checks) else 1


if __name__ == "__main__":
    os.environ.setdefault("HTTPS_PROXY", "http://127.0.0.1:7897")
    sys.exit(main())
