import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../legal/legal_documents.dart';
import '../models/achievement.dart';
import '../models/active_slots.dart';
import '../models/appointment.dart';
import '../models/bond_milestone.dart';
import '../services/notification_service.dart' as notif;
import '../models/call_record.dart';
import '../models/friend.dart';
import '../models/online_user.dart';
import '../models/quest.dart';
import '../models/report_entry.dart';
import '../models/talk_next_note.dart';
import '../models/shop_item.dart';
import '../models/user.dart';
import '../models/weekly_challenge.dart';
import '../repository/reachly_store.dart';
import '../services/account_service.dart';
import '../services/apple_auth.dart';
import '../services/call_signaling_service.dart';
import '../services/cloudinary_service.dart';
import '../services/rtc_factory.dart';
import '../services/rtc_service.dart';
import '../utils/achievement_engine.dart';
import '../utils/friend_sync_rules.dart';
import '../utils/public_id.dart';
import '../utils/quest_generator.dart';
import '../utils/quest_judge.dart';

/// 会话状态（启动加载 / 登录 / 年龄门 / 权限）。
class SessionState {
  const SessionState({
    required this.ready,
    required this.signedIn,
    required this.ageVerified,
    required this.permissionsGranted,
    required this.displayName,
    this.userId = '',
    this.inviteCode = '',
    this.avatarUrl = '',
    this.notifyEnabled = true,
    this.doNotDisturb = true,
    this.discoverable = true,
    this.localeCode = '',
    this.showCallDiagnostics = false,
    this.activeSlots = const <String>[],
    this.termsVersion = '',
    this.termsAcceptedAtMs = 0,
    this.reports = const <ReportEntry>[],
    this.gender = '',
    this.publicId = '',
  });

  final bool ready;
  final bool signedIn;
  final bool ageVerified;
  final bool permissionsGranted;
  final String displayName;

  /// Firebase Auth uid。RTC 用它派生稳定的频道内 uid。
  final String userId;

  /// 我的邀请码（云端分配，登录后写入）。空串表示尚未取到。
  final String inviteCode;

  /// 性别：`female` / `male`，空串表示还没选过。
  final String gender;

  /// 对外展示的用户 ID（`L1234567` / `M1234567`），生成后不可修改。
  ///
  /// 与 Firebase uid 是两回事：uid 是内部主键（不可展示、会暴露账号量），
  /// 这个是给用户互相报的号码。前缀由性别决定，后 7 位为随机数字。
  final String publicId;

  /// 我的头像地址（Cloudinary）。空串表示没设过 —— 界面走占位人像。
  ///
  /// 与 [inviteCode] 一样：本地留一份缓存只为冷启动立刻能画，
  /// 权威副本在 `users/{uid}`。
  final String avatarUrl;

  /// 每日提醒总开关（本地调度，不经服务端）。
  final bool notifyEnabled;

  /// 免打扰：23:00–07:00 静默。
  final bool doNotDisturb;

  /// 是否允许自己出现在 Friends ▸ Online 列表里（默认开，可在设置里关）。
  final bool discoverable;

  /// 界面语言标签（空串 = 跟随系统），如 `zh_Hant` / `es_419`。
  final String localeCode;

  /// 通话页左下角那块文字诊断面板是否显示。**默认关**。
  ///
  /// 它是排障工具（本端/远端 uid、频道名、连接状态、错误），对普通用户是
  /// 噪音而且盖住画面。改成设置项而不是直接删：排查「看不见对方」时一直在用它。
  final bool showCallDiagnostics;

  /// 我声明的活跃档位（见 [ActiveSlots]）。空＝不公开。
  ///
  /// 这份是**我自己的**；好友列表里显示的是**对方的**，来自
  /// `Friend.activeSlots`（走 `friendships` 文档的冗余副本）。
  final List<String> activeSlots;

  /// 用户已接受的法律文本版本号（空串＝从未同意过）。
  ///
  /// 存版本号而不是 bool —— 见 `ReachlyStore.termsVersion` 的注释。
  final String termsVersion;

  /// 接受时间（epoch 毫秒，0＝无记录）。用于在隐私页回显给用户。
  final int termsAcceptedAtMs;

  /// 是否已接受**当前生效**的条款。
  ///
  /// ⚠️ **它不决定勾选框的初始状态。** 登录页的勾选框每次进入都从未勾选开始
  /// —— 预勾选（pre-ticked）在 GDPR 下不构成有效同意，也正好违背
  /// 「让用户勾选后才能登录」这件事本身。
  /// 这个 getter 的用途是**回显**：隐私页告诉用户「你接受的是哪一版、什么时候」，
  /// 以及为将来条款升版后的「重新取得同意」留出判据。
  bool get termsAccepted => termsVersion == kLegalVersion;

  /// 举报记录（含「同时屏蔽」的条目）。见 [ReportEntry]。
  final List<ReportEntry> reports;

  /// 屏蔽名单 —— [reports] 里勾了屏蔽的那些。
  ///
  /// 屏蔽列表页只认这个，举报页写的是同一份数据：两处读同一个来源，
  /// 就不会出现「举报了但名单里没有」。
  List<ReportEntry> get blockedAccounts =>
      reports.where((ReportEntry e) => e.blocked).toList();

  /// 某个 uid 是否被我屏蔽。来电拦截用（[CallOverlay]）。
  ///
  /// 空 uid 一律返回 false：信令里 uid 缺失时不能把来电当成屏蔽对象拒掉，
  /// 那会把一通正常电话静默掐断。
  bool isBlocked(String uid) =>
      uid.isNotEmpty &&
      reports.any((ReportEntry e) => e.blocked && e.targetId == uid);

  /// 启动路由决策：返回应该落地的首个位置。
  String get initialLocation {
    if (!signedIn) return '/signin';
    if (!ageVerified) return '/age-gate';
    if (!permissionsGranted) return '/permissions';
    return '/today';
  }

  SessionState copyWith({
    bool? ready,
    bool? signedIn,
    bool? ageVerified,
    bool? permissionsGranted,
    String? displayName,
    String? userId,
    String? inviteCode,
    String? avatarUrl,
    bool? notifyEnabled,
    bool? doNotDisturb,
    bool? discoverable,
    String? localeCode,
    bool? showCallDiagnostics,
    List<String>? activeSlots,
    String? termsVersion,
    int? termsAcceptedAtMs,
    List<ReportEntry>? reports,
    String? gender,
    String? publicId,
  }) {
    return SessionState(
      ready: ready ?? this.ready,
      signedIn: signedIn ?? this.signedIn,
      ageVerified: ageVerified ?? this.ageVerified,
      permissionsGranted: permissionsGranted ?? this.permissionsGranted,
      displayName: displayName ?? this.displayName,
      userId: userId ?? this.userId,
      inviteCode: inviteCode ?? this.inviteCode,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      notifyEnabled: notifyEnabled ?? this.notifyEnabled,
      doNotDisturb: doNotDisturb ?? this.doNotDisturb,
      discoverable: discoverable ?? this.discoverable,
      localeCode: localeCode ?? this.localeCode,
      showCallDiagnostics: showCallDiagnostics ?? this.showCallDiagnostics,
      activeSlots: activeSlots ?? this.activeSlots,
      termsVersion: termsVersion ?? this.termsVersion,
      termsAcceptedAtMs: termsAcceptedAtMs ?? this.termsAcceptedAtMs,
      reports: reports ?? this.reports,
      gender: gender ?? this.gender,
      publicId: publicId ?? this.publicId,
    );
  }
}

/// 全局数据快照（统计 + 好友 + 任务 + 成就）。
class ReachlyData {
  const ReachlyData({
    required this.stats,
    required this.friends,
    required this.quests,
    required this.achievements,
    required this.progress,
    required this.questProgress,
    required this.unlocked,
    required this.achievementProgress,
    required this.counters,
    required this.callHistory,
    this.challenge,
    this.challengeClaimed = false,
    this.shopItems = const <ShopItem>[],
    this.ownedItems = const <String>{},
    this.equipped = const <String, String>{},
    this.appointments = const <Appointment>[],
    this.bondMilestones = const <String, List<String>>{},
  });

  final UserStats stats;
  final List<Friend> friends;
  final List<Quest> quests;
  final List<Achievement> achievements;
  final Map<String, QuestProgress> progress;
  final Map<String, QuestProgress> questProgress;
  final Set<String> unlocked;
  final Map<String, int> achievementProgress;
  final RateLimitCounters counters;
  final List<CallHistoryEntry> callHistory;

  /// 本周挑战（配置缺失时为 null，首页不显示这张卡）。
  final WeeklyChallenge? challenge;

  /// 本周的完成奖励是否已经发过（幂等键在 store）。
  final bool challengeClaimed;

  /// 商店目录（配置缺失时为空，商店页显示空态）。
  final List<ShopItem> shopItems;

  /// 已买断的装扮 id。
  final Set<String> ownedItems;

  /// 已装备：slotKey → itemId。
  final Map<String, String> equipped;

  /// 预约列表（本地权威）。
  final List<Appointment> appointments;

  /// 每对好友已解锁的里程碑 id。
  final Map<String, List<String>> bondMilestones;

  bool hasMilestone(String friendId, BondMilestoneId id) =>
      (bondMilestones[friendId] ?? const <String>[]).contains(id.name);

  /// 下一个还没到点的预约（首页/好友页用）。
  Appointment? get nextAppointment {
    final List<Appointment> open =
        appointments.where((a) => a.isOpen).toList()
          ..sort((a, b) => a.startAtUtc.compareTo(b.startAtUtc));
    return open.isEmpty ? null : open.first;
  }

  /// 本周挑战已完成几个（完成度由 questProgress 派生，不单独落库）。
  int get challengeCompletedCount {
    final WeeklyChallenge? c = challenge;
    if (c == null) return 0;
    return c.questIds.where((String id) {
      final Quest? q = questById(id);
      if (q == null) return false;
      return completedCount(q) > 0;
    }).length;
  }

  bool get challengeComplete {
    final WeeklyChallenge? c = challenge;
    return c != null && challengeCompletedCount >= c.questIds.length;
  }

  /// 3/3 且还没领 —— 首页显示「领取 +80 Ember」。
  bool get challengeReadyToClaim =>
      challengeComplete && !challengeClaimed;

  int get level => LevelSystem.levelForXp(stats.totalXp);

  String get tier => LevelSystem.tierForLevel(level);

  int get xpWithinLevel => LevelSystem.xpWithinLevel(stats.totalXp);

  int get xpForNextLevel => LevelSystem.xpNeededForNext(stats.totalXp);

  double get levelProgress =>
      xpForNextLevel == 0 ? 1 : xpWithinLevel / xpForNextLevel;

  /// 解锁的成就对象列表。
  List<Achievement> get unlockedAchievements =>
      achievements.where((a) => unlocked.contains(a.code)).toList();

  /// 最近解锁的徽章（按配置顺序取前 6）。
  List<Achievement> get recentBadges => unlockedAchievements.take(6).toList();

  /// 今日主任务。
  /// 今天按生成规则算出来的全部任务（含已完成的）。
  List<Quest> get todayQuests =>
      QuestGenerator.forToday(quests, DateTime.now(), level);

  /// 今天**还没完成**的任务，按生成顺序。
  ///
  /// ## 这是首页任务区唯一的取数口径
  ///
  /// 用户的口径很明确：**首页只显示未完成的，做完的不显示。**
  ///
  /// 曾经把已完成的任务留在下面的小行里
  /// （理由写的是「那是今天的成果，该看得见」），于是做完一条之后首页会同时
  /// 出现「主卡 = 下一条没做的」和「小行 = 刚才做完那条 ✓ 1/1」。
  /// 用户看到的是一个**已经在打勾的条目还挂在待办区**，读起来像
  /// 「这条还没做完」—— 完成的反馈应该只由主卡的推进来表达，不是靠留一条残影。
  ///
  /// 想看今天做完过什么，去任务页（QuestBoard）—— 那一页用 [sideQuests]，
  /// 仍然包含已完成项，是有意的。
  List<Quest> get openTodayQuests => todayQuests
      .where((Quest q) => completedCount(q) == 0)
      .toList(growable: false);

  /// 首页顶部大卡要展示的任务：今天第一条还没完成的。
  ///
  /// 完成一条就自动换成下一条没做的（不再固定在同一条上）。
  /// 全做完返回 null，首页显示 `_AllClearCard`（今天的都清完了）。
  Quest? get mainQuest {
    final List<Quest> open = openTodayQuests;
    return open.isEmpty ? null : open.first;
  }

  /// 首页副任务行：**只放未完成的**，且不含主卡那一条。
  ///
  /// 两条约束各有来由：
  ///   - 不含主卡那条：否则同一条任务会同时出现在大卡和小行里；
  ///   - 只放未完成的：见 [openTodayQuests]。
  List<Quest> get todaySideQuests =>
      openTodayQuests.skip(1).toList(growable: false);

  /// 任务页（QuestBoard）用的副任务行：**含已完成**。
  ///
  /// 与 [todaySideQuests] 刻意不同：那一页是「今天有哪些任务」的完整清单，
  /// 做完的要能看见（带勾）。首页是待办区，做完的立刻让位。
  List<Quest> get sideQuests {
    final Quest? main = mainQuest;
    return todayQuests
        .where((Quest q) => main == null || q.questId != main.questId)
        .toList();
  }

  /// 当前周期里**真正生效**的任务：今天的主/副 + 本周 3 条 + 本月 1 条。
  ///
  /// 结算时用它来决定「一次通话还能推进哪些任务」（见 `settleCall`）。
  /// 用生成器的结果而不是 `quests` 全表：任务池里那些本周没被选中的周任务
  /// 不该因为「条件碰巧成立」就推进 —— 它们本周根本没上架。
  List<Quest> get activeQuests => <Quest>[
        ...todayQuests,
        ...QuestGenerator.forWeek(quests, DateTime.now()),
        ...QuestGenerator.forMonth(quests, DateTime.now()),
      ];

  List<Quest> get weeklyQuests => QuestGenerator.forWeek(quests, DateTime.now());

  Quest? get monthlyQuest {
    final List<Quest> monthly =
        QuestGenerator.forMonth(quests, DateTime.now());
    return monthly.isEmpty ? null : monthly.first;
  }

  QuestProgress? progressFor(String questId) => questProgress[questId];

  /// 按 id 取任务模板（周挑战要用它换算周期）。
  Quest? questById(String id) {
    for (final Quest q in quests) {
      if (q.questId == id) return q;
    }
    return null;
  }

  /// 进度记录是否还属于**当前周期**。
  ///
  /// ## 这一条修的是一个会让首页整体失真的缺陷
  ///
  /// `QuestProgress.periodStart` 从 1.1.0 起就在写，但**没有任何地方读它**。
  /// 于是 `completedCount` 实际是「历史累计」而不是「本周期」：
  /// 昨天做完的日任务，今天依然算完成 → `openTodayQuests` 把今天所有日任务
  /// 都过滤掉 → 首页显示「今天都完成了」，而用户今天一通电话都没打。
  ///
  /// 日任务的 questId 是按时间窗挑出来的**稳定 id**（不是每天新生成），
  /// 所以这个错误一旦发生就永久成立，不会自愈。
  bool _inCurrentPeriod(Quest quest, QuestProgress progress, DateTime now) {
    final DateTime start = QuestGenerator.periodStart(quest.period, now);
    return !progress.periodStart.isBefore(start);
  }

  /// 当前周期内的进度；跨周期了就当没有。
  QuestProgress? _liveProgress(Quest quest, [DateTime? at]) {
    final QuestProgress? p = questProgress[quest.questId];
    if (p == null) return null;
    return _inCurrentPeriod(quest, p, at ?? DateTime.now()) ? p : null;
  }

  /// 本周期内该任务完成了多少次。跨周期自动归零。
  int completedCount(Quest quest) => _liveProgress(quest)?.completedCount ?? 0;

  /// 本周期内该任务的累计值（秒数或次数）。跨周期自动归零。
  int accumulatedFor(Quest quest) => _liveProgress(quest)?.accumulatedValue ?? 0;

  /// 周进度（完成数 / 总数）。
  int get weeklyCompleted {
    int done = 0;
    for (final Quest q in weeklyQuests) {
      if (completedCount(q) > 0) done++;
    }
    return done;
  }

  /// 好友按 Bond 分数降序（对齐原型 "Bond 排序"）。
  List<Friend> get friendsByBond {
    final List<Friend> list = List<Friend>.from(friends);
    list.sort((a, b) => b.bondScore.compareTo(a.bondScore));
    return list;
  }

  Friend? friendById(String id) {
    for (final Friend f in friends) {
      if (f.id == id) return f;
    }
    return null;
  }

  Friend? friendByName(String name) {
    for (final Friend f in friends) {
      if (f.name == name) return f;
    }
    return null;
  }

  /// 与某好友在**最近的通话历史**里出现的次数。
  ///
  /// ⚠️ **只用于展示「最近通话」这类列表，不要拿它判等级或成就。**
  /// 通话历史是 `take(30)` 的滚动窗口，这个值有上限 30、且混着失败的通话
  /// （`logFailedCall` 也写同一份历史）。
  ///
  /// 「累计完成几次通话」的权威值是 [Friend.totalCallCount]。
  /// 曾经用这个方法算 Bond，导致 Best Friend / Soul Bond 与两枚成就
  /// 都成为用户拿不到的死内容 —— 见 [Friend.totalCallCount] 的注释。
  int callCountWith(String friendId) => callHistory
      .where((e) => e.friendId == friendId)
      .length;
}

/// 会话 Provider。
final NotifierProvider<SessionNotifier, SessionState> sessionProvider =
    NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);

class SessionNotifier extends Notifier<SessionState> {
  late final ReachlyStore _store;

  @override
  SessionState build() {
    _store = ref.watch(storeProvider);
    return SessionState(
      ready: true,
      signedIn: _store.signedIn,
      ageVerified: _store.ageVerified,
      permissionsGranted: _store.permissionsDone,
      displayName: _store.displayName,
      userId: _store.userId,
      inviteCode: _store.inviteCode,
      avatarUrl: _store.avatarUrl,
      notifyEnabled: _store.notifyEnabled,
      doNotDisturb: _store.doNotDisturb,
      discoverable: _store.discoverable,
      localeCode: _store.localeCode,
      showCallDiagnostics: _store.showCallDiagnostics,
      activeSlots: ActiveSlots.parse(_store.activeSlots),
      termsVersion: _store.termsVersion,
      termsAcceptedAtMs: _store.termsAcceptedAt,
      reports: _store.reports,
      gender: _store.gender,
      publicId: _store.publicId,
    );
  }

  /// 选性别并生成对外 ID（一次性）。
  ///
  /// 幂等：已经生成过就直接返回既有 ID，不会因为重复调用换号 ——
  /// 换号会让已经报给别人的号码失效。
  Future<String> setGenderAndIssuePublicId(String gender) async {
    if (state.publicId.isNotEmpty) return state.publicId;
    final String id = PublicId.generate(gender);
    await _store.setGender(gender);
    await _store.setPublicId(id);
    state = state.copyWith(gender: gender, publicId: id);
    // 云端档案是权威副本；写失败不影响本地可用，下次登录 `ensureProfile`
    // 会带上本地的 publicId 再写一次。
    unawaited(AccountService.savePublicIdentity(
      gender: gender,
      publicId: id,
    ));
    return id;
  }

  /// 确保云端档案与邀请码就绪。
  ///
  /// 冷启动时本地 uid 有、邀请码为空（例如上次写完前就退出了），
  /// 这里补一次。幂等，可安全重复调用。
  ///
  /// 两条补码路径缺一不可：
  ///   - 云端有档案但 `inviteCode` 为空（历史上写档案成功、写索引失败）
  ///     → `ensureProfile` 会因为 `existingCode == null` 重新发一个
  ///   - 云端根本没有档案（登录时 `ensureProfile` 失败留下的空账号）
  ///     → `fetchMyProfile` 返回 null，走 `_createProfile`
  Future<void> ensureProfileReady() async {
    if (state.userId.isEmpty) return;

    // 头像冗余副本的自愈，每次已登录冷启动补一次。
    //
    // 刻意放在下面那个 `inviteCode` 早返回**之前**：那个早返回是为了省掉
    // 「补邀请码」的往返，与头像无关 —— 已经拿到邀请码的老用户恰恰是
    // 最需要补头像的那批（他们注册时还没有头像功能）。
    // 放在早返回之后，等于只给新账号补，老账号永远补不上。
    unawaited(syncOwnAvatarToFriends());

    if (state.inviteCode.isNotEmpty) return;
    // 档案存在但码缺失时，必须走 `ensureProfile` 而不是直接用 fetch 的结果 ——
    // 只有 `ensureProfile` 会在 `inviteCode` 为空时补发一个新码。
    final UserProfile? profile =
        await AccountService.fetchMyProfile() ?? await _createProfile();
    if (profile == null) return;
    final UserProfile resolved = profile.inviteCode.isEmpty
        ? (await _createProfile() ?? profile)
        : profile;
    if (resolved.inviteCode.isEmpty) return;
    await _store.setInviteCode(resolved.inviteCode);
    state = state.copyWith(inviteCode: resolved.inviteCode);
  }

  Future<UserProfile?> _createProfile() => AccountService.ensureProfile(
        displayName: state.displayName,
        email: _store.email,
        termsVersion: state.termsVersion,
      );

  /// 每日提醒总开关。
  Future<void> setNotifyEnabled(bool value) async {
    await _store.setNotifyEnabled(value);
    state = state.copyWith(notifyEnabled: value);
  }

  /// 通话页诊断面板开关（默认关，见 [SessionState.showCallDiagnostics]）。
  Future<void> setShowCallDiagnostics(bool value) async {
    await _store.setShowCallDiagnostics(value);
    state = state.copyWith(showCallDiagnostics: value);
  }

  /// 提交举报，并按 [block] 决定是否同时把对方加进屏蔽名单。
  ///
  /// 对同一个人重复提交是幂等的：已有记录**就地更新**（原因、时间、屏蔽位），
  /// 不会在名单里叠出两行同一个人。
  ///
  /// [targetId] 为空时只留记录、不写屏蔽位 —— 来电拦截是按 uid 比对的，
  /// 没有 uid 的屏蔽位永远不会命中，那样只会给用户一个假的「已屏蔽」。
  Future<void> submitReport({
    required String targetId,
    required String targetName,
    required String reasonCode,
    required bool block,
  }) async {
    final List<ReportEntry> next = List<ReportEntry>.of(state.reports);
    final ReportEntry entry = ReportEntry(
      targetId: targetId,
      targetName: targetName.isEmpty ? 'Unknown' : targetName,
      reasonCode: reasonCode,
      reportedAt: DateTime.now(),
      blocked: block && targetId.isNotEmpty,
    );
    final int at =
        next.indexWhere((ReportEntry e) => e.targetId == targetId);
    if (at >= 0) {
      next[at] = entry;
    } else {
      next.insert(0, entry);
    }
    await _store.saveReports(next);
    state = state.copyWith(reports: next);
  }

  /// 解除屏蔽。
  ///
  /// **只翻屏蔽位，不删举报记录**：解除屏蔽的含义是「让他重新能打通你」，
  /// 不是「撤回我举报过这件事」。删了记录会让屏蔽列表页凭空少一条历史，
  /// 而用户只是想让对方能再打进来。
  Future<void> unblockAccount(String targetId) async {
    final List<ReportEntry> next = state.reports
        .map((ReportEntry e) =>
            e.targetId == targetId ? e.copyWith(blocked: false) : e)
        .toList();
    await _store.saveReports(next);
    state = state.copyWith(reports: next);
  }

  /// 改我自己的活跃档位。
  ///
  /// 两件事都必须做，**顺序也重要**：
  ///   1. 先落本地 —— 设置页的开关立刻反映出来，不等网络；
  ///   2. 再同步到所有好友关系文档 —— 这是**对客可见**的那一份。
  ///
  /// 同步失败不抛也不回滚：本地是权威（设置页显示的也是它），
  /// 云端那份只是给好友看的副本，下次改档位会再写一次。
  /// 回滚反而更糟 —— 用户会看到开关自己弹回去，却不知道为什么。
  Future<void> setActiveSlots(List<String> slots) async {
    final List<String> ordered = ActiveSlots.parse(ActiveSlots.encode(slots));
    await _store.setActiveSlots(ActiveSlots.encode(ordered));
    state = state.copyWith(activeSlots: ordered);
    await AccountService.propagateAvailabilityToFriends(ordered);
  }

  /// 免打扰开关（23:00–07:00 静默）。
  Future<void> setDoNotDisturb(bool value) async {
    await _store.setDoNotDisturb(value);
    state = state.copyWith(doNotDisturb: value);
  }

  /// 「可被发现」开关：关掉后**立刻**把自己从在线目录里隐藏。
  ///
  /// 只改本地设置是不够的 —— 目录文档里仍写着 `discoverable: true`，
  /// 在下一次心跳之前（最长 2 分钟）别人照样能看到。所以这里同时改写文档。
  /// 切换界面语言。空串 = 跟随系统。
  Future<void> setLocaleCode(String value) async {
    await _store.setLocaleCode(value);
    state = state.copyWith(localeCode: value);
  }

  Future<void> setDiscoverable(bool value) async {
    await _store.setDiscoverable(value);
    state = state.copyWith(discoverable: value);
    await OnlineDirectory.touch(
      uid: state.userId,
      displayName: state.displayName,
      avatarUrl: state.avatarUrl,
      discoverable: value,
    );
  }

  /// 记录用户接受当前版本的用户协议与隐私政策。
  ///
  /// 在勾选框被勾上时调用 —— 那一刻就是同意的时刻，不必等到登录成功。
  /// 这么排的好处：勾了但没登成的用户，下次回来勾选状态仍在，
  /// 而他确实已经同意过了。
  ///
  /// 云端那份（`users/{uid}` 的 `termsVersion`）在这里通常还写不了 ——
  /// 此刻 uid 尚不存在（Apple 登录还没发生），所以交给 [completeSignIn]
  /// 在档案落好之后补写。
  Future<void> acceptTerms() async {
    // 版本已一致就不重复写：否则每次点勾都会把接受时间刷成「刚刚」，
    // 而那条时间正是要用来回答「他什么时候同意的」。
    if (state.termsAccepted) return;

    await _store.setTermsConsent(kLegalVersion);
    state = state.copyWith(
      termsVersion: kLegalVersion,
      termsAcceptedAtMs: _store.termsAcceptedAt,
    );

    // 已登录用户（条款升版后重新同意）此刻就有 uid，顺手写掉。
    unawaited(AccountService.recordConsent(version: kLegalVersion));
  }

  /// 完成登录：写入显示名与 uid，并建立云端档案 + 邀请码。
  ///
  /// [uid] 来自 Firebase Auth（Apple 登录 / 邮箱登录），是云端数据归属的
  /// 唯一依据。空值时才回退到本地生成的 id —— 那只在网络完全不可用时发生。
  Future<void> completeSignIn(
    String name, {
    String uid = '',
    String email = '',
  }) async {
    // Apple 二次登录不再返回姓名。空名字时优先沿用本地/云端已有昵称，
    // 绝不能无条件写成 'Friend'，否则老用户每次登录名字都会被清空。
    final String trimmed = name.trim();
    final String existingName = _store.displayName.trim();
    final String finalName = trimmed.isNotEmpty
        ? trimmed
        : (existingName.isNotEmpty ? existingName : 'Friend');
    await _store.setDisplayName(finalName);
    final String finalUid = uid.isEmpty
        ? (_store.userId.isEmpty
            ? 'local-${DateTime.now().millisecondsSinceEpoch}'
            : _store.userId)
        : uid;
    await _store.setUserId(finalUid);
    if (email.isNotEmpty) await _store.setEmail(email);
    await _store.setSignedIn(true);

    // 云端连接必须在**这一步之后、写任何云端数据之前**重建：
    // 启动时的连接要么不存在（未登录），要么挂在上一账号的 uid 上
    // （见 `FirestoreSync.connect` 的注释）。下面 `ensureProfile` 是登录后
    // 第一次写云端，顺序反过来就会写错账号。
    await _store.connectCloud(refresh: true);
    state = state.copyWith(
      signedIn: true,
      displayName: finalName,
      userId: finalUid,
    );

    // 云端档案 + 邀请码：登录后立刻落一份，后续「加好友」才有码可发。
    // 幂等 —— 已存在的 inviteCode 会沿用，不会因为重复登录换码。
    final UserProfile? profile = await AccountService.ensureProfile(
      displayName: finalName,
      email: email,
      termsVersion: state.termsVersion,
    );
    if (profile != null) {
      _profileCache = profile;
      if (profile.inviteCode.isNotEmpty) {
        await _store.setInviteCode(profile.inviteCode);
        state = state.copyWith(inviteCode: profile.inviteCode);
      }
      // 头像同理：云端有值就刷本地缓存。**只在非空时覆盖** ——
      // 云端空、本地有值，说明是「刚在另一台设备传了、这条写还没同步过来」
      // 或者「本次读到的档案是旧快照」。用空值覆盖会让头像凭空消失。
      if (profile.avatarUrl.isNotEmpty &&
          profile.avatarUrl != state.avatarUrl) {
        await _store.setAvatarUrl(profile.avatarUrl);
        state = state.copyWith(avatarUrl: profile.avatarUrl);
      }
    } else {
      // 档案没落上（网络/规则问题）。这里**必须留痕**：早期实现直接忽略，
      // 结果是账号存在但既没有档案也没有邀请码，用户点开「添加好友」只看到
      // 一个转圈占位，完全不知道哪里出了问题（线上确实出现过 3 个这样的账号）。
      // 不阻断登录 —— 用户可以先看看界面；进「添加好友」页时
      // `ensureProfileReady` 会再补一次。
      debugPrint('登录后建立云端档案失败，邀请码将在进入添加好友页时重试');
    }

    // 每次登录都把「我的头像」补写进所有好友关系文档。
    // 不 await —— 它只是让**对端**能看到我，不该拖慢我自己的登录跳转。
    unawaited(syncOwnAvatarToFriends());
  }

  /// 把我自己的头像补写进所有好友关系文档（冗余副本的自愈）。
  ///
  /// ## 为什么需要「补」
  ///
  /// 好友关系文档上的 `avatars` 冗余副本只在两种时刻被写入：
  ///   1. 我改头像时（`updateAvatarUrl` → `propagateAvatarToFriends`）
  ///   2. 我和某人刚成为好友时（`addFriendByCode`，只写我自己那份）
  ///
  /// 于是历史数据里必然存在两类「对方看不到我头像」的情况：
  ///   - 成为好友时我还没设过头像 → 对方那侧 `avatars[me]` 是空串
  ///   - 头像功能上线**之前**建立的关系 → 整个 `avatars` 字段都不存在
  ///
  /// 两者对用户是同一件事：好友列表里我永远是个灰色人像，而且**不会自愈**
  /// （除非我再改一次头像，可我没有理由去改）。
  ///
  /// 所以登录后补一次。代价是 N 次很小的写入（N = 好友数），一次登录只做一次；
  /// 换来的是它自愈 —— 只要双方各自登录过一次，两个方向就都填上了。
  ///
  /// 幂等：写的是同一个值，重复调用只是覆盖成一样的内容。
  Future<void> syncOwnAvatarToFriends() async {
    final String url = state.avatarUrl;
    if (url.isEmpty) return;
    await AccountService.propagateAvatarToFriends(url);
  }

  /// 我的云端档案（含邀请码）。登录后可用；未登录或云端不可达时为 null。
  UserProfile? get profile => _profileCache;

  UserProfile? _profileCache;

  /// 主动刷新云端档案（设置页改昵称后调用）。
  Future<void> refreshProfile() async {
    final UserProfile? p = await AccountService.fetchMyProfile();
    if (p != null) _profileCache = p;
  }

  /// 改昵称：云端档案 + Firebase Auth displayName 一起改，
  /// 好友列表里显示的名字随之更新。
  Future<bool> updateDisplayName(String nickname) async {
    final String trimmed = nickname.trim();
    if (trimmed.isEmpty) return false;
    final bool ok = await AccountService.updateNickname(trimmed);
    if (ok) {
      await _store.setDisplayName(trimmed);
      state = state.copyWith(displayName: trimmed);
      await AccountService.fetchMyProfile().then((p) {
        if (p != null) _profileCache = p;
      });
      // 名字改了，好友关系文档里那份冗余的昵称也得跟着改 ——
      // 否则对方列表里永远是旧名字（他读不到 users/{uid}，只能读关系文档）。
      await _propagateNameToFriends(trimmed);
    }
    return ok;
  }

  /// 把我改后的昵称写进每一份好友关系文档的 `names` 里。
  ///
  /// 与头像的 [updateAvatarUrl] 是同一类操作，但**昵称的更新有额外约束**：
  /// 关系文档的 `names` 是两端共用一个 map，核心危险是**不能把对方的名字
  /// 一起覆盖掉**。所以这里用 `names.<uid>` 这种**带路径的点号键**，
  /// 让 Firestore 只合并这一个子字段。
  ///
  /// ⚠️ 点号键 + `merge: true` 是这里唯一正确的写法。
  /// 若写成 `'names': {self: name}` + `merge: true`，在 Web 端会退化成
  /// **整个 `names` 字段被替换**，对方那一项直接消失 —— 好友列表里
  /// 对方的名字会变成 `Friend`，且没有任何报错。
  Future<void> _propagateNameToFriends(String name) async {
    final String self = state.userId;
    if (self.isEmpty) return;
    try {
      final QuerySnapshot<Map<String, dynamic>> rels = await FirebaseFirestore
          .instance
          .collection('apps/${Env.appNamespace}/friendships')
          .where('members', arrayContains: self)
          .get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in rels.docs) {
        try {
          await d.reference.set(<String, dynamic>{
            'names.$self': name,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        } on Object catch (e) {
          debugPrint('同步昵称到好友关系失败（${d.id}）：$e');
        }
      }
    } on Object catch (e) {
      debugPrint('同步昵称失败：$e');
    }
  }

  /// 改头像：先传 Cloudinary 拿到 URL，再写云端档案，最后冗余到好友关系。
  ///
  /// 三步顺序不能换：
  ///   1. 上传失败就什么都不写 —— 否则用户的头像会先变成占位人像，
  ///      过一会儿才恢复（因为他本地缓存已被空值覆盖）。
  ///   2. 档案写成功才更新本地状态 —— 本地是读源，先更新它会让
  ///      「本地显示新头像、云端还是旧的」，下次冷启动又变回去。
  ///   3. 最后同步给好友 —— 这一步失败不阻断，只影响好友侧显示，
  ///      下次他加新好友或对方刷新时会带上。
  ///
  /// [bytes] 由调用方从选中的图片读出来 —— 服务层不碰 picker，
  /// 这样它在 Web / 移动端行为一致，也便于单测。
  Future<bool> updateAvatarUrl(List<int> bytes, {String? mimeType}) async {
    // ★ public_id 必须唯一，理由见 `CloudinaryService.uploadAvatar` 的注释：
    //   `public_id` 已存在时 Cloudinary **不覆盖也不报错**，直接返回旧的
    //   资源 —— 上传会静默变成空操作，用户永远换不掉头像。
    //   用 uid 前缀还能让云端文件可归属、便于日后按目录清理。
    //
    // uid 取 `AccountService.currentUid`（Firebase Auth 那份），**不是**
    // `state.userId`：后者要等用户走完登录流程才写入，而 `main()` 里的
    // `connectCloud()` 早就会匿名登录了。用本地那份会得出「没有 uid」的
    // 错误结论、把上传整个卡死（实测：浏览器新开、未走登录流程时
    // `state.userId` 为空，头像存不下去）。同时这也保证 public_id 前缀与
    // 写入 `users/{uid}` 用的 uid 是同一个来源。
    final String uid = AccountService.currentUid;
    if (uid.isEmpty) return false;

    final CloudinaryService cloud = CloudinaryService();
    try {
      final String? url = await cloud.uploadAvatar(
        bytes,
        publicId: '${uid}_${DateTime.now().millisecondsSinceEpoch}',
        contentType: mimeType ?? 'image/jpeg',
      );
      if (url == null) return false;

      final bool ok = await AccountService.updateAvatarUrl(url);
      if (!ok) return false;

      await _store.setAvatarUrl(url);
      state = state.copyWith(avatarUrl: url);
      _profileCache = _profileCache?.copyWith(avatarUrl: url);

      await AccountService.propagateAvatarToFriends(url);
      return true;
    } finally {
      cloud.dispose();
    }
  }

  /// 清掉头像，回退到占位人像。
  Future<bool> clearAvatar() async {
    final bool ok = await AccountService.updateAvatarUrl('');
    if (!ok) return false;
    await _store.setAvatarUrl('');
    state = state.copyWith(avatarUrl: '');
    _profileCache = _profileCache?.copyWith(avatarUrl: '');
    await AccountService.propagateAvatarToFriends('');
    return true;
  }

  Future<void> verifyAge() async {
    await _store.setAgeVerified(true);
    state = state.copyWith(ageVerified: true);
  }

  Future<void> grantPermissions() async {
    await _store.setPermissionsDone(true);
    state = state.copyWith(permissionsGranted: true);
  }

  Future<void> signOut() async {
    // signOut 只清会话登录态，保留 profile / 统计（彻底删除走 deleteAccount）。
    await _store.setSignedIn(false);
    // 「下次聊聊」挂在账号语境下，换号前清掉，避免下一账号看到上一账号的小抄。
    await _store.saveTalkNextNotes(const <TalkNextNote>[]);
    ref.invalidate(talkNextProvider);
    // 先断开云端再登出：连接对象里存着旧 uid，留着它会让「登出后」
    // 仍有写入落到旧账号名下。
    _store.disconnectCloud();
    await AppleAuth.signOut();
    state = state.copyWith(signedIn: false);
  }

  Future<void> deleteAccount() async {
    // 顺序：先清云端个人数据（此时 uid 还在，规则能校验归属），
    // 再删 Firebase 用户，最后清本地。任一步失败都不阻断后续 ——
    // 用户要的是「我的数据没了」，本地必须清干净。
    await _store.clearAll();
    ref.invalidate(talkNextProvider);
    await AppleAuth.deleteAccount();
    state = const SessionState(
      ready: true,
      signedIn: false,
      ageVerified: false,
      permissionsGranted: false,
      displayName: '',
      notifyEnabled: true,
      doNotDisturb: true,
    );
  }
}

/// 「下次聊聊」备忘（首页小抄，只本地）。
final NotifierProvider<TalkNextNotifier, List<TalkNextNote>> talkNextProvider =
    NotifierProvider<TalkNextNotifier, List<TalkNextNote>>(TalkNextNotifier.new);

class TalkNextNotifier extends Notifier<List<TalkNextNote>> {
  static const int maxTextLength = 120;

  /// 不用 `late final`：`build()` 在 invalidate / 依赖变化时会再跑，
  /// 给 late final 二次赋值会直接抛 LateInitializationError。
  ReachlyStore get _store => ref.read(storeProvider);

  @override
  List<TalkNextNote> build() {
    return ref.watch(storeProvider).talkNextNotes;
  }

  Future<bool> add({
    required String text,
    String friendId = '',
    String friendName = '',
  }) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    if (state.length >= ReachlyStore.talkNextNotesLimit) return false;

    final String clipped = trimmed.length > maxTextLength
        ? trimmed.substring(0, maxTextLength)
        : trimmed;
    final TalkNextNote note = TalkNextNote(
      id: 'tn-${DateTime.now().microsecondsSinceEpoch}',
      text: clipped,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      friendId: friendId.trim(),
      friendName: friendName.trim(),
    );
    // 新的置顶，方便首页扫一眼。
    final List<TalkNextNote> next = <TalkNextNote>[note, ...state];
    await _store.saveTalkNextNotes(next);
    state = next;
    return true;
  }

  Future<void> updateNote(
    String id, {
    required String text,
    String? friendId,
    String? friendName,
  }) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final String clipped = trimmed.length > maxTextLength
        ? trimmed.substring(0, maxTextLength)
        : trimmed;
    final List<TalkNextNote> next = state.map((TalkNextNote n) {
      if (n.id != id) return n;
      return n.copyWith(
        text: clipped,
        friendId: friendId,
        friendName: friendName,
      );
    }).toList();
    await _store.saveTalkNextNotes(next);
    state = next;
  }

  Future<void> remove(String id) async {
    final List<TalkNextNote> next =
        state.where((TalkNextNote n) => n.id != id).toList();
    await _store.saveTalkNextNotes(next);
    state = next;
  }
}

/// 一次「从云端同步好友」的结果。
///
/// 存在的意义：调用方（下拉刷新）需要知道**这次到底发生了什么**才能给
/// 用户正确的反馈。过去 `void` 返回值把三种完全不同的结局压成同一种
/// 沉默 —— 用户下拉一下，列表没变，他不知道是「本来就没新好友」
/// 还是「查询失败了」还是「网络断了」。
///
/// 注意 [empty] 与 [failed] 的区别，这正是本项目反复踩过的那个坑：
/// 前者是「查询成功，云端确实没有好友」，后者是「根本没查成」。
/// 二者的界面表现过去完全一样，导致「没权限」被当成「没好友」藏了很久。
enum FriendSyncOutcome {
  /// 拉到并合并了云端好友（可能有新增，也可能只是昵称更新）。
  updated,

  /// 查询成功，但云端确实没有好友；本地也没被清（`deleteOnEmpty: false`）。
  empty,

  /// 查询成功且为空，并按调用方要求清空了本地 —— 只有
  /// `removeFriend` / `addFriendByCode` 这类明确动作才会走到这里。
  cleared,

  /// 查询失败（权限 / 网络 / 索引）。**本地数据一定没被动过。**
  failed,

  /// 纯本地模式（未接云端），什么都没做。
  offline,
}

/// 本地仓库 Provider（在 main 中 override）。
final Provider<ReachlyStore> storeProvider = Provider<ReachlyStore>(
  (ref) => throw UnimplementedError('storeProvider 必须在 main 中 override'),
);

/// 数据 Provider。
final AsyncNotifierProvider<ReachlyDataNotifier, ReachlyData> dataProvider =
    AsyncNotifierProvider<ReachlyDataNotifier, ReachlyData>(
  ReachlyDataNotifier.new,
);

class ReachlyDataNotifier extends AsyncNotifier<ReachlyData> {
  late final ReachlyStore _store;

  @override
  Future<ReachlyData> build() async {
    _store = ref.watch(storeProvider);
    final List<Quest> quests = await _store.loadQuestTemplates();
    final List<Achievement> achievements = await _store.loadAchievementTemplates();
    final WeeklyChallengeConfig challengeConfig =
        await _store.loadWeeklyChallengeConfig();
    final WeeklyChallenge? challenge = challengeConfig.forDate(DateTime.now());
    final List<ShopItem> shopItems = await _store.loadShopCatalog();
    return ReachlyData(
      stats: _store.stats,
      friends: _store.friends,
      quests: quests,
      achievements: achievements,
      progress: _store.questProgress,
      questProgress: _store.questProgress,
      unlocked: _store.unlockedAchievements,
      achievementProgress: _store.achievementProgress,
      counters: _store.rateLimits,
      callHistory: _store.callHistory,
      challenge: challenge,
      challengeClaimed: challenge != null &&
          _store.challengeClaimedWeeks.contains(challenge.weekKey),
      shopItems: shopItems,
      ownedItems: _store.ownedItems,
      equipped: _store.equippedItems,
      appointments: _sweepAppointments(_store.appointments, DateTime.now().toUtc()),
      bondMilestones: _store.bondMilestones,
    );
  }

  /// 从云端拉好友关系并与本地合并。
  ///
  /// 合并规则（云端是**关系是否存在**的权威，本地是**Bond 进度**的权威）：
  ///   - 云端有、本地没有 → 新增
  ///   - 两边都有 → 用云端昵称，但 `bondScore` / `bondLevel` / `lastCallAt`
  ///     保留本地值。Bond 是通话历史的产物，用云端覆盖会让用户刚赚到的
  ///     关系进度在下次刷新时倒退。
  ///   - 本地有、云端没有 → 删除。对端解除好友后本地必须同步消失，
  ///     否则会出现「我这边还看得到他，但拨过去永远没人接」。
  ///
  /// **[deleteOnEmpty] 只该由「用户明确表达要清」的两个动作传 true**：
  /// [removeFriend]（我主动解除）与 [addFriendByCode]（我刚建立关系，
  /// 拉回来还是空说明确实没建成）。**下拉刷新必须传 false** —— 理由见下。
  ///
  /// **[deleteOnEmpty] 为什么存在**：过去「云端查询成功且结果为空」与
  /// 「查询失败」都表现为空列表，两者语义完全相反 —— 前者意味着该删，
  /// 后者绝不能删。现在 [AccountService.fetchFriends] 返回
  /// [FriendsFetchResult]，带 `succeeded` 标志，这里据此判断：
  /// **只有查询确实成功且结果为空**，才在 `deleteOnEmpty` 为真时清空本地。
  ///
  /// ⚠️ **`succeeded: true` + 空列表仍不等于「该清空」**，这是本方法最容易
  /// 被误用的地方。Web 端走匿名登录，uid 绑在浏览器存储上：清缓存、换设备、
  /// 点过 Sign Out 再登录，都会拿到**新 uid**。此时按新 uid 查询会「成功返回
  /// 空」——从代码视角看它确实成功了，但它回答的是「这个 uid 没有好友」，
  /// 而不是「你没有好友」。若据此清空，用户的好友列表会在一次下拉刷新后
  /// **永久消失**（云端关系还挂在旧 uid 下，本地副本已抹掉）。
  /// 所以：**刷新只做加法，清空交给用户的明确动作。**
  Future<FriendSyncOutcome> syncFriendsFromCloud({
    bool deleteOnEmpty = false,
  }) async {
    final ReachlyStore store = ref.watch(storeProvider);
    if (store.sync == null) {
      return FriendSyncOutcome.offline; // 纯本地模式：不动本地数据。
    }

    final FriendsFetchResult fetched = await AccountService.fetchFriends();
    final ReachlyData current = state.requireValue;

    // 调用方可能尚未持有 state（启动流程早期）。订阅一个已完成的
    // AsyncValue 会在下一次微任务里拿到值；拿不到就只落盘更新 UI。
    final ReachlyData base = state.valueOrNull ?? current;

    if (fetched.friends.isEmpty) {
      // 「查询失败（权限/网络）绝不能清本地」这条判断的唯一实现是
      // `FriendSyncRules.decideOnEmpty` —— 抽出去是为了让它能被真实测试覆盖，
      // 而不是靠测试里复刻一份同样的 if 链（副本绿着、实现错了没人发现）。
      switch (FriendSyncRules.decideOnEmpty(
        succeeded: fetched.succeeded,
        deleteOnEmpty: deleteOnEmpty,
        hasLocalFriends: current.friends.isNotEmpty,
      )) {
        case EmptyFriendsAction.keep:
          debugPrint('好友同步跳过：云端查询失败（${fetched.failure}）');
          return FriendSyncOutcome.failed;
        case EmptyFriendsAction.clear:
          await store.overwriteFriendsLocally(const <Friend>[]);
          state = AsyncData(_withFriends(base, const <Friend>[]));
          return FriendSyncOutcome.cleared;
        case EmptyFriendsAction.nothing:
          return FriendSyncOutcome.empty;
      }
    }

    final List<Friend> remote = fetched.friends;
    final Map<String, Friend> localById = <String, Friend>{
      for (final Friend f in current.friends) f.id: f,
    };

    final List<Friend> merged = <Friend>[];
    for (final Friend r in remote) {
      final Friend? local = localById.remove(r.id);
      if (local == null) {
        merged.add(r);
        continue;
      }
      merged.add(Friend(
        id: local.id,
        // 昵称以云端为准：对端可能改过名字。
        name: r.name,
        bondLevel: local.bondLevel,
        bondScore: local.bondScore,
        // 累计通话次数同样以**本地**为准：它是本端判定的产物，
        // 云端那份 friendships 文档里根本没有这个字段。用云端的
        // （默认为 0）会把用户的等级进度在一次同步刷新后清零。
        totalCallCount: local.totalCallCount,
        // 在线状态用本地推断（无 presence 通道），不用云端默认值。
        status: local.status,
        // 头像同样以云端为准 —— 但**云端为空时保留本地那份**。
        // 反过来的话，任何一次「云端还没同步到对方新头像」的刷新
        // 都会把已经显示出来的头像擦掉，用户看到头像闪一下消失。
        avatarUrl: r.avatarUrl.isNotEmpty ? r.avatarUrl : local.avatarUrl,
        tags: local.tags,
        lastCallAt: local.lastCallAt,
        availableHint: local.availableHint,
        isFamily: local.isFamily,
        // 活跃档位以**云端**为准 —— 和昵称、头像同一类：它是对方的声明，
        // 我只是把读到的那份缓存下来。反过来（用本地）会让对方的改动
        // 永远同步不过来。
        //
        // 这里刻意不做「云端为空就保留本地」的兜底（头像那种做法）：
        // 在活跃档位这个字段上，空是**有意义的取值**（对方关掉了公开），
        // 保留本地会把「他关掉了」显示成「他以前设的档位」。
        activeSlots: r.activeSlots,
      ));
    }

    await store.overwriteFriendsLocally(merged);
    state = AsyncData(_withFriends(base, merged));
    return FriendSyncOutcome.updated;
  }

  /// 添加好友（用邀请码）。成功后立刻刷新本地列表。
  ///
  /// 这里传 `deleteOnEmpty: true` —— 是我刚建立了关系再拉取，
  /// 结果为空说明关系确实没建起来，本地也不该留。
  Future<AddFriendResult> addFriendByCode(String code) async {
    final AddFriendResult result = await AccountService.addFriendByCode(code);
    if (result == AddFriendResult.added ||
        result == AddFriendResult.alreadyFriends) {
      await syncFriendsFromCloud(deleteOnEmpty: true);
    }
    return result;
  }

  /// 解除好友关系。
  Future<bool> removeFriend(String peerUid) async {
    final bool ok = await AccountService.removeFriend(peerUid);
    if (ok) await syncFriendsFromCloud(deleteOnEmpty: true);
    return ok;
  }

  ReachlyData _withFriends(ReachlyData base, List<Friend> friends) {
    return ReachlyData(
      stats: base.stats,
      friends: friends,
      quests: base.quests,
      achievements: base.achievements,
      progress: base.progress,
      questProgress: base.questProgress,
      unlocked: base.unlocked,
      achievementProgress: base.achievementProgress,
      counters: base.counters,
      callHistory: base.callHistory,
    );
  }

  /// 结算一次完成的通话：更新任务进度、统计、成就、频控与好友 Bond。
  Future<List<Achievement>> settleCall({
    required Quest quest,
    required Friend friend,
    required CallJudgement judgement,
    required RewardOutcome reward,
  }) async {
    final ReachlyData current = state.requireValue;
    final DateTime now = DateTime.now();

    // 1. 任务进度（这次通话是为它打的）
    final Map<String, QuestProgress> progress =
        Map<String, QuestProgress>.from(current.questProgress);
    // 跨周期的旧进度不能累加：昨天的 1 次 + 今天的 1 次会变成 2 次，
    // 而今天的任务其实只完成了一次。
    final QuestProgress? prev = current._liveProgress(quest, now);
    final int newAccumulated =
        (prev?.accumulatedValue ?? 0) + QuestJudge.accumulateStep(quest, judgement.durationSec);
    progress[quest.questId] = QuestProgress(
      questId: quest.questId,
      completedCount: (prev?.completedCount ?? 0) + 1,
      periodStart: QuestGenerator.periodStart(quest.period, now),
      accumulatedValue: newAccumulated,
    );

    // 1b. 其余「生效中」的任务：一次通话可能同时满足好几条。
    //
    // ## 这一步修的是什么
    //
    // 原来只有 `session.quest`（发起通话时选中的那一条）会推进，
    // 于是**周任务和月任务永远停在 0** —— 而它们本来就该由任意合格通话
    // 累积而成（「本月累计通话 8 次」「和久未联系的好友聊 10 分钟」）。
    // 用户看到的现象就是首页 Weekly Progress 打完电话也不动。
    //
    // 只比 `activeQuests`（今天 + 本周 + 本月真正上架的那几条），
    // 不是任务池全表：本周没被选中的周任务不该因为「条件碰巧成立」就推进。
    //
    // 频控不在这里判 —— 已经由上面主任务那一步消费过了，理由见
    // `QuestJudge.alsoSatisfies` 的注释。
    for (final Quest other in current.activeQuests) {
      if (other.questId == quest.questId) continue;
      final QuestProgress? otherPrev = current._liveProgress(other, now);
      final bool matched = QuestJudge.alsoSatisfies(
        quest: other,
        friend: friend,
        durationSec: judgement.durationSec,
        mediaType: judgement.mediaType,
        quality: judgement.quality,
        previousProgress: otherPrev,
        now: now,
      );
      if (!matched) continue;
      progress[other.questId] = QuestProgress(
        questId: other.questId,
        completedCount: (otherPrev?.completedCount ?? 0) + 1,
        periodStart: QuestGenerator.periodStart(other.period, now),
        accumulatedValue: (otherPrev?.accumulatedValue ?? 0) +
            QuestJudge.accumulateStep(other, judgement.durationSec),
      );
    }

    // 2. 统计
    final bool streakAdvanced = _isStreakAdvance(quest, now);
    // 「这是不是和 TA 的第一次通话」必须看**累计计数**，不能看通话历史：
    // 历史只留最近 30 条，打得多的好友会被挤出列表，于是 `callCountWith`
    // 回到 0 —— 一个打了半年的人会被反复判成「初次通话」。
    final Friend? prevFriend = current.friendById(friend.id);
    final bool distinctFriend = (prevFriend?.totalCallCount ?? 0) == 0;
    final UserStats stats = current.stats.applyReward(
      ember: reward.totalEmber,
      xp: reward.totalXp,
      additionalSeconds: judgement.durationSec,
      distinctFriend: distinctFriend,
      streakAdvanced: streakAdvanced,
    );

    // 3. 好友 Bond 上升。
    //
    // 次数取**累计计数**（`totalCallCount`），不再数通话历史 ——
    // 历史只有最近 200 条，数出来的值有上界，而且混着未通过判定的通话。
    //
    // 推进规则（60 秒下限 + 与成败解耦）统一在 `BondRules.advance` 里，
    // **失败路径 `logFailedCall` 用的是同一个函数**。两处各写一遍的话
    // 规则一定会漂移，而漂移的表现就是「打了很多次等级不涨」。
    final List<Friend> friends = BondRules.advance(
      friends: current.friends,
      friend: friend,
      durationSec: judgement.durationSec,
      now: now,
    );

    // 4. 频控计数器
    final RateLimitCounters counters = current.counters.increment(
      pairKey: friend.id,
      countsAsQuest: true,
    );

    // 5. 成就进度
    //
    // 从**推进后的**好友列表里取次数，而不是自己再算一遍：
    // `bond_10 / bond_50 / bond_100` 的门槛和等级门槛是同一组数
    // （10/50/100），两处各算一次迟早会漂移成「等级升了但成就没亮」。
    // 推进规则（60 秒下限、与成败解耦）只在 `BondRules.advance` 里有一份。
    final int newCallCount = friends
        .firstWhere((Friend f) => f.id == friend.id, orElse: () => friend)
        .totalCallCount;
    final Map<String, int> achProgress = AchievementEngine.evaluateProgress(
      achievements: current.achievements,
      stats: stats,
      progress: current.achievementProgress,
      lastCall: judgement,
      lastFriend: friend,
      friendCallCount: newCallCount,
      now: now,
    );
    // 5.5 关系里程碑：用刚更新的好友计数判一次，只补发「新解锁」的。
    //
    // 放在这里而不是 BondRules.advance 里：advance 是纯函数、只改计数；
    // 发奖需要读写余额与幂等集合，属于 provider 的职责。
    final Friend updatedFriend =
        friends.firstWhere((Friend f) => f.id == friend.id, orElse: () => friend);
    final Set<String> already =
        (current.bondMilestones[friend.id] ?? const <String>[]).toSet();
    final List<BondMilestone> justEarned = BondMilestones.earned(updatedFriend, now)
        .where((BondMilestone m) => !already.contains(m.id.name))
        .toList();
    int milestoneEmber = 0;
    if (justEarned.isNotEmpty) {
      for (final BondMilestone m in justEarned) {
        milestoneEmber += m.ember;
      }
    }
    final Map<String, List<String>> milestones =
        Map<String, List<String>>.from(current.bondMilestones);
    if (justEarned.isNotEmpty) {
      milestones[friend.id] = <String>[
        ...already,
        ...justEarned.map((BondMilestone m) => m.id.name),
      ];
    }
    final UserStats finalStats = justEarned.isEmpty
        ? stats
        : stats.applyReward(
            ember: milestoneEmber,
            xp: 0,
            additionalSeconds: 0,
            distinctFriend: false,
            streakAdvanced: false,
          );

    final List<Achievement> newly = AchievementEngine.newlyUnlocked(
      achievements: current.achievements,
      progress: achProgress,
      alreadyUnlocked: current.unlocked,
      stats: stats,
      now: now,
    );
    final Set<String> unlocked = {...current.unlocked, ...newly.map((e) => e.code)};

    // 6. 持久化
    await _store.saveQuestProgress(progress);
    await _store.saveStats(finalStats);
    if (justEarned.isNotEmpty) {
      await _store.saveBondMilestones(milestones);
    }
    await _store.saveFriends(friends);
    await _store.saveRateLimits(counters);
    await _store.saveAchievementProgress(achProgress);
    await _store.saveUnlockedAchievements(unlocked);
    await _store.appendCallHistory(
      CallHistoryEntry(
        friendId: friend.id,
        friendName: friend.name,
        durationSec: judgement.durationSec,
        startedAt: now,
        mediaType: judgement.mediaType.name,
      ),
      passed: true,
      questId: quest.questId,
    );
    if (streakAdvanced) await _store.setLastMainQuestDate(_dateKey(now));

    state = AsyncData(ReachlyData(
      stats: finalStats,
      friends: friends,
      quests: current.quests,
      achievements: current.achievements,
      progress: progress,
      questProgress: progress,
      unlocked: unlocked,
      achievementProgress: achProgress,
      counters: counters,
      callHistory: _store.callHistory,
      // 重建时带上：否则结算一结束，首页的挑战卡就"消失"到下次冷启动。
      challenge: current.challenge,
      challengeClaimed: current.challengeClaimed,
      shopItems: current.shopItems,
      ownedItems: current.ownedItems,
      equipped: current.equipped,
      appointments: current.appointments,
      bondMilestones: milestones,
    ));

    return newly;
  }

  /// 一次清扫：把到点没接通的标 missed、把 24h 没响应的标 expired。
  ///
  /// 放成纯函数方便测试，也让 build 与 UI 刷新走同一条路径。
  static List<Appointment> _sweepAppointments(
    List<Appointment> items,
    DateTime nowUtc,
  ) {
    bool changed = false;
    final List<Appointment> out = items.map((Appointment a) {
      Appointment next = AppointmentGuard.applyMissed(a, nowUtc);
      if (next.status == AppointmentStatus.pending && next.shouldExpire(nowUtc)) {
        next = next.copyWith(status: AppointmentStatus.expired);
      }
      if (next.status != a.status) changed = true;
      return next;
    }).toList();
    return changed ? out : items;
  }

  /// 建一个预约（§13.5.4）。
  ///
  /// 返回的不是 bool 而是具体原因：UI 需要区分「太近」「名额满」
  /// 「今天已经约过他」，否则用户只会看到一句没用的「操作失败」。
  Future<({AppointmentIssue issue, Appointment? appointment})> createAppointment({
    required Friend friend,
    required DateTime startAtUtc,
    required int durationMin,
    String? note,
  }) async {
    final ReachlyData current = state.requireValue;
    final DateTime nowUtc = DateTime.now().toUtc();
    final AppointmentCheck check = AppointmentGuard.canCreate(
      nowUtc: nowUtc,
      startAtUtc: startAtUtc,
      friendId: friend.id,
      existing: current.appointments,
    );
    if (!check.ok) return (issue: check.issue, appointment: null);

    final Appointment appointment = Appointment(
      id: 'ap_${nowUtc.millisecondsSinceEpoch}',
      creatorUid: _store.userId,
      inviteeUid: friend.id,
      inviteeName: friend.name,
      startAtUtc: startAtUtc,
      durationMin: durationMin,
      status: AppointmentStatus.pending,
      creatorTz: DateTime.now().timeZoneName,
      createdAtUtc: nowUtc,
      note: note,
    );

    final List<Appointment> items = <Appointment>[
      ...current.appointments,
      appointment,
    ];
    await _store.saveAppointments(items);
    state = AsyncData(_withAppointments(current, items));
    return (issue: AppointmentIssue.ok, appointment: appointment);
  }

  /// 取消一个预约（双方都可取消）。
  Future<bool> cancelAppointment(String id) async {
    final ReachlyData current = state.requireValue;
    final int idx = current.appointments.indexWhere((a) => a.id == id);
    if (idx < 0) return false;
    final Appointment a = current.appointments[idx];
    if (!a.isOpen) return false;
    final List<Appointment> items = <Appointment>[...current.appointments];
    items[idx] = a.copyWith(
      status: AppointmentStatus.cancelled,
      cancelledBy: _store.userId,
    );
    await _store.saveAppointments(items);
    // 撤掉这条预约排过的提醒，否则取消了还会响。
    for (final int minutes in AppointmentRules.reminderOffsets) {
      await notif.NotificationService.instance
          .cancel(AppointmentRules.notificationIdFor(a.id, minutes));
    }
    state = AsyncData(_withAppointments(current, items));
    return true;
  }

  ReachlyData _withAppointments(ReachlyData base, List<Appointment> items) {
    return ReachlyData(
      stats: base.stats,
      friends: base.friends,
      quests: base.quests,
      achievements: base.achievements,
      progress: base.progress,
      questProgress: base.questProgress,
      unlocked: base.unlocked,
      achievementProgress: base.achievementProgress,
      counters: base.counters,
      callHistory: base.callHistory,
      challenge: base.challenge,
      challengeClaimed: base.challengeClaimed,
      shopItems: base.shopItems,
      ownedItems: base.ownedItems,
      equipped: base.equipped,
      appointments: items,
    );
  }

  /// 购买装扮（§13.5.3）。
  ///
  /// **先发货再扣款**：SharedPreferences 没有事务，两步之间理论上可能中断。
  /// 顺序选「先写 inventory 再写余额」——最坏情况是用户白得一件，
  /// 反过来则是付了钱没东西，那才是不能接受的。
  Future<PurchaseOutcome> buyShopItem(String itemId) async {
    final ReachlyData current = state.requireValue;
    final ShopItem? item =
        current.shopItems.where((i) => i.id == itemId).firstOrNull;
    if (item == null) return PurchaseOutcome.unknownItem;
    if (current.ownedItems.contains(itemId)) {
      return PurchaseOutcome.alreadyOwned;
    }
    if (current.level < item.minLevel) return PurchaseOutcome.levelLocked;
    if (current.stats.emberBalance < item.price) {
      return PurchaseOutcome.insufficientEmber;
    }

    final Set<String> owned = <String>{...current.ownedItems, itemId};
    await _store.saveOwnedItems(owned);
    final UserStats stats = current.stats.copyWith(
      emberBalance: current.stats.emberBalance - item.price,
    );
    await _store.saveStats(stats);

    // 该槽位还没装备过就自动装上，省掉「买了还要再点一次」。
    final Map<String, String> equipped = <String, String>{...current.equipped};
    equipped.putIfAbsent(shopSlotKey(item.slot), () => itemId);
    if (equipped[shopSlotKey(item.slot)] == itemId) {
      await _store.saveEquipped(equipped);
    }

    state = AsyncData(_withShop(current, stats: stats, owned: owned, equipped: equipped));
    return PurchaseOutcome.success;
  }

  /// 装备一件已购买的装扮（同槽位互斥）。
  Future<bool> equipShopItem(String itemId) async {
    final ReachlyData current = state.requireValue;
    final ShopItem? item =
        current.shopItems.where((i) => i.id == itemId).firstOrNull;
    if (item == null || !current.ownedItems.contains(itemId)) return false;
    final Map<String, String> equipped = <String, String>{...current.equipped};
    equipped[shopSlotKey(item.slot)] = itemId;
    await _store.saveEquipped(equipped);
    state = AsyncData(_withShop(current, equipped: equipped));
    return true;
  }

  ReachlyData _withShop(
    ReachlyData base, {
    UserStats? stats,
    Set<String>? owned,
    Map<String, String>? equipped,
  }) {
    return ReachlyData(
      stats: stats ?? base.stats,
      friends: base.friends,
      quests: base.quests,
      achievements: base.achievements,
      progress: base.progress,
      questProgress: base.questProgress,
      unlocked: base.unlocked,
      achievementProgress: base.achievementProgress,
      counters: base.counters,
      callHistory: base.callHistory,
      challenge: base.challenge,
      challengeClaimed: base.challengeClaimed,
      shopItems: base.shopItems,
      ownedItems: owned ?? base.ownedItems,
      equipped: equipped ?? base.equipped,
    );
  }

  /// 领取本周挑战的完成奖励（§13.5.1）。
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

  /// 记录一次未通过判定的通话（不计任务，但留下历史）。
  ///
  /// ⚠️ **这里刻意不碰 `Friend.totalCallCount`。** 那个计数器的语义是
  /// 「累计**完成**的通话」，只在 [settleCall]（判定通过）里 +1。
  /// 若这里也 +1，「10 次通话升 Close Friend」就退化成
  /// 「接通即挂 10 次也能升级」—— 判定引擎那八步也就白做了。
  /// 历史照写：用户翻通话记录时应该看得到自己打过、只是没算数。
  Future<void> logFailedCall({
    required Friend friend,
    required CallJudgement judgement,
  }) async {
    await _store.appendCallHistory(
      CallHistoryEntry(
        friendId: friend.id,
        friendName: friend.name,
        durationSec: judgement.durationSec,
        startedAt: DateTime.now(),
        mediaType: judgement.mediaType.name,
        passed: false,
        // 把那句原因一起存下来：Recent 列表要显示「为什么没算数」，
        // 否则用户看到一条 0:00 只会以为记录坏了。
        failReason: judgement.failReason,
      ),
      passed: false,
    );
    final ReachlyData current = state.requireValue;
    // ★ 关系进度与判定成败**解耦**：这次没通过任务判定（时长不够 / 摄像头没开），
    // 但只要真的接通并聊了 ≥60 秒，就仍然算「和他通过话」。
    //
    // 以前这里什么都不做，于是「跟同一个人打了 10 通，等级纹丝不动」——
    // 因为能推进计数的只有判定通过的那条路径（每次要 5～10 分钟）。
    // 规则统一在 `BondRules.advance`，与成功路径同一份实现。
    final List<Friend> friends = BondRules.advance(
      friends: current.friends,
      friend: friend,
      durationSec: judgement.durationSec,
      now: DateTime.now(),
    );
    state = AsyncData(ReachlyData(
      stats: current.stats,
      friends: friends,
      quests: current.quests,
      achievements: current.achievements,
      progress: current.progress,
      questProgress: current.questProgress,
      unlocked: current.unlocked,
      achievementProgress: current.achievementProgress,
      counters: current.counters,
      callHistory: _store.callHistory,
    ));
  }

  /// 刷新（用于从设置页返回后同步）。
  Future<void> refresh() async {
    state = AsyncData(await build());
  }

  bool _isStreakAdvance(Quest quest, DateTime now) {
    if (quest.period != QuestPeriod.daily || !quest.streakEligible) return false;
    final String today = _dateKey(now);
    if (_store.lastMainQuestDate == today) return false;
    return true;
  }

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// 当前通话会话状态（CallSetup → IncomingCall → ActiveCall → Summary 的传递）。
///
/// 同时承载 RTC 的信令信息：[channelId] 与 [localUid] / [peerUid]。
/// 没有服务端下发信令，频道名由发起方在 [CallSessionNotifier.start] 生成一次，
/// 后续接听流程复用同一个值 —— 两端各算一次必然对不上，表现为「都加入成功
/// 但互相看不见」。
class CallSession {
  const CallSession({
    required this.quest,
    required this.friend,
    required this.mediaType,
    required this.channelId,
    required this.localUid,
    required this.peerUid,
    this.callId = '',
    this.isCaller = true,
  });

  final Quest quest;
  final Friend friend;
  final CallMediaType mediaType;

  /// Agora 频道名。一次通话内不变。
  final String channelId;

  /// 本端在频道内的 uid。
  final int localUid;

  /// 对端 uid（由主叫算好后经信令文档下发；两端一致）。
  final int peerUid;

  /// 本次通话的信令文档 id（`calls/{callId}`）。空串表示纯本地会话
  /// （离线演练场景）—— 此时不做任何信令读写。
  final String callId;

  /// 我是主叫还是被叫。决定来电页显示「Calling…」还是「Incoming call」、
  /// 也决定挂断时写 `cancelled` 还是 `ended`。
  final bool isCaller;

  RtcMediaProfile get mediaProfile => mediaType == CallMediaType.voice
      ? RtcMediaProfile.audioOnly
      : RtcMediaProfile.audioVideo;

  /// 换了 uid 的新会话（只在 `localUid` 上不同，其余原样保留）。
  ///
  /// [`localUid`] 为什么会被改写：uid 必须在**真正入会的那一刻**由入会方
  /// 现场生成（原因见 `rtc_service.dart` 的 `LocalUidFactory`）。会话构造
  /// 发生在更早的页面，那时还没有引擎，所以先填一个占位；入会成功后
  /// 用这个副本把真实值写回来，保证 UI 与引擎读的是同一个数。
  CallSession withLocalUid(int uid) => CallSession(
        quest: quest,
        friend: friend,
        mediaType: mediaType,
        channelId: channelId,
        localUid: uid,
        peerUid: peerUid,
        callId: callId,
        isCaller: isCaller,
      );

  /// 换了 `peerUid` 的新会话（其余原样保留）。
  CallSession withPeerUid(int uid) => CallSession(
        quest: quest,
        friend: friend,
        mediaType: mediaType,
        channelId: channelId,
        localUid: localUid,
        peerUid: uid,
        callId: callId,
        isCaller: isCaller,
      );

  CallSession copyWith({CallMediaType? mediaType}) => CallSession(
        quest: quest,
        friend: friend,
        mediaType: mediaType ?? this.mediaType,
        channelId: channelId,
        localUid: localUid,
        peerUid: peerUid,
        callId: callId,
        isCaller: isCaller,
      );
}

final NotifierProvider<CallSessionNotifier, CallSession?> callSessionProvider =
    NotifierProvider<CallSessionNotifier, CallSession?>(
  CallSessionNotifier.new,
);

class CallSessionNotifier extends Notifier<CallSession?> {
  @override
  CallSession? build() => null;

  /// 构造主叫侧会话。
  ///
  /// [callId] 应当**在这里一次性给全**，而不是构造完再 `bindCallId` 补上。
  ///
  /// 曾经的做法是「先 `start()` 建会话、等 `placeCall` 的网络往返回来、
  /// 再 `bindCallId(callId)`」—— 中间存在一个**「会话已存在但 callId 为空」
  /// 的窗口**，且窗口长度是一次网络往返。这个窗口里只要页面重建
  /// （浏览器刷新、热重载、切后台被系统回收），会话就永久缺 callId，
  /// 于是 `_watchCallDoc` 被空值守卫挡掉、永远不订阅 `calls/{callId}`，
  /// 表现是「对端挂断、本端不退出」。
  ///
  /// 保留 [bindCallId] 是为了兼容「确实只能在建会话之后才知道 callId」
  /// 的调用路径；但主叫这条链路能提前生成 id，就该提前给全。
  void start({
    required Quest quest,
    required Friend friend,
    CallMediaType? mediaType,
    String? callId,
  }) {
    final String selfId = ref.read(sessionProvider).userId;
    // 双方的「关系标识」。
    //
    // 优先用**位置无关的 pairId**（两个 uid 排序后拼接）—— 它才是这段关系
    // 真正的共享标识，两端算出的值一定相同。
    //
    // 退化路径：`friend.id` 是本地假好友 id（`f_mia` 之类）或对方 uid 缺失时
    // 无法构造 pairId，只能单边用自己的 id —— 这种通话注定不通，但至少
    // 不会崩，且频道名仍是合法的（UI 会显示对方名字，用户能看出问题）。
    final String relationshipId = friend.id.isEmpty
        ? 'anon'
        : _relationshipId(selfId, friend.id);
    state = CallSession(
      quest: quest,
      friend: friend,
      mediaType: mediaType ?? CallMediaType.video,
      // 频道名只用「这段关系」推导：两端算出的值一致。
      // **不要把自己的 userId 拼进去** —— 两端 userId 不同，
      // 会导致各进一个频道、互相看不见（详见 buildChannelId 注释）。
      channelId: buildChannelId(friendId: relationshipId),
      // uid 在这里只是**占位**，通话页入会那一刻会换成引擎现场生成的随机值
      // （见 `CallSessionNotifier.setLocalUid`）。
      //
      // 曾经这里用「双方对称哈希各算一次」并断言「我算出的 peerUid 恰好等于
      // 对端算出的 localUid」—— 那条假设在多标签页/输入不对称时会崩，
      // 两个 uid 撞成同一个值，后进者把先进者顶掉，表现是「只看得到自己」。
      // uid 不该被推导：谁入会谁生成。
      localUid: 0,
      peerUid: 0,
      // 一次给全：允许调用方在构造时就把 callId 带上，
      // 避免「先建会话、后补 id」留下的半成品窗口（见方法注释）。
      callId: callId ?? '',
      isCaller: true,
    );
  }

  /// 由**来电信令文档**构造会话（被叫侧）。
  ///
  /// `channelId` **读自文档**，一个字都不本地推导 —— 两端各推一次的代价
  /// 这个项目已经付过一次（「都入会成功但互相看不见」）。频道名必须两端
  /// 完全一致，没有第二个可信来源。
  ///
  /// `localUid` 同样置 0 交给通话页现场生成，理由见 [start] 的注释。
  /// 文档里的 `callerRtcUid` / `calleeRtcUid` 只在**诊断面板**里显示，
  /// 不参与实际入会 —— 那是对方声明过的值，不是本端引擎的约束。
  ///
  /// [quest] 用主任务兜底：被叫的任务进度本来就是主叫那边判定的事，
  /// 被叫只需要知道「为了什么在聊」。没有主任务时用临时任务占位，
  /// 保证界面不空。用 [CallSession.isCaller] = false 区分方向。
  void fromSignal({
    required CallSignal signal,
    required Quest? quest,
    required Quest fallbackQuest,
  }) {
    final String selfId = ref.read(sessionProvider).userId;
    final bool iAmCaller = signal.callerId == selfId;
    final String peerId = signal.peerIdOf(selfId);
    final String peerName = signal.peerNameOf(selfId);

    state = CallSession(
      quest: quest ?? fallbackQuest,
      friend: Friend(
        id: peerId,
        name: peerName,
        bondLevel: BondLevel.acquaintance,
        bondScore: 0,
        status: PresenceStatus.online,
        tags: const <String>[],
      ),
      mediaType: signal.isVideo ? CallMediaType.video : CallMediaType.voice,
      channelId: signal.channelId,
      // 交给通话页现场生成。**不要用文档里的值**：那是对方声明的，
      // 对本端引擎没有约束力；而「本端以为自己是谁」一旦和引擎实际
      // 分配的不一致，自视图就会绑到一块空的画布上。
      localUid: 0,
      // 对端声明过的 uid，仅供诊断面板显示「对方说过它用什么号」。
      peerUid: iAmCaller ? signal.calleeRtcUid : signal.callerRtcUid,
      callId: signal.callId,
      isCaller: iAmCaller,
    );
  }

  /// 两端一致的「关系标识」。
  ///
  /// 把两个 uid 排序后拼接 —— 不排序的话 A 得到 `A_B`、B 得到 `B_A`，
  /// 两端各进一个频道，表现是「都加入成功但互相看不见」且零报错。
  static String _relationshipId(String selfId, String peerId) {
    if (selfId.isEmpty) return peerId;
    final List<String> pair = <String>[selfId, peerId]..sort();
    return '${pair[0]}_${pair[1]}';
  }

  void setMediaType(CallMediaType type) {
    final CallSession? current = state;
    if (current == null) return;
    state = current.copyWith(mediaType: type);
  }

  /// 入会成功后把引擎实际分配的本端 uid 写回会话。
  ///
  /// 为什么不直接改 `CallSession.localUid` 的初衷：会话里那个值是**占位**，
  /// 由 `start` / `fromSignal` 填的是「期望值」。真实值只有网关能定
  /// （`onJoinChannelSuccess` 的 `connection.localUid`）。不写回来的话，
  /// 自视图会拿期望值去绑实际以另一个 uid 入会的引擎，得到一块黑屏，
  /// 而界面上一切正常 —— 正是「只看得见自己」这个现象的一种成因。
  void setLocalUid(int uid) {
    final CallSession? current = state;
    if (current == null || uid <= 0 || current.localUid == uid) return;
    state = current.withLocalUid(uid);
  }

  /// 把对端回报的 uid 写进会话（诊断面板用）。
  ///
  /// ## 为什么需要它
  ///
  /// `peerUid` 现在**不能**靠本地推导（那正是「两端撞号」的旧 bug），只能
  /// 由对方入会成功后回报。时序上是「我先入会 → 对方后入会 → 对方回报」，
  /// 所以拿到会话的那一刻这个值必然是 0，要等信令文档更新才补上。
  ///
  /// 不做任何「自己算一个」的兜底：宁可显示 0（明确表示「还不知道」），
  /// 也不要显示一个**看起来像真的**猜测值 —— 排查时那比空值更有害。
  ///
  /// 注意它**只用于诊断展示**：渲染远端靠的是 `onUserJoined` 回调给的 uid，
  /// 与本字段无关。所以这里不写库、不影响通话。
  void setPeerUid(int uid) {
    final CallSession? current = state;
    if (current == null || uid <= 0 || current.peerUid == uid) return;
    state = current.withPeerUid(uid);
  }

  /// 把信令文档 id 绑到当前会话上。
  ///
  /// 拆成单独一步而不是让 [start] 直接接收 callId：`start` 要先用自己算出的
  /// `channelId` / uid 去**创建**信令文档，callId 是那次调用的输入而不是
  /// 输出。绑回来这一步只做「记下来」，不重新构造会话 ——
  /// 构造两遍会让 `localUid` 出现两个来源，而它们一旦不同，
  /// 表现就是「双方都入会成功但互相看不见」。
  void bindCallId(String callId) {
    final CallSession? current = state;
    if (current == null || callId.isEmpty) return;
    state = CallSession(
      quest: current.quest,
      friend: current.friend,
      mediaType: current.mediaType,
      channelId: current.channelId,
      localUid: current.localUid,
      peerUid: current.peerUid,
      callId: callId,
      isCaller: current.isCaller,
    );
  }

  void clear() => state = null;
}

/// 最近一次通话判定结果（供 Summary / Reward / Unlock 页读取）。
final NotifierProvider<CallResultNotifier, CallResult?> callResultProvider =
    NotifierProvider<CallResultNotifier, CallResult?>(CallResultNotifier.new);

class CallResult {
  const CallResult({
    required this.judgement,
    required this.reward,
    required this.newAchievements,
  });

  final CallJudgement judgement;
  final RewardOutcome reward;
  final List<Achievement> newAchievements;
}

class CallResultNotifier extends Notifier<CallResult?> {
  @override
  CallResult? build() => null;

  void set(CallResult result) => state = result;

  void clear() => state = null;
}

/// 通话刚结束时的落地状态。
///
/// ## 为什么需要它
///
/// 挂断现在**立刻**退出通话页（不再等结算写完），于是摘要页会在
/// 「结果还没算出来」时就被打开。摘要页原本只看 `callResultProvider`：
/// 拿到 null 就显示「No call to review / 你的上次通话记录已不可用」——
/// 这会把两种完全不同的情况误报成同一句「记录没了」：
///
///   - **正在算**：挂断方刚退过来，结算还在跑（一两秒）
///   - **本来就没有结果**：被叫方退出。被叫**不参与结算**（这通电话的
///     成败由主叫那次判定决定，见 `_finishFromPeer` 的注释），
///     所以它永远拿不到 `CallResult` —— 但用户刚挂掉一通电话，
///     看到「没有可回顾的通话」会以为通话历史丢了。
enum CallEndPhase {
  /// 没有正在进行的收尾（冷启动、或早就结束了）。
  idle,

  /// 挂断方：结算中。
  settling,

  /// 被叫方：对端结束了通话，本端不结算。
  peerEnded,
}

final NotifierProvider<CallEndPhaseNotifier, CallEndPhase> callEndPhaseProvider =
    NotifierProvider<CallEndPhaseNotifier, CallEndPhase>(
  CallEndPhaseNotifier.new,
);

class CallEndPhaseNotifier extends Notifier<CallEndPhase> {
  @override
  CallEndPhase build() => CallEndPhase.idle;

  void beginSettling() => state = CallEndPhase.settling;

  void markPeerEnded() => state = CallEndPhase.peerEnded;

  void reset() => state = CallEndPhase.idle;
}

/// RTC 服务 Provider。
///
/// 实例由 `main()` 装配进 [RtcServiceRegistry]（那里才拿得到 `Env.agoraAppId`
/// 与平台判断），这里只做转发。用 `Provider` 而不是 `StateProvider`：
/// 引擎生命周期由通话页的 `initState`/`dispose` 驱动，Provider 只提供句柄。
final Provider<RtcService> rtcServiceProvider = Provider<RtcService>(
  (ref) => RtcServiceRegistry.instance,
);

/// 可渲染视频的服务句柄。引擎不可用（no-op）时为 null，UI 据此退回头像占位。
final Provider<RtcVideoRenderable?> rtcVideoProvider =
    Provider<RtcVideoRenderable?>((ref) {
  // 判型目标与 RtcService 无继承关系，直接判不会提升类型；
  // 先落到 Object 上再 `is`，true 分支即得 RtcVideoRenderable。
  final Object service = ref.watch(rtcServiceProvider);
  // AgoraRtcService（原生）与 WebSdkRtcService（Web）都同时实现
  // RtcService 与 RtcVideoRenderable；NoopRtcService 只实现前者，
  // 此处自然为 null。
  // **判据必须是接口而不是具体类型** —— Web 端装配的是 WebSdkRtcService，
  // 判具体类型会把它误判成不可用，远端画面永远停在占位头像上。
  return service is RtcVideoRenderable ? service : null;
});

/// 来电监听：把「指向我的、仍在响铃的通话」暴露成一个可 watch 的流。
///
/// ## 为什么要挂在**全局**（`MaterialApp.builder`）而不是某个页面
///
/// 来电是**跨页面**事件：用户可能停在今日页、好友页、成就页 —— 甚至
/// 没打开任何通话相关页面。若把监听放在某个 `GoRoute` 的页面里，
/// 只有访问那个页面时才会建立订阅，来电就「听不到」。
/// 所以订阅挂在根组件的 builder 上，任何页面之上都能触发。
///
/// ## 为什么这里就判「登录」
///
/// 用户的要求是「只能在登录后才能接到电话」。未登录时 `uid` 为空，
/// 这里直接返回空流，**连 Firestore 订阅都不建立** —— 注册都不注册，
/// 自然不可能收到任何来电（也省掉一个必然 403 的订阅）。
///
/// ## 为什么只订阅、不在这里做 UI
///
/// Provider 只负责把「有一通来电」这个事实暴露出去；
/// 弹什么、怎么弹（覆盖层 / 全屏路由）是 UI 层的决定。
/// 这样同一份数据可以既驱动覆盖层，又驱动通话中心的「未接来电」列表。
final StreamProvider<List<CallSignal>> incomingCallsProvider =
    StreamProvider<List<CallSignal>>((Ref ref) {
  final String uid = ref.watch(sessionProvider).userId;
  if (uid.isEmpty) return const Stream<List<CallSignal>>.empty();
  return CallSignalingService.watchIncoming(uid);
});

/// 我发起的、尚未被处理的那一通通话（供主叫侧「等待对方接听」使用）。
///
/// `family` 按 callId 缓存订阅：同一通电话在多个页面（来电过渡页、
/// 通话中页）读到的是**同一个** Stream 实例，不会每次重建都重新订阅
/// 一遍 Firestore —— 那既浪费配额，也会让瞬时状态闪烁。
final StreamProviderFamily<CallSignal?, String> outgoingCallProvider =
    StreamProvider.family<CallSignal?, String>((Ref ref, String callId) {
  final String uid = ref.watch(sessionProvider).userId;
  if (uid.isEmpty || callId.isEmpty) return Stream<CallSignal?>.value(null);
  return CallSignalingService.watchOutgoing(uid, callId);
});
