/// 好友关系模型。
///
/// 权威来源：`config/data-models.json` → tables.friendships。
library;

import '../../l10n/app_localizations.dart';
import 'active_slots.dart';

enum BondLevel { acquaintance, friend, closeFriend, bestFriend, soulBond }

enum PresenceStatus { online, available, offline }

class Friend {
  const Friend({
    required this.id,
    required this.name,
    required this.bondLevel,
    required this.bondScore,
    required this.status,
    this.avatarUrl = '',
    this.tags = const [],
    this.lastCallAt,
    this.availableHint = '',
    this.isFamily = false,
    this.totalCallCount = 0,
    this.activeSlots = const <String>[],
    this.totalTalkSec = 0,
    this.firstCallAt,
    this.weekStreak = 0,
    this.lastCallWeekIndex = -1,
    this.isGuest = false,
  });

  /// 一个**还不是好友**的人（来自在线目录或一条带名字的链接）。
  ///
  /// 用 [Friend] 承载它，是为了让个人页、聊天页、通话页共用同一条展示与
  /// 呼叫链路 —— 否则「点非好友的头像」就得另写一套页面。
  ///
  /// 但关系字段全是零值，页面必须用 `isGuest`（或「在好友列表里查不到」）
  /// 把 Bond 进度、通话次数、里程碑这些区块藏起来：否则会显示
  /// 「Bond 0 · 0 calls · 从没聊过」，读起来像认识很久却毫无往来。
  factory Friend.guest({
    required String id,
    required String name,
    String avatarUrl = '',
    PresenceStatus status = PresenceStatus.online,
  }) {
    return Friend(
      id: id,
      name: name,
      bondLevel: BondLevel.acquaintance,
      bondScore: 0,
      status: status,
      avatarUrl: avatarUrl,
      isGuest: true,
    );
  }

  /// 这一份资料是否来自「非好友」的临时构造。
  ///
  /// 只有 [Friend.guest] 会把它置为 true —— 好友即使 Bond 为 0 也是好友，
  /// 所以不能拿 Bond 值去反推关系。
  final bool isGuest;

  final String id;
  final String name;
  final BondLevel bondLevel;
  final int bondScore;
  final PresenceStatus status;
  final String avatarUrl;
  final List<String> tags;
  final DateTime? lastCallAt;
  final String availableHint;
  final bool isFamily;

  /// 与该好友**累计完成**的通话次数，只统计通过任务判定的通话。
  ///
  /// ## 为什么必须是独立字段，而不能从通话历史里数（这一条是缺陷修复）
  ///
  /// 曾经等级是这样算的：
  ///
  /// ```dart
  /// newCallCount = current.callCountWith(friend.id) + 1   // 数本地通话历史
  /// bondLevel    = BondRules.levelForCalls(newCallCount)
  /// ```
  ///
  /// 而本地通话历史是 `list.take(30)` —— **只保留最近 30 条**。
  /// 于是 `callCountWith` 最大 30、`newCallCount` 最大 31，
  /// `levelForCalls(31)` 永远到不了 `bestFriend`（50）与 `soulBond`（100）。
  /// **两个等级、连同「Ride or Die」和「Soul Bond」两枚成就，
  /// 都是用户永远拿不到的死内容。**
  ///
  /// 第二个毛病是「数错了对象」：历史列表里**失败的通话也在内**
  /// （`logFailedCall` 走的是同一个写入），所以 9 次接通即挂 + 1 次合格
  /// 就能凑够 10 次升到 Close Friend —— 名义门槛是「10 次通话」，
  /// 实际是「10 条通话记录」。
  ///
  /// 现在这个计数器与「展示用的最近 30 条」**彻底解耦**：
  ///   - 单调递增，没有上限；只有 [ReachlyData.settleCall] 里判定通过
  ///     的那一次才会 +1（失败的路径不碰它）。
  ///   - 随好友一起持久化，云端同步也保留本端这份（见 `syncFriendsFromCloud`）。
  final int totalCallCount;

  /// 与该好友累计通话秒数（只统计通过判定的通话）。
  /// 里程碑「10 小时 / 50 小时」用它，而不是去数最近 200 条历史。
  final int totalTalkSec;

  /// 与 TA 的第一次通话时间。里程碑「一周年」的锚点。
  final DateTime? firstCallAt;

  /// 连续多少周和 TA 通过话（自然周，不要求同一天）。
  final int weekStreak;

  /// 上一次通话所在的周序号（距 1970-01-05 的周数），用于判断是否连周。
  final int lastCallWeekIndex;

  /// 对方声明的活跃档位（来自 `friendships/{pairId}.availability[对方]`）。
  ///
  /// 空表示对方还没设过。见 [ActiveSlots] —— 这一栏存在的全部意义，
  /// 就是让好友列表里那句「Available / Usually …」不再是写死的常量。
  final List<String> activeSlots;

  /// 连结等级名（好友卡片 / 详情页上的那颗小标签）。
  String bondLabelOf(AppL10n l10n) => switch (bondLevel) {
    BondLevel.acquaintance => l10n.bondAcquaintance,
    BondLevel.friend => l10n.bondFriend,
    BondLevel.closeFriend => l10n.bondCloseFriend,
    BondLevel.bestFriend => l10n.bondBestFriend,
    BondLevel.soulBond => l10n.bondSoulBond,
  };

  String statusLabelOf(AppL10n l10n) => switch (status) {
    PresenceStatus.online => l10n.onlineNow,
    PresenceStatus.available => _availableLabel(l10n),
    PresenceStatus.offline => _lastSeenLabel(l10n),
  };

  /// 「现在能不能打」这一行的文案 —— **全部来自真实数据**。
  ///
  /// 三个层次，从上到下依次退化：
  ///   1. 对方声明了活跃档位，且当前时刻落在档位内 → `Available now`
  ///   2. 对方声明了档位但当前不在其中 → `Usually evenings`（他通常什么时候在）
  ///   3. 对方没声明档位 → 退回「上次通话」这个**本端真实观测**的事实
  ///
  /// ## 修复了什么
  ///
  /// 这一行原来是写死的常量：`availableHint` 为空时直接返回
  /// `'Available 7–9pm'`，而 `availableHint` 全项目没有任何写入点。
  /// 于是每个人、任何时候看到的都是同一句话 —— 而且它看起来像真实数据，
  /// 用户会据此判断「现在能不能打」，然后打不通。
  String _availableLabel(AppL10n l10n) {
    // 兜底一句显式声明：给测试与极端场景留一个不依赖档位的覆盖点。
    if (availableHint.isNotEmpty) return availableHint;
    if (activeSlots.isNotEmpty) {
      return ActiveSlots.isNow(activeSlots, DateTime.now())
          ? l10n.statusAvailableNow
          : l10n.statusUsually(ActiveSlots.summaryOf(l10n, activeSlots));
    }
    return _lastSeenLabel(l10n);
  }

  /// 没有档位信息时，退回「上次通话多久之前」—— 这是本端真实记录的事实。
  String _lastSeenLabel(AppL10n l10n) => lastCallAt == null
      ? l10n.statusNoCalls
      : l10n.statusLastSeen(_relativeFrom(l10n, lastCallAt!));

  /// 活跃档位是否覆盖当前时刻（决定状态点的颜色）。
  ///
  /// 与 [_availableLabel] 分开：文案要回答「他通常什么时候在」，
  /// 而颜色只回答「现在在不在」。两者都可能为真/假的不同组合。
  bool isAvailableNow(DateTime now) =>
      activeSlots.isNotEmpty && ActiveSlots.isNow(activeSlots, now);

  bool get isCallable => status != PresenceStatus.offline;

  /// 距离上次通话的天数；无记录返回 null。
  int? daysSinceLastCall(DateTime now) {
    final DateTime? last = lastCallAt;
    if (last == null) return null;
    return now.difference(last).inDays;
  }

  bool get hasCalledBefore => lastCallAt != null;

  static String _relativeFrom(AppL10n l10n, DateTime t) {
    final Duration d = DateTime.now().difference(t);
    if (d.inMinutes < 60) return l10n.timeMinutesAgo(d.inMinutes);
    if (d.inHours < 24) return l10n.timeHoursAgo(d.inHours);
    if (d.inDays < 7) return l10n.timeDaysAgo(d.inDays);
    return l10n.timeWeeksAgo((d.inDays / 7).floor());
  }

  Friend copyWith({
    BondLevel? bondLevel,
    int? bondScore,
    PresenceStatus? status,
    DateTime? lastCallAt,
    String? availableHint,
    int? totalCallCount,
    int? totalTalkSec,
    DateTime? firstCallAt,
    int? weekStreak,
    int? lastCallWeekIndex,
    List<String>? activeSlots,
  }) {
    return Friend(
      id: id,
      name: name,
      bondLevel: bondLevel ?? this.bondLevel,
      bondScore: bondScore ?? this.bondScore,
      status: status ?? this.status,
      avatarUrl: avatarUrl,
      tags: tags,
      lastCallAt: lastCallAt ?? this.lastCallAt,
      availableHint: availableHint ?? this.availableHint,
      isFamily: isFamily,
      totalCallCount: totalCallCount ?? this.totalCallCount,
      totalTalkSec: totalTalkSec ?? this.totalTalkSec,
      firstCallAt: firstCallAt ?? this.firstCallAt,
      weekStreak: weekStreak ?? this.weekStreak,
      lastCallWeekIndex: lastCallWeekIndex ?? this.lastCallWeekIndex,
      activeSlots: activeSlots ?? this.activeSlots,
      isGuest: isGuest,
    );
  }
}

/// Bond 分数 → 等级映射（`config/data-models.json` 的 bond_level 枚举顺序）。
class BondRules {
  const BondRules._();

  /// 各等级所需的**累计通话次数**。与成就 `bond_10` / `bond_50` / `bond_100`
  /// 的 `condition_value` 一致（10/50/100）。
  static const int friendCalls = 3;
  static const int closeFriendCalls = 10;
  static const int bestFriendCalls = 50;
  static const int soulBondCalls = 100;

  /// 一次通话要**计入关系进度**所需的最短时长（秒）。
  ///
  /// ## 为什么必须和「任务判定」分开
  ///
  /// 它们回答的是两个不同的问题：
  ///
  ///   - **任务判定**看的是*任务要求的时长*（5～10 分钟），决定奖励、成就、
  ///     连击、以及这次通话算不算完成了任务；
  ///   - **关系进度**看的是*这通电话真的发生过* —— 接通并聊上一分钟就够了。
  ///
  /// 曾经把两者绑在一起（`totalCallCount` 只在判定通过时 +1），结果是
  /// 一个没人预期的规则：升到 Close Friend 需要 **10 次合格通话**，
  /// 也就是每次 5～10 分钟、合计 1 小时以上的通话量。
  /// 而设计文档写的是「与同一好友累计通话 50/100 **次**」——读起来是次数。
  ///
  /// 实测踩到过：一个用户跟同一好友打了 10 通，等级纹丝不动 ——
  /// 那 10 通里 5 通是对方挂断的（当时本端完全不结算），
  /// 另外 4 通留下记录但时长只有 5～8 秒。
  ///
  /// 60 秒这个下限是为了挡住「拨通就挂」：5 秒的误触不该让关系涨。
  static const int minCountedCallSec = 60;

  /// 推进关系进度：累计次数 +1、按次数重算等级、刷新最近通话时间。
  ///
  /// **纯函数**，方便测试与复用；不满足 [minCountedCallSec] 时原样返回。
  ///
  /// ★ 与判定成败**无关** —— 失败的通话（时长不够、摄像头没开）
  /// 只要够 60 秒，一样推进关系。这正是上面那段注释要修的东西。
  static List<Friend> advance({
    required List<Friend> friends,
    required Friend friend,
    required int durationSec,
    required DateTime now,
  }) {
    if (durationSec < minCountedCallSec) return friends;
    return friends.map((Friend f) {
      if (f.id != friend.id) return f;
      final int count = f.totalCallCount + 1;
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
      );
    }).toList();
  }

  /// 距 1970-01-05（第一个周一）的周数。
  static int _weekIndex(DateTime date) {
    final DateTime day = DateTime(date.year, date.month, date.day);
    final DateTime monday = day.subtract(
      Duration(days: day.weekday - DateTime.monday),
    );
    return monday.difference(DateTime(1970, 1, 5)).inDays ~/ 7;
  }

  static BondLevel levelForCalls(int calls) {
    if (calls >= soulBondCalls) return BondLevel.soulBond;
    if (calls >= bestFriendCalls) return BondLevel.bestFriend;
    if (calls >= closeFriendCalls) return BondLevel.closeFriend;
    if (calls >= friendCalls) return BondLevel.friend;
    return BondLevel.acquaintance;
  }

  /// 该等级对应的**最低**累计通话次数。
  ///
  /// 只用于**迁移**：老数据的好友没有 `totalCallCount` 字段（那时等级是从
  /// 通话历史里数的）。回填时取「已得等级的下限」，保证迁移**只增不减** ——
  /// 已经拿到的 Best Friend / Soul Bond 不会因为换算法就被降回去。
  ///
  /// 宁可给一个偏保守的下限，也不去猜一个更大的数：下限能保证等级不变，
  /// 猜大了会凭空多送几次通话。
  static int minCallsFor(BondLevel level) => switch (level) {
    BondLevel.acquaintance => 0,
    BondLevel.friend => friendCalls,
    BondLevel.closeFriend => closeFriendCalls,
    BondLevel.bestFriend => bestFriendCalls,
    BondLevel.soulBond => soulBondCalls,
  };

  /// 升到下一档还需要几次；已满级返回 0。
  ///
  /// 独立成一个方法，是为了让「好友详情页的进度条」与「等级判定」
  /// 用**同一份门槛**。各自写一遍的话，改一处漏一处就会出现
  /// 「进度条显示还差 49 次，但 49 次之后并不升级」这种自相矛盾的界面。
  static int callsToNextTier(int calls) {
    if (calls < friendCalls) return friendCalls - calls;
    if (calls < closeFriendCalls) return closeFriendCalls - calls;
    if (calls < bestFriendCalls) return bestFriendCalls - calls;
    if (calls < soulBondCalls) return soulBondCalls - calls;
    return 0;
  }

  /// 等级色（与原型 bondColor 一致）。
  static int colorFor(BondLevel level) => switch (level) {
    BondLevel.acquaintance => 0xFF8A827A,
    BondLevel.friend => 0xFF7BA05B,
    BondLevel.closeFriend => 0xFFF5A623,
    BondLevel.bestFriend => 0xFFFF6B6B,
    BondLevel.soulBond => 0xFFA56BFF,
  };
}
