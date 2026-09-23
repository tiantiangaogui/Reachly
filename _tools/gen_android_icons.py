#!/usr/bin/env python3
"""从 assets/logo/reachly-logo-icon-only-1024.png 生成 Android 桌面图标。

用法：
    python _tools/gen_android_icons.py

产出（写入 reachly_app/android/app/src/main/res/）：
    mipmap-{m,h,xh,xxh,xxxh}dpi/ic_launcher.png     传统图标（48 / 72 / 96 / 144 / 192）
    mipmap-*/ic_launcher_foreground.png             自适应图标的前景层（108dp 基准）
    mipmap-anydpi-v26/ic_launcher.xml               自适应图标声明（Android 8+ 用）
    values/ic_launcher_background.xml               背景色（取自源图四角）

为什么自己生成而不是引 `flutter_launcher_icons`：
  只在 Android 一侧换图标，为它加一个 dev 依赖会改写 pubspec.lock，而
  `avatar_profile_probe_test` 会用 pubspec.lock 的 mtime 判定 Web 插件注册表
  是否过期 —— 为一件静态资源的活儿引入这串连锁不划算。PIL 已经够用。

为什么前景层用「整张不透明图」而不是抠出火焰：
  抠图会在火焰边缘留下奶白描边（源图底色与火焰是渐变过渡，阈值一割就有毛边）。
  自适应图标的前景是 108dp 画布、可视区是中间 72dp，而火焰本身只占源图中央
  约 60% —— 直接铺满画布既不会裁到火焰，也不会露出背景层（前景不透明，
  背景色因此永远不会被看到，只作声明存在）。
"""
from __future__ import annotations

import sys
from pathlib import Path

try:
    from PIL import Image
except ImportError:
    sys.exit('✗ 需要 Pillow：pip install Pillow')

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / 'reachly_app' / 'assets' / 'logo' / 'reachly-logo-icon-only-1024.png'
RES = ROOT / 'reachly_app' / 'android' / 'app' / 'src' / 'main' / 'res'

# Android 各密度基准：传统图标 48dp，自适应前景 108dp
DENSITIES = {
    'mdpi': (48, 108),
    'hdpi': (72, 162),
    'xhdpi': (96, 216),
    'xxhdpi': (144, 324),
    'xxxhdpi': (192, 432),
}

ADAPTIVE_XML = '''<?xml version="1.0" encoding="utf-8"?>
<!-- 自适应图标（Android 8+）：前景铺满画布，背景色仅作声明。
     由 _tools/gen_android_icons.py 生成，勿手改。 -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
'''

BACKGROUND_XML = '''<?xml version="1.0" encoding="utf-8"?>
<!-- 取自主图标底色的近似值（gen_android_icons.py 采样四角得到）。
     前景层不透明，该色实际不会露出。 -->
<resources>
    <color name="ic_launcher_background">#{hex}</color>
</resources>
'''


def main() -> None:
    if not SRC.exists():
        sys.exit(f'✗ 找不到源图：{SRC}')
    res_root = RES
    if not res_root.exists():
        sys.exit(f'✗ 找不到 Android 资源目录：{res_root}\n'
                 f'  先补 Android 工程：flutter create --platforms=android .')

    src = Image.open(SRC).convert('RGB')
    if src.width != src.height:
        sys.exit(f'✗ 源图必须是正方形，当前 {src.width}x{src.height}')

    # 背景色 = 四角平均值（源图底色；用于 values 里的声明）
    corners = [src.getpixel(p) for p in (
        (2, 2), (src.width - 3, 2), (2, src.height - 3), (src.width - 3, src.height - 3))]
    bg = tuple(sum(c[i] for c in corners) // len(corners) for i in range(3))
    bg_hex = '%02X%02X%02X' % bg
    print(f'源图 {src.width}x{src.height} · 底色 #{bg_hex}')

    for density, (legacy, adaptive) in DENSITIES.items():
        out = res_root / f'mipmap-{density}'
        out.mkdir(parents=True, exist_ok=True)
        src.resize((legacy, legacy), Image.LANCZOS).save(out / 'ic_launcher.png')
        src.resize((adaptive, adaptive), Image.LANCZOS).save(
            out / 'ic_launcher_foreground.png')
        print(f'  mipmap-{density:<8} ic_launcher {legacy}px · '
              f'foreground {adaptive}px')

    anydpi = res_root / 'mipmap-anydpi-v26'
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / 'ic_launcher.xml').write_text(ADAPTIVE_XML, encoding='utf-8', newline='\n')

    values = res_root / 'values'
    values.mkdir(parents=True, exist_ok=True)
    (values / 'ic_launcher_background.xml').write_text(
        BACKGROUND_XML.replace('{hex}', bg_hex), encoding='utf-8', newline='\n')

    print(f'  mipmap-anydpi-v26/ic_launcher.xml · values/ic_launcher_background.xml')
    print('✓ 完成 —— 重跑 `python _tools/build_apk.py` 出包即可看到新图标')


if __name__ == '__main__':
    main()
