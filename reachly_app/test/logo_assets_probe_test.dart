import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// 品牌标识（logo）在各处的尺寸与格式约束。
///
/// ## 这一组在防什么
///
/// 一张 logo 要派生成 24 个文件、散落在 4 个互不相干的目录里：
/// iOS 图标集、iOS 启动图、Web PWA 图标、Flutter 资源。
/// 它们之间没有任何机制保证一致，而**每一个出错的方式都是静默的**：
///
///   - iOS 图标带 alpha 通道 → **App Store 直接拒收**（不是显示问题，是上传就被拦）
///   - 图标文件缺失 → Xcode 用占位或干脆不显示，构建不报错
///   - Web 图标尺寸与 `manifest.json` 声明不符 → 浏览器静默忽略该图标
///   - 启动图的尺寸与 storyboard 里声明的不一致 → 启动图被拉伸或错位
///   - `FlameLogo` 引用的资源路径没写进 pubspec → 运行时才炸，且是运行时
///
/// 这些全部靠断言钉住。改 logo 后跑 `tool/make_logo_assets.py` 重新生成，
/// 再跑本文件确认没有漏项。
void main() {
  const String markPath = 'assets/logo/reachly-mark.png';

  group('[logo] App 内标识', () {
    test('资源文件存在，且真的是透明底 PNG', () {
      final _Png png = _readPng(markPath);
      expect(png.hasAlpha, isTrue,
          reason: 'App 内标识必须是透明底 —— 不透明的话在深色页面上会是一块奶白方块');
      expect(png.width / png.height, closeTo(0.75, 0.02),
          reason: '宽高比应约 0.75（与源图图形一致）。'
              '偏离说明抠图或紧裁出了问题，比如把背景也算进了前景');
      // 尺寸要够 72pt @3x = 216px 显示
      expect(png.width, greaterThanOrEqualTo(216),
          reason: '启动页最大 72pt，3x 需要 216px 宽');
    });

    test('已声明进 pubspec', () {
      final String pubspec = _read('pubspec.yaml');
      expect(pubspec.contains('assets/logo/reachly-mark.png'), isTrue,
          reason: '没声明的话运行时才报「Unable to load asset」');
      // 1024 源图不该被打进产物：Flutter 端只用得到那一张紧裁后的标识。
      // 断言「没有整目录声明」要看到行首的列表符号 —— 只搜 'assets/logo/'
      // 会命中 'assets/logo/reachly-mark.png' 自己（第一版就是这么误报的）。
      expect(RegExp(r'^\s*-\s*assets/logo/\s*$', multiLine: true).hasMatch(pubspec),
          isFalse,
          reason: '应逐个声明需要的文件，不要整目录声明 —— '
              '那会把 1024 源图一起打进 Web 产物');
    });

    test('FlameLogo 引用的路径与上面一致，且不再手绘', () {
      final String widget = _read('lib/app/widgets/flame_logo.dart');
      expect(widget.contains("'$markPath'"), isTrue,
          reason: 'FlameLogo.assetPath 必须指向同一个文件，否则这里就会被漏掉');
      // ★ 走 _code()：那句「原来是用 CustomPaint 画的」就在文档注释里，
      //   直接搜原文会命中我自己的解释，得到与事实相反的结论。
      expect(_code(widget).contains('CustomPaint'), isFalse,
          reason: '手绘火焰已被资产取代；留着等于同一个产品有两个标识');
      for (final String site in <String>[
        'lib/features/auth/sign_in_page.dart',
        'lib/features/onboarding/welcome_page.dart',
        'lib/features/shell/splash_page.dart',
      ]) {
        expect(_read(site).contains('FlameLogo'), isTrue,
            reason: '$site 应仍在使用 FlameLogo');
      }
    });
  });

  group('[logo] iOS AppIcon（19 条目 → 15 文件）', () {
    const String dir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    // 文件名 -> 像素边长。像素相同的会被多个条目复用（40 同时是 20x20@2x 与 40x40@1x）。
    const Map<String, int> expected = <String, int>{
      'Icon-App-20x20@1x.png': 20,
      'Icon-App-20x20@2x.png': 40,
      'Icon-App-20x20@3x.png': 60,
      'Icon-App-29x29@1x.png': 29,
      'Icon-App-29x29@2x.png': 58,
      'Icon-App-29x29@3x.png': 87,
      'Icon-App-40x40@1x.png': 40,
      'Icon-App-40x40@2x.png': 80,
      'Icon-App-40x40@3x.png': 120,
      'Icon-App-60x60@2x.png': 120,
      'Icon-App-60x60@3x.png': 180,
      'Icon-App-76x76@1x.png': 76,
      'Icon-App-76x76@2x.png': 152,
      'Icon-App-83.5x83.5@2x.png': 167,
      'Icon-App-1024x1024@1x.png': 1024,
    };

    test('★ 每个图标都不带 alpha 通道（带上就被 App Store 拒收）', () {
      final List<String> bad = <String>[];
      for (final String name in expected.keys) {
        final File f = File('$dir/$name');
        if (!f.existsSync()) {
          bad.add('$name 缺失');
        } else if (_readPng('$dir/$name').hasAlpha) {
          bad.add('$name 带 alpha');
        }
      }
      expect(bad, isEmpty,
          reason: 'iOS 的 App 图标**不允许**有 alpha 通道，上传时会被直接拒绝：\n'
              '  ${bad.join('\n  ')}\n'
              '跑 tool/make_logo_assets.py 重新生成（它合成到不透明底色上）。');
    });

    test('每个图标的像素尺寸与条目声明一致，且都是正方形', () {
      for (final MapEntry<String, int> e in expected.entries) {
        final _Png png = _readPng('$dir/${e.key}');
        expect(png.width, e.value, reason: '${e.key} 宽度不符');
        expect(png.height, e.value, reason: '${e.key} 高度不符');
      }
    });

    test('Contents.json 里引用的文件全部存在（反向核对，防漏档位）', () {
      final Map<String, dynamic> json =
          jsonDecode(_read('$dir/Contents.json')) as Map<String, dynamic>;
      final List<dynamic> images = json['images'] as List<dynamic>;
      expect(images.length, 19, reason: 'iOS 图标条目数变了，要同步增删文件与断言');

      final Set<String> referenced = <String>{};
      for (final dynamic raw in images) {
        final Map<String, dynamic> item = raw as Map<String, dynamic>;
        final String? file = item['filename'] as String?;
        if (file == null) continue;
        referenced.add(file);
        expect(File('$dir/$file').existsSync(), isTrue,
            reason: 'Contents.json 引用了 $file，但文件不存在 —— '
                'Xcode 不会报错，只会在那个档位用空白图标');
      }
      // 反向：磁盘上不该有 Contents.json 没引用的图标文件
      final Set<String> onDisk = Directory(dir)
          .listSync()
          .whereType<File>()
          .map((File f) => f.uri.pathSegments.last)
          .where((String n) => n.endsWith('.png'))
          .toSet();
      expect(onDisk.difference(referenced), isEmpty,
          reason: '有图标文件没被 Contents.json 引用，等于白生成');
      expect(referenced.length, expected.length,
          reason: '唯一文件数与断言表不一致');
    });

    test('1024 营销图标存在且不透明（商店页用它）', () {
      final _Png png = _readPng('$dir/Icon-App-1024x1024@1x.png');
      expect(png.width, 1024);
      expect(png.hasAlpha, isFalse);
    });
  });

  group('[logo] iOS 启动图', () {
    test('1x/2x/3x 三档齐备且等比', () {
      final _Png one = _readPng(
          'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png');
      final _Png two = _readPng(
          'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@2x.png');
      final _Png three = _readPng(
          'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png');
      expect(two.width, one.width * 2);
      expect(three.width, one.width * 3);
      expect(two.height, one.height * 2);
      expect(three.height, one.height * 3);
      // 启动图必须是透明底：底色由 storyboard 提供，
      // 图里再带一层底色就挡住了 storyboard 的配色
      expect(one.hasAlpha, isTrue);
      expect(one.width / one.height, closeTo(0.75, 0.02));
    });

    test('★ storyboard 里声明的尺寸与 1x 实图一致', () {
      final String sb = _read('ios/Runner/Base.lproj/LaunchScreen.storyboard');
      final _Png one = _readPng(
          'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png');
      final RegExpMatch? m = RegExp(
              r'<image name="LaunchImage"\s+width="(\d+)"\s+height="(\d+)"')
          .firstMatch(sb);
      expect(m, isNotNull,
          reason: 'storyboard 里应有 <image name="LaunchImage" width= height= 声明');
      expect(int.parse(m!.group(1)!), one.width,
          reason: 'storyboard 声明的宽度 ${m.group(1)} 与实际图 ${one.width} 不符 —— '
              'IB 缓存的固有尺寸没跟着图一起改');
      expect(int.parse(m.group(2)!), one.height);
    });

    test('★ 启动图底色与 App 背景色一致（否则切首帧会闪一下）', () {
      final String sb = _read('ios/Runner/Base.lproj/LaunchScreen.storyboard');
      final RegExpMatch? m = RegExp(
              r'<color key="backgroundColor"\s+red="([\d.]+)"\s+green="([\d.]+)"\s+blue="([\d.]+)"')
          .firstMatch(sb);
      expect(m, isNotNull, reason: 'storyboard 应显式指定底色');
      // ReachlyColors.background = #F5F2EE
      expect((double.parse(m!.group(1)!) * 255).round(), 0xF5,
          reason: '红通道与 ReachlyColors.background 不符');
      expect((double.parse(m.group(2)!) * 255).round(), 0xF2);
      expect((double.parse(m.group(3)!) * 255).round(), 0xEE);
    });
  });

  group('[logo] Web 图标与 manifest', () {
    test('manifest 声明的每个图标都存在且尺寸相符', () {
      final Map<String, dynamic> manifest =
          jsonDecode(_read('web/manifest.json')) as Map<String, dynamic>;
      final List<dynamic> icons = manifest['icons'] as List<dynamic>;
      expect(icons.length, 4);
      for (final dynamic raw in icons) {
        final Map<String, dynamic> icon = raw as Map<String, dynamic>;
        final String src = icon['src'] as String;
        final int declared = int.parse((icon['sizes'] as String).split('x').first);
        final File f = File('web/$src');
        expect(f.existsSync(), isTrue, reason: 'manifest 声明了 $src 但文件不存在');
        final _Png png = _readPng('web/$src');
        expect(png.width, declared, reason: '$src 实际宽度与 manifest 声明不符');
        expect(png.height, declared);
        // maskable 要完整背景（被系统裁切），不能是透明底
        final bool maskable = (icon['purpose'] as String?) == 'maskable';
        if (maskable) {
          expect(png.hasAlpha, isFalse,
              reason: 'maskable 图标需要铺满的底色，透明底在裁切后会出现空隙');
        }
      }
    });

    test('favicon 存在且是方图', () {
      final _Png png = _readPng('web/favicon.png');
      expect(png.width, png.height);
      expect(png.width, 32);
    });

    test('manifest 里不再是 Flutter 模板占位值', () {
      final String manifest = _read('web/manifest.json');
      expect(manifest.contains('reachly_app'), isFalse,
          reason: '安装到桌面后图标下面的名字会显示 short_name');
      expect(manifest.contains('A new Flutter project'), isFalse);
      expect(manifest.contains('#0175C2'), isFalse,
          reason: 'Flutter 蓝的主题色会让 PWA 顶栏与米色界面冲突');
      expect(manifest.contains('"name": "Reachly"'), isTrue);
    });

    test('index.html 的 apple-touch-icon 指向存在的文件', () {
      final String html = _read('web/index.html');
      final RegExpMatch? m =
          RegExp(r'rel="apple-touch-icon" href="([^"]+)"').firstMatch(html);
      expect(m, isNotNull, reason: 'iOS 添加到主屏时用的是 apple-touch-icon');
      expect(File('web/${m!.group(1)!}').existsSync(), isTrue,
          reason: 'apple-touch-icon 指向 ${m.group(1)}，该文件不存在');
    });
  });
}

/// 只解析 PNG 头，不引第三方依赖。
///
/// IHDR 固定在签名之后：8 字节签名 + 4 字节长度 + 4 字节 "IHDR"，
/// 然后是宽、高各 4 字节大端，接着 1 字节位深、1 字节色彩类型。
class _Png {
  const _Png(this.width, this.height, this.colorType);

  final int width;
  final int height;
  final int colorType;

  /// 是否带 alpha 通道。色彩类型 4 = 灰度+alpha，6 = RGBA。
  bool get hasAlpha => colorType == 4 || colorType == 6;
}

_Png _readPng(String path) {
  final File f = File(path);
  if (!f.existsSync()) {
    throw StateError('读不到图片：${f.absolute.path}');
  }
  final Uint8List b = f.readAsBytesSync();
  if (b.length < 26) throw StateError('$path 太小，不是合法 PNG');
  const List<int> sig = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  for (int i = 0; i < 8; i++) {
    if (b[i] != sig[i]) throw StateError('$path 不是 PNG（签名不符）');
  }
  final ByteData d = ByteData.sublistView(b);
  return _Png(d.getUint32(16), d.getUint32(20), b[25]);
}

String _read(String relative) {
  final File f = File(relative);
  if (!f.existsSync()) {
    throw StateError('读不到文件：${f.absolute.path}');
  }
  return f.readAsStringSync();
}

/// 剥掉整行注释，用于「不得出现 X」这类断言。
///
/// ★ 必须剥：源码里习惯在注释解释「原来这里有 X，已删除」，
/// 直接搜原文会命中那句解释，得到与事实相反的结论。
/// 本项目已经在三处栽在同一个坑上（`_camOff`、`By continuing you agree`、
/// 这里的 `CustomPaint`），所以每写一条反向断言就先想到它。
String _code(String src) =>
    src.replaceAll(RegExp(r'^\s*//.*$', multiLine: true), '');
