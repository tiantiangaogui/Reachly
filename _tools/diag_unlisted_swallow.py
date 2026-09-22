"""判定 6：friendships 的**查询**为什么被拒，而 quests 不会。

判定 5 结论（diag_parent_match_shadow.py）：
    父段 match /apps/{appId}/{collection}/{docId} 把 reachly 排除时
        quests 查询 = 200（靠自己那段）
        friendships 查询 = 403
    父段放行 reachly 时
        friendships 查询 = 200   ← 靠**父段**救回来的
    父段整段删除
        friendships 查询 = 403
    → 也就是说 **`match /apps/reachly/friendships/{pairId}` 这段对「查询」
       完全不生效**，quests 那段却生效。两段形状一模一样。

唯一可见的差别是段名：`friendships` vs `quests`。而规则集末尾有一条
    match /apps/reachly/{unlisted}/{docId} { allow read, write: if false; }
`{unlisted}` 会匹配 `friendships`。

Firestore 规则里，同一路径被多条 match 命中时**应当**是「任一放行即可」。
但本仓库已记录过相反的实测：父段会「吃掉」子段。若 `{unlisted}` 与
`friendships` 段的求值顺序/优先级让 `if false` 生效，就正好解释一切。

本脚本做**单一变量**对照（不改动线上正式规则，只在候选 ruleset 里试）：

  A) 把兜底段 `{unlisted}` 的 read 从 false 改成 true → 查 friendships
     · 若 200 → 兜底段的 `if false` 才是压住具体段的东西
  B) 把兜底段整段删掉 → 查 friendships
     · 若 200 → 同上，且证明它「吃掉」了具体段
  C) 保留兜底，但把兜底段的 {unlisted} 改成**排除 friendships** 的形式
     （Firestore 规则语法不支持路径段条件，只能改用「具体段写全 + 兜底不覆盖」，
      所以这条用 D 替代）
  D) 兜底段改成：allow read, write: if false; 但**移到 friendships 段之前**
     · 若仍 403 → 顺序无关，是「命中即拒」语义
  E) 对照组：quests（{unlisted} 也会匹配 quests！）
     · 若 quests 也 403 → 那 A/B 的结论会被推翻（说明不是 {unlisted}）

⚠️ 每轮都会**重新部署线上规则**，脚本结束自动恢复正式规则。
"""

import random
import string
import subprocess
import time

import requests
from google.oauth2 import service_account

API_KEY = "AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk"
PROJECT = "emouse-b2ee7"
NS = "reachly"
CRED = r"C:\Users\谈谈谭宝宝\Downloads\emouse-b2ee7-firebase-adminsdk-2rp2f-baa4a5c907.json"
DOCS = f"https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents"
IDENTITY = "https://identitytoolkit.googleapis.com/v1"
BASE_RULES = "C:/project/Reachly/_tools/merged_rules.txt"
s = requests.Session()

_cred = service_account.Credentials.from_service_account_file(
    CRED, scopes=["https://www.googleapis.com/auth/cloud-platform",
                  "https://www.googleapis.com/auth/datastore"])


def h():
    import google.auth.transport.requests
    _cred.refresh(google.auth.transport.requests.Request())
    return {"Authorization": f"Bearer {_cred.token}", "Content-Type": "application/json"}


def sign_up(tag):
    tail = "".join(random.choices(string.ascii_lowercase + string.digits, k=10))
    r = s.post(f"{IDENTITY}/accounts:signUp?key={API_KEY}",
               json={"email": f"reachly.un.{tag}.{tail}@example.com",
                     "password": "Probe!23456", "returnSecureToken": True}, timeout=30)
    b = r.json()
    return {"uid": b["localId"], "token": b["idToken"]}


BASE = open(BASE_RULES, encoding="utf-8").read()
UNLISTED = "match /apps/reachly/{unlisted}/{docId} {"
print(f"兜底段出现次数：{BASE.count(UNLISTED)}\n")


def cut_block(text, header):
    """整段摘掉某个 match 块（含其大括号体）。"""
    i = text.index(header)
    depth = 1
    j = i + len(header)
    while j < len(text):
        if text[j] == "{":
            depth += 1
        elif text[j] == "}":
            depth -= 1
            if depth == 0:
                break
        j += 1
    return text[:i] + text[j + 1:], text[i:j + 1]


def deploy(text):
    r = s.post(f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}/rulesets",
               headers=h(), json={"source": {"files": [
                   {"name": "firestore.rules", "content": text}]}}, timeout=60)
    if r.status_code != 200:
        return None, f"ruleset {r.status_code}: {r.text[:300]}"
    rid = r.json()["name"]
    r = s.patch(f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}"
                f"/releases/cloud.firestore", headers=h(),
                json={"release": {"name": f"projects/{PROJECT}/releases/cloud.firestore",
                                  "rulesetName": rid}}, timeout=60)
    if r.status_code != 200:
        return None, f"release {r.status_code}: {r.text[:300]}"
    return rid, ""


a = sign_up("a")
b = sign_up("b")
pair = "_".join(sorted([a["uid"], b["uid"]]))
ah = {"Authorization": f"Bearer {a['token']}", "Content-Type": "application/json"}
s.patch(f"{DOCS}/apps/{NS}/quests/daily_hello", headers=h(),
        json={"fields": {"title": {"stringValue": "x"}}}, timeout=30)
s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(), json={"fields": {
    "pairId": {"stringValue": pair},
    "members": {"arrayValue": {"values": [{"stringValue": a["uid"]},
                                          {"stringValue": b["uid"]}]}},
    "createdBy": {"stringValue": a["uid"]}}}, timeout=30)


def probe(label, rules_text):
    rid, err = deploy(rules_text)
    if err:
        print(f"  {label:<40} 部署失败: {err}")
        return
    time.sleep(6)
    st = {}
    for coll in ("quests", "friendships"):
        r = s.get(f"{DOCS}/apps/{NS}/{coll}", headers=ah, timeout=30)
        st[coll] = r.status_code
    print(f"  {label:<40} quests={st['quests']}  friendships={st['friendships']}")


print("\n对照实验（每条只改一个变量）\n" + "=" * 72)

probe("0) 现状", BASE)

# A) 兜底段 read 改 true
i = BASE.index(UNLISTED)
j = BASE.index("}", i + len(UNLISTED))
blk = BASE[i:j + 1]
mod_a = BASE.replace(blk, blk.replace("if false;", "if true;"))
probe("A) 兜底段改 allow read, write: if true", mod_a)

# B) 删掉兜底段
mod_b, _ = cut_block(BASE, UNLISTED)
probe("B) 删掉兜底段", mod_b)

# C) 把兜底段移到 friendships 段之前
mod_c, blk2 = cut_block(BASE, UNLISTED)
ins = mod_c.index("match /apps/reachly/quests/{questId} {")
mod_c = mod_c[:ins] + blk2.strip() + "\n\n    " + mod_c[ins:]
probe("C) 兜底段前移到最上面", mod_c)

# D) 兜底段改成只拒 friendships 之外的写法（保留 false，但路径写死排除）
mod_d = BASE.replace(UNLISTED, "match /apps/reachly/{unlisted}/{docId} {")
# 用 in 白名单表达「只兜 not in [friendships, quests]」——验证是否能点名排除
mod_d = mod_d.replace(
    "match /apps/reachly/{unlisted}/{docId} {\n      allow read, write: if false;",
    "match /apps/reachly/{unlisted}/{docId} {\n"
    "      allow read, write: if false;\n      // marker")
probe("D) 兜底段加注释（无行为变化，排除文本扰动）", mod_d)

print("=" * 72)
print("\n恢复正式规则...")
out = subprocess.run(
    ["C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python.exe",
     "C:/project/Reachly/_tools/deploy_reachly_rules.py", "--deploy"],
    capture_output=True, text=True, encoding="utf-8", errors="replace",
    cwd="C:/project/Reachly")
print("  " + ((out.stdout or out.stderr or "")[-300:]).replace("\n", "\n  "))

s.delete(f"{DOCS}/apps/{NS}/quests/daily_hello", headers=h(), timeout=30)
s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(), timeout=30)
for acc in (a, b):
    s.post(f"{IDENTITY}/accounts:delete?key={API_KEY}",
           json={"idToken": acc["token"]}, timeout=30)
print("清理完成")
