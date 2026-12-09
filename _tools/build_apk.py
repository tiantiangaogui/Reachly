#!/usr/bin/env python3
"""一条命令打出可安装的 Android APK，并把产物收到 dist/。

为什么需要这个脚本（而不是直接敲 flutter build apk）：

1. **中文用户名路径**。这台机器的用户目录是 `C:\\Users\\谈谈谭宝宝`。
   Android NDK 的 CMake/Ninja 走 `cmd.exe` 批处理，中文路径会被转成乱码
   （`clang: error: unable to execute command: unspecified system_category error`），
   原生编译直接失败。所以 SDK 必须放在纯 ASCII 路径（默认 `C:\\android-sdk`）。
   注意**不能用 junction/软链接**：Gradle 会把链接规范化回真实中文路径。

2. **Flutter 的持久化配置才是真相来源**。`ANDROID_SDK_ROOT` 环境变量与
   `android/local.properties` 都会被 `flutter config --android-sdk` 的值覆盖，
   所以脚本启动时会强制校正它。

3. **pub 缓存也要 ASCII**。`iris_method_channel`（agora 的传递依赖）的原生构建
   会把 pub 缓存路径写进 AGP 生成的 JSON；中文路径里的 GBK 字节遇到 0x5C
   （反斜杠）会破坏 JSON 转义，报
   `MalformedJsonException: Invalid escape sequence`。故 PUB_CACHE 固定为
   `C:\\pub_cache`（与其它 Flutter 项目一致的约定）。

用法：
    python _tools/build_apk.py                 # 构建 + 校验 + 收产物
    python _tools/build_apk.py --no-verify     # 跳过 aapt2/apksigner 校验
"""
from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "reachly_app"
DIST = ROOT / "dist"

# 纯 ASCII 路径（见文件头说明 1、3）
SDK = Path("C:/android-sdk")
PUB_CACHE = Path("C:/pub_cache")


def _find_flutter() -> str:
    """FLUTTER_BIN > PATH > 平台默认位置。

    不能只写 "flutter"：从脚本里拉起子进程时，shell 里的 PATH 不一定会传进来
    （实测在 Git Bash 下 export 的 PATH 就丢了），于是报 WinError 2。
    """
    env_bin = os.environ.get("FLUTTER_BIN")
    if env_bin and Path(env_bin).exists():
        return env_bin
    found = shutil.which("flutter")
    if found:
        return found
    for cand in ("C:/flutter/bin/flutter.bat", "C:/flutter/bin/flutter",
                 "/opt/flutter/bin/flutter", "/usr/local/bin/flutter"):
        if Path(cand).exists():
            return cand
    sys.exit("✗ 找不到 flutter —— 设 FLUTTER_BIN 或把它加入 PATH")


FLUTTER = _find_flutter()

ENV = dict(os.environ)
ENV.update({
    "PUB_HOSTED_URL": "https://pub.flutter-io.cn",
    "FLUTTER_STORAGE_BASE_URL": "https://storage.flutter-io.cn",
    "PUB_CACHE": str(PUB_CACHE),
    "ANDROID_SDK_ROOT": str(SDK),
    "ANDROID_HOME": str(SDK),
})

# 入会 token 服务地址（**必须是绝对地址**）。
#
# `Env.agoraTokenEndpoint` 的默认值是相对路径 `/api/agora/token`，这是为 Web 端
# 设计的：浏览器能按当前页面的 origin 补全主机名，且站点换域名不用重编译。
# 但原生包**没有「当前页面」这个概念** —— `Uri.base` 给不出 origin，Dart 侧
# 直接拒绝解析（见 `rtc_token_source.dart` 的 `if (!kIsWeb)` 分支），于是拿不到
# token；本项目 App ID 是证书模式，空 token 入会会被网关拒绝
# （`CAN_NOT_GET_GATEWAY_SERVER: dynamic use static key`），
# 表现为「通话双方都看不到画面/声音」。
#
# 真实事故（2026-09-23）：APK 第一次出包没注入这个值 → Web 端一直正常、
# 一和 APK 通话就两端全黑。所以这里把它做成**构建脚本的默认行为**，
# 并在自检里硬性要求它是绝对 http(s) 地址。
# WorkBuddy 托管的应用链接现在要求带 sharecode 才放行；不带时所有路径（含
# /api/agora/token）都会被网关挡回 403「链接不完整」。客户端 token 层会保留
# endpoint 自带的查询参数（见 rtc_token_source.dart 的 _resolve），所以把
# sharecode 放在这里即可，调用方追加的 channelName/uid/role 不会冲掉它。
TOKEN_ENDPOINT = os.environ.get(
    "AGORA_TOKEN_ENDPOINT",
    "https://reachly-live.app.workbuddy.host/api/agora/token?sharecode=SA7I5463WH",
)


def run(args: list[str], cwd: Path = ROOT, capture: bool = False) -> str:
    # Windows 上 .bat 不能直接交给 CreateProcess，得走 cmd /c
    if args and args[0].lower().endswith(".bat"):
        args = ["cmd", "/c", *args]
    proc = subprocess.run(
        args, cwd=str(cwd), env=ENV,
        stdout=subprocess.PIPE if capture else None,
        stderr=subprocess.STDOUT if capture else None,
        text=True, encoding="utf-8", errors="replace",
    )
    if proc.returncode != 0:
        if capture and proc.stdout:
            print(proc.stdout[-2000:])
        sys.exit(f"✗ 失败：{' '.join(args)}（exit {proc.returncode}）")
    return proc.stdout or ""


def preflight() -> None:
    """三个路径条件不满足就别浪费几分钟去构建。"""
    print("① 环境自检")
    if not SDK.exists():
        sys.exit(f"✗ 找不到 Android SDK：{SDK}\n"
                 f"  把它放到纯 ASCII 路径下（中文路径会让 NDK 原生编译失败）")
    for sub in ("cmake", "ndk", "platforms", "build-tools"):
        if not (SDK / sub).exists():
            sys.exit(f"✗ SDK 缺少组件：{SDK / sub}")

    # flutter 的持久化配置会覆盖环境变量与 local.properties，必须校正
    cfg = run([FLUTTER, "config", "--list"], capture=True)
    m = re.search(r"android-sdk:\s*(.+)", cfg)
    configured = (m.group(1).strip() if m else "")
    if configured.replace("/", "\\").lower() != str(SDK).replace("/", "\\").lower():
        print(f"   · flutter config 的 android-sdk 指向 {configured or '(未设置)'}")
        run([FLUTTER, "config", "--android-sdk", str(SDK)])
        print(f"   · 已校正为 {SDK}")
    else:
        print(f"   · flutter config android-sdk = {SDK} ✓")

    # 中文路径检测：只要有一个非 ASCII 字符，原生编译就会挂
    for label, path in (("SDK", SDK), ("PUB_CACHE", PUB_CACHE)):
        if not str(path).isascii():
            sys.exit(f"✗ {label} 路径含非 ASCII 字符：{path}——NDK/CMake 会失败")
    print(f"   · PUB_CACHE = {PUB_CACHE}")
    if not PUB_CACHE.exists():
        print("   · PUB_CACHE 不存在，首次 pub get 会拉全量依赖（较慢）")

    # 入会 token 端点必须是绝对地址（理由见文件头 TOKEN_ENDPOINT 的说明）。
    # 这是硬性要求而不是提醒：搞错的后果是「通话两端全黑」，且没有任何提示。
    if not TOKEN_ENDPOINT.startswith(("http://", "https://")):
        sys.exit(
            f"✗ AGORA_TOKEN_ENDPOINT 必须是绝对地址，当前是：{TOKEN_ENDPOINT}\n"
            f"  相对路径只有 Web 端能用（靠页面 origin 补全）；原生包取不到 token，\n"
            f"  有证书模式下入会会被网关直接拒绝 —— 表现为通话两端都没有画面。"
        )
    print(f"   · token 端点 {TOKEN_ENDPOINT}")


def build(*, test_login: bool = True, agora_app_id: str = "") -> Path:
    print("② 构建 APK（release）")
    defines = [f"--dart-define=AGORA_TOKEN_ENDPOINT={TOKEN_ENDPOINT}"]
    # 需要与 Web 端互通时，两端必须用同一个 Agora 项目（同一个 App ID + 证书）。
    # 正式服证书尚未交接时，可用测试服 ID 同时编 web 与 app 做互通验证。
    if agora_app_id:
        defines.append(f"--dart-define=AGORA_APP_ID={agora_app_id}")
        print(f"   · Agora App ID 覆盖为 {agora_app_id[:8]}…")
    # 内部测试包保留邮箱登录：Android 上 Apple 登录没有 Service ID/Redirect URI
    # 就走不通，写死关闭会让测试包**完全没有入口**（2026-11-26 真机卡在 Welcome）。
    # 生产包（--production）不注入，登录页只有 Apple。
    if test_login:
        defines.append("--dart-define=ENABLE_EMAIL_LOGIN=true")
        print("   · 测试模式：保留邮箱登录入口（--production 可关闭）")
    else:
        print("   · 生产模式：登录页只有 Apple")
    run([FLUTTER, "build", "apk", "--release", *defines], cwd=APP)
    apk = APP / "build" / "app" / "outputs" / "flutter-apk" / "app-release.apk"
    if not apk.exists():
        sys.exit(f"✗ 构建结束但没找到产物：{apk}")
    print(f"   · {apk.relative_to(ROOT)}  {apk.stat().st_size / 1024 / 1024:.1f} MB")
    return apk


def verify(apk: Path) -> str:
    """用 SDK 自带工具读产物：包名/版本/权限/签名 —— 不信构建日志，只信 APK。"""
    print("③ 校验产物")
    aapt2 = next(SDK.glob("build-tools/*/aapt2.exe"), None)
    apksigner = next(SDK.glob("build-tools/*/apksigner.bat"), None)
    if aapt2 is None:
        print("   · 找不到 aapt2，跳过校验")
        return "unknown"

    badging = run([str(aapt2), "dump", "badging", str(apk)], capture=True)
    package = re.search(r"package: name='([^']+)'", badging)
    version = re.search(r"versionName='([^']+)'", badging)
    code = re.search(r"versionCode='([^']+)'", badging)
    target = re.search(r"targetSdkVersion:'([^']+)'", badging)
    perms = sorted(set(re.findall(r"uses-permission: name='([^']+)'", badging)))
    print(f"   · 包名 {package.group(1) if package else '?'}"
          f" · {version.group(1) if version else '?'}"
          f"（versionCode {code.group(1) if code else '?'}）"
          f" · targetSdk {target.group(1) if target else '?'}")
    for need in ("android.permission.CAMERA", "android.permission.RECORD_AUDIO"):
        mark = "✓" if need in perms else "✗ 缺失"
        print(f"   · {need} {mark}")

    if apksigner is not None:
        certs = run([str(apksigner), "verify", "--print-certs", str(apk)], capture=True)
        dn = re.search(r"certificate DN: (.+)", certs)
        signer = dn.group(1).strip() if dn else "?"
        print(f"   · 签名 {signer}")
        if "Android Debug" in signer:
            print("     ⚠ 这是 debug 签名：可安装自测，**不能**上应用商店。"
                  "正式包需要 release keystore")

    if version and code:
        return f"{version.group(1)}+{code.group(1)}"
    return "unknown"


def collect(apk: Path, label: str) -> Path:
    print("④ 收产物")
    DIST.mkdir(exist_ok=True)
    app_id = "com.reachly.app"
    out = DIST / f"Reachly-{label}-{app_id}-release.apk"
    shutil.copy2(apk, out)
    print(f"   · {out.relative_to(ROOT)}  {out.stat().st_size / 1024 / 1024:.1f} MB")
    return out


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--no-verify", action="store_true", help="跳过产物校验")
    parser.add_argument("--production", action="store_true",
                        help="生产包：不注入测试登录开关、登录页只有 Apple")
    parser.add_argument("--agora-app-id",
                        default="60b7e8993ee0494694c845735d7c8ccf",
                        help="覆盖 Agora App ID（默认与 Env 中统一后的 ID 一致）")
    args = parser.parse_args()

    preflight()
    apk = build(test_login=not args.production, agora_app_id=args.agora_app_id)
    label = "unknown" if args.no_verify else verify(apk)
    out = collect(apk, label)
    print(f"\n✓ 完成：{out}")


if __name__ == "__main__":
    main()
