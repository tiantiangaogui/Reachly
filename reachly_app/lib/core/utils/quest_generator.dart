import '../models/quest.dart';

/// 任务生成器：按 `generation_rules` 从任务池生成当前周期的任务。
///
/// 权威来源：`config/tasks.json` → generation_rules。
/// 规则：每日 1 主 + 1~2 副（副任务 11 级解锁）；每周 3 个不重复；每月 1 个。
class QuestGenerator {
  const QuestGenerator._();

  static List<Quest> forToday(List<Quest> pool, DateTime date, int level) {
    final List<Quest> daily =
        pool.where((q) => q.period == QuestPeriod.daily).toList();
    if (daily.isEmpty) return [];

    // 主任务：优先挑当前时间窗可执行的任务（morning/night），否则取第一个。
    final int hour = date.hour;
    Quest main = daily.firstWhere(
      (q) => q.timeWindow == null || q.timeWindow!.containsHour(hour),
      orElse: () => daily.first,
    );

    final List<Quest> result = [main];

    // 副任务：11 级解锁，从剩余任务里按稳定顺序取。
    if (level >= QuestRules.sideSlotUnlockLevel) {
      final List<Quest> rest =
          daily.where((q) => q.questId != main.questId).toList();
      final int sideCount = QuestRules.dailySideMin;
      final int dayIndex = _dayIndexOfYear(date);
      for (int i = 0; i < sideCount && rest.isNotEmpty; i++) {
        result.add(rest[(dayIndex + i) % rest.length]);
      }
    }
    return result;
  }

  static List<Quest> forWeek(List<Quest> pool, DateTime date) {
    final List<Quest> weekly =
        pool.where((q) => q.period == QuestPeriod.weekly).toList();
    if (weekly.isEmpty) return [];
    final int weekIndex = _weekIndexOfYear(date);
    final List<Quest> picked = [];
    for (int i = 0; i < QuestRules.weeklyCount && i < weekly.length; i++) {
      picked.add(weekly[(weekIndex + i) % weekly.length]);
    }
    return picked;
  }

  static List<Quest> forMonth(List<Quest> pool, DateTime date) {
    final List<Quest> monthly =
        pool.where((q) => q.period == QuestPeriod.monthly).toList();
    if (monthly.isEmpty) return [];
    return [monthly[date.month % monthly.length]];
  }

  /// 每日候选池（主 + 副），供 QuestBoard 的今日区展示。
  static List<Quest> dailyPool(List<Quest> pool) =>
      pool.where((q) => q.period == QuestPeriod.daily).toList();

  /// 当前周期起始时间（用于 progress 记录的 periodStart）。
  static DateTime periodStart(QuestPeriod period, DateTime now) {
    switch (period) {
      case QuestPeriod.daily:
        return DateTime(now.year, now.month, now.day);
      case QuestPeriod.weekly:
        final DateTime monday =
            now.subtract(Duration(days: now.weekday - DateTime.monday));
        return DateTime(monday.year, monday.month, monday.day);
      case QuestPeriod.monthly:
        return DateTime(now.year, now.month);
    }
  }

  static DateTime periodEnd(QuestPeriod period, DateTime now) {
    switch (period) {
      case QuestPeriod.daily:
        return periodStart(period, now).add(const Duration(days: 1));
      case QuestPeriod.weekly:
        return periodStart(period, now).add(const Duration(days: 7));
      case QuestPeriod.monthly:
        return DateTime(now.year, now.month + 1);
    }
  }

  static int _dayIndexOfYear(DateTime d) =>
      d.difference(DateTime(d.year)).inDays;

  static int _weekIndexOfYear(DateTime d) {
    final DateTime firstMonday = DateTime(d.year, 1, 1);
    return ((d.difference(firstMonday).inDays) / 7).floor();
  }
}
