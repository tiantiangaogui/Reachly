/// 每周挑战（§13.5.1）。
///
/// ## 为什么主题只决定「用哪 3 个周任务」，而不新建任务
///
/// 周任务本来就由 `weekIndex` 确定性生成 3 个。挑战赛要的是「同一批任务被
/// 讲成一个故事，全清多给一份奖励」，不是再加一套任务——否则一周任务量翻倍，
/// 与 §4.3 的防疲劳设计冲突。
///
/// ## 幂等
///
/// 完成度直接由 `questProgress` 派生（不落库），只有「bonus 是否已发」需要
/// 单独记一个 weekKey 集合。这样重复结算、换设备登录都不会二次发奖。
class WeeklyChallenge {
  const WeeklyChallenge({
    required this.themeId,
    required this.questIds,
    required this.bonusEmber,
    required this.bonusXp,
    required this.weekKey,
    required this.endsAt,
  });

  final String themeId;
  final List<String> questIds;
  final int bonusEmber;
  final int bonusXp;

  /// 形如 `2026-W49`，用于发奖幂等与云端存档路径。
  final String weekKey;

  /// 本周日 23:59:59（本地时区），用于「剩余天数」展示。
  final DateTime endsAt;

  bool containsQuest(String questId) => questIds.contains(questId);

  /// ISO 周键。周属于哪一年由**周四**决定（2027-01-01 是周五，属于 2026-W53）。
  static String weekKeyOf(DateTime date) {
    final DateTime day = DateTime(date.year, date.month, date.day);
    final DateTime thursday = day.add(Duration(days: 4 - day.weekday));
    final int ordinal =
        thursday.difference(DateTime(thursday.year, 1, 1)).inDays + 1;
    final int week = ((ordinal - 1) ~/ 7) + 1;
    return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
  }

  /// 本周日 23:59:59。
  static DateTime endOfWeek(DateTime date) {
    final DateTime monday = DateTime(date.year, date.month, date.day)
        .subtract(Duration(days: date.weekday - DateTime.monday));
    return monday
        .add(const Duration(days: 7))
        .subtract(const Duration(seconds: 1));
  }

  /// 距 1970-01-05（第一个周一）的周数。
  ///
  /// 用这个而不是「一年中的第几周」：后者跨年会跳变，导致主题重复或跳过。
  static int weekIndexSinceEpoch(DateTime date) {
    final DateTime day = DateTime(date.year, date.month, date.day);
    final DateTime monday =
        day.subtract(Duration(days: day.weekday - DateTime.monday));
    final DateTime anchor = DateTime(1970, 1, 5);
    return monday.difference(anchor).inDays ~/ 7;
  }
}

/// 一个挑战主题：3 个周任务的组合。
class WeeklyChallengeTheme {
  const WeeklyChallengeTheme({required this.themeId, required this.questIds});

  final String themeId;
  final List<String> questIds;

  /// 缺字段的主题直接丢弃——宁可不显示挑战，也不要显示半截任务。
  static WeeklyChallengeTheme? fromJson(Map<String, dynamic> json) {
    final String? id = json['theme_id'] as String?;
    final List<String> ids =
        ((json['quest_ids'] as List?) ?? const []).map((e) => e.toString()).toList();
    if (id == null || id.isEmpty || ids.length != 3) return null;
    return WeeklyChallengeTheme(themeId: id, questIds: ids);
  }
}

/// 挑战配置（`assets/config/weekly_challenges.json`）。
class WeeklyChallengeConfig {
  const WeeklyChallengeConfig({
    required this.bonusEmber,
    required this.bonusXp,
    required this.themes,
  });

  final int bonusEmber;
  final int bonusXp;
  final List<WeeklyChallengeTheme> themes;

  static const WeeklyChallengeConfig empty = WeeklyChallengeConfig(
    bonusEmber: 0,
    bonusXp: 0,
    themes: <WeeklyChallengeTheme>[],
  );

  bool get isEnabled => themes.isNotEmpty;

  /// 本周挑战：按周序轮换主题。
  WeeklyChallenge? forDate(DateTime now) {
    if (themes.isEmpty) return null;
    final int idx = WeeklyChallenge.weekIndexSinceEpoch(now) % themes.length;
    final WeeklyChallengeTheme theme = themes[idx];
    return WeeklyChallenge(
      themeId: theme.themeId,
      questIds: theme.questIds,
      bonusEmber: bonusEmber,
      bonusXp: bonusXp,
      weekKey: WeeklyChallenge.weekKeyOf(now),
      endsAt: WeeklyChallenge.endOfWeek(now),
    );
  }

  static WeeklyChallengeConfig fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> bonus =
        (json['bonus'] as Map?)?.cast<String, dynamic>() ?? const {};
    final List<WeeklyChallengeTheme> themes = ((json['themes'] as List?) ?? const [])
        .map((e) => WeeklyChallengeTheme.fromJson((e as Map).cast<String, dynamic>()))
        .whereType<WeeklyChallengeTheme>()
        .toList();
    return WeeklyChallengeConfig(
      bonusEmber: (bonus['ember'] as num?)?.toInt() ?? 80,
      bonusXp: (bonus['xp'] as num?)?.toInt() ?? 120,
      themes: themes,
    );
  }
}
