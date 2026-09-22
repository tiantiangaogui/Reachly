#!/usr/bin/env python3
"""把 t2i 出的徽章原图处理成可直接打包的资源。

三个步骤，每一步都有非做不可的理由：

1. **白底抠成透明**
   应用里徽章是「染色圆底 + 图标」的结构（`achievements_page` / `badge_detail_page`
   / `unlock_page` / `profile_page` 四处都是）。如果资源自带白色方块，
   圆底上就会出现一个白方块。所以必须透明。

   做法是**从四边向内 flood fill**，而不是「把所有接近白色的像素置透明」——
   后者会把图形内部的高光/留白一起吃掉（火焰内芯就是浅黄色，很容易误伤）。

2. **按内容裁到边框再补成正方形**
   模型给的构图每次留白都不一样大，不裁的话 22 枚图标在同一列里大小参差。

3. **缩放到统一尺寸**
   原图 1088×1088，交付 256×256 —— 徽章墙上最大显示约 96pt，
   256 在 2x/3x 下足够，且能显著压小 Web 端要下载的体积。
"""
import json
import pathlib
import sys
from collections import deque

from PIL import Image

ROOT = pathlib.Path(r'C:\project\Reachly')
RAW = ROOT / '_badges' / 'raw'
OUT = ROOT / 'reachly_app' / 'assets' / 'badges'

WORK = 512          # 中间处理尺寸（原图 1088，缩到 512 再处理快很多）
FINAL = 256         # 交付尺寸（徽章墙上最大约 96pt，2x/3x 下 256 足够）
MARGIN = 0.06       # 四周留白比例
WHITE_TOL = 30      # 与纯白的容差（每通道）


def near_white(px: tuple[int, int, int], tol: int = WHITE_TOL) -> bool:
    return px[0] >= 255 - tol and px[1] >= 255 - tol and px[2] >= 255 - tol


def flood_transparent(im: Image.Image) -> Image.Image:
    """从四边 flood fill 掉连通的近白背景，返回 RGBA。"""
    w, h = im.size
    px = im.load()
    out = im.convert('RGBA')
    opx = out.load()

    seen = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()

    for x in range(w):
        for y in (0, h - 1):
            if not seen[y * w + x] and near_white(px[x, y]):
                seen[y * w + x] = 1
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not seen[y * w + x] and near_white(px[x, y]):
                seen[y * w + x] = 1
                q.append((x, y))

    while q:
        x, y = q.popleft()
        r, g, b, _ = opx[x, y]
        opx[x, y] = (r, g, b, 0)
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h:
                i = ny * w + nx
                if not seen[i] and near_white(px[nx, ny]):
                    seen[i] = 1
                    q.append((nx, ny))
    return out


def autocrop_square(im: Image.Image) -> Image.Image:
    bbox = im.getchannel('A').getbbox()
    if bbox is None:
        return im
    im = im.crop(bbox)
    w, h = im.size
    side = max(w, h)
    pad = int(side * MARGIN)
    side += pad * 2
    canvas = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    canvas.paste(im, ((side - w) // 2, (side - h) // 2))
    return canvas


def resize_square(im: Image.Image, size: int) -> Image.Image:
    """缩放到统一尺寸。

    这里直接用 `Image.resize` 对 RGBA 做 LANCZOS，**没有**做预乘 alpha。
    理由：每个图形的**外沿都是深色描边**（提示词里强制的 `thick uniform dark
    outlines`），所以重采样时与「透明黑」混合出来的是更深的边，
    视觉上不可见。会出问题的场景是「浅色图形直接贴着透明边界」——
    本批资源的构图不会出现这种情况。

    以后若要复用这个脚本处理**没有深色描边**的素材，必须改成预乘处理
    （否则浅色边缘会出现一圈灰白边）。
    """
    return im.resize((size, size), Image.LANCZOS)


def main() -> int:
    only = set(sys.argv[1:]) or None
    OUT.mkdir(parents=True, exist_ok=True)

    report = {}
    for d in sorted(RAW.iterdir()):
        if not d.is_dir() or d.name.startswith('_'):
            continue
        if only and d.name not in only:
            continue
        src = next((f for f in d.iterdir()
                    if f.suffix.lower() in ('.webp', '.png', '.jpg')), None)
        if src is None:
            report[d.name] = 'no-source'
            continue
        im = Image.open(src).convert('RGB').resize((WORK, WORK), Image.LANCZOS)
        # 先抠背景，再裁，再缩放
        cut = flood_transparent(im)
        cropped = autocrop_square(cut)
        final = resize_square(cropped, FINAL)
        dst = OUT / f'{d.name}.png'
        final.save(dst, optimize=True)
        report[d.name] = f'{dst.name} {dst.stat().st_size}B'

    for k, v in report.items():
        print(f'  {k:14s} {v}')
    print(f'\n共 {len(report)} 枚 -> {OUT}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
