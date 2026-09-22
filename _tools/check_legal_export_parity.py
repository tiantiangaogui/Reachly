"""校验导出的 md/html 与源码**内容对等**。

背景：`docs/legal/*.md|html` 是从 `lib/core/legal/legal_documents.dart`
生成的。生成脚本正确时它们必然一致；但「必然」是推理，不是证据 ——
字符串转义、相邻字面量拼接、HTML 实体转义这三处都可能在生成时吃掉内容。
所以这个脚本把源码里的每一段文字都拿去两个产物里找一遍。

用法：python check_legal_export_parity.py
"""

import html
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "reachly_app/lib/core/legal/legal_documents.dart"
OUT = ROOT / "docs/legal"

# Dart 单引号字符串字面量（含转义）。用原始字符串避免二次转义。
LITERAL = re.compile(r"'((?:[^'\\]|\\.)*)'")

PAIRS = [
    ("terms", "kTermsOfService", "kPrivacyPolicy", "terms-of-service"),
    ("privacy", "kPrivacyPolicy", None, "privacy-policy"),
]


def unescape(s: str) -> str:
    """还原 Dart 字符串字面量里的转义。

    ⚠️ `\\uXXXX` **必须解**：源码里写的是 `\\u2019`，
    而产物里是真正的 `’`。不解的话，凡是含弯引号/破折号的句子
    都会被误报成「没进导出件」—— 第一版就这样报了 38 处假缺失。
    """
    s = s.replace("\\'", "'").replace('\\"', '"').replace("\\n", "\n")
    s = re.sub(
        r"\\u\{([0-9a-fA-F]+)\}",
        lambda m: chr(int(m.group(1), 16)),
        s,
    )
    s = re.sub(r"\\u([0-9a-fA-F]{4})", lambda m: chr(int(m.group(1), 16)), s)
    return s


def chunks(seg: str, min_len: int = 25) -> list[str]:
    out = []
    for lit in LITERAL.findall(seg):
        s = unescape(lit)
        if len(s.strip()) >= min_len:
            out.append(s.strip())
    return out


def present(chunk: str, text: str) -> bool:
    """这段源码文本是否出现在产物里。

    两种形态要处理：

    1. **无插值**：直接子串匹配。`&`/`<`/`>`/`"` 在 HTML 里会变成实体，
       所以对 HTML 还要试一次转义后的形态。
    2. **含 `$ident` 插值**：源码里写的是 `$kLegalContactEmail`，
       产物里是运行期替换后的 `support@reachly.app`。
       把插值位置当通配符，逐个检查**静态片段**都在。
       （不做这一步会误报 4 处「缺失」，而那 4 处恰恰是文案正常的。）
    """
    if "$" not in chunk:
        return chunk in text
    parts = [
        p for p in re.split(r"\$[A-Za-z_][A-Za-z0-9_]*", chunk)
        if len(p.strip()) >= 15
    ]
    return all(p in text for p in parts)


def present_in_html(chunk: str, text: str) -> bool:
    if present(chunk, text):
        return True
    return present(html.escape(chunk, quote=True), text)


def main() -> int:
    src = SRC.read_text(encoding="utf-8")
    i = src.index("const LegalDocument " + PAIRS[0][1])
    j = src.index("const LegalDocument " + PAIRS[1][1])

    total_missing = 0
    for name, _start, _end, slug in PAIRS:
        seg = src[i:j] if name == "terms" else src[j:]
        md = (OUT / f"{slug}.md").read_text(encoding="utf-8")
        ht = (OUT / f"{slug}.html").read_text(encoding="utf-8")

        parts = chunks(seg)
        missing = []
        for c in parts:
            in_md = present(c, md)
            in_ht = present_in_html(c, ht)
            if not (in_md and in_ht):
                missing.append((c[:80], in_md, in_ht))

        total_missing += len(missing)
        print(f"  {name:8s} 源码片段 {len(parts):3d} 段 → 缺失 {len(missing)}")
        for text, in_md, in_ht in missing[:6]:
            print(f"      ✗ md={in_md} html={in_ht}  {text!r}")

    print()
    if total_missing:
        print(f"❌ 有 {total_missing} 段没进导出件")
        return 1
    print("✅ 内容对等：源码里每一段文字都能在两个产物里找到")
    return 0


if __name__ == "__main__":
    sys.exit(main())
