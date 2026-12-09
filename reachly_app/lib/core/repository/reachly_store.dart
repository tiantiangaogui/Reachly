import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/achievement.dart';
import '../models/active_slots.dart';
import '../models/friend.dart';
import '../models/appointment.dart';
import '../models/quest.dart';
import '../models/shop_item.dart';
import '../models/weekly_challenge.dart';
import '../models/report_entry.dart';
import '../models/talk_next_note.dart';
import '../models/user.dart';
import '../services/account_service.dart';
import 'firestore_sync.dart';

/// 本地持久化仓库 + 云端镜像。
///
/// 本地（SharedPreferences）是**唯一读源**，保证离线可用、冷启动不白屏；
/// 云端（`apps/reachly/...`）在每次写操作后异步同步，用于跨设备延续与备份。
/// 云端不可用时整条链路静默降级为纯本地，用户无感。
///
/// 键名统一 `reachly.` 前缀。
class ReachlyStore {
  ReachlyStore._(this._prefs, this._sync);

  final SharedPreferences _prefs;

  /// 云端同步器；未连上时为 null（纯本地模式）。
  FirestoreSync? _sync;

  FirestoreSync? get sync => _sync;

  bool get cloudEnabled => _sync != null;

  /// 尝试建立云端连接。失败不抛出 —— 应用照常以本地模式运行。
  ///
  /// [refresh] 供**登录之后**使用：那时 uid 变了，必须丢掉按旧 uid
  /// 建立的连接重来，否则后续写入会继续落到旧账号名下。
  Future<void> connectCloud({bool refresh = false}) async {
    if (refresh) _sync = null;
    _sync ??= await FirestoreSync.connect();
  }

  /// 断开云端连接（退出登录时调用）。下次登录会按新 uid 重连 ——
  /// 不断开的话，登出后仍有一个指向旧账号的连接对象活着。
  void disconnectCloud() {
    _sync = null;
  }

  static const String _kSignedIn = 'reachly.signed_in';
  static const String _kAgeVerified = 'reachly.age_verified';
  static const String _kPermissionsDone = 'reachly.permissions_done';
  static const String _kDisplayName = 'reachly.display_name';
  static const String _kUserId = 'reachly.user_id';
  static const String _kEmail = 'reachly.email';
  static const String _kInviteCode = 'reachly.invite_code';
  static const String _kAvatarUrl = 'reachly.avatar_url';
  static const String _kStats = 'reachly.stats';
  static const String _kFriends = 'reachly.friends';
  static const String _kQuestProgress = 'reachly.quest_progress';
  static const String _kCallHistory = 'reachly.call_history';

  /// 本地通话历史保留条数。
  ///
  /// ## 从 30 提到 200
  ///
  /// 30 条对「Calls → Recent」太少了：它既是那个列表的数据源，又是
  /// 唯一的本地历史。打得勤的用户两三天就把窗口滚完，
  /// 列表看起来「数据很有限」。
  ///
  /// 为什么不做成「无限」：这是整段 JSON 存在 SharedPreferences 里的，
  /// 每次读写都要全量解析。200 条按每条约 120 字节算不到 25 KB，
  /// 读写代价可忽略；不设上限则会在重度用户那里无限增长。
  ///
  /// ⚠️ 这个常量**只用于展示用的历史**。任何「累计次数」类的判据
  /// 都不许数它（历史是被截断的窗口）—— 见 `Friend.totalCallCount`。
  static const int _kCallHistoryLimit = 200;
  static const String _kAchievementProgress = 'reachly.achievement_progress';

  /// 已经发过「每周挑战完成奖励」的 weekKey（形如 `2026-W49`）。
  /// 只记键、不记明细：完成度本身由 questProgress 派生，这里只防重复发奖。
  static const String _kChallengeClaimed = 'reachly.challenge_claimed';

  /// 已购买的装扮 id（买断制，永久拥有）。
  static const String _kShopOwned = 'reachly.shop_owned';

  /// 已装备：slotKey → itemId（每个槽位一件）。
  static const String _kShopEquipped = 'reachly.shop_equipped';

  /// 预约（§13.5.4）。本地权威，云端仅备份。
  static const String _kAppointments = 'reachly.appointments';

  /// 关系里程碑：friendId → [{id, at}]（幂等键是 (friendId, milestoneId)）。
  static const String _kBondMilestones = 'reachly.bond_milestones';
  static const String _kUnlockedAchievements = 'reachly.unlocked_achievements';
  static const String _kRateLimits = 'reachly.rate_limits';
  static const String _kTodayQuests = 'reachly.today_quests';
  static const String _kYesterdayMainQuestDone = 'reachly.last_main_quest_date';
  static const String _kNotifyEnabled = 'reachly.notify_enabled';
  static const String _kDoNotDisturb = 'reachly.do_not_disturb';
  static const String _kDiscoverable = 'reachly.discoverable';
  static const String _kLocaleCode = 'reachly.locale';

  /// 性别：`female` / `male` / 空（还没选）。
  static const String _kGender = 'reachly.gender';

  /// 对外展示的用户 ID（`L1234567` / `M1234567`）。生成后不可修改。
  static const String _kPublicId = 'reachly.public_id';
  static const String _kShowCallDiagnostics = 'reachly.show_call_diagnostics';
  static const String _kActiveSlots = 'reachly.active_slots';
  static const String _kReports = 'reachly.reports';
  static const String _kTalkNextNotes = 'reachly.talk_next_notes';
  static const String _kTermsVersion = 'reachly.terms_version';
  static const String _kTermsAcceptedAt = 'reachly.terms_accepted_at';

  /// 「下次聊聊」最多条数 —— 首页小抄，不是笔记库。
  static const int talkNextNotesLimit = 8;

  static Future<ReachlyStore> open() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final ReachlyStore store = ReachlyStore._(prefs, null);
    // 迁移：清掉早期版本种进去的假好友（f_mia 那批），否则老用户升级后
    // 列表里会一直躺着 5 个永远拨不通的「好友」。
    await store.purgeFakeFriends();
    return store;
  }

  // ── 会话状态 ────────────────────────────────────────────
  bool get signedIn => _prefs.getBool(_kSignedIn) ?? false;
  Future<void> setSignedIn(bool value) => _prefs.setBool(_kSignedIn, value);

  bool get ageVerified => _prefs.getBool(_kAgeVerified) ?? false;
  Future<void> setAgeVerified(bool value) => _prefs.setBool(_kAgeVerified, value);

  bool get permissionsDone => _prefs.getBool(_kPermissionsDone) ?? false;
  Future<void> setPermissionsDone(bool value) =>
      _prefs.setBool(_kPermissionsDone, value);

  String get displayName => _prefs.getString(_kDisplayName) ?? '';
  Future<void> setDisplayName(String value) =>
      _prefs.setString(_kDisplayName, value);

  String get userId => _prefs.getString(_kUserId) ?? '';
  Future<void> setUserId(String value) => _prefs.setString(_kUserId, value);

  String get email => _prefs.getString(_kEmail) ?? '';
  Future<void> setEmail(String value) => _prefs.setString(_kEmail, value);

  /// 我的邀请码。本地留一份是为了冷启动时立刻能显示、不必等网络往返。
  String get inviteCode => _prefs.getString(_kInviteCode) ?? '';
  Future<void> setInviteCode(String value) =>
      _prefs.setString(_kInviteCode, value);

  /// 我的头像地址（Cloudinary）。
  ///
  /// 与 [inviteCode] 同样的理由留一份本地：冷启动第一帧就能画出来，
  /// 不必等一次网络往返 —— 否则每次打开个人页头像都会「闪一下」。
  /// 权威副本仍在 `users/{uid}`；这里只是缓存，云端返回非空值时才覆盖。
  String get avatarUrl => _prefs.getString(_kAvatarUrl) ?? '';
  Future<void> setAvatarUrl(String value) =>
      _prefs.setString(_kAvatarUrl, value);

  bool get notifyEnabled => _prefs.getBool(_kNotifyEnabled) ?? true;
  Future<void> setNotifyEnabled(bool value) =>
      _prefs.setBool(_kNotifyEnabled, value);

  bool get doNotDisturb => _prefs.getBool(_kDoNotDisturb) ?? true;
  Future<void> setDoNotDisturb(bool value) =>
      _prefs.setBool(_kDoNotDisturb, value);

  /// 是否允许自己出现在 Friends ▸ Online 列表里（默认开）。
  ///
  /// 在线目录只放昵称 / 头像 / 心跳，但"默认就能被其他用户看到"对 13+
  /// 产品仍然需要 opt-out —— 这个开关就是那个出口。关掉后：
  ///   1. 本地记住，下次启动仍为关；
  ///   2. 立刻改写目录文档的 `discoverable` 字段，不必等下一次心跳。
  bool get discoverable => _prefs.getBool(_kDiscoverable) ?? true;
  Future<void> setDiscoverable(bool value) =>
      _prefs.setBool(_kDiscoverable, value);

  /// 界面语言：空串表示跟随系统，其余存 `zh_Hant` / `es_419` 这类标签。
  String get localeCode => _prefs.getString(_kLocaleCode) ?? '';
  Future<void> setLocaleCode(String value) => _prefs.setString(_kLocaleCode, value);

  /// 性别：`female` / `male`，空串表示还没选过。
  ///
  /// 只用来决定对外 ID 的前缀（L / M），选定后随档案一起写云端，
  /// 本地这份是冷启动立刻能画出 ID 的缓存。
  String get gender => _prefs.getString(_kGender) ?? '';
  Future<void> setGender(String value) => _prefs.setString(_kGender, value);

  /// 对外展示的用户 ID。空串表示尚未生成。
  String get publicId => _prefs.getString(_kPublicId) ?? '';
  Future<void> setPublicId(String value) =>
      _prefs.setString(_kPublicId, value);

  /// 通话页左下角那块文字诊断面板是否显示。
  ///
  /// **默认 false** —— 它是一块给排查用的技术信息（本端/远端 uid、频道名、
  /// 连接状态、错误），对普通用户是噪音，也盖住画面。
  /// 排障时到「设置 → Call diagnostics」打开即可，值会持久化。
  bool get showCallDiagnostics =>
      _prefs.getBool(_kShowCallDiagnostics) ?? false;
  Future<void> setShowCallDiagnostics(bool value) =>
      _prefs.setBool(_kShowCallDiagnostics, value);

  /// 我自己的活跃档位（逗号分隔的档位 key，空串＝没设）。
  ///
  /// 存字符串而不是存 5 个 bool：档位集合将来加减时不用迁移，
  /// 而且它要被原样写进 `friendships` 文档给好友读 —— 一个字符串
  /// 比一组字段好传。解析交给 `ActiveSlots.parse`。
  String get activeSlots => _prefs.getString(_kActiveSlots) ?? '';
  Future<void> setActiveSlots(String value) =>
      _prefs.setString(_kActiveSlots, value);

  // ── 法律条款同意 ────────────────────────────────────────
  ///
  /// 存的是**用户接受的那一版版本号**，不是一个 bool。
  ///
  /// 这是刻意的：条款更新后必须重新取得同意，而 bool 表达不了「同意的是哪一版」。
  /// 用版本号比较，`kLegalVersion` 一改，老用户的记录自动不再匹配 ——
  /// 重取同意这件事不需要任何人记得去改代码。
  String get termsVersion => _prefs.getString(_kTermsVersion) ?? '';

  int get termsAcceptedAt => _prefs.getInt(_kTermsAcceptedAt) ?? 0;

  Future<void> setTermsConsent(String version) async {
    await _prefs.setString(_kTermsVersion, version);
    await _prefs.setInt(
      _kTermsAcceptedAt,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  UserProfile get profile => UserProfile(
        id: userId.isEmpty ? 'local-user' : userId,
        displayName: displayName.isEmpty ? 'Friend' : displayName,
        avatarUrl: avatarUrl,
      );

  // ── 模板数据（assets）──────────────────────────────────
  Future<List<Quest>> loadQuestTemplates() async {
    final String raw = await rootBundle.loadString('assets/config/tasks.json');
    final Map<String, dynamic> json = jsonDecode(raw) as Map<String, dynamic>;
    final List<dynamic> list = json['quests'] as List<dynamic>;
    return list
        .map((e) => Quest.fromJson(e as Map<String, dynamic>))
        .where((q) => q.enabled)
        .toList();
  }

  /// 本周挑战配置（`assets/config/weekly_challenges.json`）。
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
      (_prefs.getStringList(_kChallengeClaimed) ?? const <String>[]).toSet();

  Future<void> markChallengeClaimed(String weekKey) async {
    final Set<String> weeks = challengeClaimedWeeks..add(weekKey);
    await _prefs.setStringList(_kChallengeClaimed, weeks.toList());
  }

  /// 商店目录（`assets/config/shop_items.json`）。
  Future<List<ShopItem>> loadShopCatalog() async {
    try {
      final String raw =
          await rootBundle.loadString('assets/config/shop_items.json');
      final Map<String, dynamic> json =
          jsonDecode(raw) as Map<String, dynamic>;
      return ((json['items'] as List?) ?? const [])
          .map((e) => ShopItem.fromJson((e as Map).cast<String, dynamic>()))
          .whereType<ShopItem>()
          .toList();
    } catch (_) {
      // 目录缺失时商店显示为空，不影响其它页面。
      return const <ShopItem>[];
    }
  }

  Set<String> get ownedItems =>
      (_prefs.getStringList(_kShopOwned) ?? const <String>[]).toSet();

  Future<void> saveOwnedItems(Set<String> ids) async {
    await _prefs.setStringList(_kShopOwned, ids.toList());
  }

  Map<String, String> get equippedItems {
    final String? raw = _prefs.getString(_kShopEquipped);
    if (raw == null) return <String, String>{};
    final Map<String, dynamic> json =
        (jsonDecode(raw) as Map).cast<String, dynamic>();
    return json.map((k, v) => MapEntry(k, v.toString()));
  }

  Future<void> saveEquipped(Map<String, String> equipped) async {
    await _prefs.setString(_kShopEquipped, jsonEncode(equipped));
  }

  /// 已解锁的里程碑：friendId → 里程碑 id 列表。
  Map<String, List<String>> get bondMilestones {
    final String? raw = _prefs.getString(_kBondMilestones);
    if (raw == null) return <String, List<String>>{};
    final Map<String, dynamic> json =
        (jsonDecode(raw) as Map).cast<String, dynamic>();
    return json.map(
      (k, v) => MapEntry(k, (v as List).map((e) => e.toString()).toList()),
    );
  }

  Future<void> saveBondMilestones(Map<String, List<String>> data) async {
    await _prefs.setString(_kBondMilestones, jsonEncode(data));
  }

  List<Appointment> get appointments {
    final String? raw = _prefs.getString(_kAppointments);
    if (raw == null) return const <Appointment>[];
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Appointment.fromJson((e as Map).cast<String, dynamic>()))
        .whereType<Appointment>()
        .toList();
  }

  Future<void> saveAppointments(List<Appointment> items) async {
    await _prefs.setString(
      _kAppointments,
      jsonEncode(items.map((a) => a.toJson()).toList()),
    );
  }

  Future<List<Achievement>> loadAchievementTemplates() async {
    final String raw =
        await rootBundle.loadString('assets/config/achievements.json');
    final Map<String, dynamic> json = jsonDecode(raw) as Map<String, dynamic>;
    final List<dynamic> list = json['achievements'] as List<dynamic>;
    return list
        .map((e) => Achievement.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ── 统计数据 ────────────────────────────────────────────
  UserStats get stats {
    final String? raw = _prefs.getString(_kStats);
    if (raw == null) return UserStats.empty;
    return _statsFromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveStats(UserStats stats) async {
    await _prefs.setString(_kStats, jsonEncode(_statsToJson(stats)));
    // 云端镜像：fire-and-forget，失败不影响本地。
    unawaited(_sync?.pushStats(stats));
  }

  // ── 好友 ────────────────────────────────────────────────
  /// 好友列表。
  ///
  /// **首次为空时不再种入假好友**。早期为了走通 UI 一次性种过
  /// `f_mia / f_jake / f_tom / f_alex / f_emma`，那批数据会污染真实场景：
  /// 用户明明一个好友都没加，列表里却躺着 5 个人，而且这 5 个「好友」
  /// 的 id 是本地常量，永远不可能和真实 uid 对上，拨过去必然不通。
  ///
  /// 现在的语义是「本地为空 = 真的没有好友」，云端拉取由
  /// `ReachlyDataNotifier` 在 build 之后异步补（那里能 await）。
  List<Friend> get friends {
    final String? raw = _prefs.getString(_kFriends);
    if (raw == null || raw.isEmpty) return const <Friend>[];
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => _friendFromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// 清掉历史版本留下的假好友种子（只在识别到那批固定 id 时生效）。
  ///
  /// 老用户的 SharedPreferences 里已经躺着这批数据，光改 [friends] 的
  /// 默认值不会让它们消失 —— 得主动迁一次。
  Future<void> purgeFakeFriends() async {
    const Set<String> legacySeeds = {
      'f_mia',
      'f_jake',
      'f_tom',
      'f_alex',
      'f_emma',
    };
    final List<Friend> current = friends;
    if (current.isEmpty) return;
    final bool allSeeds =
        current.every((Friend f) => legacySeeds.contains(f.id));
    if (!allSeeds) return;
    await _prefs.remove(_kFriends);
  }

  /// 覆盖写入好友列表（真实好友关系从云端拉回后用这个落盘）。
  ///
  /// 与 [saveFriends] 的区别：这个**不推云端**。它写的是云端推下来的结果，
  /// 再推回去就是无意义的回声写，还会把 `bondScore` 等本地字段覆盖掉。
  Future<void> overwriteFriendsLocally(List<Friend> friends) async {
    await _prefs.setString(
      _kFriends,
      jsonEncode(friends.map(_friendToJson).toList()),
    );
  }

  /// 本地好友列表落盘（Bond 进度等本地判定结果）。
  ///
  /// **不推云端**。好友关系（谁和谁是好友）的权威在云端
  /// `friendships/{pairId}`，由 `AccountService.addFriendByCode` /
  /// `removeFriend` 负责写；本地这份只承载 Bond 分数、通话时间等
  /// 客户端自己算出来的字段。
  ///
  /// 早期实现这里会调 `_sync.pushFriends`，把整份列表写进
  /// `users/{uid}/friends` 子集合 —— 那条路径已被规则 fail-closed 拒绝，
  /// 且是单向模型（撑不起互拨），已整体移除。
  Future<void> saveFriends(List<Friend> friends) async {
    await _prefs.setString(
      _kFriends,
      jsonEncode(friends.map(_friendToJson).toList()),
    );
  }

  // ── 任务进度 ────────────────────────────────────────────
  Map<String, QuestProgress> get questProgress {
    final String? raw = _prefs.getString(_kQuestProgress);
    if (raw == null || raw.isEmpty) return {};
    final Map<String, dynamic> map = jsonDecode(raw) as Map<String, dynamic>;
    return map.map((k, v) => MapEntry(
          k,
          _progressFromJson(v as Map<String, dynamic>),
        ));
  }

  Future<void> saveQuestProgress(Map<String, QuestProgress> progress) async {
    await _prefs.setString(
      _kQuestProgress,
      jsonEncode(progress.map((k, v) => MapEntry(k, _progressToJson(v)))),
    );
    if (_sync == null) return;
    for (final QuestProgress p in progress.values) {
      unawaited(_sync!.pushQuestProgress(p, _periodKey(p.periodStart)));
    }
  }

  /// 周期键：用进度记录自带的 `periodStart`，而不是「今天」。
  ///
  /// 之前统一用 `_dateKey(now)`，导致周任务/月任务也按当天日期生成文档 id
  /// —— 周任务每天换一个新文档，「本周累计」永远从 0 开始；月任务同理。
  /// `periodStart` 由 `QuestGenerator.periodStart(period, now)` 按周期
  /// 归一化（周一 / 每月 1 号 / 当天零点），天然就是稳定的周期标识。
  static String _periodKey(DateTime periodStart) => _dateKey(periodStart);

  /// 今日生成的任务 id 列表（按周期滚动失效）。
  List<String> get todayQuestIds {
    final String? raw = _prefs.getString(_kTodayQuests);
    if (raw == null || raw.isEmpty) return [];
    final Map<String, dynamic> map = jsonDecode(raw) as Map<String, dynamic>;
    if (map['date'] != _dateKey(DateTime.now())) return [];
    return (map['ids'] as List<dynamic>).cast<String>();
  }

  Future<void> saveTodayQuestIds(List<String> ids) => _prefs.setString(
        _kTodayQuests,
        jsonEncode({'date': _dateKey(DateTime.now()), 'ids': ids}),
      );

  // ── 成就 ────────────────────────────────────────────────
  Map<String, int> get achievementProgress {
    final String? raw = _prefs.getString(_kAchievementProgress);
    if (raw == null || raw.isEmpty) return {};
    final Map<String, dynamic> map = jsonDecode(raw) as Map<String, dynamic>;
    return map.map((k, v) => MapEntry(k, (v as num).toInt()));
  }

  Future<void> saveAchievementProgress(Map<String, int> progress) async {
    await _prefs.setString(_kAchievementProgress, jsonEncode(progress));
    unawaited(_sync?.pushAchievementProgress(progress));
  }

  Set<String> get unlockedAchievements {
    return (_prefs.getStringList(_kUnlockedAchievements) ?? const []).toSet();
  }

  Future<void> saveUnlockedAchievements(Set<String> codes) async {
    await _prefs.setStringList(_kUnlockedAchievements, codes.toList());
    unawaited(_sync?.pushUnlocked(codes));
  }

  // ── 频控 ────────────────────────────────────────────────
  RateLimitCounters get rateLimits {
    final String? raw = _prefs.getString(_kRateLimits);
    if (raw == null || raw.isEmpty) return RateLimitCounters.empty;
    final Map<String, dynamic> map = jsonDecode(raw) as Map<String, dynamic>;
    if (map['date'] != _dateKey(DateTime.now())) {
      return RateLimitCounters.empty;
    }
    return RateLimitCounters(
      pairDaily:
          (map['pairDaily'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, (v as num).toInt())),
      pairWeekly:
          (map['pairWeekly'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, (v as num).toInt())),
      userDailyQuests: (map['userDailyQuests'] as num?)?.toInt() ?? 0,
      userWeeklyQuests: (map['userWeeklyQuests'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> saveRateLimits(RateLimitCounters counters) async {
    await _prefs.setString(
      _kRateLimits,
      jsonEncode({
        'date': _dateKey(DateTime.now()),
        'pairDaily': counters.pairDaily,
        'pairWeekly': counters.pairWeekly,
        'userDailyQuests': counters.userDailyQuests,
        'userWeeklyQuests': counters.userWeeklyQuests,
      }),
    );
    unawaited(_sync?.pushCounters(counters, _dateKey(DateTime.now())));
  }

  // ── 举报与屏蔽 ──────────────────────────────────────────
  /// 举报记录（含「同时屏蔽」的那些）。
  ///
  /// **只存本地**。云端写入需要 `apps/reachly/reports` 这条路径，
  /// 而规则是对未列出的集合 fail-closed 的 —— 没部署规则前写过去只会
  /// 被静默拒绝，那样「举报成功」反而变成新的假动作。
  /// 因此这一版只承诺本地能兑现的事：屏蔽真的生效（见 `CallOverlay`
  /// 的来电拦截），举报原因作为记录留在这台设备上。
  List<ReportEntry> get reports {
    final String? raw = _prefs.getString(_kReports);
    if (raw == null || raw.isEmpty) return const <ReportEntry>[];
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => ReportEntry.fromJson(e as Map<String, dynamic>))
        .whereType<ReportEntry>()
        .toList();
  }

  Future<void> saveReports(List<ReportEntry> entries) => _prefs.setString(
        _kReports,
        jsonEncode(entries.map((ReportEntry e) => e.toJson()).toList()),
      );

  // ── 「下次聊聊」备忘（只本地）──────────────────────────
  List<TalkNextNote> get talkNextNotes {
    final String? raw = _prefs.getString(_kTalkNextNotes);
    if (raw == null || raw.isEmpty) return const <TalkNextNote>[];
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => TalkNextNote.fromJson(e as Map<String, dynamic>))
        .whereType<TalkNextNote>()
        .toList();
  }

  Future<void> saveTalkNextNotes(List<TalkNextNote> notes) => _prefs.setString(
        _kTalkNextNotes,
        jsonEncode(notes.map((TalkNextNote n) => n.toJson()).toList()),
      );

  // ── 通话历史（最近通话列表用）──────────────────────────
  List<CallHistoryEntry> get callHistory {
    final String? raw = _prefs.getString(_kCallHistory);
    if (raw == null || raw.isEmpty) return [];
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) {
      final Map<String, dynamic> m = e as Map<String, dynamic>;
      return CallHistoryEntry(
        friendId: m['friendId'] as String,
        friendName: m['friendName'] as String,
        durationSec: (m['durationSec'] as num).toInt(),
        startedAt: DateTime.fromMillisecondsSinceEpoch((m['startedAt'] as num).toInt()),
        mediaType: m['mediaType'] as String? ?? 'video',
        // 迁移：老记录没有这两个字段。默认 `passed = true` ——
        // 那条通话在写的时候还没记录成败，标成「未通过」是凭空指控；
        // 标成正常通话是更保守的错法（用户至少不会看到一条
        // 自己明明聊了半小时的通话被写成「Too short」）。
        passed: m['passed'] as bool? ?? true,
        failReason: m['failReason'] as String? ?? '',
      );
    }).toList();
  }

  Future<void> appendCallHistory(
    CallHistoryEntry entry, {
    bool passed = true,
    String questId = '',
  }) async {
    final List<CallHistoryEntry> list = callHistory;
    list.insert(0, entry);
    await _prefs.setString(
      _kCallHistory,
      jsonEncode(list.take(_kCallHistoryLimit).map((e) => {
            'friendId': e.friendId,
            'friendName': e.friendName,
            'durationSec': e.durationSec,
            'startedAt': e.startedAt.millisecondsSinceEpoch,
            'mediaType': e.mediaType,
            // 这两项是新增的：`passed` 让「Calls → Recent」能区分
            // 「有效通话」和「接通即挂」，`failReason` 给它一句说明。
            // 在此之前本地历史里根本没有这两个字段 ——
            // 判定引擎算出来的成败在写历史时被丢掉了（只推给了云端
            // `call_records`，而那份是只写不读的）。
            'passed': e.passed,
            'failReason': e.failReason,
          }).toList()),
    );
    unawaited(_sync?.pushCallRecord(
      friendId: entry.friendId,
      friendName: entry.friendName,
      durationSec: entry.durationSec,
      mediaType: entry.mediaType,
      passed: passed,
      questId: questId,
      startedAt: entry.startedAt,
    ));
  }

  /// 主导航任务完成日期（用于连击推进判定）。
  String get lastMainQuestDate => _prefs.getString(_kYesterdayMainQuestDone) ?? '';
  Future<void> setLastMainQuestDate(String value) =>
      _prefs.setString(_kYesterdayMainQuestDone, value);

  /// 账号删除：清空本地全部数据 + 云端个人数据。
  ///
  /// 顺序很重要：先清云端（此时 uid 还在，规则校验能通过），
  /// 再清本地。反过来的话本地 uid 没了，云端清理会因为拿不到
  /// 归属前缀而失败，留下孤儿数据。
  Future<void> clearAll() async {
    final FirestoreSync? sync = _sync;
    if (sync != null) {
      await sync.deleteRemoteData();
    }
    // 好友关系与邀请码索引：`users/{uid}` 只有本人可读，
    // 档案删了但索引还在的话，别人用这个码仍能查到已注销的 uid。
    await AccountService.deleteMyAccountData();
    for (final String key in [
      _kSignedIn,
      _kAgeVerified,
      _kPermissionsDone,
      _kDisplayName,
      _kUserId,
      _kEmail,
      _kInviteCode,
      _kStats,
      _kFriends,
      _kQuestProgress,
      _kCallHistory,
      _kAchievementProgress,
      _kUnlockedAchievements,
      _kRateLimits,
      _kTodayQuests,
      _kYesterdayMainQuestDone,
      _kNotifyEnabled,
      _kDoNotDisturb,
      _kDiscoverable,
      _kLocaleCode,
      _kShowCallDiagnostics,
      _kActiveSlots,
      // 举报与屏蔽名单也一起清：删号后还留着「你举报过谁」既没有账号
      // 可归属，也与「删号即删除我们知道的关于你的一切」矛盾。
      _kReports,
      _kTalkNextNotes,
      // 同意的记录也一起清掉：删号后再留着「某人曾在某时同意过」，
      // 既没有账号可归属，也与「删号即删除我们知道的关于你的一切」矛盾。
      _kTermsVersion,
      _kTermsAcceptedAt,
    ]) {
      await _prefs.remove(key);
    }
  }

  // ── 序列化辅助 ──────────────────────────────────────────
  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> _statsToJson(UserStats s) => {
        'streakDays': s.streakDays,
        'maxStreakDays': s.maxStreakDays,
        'totalCalls': s.totalCalls,
        'totalDurationSec': s.totalDurationSec,
        'distinctFriendsCalled': s.distinctFriendsCalled,
        'emberBalance': s.emberBalance,
        'totalEmberEarned': s.totalEmberEarned,
        'totalXp': s.totalXp,
      };

  UserStats _statsFromJson(Map<String, dynamic> m) => UserStats(
        streakDays: (m['streakDays'] as num?)?.toInt() ?? 0,
        maxStreakDays: (m['maxStreakDays'] as num?)?.toInt() ?? 0,
        totalCalls: (m['totalCalls'] as num?)?.toInt() ?? 0,
        totalDurationSec: (m['totalDurationSec'] as num?)?.toInt() ?? 0,
        distinctFriendsCalled:
            (m['distinctFriendsCalled'] as num?)?.toInt() ?? 0,
        emberBalance: (m['emberBalance'] as num?)?.toInt() ?? 0,
        totalEmberEarned: (m['totalEmberEarned'] as num?)?.toInt() ?? 0,
        totalXp: (m['totalXp'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> _friendToJson(Friend f) => {
        'id': f.id,
        'name': f.name,
        'bondLevel': f.bondLevel.name,
        'bondScore': f.bondScore,
        'status': f.status.name,
        'avatarUrl': f.avatarUrl,
        'tags': f.tags,
        'lastCallAt': f.lastCallAt?.millisecondsSinceEpoch,
        'availableHint': f.availableHint,
        'isFamily': f.isFamily,
        'totalCallCount': f.totalCallCount,
        'totalTalkSec': f.totalTalkSec,
        'firstCallAt': f.firstCallAt?.millisecondsSinceEpoch,
        'weekStreak': f.weekStreak,
        'lastCallWeekIndex': f.lastCallWeekIndex,
        'activeSlots': ActiveSlots.encode(f.activeSlots),
      };

  Friend _friendFromJson(Map<String, dynamic> m) {
    final BondLevel level = BondLevel.values.firstWhere(
      (e) => e.name == m['bondLevel'],
      orElse: () => BondLevel.acquaintance,
    );
    // ── 迁移：老数据没有 totalCallCount ──────────────────────────
    //
    // 那时等级是从「最近 30 条通话历史」里数出来的，所以没有独立的累计值。
    // 回填必须**只增不减**：`minCallsFor(level)` 给出该等级的下限，
    // 保证已拿到的等级不会因为换算法而掉回去。
    // 不去猜更大的数 —— 猜大了等于凭空多送通话次数。
    //
    // 判据是「键是否存在」而不是「值是否为 0」：值为 0 是合法状态
    // （新加的好友确实一次没打过），用 0 当「缺失」会把迁移永远重跑一遍。
    final int total = m.containsKey('totalCallCount')
        ? ((m['totalCallCount'] as num?)?.toInt() ?? 0)
        : BondRules.minCallsFor(level);

    return Friend(
      id: m['id'] as String,
      name: m['name'] as String,
      bondLevel: level,
      bondScore: (m['bondScore'] as num?)?.toInt() ?? 0,
      status: PresenceStatus.values.firstWhere(
        (e) => e.name == m['status'],
        orElse: () => PresenceStatus.offline,
      ),
      avatarUrl: m['avatarUrl'] as String? ?? '',
      tags: (m['tags'] as List<dynamic>? ?? []).cast<String>(),
      lastCallAt: m['lastCallAt'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch((m['lastCallAt'] as num).toInt()),
      availableHint: m['availableHint'] as String? ?? '',
      isFamily: m['isFamily'] as bool? ?? false,
      totalCallCount: total,
      totalTalkSec: (m['totalTalkSec'] as num?)?.toInt() ?? 0,
      firstCallAt: m['firstCallAt'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              (m['firstCallAt'] as num).toInt(),
            ),
      weekStreak: (m['weekStreak'] as num?)?.toInt() ?? 0,
      lastCallWeekIndex: (m['lastCallWeekIndex'] as num?)?.toInt() ?? -1,
      // 本地缓存一份：冷启动时立刻能画出「Usually evenings」，
      // 不用等云端同步回来才从「No calls yet」跳变成真实文案。
      activeSlots: ActiveSlots.parse(m['activeSlots'] as String? ?? ''),
    );
  }

  Map<String, dynamic> _progressToJson(QuestProgress p) => {
        'questId': p.questId,
        'completedCount': p.completedCount,
        'periodStart': p.periodStart.millisecondsSinceEpoch,
        'accumulatedValue': p.accumulatedValue,
      };

  QuestProgress _progressFromJson(Map<String, dynamic> m) => QuestProgress(
        questId: m['questId'] as String? ?? '',
        completedCount: (m['completedCount'] as num?)?.toInt() ?? 0,
        periodStart: DateTime.fromMillisecondsSinceEpoch(
            (m['periodStart'] as num?)?.toInt() ?? 0),
        accumulatedValue: (m['accumulatedValue'] as num?)?.toInt() ?? 0,
      );
}

class CallHistoryEntry {
  const CallHistoryEntry({
    required this.friendId,
    required this.friendName,
    required this.durationSec,
    required this.startedAt,
    required this.mediaType,
    this.passed = true,
    this.failReason = '',
  });

  final String friendId;
  final String friendName;
  final int durationSec;
  final DateTime startedAt;
  final String mediaType;

  /// 这次通话**有没有通过任务判定**。
  ///
  /// 加它是因为「Calls → Recent」原来把两种完全不同的东西渲染成一模一样：
  /// 「聊了 20 分钟」和「接通就挂」都显示成 `<时长> · <多久之前>`。
  /// 后者往往只有 0:00 或 0:02，用户看到一条 0:00 的「通话记录」会以为数据坏了。
  final bool passed;

  /// 未通过时的原因（判定引擎给的那句话）。空串表示没有说明。
  final String failReason;

  String get durationLabel {
    final int m = durationSec ~/ 60;
    final int s = durationSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String get timeLabel {
    final Duration d = DateTime.now().difference(startedAt);
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    if (d.inDays == 1) return 'Yesterday';
    if (d.inDays < 7) {
      const List<String> wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return wd[startedAt.weekday - 1];
    }
    return '${d.inDays}d ago';
  }

  /// 通话有效性的简短标注。**通过判定的返回空串**（正常通话不需要标签）。
  ///
  /// 判定引擎给的原因是整句话（`"4 more min would have done it."`），
  /// 而这一行只有 40 来像素宽，所以压成两三个词。
  /// 压不出来的一律落到 `Didn't count` —— 宁可少说，
  /// 也不要把一句半截的英文塞进一行小字里。
  String get outcomeLabel {
    if (passed) return '';
    final int minutes = durationSec ~/ 60;
    if (durationSec < 1) return 'No answer';
    if (minutes < 1) return 'Too short';
    // 原因里带 "min" 的基本都是时长不够那类，用同一个标签。
    final String reason = failReason.toLowerCase();
    if (reason.contains('min')) return 'Too short';
    if (reason.contains('camera')) return 'Camera off';
    if (reason.contains('unstable') || reason.contains('dropped')) {
      return 'Poor connection';
    }
    if (reason.contains('different friend') || reason.contains('needs a')) {
      return 'Wrong friend';
    }
    if (reason.contains('limit')) return 'Daily limit';
    return "Didn't count";
  }
}
