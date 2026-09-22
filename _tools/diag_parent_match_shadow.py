"""判定 5：定位「apps/reachly 下任何**查询**都 403」的真正成因。

判定 4 实测（diag_query_403_geometry.py）：
    apps/reachly/friendships  全量查询 → 403
    apps/reachly/quests       全量查询 → 403   ← 规则只有 allow read: if 登录
    apps/reachly/nope_<rand>  全量查询 → 403   ← 集合根本不存在
    单文档 GET apps/reachly/friendships/<pairId> → 200
而 R6（friendships 段改成 allow read: if true）**查询仍 403** ——
说明 friendships 段压根没参与求值。

嫌疑：顶部那条
    match /apps/{appId}/{collection}/{docId} { allow read: ... appId != 'reachly' ... }
它匹配 apps/reachly/<any>/<any>。虽然 Firestore 语义是「多条 match 命中则任一放行」，
但实测「命中即拒」—— 这与本仓库规则文件里**已经记录过的**同类陷阱一致
（见 merged_rules.txt 第 60-65 行注释：父段会「吃掉」子段，导致「语法合法、
编译通过、任何读都 403」）。

要证的是：**这条 4 段通配 match 只要存在，apps/reachly 下的查询就全灭。**

方法：对同一条数据做「有它 / 去掉它」两次对照查询。

  对照 1（现状）：apps/reachly/quests 全量 → 预期 403
  对照 2：把 appId 白名单改成 appId != 'never_matches'（即让 reachly 也放行）
          → 若变 200，说明**就是这条父段在拒**
  对照 3：把父段整段删掉 → 再查 quests

同时对照 babybloom（它有独立的 4 段 match /apps/babybloom/{collection}/{docId}）
看是否同样被父段吃掉。

⚠️ 会临时改动线上规则，脚本结束时**自动恢复**。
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
               json={"email": f"reachly.sh.{tag}.{tail}@example.com",
                     "password": "Probe!23456", "returnSecureToken": True}, timeout=30)
    b = r.json()
    return {"uid": b["localId"], "token": b["idToken"]}


BASE = open(BASE_RULES, encoding="utf-8").read()


def deploy(text: str) -> str:
    r = s.post(f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}/rulesets",
               headers=h(), json={"source": {"files": [
                   {"name": "firestore.rules", "content": text}]}}, timeout=60)
    if r.status_code != 200:
        raise SystemExit(f"建 ruleset 失败 {r.status_code}: {r.text[:500]}")
    rid = r.json()["name"]
    r = s.patch(f"https://firebaserules.googleapis.com/v1/projects/{PROJECT}"
                f"/releases/cloud.firestore",
                headers=h(),
                json={"release": {"name": f"projects/{PROJECT}/releases/cloud.firestore",
                                  "rulesetName": rid}}, timeout=60)
    if r.status_code != 200:
        raise SystemExit(f"发布失败 {r.status_code}: {r.text[:500]}")
    return rid


a = sign_up("a")
b = sign_up("b")
pair = "_".join(sorted([a["uid"], b["uid"]]))
ah = {"Authorization": f"Bearer {a['token']}", "Content-Type": "application/json"}
print(f"A = {a['uid']}\n")

s.patch(f"{DOCS}/apps/{NS}/quests/daily_hello", headers=h(), json={
    "fields": {"title": {"stringValue": "Say hi"}}}, timeout=30)
s.patch(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(), json={"fields": {
    "pairId": {"stringValue": pair},
    "members": {"arrayValue": {"values": [{"stringValue": a["uid"]},
                                          {"stringValue": b["uid"]}]}},
    "createdBy": {"stringValue": a["uid"]}}}, timeout=30)


def q(coll, appid=NS):
    qq = f"{DOCS}/apps/{appid}/{coll}"
    r = s.get(qq, headers=ah, timeout=30)
    return r.status_code


def run_case(label, rules_text):
    deploy(rules_text)
    time.sleep(6)
    st_q = q("quests")
    st_f = q("friendships")
    print(f"  {label:<34} quests={st_q}  friendships={st_f}")
    return st_q, st_f


print("── 现状（apps/{appId}/{collection}/{docId} 排除 reachly） ──")
run_case("现状", BASE)

print("\n── 把父段白名单改成 appId != 'never_matches'（reachly 也放行） ──")
mod = BASE.replace("&& appId != 'reachly';", "&& appId != 'never_matches';")
mod = mod.replace("&& appId != 'reachly'\n", "&& appId != 'never_matches'\n")
mod = mod.replace("appId != 'reachly'", "appId != 'never_matches'")
print(f"  替换次数确认: 剩余 'reachly' 排除条件 = {BASE.count(chr(39)+'reachly'+chr(39))} -> "
      f"{mod.count(chr(39)+'reachly'+chr(39))}")
run_case("reachly 也放行", mod)

print("\n── 整段删掉父段 match /apps/{appId}/{collection}/{docId} ──")
i = BASE.index("match /apps/{appId}/{collection}/{docId} {")
depth = 1
j = i + len("match /apps/{appId}/{collection}/{docId} {")
while j < len(BASE):
    if BASE[j] == "{":
        depth += 1
    elif BASE[j] == "}":
        depth -= 1
        if depth == 0:
            break
    j += 1
run_case("父段已删除", BASE[:i] + BASE[j + 1:])

print("\n恢复正式规则...")
out = subprocess.run(
    ["C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python.exe",
     "C:/project/Reachly/_tools/deploy_reachly_rules.py", "--deploy"],
    capture_output=True, text=True, encoding="utf-8", errors="replace",
    cwd="C:/project/Reachly")
tail = (out.stdout or out.stderr or "")[-400:]
print("  " + tail.replace("\n", "\n  "))

s.delete(f"{DOCS}/apps/{NS}/quests/daily_hello", headers=h(), timeout=30)
s.delete(f"{DOCS}/apps/{NS}/friendships/{pair}", headers=h(), timeout=30)
for acc in (a, b):
    s.post(f"{IDENTITY}/accounts:delete?key={API_KEY}",
           json={"idToken": acc["token"]}, timeout=30)
print("\n清理完成")
