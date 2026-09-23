import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('reachly/call_permissions');

/// 摄像头 / 麦克风的授权状态。
///
/// 两样各算各的：任何通话都要麦克风，只有视频通话才要摄像头。
@immutable
class CallPermissionStatus {
  const CallPermissionStatus({
    required this.camera,
    required this.microphone,
  });

  final bool camera;
  final bool microphone;

  /// 视频通话可用（两样都要）。
  bool get callReady => camera && microphone;

  /// 从原生回执解析。**缺键按未授权处理** —— 宁可多问一次，也不要以为
  /// 已经拿到权限而放过一次黑屏。
  static CallPermissionStatus fromPlatform(Object? raw) {
    final Map<Object?, Object?> m =
        raw is Map ? raw : const <Object?, Object?>{};
    return CallPermissionStatus(
      camera: m['camera'] == true,
      microphone: m['microphone'] == true,
    );
  }
}

/// 只有 Android 6+ 需要（也才能）由应用发起系统权限申请。
///
/// iOS 由系统在首次使用摄像头/麦克风时弹窗（Agora 触发），Web 由浏览器
/// 管理 —— 两边都不该走这里，也不该由我们谎报「已授权」。
bool get callPermissionsSupported =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// 读当前授权状态。
///
/// 非 Android 返回 `null`：调用方要把它当成「这里没有可申请的系统权限」，
/// 而不是「用户拒绝了」。
Future<CallPermissionStatus?> readCallPermissions() async {
  if (!callPermissionsSupported) return null;
  try {
    return CallPermissionStatus.fromPlatform(
      await _channel.invokeMethod<Object>('status'),
    );
  } catch (e) {
    debugPrint('[Perm] 读权限状态失败，按未授权处理：$e');
    return null;
  }
}

/// 发起申请，返回**申请后的真实状态**（不是「这次点了允许没」）。
///
/// [camera] / [microphone] 为 false 的那一样不申请 —— 纯语音通话不该弹
/// 摄像头授权框。已授予的也不会重复弹窗。
///
/// 任何异常都不外抛：权限组件不可用时行为退回旧版（可能黑屏），但绝不能
/// 因为权限组件的问题把整通电话变成崩溃。
Future<CallPermissionStatus?> requestCallPermissions({
  required bool camera,
  required bool microphone,
}) async {
  if (!callPermissionsSupported) return null;
  try {
    return CallPermissionStatus.fromPlatform(
      await _channel.invokeMethod<Object>('request', <String, dynamic>{
        'camera': camera,
        'microphone': microphone,
      }),
    );
  } catch (e) {
    debugPrint('[Perm] 权限申请不可用，按未授权处理：$e');
    return null;
  }
}

/// 跳系统设置页。用于「已被永久拒绝」—— Android 上连续拒绝两次后系统
/// 不再弹窗，此时只能引导用户手动开。
Future<void> openSystemPermissionSettings() async {
  if (!callPermissionsSupported) return;
  try {
    await _channel.invokeMethod<bool>('openSettings');
  } catch (e) {
    debugPrint('[Perm] 打开系统设置失败：$e');
  }
}

/// 通话前的兜底申请：Android 6+ 的摄像头/麦克风是**运行时权限**，不申请
/// 就直接开预览只会得到黑屏与静音，且没有任何报错浮到 UI（表现为「看不见
/// 对方 / 对方听不见」）。[video] 为 false 时只申请麦克风。
Future<void> ensureCallPermissions({required bool video}) async {
  await requestCallPermissions(camera: video, microphone: true);
}
