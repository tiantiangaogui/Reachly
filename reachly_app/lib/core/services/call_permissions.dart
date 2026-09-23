import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 通话前确保 Android 运行时权限已授予。
///
/// Android 6+ 的摄像头/麦克风是**运行时权限**：不申请就直接开预览，只会
/// 得到黑屏与静音，且没有任何报错浮到 UI —— 表现为「看不见对方 / 对方听
/// 不见」，事后极难排查。iOS 由系统在首次使用时自动弹窗，Web 由浏览器管理，
/// 两边都不需要（也不该）走这里的申请逻辑。
///
/// 实现走 `MainActivity` 里的原生 MethodChannel，**刻意不用
/// `permission_handler`**：那个插件具备申请定位/通讯录等一切权限的能力，
/// 与上架清单「We do not read your contacts / We do not collect your
/// location」的声明冲突（`listing_claims_probe_test` 会拦）。这里的通道
/// 只认得摄像头与麦克风两样，隐私面就到此为止。
///
/// [video] 为 false（纯语音通话）时只申请麦克风 —— 不该为了打一通语音
/// 电话弹出摄像头授权框。
///
/// 任何异常都不外抛：授权服务不可用时行为退回旧版（可能黑屏），但绝不能
/// 因为权限组件的问题把整通电话变成崩溃。
Future<void> ensureCallPermissions({required bool video}) async {
  if (kIsWeb) return;
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await _channel.invokeMethod<bool>(
      'ensureCallPermissions',
      <String, dynamic>{'video': video},
    );
  } catch (e) {
    debugPrint('[Perm] 运行时权限申请不可用，按旧版行为继续通话：$e');
  }
}

const MethodChannel _channel = MethodChannel('reachly/call_permissions');
