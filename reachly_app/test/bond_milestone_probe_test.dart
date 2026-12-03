import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/models/bond_milestone.dart';
import 'package:reachly_app/core/models/friend.dart';

/// 关系里程碑（§13.5.5）。
///
/// 这里最贵的一类 bug 是「重复发奖」：里程碑由计数派生，而结算可能重跑
/// （重连、补写、换设备）。所以除了数值边界，还要钉住幂等键的存在。
Friend _f({
  int calls = 0,
  int talkSec = 0,
  int weeks = 0,
  int bondScore = 0,
  DateTime? firstCallAt,
}) =>
    Friend(
      id: 'f1',
      name: 'Alex',
      bondLevel: BondLevel.acquaintance,
      bondScore: bondScore,
      status: PresenceStatus.offline,
      totalCallCount: calls,
      totalTalkSec: talkSec,
      weekStreak: weeks,
      firstCallAt: firstCallAt,
    );

Set<BondMilestoneId> _ids(Friend f, DateTime now) =>
    BondMilestones.earned(f, now).map((m) => m.id).toSet();

void main() {
  final DateTime now = DateTime(2026, 12, 3, 12);

  group('[里程碑] 定义', () {
    test('正好 10 张，id 不重复', () {
      expect(BondMilestones.all.length, 10);
      expect(BondMilestones.all.map((m) => m.id).toSet().length, 10);
    });

    test('奖励与规范一致（20/50/150/300/100/250/120/300/365/500）', () {
      expect(
        BondMilestones.all.map((m) => m.ember).toList(),
        <int>[20, 50, 150, 300, 100, 250, 120, 300, 365, 500],
      );
    });
  });

  group('[里程碑] 解锁条件', () {
    test('零通话：一张都没有', () {
      expect(_ids(_f(), now), isEmpty);
    });

    test('第 1 通：只解锁「初次通话」', () {
      expect(_ids(_f(calls: 1, firstCallAt: now), now),
          <BondMilestoneId>{BondMilestoneId.firstCall});
    });

    test('第 10 通：同时有 firstCall 与 calls10', () {
      expect(
        _ids(_f(calls: 10, firstCallAt: now), now),
        <BondMilestoneId>{BondMilestoneId.firstCall, BondMilestoneId.calls10},
      );
    });

    test('第 100 通：四张通话卡全解锁', () {
      final Set<BondMilestoneId> ids = _ids(_f(calls: 100, firstCallAt: now), now);
      expect(ids.contains(BondMilestoneId.calls10), isTrue);
      expect(ids.contains(BondMilestoneId.calls50), isTrue);
      expect(ids.contains(BondMilestoneId.calls100), isTrue);
    });

    test('累计 10 小时：时间边界落在 36000 秒', () {
      expect(_ids(_f(talkSec: 35999), now).contains(BondMilestoneId.hours10),
          isFalse);
      expect(_ids(_f(talkSec: 36000), now).contains(BondMilestoneId.hours10),
          isTrue);
    });

    test('累计 50 小时', () {
      expect(_ids(_f(talkSec: 50 * 3600), now).contains(BondMilestoneId.hours50),
          isTrue);
    });

    test('连续 4 周 / 12 周', () {
      expect(_ids(_f(weeks: 3), now).contains(BondMilestoneId.weeks4), isFalse);
      expect(_ids(_f(weeks: 4), now).contains(BondMilestoneId.weeks4), isTrue);
      expect(_ids(_f(weeks: 12), now).contains(BondMilestoneId.weeks12), isTrue);
    });

    test('一周年：首通满 365 天才算', () {
      expect(
        _ids(_f(calls: 5, firstCallAt: now.subtract(const Duration(days: 364))),
                now)
            .contains(BondMilestoneId.anniversary),
        isFalse,
      );
      expect(
        _ids(_f(calls: 5, firstCallAt: now.subtract(const Duration(days: 365))),
                now)
            .contains(BondMilestoneId.anniversary),
        isTrue,
      );
    });

    test('Bond 1000：灵魂纽带', () {
      expect(_ids(_f(bondScore: 999), now).contains(BondMilestoneId.soulBond),
          isFalse);
      expect(_ids(_f(bondScore: 1000), now).contains(BondMilestoneId.soulBond),
          isTrue);
    });
  });

  group('[里程碑] 进度', () {
    test('未开始是 0，达成是 1，中间在 0-1 之间', () {
      final BondMilestone m = BondMilestones.byId(BondMilestoneId.calls10);
      expect(BondMilestones.progressOf(_f(calls: 0), m, now), 0);
      expect(BondMilestones.progressOf(_f(calls: 10), m, now), 1);
      final double mid = BondMilestones.progressOf(_f(calls: 5), m, now);
      expect(mid, greaterThan(0));
      expect(mid, lessThan(1));
    });

    test('超额完成也不会超过 1', () {
      final BondMilestone m = BondMilestones.byId(BondMilestoneId.calls10);
      expect(BondMilestones.progressOf(_f(calls: 999), m, now), 1);
    });
  });

  group('[里程碑] 幂等与接线', () {
    test('发奖前会先排除已解锁的（防重复发）', () {
      final String src =
          File('lib/core/providers/reachly_providers.dart').readAsStringSync();
      final int start = src.indexOf('5.5 关系里程碑');
      expect(start, greaterThan(0));
      final String body = src.substring(start, start + 1600);
      expect(body.contains('already.contains(m.id.name)'), isTrue,
          reason: '少了这个过滤，重连/重跑结算会重复发 Ember');
    });

    test('解锁后会落库（否则重启就忘）', () {
      final String src =
          File('lib/core/providers/reachly_providers.dart').readAsStringSync();
      expect(src.contains('saveBondMilestones'), isTrue);
    });

    test('结算重建数据时带上里程碑', () {
      final String src =
          File('lib/core/providers/reachly_providers.dart').readAsStringSync();
      final int idx = src.indexOf('bondMilestones: milestones');
      expect(idx, greaterThan(0));
    });
  });
}
