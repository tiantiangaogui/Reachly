/// 任务（Quest）模型。
///
/// 权威来源：`config/tasks.json` + `config/data-models.json`（quests 表）。
/// 阶段 2 由 Firestore `apps/reachly/quests` 提供，MVP 从 assets 读取同一份 JSON。
library;

import '../../l10n/app_localizations.dart';

enum QuestPeriod { daily, weekly, monthly }

enum QuestScenario { quick, standard, deep, morning, night, weekend, special }

enum QuestTarget { any, closeFriend, newFriend, oldFriend, family }

class TimeWindow {
  const TimeWindow({required this.startHour, required this.endHour});

  final int startHour;
  final int endHour;

  static TimeWindow? fromJson(Object? json) {
    if (json is! Map) return null;
    final int? start = (json['start_hour'] as num?)?.toInt();
    final int? end = (json['end_hour'] as num?)?.toInt();
    if (start == null || end == null) return null;
    return TimeWindow(startHour: start, endHour: end);
  }

  /// 判断某个本地小时是否落在窗口内（支持跨零点窗口）。
  bool containsHour(int hour) {
    if (startHour <= endHour) return hour >= startHour && hour < endHour;
    return hour >= startHour || hour < endHour;
  }
}

class AccumulateRule {
  const AccumulateRule({
    required this.type,
    required this.target,
    required this.window,
  });

  final String type; // total_duration_sec | call_count
  final int target;
  final String window; // period

  static AccumulateRule? fromJson(Object? json) {
    if (json is! Map) return null;
    final int? target = (json['target'] as num?)?.toInt();
    if (target == null) return null;
    return AccumulateRule(
      type: (json['type'] as String?) ?? 'call_count',
      target: target,
      window: (json['window'] as String?) ?? 'period',
    );
  }

  /// 累计型任务的目标单位（用于 UI 文案）。
  bool get isDuration => type == 'total_duration_sec';

  int get displayTarget => isDuration ? target ~/ 60 : target;
}

class Quest {
  const Quest({
    required this.questId,
    required this.title,
    required this.description,
    required this.period,
    required this.scenario,
    required this.target,
    required this.durationSec,
    required this.rewardEmber,
    required this.rewardXp,
    required this.streakEligible,
    this.accumulate,
    this.timeWindow,
    this.weekday,
    this.minLastCalledDays,
    this.enabled = true,
  });

  final String questId;
  final String title;
  final String description;
  final QuestPeriod period;
  final QuestScenario scenario;
  final QuestTarget target;
  final int durationSec;
  final int rewardEmber;
  final int rewardXp;
  final bool streakEligible;
  final AccumulateRule? accumulate;
  final TimeWindow? timeWindow;
  final List<int>? weekday;
  final int? minLastCalledDays;
  final bool enabled;

  bool get isAccumulating => accumulate != null;

  /// 达成所需分钟数（累计型取累计目标，否则取单次时长）。
  int get requiredMinutes => accumulate != null
      ? accumulate!.displayTarget
      : (durationSec / 60).ceil();

  /// 判定用的时长门槛（秒），已考虑 10% 容差。
  ///
  /// ## 为什么要有下限保护
  ///
  /// 如果哪天出现一个 `durationSec` 很短的任务（秒级测试任务、把配置改成
  /// 「1 分钟」再乘 0.9 得 54 秒，乃至 0 秒得 0），判定管道会认为「一秒也
  /// 算达标」。那样 `durationSec > 0` 这条基础有效性就成了唯一的守卫 ——
  /// 挂断瞬间误算出来的 1 秒会被当成一次**有效通话**写进统计与连击。
  ///
  /// 一个任务只要被判定为「完成」，就不该短到连一次真实通话的最小往返
  /// 都不够。因此这里取 `任务门槛` 与 `绝对下限` 的较大值 ——
  /// 正常情况下任务门槛远大于 [QuestRules.minCallDurationSec]，
  /// 这条保护不改变任何现有任务的行为。
  int get effectiveDurationSec {
    final int byQuest = (durationSec * QuestRules.durationTolerance).round();
    return byQuest < QuestRules.minCallDurationSec
        ? QuestRules.minCallDurationSec
        : byQuest;
  }

  /// 副标题，对齐原型文案（如 "5 min · Any friend"）。
  String get subtitle {
    if (accumulate != null) {
      return accumulate!.isDuration
          ? '${accumulate!.displayTarget} min of calls this month'
          : '${accumulate!.target} calls this month';
    }
    final String minutes = '${(durationSec / 60).ceil()} min';
    return '$minutes · $targetLabel';
  }

  /// 本地化副标题（"5 分鐘 · 任何好友" / "這個月完成 n 通電話"）。
  ///
  /// 模型拿不到 BuildContext，语言只能由调用方传进来。
  String subtitleOf(AppL10n l10n) {
    if (accumulate != null) {
      return accumulate!.isDuration
          ? l10n.quest_month_duration(accumulate!.displayTarget)
          : l10n.quest_month_count(accumulate!.target);
    }
    final int minutes = (durationSec / 60).ceil();
    return '$minutes ${l10n.questMinUnit} · ${targetLabelOf(l10n)}';
  }

  String targetLabelOf(AppL10n l10n) => switch (target) {
        QuestTarget.any => l10n.questTargetAny,
        QuestTarget.closeFriend => l10n.questTargetClose,
        QuestTarget.newFriend => l10n.questTargetNew,
        QuestTarget.oldFriend => l10n.questTargetOld,
        QuestTarget.family => l10n.questTargetFamily,
      };

  String get targetLabel => switch (target) {
        QuestTarget.any => 'Any friend',
        QuestTarget.closeFriend => 'close friend',
        QuestTarget.newFriend => 'new friend',
        QuestTarget.oldFriend => 'friend 7+ days',
        QuestTarget.family => 'family',
      };

  static Quest fromJson(Map<String, dynamic> json) {
    return Quest(
      questId: json['quest_id'] as String,
      title: (json['title_en'] as String?) ?? '',
      description: (json['description_en'] as String?) ?? '',
      period: _periodFrom(json['period'] as String?),
      scenario: _scenarioFrom(json['scenario'] as String?),
      target: _targetFrom(json['target'] as String?),
      durationSec: (json['duration_sec'] as num?)?.toInt() ?? 0,
      rewardEmber: (json['reward_ember'] as num?)?.toInt() ?? 0,
      rewardXp: (json['reward_xp'] as num?)?.toInt() ?? 0,
      streakEligible: (json['streak_eligible'] as bool?) ?? false,
      accumulate: AccumulateRule.fromJson(json['accumulate']),
      timeWindow: TimeWindow.fromJson(json['time_window']),
      weekday: (json['weekday'] as List?)?.map((e) => (e as num).toInt()).toList(),
      minLastCalledDays: (json['min_last_called_days'] as num?)?.toInt(),
      enabled: (json['enabled'] as bool?) ?? true,
    );
  }

  static QuestPeriod _periodFrom(String? v) => switch (v) {
        'weekly' => QuestPeriod.weekly,
        'monthly' => QuestPeriod.monthly,
        _ => QuestPeriod.daily,
      };

  static QuestScenario _scenarioFrom(String? v) => switch (v) {
        'quick' => QuestScenario.quick,
        'deep' => QuestScenario.deep,
        'morning' => QuestScenario.morning,
        'night' => QuestScenario.night,
        'weekend' => QuestScenario.weekend,
        'special' => QuestScenario.special,
        _ => QuestScenario.standard,
      };

  static QuestTarget _targetFrom(String? v) => switch (v) {
        'close_friend' => QuestTarget.closeFriend,
        'new_friend' => QuestTarget.newFriend,
        'old_friend' => QuestTarget.oldFriend,
        'family' => QuestTarget.family,
        _ => QuestTarget.any,
      };
}

/// 任务系统数值常量（权威来源 `config/tasks.json`）。
class QuestRules {
  const QuestRules._();

  static const double durationTolerance = 0.9;

  /// 一次通话被算作「有效」的绝对时长下限（秒）。
  ///
  /// 独立于 [durationTolerance]：容差是「任务门槛的百分比」，而这条是
  /// 「不管什么任务，低于这个秒数都不算」的兜底。见
  /// `Quest.effectiveDurationSec` 的注释。
  ///
  /// 10 秒的依据：真实通话里，拨通 → 双方各自入会 → 首帧视频到达，
  /// 正常也要 2~5 秒；10 秒是「确实说上话了」的下界。
  static const int minCallDurationSec = 10;

  static const int samePairDailyLimit = 2;
  static const int samePairWeeklyLimit = 5;
  static const int userDailyTaskLimit = 3;
  static const int userWeeklyTaskLimit = 10;
  static const double qualityRttMsMax = 500;
  static const double qualityPacketLossMax = 15;
  static const double muteRatioMax = 0.3;
  static const double cameraOnRatioMin = 0.5;

  static const int dailyMainCount = 1;
  static const int dailySideMin = 1;
  static const int dailySideMax = 2;
  static const int sideSlotUnlockLevel = 11;
  static const int weeklyCount = 3;

  static const Map<String, double> streakMultiplier = {
    'gte_7': 1.5,
    'gte_30': 2.0,
  };

  /// 连击加成（仅 daily 且 streak_eligible 任务生效）。
  static double multiplierForStreak(int streak) {
    if (streak >= 30) return streakMultiplier['gte_30']!;
    if (streak >= 7) return streakMultiplier['gte_7']!;
    return 1.0;
  }
}

/// 任务生成规则的运行时配置（`generation_rules`）。
class QuestGenerationRules {
  const QuestGenerationRules({
    required this.sideSlotUnlockLevel,
    required this.weeklyRerollPerWeek,
  });

  final int sideSlotUnlockLevel;
  final int weeklyRerollPerWeek;

  static const QuestGenerationRules defaults = QuestGenerationRules(
    sideSlotUnlockLevel: QuestRules.sideSlotUnlockLevel,
    weeklyRerollPerWeek: 1,
  );
}


/// 任务标题 / 说明按 id 映射到本地化文案（缺映射时回落配置里的英文）。
String questTitleOf(AppL10n l10n, String id, String fallback) => switch (id) {
      'daily_hello' => l10n.quest_daily_hello_title,
      'daily_chat' => l10n.quest_daily_chat_title,
      'morning_sunrise' => l10n.quest_morning_sunrise_title,
      'night_wind_down' => l10n.quest_night_wind_down_title,
      'weekly_reconnect' => l10n.quest_weekly_reconnect_title,
      'weekly_icebreaker' => l10n.quest_weekly_icebreaker_title,
      'weekly_weekend' => l10n.quest_weekly_weekend_title,
      'weekly_family' => l10n.quest_weekly_family_title,
      'monthly_bond' => l10n.quest_monthly_bond_title,
      'monthly_network' => l10n.quest_monthly_network_title,
      _ => fallback,
    };

String questDescOf(AppL10n l10n, String id, String fallback) => switch (id) {
      'daily_hello' => l10n.quest_daily_hello_desc,
      'daily_chat' => l10n.quest_daily_chat_desc,
      'morning_sunrise' => l10n.quest_morning_sunrise_desc,
      'night_wind_down' => l10n.quest_night_wind_down_desc,
      'weekly_reconnect' => l10n.quest_weekly_reconnect_desc,
      'weekly_icebreaker' => l10n.quest_weekly_icebreaker_desc,
      'weekly_weekend' => l10n.quest_weekly_weekend_desc,
      'weekly_family' => l10n.quest_weekly_family_desc,
      'monthly_bond' => l10n.quest_monthly_bond_desc,
      'monthly_network' => l10n.quest_monthly_network_desc,
      _ => fallback,
    };
