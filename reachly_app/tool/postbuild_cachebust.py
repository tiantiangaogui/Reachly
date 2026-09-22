#!/usr/bin/env python3
"""Flutter Web 构建后处理：给入口脚本加内容哈希名，绕开 CDN 按路径缓存。

背景：CloudStudio 边缘节点按「路径」缓存 main.dart.js，忽略查询串，
导致重新部署后用户仍拿到旧 bundle（每次都要等缓存过期）。
把入口改名成 main.<hash>.js 后，路径本身是新的一从未缓存过，
每次部署都能立即生效；文件名随内容变化，浏览器缓存也不会串版本。

用法：
    python postbuild_cachebust.py build/web
"""
import hashlib
import pathlib
import re
import sys

# 只匹配 `main.<16位hex>.js`，绝不匹配入口本身 `main.dart.js`。
# 早期版本用 glob("main.*.js") 清理旧文件，结果把入口自己也删掉了 ——
# 表现为构建产物里 main.dart.js 凭空消失、index.html 指向不存在的文件。
HASHED_ENTRY = re.compile(r"^main\.[0-9a-f]{16}\.js$")


def main() -> int:
    root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "build/web")
    index = root / "index.html"
    entry = root / "main.dart.js"

    if not index.exists():
        print(f"[cachebust] index.html not found in {root}", file=sys.stderr)
        return 1
    if not entry.exists():
        print(f"[cachebust] main.dart.js not found in {root}", file=sys.stderr)
        return 1

    digest = hashlib.sha256(entry.read_bytes()).hexdigest()[:16]
    versioned = root / f"main.{digest}.js"

    # 清掉上一次构建留下的 main.<hash>.js，避免部署包里堆积死文件。
    for old in root.iterdir():
        if old.is_file() and HASHED_ENTRY.match(old.name) and old.name != versioned.name:
            old.unlink()

    if versioned.exists():
        versioned.unlink()
    entry.rename(versioned)

    html = index.read_text(encoding="utf-8")
    html = html.replace('"mainJsPath":"main.dart.js"',
                        f'"mainJsPath":"main.{digest}.js"')
    html = html.replace('mainJsPath??"main.dart.js"',
                        f'mainJsPath??"main.{digest}.js"')
    index.write_text(html, encoding="utf-8")

    # `flutter_bootstrap.js` 是**独立的兜底引导脚本**（当 index.html 里内联的
    # 引导被移除或未生效时才会被用到）。它内部同样带一份
    # `"mainJsPath":"main.dart.js"`，而 main.dart.js 已被改名 ——
    # 不改它就会保留一个指向**不存在文件**的路径，一旦走到兜底分支就是白屏。
    # 所以一并改写，保持两处一致。
    bootstrap = root / "flutter_bootstrap.js"
    if bootstrap.exists():
        js = bootstrap.read_text(encoding="utf-8")
        js = js.replace('"mainJsPath":"main.dart.js"',
                        f'"mainJsPath":"main.{digest}.js"')
        # 打包产物里这一处是**压缩后**的 `e.mainJsPath??"main.dart.js"`
        # （键没有引号），与上面那条不是同一个字符串，必须单独替。
        js = js.replace('mainJsPath??"main.dart.js"',
                        f'mainJsPath??"main.{digest}.js"')
        bootstrap.write_text(js, encoding="utf-8")

    # 服务端渲染时可能残留对旧名字的引用，兜底再扫一遍。
    leftover = re.findall(r'main\.dart\.js', html)
    boot_left = (re.findall(r'main\.dart\.js', bootstrap.read_text(encoding="utf-8"))
                 if bootstrap.exists() else [])
    print(f"[cachebust] main.dart.js -> main.{digest}.js ({versioned.stat().st_size} bytes)")
    print(f"[cachebust] remaining 'main.dart.js' references: "
          f"index.html={len(leftover)}, flutter_bootstrap.js={len(boot_left)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
