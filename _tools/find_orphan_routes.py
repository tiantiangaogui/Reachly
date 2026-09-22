"""找出**没有任何入口**的路由（死页面）。

判据：`router.dart` 里声明的每个 path，在 `lib/` 里除了路由定义本身，
应当至少被 `push` / `go` / `pushReplacement` 引用一次。

⚠️ 项目没有版本管理，删代码不可逆 —— 所以本脚本只**报告**，不删。
删之前先把文件归档到 `reachly_app/_archive/`。
"""

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "reachly_app"
LIB = ROOT / "lib"

router = (LIB / "app/router.dart").read_text(encoding="utf-8")
paths = sorted(set(re.findall(r"path: '(/[^']*)'", router)))

# 收集所有「跳转引用」的文本（排除 router.dart 自己）
refs = []
for f in LIB.rglob("*.dart"):
    if f.name == "router.dart":
        continue
    refs.append((f, f.read_text(encoding="utf-8")))

# 还要看 web/ 与 test/，线上入口可能写在宿主页面里
for extra in (ROOT / "web", ROOT / "test"):
    if extra.exists():
        for f in extra.rglob("*"):
            if f.is_file() and f.suffix in (".html", ".js", ".dart"):
                try:
                    refs.append((f, f.read_text(encoding="utf-8")))
                except UnicodeDecodeError:
                    pass

# 带参数的路由（`/call/active?callId=`）按前缀比对
print(f"router.dart 声明 {len(paths)} 条路由\n")
orphans = []
for p in paths:
    hits = []
    for f, text in refs:
        if f"'{p}" in text or f'"{p}' in text:
            hits.append(f)
    if not hits:
        orphans.append(p)
        print(f"  ✗ 无入口  {p}")
    else:
        rel = hits[0].relative_to(ROOT)
        print(f"  ✓ {p:34s} ← {rel}")

print()
if orphans:
    print(f"⚠️  {len(orphans)} 条路由没有任何入口：")
    for p in orphans:
        print(f"     {p}")
    print("\n（这些是死页面候选。删除前请先归档；注意有些可能是给深链留的入口。）")
    sys.exit(0)
print("✅ 所有路由都有入口")
