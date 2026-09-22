import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/models/achievement.dart';
import 'package:reachly_app/core/models/call_record.dart';
import 'package:reachly_app/core/models/friend.dart';
import 'package:reachly_app/core/models/quest.dart';
import 'package:reachly_app/core/models/user.dart';
import 'package:reachly_app/core/utils/quest_generator.dart';
import 'package:reachly_app/core/utils/quest_judge.dart';

/// 判定管线（docs/task-system-spec.md §3.1 的八步）与奖励公式的单元验证。
///
/// 每一项都对应规格里的一条硬规则，断言的是数值边界而非"能跑通"。
void main() {
  const Friend friend = Friend(
    id: 'f_test',
    name: 'Tom',
    bondLevel: BondLevel.friend,
    bondScore: 30,
    status: PresenceStatus.online,
  );

  Quest makeQuest({
    String questId = 'q_test',
    int durationSec = 300,
    QuestScenario scenario = QuestScenario.standard,
    QuestTarget target = QuestTarget.any,
    QuestPeriod period = QuestPeriod.daily,
    AccumulateRule? accumulate,
    bool streakEligible = true,
  }) =>
      Quest(
        questId: questId,
        title: 'Daily Hello',
        description: '',
        period: period,
        scenario: scenario,
        target: target,
        durationSec: durationSec,
        rewardEmber: 10,
        rewardXp: 20,
        streakEligible: streakEligible,
        accumulate: accumulate,
      );

  CallJudgement run({
    Quest? quest,
    int durationSec = 300,
    CallMediaType mediaType = CallMediaType.video,
    CallQualitySample? quality,
    RateLimitCounters? counters,
    QuestProgress? previousProgress,
    Friend who = friend,
  }) =>
      QuestJudge.evaluate(
        quest: quest ?? makeQuest(),
        friend: who,
        durationSec: durationSec,
        mediaType: mediaType,
        quality: quality ?? CallQualitySample.good,
        counters: counters ?? RateLimitCounters.empty,
        previousProgress: previousProgress,
        now: DateTime(2026, 9, 20, 14),
      );

  group('① 基础有效性', () {
    test('时长为 0 → 失败，且原因说明通话未建立', () {
      final CallJudgement j = run(durationSec: 0);
      expect(j.passed, isFalse);
      expect(j.failReason, contains('never connected'));
      expect(j.steps.first.passed, isFalse);
    });
  });

  group('② 时长门槛（容差 0.9）', () {
    test('5 分钟任务的容差门槛是 270 秒', () {
      expect(makeQuest(durationSec: 300).effectiveDurationSec, 270);
    });

    test('271 秒 ≥ 270 → 通过', () {
      expect(run(durationSec: 271).passed, isTrue);
    });

    test('269 秒 < 270 → 失败，且提示还差几分钟', () {
      final CallJudgement j = run(durationSec: 269);
      expect(j.passed, isFalse);
      expect(j.failReason, contains('more min would have done it'));
    });

    test('累计型任务：窗口内累计达标即通过（3400 + 200 = 3600）', () {
      final CallJudgement j = run(
        quest: makeQuest(
          durationSec: 0,
          period: QuestPeriod.monthly,
          accumulate: const AccumulateRule(
            type: 'total_duration_sec',
            target: 3600,
            window: 'period',
          ),
          streakEligible: false,
        ),
        durationSec: 200,
        mediaType: CallMediaType.voice,
        previousProgress: QuestProgress(
          questId: 'q_test',
          completedCount: 0,
          periodStart: DateTime(2026, 9, 1),
          accumulatedValue: 3400,
        ),
      );
      expect(j.passed, isTrue, reason: '累计 3600 秒应达标');
    });
  });

  group('③ 双方在场（静音比 ≤ 0.3）', () {
    test('双方都静音过半 → 失败', () {
      final CallJudgement j = run(
        quality: const CallQualitySample(
          avgRttMs: 90,
          packetLossPercent: 1,
          cameraOnRatioSelf: 1,
          cameraOnRatioPeer: 1,
          muteRatioSelf: 0.5,
          muteRatioPeer: 0.5,
        ),
      );
      expect(j.passed, isFalse);
      expect(j.bothStayed, isFalse);
    });

    test('恰好 0.3 静音 → 仍在阈值内', () {
      final CallJudgement j = run(
        quality: const CallQualitySample(
          avgRttMs: 90,
          packetLossPercent: 1,
          cameraOnRatioSelf: 1,
          cameraOnRatioPeer: 1,
          muteRatioSelf: 0.3,
          muteRatioPeer: 0.3,
        ),
      );
      expect(j.bothStayed, isTrue);
    });
  });

  group('④ 通话质量（RTT ≤ 500ms，丢包 ≤ 15%）', () {
    test('RTT 720ms + 丢包 22% → 失败', () {
      final CallJudgement j = run(
        quality: const CallQualitySample(
          avgRttMs: 720,
          packetLossPercent: 22,
          cameraOnRatioSelf: 1,
          cameraOnRatioPeer: 1,
          muteRatioSelf: 0,
          muteRatioPeer: 0,
        ),
      );
      expect(j.passed, isFalse);
      expect(j.connectionGreat, isFalse);
    });

    test('RTT 500ms + 丢包 15%（边界值）→ 视为可用', () {
      final CallJudgement j = run(
        quality: const CallQualitySample(
          avgRttMs: 500,
          packetLossPercent: 15,
          cameraOnRatioSelf: 1,
          cameraOnRatioPeer: 1,
          muteRatioSelf: 0,
          muteRatioPeer: 0,
        ),
      );
      expect(j.connectionGreat, isTrue);
    });
  });

  group('⑤ 视频任务需双方摄像头开启 ≥ 50%', () {
    test('摄像头开启率 20% → 失败并提示开摄像头', () {
      final CallJudgement j = run(
        quest: makeQuest(scenario: QuestScenario.standard),
        mediaType: CallMediaType.video,
        quality: const CallQualitySample(
          avgRttMs: 90,
          packetLossPercent: 1,
          cameraOnRatioSelf: 0.2,
          cameraOnRatioPeer: 0.2,
          muteRatioSelf: 0,
          muteRatioPeer: 0,
        ),
      );
      expect(j.passed, isFalse);
      expect(j.failReason.toLowerCase(), contains('camera'));
    });
  });

  group('⑦ 频控预检', () {
    test('同一好友当日第 3 次 → 失败（上限 2 次/日）', () {
      final RateLimitCounters c = RateLimitCounters.empty
          .increment(pairKey: friend.id, countsAsQuest: true)
          .increment(pairKey: friend.id, countsAsQuest: true);
      final CallJudgement j = run(counters: c);
      expect(j.passed, isFalse);
    });

    test('当日已完成 3 个任务 → 失败（用户上限 3 个/日）', () {
      RateLimitCounters c = RateLimitCounters.empty;
      for (int i = 0; i < 3; i++) {
        c = c.increment(pairKey: 'f_other$i', countsAsQuest: true);
      }
      final CallJudgement j = run(counters: c);
      expect(j.passed, isFalse);
    });

    test('同好友当日仅 1 次 → 频控通过', () {
      final RateLimitCounters c = RateLimitCounters.empty
          .increment(pairKey: friend.id, countsAsQuest: true);
      final CallJudgement j = run(counters: c);
      expect(j.passed, isTrue);
    });
  });

  group('正向通过', () {
    test('全部条件满足 → 通过，八步判定逐条留痕', () {
      final CallJudgement j = run(durationSec: 300);
      expect(j.passed, isTrue);
      expect(j.steps.length, greaterThanOrEqualTo(5));
      expect(j.steps.every((s) => s.passed), isTrue,
          reason: '通过时每一步都应标记为通过');
    });

    test('时长标签格式为 "0 min 08 sec"', () {
      expect(run(durationSec: 8).durationLabel, '0 min 08 sec');
    });
  });

  group('奖励公式 base × streak 系数', () {
    test('连击 3 天 → 系数 1.0，10 Ember / 20 XP', () {
      final RewardOutcome r = QuestJudge.computeReward(
        quest: makeQuest(),
        durationSec: 300,
        streakDays: 3,
      );
      expect(r.totalEmber, 10);
      expect(r.totalXp, 20);
      expect(r.hasStreakBonus, isFalse);
    });

    test('连击 7 天 → 系数 1.5，15 Ember / 30 XP', () {
      final RewardOutcome r = QuestJudge.computeReward(
        quest: makeQuest(),
        durationSec: 300,
        streakDays: 7,
      );
      expect(r.totalEmber, 15);
      expect(r.totalXp, 30);
      expect(r.hasStreakBonus, isTrue);
      expect(r.streakBonusLabel, '1.5×');
    });

    test('连击 30 天 → 系数 2.0，20 Ember / 40 XP', () {
      final RewardOutcome r = QuestJudge.computeReward(
        quest: makeQuest(),
        durationSec: 300,
        streakDays: 30,
      );
      expect(r.totalEmber, 20);
      expect(r.totalXp, 40);
      expect(r.streakBonusLabel, '2.0×');
    });

    test('连击系数只在 daily + streakEligible 时生效', () {
      final RewardOutcome weekly = QuestJudge.computeReward(
        quest: makeQuest(period: QuestPeriod.weekly, streakEligible: false),
        durationSec: 300,
        streakDays: 30,
      );
      expect(weekly.streakMultiplier, 1.0,
          reason: '周任务与不可连击任务不吃连击加成');
    });
  });

  group('等级曲线 levelUpXP(n) = 80 * n^1.35', () {
    test('Lv1 → Lv2 需要 80 XP', () {
      expect(LevelSystem.xpForLevel(1), 80);
    });

    test('Lv10 升级所需落在 1700–1900 之间（80 × 10^1.35 ≈ 1795）', () {
      final int v = LevelSystem.xpForLevel(10);
      expect(v, greaterThan(1700));
      expect(v, lessThan(1900));
    });

    test('0 XP → Lv1；达到 Lv2 门槛 → Lv2', () {
      expect(LevelSystem.levelForXp(0), 1);
      expect(LevelSystem.levelForXp(LevelSystem.totalXpAtLevel(2)), 2);
    });

    test('段位边界：10/11、20/21、35/36、50/51', () {
      expect(LevelSystem.tierForLevel(1), 'bronze');
      expect(LevelSystem.tierForLevel(10), 'bronze');
      expect(LevelSystem.tierForLevel(11), 'silver');
      expect(LevelSystem.tierForLevel(20), 'silver');
      expect(LevelSystem.tierForLevel(21), 'gold');
      expect(LevelSystem.tierForLevel(35), 'gold');
      expect(LevelSystem.tierForLevel(36), 'platinum');
      expect(LevelSystem.tierForLevel(50), 'platinum');
      expect(LevelSystem.tierForLevel(51), 'diamond');
    });
  });

  group('Bond 等级门槛（3 / 10 / 50 / 100 次通话）', () {
    test('0–2 次：acquaintance', () {
      expect(BondRules.levelForCalls(0), BondLevel.acquaintance);
      expect(BondRules.levelForCalls(2), BondLevel.acquaintance);
    });

    test('3 次起：friend', () {
      expect(BondRules.levelForCalls(3), BondLevel.friend);
      expect(BondRules.levelForCalls(9), BondLevel.friend);
    });

    test('10 次起：closeFriend', () {
      expect(BondRules.levelForCalls(10), BondLevel.closeFriend);
      expect(BondRules.levelForCalls(49), BondLevel.closeFriend);
    });

    test('50 次起：bestFriend', () {
      expect(BondRules.levelForCalls(50), BondLevel.bestFriend);
      expect(BondRules.levelForCalls(99), BondLevel.bestFriend);
    });

    test('100 次起：soulBond', () {
      expect(BondRules.levelForCalls(100), BondLevel.soulBond);
      expect(BondRules.levelForCalls(500), BondLevel.soulBond);
    });
  });

  group('任务生成器（按日期确定性）', () {
    final List<Quest> pool = <Quest>[
      makeQuest(durationSec: 300),
      makeQuest(
        durationSec: 600,
        scenario: QuestScenario.quick,
        target: QuestTarget.closeFriend,
      ),
      makeQuest(
        questId: 'q_weekly',
        durationSec: 900,
        period: QuestPeriod.weekly,
        streakEligible: false,
      ),
    ];

    test('同一天多次生成结果一致', () {
      final DateTime d = DateTime(2026, 9, 20, 14);
      final List<String> a =
          QuestGenerator.forToday(pool, d, 1).map((q) => q.questId).toList();
      final List<String> b =
          QuestGenerator.forToday(pool, d, 1).map((q) => q.questId).toList();
      expect(a, b);
    });

    test('生成数量不超过池子，且每日至少 1 个主任务', () {
      for (int day = 1; day <= 30; day++) {
        final List<Quest> r =
            QuestGenerator.forToday(pool, DateTime(2026, 9, day, 14), 1);
        expect(r.length, lessThanOrEqualTo(pool.length));
        expect(r.isNotEmpty, isTrue);
      }
    });

    test('周任务不超过 3 个', () {
      final List<Quest> w =
          QuestGenerator.forWeek(pool, DateTime(2026, 9, 20));
      expect(w.length, lessThanOrEqualTo(3));
    });

    test('周期起止时间覆盖当日', () {
      final DateTime d = DateTime(2026, 9, 20, 14);
      final DateTime s = QuestGenerator.periodStart(QuestPeriod.daily, d);
      final DateTime e = QuestGenerator.periodEnd(QuestPeriod.daily, d);
      expect(s.isAfter(d), isFalse);
      expect(e.isBefore(d), isFalse);
    });
  });

  group('用户统计累加', () {
    test('applyReward 同步累加 Ember / XP / 通话数与时长', () {
      final UserStats s = UserStats.empty.applyReward(
        ember: 10,
        xp: 20,
        additionalSeconds: 300,
        distinctFriend: true,
        streakAdvanced: true,
      );
      expect(s.emberBalance, 10);
      expect(s.totalEmberEarned, 10);
      expect(s.totalXp, 20);
      expect(s.totalCalls, 1);
      expect(s.totalDurationSec, 300);
      expect(s.distinctFriendsCalled, 1);
      expect(s.streakDays, 1);
      expect(s.maxStreakDays, 1);
    });

    test('不推进连击时 streakDays 保持不变', () {
      final UserStats s = UserStats.empty.applyReward(
        ember: 5,
        xp: 10,
        additionalSeconds: 100,
        distinctFriend: false,
        streakAdvanced: false,
      );
      expect(s.streakDays, 0);
      expect(s.totalCalls, 1);
    });

    test('重复好友不增加 distinctFriendsCalled', () {
      final UserStats s = UserStats.empty.applyReward(
        ember: 5,
        xp: 10,
        additionalSeconds: 100,
        distinctFriend: false,
        streakAdvanced: false,
      );
      expect(s.distinctFriendsCalled, 0);
    });
  });

  group('频控计数器语义', () {
    test('countsAsQuest=false 时只计 pair 次数，不计用户任务数', () {
      final RateLimitCounters c =
          RateLimitCounters.empty.increment(pairKey: 'f_x', countsAsQuest: false);
      expect(c.pairDaily['f_x'], 1);
      expect(c.userDailyQuests, 0);
    });

    test('countsAsQuest=true 时同时累加 pair 与用户计数', () {
      final RateLimitCounters c =
          RateLimitCounters.empty.increment(pairKey: 'f_x', countsAsQuest: true);
      expect(c.pairDaily['f_x'], 1);
      expect(c.userDailyQuests, 1);
    });
  });
}
