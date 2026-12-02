import io

# ---------- ReachlyData：带上本周挑战与「是否已发奖」 ----------
p = "lib/core/providers/reachly_providers.dart"
s = io.open(p, encoding="utf-8").read()

if "challengeClaimed" not in s:
    s = s.replace(
        """    required this.counters,
    required this.callHistory,
  });""",
        """    required this.counters,
    required this.callHistory,
    this.challenge,
    this.challengeClaimed = false,
  });""",
        1,
    )
    s = s.replace(
        "  final List<CallHistoryEntry> callHistory;",
        """  final List<CallHistoryEntry> callHistory;

  /// 本周挑战（配置缺失时为 null，首页不显示这张卡）。
  final WeeklyChallenge? challenge;

  /// 本周的完成奖励是否已经发过（幂等键在 store）。
  final bool challengeClaimed;""",
        1,
    )

    # build()：加载配置并计算本周挑战
    s = s.replace(
        """    final List<Achievement> achievements = await _store.loadAchievementTemplates();
    return ReachlyData(""",
        """    final List<Achievement> achievements = await _store.loadAchievementTemplates();
    final WeeklyChallengeConfig challengeConfig =
        await _store.loadWeeklyChallengeConfig();
    final WeeklyChallenge? challenge = challengeConfig.forDate(DateTime.now());
    return ReachlyData(""",
        1,
    )
    s = s.replace(
        """      counters: _store.rateLimits,
      callHistory: _store.callHistory,
    );
  }""",
        """      counters: _store.rateLimits,
      callHistory: _store.callHistory,
      challenge: challenge,
      challengeClaimed: challenge != null &&
          _store.challengeClaimedWeeks.contains(challenge.weekKey),
    );
  }""",
        1,
    )

    # 导入
    if "weekly_challenge.dart" not in s:
        s = s.replace(
            "import '../models/user.dart';",
            "import '../models/user.dart';\nimport '../models/weekly_challenge.dart';",
            1,
        )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("data ok")
