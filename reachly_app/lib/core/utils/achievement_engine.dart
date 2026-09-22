import '../models/achievement.dart';
import '../models/call_record.dart';
import '../models/friend.dart';
import '../models/user.dart';

/// 成就进度评估器。
///
/// 依据 `config/achievements.json` 的 condition_type / condition_value，
/// 把通话结算后的最新统计映射为每个成就的进度值，并给出新解锁列表。
class AchievementEngine {
  const AchievementEngine._();

  /// 计算全部成就的最新进度。
  ///
  /// [progress] 既有进度（用于取最大值，保证单调不回退）。
  static Map<String, int> evaluateProgress({
    required List<Achievement> achievements,
    required UserStats stats,
    required Map<String, int> progress,
    required CallJudgement? lastCall,
    required Friend? lastFriend,
    required int friendCallCount,
    required DateTime now,
  }) {
    final Map<String, int> next = Map<String, int>.from(progress);
    for (final Achievement a in achievements) {
      final int value = _valueFor(
        a,
        stats: stats,
        lastCall: lastCall,
        lastFriend: lastFriend,
        friendCallCount: friendCallCount,
        now: now,
      );
      final int existing = next[a.code] ?? 0;
      next[a.code] = value > existing ? value : existing;
    }
    return next;
  }

  /// 依据最新进度返回「本次新解锁」的成就列表。
  static List<Achievement> newlyUnlocked({
    required List<Achievement> achievements,
    required Map<String, int> progress,
    required Set<String> alreadyUnlocked,
    required UserStats stats,
    required DateTime now,
  }) {
    final List<Achievement> result = [];
    for (final Achievement a in achievements) {
      if (alreadyUnlocked.contains(a.code)) continue;
      if (_isUnlocked(a, progress: progress, stats: stats, now: now)) {
        result.add(a);
      }
    }
    return result;
  }

  static bool _isUnlocked(
    Achievement a, {
    required Map<String, int> progress,
    required UserStats stats,
    required DateTime now,
  }) {
    switch (a.conditionType) {
      case AchievementCondition.firstCall:
        return stats.totalCalls >= 1;
      case AchievementCondition.calendar:
        // 隐藏成就：7 个连续周六与同一好友通话（MVP 无跨周历史，不作假解锁）。
        final Map<String, dynamic> cfg =
            a.conditionValue is Map ? (a.conditionValue as Map<String, dynamic>) : const {};
        final String pattern = cfg['pattern'] as String? ?? '';
        if (pattern != 'saturday_7weeks') return false;
        return (progress[a.code] ?? 0) >= 7;
      case AchievementCondition.timeBased:
        return (progress[a.code] ?? 0) >= 1;
      default:
        final int? goal = a.numericGoal;
        if (goal == null) return false;
        return (progress[a.code] ?? 0) >= goal;
    }
  }

  static int _valueFor(
    Achievement a, {
    required UserStats stats,
    required CallJudgement? lastCall,
    required Friend? lastFriend,
    required int friendCallCount,
    required DateTime now,
  }) {
    switch (a.conditionType) {
      case AchievementCondition.firstCall:
        return stats.totalCalls >= 1 ? 1 : 0;
      case AchievementCondition.streak:
        return stats.streakDays;
      case AchievementCondition.totalDurationSec:
        return stats.totalDurationSec;
      case AchievementCondition.callCount:
        return stats.totalCalls;
      case AchievementCondition.bondCalls:
        return friendCallCount;
      case AchievementCondition.connector:
        return stats.distinctFriendsCalled;
      case AchievementCondition.timeBased:
        return _timeBasedValue(a, lastCall, now);
      case AchievementCondition.calendar:
        return _calendarValue(a, lastCall, now);
    }
  }

  static int _timeBasedValue(
    Achievement a,
    CallJudgement? lastCall,
    DateTime now,
  ) {
    if (lastCall == null || !lastCall.passed) return 0;
    final Object v = a.conditionValue;
    if (v is! Map) return 0;
    final String type = v['type'] as String? ?? '';
    final int hour = now.hour;
    if (type == 'early_bird') {
      final int before = (v['before_hour'] as num?)?.toInt() ?? 7;
      return hour < before ? 1 : 0;
    }
    if (type == 'night_owl') {
      final int after = (v['after_hour'] as num?)?.toInt() ?? 23;
      return hour >= after ? 1 : 0;
    }
    return 0;
  }

  static int _calendarValue(
    Achievement a,
    CallJudgement? lastCall,
    DateTime now,
  ) {
    if (lastCall == null || !lastCall.passed) return 0;
    if (now.weekday != DateTime.saturday) return 0;
    return 1;
  }
}
