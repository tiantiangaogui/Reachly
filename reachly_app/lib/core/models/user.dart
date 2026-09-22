/// 用户档案与统计模型。
///
/// 权威来源：`config/data-models.json` → tables.users / user_stats。
class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    this.email = '',
    this.inviteCode = '',
    this.avatarUrl = '',
    this.timezone = 'America/Los_Angeles',
    this.ageGroup = 'adult',
    this.provider = 'apple',
  });

  final String id;
  final String displayName;
  final String email;

  /// 头像的 https 地址（Cloudinary）。
  ///
  /// 空串表示「没设过头像」，界面回退到占位人像。**不要**在这里塞
  /// 任何兜底网图 —— 那会让「没设过」和「设过但加载失败」不可区分。
  ///
  /// 这份是**权威副本**，只存在 `users/{uid}` 里（仅本人可读）。
  /// 好友侧看到的那份是冗余的，走 `friendships/{pairId}`，
  /// 见 `AccountService`。
  final String avatarUrl;

  /// 我的邀请码（云端分配，6 位，排除易混字符）。
  ///
  /// 别人用这个码可以在**不知道我 uid、邮箱、手机号**的前提下加我为好友 ——
  /// 兑换走 `apps/reachly/invite_codes/{code}` 这个只映射 code → uid 的索引。
  final String inviteCode;

  final String timezone;
  final String ageGroup;
  final String provider;

  UserProfile copyWith({
    String? displayName,
    String? ageGroup,
    String? email,
    String? inviteCode,
    String? avatarUrl,
  }) {
    return UserProfile(
      id: id,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      inviteCode: inviteCode ?? this.inviteCode,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      timezone: timezone,
      ageGroup: ageGroup ?? this.ageGroup,
      provider: provider,
    );
  }
}

class UserStats {
  const UserStats({
    required this.streakDays,
    required this.maxStreakDays,
    required this.totalCalls,
    required this.totalDurationSec,
    required this.distinctFriendsCalled,
    required this.emberBalance,
    required this.totalEmberEarned,
    required this.totalXp,
  });

  final int streakDays;
  final int maxStreakDays;
  final int totalCalls;
  final int totalDurationSec;
  final int distinctFriendsCalled;
  final int emberBalance;
  final int totalEmberEarned;
  final int totalXp;

  static const UserStats empty = UserStats(
    streakDays: 0,
    maxStreakDays: 0,
    totalCalls: 0,
    totalDurationSec: 0,
    distinctFriendsCalled: 0,
    emberBalance: 0,
    totalEmberEarned: 0,
    totalXp: 0,
  );

  UserStats applyReward({
    required int ember,
    required int xp,
    required int additionalSeconds,
    required bool distinctFriend,
    required bool streakAdvanced,
  }) {
    final int newStreak = streakAdvanced ? streakDays + 1 : streakDays;
    return UserStats(
      streakDays: newStreak,
      maxStreakDays: newStreak > maxStreakDays ? newStreak : maxStreakDays,
      totalCalls: totalCalls + 1,
      totalDurationSec: totalDurationSec + additionalSeconds,
      distinctFriendsCalled:
          distinctFriendsCalled + (distinctFriend ? 1 : 0),
      emberBalance: emberBalance + ember,
      totalEmberEarned: totalEmberEarned + ember,
      totalXp: totalXp + xp,
    );
  }

  int get totalHours => totalDurationSec ~/ 3600;

  UserStats copyWith({
    int? streakDays,
    int? totalCalls,
    int? totalDurationSec,
    int? distinctFriendsCalled,
    int? emberBalance,
  }) {
    return UserStats(
      streakDays: streakDays ?? this.streakDays,
      maxStreakDays: maxStreakDays,
      totalCalls: totalCalls ?? this.totalCalls,
      totalDurationSec: totalDurationSec ?? this.totalDurationSec,
      distinctFriendsCalled: distinctFriendsCalled ?? this.distinctFriendsCalled,
      emberBalance: emberBalance ?? this.emberBalance,
      totalEmberEarned: totalEmberEarned,
      totalXp: totalXp,
    );
  }
}

/// 某任务的周期进度。
class QuestProgress {
  const QuestProgress({
    required this.questId,
    required this.completedCount,
    required this.periodStart,
    this.accumulatedValue = 0,
  });

  final String questId;
  final int completedCount;
  final DateTime periodStart;

  /// 累计型任务的累计值（秒数或次数）。
  final int accumulatedValue;

  bool get isCompleted => completedCount > 0;

  static QuestProgress get empty => QuestProgress(
        questId: '',
        completedCount: 0,
        periodStart: null_,
      );

  static final DateTime null_ = DateTime.fromMillisecondsSinceEpoch(0);
}

/// 频控计数器（`counters` 集合的本地镜像）。
class RateLimitCounters {
  const RateLimitCounters({
    required this.pairDaily,
    required this.pairWeekly,
    required this.userDailyQuests,
    required this.userWeeklyQuests,
  });

  /// pairId → 当日计次。
  final Map<String, int> pairDaily;
  final Map<String, int> pairWeekly;
  final int userDailyQuests;
  final int userWeeklyQuests;

  static const RateLimitCounters empty = RateLimitCounters(
    pairDaily: {},
    pairWeekly: {},
    userDailyQuests: 0,
    userWeeklyQuests: 0,
  );

  RateLimitCounters increment({
    required String pairKey,
    required bool countsAsQuest,
  }) {
    final Map<String, int> nextDaily = Map<String, int>.from(pairDaily);
    final Map<String, int> nextWeekly = Map<String, int>.from(pairWeekly);
    nextDaily[pairKey] = (nextDaily[pairKey] ?? 0) + 1;
    nextWeekly[pairKey] = (nextWeekly[pairKey] ?? 0) + 1;
    return RateLimitCounters(
      pairDaily: nextDaily,
      pairWeekly: nextWeekly,
      userDailyQuests: userDailyQuests + (countsAsQuest ? 1 : 0),
      userWeeklyQuests: userWeeklyQuests + (countsAsQuest ? 1 : 0),
    );
  }
}
