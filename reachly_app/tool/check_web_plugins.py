#!/usr/bin/env python3
"""构建产物自检：Web 插件是否真的被注册进产物。

## 为什么需要这个脚本

Flutter 的 **web 插件注册文件**（`.dart_tool/flutter_build/<hash>/web_plugin_registrant.dart`）
由构建系统按 pubspec 生成，但它**会被缓存复用**。实测遇到过：

- 新增 `image_picker` → `flutter pub get` 成功 → `flutter build web --release`
  成功、无任何警告 → 部署上去 → 用户点「Choose from library」**毫无反应**。
- 真因：那个注册文件是**加依赖之前**的旧文件，import 列表里没有
  `image_picker_for_web`。于是 `ImagePickerPlatform.instance` 停在默认实现上，
  Web 端一调用就抛错，而客户端当时又把异常 catch 掉了 —— 全程零日志零报错。
- 修复：`flutter clean && flutter pub get && flutter build web --release`

这类故障的可怕之处：**构建全绿、部署全绿、单元测试全绿，只有用户点下去没反应。**

## 两道检查

**A. 过期检测（主力，与插件版本无关）**
   注册文件的 mtime 必须 **不早于 `pubspec.lock`**。
   早于就说明依赖集变了而注册表没重新生成 —— 这正是上面那次事故的形态。
   这一条不依赖任何硬编码字符串，因此不会随依赖升级而失效。

   ⚠️ **基准必须是 `pubspec.lock`，不能用 `pubspec.yaml`**：
   yaml 里还有 assets / fonts，改资源目录也会刷新它的 mtime。
   拿 yaml 当基准会在「只是加了张图」时报假警报 —— 而假警报比没有检查更糟，
   它会让所有人学会忽略这个脚本。（第一版就是这么错的，实测踩到。）

**B. 字面量抽查（补充，能抓「注册了但被 tree-shake 掉」）**
   插件实现内部硬编码的 DOM id / URL 片段会以字符串字面量留在产物里，
   minify 不会改写字符串。缺了就说明代码没进产物。

   ⚠️ 字面量必须**实测确认存在**再加进来。乱猜一个（比如给 Firestore 猜
   `firestore.googleapis.com`）会得到假警报，而假警报比没有检查更糟 ——
   它会让所有人学会忽略这个脚本。
"""
import pathlib
import re
import sys

APP_ROOT = pathlib.Path(__file__).resolve().parent.parent

# 插件 → 实现内部必然出现的字符串字面量（均已实测确认）。
REQUIRED = {
    # 用来托管 <input type=file> 的容器 id，硬编码在插件里。
    'image_picker_for_web': 'flt-image-picker-inputs',
}

# 这些插件在 Web 上靠宿主页面 <script> 提供实现，产物里查不到字面量是正常的。
# 列出来是为了让后人别误把它们加进 REQUIRED。
NOT_IN_BUNDLE_BY_DESIGN = {
    'agora_rtc_engine_web': '运行时已不走 iris 桥；Web 音视频由 '
                            'web/vendor/AgoraRTC_N-4.24.8.js（index.html 引入）直连',
    'sign_in_with_apple_web': 'appleid.auth.js 由 index.html 引入',
}


def check_registrant_freshness() -> list[str]:
    """A：注册文件必须不早于 **依赖集**。

    ★ 判据为什么是 `pubspec.lock` 而不是 `pubspec.yaml`：

    `pubspec.yaml` 里除了依赖还写着 assets、fonts 等，**改 assets 也会刷新它的
    mtime**。第一版拿它当基准，结果只是往 `pubspec.yaml` 加了一个
    `assets/badges/` 目录，就被判成「注册表过期」—— 假警报。

    而 `pubspec.lock` 只在**依赖集变化**时才变，正是「需要重新生成插件注册表」
    的精确条件。原始事故里它同样能命中（注册表 10:44 / lock 19:23）。

    仍然把 `pubspec.yaml` 更新但 lock 未动的情况打印出来，只是不作为失败 ——
    让人一眼能看出「这次改的是资源，不是依赖」。
    """
    problems: list[str] = []

    registrants = list(
        (APP_ROOT / '.dart_tool' / 'flutter_build')
        .glob('*/web_plugin_registrant.dart'))
    if not registrants:
        return ['找不到 .dart_tool/flutter_build/*/web_plugin_registrant.dart'
                '（未构建过 Web？）']

    lock = APP_ROOT / 'pubspec.lock'
    yaml = APP_ROOT / 'pubspec.yaml'
    if not lock.is_file():
        return ['找不到 pubspec.lock']

    registrant = max(regs := registrants, key=lambda p: p.stat().st_mtime)
    reg_m = registrant.stat().st_mtime
    lock_m = lock.stat().st_mtime

    print(f'  registrant: {registrant.relative_to(APP_ROOT)}')
    print(f'     mtime {reg_m:.0f}')
    print(f'  pubspec.lock: mtime {lock_m:.0f}（判据）')

    if reg_m < lock_m:
        problems.append(
            f'{registrant.name} 比 pubspec.lock 还旧 —— 依赖集变了但注册表没重新生成，'
            f'新加的 Web 插件不会生效')
    else:
        print('  OK   注册文件不早于 pubspec.lock')

    if yaml.is_file() and reg_m < yaml.stat().st_mtime:
        print('  note pubspec.yaml 更新但 lock 未动 —— 改的应该是 assets/fonts，'
              '不影响插件注册表')

    # 顺带把注册了哪些插件打出来，出问题时一眼能看到缺了谁。
    text = registrant.read_text(encoding='utf-8', errors='replace')
    plugins = re.findall(r'^\s*(\w+)\.registerWith\(registrar\);', text, re.M)
    print(f'  已注册 {len(plugins)} 个插件: {", ".join(plugins)}')

    return problems


def check_bundle_markers(web_dir: pathlib.Path) -> list[str]:
    """B：抽查插件实现的字面量是否真的进了入口 JS。"""
    problems: list[str] = []

    entry = None
    index = web_dir / 'index.html'
    if index.is_file():
        html = index.read_text(encoding='utf-8', errors='replace')
        m = re.findall(r'main\.[0-9a-f]{16}\.js', html)
        if m and (web_dir / m[0]).is_file():
            entry = web_dir / m[0]
    if entry is None:
        candidates = sorted(web_dir.glob('main*.js'))
        if not candidates:
            return [f'在 {web_dir} 里找不到入口 JS']
        entry = candidates[0]

    src = entry.read_text(encoding='utf-8', errors='replace')
    print(f'  入口: {entry.name}（{len(src)} 字符）')

    for plugin, marker in REQUIRED.items():
        n = src.count(marker)
        print(f'  {"OK  " if n else "MISS"} {plugin:22s} "{marker}" × {n}')
        if not n:
            problems.append(f'{plugin} 的实现没进产物（缺字面量 "{marker}"）')

    return problems


def main() -> int:
    web_dir = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else APP_ROOT / 'build' / 'web'
    if not web_dir.is_dir():
        print(f'[check_web_plugins] 目录不存在：{web_dir}')
        return 2

    print('[check_web_plugins] A. 注册文件时效')
    problems = check_registrant_freshness()
    print('[check_web_plugins] B. 产物字面量')
    problems += check_bundle_markers(web_dir)

    if problems:
        print()
        print('[check_web_plugins] ❌ 未通过：')
        for p in problems:
            print(f'    - {p}')
        print()
        print('  修复：flutter clean && flutter pub get && flutter build web --release')
        return 1

    print('[check_web_plugins] ✅ 全部通过')
    return 0


if __name__ == '__main__':
    sys.exit(main())
