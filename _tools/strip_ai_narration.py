"""把注释里的「会话自述」改成无时间、无第一人称的陈述。

要清掉的是**过程叙述**（谁在第几轮改了、我当时怎么想、第一版写成什么样），
保留的是**工程理由**（为什么必须是这个形状、踩过什么会复现的坑）。

历史细节不属于代码注释 —— 它们在 `reachly_app/DEPLOY_WEB.md` 里，
那是发布记录该待的地方。

用法：python strip_ai_narration.py [--dry]
"""

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "reachly_app/lib"

# (查找, 替换) —— 只做**短语级**替换，避免整行重写带来的误伤
PAIRS = [
    # —— 时间指代：去掉「第几轮 / 日期」——
    ("本轮第一版验收脚本就是这么误判成「没播」的",
     "验收脚本曾因此误判成「没播」"),
    ("上一轮我在这一点上判断错了：当时把已完成的任务留在下面的小行里",
     "曾经把已完成的任务留在下面的小行里"),
    ("本轮才补上的", "后补上的"),
    ("本轮加的", "新增的"),
    ("本轮就在这上面绕了一圈", "很容易让人找错页面"),
    ("包括我上一轮误判的", "包括曾误判的"),
    ("上一轮修好了", "曾经修好了"),
    ("它是我上一轮改动的副作用", "它是「主卡只取未完成」那次改动的副作用"),
    ("实测抓到：", "实测："),
    ("2026-09-22 从 `/call/incoming` 改名而来", "曾从 `/call/incoming` 改名而来"),
    ("路径 2026-09-22 由 `/call/incoming` 改名", "路径曾由 `/call/incoming` 改名"),
    ("⚠️ 文案在 2026-09-22 改过：原来的写法是", "⚠️ 文案曾写作"),
    ("## ★ 为什么本端也要结算（2026-09-22 改）", "## ★ 为什么本端也要结算"),
    ("2026-09-22：前三条已经从本页移除（用户要求），页面本身保留",
     "Notifications / Do Not Disturb / Privacy & Data 三条已从本页移除，页面本身保留"),
    ("2026-09-22 移除三行：Notifications", "已移除三行：Notifications"),
    ("历史教训：加好友时把对端名字", "教训：加好友时把对端名字"),
    # —— 第一人称「我」——
    ("我自己挂断时", "本端挂断时"),

    # —— 「第一版」：改成对「早先写法」的直接描述 ——
    ("第一版把 `filename` 写死成", "早先的实现把 `filename` 写死成"),
    ("第一版做成选中就立刻上传", "早先做成选中就立刻上传"),
    ("第一版这里写的是", "早先写的是"),
    ("第一版写成 `if (canRemove)`", "早先写成 `if (canRemove)`"),
    ("第一版把图标和", "早先的实现把图标和"),
    ("第一版按 2 去估", "曾按 2 去估"),
    ("第一版", "早先的实现"),

    # —— 「上一轮」（残余）——
    ("是自己上一轮写过的", "是自己刚写过的"),
]


def main() -> None:
    dry = "--dry" in sys.argv
    changed = 0
    for f in sorted(ROOT.rglob("*.dart")):
        s = f.read_text(encoding="utf-8")
        orig = s
        hits = []
        for old, new in PAIRS:
            if old in s:
                hits.append(f"{old[:28]} → {new[:28]}")
                s = s.replace(old, new)
        if s != orig:
            changed += 1
            rel = f.relative_to(ROOT)
            print(f"  {rel}  ({len(hits)} 处)")
            for h in hits:
                print(f"      {h}")
            if not dry:
                f.write_text(s, encoding="utf-8")
    print(f"\n{'（dry run）' if dry else ''}改动 {changed} 个文件")


if __name__ == "__main__":
    main()
