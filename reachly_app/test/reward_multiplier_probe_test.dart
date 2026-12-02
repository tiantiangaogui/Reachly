import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/models/call_record.dart';
import 'package:reachly_app/core/models/quest.dart';
import 'package:reachly_app/core/utils/quest_judge.dart';

/// 连击加成的数值口径（§13.5.2）。
///
/// 这组用例盯的是**展示与实发同源**：任务卡/通话准备页显示的数字，
/// 必须与真正打进余额的数字一致。之前用 round() 时 15×1.5 会显示并发放 23，
/// 而规范要求向下取整（22）—— 属于用户能算出来的错。
RewardOutcome _r(int base, double m, {bool lucky = false}) => RewardOutcome(
      baseEmber: base,
      baseXp: base,
      streakMultiplier: m,
      luckyBonus: lucky,
      questTitle: 'q',
      durationSec: 300,
      isDailyStreakEligible: true,
    );

Quest _quest({
  required String period,
  int ember = 15,
  bool streakEligible = true,
  String id = 'daily_test',
}) =>
    Quest.fromJson(<String, dynamic>{
      'quest_id': id,
      'title_en': 'Test',
      'description_en': 'Test quest',
      'period': period,
      'scenario': 'quick',
      'target': 'any',
      'duration_sec': 300,
      'reward_ember': ember,
      'reward_xp': ember,
      'streak_eligible': streakEligible,
    });

void main() {
  group('[连击加成] 倍数门槛', () {
    test('1-6 天不加成，第 7 天起 ×1.5，第 30 天起 ×2', () {
      expect(QuestRules.multiplierForStreak(0), 1.0);
      expect(QuestRules.multiplierForStreak(6), 1.0);
      expect(QuestRules.multiplierForStreak(7), 1.5);
      expect(QuestRules.multiplierForStreak(29), 1.5);
      expect(QuestRules.multiplierForStreak(30), 2.0);
      expect(QuestRules.multiplierForStreak(365), 2.0);
    });
  });

  group('[连击加成] 取整', () {
    test('先乘后向下取整：15 × 1.5 = 22，不是 23', () {
      expect(_r(15, 1.5).totalEmber, 22);
    });

    test('10 × 1.5 = 15（整除时不受影响）', () {
      expect(_r(10, 1.5).totalEmber, 15);
    });

    test('最小 1：1 × 1.5 不会被取整成 0', () {
      expect(_r(1, 1.5).totalEmber, 1);
    });

    test('×2.0 时直接翻倍', () {
      expect(_r(15, 2.0).totalEmber, 30);
    });

    test('幸运奖励在连击之后再翻倍', () {
      expect(_r(15, 1.5, lucky: true).totalEmber, 44);
    });

    test('XP 用同一套规则', () {
      expect(_r(15, 1.5).totalXp, 22);
    });
  });

  group('[连击加成] 作用范围', () {
    test('daily 任务按连击乘', () {
      final RewardOutcome r =
          QuestJudge.previewReward(_quest(period: 'daily'), 30);
      expect(r.streakMultiplier, 2.0);
      expect(r.totalEmber, 30);
    });

    test('weekly 任务不乘，即使连击 30 天', () {
      final RewardOutcome r =
          QuestJudge.previewReward(_quest(period: 'weekly'), 30);
      expect(r.streakMultiplier, 1.0);
      expect(r.totalEmber, 15);
    });

    test('monthly 任务不乘', () {
      final RewardOutcome r =
          QuestJudge.previewReward(_quest(period: 'monthly'), 30);
      expect(r.streakMultiplier, 1.0);
    });

    test('daily 但标记为不计连击（如补做任务）也不乘', () {
      final RewardOutcome r = QuestJudge.previewReward(
        _quest(period: 'daily', streakEligible: false),
        30,
      );
      expect(r.streakMultiplier, 1.0);
    });
  });

  group('[连击加成] 展示文案', () {
    test('有加成时给出 ×1.5 / ×2.0 标签', () {
      expect(_r(10, 1.5).streakBonusLabel, '1.5×');
      expect(_r(10, 2.0).streakBonusLabel, '2.0×');
      expect(_r(10, 1.0).streakBonusLabel, '1.0×');
      expect(_r(10, 1.0).hasStreakBonus, isFalse);
    });
  });
}
