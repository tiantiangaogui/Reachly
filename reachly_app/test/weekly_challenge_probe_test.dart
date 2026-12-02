import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/models/weekly_challenge.dart';

/// 每周挑战（§13.5.1）的规则用例。
///
/// 重点不在 UI，而在三件容易错的事：
///   1. ISO 周键跨年（2027-01-01 属于 2026-W53，不是 2027-W01）
///   2. 主题按周轮换必须稳定（不能用「一年中的第几周」，跨年会跳变）
///   3. 配置残缺时宁可不显示挑战，也不显示半截任务
void main() {
  group('[挑战赛] ISO 周键', () {
    test('周四决定归属年：2026-12-31 是 W53', () {
      expect(WeeklyChallenge.weekKeyOf(DateTime(2026, 12, 31)), '2026-W53');
    });

    test('2027-01-01（周五）仍属于 2026-W53', () {
      expect(WeeklyChallenge.weekKeyOf(DateTime(2027, 1, 1)), '2026-W53');
    });

    test('同一周的周一到周日是同一个 weekKey', () {
      // 2026-11-30 是周一
      final String monday = WeeklyChallenge.weekKeyOf(DateTime(2026, 11, 30));
      for (int d = 1; d <= 6; d++) {
        expect(
          WeeklyChallenge.weekKeyOf(DateTime(2026, 11, 30 + d)),
          monday,
          reason: '第 $d 天应与周一同一周',
        );
      }
    });

    test('跨周会换键', () {
      expect(
        WeeklyChallenge.weekKeyOf(DateTime(2026, 11, 30)) ==
            WeeklyChallenge.weekKeyOf(DateTime(2026, 12, 7)),
        isFalse,
      );
    });
  });

  group('[挑战赛] 主题轮换', () {
    const WeeklyChallengeConfig config = WeeklyChallengeConfig(
      bonusEmber: 80,
      bonusXp: 120,
      themes: <WeeklyChallengeTheme>[
        WeeklyChallengeTheme(themeId: 'a', questIds: <String>['q1', 'q2', 'q3']),
        WeeklyChallengeTheme(themeId: 'b', questIds: <String>['q4', 'q5', 'q6']),
      ],
    );

    test('相邻两周主题不同', () {
      final WeeklyChallenge? w1 = config.forDate(DateTime(2026, 11, 30));
      final WeeklyChallenge? w2 = config.forDate(DateTime(2026, 12, 7));
      expect(w1, isNotNull);
      expect(w2, isNotNull);
      expect(w1!.themeId, isNot(w2!.themeId));
    });

    test('同一周内任意一天主题一致', () {
      final String a = config.forDate(DateTime(2026, 11, 30))!.themeId;
      final String b = config.forDate(DateTime(2026, 12, 6))!.themeId;
      expect(a, b);
    });

    test('轮换是稳定的：同一日期重复计算结果相同', () {
      final DateTime d = DateTime(2027, 3, 3);
      expect(config.forDate(d)!.themeId, config.forDate(d)!.themeId);
    });

    test('空配置不产生挑战（首页不显示这张卡）', () {
      expect(WeeklyChallengeConfig.empty.forDate(DateTime(2026, 12, 2)), isNull);
      expect(WeeklyChallengeConfig.empty.isEnabled, isFalse);
    });

    test('周结束时间落在周日 23:59:59', () {
      final WeeklyChallenge c = config.forDate(DateTime(2026, 12, 2))!;
      expect(c.endsAt.weekday, DateTime.sunday);
      expect(c.endsAt.hour, 23);
      expect(c.endsAt.minute, 59);
    });
  });

  group('[挑战赛] 配置容错', () {
    test('只有 2 个任务的残缺主题被丢弃', () {
      final WeeklyChallengeConfig c = WeeklyChallengeConfig.fromJson(
        <String, dynamic>{
          'bonus': <String, dynamic>{'ember': 90, 'xp': 130},
          'themes': <dynamic>[
            <String, dynamic>{
              'theme_id': 'broken',
              'quest_ids': <String>['q1', 'q2'],
            },
            <String, dynamic>{
              'theme_id': 'ok',
              'quest_ids': <String>['q1', 'q2', 'q3'],
            },
          ],
        },
      );
      expect(c.themes.length, 1);
      expect(c.themes.first.themeId, 'ok');
      expect(c.bonusEmber, 90);
      expect(c.bonusXp, 130);
    });

    test('缺 bonus 时用 80/120 兜底', () {
      final WeeklyChallengeConfig c = WeeklyChallengeConfig.fromJson(
        <String, dynamic>{
          'themes': <dynamic>[
            <String, dynamic>{
              'theme_id': 'x',
              'quest_ids': <String>['a', 'b', 'c'],
            },
          ],
        },
      );
      expect(c.bonusEmber, 80);
      expect(c.bonusXp, 120);
    });
  });

  group('[挑战赛] 接入门禁', () {
    test('配置文件已登记到 assets', () {
      final String pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('assets/config/'), isTrue);
    });

    test('首页用的是「3/3 且未领取」才显示按钮', () {
      final String page =
          File('lib/features/home/today_page.dart').readAsStringSync();
      expect(page.contains('challengeReadyToClaim'), isTrue);
      expect(page.contains('_WeeklyChallengeCard'), isTrue);
    });

    test('领取走幂等方法，不在 UI 里直接加币', () {
      final String page =
          File('lib/features/home/today_page.dart').readAsStringSync();
      expect(page.contains('claimChallengeBonus'), isTrue);
      expect(page.contains('stats.applyReward'), isFalse);
    });

    test('结算重建数据时保留挑战字段', () {
      final String providers =
          File('lib/core/providers/reachly_providers.dart').readAsStringSync();
      // 重建时丢了 challenge 的话，打完电话首页挑战卡会消失
      final int idx = providers.indexOf('challenge: current.challenge');
      expect(idx, greaterThan(0));
    });
  });
}
