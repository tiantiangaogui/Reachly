/// Web 端渲染实现（条件导入的 Web 分支）：div + <video>。
library;

import 'package:flutter/widgets.dart';

import 'rtc_service.dart';
import 'rtc_video_surface.dart';
import 'web_sdk_rtc/web_video_registry.dart';

/// 远端画面 → `HtmlElementView`（底下是轨道 `play` 进去的那块 div）。
///
/// 服务没实现 [RtcWebVideoSurface]（no-op 等）或 key 尚未就绪时返回
/// null，由调用方显示占位。
Widget? tryBuildRemote({
  required RtcVideoRenderable renderable,
  required int remoteUid,
}) {
  // 先落到 Object 再做 `is`：[RtcWebVideoSurface] 与 [RtcVideoRenderable]
  // 没有继承关系，直接对前者判型不会自动提升，下面的调用会编译不过。
  final Object service = renderable;
  if (service is! RtcWebVideoSurface) return null;
  final String? key = service.remoteSurfaceKey(remoteUid);
  if (key == null) return null;
  return WebRtcVideoRegistry.buildView(key);
}
