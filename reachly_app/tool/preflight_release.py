"""提交 App Store 之前的代码级体检（P0 阻塞项）。

`flutter test` 保持全绿，因为本文件**故意不进测试套件** ——
它检查的是「能不能提交」，而开发期间有几项**本来就应该是红的**
（例如测试登录通道在联调阶段必须开着）。
把它做成测试会让套件长期红灯，那比没有检查更糟：人会学会忽略红灯。

用法：
    python tool/preflight_release.py            # 只查代码，不联网
    python tool/preflight_release.py --online   # 额外查域名与邮箱可达性

退出码 0 = 可以提交，1 = 存在阻塞项。
"""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

APP_ROOT = Path(__file__).resolve().parent.parent
LIB = APP_ROOT / "lib"

# 隐私政策 / 支持邮箱对外承诺的地址。改了这里，三处（政策、协议、支持页）也要一致。
PUBLIC_DOMAIN = "reachly.app"
SUPPORT_EMAIL = f"support@{PUBLIC_DOMAIN}"
PRIVACY_URL = f"https://{PUBLIC_DOMAIN}/privacy"

ok_count = 0
blockers: list[str] = []
warnings: list[str] = []


def ok(msg: str) -> None:
    global ok_count
    ok_count += 1
    print(f"  OK    {msg}")


def blocker(msg: str, hint: str = "") -> None:
    blockers.append(msg)
    print(f"  BLOCK {msg}")
    if hint:
        print(f"        → {hint}")


def warn(msg: str) -> None:
    warnings.append(msg)
    print(f"  WARN  {msg}")


def dart_sources() -> list[Path]:
    return sorted(LIB.rglob("*.dart"))


def strip_line_comments(src: str) -> str:
    """只剥整行注释，不剥行尾 `//` —— 否则会把字符串里的 URL 一起切掉。"""
    return "\n".join(
        ln for ln in src.splitlines() if not ln.strip().startswith("//")
    )


# ── 1. 测试登录通道 ─────────────────────────────────────────────
def check_email_login_flag() -> None:
    print("\n[1] 测试登录通道必须关闭")
    p = LIB / "core" / "services" / "email_auth.dart"
    if not p.is_file():
        warn("找不到 email_auth.dart，跳过")
        return
    src = p.read_text(encoding="utf-8")
    m = re.search(r"kEnableEmailLogin\s*=\s*(true|false)", src)
    if m is None:
        warn("读不到 kEnableEmailLogin 的值，请人工确认")
        return
    if m.group(1) == "true":
        blocker(
            "kEnableEmailLogin 仍为 true —— 登录页会渲染出「Sign in with email」"
            "测试入口，弹层里写着 Create a test account / For two-device testing only",
            "把它改成 false。App 内出现测试专用入口与文案是明确拒审项，"
            "同时它还是一个绕过 Apple 登录的第二登录方式。",
        )
    else:
        ok("kEnableEmailLogin = false")


# ── 2. 调试输出 ────────────────────────────────────────────────
def check_debug_output() -> None:
    print("\n[2] 生产代码不得有 print()")
    hits: list[str] = []
    for f in dart_sources():
        for i, ln in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            s = strip_line_comments(ln)
            if re.search(r"(?<![\w.])print\s*\(", s) and "debugPrint" not in s:
                hits.append(f"{f.relative_to(APP_ROOT)}:{i}")
    if hits:
        blocker(f"发现 {len(hits)} 处 print()：{hits[:5]}", "删除或改用 debugPrint")
    else:
        ok("0 处 print()")

    # debugPrint 不构成拒审，但 Release 下仍会输出，会淹没真问题
    n = sum(
        f.read_text(encoding="utf-8").count("debugPrint") for f in dart_sources()
    )
    if n:
        warn(f"debugPrint 共 {n} 处 —— 不阻塞，但建议 Release 下收敛")


# ── 3. 测试 / 演示 文案 ─────────────────────────────────────────
def check_test_ui_strings() -> None:
    print("\n[3] 用户可见文案里不得出现测试/演示字样")
    patterns = [
        ("Create a test account", "测试账号创建入口"),
        ("For two-device testing only", "双机测试说明"),
        ("Sign in with email", "邮箱测试入口文案"),
        ("(test)", "测试按钮 tooltip"),
        ("lorem ipsum", "占位文本"),
    ]
    found = False
    for label, desc in patterns:
        where: list[str] = []
        for f in dart_sources():
            src = strip_line_comments(f.read_text(encoding="utf-8"))
            if label in src:
                where.append(str(f.relative_to(APP_ROOT)))
        if where:
            found = True
            blocker(f"文案「{label}」仍存在于 {where}（{desc}）",
                    "App 里出现测试内容会被判 2.3.1")
    if not found:
        ok("未见测试 / 演示文案")


# ── 4. 无内购的声明一致性 ───────────────────────────────────────
def check_no_iap_consistency() -> None:
    print("\n[4] 无内购：声明与依赖必须一致")
    pubspec = (APP_ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    deps = re.search(
        r"^dependencies:(.*?)^dev_dependencies:", pubspec, re.S | re.M
    )
    dep_block = deps.group(1) if deps else pubspec
    has_iap = "in_app_purchase" in dep_block
    if has_iap:
        blocker("依赖里出现了 in_app_purchase，但清单与隐私政策都声明「无内购」",
                "要么去掉依赖，要么同步改清单 / 隐私标签 / 用户协议第 8 节")
    else:
        ok("依赖里无内购 SDK，与清单一致")


# ── 5. 年龄门与分级的自洽 ───────────────────────────────────────
def check_age_gate() -> None:
    print("\n[5] App 内年龄门")
    p = LIB / "features" / "onboarding" / "age_gate_page.dart"
    if not p.is_file():
        blocker("找不到年龄门页面", "13+ 的年龄确认必须存在")
        return
    src = p.read_text(encoding="utf-8")
    m = re.search(r"(1[0-9])\s+or older", src)
    if m is None:
        warn("读不到年龄门的具体岁数，请人工确认与 ASC 分级一致")
    else:
        age = int(m.group(1))
        ok(f"App 内年龄门为 {age}+")
        if age < 13:
            blocker(f"App 内年龄门为 {age}+，低于 13+",
                    "社交类产品最低应为 13+")
        print(f"        ↗ 请确认 App Store Connect 的年龄分级与之不冲突："
              f"分级高于 {age}+ 时，App 内也必须收紧")


# ── 6. 清单字段长度 ───────────────────────────────────────────
def check_listing_lengths() -> None:
    print("\n[6] 上架文案字段长度")
    script = APP_ROOT / "tool" / "check_listing_lengths.py"
    if not script.is_file():
        warn("找不到 check_listing_lengths.py，跳过")
        return
    r = subprocess.run(
        [sys.executable, str(script)],
        capture_output=True, text=True, encoding="utf-8", cwd=str(APP_ROOT),
    )
    if r.returncode == 0:
        ok("所有字段长度合规")
    else:
        blocker("上架文案有字段超限", (r.stdout or "").strip().splitlines()[-1])


# ── 7. 对外地址可达性（--online）────────────────────────────────
def check_online() -> None:
    print(f"\n[7] 对外地址可达性（{PRIVACY_URL} / {SUPPORT_EMAIL}）")
    import socket
    import urllib.error
    import urllib.request

    # 7a. 隐私政策 URL
    try:
        req = urllib.request.Request(PRIVACY_URL, method="GET")
        with urllib.request.urlopen(req, timeout=15) as resp:
            if resp.status == 200:
                ok(f"{PRIVACY_URL} → HTTP 200")
            else:
                blocker(f"{PRIVACY_URL} → HTTP {resp.status}")
    except Exception as e:  # noqa: BLE001 - 只要拿不到就说不可达
        blocker(f"{PRIVACY_URL} 不可达：{type(e).__name__}",
                "App Store 会实际访问隐私政策 URL，必须真实可达")

    # 7b. 支持邮箱的 MX 记录。
    #     没有 DNS 库可用，走 nslookup；拿不到结果就明确说"无法判定"，
    #     而不是猜一个结论。
    #
    #     ⚠️ 必须按**字节**捕获再自行解码：Windows 上 nslookup 走的是 OEM
    #     代码页（中文机器上是 cp936），而 `text=True` 会用 locale 编码解，
    #     解出乱码后正则匹配不到 `mail exchanger`，于是把「明确不可用」
    #     误报成「无法判定」—— 这条恰好是 P0 阻塞项，误判代价很大。
    try:
        r = subprocess.run(
            ["nslookup", "-type=MX", PUBLIC_DOMAIN],
            capture_output=True, timeout=20,
        )
        raw = (r.stdout or b"") + (r.stderr or b"")
        out = ""
        for enc in ("utf-8", "cp936", "gbk", "latin-1"):
            try:
                out = raw.decode(enc)
                break
            except UnicodeDecodeError:
                continue
        mx = re.search(r"mail exchanger\s*=\s*(\S+)", out, re.I)
        if mx is None:
            warn(f"查不到 {PUBLIC_DOMAIN} 的 MX 记录（输出无法解析）—— 请人工确认邮箱可收信")
            print(f"        原始输出首 200 字符：{raw[:200]!r}")
        elif mx.group(1).lower().rstrip(".") in {"localhost", ""}:
            blocker(f"{PUBLIC_DOMAIN} 的 MX 指向 {mx.group(1)} —— 邮件不会投递",
                    f"必须先开通 {SUPPORT_EMAIL} 或换成可用的邮箱地址，"
                    "并同步改 隐私政策 / 用户协议 / 支持页 三处")
        else:
            ok(f"{PUBLIC_DOMAIN} MX = {mx.group(1)}")
    except Exception as e:  # noqa: BLE001
        warn(f"MX 查询失败（{type(e).__name__}）—— 请人工确认邮箱可收信")

    # 7c. 域名本身能不能解析（邀请链接依赖它）
    try:
        socket.getaddrinfo(PUBLIC_DOMAIN, 443)
        ok(f"{PUBLIC_DOMAIN} 可解析")
    except Exception:  # noqa: BLE001
        warn(f"{PUBLIC_DOMAIN} 无法解析 —— 邀请链接 "
             f"https://{PUBLIC_DOMAIN}/i/<code> 会是死链")


def main() -> int:
    online = "--online" in sys.argv
    print("=" * 62)
    print("Reachly 提交前体检（P0 阻塞项）")
    print("=" * 62)

    check_email_login_flag()
    check_debug_output()
    check_test_ui_strings()
    check_no_iap_consistency()
    check_age_gate()
    check_listing_lengths()
    if online:
        check_online()
    else:
        print("\n[7] 对外地址可达性 —— 已跳过（加 --online 启用）")
        print(f"        需确认：{PRIVACY_URL} 可达、{SUPPORT_EMAIL} 可收信")

    print("\n" + "=" * 62)
    print(f"通过 {ok_count} 项 · 警告 {len(warnings)} · 阻塞 {len(blockers)}")
    if blockers:
        print("\n🔴 存在阻塞项，暂不可提交：")
        for b in blockers:
            print(f"   - {b}")
        return 1
    print("\n🟢 代码级体检通过。别忘了 App Store Connect 侧："
          "年龄分级问卷、隐私标签、截图、测试账号邀请码。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
