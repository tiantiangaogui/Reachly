import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../l10n/app_localizations.dart';
import '../models/quest.dart';
import '../utils/app_locale.dart';

/// 通知渠道与调度接口。
///
/// `flutter_local_notifications` 在 Web 上完全不可用（它依赖各平台原生
/// 调度器）。为了不让 Web 预览崩掉，这里定义一层抽象：Web 走 no-op 实现，
/// 移动端走真实实现。调用方只认这个接口，不 import 平台包。
///
/// ## 为什么要传 [AppL10n]
///
/// 系统通知的文案在**排程那一刻**就被写进 OS，之后 App 是否在运行、界面
/// 是什么语言都不影响它。所以这里不接受「当前界面的译文」，而是明确要求
/// 调用方按**用户存储的语言**传进来 —— 否则用户切了语言，已排程的每日
/// 提醒仍然是旧语言。
abstract class Notifier {
  /// 初始化（时区、图标、通知渠道）。返回是否成功可用。
  Future<bool> initialize(AppL10n l10n);

  /// 请求通知权限。返回用户是否授权。
  Future<bool> requestPermission();

  /// 重新调度每日提醒。
  ///
  /// [enabled] 为 false 时取消全部提醒；[quietHours] 为 true 时把提醒时间
  /// 限制在 07:00–23:00 之外不打扰的窗口内。
  Future<void> reschedule({
    required bool enabled,
    required bool quietHours,
    required List<Quest> quests,
    required AppL10n l10n,
  });

  /// 立即展示一条通知（调试与「解锁徽章」即时反馈用）。
  Future<void> showNow({required String title, required String body});

  /// 一次性提醒（预约用）。时间已过则静默跳过，不补发。
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime whenLocal,
  });

  /// 取消单条提醒（按 id）。
  Future<void> cancel(int id);

  Future<void> cancelAll();
}

/// Web / 不支持平台上的空实现。
///
/// 不是「静默失败」：`initialize` 明确返回 false，设置页据此显示
/// 「此设备不支持本地提醒」，而不是让用户开了一个永远不生效的开关。
class NoopNotifier implements Notifier {
  const NoopNotifier();

  @override
  Future<bool> initialize(AppL10n l10n) async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> reschedule({
    required bool enabled,
    required bool quietHours,
    required List<Quest> quests,
    required AppL10n l10n,
  }) async {}

  @override
  Future<void> showNow({required String title, required String body}) async {}

  @override
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime whenLocal,
  }) async {}

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {}
}

/// 通知服务入口。
///
/// 由 `main()` 在启动时装配具体实现；未装配时退化为 no-op，
/// 保证任何平台都不会因为通知模块缺失而启动失败。
class NotificationService {
  NotificationService._();

  static Notifier _impl = const NoopNotifier();
  static bool _available = false;

  /// 用户存储的语言标签（空串 = 跟随系统）。装配时来自本地存储。
  static String _localeCode = '';

  static bool get available => _available;

  static Notifier get instance => _impl;

  /// 装配实现并初始化。
  ///
  /// 接收的是工厂函数而非实例 —— Web 上不能 import 平台包，
  /// 那样会把 dart:io 带进编译单元导致构建失败。工厂由条件导入提供。
  ///
  /// [localeCode] 是本地存储的语言标签：通知渠道的名字会按它生成。
  /// 渠道名一旦创建就留在系统设置里，只有用同一个 id 重新创建才会更新。
  static Future<void> bootstrap(
    Notifier Function() factory, {
    String localeCode = '',
  }) async {
    _localeCode = localeCode;
    try {
      _impl = factory();
      final AppL10n l10n = await l10nFor(localeCode);
      _available = await _impl.initialize(l10n);
    } on Object catch (e) {
      debugPrint('通知模块初始化失败，已降级：$e');
      _impl = const NoopNotifier();
      _available = false;
    }
  }

  /// 按当前用户偏好重排提醒。任何异常都不应冒泡到 UI。
  ///
  /// 切换语言后必须再调一次：已排程的通知带着旧语言的文案，
  /// 只有重新排程才会跟着变。
  static Future<void> sync({
    required bool enabled,
    required bool quietHours,
    required List<Quest> quests,
    String? localeCode,
  }) async {
    if (!_available) return;
    if (localeCode != null) _localeCode = localeCode;
    try {
      final AppL10n l10n = await l10nFor(_localeCode);
      await _impl.reschedule(
        enabled: enabled,
        quietHours: quietHours,
        quests: quests,
        l10n: l10n,
      );
    } on Object catch (e) {
      debugPrint('提醒调度失败：$e');
    }
  }
}
