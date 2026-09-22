import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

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

  @override
  Future<bool> initialize() async {
    tzdata.initializeTimeZones();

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

    if (_ready) {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              'reachly_reminders',
              'Daily reminders',
              description: 'Gentle nudges to call the people you care about.',
              importance: Importance.defaultImportance,
            ),
          );
    }
    return _ready;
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
  }) async {
    if (!_ready) return;
    await cancelAll();

    if (!enabled) return;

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

    final String? questTitle =
        quests.isEmpty ? null : quests.first.title;
    final String body = questTitle == null
        ? 'Your daily quest is ready — one call is all it takes.'
        : '$questTitle — one call is all it takes.';

    await _schedule(_idDailyQuest, 'Today\'s quest', body, dailySafe);
    await _schedule(
      _idFriendNudge,
      'Someone is free right now',
      'A quick call keeps the streak alive.',
      nudgeSafe,
    );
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

  NotificationDetails _details() => const NotificationDetails(
        android: AndroidNotificationDetails(
          'reachly_reminders',
          'Daily reminders',
          channelDescription:
              'Gentle nudges to call the people you care about.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      );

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
