import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../l10n/app_localizations.dart';
import '../models/quest.dart';
import 'notification_service.dart';

/// 移动端通知实现（iOS / Android）。
///
/// 调度策略（对应规格「每天最多 2 条」）：
///   - 一条「今日任务」提醒：默认 19:00
///   - 一条「好友提醒」：默认 20:30，且只在有可呼叫好友时才有意义
///   - 开启免打扰时，窗口收敛到 07:00–23:00
///
/// 为什么用 `zonedSchedule` 而不是 `periodicallyShow`：
///   每日固定时刻提醒要跟随用户本地时区与夏令时。`periodicallyShow` 用
///   的是「距今 N 小时」，夏令时切换后会漂移一小时；`zonedSchedule` 用
///   挂钟时间表达式，切换后仍是本地的 19:00。
///
/// 文案按**排程那一刻的存储语言**生成（见 [NotificationService] 的注释），
/// 所以本类自己不留任何英文常量 —— 否则切开语言之后会露馅。
class LocalNotifier implements Notifier {
  LocalNotifier();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;

  /// 通知 id：固定值，重排时覆盖旧的，避免堆叠出十几条提醒。
  static const int _idDailyQuest = 1001;
  static const int _idFriendNudge = 1002;

  static const int _hourDailyQuest = 19;
  static const int _minuteDailyQuest = 0;
  static const int _hourFriendNudge = 20;
  static const int _minuteFriendNudge = 30;

  /// 免打扰窗口 23:00–07:00，与设置页文案一致。
  static const int _quietStartHour = 23;
  static const int _quietEndHour = 7;

  static const String _channelId = 'reachly_reminders';

  /// 最近一次排程用的译文：`showNow` 的渠道描述也要跟着语言走。
  AppL10n? _l10n;

  @override
  Future<bool> initialize(AppL10n l10n) async {
    tzdata.initializeTimeZones();
    _l10n = l10n;

    const AndroidInitializationSettings android =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    _ready = await _plugin.initialize(
          settings: const InitializationSettings(android: android, iOS: ios),
        ) ??
        false;

    if (_ready) _ensureChannel(l10n);
    return _ready;
  }

  /// 创建（或按当前语言更新）通知渠道。
  ///
  /// 渠道名与描述会出现在系统设置的通知列表里，属于用户可见文案。
  /// 同 id 重复创建等于更新，所以切语言后重新调一次即可。
  Future<void> _ensureChannel(AppL10n l10n) async {
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          AndroidNotificationChannel(
            _channelId,
            l10n.notifChannelName,
            description: l10n.notifChannelDesc,
            importance: Importance.defaultImportance,
          ),
        );
  }

  @override
  Future<bool> requestPermission() async {
    if (!_ready) return false;

    final IOSFlutterLocalNotificationsPlugin? ios = _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
    }

    final AndroidFlutterLocalNotificationsPlugin? android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    return false;
  }

  @override
  Future<void> reschedule({
    required bool enabled,
    required bool quietHours,
    required List<Quest> quests,
    required AppL10n l10n,
  }) async {
    if (!_ready) return;
    _l10n = l10n;
    await cancelAll();

    if (!enabled) return;

    // 渠道名在切语言后要跟着变，所以每次排程都刷一次。
    await _ensureChannel(l10n);

    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    final tz.TZDateTime daily = _atHour(now, _hourDailyQuest, _minuteDailyQuest);
    final tz.TZDateTime nudge = _atHour(now, _hourFriendNudge, _minuteFriendNudge);

    // 免打扰开着的状态下，仍然保留这两条（19:00 / 20:30 都在 07–23 之外），
    // 但若用户将来把时间改到静默窗口内，就顺延到窗口外 —— 这里先把
    // 静默窗口的约束显式写出来，避免以后改时间时忘掉这条规则。
    final tz.TZDateTime dailySafe =
        quietHours ? _outsideQuietWindow(daily) : daily;
    final tz.TZDateTime nudgeSafe =
        quietHours ? _outsideQuietWindow(nudge) : nudge;

    // 任务标题按 quest_id 映射（见 `questTitleOf`），不拿英文标题去匹配：
    // 配置里改文案时翻译不会失效。
    final String body = quests.isEmpty
        ? l10n.notifQuestBody
        : l10n.notifQuestBodyNamed(
            questTitleOf(l10n, quests.first.questId, quests.first.title),
          );

    await _schedule(_idDailyQuest, l10n.notifQuestTitle, body, dailySafe);
    await _schedule(
      _idFriendNudge,
      l10n.notifNudgeTitle,
      l10n.notifNudgeBody,
      nudgeSafe,
    );
  }

  @override
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime whenLocal,
  }) async {
    if (!_ready) return;
    final tz.TZDateTime when = tz.TZDateTime.from(whenLocal, tz.local);
    // 时间已过就不排：补发一条「20:00 的通话」在 20:40 弹出来，比不弹更糟。
    if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: when,
      notificationDetails: _details(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      // 一次性：不传 matchDateTimeComponents，否则会变成每天同一时刻重复。
    );
  }

  @override
  Future<void> cancel(int id) async {
    if (!_ready) return;
    await _plugin.cancel(id: id);
  }

  @override
  Future<void> showNow({required String title, required String body}) async {
    if (!_ready) return;
    await _plugin.show(
      id: title.hashCode & 0x7fffffff,
      title: title,
      body: body,
      notificationDetails: _details(),
    );
  }

  @override
  Future<void> cancelAll() async {
    if (!_ready) return;
    for (final int id in <int>[_idDailyQuest, _idFriendNudge]) {
      await _plugin.cancel(id: id);
    }
  }

  Future<void> _schedule(
    int id,
    String title,
    String body,
    tz.TZDateTime when,
  ) async {
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: when,
      notificationDetails: _details(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      // 按挂钟时间每天同一时刻重复，不受夏令时与「距今多少小时」影响。
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  NotificationDetails _details() {
    final AppL10n? l10n = _l10n;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        // 渠道已存在时这两个字段会被忽略，只作兜底：
        // 系统要在渠道尚未创建时也能把通知弹出来。
        l10n?.notifChannelName ?? 'Reachly',
        channelDescription: l10n?.notifChannelDesc ?? '',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
      iOS: const DarwinNotificationDetails(),
    );
  }

  /// 取「今天或明天」的目标时刻 —— 若今天该时刻已过，顺延到明天。
  ///
  /// 用日历构造而非 `add(Duration(days: 1))`：后者是**绝对时间**加法，
  /// 跨夏令时切换日会漂移一小时（19:00 变成 18:00 或 20:00）。
  /// `TZDateTime` 的字段构造走的是挂钟时间，切换日仍落在本地 19:00。
  static tz.TZDateTime _atHour(tz.TZDateTime now, int hour, int minute) {
    final tz.TZDateTime target = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (target.isAfter(now)) return target;

    // 顺延一天：先把日期字段 +1 再交给构造函数归一化（月末/年末自动进位）。
    final tz.TZDateTime nextDay = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day + 1,
      hour,
      minute,
    );
    return nextDay;
  }

  /// 把落在静默窗口（23:00–07:00）内的时刻推到窗口结束后。
  static tz.TZDateTime _outsideQuietWindow(tz.TZDateTime t) {
    final int h = t.hour;
    final bool inside = h >= _quietStartHour || h < _quietEndHour;
    if (!inside) return t;

    // 落在 23:00–24:00 → 顺延到次日 07:00；落在 00:00–07:00 → 当天 07:00。
    // 同样用日历构造，避免夏令时当天漂移。
    final int dayOffset = h >= _quietStartHour ? 1 : 0;
    return tz.TZDateTime(
      tz.local,
      t.year,
      t.month,
      t.day + dayOffset,
      _quietEndHour,
      math.max(0, t.minute),
    );
  }
}

/// 平台装配：Web 上返回 no-op。
Notifier createPlatformNotifier() {
  if (kIsWeb) return const NoopNotifier();
  return LocalNotifier();
}
