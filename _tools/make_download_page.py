#!/usr/bin/env python3
"""生成 APK 下载安装页（供手机扫码直接装包验收）。

用法：
    python _tools/make_download_page.py --base-url http://192.168.31.205:8080

产出：
    dist/download/index.html   下载页（自动指向 dist/ 下最新的 APK）
    dist/download/qr.png       页面地址二维码（用手机扫）

为什么要有这个页：1.1.0 起验收只走 Android APK，而「把 240MB 的包传到手机」
比调试本身还费时间。起一个局域网静态服务 + 手机扫码，是最短的路径；页面由
脚本生成，每次出包重跑一次就会自己跟上最新版本、大小与 sha256。
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
from datetime import datetime
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
OUT = DIST / "download"

# 本版重点（每次出包按需更新；只写用户能感知的变化）
NOTES = [
    "多语言：English / 繁體中文 / Español / Português / Français / Deutsch / Italiano，登录页就能切",
    "首页新增「本週挑戰」卡：3 个周任务打包，3/3 可领 +80 Ember",
    "连击条改为常驻：0 天也显示（灰态），第 7 天起后缀 ×1.5、第 30 天 ×2",
    "个人页新增「空間商店」：12 件装扮，Ember 购买、按槽位装备",
    "好友详情新增「約定通話」：最多提前 30 天，T-60/T-10/T0 本地提醒",
    "好友详情新增「里程碑」：10 张关系卡片，解锁即发 Ember",
]

APK_RE = re.compile(
    r"^Reachly-(?P<ver>\d+\.\d+\.\d+)\+(?P<code>\d+)-(?P<pkg>[A-Za-z0-9.]+)-release\.apk$"
)


def newest_apk() -> tuple[Path, str, str, str]:
    candidates = []
    for p in DIST.glob("*.apk"):
        m = APK_RE.match(p.name)
        if m:
            candidates.append((p.stat().st_mtime, p, m))
    if not candidates:
        raise SystemExit("✗ dist/ 下没有 Reachly-*.apk，先跑 _tools/build_apk.py")
    _, path, m = max(candidates, key=lambda t: t[0])
    return path, m.group("ver"), m.group("code"), m.group("pkg")


def human_size(n: int) -> str:
    return f"{n / 1024 / 1024:.1f} MB"


def sha256_of(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def build_html(*, apk_name: str, version: str, code: str, pkg: str,
               size: str, digest: str, built: str, base_url: str,
               flat: bool = False, with_qr: bool = True) -> str:
    notes = "\n".join(f"        <li>{n}</li>" for n in NOTES)
    # 文件名里的 `+`（版本号 1.1.0+2）在 URL 路径中要转义成 %2B：
    # 部分浏览器/代理会把它当成空格，导致 404。
    apk_href = quote(apk_name, safe="")
    apk_js = json.dumps(apk_name)
    # 云端部署时页面与 APK 同目录（flat）；本地服务时页面在 download/ 子目录。
    prefix = "" if flat else "../"
    qr_card = "" if not with_qr else f"""
  <div class="card qr">
    <h2>手机扫码打开本页</h2>
    <img src="qr.png" alt="页面二维码">
    <p class="hint">{base_url}</p>
  </div>"""
    return f"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Reachly {version} 测试包</title>
<style>
  :root {{
    --primary: #FF7A45;
    --primary-soft: #FFE3D4;
    --secondary: #7BA05B;
    --bg: #F5F2EE;
    --ink: #2B2622;
    --ink-2: #6B625A;
    --ink-3: #9A9088;
    --card: #FFFFFF;
  }}
  * {{ box-sizing: border-box; -webkit-tap-highlight-color: transparent; }}
  body {{
    margin: 0; padding: 22px 20px 34px;
    background: var(--bg); color: var(--ink);
    font: 15px/1.55 -apple-system, "SF Pro Text", "Segoe UI", "PingFang SC",
          "Microsoft YaHei", sans-serif;
  }}
  .wrap {{ max-width: 520px; margin: 0 auto; }}
  .badge {{
    display: inline-block; padding: 3px 9px; border-radius: 999px;
    background: var(--primary-soft); color: #B44A1F;
    font-size: 11px; font-weight: 700; letter-spacing: .02em;
  }}
  h1 {{ font-size: 26px; margin: 12px 0 4px; letter-spacing: -.01em; }}
  .sub {{ color: var(--ink-2); font-size: 14px; margin: 0 0 20px; }}
  .card {{
    background: var(--card); border-radius: 16px; padding: 18px;
    box-shadow: 0 1px 2px rgba(43,38,34,.06), 0 8px 24px rgba(43,38,34,.05);
    margin-bottom: 14px;
  }}
  .kv {{ display: flex; justify-content: space-between; gap: 12px;
         font-size: 13.5px; padding: 5px 0; }}
  .kv span:first-child {{ color: var(--ink-3); flex: none; }}
  .kv span:last-child {{ text-align: right; word-break: break-all; }}
  a.dl {{
    display: block; text-align: center; text-decoration: none;
    background: var(--primary); color: #fff; font-weight: 700; font-size: 17px;
    padding: 16px; border-radius: 14px; margin: 4px 0 10px;
    box-shadow: 0 6px 18px rgba(255,122,69,.28);
  }}
  a.dl:active {{ transform: translateY(1px); }}
  .hint {{ font-size: 12.5px; color: var(--ink-3); text-align: center; margin: 0; }}
  h2 {{ font-size: 15px; margin: 0 0 10px; }}
  ol, ul {{ margin: 0; padding-left: 20px; }}
  li {{ margin: 6px 0; color: var(--ink-2); }}
  li b {{ color: var(--ink); }}
  .qr {{ text-align: center; }}
  .qr img {{ width: 168px; height: 168px; border-radius: 10px; }}
  .warn {{
    border-left: 3px solid var(--primary); background: #FFF7F2;
    border-radius: 8px; padding: 10px 12px; font-size: 13px; color: #8A4B2A;
  }}
  code {{ font-size: 12px; color: var(--ink-3); word-break: break-all; }}
  footer {{ margin-top: 18px; text-align: center; color: var(--ink-3); font-size: 12px; }}
</style>
</head>
<body>
<div class="wrap">
  <span class="badge">INTERNAL TEST BUILD</span>
  <h1>Reachly {version}</h1>
  <p class="sub">Android 验收包 · 仅用于内部测试，不对外分发</p>

  <div class="card">
    <a class="dl" id="dl" href="{prefix}{apk_href}">下载安装包（{size}）</a>
    <script>
      // 云端分享链接是 /?sharecode=xxx 形态：静态相对链接会把查询串丢掉，
      // 请求就成了不带凭证的裸路径（实测 403「链接不完整」）。
      // 这里用当前页面的 origin + query 重新拼一次，页面在本地服务 / 云端
      // 分享链接两种形态下都能正确下载。
      (function () {{
        var a = document.getElementById('dl');
        if (a) a.href = location.origin + '/' + {apk_js} + location.search;
      }})();
    </script>
    <p class="hint">点击后若提示“无法安装”，先允许浏览器安装未知来源应用</p>
  </div>

  <div class="card">
    <div class="kv"><span>版本</span><span>{version}（versionCode {code}）</span></div>
    <div class="kv"><span>包名</span><span>{pkg}</span></div>
    <div class="kv"><span>构建时间</span><span>{built}</span></div>
    <div class="kv"><span>签名</span><span>debug（可自测，不可上架）</span></div>
  </div>

  <div class="card">
    <h2>安装步骤</h2>
    <ol>
      <li><b>先卸载旧版</b>：同包名覆盖安装容易残留旧权限与缓存</li>
      <li>用手机浏览器打开本页，点上方下载</li>
      <li>首次会提示“未知来源”——允许后继续安装</li>
    </ol>
  </div>

  <div class="card">
    <h2>本版重点</h2>
    <ul>
{notes}
    </ul>
  </div>

  <div class="card">
    <h2>验收清单</h2>
    <ol>
      <li>登录页底部有语言按钮 → 切到 Español / Français，整屏应跟着变</li>
      <li>首页右上角有 <b>🔥 0</b>（灰态）与 <b>Lv 1</b>；下方有「本週挑戰 0/3」</li>
      <li>做一通达标的每日任务 → 连击变 1，任务卡奖励数字应与实发一致</li>
      <li>个人页 → 空間商店：余额不足时按钮显示「還差 N」且不可点</li>
      <li>好友详情 → 約定通話：选 30 分钟内应被拒；约成功后首页出现预约条</li>
      <li>好友详情 → 里程碑：10 张卡，未解锁显示百分比</li>
    </ol>
  </div>

{qr_card}
  <div class="warn">
    这是 <b>debug 签名</b> 的测试包，不能提交应用商店；测试完请装回正式版。
  </div>

  <footer>
    SHA-256（前 16 位）：<code>{digest[:16]}</code>
  </footer>
</div>
</body>
</html>
"""


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--base-url", default="http://127.0.0.1:8080",
                        help="手机访问本页的地址（用于二维码）")
    parser.add_argument("--out-dir", default=str(OUT),
                        help="页面输出目录（默认 dist/download）")
    parser.add_argument("--flat", action="store_true",
                        help="页面与 APK 同目录（云端部署用），下载链接改为同级相对路径")
    parser.add_argument("--no-qr", action="store_true",
                        help="不生成页面内二维码（公网地址发布后单独出二维码）")
    args = parser.parse_args()

    apk, version, code, pkg = newest_apk()
    digest = sha256_of(apk)
    built = datetime.fromtimestamp(apk.stat().st_mtime).strftime("%Y-%m-%d %H:%M")

    out = Path(args.out_dir)
    out.mkdir(parents=True, exist_ok=True)
    html = build_html(
        apk_name=apk.name, version=version, code=code, pkg=pkg,
        size=human_size(apk.stat().st_size), digest=digest,
        built=built, base_url=args.base_url.rstrip("/") + "/download/",
        flat=args.flat, with_qr=not args.no_qr,
    )
    (out / "index.html").write_text(html, encoding="utf-8", newline="\n")
    print(f"✓ 页面  {out / 'index.html'}")

    if not args.no_qr:
        import qrcode  # 延迟导入：只有需要二维码时才依赖它
        img = qrcode.make(args.base_url.rstrip("/") + "/download/")
        img.save(out / "qr.png")
        print(f"✓ 二维码 {out / 'qr.png'}")

    print(f"  指向 {apk.name}（{human_size(apk.stat().st_size)}）")
    print(f"  打开 {args.base_url.rstrip('/')}{'/download/' if not args.flat else ''}")


if __name__ == "__main__":
    main()
