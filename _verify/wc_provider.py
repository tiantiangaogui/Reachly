import io

p = "lib/core/providers/reachly_providers.dart"
s = io.open(p, encoding="utf-8").read()

# 1) 结算后重建 ReachlyData 时必须带上挑战字段，否则打完一通电话挑战卡会消失
old = """      counters: counters,
      callHistory: _store.callHistory,
    ));

    return newly;"""
new = """      counters: counters,
      callHistory: _store.callHistory,
      // 重建时带上：否则结算一结束，首页的挑战卡就"消失"到下次冷启动。
      challenge: current.challenge,
      challengeClaimed: current.challengeClaimed,
    ));

    return newly;"""
assert old in s
s = s.replace(old, new, 1)

# 2) ReachlyData 上的派生进度
if "challengeCompletedCount" not in s:
    s = s.replace(
        """  /// 本周的完成奖励是否已经发过（幂等键在 store）。
  final bool challengeClaimed;""",
        """  /// 本周的完成奖励是否已经发过（幂等键在 store）。
  final bool challengeClaimed;

  /// 本周挑战已完成几个（完成度由 questProgress 派生，不单独落库）。
  int get challengeCompletedCount {
    final WeeklyChallenge? c = challenge;
    if (c == null) return 0;
    return c.questIds
        .where((id) => (questProgress[id]?.completedCount ?? 0) > 0)
        .length;
  }

  bool get challengeComplete {
    final WeeklyChallenge? c = challenge;
    return c != null && challengeCompletedCount >= c.questIds.length;
  }

  /// 3/3 且还没领 —— 首页显示「领取 +80 Ember」。
  bool get challengeReadyToClaim =>
      challengeComplete && !challengeClaimed;""",
        1,
    )

# 3) 领取奖励（幂等）
if "claimChallengeBonus" not in s:
    anchor = "  /// 记录一次未通过判定的通话（不计任务，但留下历史）。"
    method = """  /// 领取本周挑战的完成奖励（§13.5.1）。
  ///
  /// 幂等靠 store 里的 weekKey 集合：重复点击、结算后的重建、换设备登录
  /// 都不会二次发。返回本次是否真的发了。
  Future<bool> claimChallengeBonus() async {
    final ReachlyData current = state.requireValue;
    final WeeklyChallenge? challenge = current.challenge;
    if (challenge == null) return false;
    if (current.challengeClaimed) return false;
    if (!current.challengeComplete) return false;

    final UserStats stats = current.stats.applyReward(
      ember: challenge.bonusEmber,
      xp: challenge.bonusXp,
      additionalSeconds: 0,
      distinctFriend: false,
      streakAdvanced: false,
    );
    await _store.saveStats(stats);
    await _store.markChallengeClaimed(challenge.weekKey);

    state = AsyncData(ReachlyData(
      stats: stats,
      friends: current.friends,
      quests: current.quests,
      achievements: current.achievements,
      progress: current.progress,
      questProgress: current.questProgress,
      unlocked: current.unlocked,
      achievementProgress: current.achievementProgress,
      counters: current.counters,
      callHistory: current.callHistory,
      challenge: challenge,
      challengeClaimed: true,
    ));
    return true;
  }

"""
    assert anchor in s
    s = s.replace(anchor, method + anchor, 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("provider ok")
