/// 原生端 RTC 装配（条件导入的 stub 分支）。
library;

import 'rtc_service.dart';

/// 原生端直接走 `agora_rtc_engine` 的原生引擎封装。
RtcService createPlatformRtcService({required String appId}) =>
    AgoraRtcService(appId: appId);
