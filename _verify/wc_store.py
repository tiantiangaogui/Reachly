import io

# ---------- 1) store：挑战配置 + 发奖幂等键 ----------
p = "lib/core/repository/reachly_store.dart"
s = io.open(p, encoding="utf-8").read()

if "challengeClaimedWeeks" not in s:
    s = s.replace(
        "  static const String _kAchievementProgress = 'reachly.achievement_progress';",
        """  static const String _kAchievementProgress = 'reachly.achievement_progress';

  /// 已经发过「每周挑战完成奖励」的 weekKey（形如 `2026-W49`）。
  /// 只记键、不记明细：完成度本身由 questProgress 派生，这里只防重复发奖。
  static const String _kChallengeClaimed = 'reachly.challenge_claimed';""",
        1,
    )
    # 读写方法
    s = s.replace(
        "  Future<List<Achievement>> loadAchievementTemplates() async {",
        """  /// 本周挑战配置（`assets/config/weekly_challenges.json`）。
  Future<WeeklyChallengeConfig> loadWeeklyChallengeConfig() async {
    try {
      final String raw =
          await rootBundle.loadString('assets/config/weekly_challenges.json');
      final Map<String, dynamic> json =
          jsonDecode(raw) as Map<String, dynamic>;
      return WeeklyChallengeConfig.fromJson(json);
    } catch (_) {
      // 配置缺失不该让首页挂掉：没有挑战就只是不显示这张卡。
      return WeeklyChallengeConfig.empty;
    }
  }

  /// 已发过完成奖励的周（幂等）。
  Set<String> get challengeClaimedWeeks =>
      (_prefs?.getStringList(_kChallengeClaimed) ?? const <String>[]).toSet();

  Future<void> markChallengeClaimed(String weekKey) async {
    final Set<String> weeks = challengeClaimedWeeks..add(weekKey);
    await _prefs?.setStringList(_kChallengeClaimed, weeks.toList());
  }

  Future<List<Achievement>> loadAchievementTemplates() async {""",
        1,
    )
    if "weekly_challenge.dart" not in s:
        s = s.replace(
            "import '../models/quest.dart';",
            "import '../models/quest.dart';\nimport '../models/weekly_challenge.dart';",
            1,
        )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("store ok")
