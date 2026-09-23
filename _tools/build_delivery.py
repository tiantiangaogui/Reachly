"""生成交付包：源码 + 面向技术人员的文件，打成一个 zip。

## 排除的两类东西（都在清单里写明原因）

1. **构建产物** —— `reachly_app/build/`、`.dart_tool/`、`_deploy/web/`、
   `_verify` 里的大体积中间件。它们能由源码重新生成，占体积且会过期。
2. **机密** —— `_deploy/.env` 里有 Agora **App Certificate**。
   交付包里改成 `.env.example`（占位符）。

⚠️ 排除规则按**相对路径**写，不按目录名 ——
`web` 这个名字既出现在 `_deploy/web`（产物，排除）也出现在
`reachly_app/web`（宿主页面 + vendor 脚本，**必须留**）。
名字匹配会顺手删掉后者，而那会让 Web 构建缺两个脚本、通话直接不可用。

用法：python build_delivery.py
"""

import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STAGE = ROOT / "_delivery" / "Reachly_交付包"
ZIP = ROOT / "_delivery" / "Reachly_交付包.zip"

# 相对路径前缀：整个子树排除
EXCLUDE_DIRS = [
    # 版本库本体。2026-09-23 项目接入 git 之后如果不排除它，交付包会从
    # 11.6 MB 涨到 31.6 MB（+130 个文件全是 .git 内部对象），而且把这些
    # 「历史快照」一起交出去毫无意义 —— 真要看历史请给提交地址。
    ".git",
    "reachly_app/build",
    "reachly_app/.dart_tool",
    "reachly_app/_archive",
    "_deploy/web",
    "_deploy/node_modules",
    "_verify/live",
    "_verify/screenshots",
    "_verify/tmp",
    "_badges/raw",
    "_tokenserver",
    "_delivery",
    "design-prototype/node_modules",
]

# 具体文件排除
EXCLUDE_FILES = [
    "_deploy/.env",  # ★ 含 App Certificate
]

# `_verify` 只留脚本，不留大截图/构建产物
EXCLUDE_VERIFY_SUFFIXES = (".png",)

# ── 开发过程记录 ────────────────────────────────────────────
# 这些历史诊断/方案文档**已经在仓库里**位于 `docs/history/`（2026-09-23 搬入），
# 打包时不需要再做重定位：交付包与仓库结构保持一致，只有一份真相。
#
# 搬家前的写法是「打包时把它们塞进 zip 的 docs/history/」—— 仓库乱、
# 交付包整齐，两边不一致。现在这份名单的作用只有一个：**发现有人把它们
# 搬回根目录时给出警告**（根目录只留三份「现行」文档：
# README / DEPLOY_LOG / 代码全面审查报告）。
HISTORY_DOCS = [
    "DEVELOPMENT_PLAN.md",
    "MVP_COMPLETION_REPORT.md",
    "PHASE3_DELIVERY.md",
    "Web端单路渲染_方案A落地.md",
    "只有一端有画面_观测位补齐.md",
    "头像与设置合并_测试方案.md",
    "挂断不退出_D3D4修复.md",
    "摄像头权限问题_排除依据与观测位.md",
    "用户协议与同意门_测试方案.md",
    "登录报账号密码错误_诊断.md",
    "第一批_通话链路_测试方案.md",
    "自视图不显示_诊断与修复.md",
    "订阅竞态_真根因与修复.md",
    "通话修复方案_待确认.md",
    "通话看不见对方_诊断指南.md",
    "通话结算链路_核查报告.md",
    "通话链路全面核查报告.md",
    "频道模式用错_根因与修复.md",
]

ENV_EXAMPLE = """# 部署单元的环境变量示例。
#
# 用法：复制成 `.env` 并填入真实值。
#   cp .env.example .env
#
# ⚠️ 真实的 `.env` 含 Agora **App Certificate**（服务端机密），
#    不要提交到仓库、不要放进任何交付包/聊天记录。
#
# 部署平台若支持注入环境变量，优先用平台注入 ——
# 真实环境变量优先级高于本文件（见 index.js）。

# Agora 控制台 → 该项目 → App ID
AGORA_APP_ID=

# Agora 控制台 → 该项目 → App Certificate（机密，只放服务端）
AGORA_APP_CERTIFICATE=

# token 有效期（秒），可省略，默认 3600
TOKEN_EXPIRE_SECONDS=3600
"""


def excluded(rel: Path) -> bool:
    s = rel.as_posix()
    if s in EXCLUDE_FILES:
        return True
    for d in EXCLUDE_DIRS:
        if s == d or s.startswith(d + "/"):
            return True
    if s.startswith("_verify/") and s.endswith(EXCLUDE_VERIFY_SUFFIXES):
        return True
    if s.startswith("_verify/served_"):
        return True
    return False


def main() -> None:
    if STAGE.parent.exists():
        shutil.rmtree(STAGE.parent)
    STAGE.mkdir(parents=True)

    stray = [n for n in HISTORY_DOCS if (ROOT / n).exists()]
    if stray:
        print("⚠️  这些历史文档又被放回根目录了，请挪回 docs/history/：")
        for n in stray:
            print("     %s" % n)

    copied = 0
    for src in sorted(ROOT.rglob("*")):
        rel = src.relative_to(ROOT)
        if excluded(rel):
            continue
        if src.is_dir():
            continue
        # 结构与仓库一致：docs/history/ 下的文档按原相对路径进包。
        dst = STAGE / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)
        copied += 1
    print(f"  复制 {copied} 个文件 → {STAGE.relative_to(ROOT)}")

    # 机密文件换成示例
    env_ex = ROOT / "_deploy" / ".env.example"
    env_ex.write_text(ENV_EXAMPLE, encoding="utf-8")
    shutil.copy2(env_ex, STAGE / "_deploy" / ".env.example")
    print("  写入 _deploy/.env.example（占位符，不含机密）")

    # 打 zip
    with zipfile.ZipFile(ZIP, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for f in sorted(STAGE.rglob("*")):
            if f.is_file():
                z.write(f, f.relative_to(STAGE.parent))
    size = ZIP.stat().st_size
    print(f"  生成 {ZIP.relative_to(ROOT)}  ({size / 1024 / 1024:.1f} MB)")


if __name__ == "__main__":
    sys.exit(main())
