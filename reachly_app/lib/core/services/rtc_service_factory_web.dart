/// Web 端 RTC 装配（条件导入的 Web 分支）。
///
/// Web 不走 `agora_rtc_engine` 的 iris 桥（官方标注 alpha，渲染入口
/// `setupRemoteVideo`/`setView` 返回 `ERR_NOT_SUPPORTED`），而是直连
/// 宿主页面引入的 Agora Web SDK 4.24.8（`window.AgoraRTC`）——
/// 白屏/泄漏层（`_viewMap`、事件句柄）随 iris 桥一起从运行时消失。
library;

import 'package:flutter/foundation.dart';

import 'rtc_service.dart';
import 'web_sdk_rtc/agora_web_bindings.dart' as web_sdk;
import 'web_sdk_rtc/web_sdk_rtc_service.dart';

/// Web SDK 脚本缺失时返回 no-op：让通话页明确显示「能力不可用」，
/// 而不是等 join 抛一个看不懂的异常。
RtcService createPlatformRtcService({required String appId}) {
  if (!web_sdk.agoraWebSdkLoaded) {
    debugPrint('[RTC] 未检测到 Agora Web SDK（window.AgoraRTC），Web 端降级为 no-op');
    return NoopRtcService();
  }
  return WebSdkRtcService(appId: appId);
}
