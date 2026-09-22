"""判定型诊断：把 friendships 的写规则逐步放宽，找出**究竟哪一条**把
浏览器的 `set()` 拒了。

做法（每轮：部署一条候选规则 → 跑浏览器加好友 → 看是否成功）：

  第 1 轮：只 require 登录（最宽）
            allow create, update: if request.auth != null;
  第 2 轮：加「是成员之一」
  第 3 轮：加 members.size()==2
  第 4 轮：加 request.resource.data.pairId == pairId
  第 5 轮：加 pairId.split('_') 含自己

第一个 FAIL 的那一轮，就是罪魁祸首。

⚠️ 这个脚本会**反复改动线上规则**，只在排查时用，跑完必须恢复
    `_tools/reachly_rules_block.txt` 里的正式规则。
"""
import random
import re
import string
import subprocess
import sys
import time

import requests
from google.oauth2 import service_account

PROJECT = "emouse-b2ee7"
CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
HERE = "C:/project/Reachly"
# 用 merged_rules.txt（base + Reachly 块），它才是真正部署上去的那份。
# current_rules.txt 是**部署前**的基线，里面没有 friendships 段。
BASE_RULES = f"{HERE}/_tools/merged_rules.txt"
NS = "reachly"

s = requests.Session()
_cred = service_account.Credentials.from_service_account_file(
    CRED, scopes=["https://www.googleapis.com/auth/cloud-platform"])


def ah():
    import google.auth.transport.requests
    _cred.refresh(google.auth.transport.requests.Request())
    return {"Authorization": f"Bearer {_cred.token}", "Content-Type": "application/json"}


# 取当前线上规则的「基础部分」，把 friendships 那段替换成候选版本
BASE = open(BASE_RULES, encoding="utf-8").read()

FRIEND_BLOCK_START = "match /apps/reachly/friendships/{pairId} {"


def build_rules(candidate_body: str) -> str:
    """把基础规则里 friendships 那段替换成候选 body。

    ⚠️ 括号匹配必须**从 START 之后**开始。`...{pairId} {` 里的 `{pairId}`
    自己带一对大括号，从 i 起扫会让 depth 在占位符处 1→2→1，后续全错，
    替换结果退化成 `} {` + 旧正文。正解见 find_query_provable_read_rule.py。
    """
    i = BASE.index(FRIEND_BLOCK_START)
    depth = 1
    j = i + len(FRIEND_BLOCK_START)
    while j < len(BASE):
        if BASE[j] == "{":
            depth += 1
        elif BASE[j] == "}":
            depth -= 1
            if depth == 0:
                break
        j += 1
    return BASE[:i] + candidate_body + BASE[j + 1:]


def deploy(rules_text: str) -> str:
    r = s.post(f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}/rulesets",
               headers=ah(),
               json={"source": {"files": [{"name": "firestore.rules",
                                            "content": rules_text}]}},
               timeout=60)
    if r.status_code != 200:
        raise SystemExit(f"建 ruleset 失败 {r.status_code}: {r.text[:400]}")
    rid = r.json()["name"]
    r = s.patch(f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}"
                f"/releases/cloud.firestore",
                headers=ah(),
                json={"release": {"name": f"projects/{PROJECT}/releases/cloud.firestore",
                                  "rulesetName": rid}},
                timeout=60)
    if r.status_code != 200:
        raise SystemExit(f"发布失败 {r.status_code}: {r.text[:400]}")
    return rid


def run_browser_add_friend() -> tuple[bool, str]:
    """跑一次双账号加好友，返回 (是否成功, 关键文本)。"""
    out = subprocess.run(
        ["C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/versions/22.22.2-3/node.exe",
         "verify_two_account_friend_e2e.js"],
        cwd=f"{HERE}/_verify/live", capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=900)
    txt = out.stdout or ""
    # 关键判据：好友列表里有没有出现对方
    ok = "★ A 的好友列表出现 Bobby" in txt and "PASS | ★ A 的好友列表出现 Bobby" in txt
    tail = "\n".join([l for l in txt.splitlines()
                      if "好友列表" in l or "Couldn" in l or "邀请码 =" in l
                      or "PASS |" in l or "FAIL |" in l][-14:])
    return ok, tail


CANDIDATES = [
    ("第1轮：只要求登录",
     """match /apps/reachly/friendships/{pairId} {
      allow read, create, update, delete: if request.auth != null;
    }"""),
    ("第2轮：+ 是成员之一",
     """match /apps/reachly/friendships/{pairId} {
      allow read, delete: if request.auth != null
                 && request.auth.uid in resource.data.members;
      allow create, update: if request.auth != null
                 && request.auth.uid in request.resource.data.members;
    }"""),
    ("第3轮：+ members.size()==2",
     """match /apps/reachly/friendships/{pairId} {
      allow read, delete: if request.auth != null
                 && request.auth.uid in resource.data.members;
      allow create, update: if request.auth != null
                 && request.auth.uid in request.resource.data.members
                 && request.resource.data.members.size() == 2;
    }"""),
    ("第4轮：+ pairId 字段 == 文档 id",
     """match /apps/reachly/friendships/{pairId} {
      allow read, delete: if request.auth != null
                 && request.auth.uid in resource.data.members;
      allow create, update: if request.auth != null
                 && request.auth.uid in request.resource.data.members
                 && request.resource.data.members.size() == 2
                 && request.resource.data.pairId == pairId;
    }"""),
    ("第5轮：+ pairId.split('_') 含自己（= 正式规则）",
     """match /apps/reachly/friendships/{pairId} {
      allow read, delete: if request.auth != null
                 && request.auth.uid in resource.data.members;
      allow create: if request.auth != null
                 && (pairId.split('_')[0] == request.auth.uid
                     || pairId.split('_')[1] == request.auth.uid)
                 && request.resource.data.members is list
                 && request.auth.uid in request.resource.data.members
                 && request.resource.data.members.size() == 2
                 && request.resource.data.pairId == pairId;
      allow update: if request.auth != null
                 && request.auth.uid in resource.data.members
                 && request.resource.data.members is list
                 && request.resource.data.members.size() == 2
                 && request.auth.uid in request.resource.data.members
                 && request.resource.data.pairId == pairId;
    }"""),
]

def main():
    print("开始逐轮放宽规则，定位失败条件...\n")
    verdict = None
    for label, body in CANDIDATES:
        print("=" * 64)
        print(label)
        deploy(build_rules(body))
        print("  规则已部署，等 15s 生效...")
        time.sleep(15)
        ok, tail = run_browser_add_friend()
        print(f"  --> 加好友{'成功' if ok else '失败'}")
        print("  关键输出：")
        for l in tail.splitlines():
            print("    " + l)
        if ok:
            print(f"\n>>> 结论：能通过的最宽规则是上面这条；失败点在它**之后**加的条件。")
            verdict = label
            break
        print()

    print("\n" + "=" * 64)
    if verdict:
        print(f"第一个通过的候选：{verdict}")
    else:
        print("全部候选都失败 —— 问题不在 friendships 写规则本身。")
    print("注意：请手动恢复正式规则（deploy_reachly_rules.py --deploy）。")


if __name__ == "__main__":
    main()
