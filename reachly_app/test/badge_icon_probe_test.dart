import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 成就徽章图标的资源与实现断言。
///
/// ## 这一组在防什么
///
/// 用户报「成就页面的图标很多都是一样的」。查下来不是资源缺失，而是
/// `achievement.dart` 里那张 `code → emoji` 表**按「族」复用同一个 emoji**：
///
///   🔥 连击族 6 枚（streak_3 / 7 / 14 / 30 / 60 / 100）
///   🌊 深度族 5 枚（deep_1h / 10h / 50h / 100h / 500h）
///   🦋 社交族 4 枚（connector_5 / 10 / 25 / 50）
///   💎 羁绊族 2 枚（bond_50 / bond_100）
///
/// **22 枚里 17 枚只用了 4 个图形** —— 徽章墙看上去自然「很多都一样」。
///
/// 现在改成每枚成就一张独立资源（`assets/badges/<code>.png`）。
/// 下面这几条断言就是防止它退回去：
///   1. 22 个资源文件必须真实存在（漏一个会静默变成兜底奖杯图标）；
///   2. `badgeIconAsset` 必须按 code 生成，且 22 条互不相同；
///   3. `emoji` 那套映射不能再出现（它在结构上允许「一族共用一个图形」）。
void main() {
  final String model = _read('lib/core/models/achievement.dart');
  final String config = _read('assets/config/achievements.json');
  final Directory badgeDir = Directory('assets/badges');

  /// 从 config 里取出全部成就 code（**不 import 业务代码**：
  /// 这一组要能在模型层改坏时依然独立发现配置文件与资源是否对得上）。
  List<String> codes() {
    final RegExp re = RegExp(r'"code"\s*:\s*"([a-z0-9_]+)"');
    return re.allMatches(config).map((m) => m.group(1)!).toList();
  }

  group('[徽章] 每枚成就一张独立资源', () {
    test('config 里有 22 枚成就', () {
      expect(codes().length, 22,
          reason: '成就数量变了就要同步增删资源与测试，这里先卡住');
    });

    test('每枚成就都有对应的资源文件', () {
      expect(badgeDir.existsSync(), isTrue,
          reason: 'assets/badges/ 不存在 —— pubspec 里声明了它却没有内容，'
              '所有徽章都会退化成兜底图标');
      final List<String> missing = <String>[];
      for (final String code in codes()) {
        final File f = File('assets/badges/$code.png');
        if (!f.existsSync()) {
          missing.add(code);
        }
      }
      expect(missing, isEmpty,
          reason: '缺少徽章资源：$missing。'
              '缺资源不会报错，只会让那几枚变成灰色的兜底奖杯 —— '
              '正是「很多都一样」这类问题的典型表现');
    });

    test('资源文件都不是空文件（防止生成/处理中断留下 0 字节）', () {
      final List<String> tiny = <String>[];
      for (final String code in codes()) {
        final File f = File('assets/badges/$code.png');
        if (f.existsSync() && f.lengthSync() < 1024) {
          tiny.add('$code(${f.lengthSync()}B)');
        }
      }
      expect(tiny, isEmpty, reason: '这些资源小得不像一张 256×256 的图：$tiny');
    });

    test('没有多余的历史遗留资源（避免误以为还在用）', () {
      if (!badgeDir.existsSync()) return;
      final Set<String> known = codes().toSet();
      final List<String> extra = badgeDir
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .where((n) => n.endsWith('.png'))
          .map((n) => n.substring(0, n.length - 4))
          .where((n) => !known.contains(n))
          .toList();
      expect(extra, isEmpty, reason: 'assets/badges/ 里有配置中不存在的 code：$extra');
    });
  });

  group('[徽章] 渲染路径不许退回「按族共用」', () {
    test('badgeIconAsset 按 code 生成资源路径', () {
      expect(
        model.contains(r"assets/badges/$code.png"),
        isTrue,
        reason: '资源路径必须由 code 推导。改成查表就多了一张可能漂移的映射表',
      );
    });

    test('emoji 映射必须已经删除', () {
      expect(
        model.contains('badgeEmoji'),
        isFalse,
        reason: 'badgeEmoji 表在结构上允许「一族共用一个图形」，'
            '而这正是这一轮要消灭的问题。不要再把它加回来',
      );
      expect(
        RegExp(r'\bString\s+emoji\b').hasMatch(model),
        isFalse,
        reason: 'Achievement 不该再有 emoji 字段',
      );
    });

    test('渲染点统一走 BadgeGlyph（隐藏成就的遮罩规则只有一处实现）', () {
      // 5 个渲染点：成就墙（已解锁/未解锁）、详情页、解锁页、个人页最近徽章。
      // 散落各处自己写 Image.asset 的话，「隐藏成就不剧透」这条规则
      // 迟早会在某一处被漏掉。
      for (final String rel in <String>[
        'lib/features/achievements/achievements_page.dart',
        'lib/features/achievements/badge_detail_page.dart',
        'lib/features/achievements/unlock_page.dart',
        'lib/features/profile/profile_page.dart',
      ]) {
        final String src = _read(rel);
        expect(
          src.contains('BadgeGlyph('),
          isTrue,
          reason: '$rel 没有走 BadgeGlyph —— 徽章的隐藏遮罩/兜底逻辑会分叉',
        );
        expect(
          // ⚠️ 双引号 raw 串：要匹配的字符里含单引号，
          // 而单引号 raw 串里的 `\'` 不会被转义、会直接截断字符串。
          RegExp(r"""Image\.asset\(\s*['"]assets/badges/""").hasMatch(src),
          isFalse,
          reason: '$rel 直接引用了 assets/badges/ 路径 —— 应通过 BadgeGlyph',
        );
      }
    });

    test('BadgeGlyph 组件存在，且隐藏态用问号而不是真图标', () {
      final String common = _read('lib/app/widgets/common.dart');
      expect(common.contains('class BadgeGlyph extends StatelessWidget'),
          isTrue);
      expect(
        common.contains('Achievement.hiddenGlyph'),
        isTrue,
        reason: '隐藏且未解锁时不能显示真图标（会剧透隐藏成就）',
      );
    });

    test('兜底不能退回 emoji（否则老问题会无声复活）', () {
      final String common = _read('lib/app/widgets/common.dart');
      final int start = common.indexOf('class BadgeGlyph');
      final String body = common.substring(start, start + 2600);
      expect(
        body.contains('errorBuilder'),
        isTrue,
        reason: '资源缺失时要有兜底，不能留白',
      );
      expect(
        body.contains('Icons.emoji_events_rounded'),
        isTrue,
        reason: '兜底用一个中性奖杯图标',
      );
    });
  });
}

String _read(String relative) {
  final File f = File(relative);
  if (!f.existsSync()) {
    throw StateError('读不到文件：${f.absolute.path}');
  }
  return f.readAsStringSync();
}
