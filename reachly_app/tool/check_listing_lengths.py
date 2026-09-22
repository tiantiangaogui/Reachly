"""校验 product-design-spec.md §16 里各字段的字符数。

App Store Connect 的字段上限是硬约束，超了提交框会截断。
**手数的字符数几乎必然有偏差**，所以每次改文案都要重跑这个脚本。

用法：
    python tool/check_listing_lengths.py

"""
from __future__ import annotations

import re
import sys
from pathlib import Path

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

# 字段名 -> (上限, 提取用的唯一锚点行)
# 锚点用「紧邻代码块上方的那句加粗标题」，避免按索引取块 —— 文档里一旦
# 新增代码块，索引就会整体漂移，把 Keywords 当 Description 校验。
FIELDS: list[tuple[str, int, str]] = [
    ("App Name（主）", 30, "**主名称（推荐）**"),
    ("App Name（备选）", 30, "**备选（若需在名称内带上品类词，提高搜索命中）**"),
    ("Subtitle（主）", 30, "**主副标题（推荐）**"),
    ("Subtitle（备选 A）", 30, "**备选 A（偏向搜索量，牺牲差异性）**"),
    ("Keywords", 100, "英文逗号分隔，**逗号后不加空格**"),
    ("Description", 4000, "> 前 3 行（约 150 字符）决定用户在折叠前是否继续读，必须自带完整钩子。"),
    ("What's New", 4000, "### 16.7 What's New（4000 字符上限，v1.0 首版）"),
    ("Review Notes", 4000, "### 16.10 审核备注（Review Notes，英文，四段式）"),
]

PROMO_LIMIT = 170
PROMO_ANCHORS = [
    ("Promotional Text（首发）", "**首发版**"),
    ("Promotional Text（备用）", "**可直接替换的备用（用于换季 / 榜单冲刺）**"),
    ("Promotional Text（节日）", "**节日版（用于节假日前后）**"),
]


def fenced_blocks_after(text: str, anchor: str) -> list[str]:
    """取锚点之后出现的第一批 ``` 代码块（连续段内的全部块）。"""
    idx = text.find(anchor)
    if idx < 0:
        return []
    rest = text[idx + len(anchor):]
    return re.findall(r"```[a-z]*\n(.*?)\n```", rest, re.S)


def find_doc() -> Path:
    """定位 product-design-spec.md。

    用「从脚本位置向上找」而不是写死相对路径：这个脚本可能从
    `reachly_app/` 或仓库根目录被调用，写死 `docs/...` 在另一种情况下就找不到。
    """
    here = Path(__file__).resolve()
    for parent in here.parents:
        candidate = parent / "docs" / "product-design-spec.md"
        if candidate.is_file():
            return candidate
    raise SystemExit("找不到 docs/product-design-spec.md")


def main() -> int:
    doc = find_doc().read_text(encoding="utf-8")
    section = doc.find("## 16. 上架资料包")
    if section < 0:
        print("找不到 §16 上架资料包")
        return 1
    # 只在本章内查找，避免命中前文的其它代码块
    end = doc.find("## 附录：相关文件索引", section)
    body = doc[section:end if end > 0 else len(doc)]

    failures: list[str] = []
    print(f"{'字段':<26} {'实测':>6} {'上限':>6}   余量")
    print("-" * 58)

    for name, limit, anchor in FIELDS:
        blocks = fenced_blocks_after(body, anchor)
        if not blocks:
            print(f"{name:<26} {'—':>6} {limit:>6}   ⚠️ 没找到代码块（锚点可能已被改动）")
            failures.append(name)
            continue
        value = blocks[0]
        n = len(value)
        slack = limit - n
        mark = "OK " if n <= limit else "超限"
        print(f"{name:<26} {n:>6} {limit:>6}   {slack:+4d}  {mark}")
        if n > limit:
            failures.append(f"{name} 超限 {n - limit} 字符")

    for name, anchor in PROMO_ANCHORS:
        blocks = fenced_blocks_after(body, anchor)
        if not blocks:
            print(f"{name:<26} {'—':>6} {PROMO_LIMIT:>6}   ⚠️ 没找到代码块")
            failures.append(name)
            continue
        n = len(blocks[0])
        print(f"{name:<26} {n:>6} {PROMO_LIMIT:>6}   {PROMO_LIMIT - n:+4d}  "
              f"{'OK ' if n <= PROMO_LIMIT else '超限'}")
        if n > PROMO_LIMIT:
            failures.append(f"{name} 超限 {n - PROMO_LIMIT} 字符")

    # Keywords 的两条附加规矩：不能有空格、不能重复 Name/Subtitle 里的词
    kw_blocks = fenced_blocks_after(body, "英文逗号分隔，**逗号后不加空格**")
    if kw_blocks:
        kw = kw_blocks[0]
        if " " in kw:
            failures.append(f"Keywords 含空格（浪费字符且不参与索引）：{kw!r}")
        banned = {"reachly", "call", "daily", "quests", "quest", "streak", "streaks"}
        hits = sorted({w for w in kw.split(",") if w.strip().lower() in banned})
        if hits:
            failures.append(f"Keywords 重复了 App Name / Subtitle 已有的词：{hits}")
        print()
        print(f"Keywords 词数：{len(kw.split(','))}")

    print()
    if failures:
        print("❌ 未通过：")
        for f in failures:
            print("   -", f)
        return 1
    print("✅ 所有字段长度合规")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
