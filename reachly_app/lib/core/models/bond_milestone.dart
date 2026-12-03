import '../models/friend.dart';

/// 关系里程碑（§13.5.5）。
///
/// ## 为什么每对好友各算一套
///
/// 这是**关系叙事**，不是账号成就：和 Alex 的第 100 通电话，与和 Sam 的第
/// 100 通，是两件不同的值得纪念的事。账号级成就（§5）解决「我」的成长，
/// 里程碑解决「我们」的成长。
///
/// ## 为什么全部从已有计数派生
///
/// `totalCallCount` / `totalTalkSec` / `weekStreak` / `firstCallAt` 在每次
/// 结算时单调更新，里程碑只是它们的纯函数视图。不单独存「进度」，
/// 就不会出现「计数与进度不一致」这种最难查的双写 bug。
enum BondMilestoneId {
  firstCall,
  calls10,
  calls50,
  calls100,
  hours10,
  hours50,
  weeks4,
  weeks12,
  anniversary,
  soulBond,
}

class BondMilestone {
  const BondMilestone({
    required this.id,
    required this.ember,
    required this.requiresCalls,
    required this.requiresTalkSec,
    required this.requiresWeeks,
    required this.requiresDaysSinceFirst,
    required this.requiresBondScore,
  });

  final BondMilestoneId id;
  final int ember;

  /// 达成条件（全部为 0 表示不考察该项）。
  final int requiresCalls;
  final int requiresTalkSec;
  final int requiresWeeks;
  final int requiresDaysSinceFirst;
  final int requiresBondScore;
}

/// 10 张卡的定义（与 §13.5.5 表格一一对应）。
class BondMilestones {
  const BondMilestones._();

  static const List<BondMilestone> all = <BondMilestone>[
    BondMilestone(
      id: BondMilestoneId.firstCall,
      ember: 20,
      requiresCalls: 1,
      requiresTalkSec: 0,
      requiresWeeks: 0,
      requiresDaysSinceFirst: 0,
      requiresBondScore: 0,
    ),
    BondMilestone(
      id: BondMilestoneId.calls10,
      ember: 50,
      requiresCalls: 10,
      requiresTalkSec: 0,
      requiresWeeks: 0,
      requiresDaysSinceFirst: 0,
      requiresBondScore: 0,
    ),
    BondMilestone(
      id: BondMilestoneId.calls50,
      ember: 150,
      requiresCalls: 50,
      requiresTalkSec: 0,
      requiresWeeks: 0,
      requiresDaysSinceFirst: 0,
      requiresBondScore: 0,
    ),
    BondMilestone(
      id: BondMilestoneId.calls100,
      ember: 300,
      requiresCalls: 100,
      requiresTalkSec: 0,
      requiresWeeks: 0,
      requiresDaysSinceFirst: 0,
      requiresBondScore: 0,
    ),
    BondMilestone(
      id: BondMilestoneId.hours10,
      ember: 100,
      requiresCalls: 0,
      requiresTalkSec: 10 * 3600,
      requiresWeeks: 0,
      requiresDaysSinceFirst: 0,
      requiresBondScore: 0,
    ),
    BondMilestone(
      id: BondMilestoneId.hours50,
      ember: 250,
      requiresCalls: 0,
      requiresTalkSec: 50 * 3600,
      requiresWeeks: 0,
      requiresDaysSinceFirst: 0,
      requiresBondScore: 0,
    ),
    BondMilestone(
      id: BondMilestoneId.weeks4,
      ember: 120,
      requiresCalls: 0,
      requiresTalkSec: 0,
      requiresWeeks: 4,
      requiresDaysSinceFirst: 0,
      requiresBondScore: 0,
    ),
    BondMilestone(
      id: BondMilestoneId.weeks12,
      ember: 300,
      requiresCalls: 0,
      requiresTalkSec: 0,
      requiresWeeks: 12,
      requiresDaysSinceFirst: 0,
      requiresBondScore: 0,
    ),
    BondMilestone(
      id: BondMilestoneId.anniversary,
      ember: 365,
      requiresCalls: 0,
      requiresTalkSec: 0,
      requiresWeeks: 0,
      requiresDaysSinceFirst: 365,
      requiresBondScore: 0,
    ),
    BondMilestone(
      id: BondMilestoneId.soulBond,
      ember: 500,
      requiresCalls: 0,
      requiresTalkSec: 0,
      requiresWeeks: 0,
      requiresDaysSinceFirst: 0,
      requiresBondScore: 1000,
    ),
  ];

  /// 某位好友当前**已达成**的里程碑（纯函数，不含发奖）。
  static List<BondMilestone> earned(Friend friend, DateTime now) {
    final int daysSinceFirst = friend.firstCallAt == null
        ? 0
        : now.difference(friend.firstCallAt!).inDays;
    return all.where((BondMilestone m) {
      if (m.requiresCalls > 0 && friend.totalCallCount < m.requiresCalls) {
        return false;
      }
      if (m.requiresTalkSec > 0 && friend.totalTalkSec < m.requiresTalkSec) {
        return false;
      }
      if (m.requiresWeeks > 0 && friend.weekStreak < m.requiresWeeks) {
        return false;
      }
      if (m.requiresDaysSinceFirst > 0 && daysSinceFirst < m.requiresDaysSinceFirst) {
        return false;
      }
      if (m.requiresBondScore > 0 && friend.bondScore < m.requiresBondScore) {
        return false;
      }
      return true;
    }).toList();
  }

  /// 距离下一张卡还差多少（0–1）。已全部达成返回 1。
  static double progressOf(Friend friend, BondMilestone m, DateTime now) {
    int done = 0;
    int total = 0;
    void track(int value, int target) {
      if (target <= 0) return;
      done += value > target ? target : value;
      total += target;
    }

    track(friend.totalCallCount, m.requiresCalls);
    track(friend.totalTalkSec, m.requiresTalkSec);
    track(friend.weekStreak, m.requiresWeeks);
    if (m.requiresDaysSinceFirst > 0 && friend.firstCallAt != null) {
      track(now.difference(friend.firstCallAt!).inDays, m.requiresDaysSinceFirst);
    }
    track(friend.bondScore, m.requiresBondScore);
    if (total == 0) return 1;
    return (done / total).clamp(0, 1);
  }

  static BondMilestone byId(BondMilestoneId id) =>
      all.firstWhere((BondMilestone m) => m.id == id);
}
