"""交付包出厂校验。

一个交付包最要命的两种问题，都是「打开时看不出来」的：

  1. **夹带机密** —— `_deploy/.env` 里的 Agora App Certificate。
     发现得晚就是在别人服务器上泄露了。
  2. **收到后编译不过** —— 例如漏了 `_vendor`（pubspec 的路径依赖）或
     `reachly_app/web/vendor/` 下的脚本。所以必须真的解开、真的跑一遍。

用法：python verify_delivery.py
"""

import pathlib
import re
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
ZIP = ROOT / "_delivery" / "Reachly_交付包.zip"
ENV = ROOT / "_deploy" / ".env"

# 包里必须存在的关键路径（少了任何一项，接手方就得多问一轮）
REQUIRED = [
    "Reachly_交付包/README.md",
    "Reachly_交付包/文件清单.md",
    "Reachly_交付包/reachly_app/pubspec.yaml",
    "Reachly_交付包/reachly_app/lib/main.dart",
    "Reachly_交付包/reachly_app/web/index.html",
    "Reachly_交付包/reachly_app/web/vendor/iris-web-rtc.js",
    "Reachly_交付包/reachly_app/web/vendor/AgoraRTC_N-4.24.8.js",
    "Reachly_交付包/reachly_app/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png",
    "Reachly_交付包/reachly_app/tool/postbuild_cachebust.py",
    "Reachly_交付包/_vendor/agora_rtc_engine/pubspec.yaml",
    "Reachly_交付包/_deploy/server.js",
    "Reachly_交付包/_deploy/.env.example",
    "Reachly_交付包/docs/legal/privacy-policy.html",
    "Reachly_交付包/docs/legal/terms-of-service.html",
    "Reachly_交付包/assets/logo/reachly-logo-b-bubbles.png",
]

# 包里**不允许**出现的东西（构建产物 / 机密 / 历史包袱）
FORBIDDEN_PATTERNS = [
    r"/build/",
    r"\.dart_tool/",
    r"_deploy/web/",
    r"_deploy/\.env$",
    r"_tokenserver/",
    r"_badges/raw/",
    r"_archive/",
]


def main() -> int:
    if not ZIP.exists():
        print(f"❌ 找不到 {ZIP}")
        return 1
    zf = zipfile.ZipFile(ZIP)
    names = zf.namelist()
    print(f"包内 {len(names)} 项，{ZIP.stat().st_size / 1024 / 1024:.1f} MB\n")

    problems = []

    # 1) 机密泄漏 —— 直接拿本机 .env 里的真实值去包里搜
    print("[1] 机密检查")
    if ENV.exists():
        # ⚠️ 只把**键名像机密**的那些当机密。
        # `AGORA_APP_ID` 不是机密 —— 它按设计就写在客户端里
        # （`env.dart` 的 defaultValue），把它算进来会报一堆假泄漏，
        # 而假报警多了这条检查就没人看了。
        SECRET_KEY = re.compile(r"SECRET|CERTIFICATE|KEY|TOKEN|PASSWORD|CREDENTIAL")
        values = []
        skipped = []
        for line in ENV.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            v = v.strip()
            if len(v) < 8:
                continue
            # 存的是**值**，不是键名。
            #
            # ⚠️ 这里第一版写成了 `append(k.strip())`（键名），于是
            # 「含机密的文件」变成「提到过 AGORA_APP_CERTIFICATE 这个词的文件」
            # —— 一次报了 10 个假泄漏，包括 `server.js` 这种只是读环境变量的代码。
            # 检查脚本报出不存在的问题，比不报更花时间：它会让人去改本来就对的东西。
            if SECRET_KEY.search(k):
                values.append(v)
            else:
                skipped.append(k.strip())
        if skipped:
            print(f"  （按设计不算机密、已跳过：{', '.join(str(s) for s in skipped)}）")
        leaked = []
        for n in names:
            if n.endswith("/"):
                continue
            try:
                blob = zf.read(n).decode("utf-8", errors="ignore")
            except Exception:
                continue
            for v in values:
                if v in blob:
                    leaked.append(n)
                    break
        if leaked:
            problems.append(f"机密泄漏：{leaked[:5]}")
            print(f"  ❌ 有 {len(leaked)} 个文件含 .env 里的值：{leaked[:5]}")
        else:
            print(f"  ✅ {len(values)} 个 .env 值均未出现在包内任何文件中")
    else:
        print("  （本机没有 _deploy/.env，跳过）")

    # 2) 必含项
    print("\n[2] 必含文件")
    missing = [p for p in REQUIRED if p not in names]
    if missing:
        problems.append(f"缺文件：{missing}")
        for m in missing:
            print(f"  ❌ 缺 {m}")
    else:
        print(f"  ✅ {len(REQUIRED)} 项关键文件全部在包里")

    # 3) 不该出现的东西
    print("\n[3] 排除项")
    for pat in FORBIDDEN_PATTERNS:
        hit = [n for n in names if re.search(pat, n)]
        if hit:
            problems.append(f"不该出现（{pat}）：{len(hit)} 项")
            print(f"  ❌ {pat} → {len(hit)} 项，例如 {hit[0]}")
        else:
            print(f"  ✅ 无 {pat}")

    print()
    if problems:
        print("❌ 交付包有问题：")
        for p in problems:
            print(f"   - {p}")
        return 1
    print("✅ 交付包检查通过")
    return 0


if __name__ == "__main__":
    sys.exit(main())
