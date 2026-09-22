/// 视频渲染面的平台无关入口。
///
/// 两个平台的渲染机制截然不同：
///   - 原生（iOS/Android）：`AgoraVideoView` 绑定引擎的 `VideoViewController`；
///   - Web：一路画面一个 div，`track.play(div)` 把 <video> 塞进去，
///     再由 `HtmlElementView` 挂进 Flutter 渲染树。
///
/// 通话页不该关心这些差异 —— 它只说「给我渲染这路画面，渲染不了就显示
/// 占位」。平台分支由条件导入吸收（`_io` / `_web` 两个实现文件）。
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'rtc_service.dart';
import 'rtc_video_surface_io.dart'
    if (dart.library.js_interop) 'rtc_video_surface_web.dart' as surface_impl;

/// Web 端实现（`WebSdkRtcService`）额外实现的渲染契约。
///
/// Web 的视频面不是「控制器」而是「div 容器的 key」：轨道 `play` 进某个
/// key 对应的 div，UI 用同一个 key 挂载 `HtmlElementView`。key 里带引擎
/// 代次（`localVideoEpoch`），引擎重建后旧 key 自然失效、UI 重建拿到新
/// key —— 不会出现「旧 div 里挂着死轨道的画面」。
abstract class RtcWebVideoSurface {
  /// 视频面集合变化（引擎重建、轨道创建/销毁）时自增，驱动 UI 重建。
  ValueListenable<int> get surfaceEpochListenable;

  /// 本端视频面 key（没有摄像头轨道时为 null）。
  String? localSurfaceKey();

  /// 指定远端 uid 的视频面 key（未入会 / uid 非法时为 null）。
  String? remoteSurfaceKey(int remoteUid);
}

/// 远端视频的中立渲染面。取不到画面时显示 [placeholder]。
class RtcVideoSurfaceView extends StatelessWidget {
  const RtcVideoSurfaceView({
    super.key,
    required this.renderable,
    required this.remoteUid,
    required this.placeholder,
  });

  final RtcVideoRenderable renderable;
  final int remoteUid;
  final Widget placeholder;

  @override
  Widget build(BuildContext context) =>
      surface_impl.tryBuildRemote(
        renderable: renderable,
        remoteUid: remoteUid,
      ) ??
      placeholder;
}
