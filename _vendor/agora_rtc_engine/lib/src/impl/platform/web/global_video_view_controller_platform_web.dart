import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'dart:ui_web' as ui_web;

import '/agora_rtc_engine.dart';
import '/src/impl/platform/global_video_view_controller_platform.dart';
import 'package:iris_method_channel/iris_method_channel.dart';

// ignore_for_file: public_member_api_docs

// ============================================================
// Web 端 _viewMap 泄漏修复补丁（v2）
//
// 覆盖位置（agora_rtc_engine 与 shengwang_rtc_engine 通用，两文件逐字节一致）：
//   lib/src/impl/platform/web/global_video_view_controller_platform_web.dart
//
// v1 → v2 修正：refCount 初值 0 是错的。原生 SimpleRef（VideoViewController.java
// 析构函数）初值为 1（视图创建即持有），Dart setupView +1、finally -1、
// disposeRender -1，平台视图销毁再 -1。web 没有平台视图销毁回调，初值若为 0，
// setup 完成的 finally -1 会把 div 立即销毁。v2 初值 1 + 延迟销毁双保险。
// ============================================================

const _platformRendererViewType = 'AgoraSurfaceView';

String _getViewType(int id) {
  return 'agora_rtc_engine/${_platformRendererViewType}_$id';
}

class _View {
  _View(int platformViewId)
      : _element = (web.document.createElement('div') as web.HTMLDivElement)
          ..id = _getViewType(platformViewId)
          ..style.width = '100%'
          ..style.height = '100%' {
    // Wait until the element is injected into the DOM,
    // see https://github.com/flutter/flutter/issues/143922#issuecomment-1960133128
    _observer = web.IntersectionObserver(
        (JSArray entries, web.IntersectionObserver observer) {
      if (_element.isConnected == true) {
        observer.unobserve(_element);
        if (!_viewCompleter.isCompleted) {
          _viewCompleter.complete(_element);
        }
      }
    }.toJS);
    _observer.observe(_element);
  }

  final web.HTMLDivElement _element;
  web.HTMLElement get element => _element;

  late final web.IntersectionObserver _observer;
  final _viewCompleter = Completer<web.HTMLElement>();

  /// 与原生 `SimpleRef` 同语义：创建即持有 1 个引用，归零才可销毁。
  int refCount = 1;

  Future<String> waitAndGetId() async {
    final div = await _viewCompleter.future;
    return div.id;
  }

  void destroy() {
    _observer.disconnect();
    _element.remove();
  }
}

final Map<int, _View> _viewMap = {};

class GlobalVideoViewControllerWeb extends GlobalVideoViewControllerPlatfrom {
  GlobalVideoViewControllerWeb(
      IrisMethodChannel irisMethodChannel, RtcEngine rtcEngine)
      : super(irisMethodChannel, rtcEngine) {
    ui_web.platformViewRegistry.registerViewFactory(_platformRendererViewType,
        (int viewId) {
      final view = _View(viewId);
      _viewMap[viewId] = view;
      return view.element;
    });
  }

  @override
  Future<void> detachVideoFrameBufferManager(int irisRtcEngineIntPtr) {
    for (final view in _viewMap.values) {
      view.destroy();
    }
    _viewMap.clear();
    return super.detachVideoFrameBufferManager(irisRtcEngineIntPtr);
  }

  @override
  Future<void> setupVideoView(Object viewHandle, VideoCanvas videoCanvas,
      {RtcConnection? connection}) async {
    // The `viewHandle` is the platform view id on web
    final viewId = viewHandle as int;

    final div = _viewMap[viewId];
    if (div == null) return;
    final divId = await div.waitAndGetId();

    await super.setupVideoView(divId, videoCanvas, connection: connection);
  }

  @override
  Future<void> addPlatformRenderRef(int platformViewId) async {
    _viewMap[platformViewId]?.refCount += 1;
  }

  @override
  Future<void> dePlatformRenderRef(int platformViewId) async {
    final view = _viewMap[platformViewId];
    if (view == null) return;
    view.refCount -= 1;
    if (view.refCount > 0) return;
    // 延迟销毁：didUpdateWidget 路径里「旧 controller.disposeRender（de）→
    // 新 controller setupView（add）」背靠背执行。add 发生在微任务阶段，
    // 本零延迟定时器在其后触发——被立即复用的视图 refCount 已回升，跳过销毁；
    // 真正结束生命周期的视图照常回收。
    unawaited(_destroyIfUnused(platformViewId));
  }

  Future<void> _destroyIfUnused(int platformViewId) async {
    await Future<void>.delayed(Duration.zero);
    final view = _viewMap[platformViewId];
    if (view == null || view.refCount > 0) return;
    view.destroy();
    _viewMap.remove(platformViewId);
  }
}
