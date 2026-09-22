/// 原生端渲染实现（条件导入的 stub 分支）。
library;

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/widgets.dart';

import 'rtc_service.dart';

/// 远端画面 → `AgoraVideoView`。
///
/// 控制器拿不到（未入会 / 引擎已释放 / 频道名未落位）时返回 null，
/// 由调用方显示占位 —— 与改造前 `active_call_page` 的行为一致。
Widget? tryBuildRemote({
  required RtcVideoRenderable renderable,
  required int remoteUid,
}) {
  final VideoViewController? controller =
      renderable.remoteVideoController(remoteUid);
  if (controller == null) return null;
  return AgoraVideoView(controller: controller);
}
