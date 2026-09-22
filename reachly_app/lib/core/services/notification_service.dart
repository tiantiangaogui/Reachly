import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/quest.dart';

/// 通知渠道与调度接口。
///
/// `flutter_local_notifications` 在 Web 上完全不可用（它依赖各平台原生
/// 调度器）。为了不让 Web 预览崩掉，这里定义一层抽象：Web 走 no-op 实现，
/// 移动端走真实实现。调用方只认这个接口，不 import 平台包。
abstract class Notifier {
  /// 初始化（时区、图标、通知渠道）。返回是否成功可用。
  Future<bool> initialize();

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
  });

  /// 立即展示一条通知（调试与「解锁徽章」即时反馈用）。
  Future<void> showNow({required String title, required String body});

  Future<void> cancelAll();
}

/// Web / 不支持平台上的空实现。
///
/// 不是「静默失败」：`initialize` 明确返回 false，设置页据此显示
/// 「此设备不支持本地提醒」，而不是让用户开了一个永远不生效的开关。
class NoopNotifier implements Notifier {
  const NoopNotifier();

  @override
  Future<bool> initialize() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> reschedule({
    required bool enabled,
    required bool quietHours,
    required List<Quest> quests,
  }) async {}

  @override
  Future<void> showNow({required String title, required String body}) async {}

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

  static bool get available => _available;

  static Notifier get instance => _impl;

  /// 装配实现并初始化。
  ///
  /// 接收的是工厂函数而非实例 —— Web 上不能 import 平台包，
  /// 那样会把 dart:io 带进编译单元导致构建失败。工厂由条件导入提供。
  static Future<void> bootstrap(Notifier Function() factory) async {
    try {
      _impl = factory();
      _available = await _impl.initialize();
    } on Object catch (e) {
      debugPrint('通知模块初始化失败，已降级：$e');
      _impl = const NoopNotifier();
      _available = false;
    }
  }

  /// 按当前用户偏好重排提醒。任何异常都不应冒泡到 UI。
  static Future<void> sync({
    required bool enabled,
    required bool quietHours,
    required List<Quest> quests,
  }) async {
    if (!_available) return;
    try {
      await _impl.reschedule(
        enabled: enabled,
        quietHours: quietHours,
        quests: quests,
      );
    } on Object catch (e) {
      debugPrint('提醒调度失败：$e');
    }
  }
}
