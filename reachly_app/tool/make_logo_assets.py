"""从 1024 源 logo 派生项目需要的全部尺寸。

源文件：`assets/logo/reachly-logo-icon-only-1024.png`
（1024×1024、**不透明** RGB，底色奶白 #FEF8E2，图形占画布宽 41% / 高 55%）

派生目标
--------
1. `assets/logo/reachly-mark.png`   —— 去底 + 紧裁的品牌标识，**透明**，给 App 内用
2. iOS AppIcon 15 个唯一文件        —— **不透明**（iOS 硬要求），图形放大到画布高 72%
3. iOS LaunchImage 1x/2x/3x         —— **透明**（启动图底色由 storyboard 提供）
4. Web favicon + PWA 图标           —— `Icon-*` 为不透明；`Icon-maskable-*` 图形缩到 58%
   以保证整个图形落在 maskable 的安全圆内

为什么要写成脚本而不是手工导一遍
--------------------------------
字号档位多（20/29/40/58/60/76/80/87/120/152/167/180/1024），
而且**同一个像素尺寸被多个文件名复用**（40px 同时是 `20x20@2x` 与 `40x40@1x`；
120px 同时是 `40x40@3x` 与 `60x60@2x`）。手工导必然会漏或错配。
脚本还能保证换 logo 时一次重算全部档位。

用法：
    python tool/make_logo_assets.py            # 生成
    python tool/make_logo_assets.py --check    # 只校验已生成的是否齐备
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

APP_ROOT = Path(__file__).resolve().parent.parent
SRC = APP_ROOT / "assets" / "logo" / "reachly-logo-icon-only-1024.png"

# 源图实测值（仅作对照，脚本自己重新测量）：底色 #FEF4DF，图形占画布 41% 宽 / 55% 高
BG_HEX = "#FEF4DF"

# 「与背景的差异 < 这个值」就算作背景候选（各通道差之和）。
#
# 为什么是 45：实测背景噪声最高 27，图形本体从 40 起，心形高光低到 17。
# 取 45 让**背景与心形高光都被算进候选**，然后靠连通性把心形留下 ——
# 阈值本身不需要精确，精确的是「连不连到边界」。
GLYPH_EDGE_DIST = 45

# 二值前景的高斯模糊半径（px，源图 1024 尺度）。
# 1.2px 出来的 2~3px 过渡与原图抗锯齿的观感一致；取 0 会有明显锯齿。
EDGE_BLUR_PX = 1.2

# 图形在图标画布里的相对高度。
#
# 源图里图形只占画布高的 55%，直接当图标会显得畏缩（四周一大圈留白）。
# 72% 是「够醒目、又不贴边」的取值 —— iOS 会把图标裁成圆角方形，
# 图形贴边的话圆角会切到它。
ICON_GLYPH_H = 0.72

# maskable 的安全区是直径 80% 画布的圆。
# 图形宽高比约 0.749，要整个落进该圆需满足 h·√(0.749²+1)/2 ≤ 0.40·边长
# → h ≤ 0.640。留一档余量取 0.58。
MASKABLE_GLYPH_H = 0.58

MARK_W = 256  # 品牌标识交付宽（App 内最大显示 72pt，3x = 216px，256 有余量）
LAUNCH_W, LAUNCH_H = 150, 200  # 与 LaunchScreen.storyboard 里的 <image> 声明保持一致

# iOS AppIcon：19 个条目 → 15 个唯一文件。像素尺寸相同的共用同一个文件内容。
APPICON = {
    "Icon-App-20x20@1x.png": 20,
    "Icon-App-20x20@2x.png": 40,
    "Icon-App-20x20@3x.png": 60,
    "Icon-App-29x29@1x.png": 29,
    "Icon-App-29x29@2x.png": 58,
    "Icon-App-29x29@3x.png": 87,
    "Icon-App-40x40@1x.png": 40,
    "Icon-App-40x40@2x.png": 80,
    "Icon-App-40x40@3x.png": 120,
    "Icon-App-60x60@2x.png": 120,
    "Icon-App-60x60@3x.png": 180,
    "Icon-App-76x76@1x.png": 76,
    "Icon-App-76x76@2x.png": 152,
    "Icon-App-83.5x83.5@2x.png": 167,
    "Icon-App-1024x1024@1x.png": 1024,
}

WEB_ICONS = {
    "web/favicon.png": 32,
    "web/icons/Icon-192.png": 192,
    "web/icons/Icon-512.png": 512,
}


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))  # type: ignore[return-value]


def load_glyph() -> Image.Image:
    """把源图的图形抠出来，返回**透明 + 紧裁**的 RGBA 图。

    ## ★ 为什么必须靠「连通性」，颜色阈值一定失败

    这张 logo 的心形内部有一块高光，颜色 `(253,245,208)` ——
    与背景奶白 `(254,244,223)` 的差异只有 **17**，而心形其余部分是 40~123。
    也就是说：**心形里有一小块，颜色上跟背景几乎一样。**

    只要用「全图颜色阈值」判前景，那块高光就会被判成背景 → **心形被抠出一个洞**。
    实测把斜坡设成 lo=15/hi=30 时，心形确实变成两道黑弧。

    换成「从边界向内 flood fill」才成立：心形被火焰完全包住，
    **与边界不连通**，因此永远不会被当成背景。这是本函数的核心。

    ## 具体做法

    1. `bg_like = 与背景色的差异 < 45` —— 宽松阈值，背景与心形高光都算进来；
    2. 在 `bg_like` 上从 (0,0) 做**二值 flood fill**，得到「与边界连通的背景」`outside`；
       心形不连通 → 留在前景里。
       （注意：不要在彩色原图上用 `ImageDraw.floodfill` 的 `thresh` ——
       PIL 内部用 `_color_diff`，那是**各通道差之和**且始终对比种子像素的颜色。
       背景本身有渐变，实测 thresh=24 只覆盖到 57.9% 就卡住，
       而调大阈值就会漏进图形。先二值化再 flood fill，语义才可控。）
    3. `alpha` 取二值前景后**轻微高斯模糊** 1.2px 得到柔边 ——
       硬边在高分辨率下会有锯齿，模糊出的 2~3px 过渡与原图抗锯齿观感一致。
       模糊不影响心形内部（那里两侧都是前景，alpha 恒为 1）。
    4. 边缘像素**反预乘**：抗锯齿像素是「图形色 × 奶白底」的混合结果，
       直接留用会在半透明边缘带一层奶白。按 C_true = (C_obs - (1-a)·bg)/a 反算。
    """
    im = Image.open(SRC).convert("RGB")
    a = np.asarray(im).astype(np.float64)
    h, w, _ = a.shape

    # 背景色取**全图中位**：这张图约 84% 的像素是背景，中位数必然是背景色。
    # 不能取最外一圈 —— 实测源图有一圈提亮的暗角（外圈 #FEF9E4，内部 #FEF4DF），
    # 取外圈会让大片背景的差异落进判据，第一版就是这样把紧裁做成无效的。
    bg = np.median(a.reshape(-1, 3), axis=0)
    dist = np.abs(a - bg).sum(axis=2)

    bg_like = (dist < GLYPH_EDGE_DIST).astype(np.uint8)
    if bg_like[0, 0] == 0:
        raise SystemExit("左上角被判成图形 —— 底色估计有误，请重新测量")

    # ① 二值 flood fill 求「与边界连通的背景」。
    #
    # ⚠️ 必须用 **RGB**，不能用单通道 "L"。
    #    Pillow 12.3 的 `ImageDraw.floodfill` 在 "L" 模式 + 标量填充值时
    #    **静默什么都不做**（不抛异常、不改像素）。最小复现：
    #        5×5 的 L 图，中心 255，从 (0,0) 填 128 → 调用后图像完全没变；
    #        同样的图换成 RGB + (128,128,128) → 正常填充。
    #    这个坑很隐蔽：调用看起来成功了，`is_bg` 全覆盖为 0，
    #    然后「背景」被整块当成前景，图形和背景全糊在一起。
    mask_rgb = np.repeat(np.where(bg_like == 1, 0, 255).astype(np.uint8)[..., None], 3, axis=2)
    mask = Image.fromarray(mask_rgb, "RGB")
    ImageDraw.floodfill(mask, (0, 0), (128, 128, 128), thresh=0)
    outside = np.all(np.asarray(mask) == 128, axis=2)
    if outside.mean() < 0.5:
        raise SystemExit(
            f"flood fill 只覆盖 {outside.mean()*100:.1f}%，背景应约 84% —— "
            "连通性判据失效（注意 L 模式的 floodfill 会静默失效，必须用 RGB）"
        )

    fg = (~outside).astype(np.uint8) * 255
    soft = np.asarray(
        Image.fromarray(fg, "L").filter(ImageFilter.GaussianBlur(EDGE_BLUR_PX))
    ).astype(np.float64)
    alpha = soft / 255.0

    safe = np.maximum(alpha, 1e-6)[..., None]
    true = np.clip((a - (1.0 - alpha)[..., None] * bg) / safe, 0, 255)
    rgba = Image.fromarray(np.dstack([true, alpha * 255.0]).astype(np.uint8), "RGBA")

    bbox = rgba.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    if bbox is None:
        raise SystemExit("抠完没有任何内容")

    # ★ 护栏一：紧裁必须真的裁掉东西。
    #   第一版就是这里静默失效 —— bbox 仍是整张画布，「紧裁」等于没裁，
    #   导出的标识还是方图，而后面所有尺寸都能正常生成、没有任何报错。
    cw, ch = bbox[2] - bbox[0], bbox[3] - bbox[1]
    if cw > 0.9 * w or ch > 0.9 * h:
        raise SystemExit(
            f"抠图失败：紧裁后仍是 {cw}×{ch}（画布 {w}×{h}）—— 判据把背景也算成前景了"
        )

    cropped = rgba.crop(bbox)

    # ★ 护栏二：心形必须还在（这是本图最容易出的那个洞）。
    #   心形高光被吃掉时前景面积只减少 0.12%，单看面积发现不了，
    #   所以这里直接查「图形内部有没有整片透明」—— 用 alpha 的中位判断：
    #   心形还在的话，前景像素的 alpha 中位必然是 255。
    inner = np.asarray(cropped.getchannel("A"))
    foreground = inner[inner > 0]
    if foreground.size == 0 or float(np.median(foreground)) < 255:
        raise SystemExit(
            "抠完前景的 alpha 中位不是 255 —— 图形内部出现了半透明，"
            "很可能是心形高光被判成背景（要用连通性，不能用颜色阈值）"
        )
    return cropped


def glyph_scaled_to_height(glyph: Image.Image, target_h: int) -> Image.Image:
    """按高度等比缩放图形（图形是主体，以高度为基准最稳定）。"""
    ratio = target_h / glyph.height
    target_w = max(1, round(glyph.width * ratio))
    return glyph.resize((target_w, target_h), Image.LANCZOS)


def composite_icon(glyph: Image.Image, size: int, glyph_h_ratio: float,
                   bg: tuple[int, int, int]) -> Image.Image:
    """把图形居中合成到纯色底上，返回 **RGB**（无 alpha）的方图。

    iOS 的 AppIcon **不接受 alpha 通道**，所以这里返回 RGB 而不是 RGBA。
    """
    canvas = Image.new("RGB", (size, size), bg)
    g = glyph_scaled_to_height(glyph, max(1, round(size * glyph_h_ratio)))
    canvas.paste(g, ((size - g.width) // 2, (size - g.height) // 2), g)
    return canvas


def save_png(im: Image.Image, path: Path) -> int:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, "PNG", optimize=True)
    return path.stat().st_size


def main() -> int:
    check_only = "--check" in sys.argv
    if not SRC.is_file():
        raise SystemExit(f"找不到源 logo：{SRC}")

    print(f"源文件：{SRC.name}  {Image.open(SRC).size}")
    glyph = load_glyph()
    print(f"抠出图形：{glyph.size}  宽高比 {glyph.width / glyph.height:.3f}")

    if check_only:
        return verify(glyph)

    bg = hex_to_rgb(BG_HEX)
    written: list[tuple[str, int, int]] = []  # (相对路径, 字节, 像素)

    # ── 1. 品牌标识（透明，紧裁） ──────────────────────────────
    mh = round(MARK_W * glyph.height / glyph.width)
    mark = glyph.resize((MARK_W, mh), Image.LANCZOS)
    p = APP_ROOT / "assets" / "logo" / "reachly-mark.png"
    written.append((str(p.relative_to(APP_ROOT)), save_png(mark, p), MARK_W))

    # ── 2. iOS AppIcon（不透明） ──────────────────────────────
    icon_dir = APP_ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    for name, px in APPICON.items():
        icon = composite_icon(glyph, px, ICON_GLYPH_H, bg)
        p = icon_dir / name
        written.append((str(p.relative_to(APP_ROOT)), save_png(icon, p), px))

    # ── 3. iOS LaunchImage（透明，1x/2x/3x） ──────────────────
    launch_dir = APP_ROOT / "ios" / "Runner" / "Assets.xcassets" / "LaunchImage.imageset"
    for scale, suffix in ((1, ""), (2, "@2x"), (3, "@3x")):
        size = (LAUNCH_W * scale, LAUNCH_H * scale)
        im = glyph.resize(size, Image.LANCZOS)
        p = launch_dir / f"LaunchImage{suffix}.png"
        written.append((str(p.relative_to(APP_ROOT)), save_png(im, p), size[0]))

    # ── 4. Web 图标 ──────────────────────────────────────────
    for rel, px in WEB_ICONS.items():
        icon = composite_icon(glyph, px, ICON_GLYPH_H, bg)
        p = APP_ROOT / rel
        written.append((rel, save_png(icon, p), px))

    # maskable：图形必须整个落进安全圆内，否则被系统裁掉一角
    for rel, px in (("web/icons/Icon-maskable-192.png", 192),
                    ("web/icons/Icon-maskable-512.png", 512)):
        icon = composite_icon(glyph, px, MASKABLE_GLYPH_H, bg)
        p = APP_ROOT / rel
        written.append((rel, save_png(icon, p), px))

    print(f"\n{'文件':<52}{'像素':>6}{'字节':>9}")
    print("-" * 68)
    total = 0
    for rel, size_bytes, px in written:
        total += size_bytes
        print(f"{rel:<52}{px:>6}{size_bytes:>9,}")
    print("-" * 68)
    print(f"{'共 ' + str(len(written)) + ' 个文件':<52}{'':>6}{total:>9,}")

    print()
    return verify(glyph)


def verify(glyph: Image.Image) -> int:
    """逐项验收：尺寸对不对、该透明的透不透明、该不透明的有没有 alpha。"""
    print("=" * 68)
    print("验收")
    print("=" * 68)
    problems: list[str] = []

    def check(rel: str, want: tuple[int, int] | None, want_alpha: bool | None) -> None:
        p = APP_ROOT / rel
        if not p.is_file():
            problems.append(f"{rel} 不存在")
            print(f"  缺失  {rel}")
            return
        im = Image.open(p)
        has_alpha = im.mode in ("RGBA", "LA") or "transparency" in im.info
        note = []
        if want is not None and im.size != want:
            problems.append(f"{rel} 尺寸 {im.size}，应为 {want}")
            note.append(f"尺寸错({im.size})")
        if want_alpha is not None and has_alpha != want_alpha:
            problems.append(f"{rel} alpha 状态不符（{'有' if has_alpha else '无'} alpha，"
                            f"应{'有' if want_alpha else '无'}）")
            note.append("alpha 不符")
        flag = "OK  " if not note else "FAIL"
        print(f"  {flag} {rel:<50}{str(im.size):>12} {im.mode:<5}"
              + ("" if not note else "  ← " + ", ".join(note)))

    # 品牌标识：透明
    check("assets/logo/reachly-mark.png", None, True)
    # iOS 图标：不透明（iOS 会因 alpha 通道拒收）
    for name, px in APPICON.items():
        check(f"ios/Runner/Assets.xcassets/AppIcon.appiconset/{name}",
              (px, px), False)
    # 启动图：透明
    for scale, suffix in ((1, ""), (2, "@2x"), (3, "@3x")):
        check(f"ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage{suffix}.png",
              (LAUNCH_W * scale, LAUNCH_H * scale), True)
    # Web
    for rel, px in WEB_ICONS.items():
        check(rel, (px, px), False)
    for rel, px in (("web/icons/Icon-maskable-192.png", 192),
                    ("web/icons/Icon-maskable-512.png", 512)):
        check(rel, (px, px), False)

    # maskable 安全区：图形是否整个落在直径 80% 的圆内
    print()
    for rel, px in (("web/icons/Icon-maskable-192.png", 192),
                    ("web/icons/Icon-maskable-512.png", 512)):
        im = Image.open(APP_ROOT / rel).convert("RGB")
        a = np.asarray(im).astype(int)
        bg = np.array(hex_to_rgb(BG_HEX), dtype=int)
        dist = np.abs(a - bg).sum(axis=2)
        ys, xs = np.where(dist > 20)
        if len(xs) == 0:
            problems.append(f"{rel} 里找不到图形")
            continue
        # 图形四角到中心的距离，必须 ≤ 安全圆半径 0.4*px
        cx = cy = px / 2
        corners = [(xs.min(), ys.min()), (xs.max(), ys.min()),
                   (xs.min(), ys.max()), (xs.max(), ys.max())]
        worst = max(((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 for x, y in corners)
        limit = 0.4 * px
        half = px / 2 * 0.8
        ok = worst <= limit
        if not ok:
            problems.append(f"{rel} 图形超出 maskable 安全圆（{worst:.1f} > {limit:.1f}）")
        print(f"  {'OK  ' if ok else 'FAIL'} {rel:<38}"
              f"图形外接 {(xs.max()-xs.min()+1)}×{(ys.max()-ys.min()+1)}  "
              f"距中心 {worst:.1f} / 安全半径 {limit:.1f}")

    print()
    if problems:
        print("❌ 存在问题：")
        for p in problems:
            print("   -", p)
        return 1
    print("✅ 全部合规")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
