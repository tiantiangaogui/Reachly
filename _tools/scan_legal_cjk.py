"""扫描法律正文里的中日韩字符（CJK）。

用途：法律文本是**面向美国用户**的，正文里不该出现中文。
内部注记（`[实现] ...`）曾经混在正文里 —— 它在源码里看得见、在应用内
用户也看得见，还会被导出到 App Store 提交用的文件里。

用法：python scan_legal_cjk.py          # 扫源码 + 导出件
"""

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "reachly_app/lib/core/legal/legal_documents.dart"
OUT = ROOT / "docs/legal"

CJK = re.compile(r"[\u3000-\u303f\u3400-\u4dbf\u4e00-\u9fff\uff00-\uffef]")
# 单引号字符串字面量
LITERAL = re.compile(r"'((?:[^'\\]|\\.)*)'")


def scan_source() -> int:
    src = SRC.read_text(encoding="utf-8")
    i = src.index("const LegalDocument kTermsOfService")
    hits = 0
    for name, seg in (
        ("terms", src[i : src.index("const LegalDocument kPrivacyPolicy")]),
        ("privacy", src[src.index("const LegalDocument kPrivacyPolicy") :]),
    ):
        bad = []
        for lit in LITERAL.findall(seg):
            if CJK.search(lit):
                bad.append(lit)
        hits += len(bad)
        print(f"  [源码] {name:8s} 含中文的字面量 {len(bad)} 处")
        for b in bad[:12]:
            print(f"      {b[:96]!r}")
    return hits


def scan_files() -> int:
    hits = 0
    for f in sorted(OUT.glob("*")):
        text = f.read_text(encoding="utf-8")
        found = CJK.findall(text)
        hits += len(found)
        print(f"  [导出] {f.name:26s} 中文 {len(found)} 处  {''.join(sorted(set(found)))[:40]}")
    return hits


def main() -> int:
    print("=== 源码（用户可见的字符串）===")
    a = scan_source()
    print("\n=== 导出件 ===")
    b = scan_files()
    print()
    if a or b:
        print(f"❌ 源码 {a} 处 / 导出 {b} 处 含中文")
        return 1
    print("✅ 正文里没有中文")
    return 0


if __name__ == "__main__":
    sys.exit(main())
