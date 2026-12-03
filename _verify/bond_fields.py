import io

# ---------- 1) Friend：新增里程碑所需字段 ----------
p = "lib/core/models/friend.dart"
s = io.open(p, encoding="utf-8").read()

s = s.replace(
    """    this.totalCallCount = 0,
    this.activeSlots = const <String>[],
  });""",
    """    this.totalCallCount = 0,
    this.activeSlots = const <String>[],
    this.totalTalkSec = 0,
    this.firstCallAt,
    this.weekStreak = 0,
    this.lastCallWeekIndex = -1,
  });""",
    1,
)

s = s.replace(
    """  final int totalCallCount;""",
    """  final int totalCallCount;

  /// 与该好友累计通话秒数（只统计通过判定的通话）。
  /// 里程碑「10 小时 / 50 小时」用它，而不是去数最近 200 条历史。
  final int totalTalkSec;

  /// 与 TA 的第一次通话时间。里程碑「一周年」的锚点。
  final DateTime? firstCallAt;

  /// 连续多少周和 TA 通过话（自然周，不要求同一天）。
  final int weekStreak;

  /// 上一次通话所在的周序号（距 1970-01-05 的周数），用于判断是否连周。
  final int lastCallWeekIndex;""",
    1,
)

# advance：累计时长 / 首通 / 连周
s = s.replace(
    """      final int count = f.totalCallCount + 1;
      return f.copyWith(
        totalCallCount: count,
        bondLevel: levelForCalls(count),
        bondScore: f.bondScore + 2,
        lastCallAt: now,
      );""",
    """      final int count = f.totalCallCount + 1;
      // 连周：同一周内多次通话不加；隔一周 +1；断了从 1 重来。
      final int weekIndex = _weekIndex(now);
      final int streak;
      if (f.lastCallWeekIndex == weekIndex) {
        streak = f.weekStreak == 0 ? 1 : f.weekStreak;
      } else if (f.lastCallWeekIndex == weekIndex - 1) {
        streak = f.weekStreak + 1;
      } else {
        streak = 1;
      }
      return f.copyWith(
        totalCallCount: count,
        bondLevel: levelForCalls(count),
        bondScore: f.bondScore + 2,
        lastCallAt: now,
        totalTalkSec: f.totalTalkSec + durationSec,
        firstCallAt: f.firstCallAt ?? now,
        weekStreak: streak,
        lastCallWeekIndex: weekIndex,
      );""",
    1,
)

# 周序号工具
if "_weekIndex(" not in s.split("static List<Friend> advance")[0]:
    s = s.replace(
        "  static BondLevel levelForCalls(int calls) {",
        """  /// 距 1970-01-05（第一个周一）的周数。
  static int _weekIndex(DateTime date) {
    final DateTime day = DateTime(date.year, date.month, date.day);
    final DateTime monday =
        day.subtract(Duration(days: day.weekday - DateTime.monday));
    return monday.difference(DateTime(1970, 1, 5)).inDays ~/ 7;
  }

  static BondLevel levelForCalls(int calls) {""",
        1,
    )

# copyWith
s = s.replace(
    """    int? totalCallCount,""",
    """    int? totalCallCount,
    int? totalTalkSec,
    DateTime? firstCallAt,
    int? weekStreak,
    int? lastCallWeekIndex,""",
    1,
)
s = s.replace(
    """      totalCallCount: totalCallCount ?? this.totalCallCount,""",
    """      totalCallCount: totalCallCount ?? this.totalCallCount,
      totalTalkSec: totalTalkSec ?? this.totalTalkSec,
      firstCallAt: firstCallAt ?? this.firstCallAt,
      weekStreak: weekStreak ?? this.weekStreak,
      lastCallWeekIndex: lastCallWeekIndex ?? this.lastCallWeekIndex,""",
    1,
)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# ---------- 2) store：friend JSON ----------
p = "lib/core/repository/reachly_store.dart"
s = io.open(p, encoding="utf-8").read()
s = s.replace(
    """        'totalCallCount': f.totalCallCount,""",
    """        'totalCallCount': f.totalCallCount,
        'totalTalkSec': f.totalTalkSec,
        'firstCallAt': f.firstCallAt?.millisecondsSinceEpoch,
        'weekStreak': f.weekStreak,
        'lastCallWeekIndex': f.lastCallWeekIndex,""",
    1,
)
s = s.replace(
    """      totalCallCount: total,""",
    """      totalCallCount: total,
      totalTalkSec: (m['totalTalkSec'] as num?)?.toInt() ?? 0,
      firstCallAt: m['firstCallAt'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              (m['firstCallAt'] as num).toInt(),
            ),
      weekStreak: (m['weekStreak'] as num?)?.toInt() ?? 0,
      lastCallWeekIndex: (m['lastCallWeekIndex'] as num?)?.toInt() ?? -1,""",
    1,
)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("fields ok")
