/// Web 端视频面（div 容器）注册表（仅 Web 可编译）。
///
/// 每个视频面对应一个固定 div：`HtmlElementView` 负责把它挂进 Flutter 的
/// 渲染树，`track.play(div)` 把 <video> 塞进它。同一路画面的两端
/// （挂载与播放）都只认 key，互不需要感知对方的时序。
library;

import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;
import 'dart:ui_web' as ui_web;

class WebRtcVideoRegistry {
  WebRtcVideoRegistry._();

  static final Map<String, web.HTMLDivElement> _containers = <String, web.HTMLDivElement>{};
  static final Set<String> _registeredViewTypes = <String>{};

  static String viewTypeFor(String key) => 'reachly_rtc_$key';

  /// 取（或创建）某视频面的 div，并保证对应的 view factory 已注册。
  ///
  /// div 创建即返回、不等挂载：本地预览在 `join` 里就会 `play` 进来，
  /// 那时 Flutter 侧往往还没 build 到自视图。`play` 一个尚未挂进文档的
  /// div 是允许的 —— <video> 会先挂在 div 里，div 被 `HtmlElementView`
  /// 接管后画面随之可见。
  static web.HTMLDivElement containerFor(String key) {
    return _containers.putIfAbsent(key, () {
      final web.HTMLDivElement div = web.HTMLDivElement()
        ..id = viewTypeFor(key)
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.overflow = 'hidden'
        ..style.backgroundColor = 'transparent';
      final String viewType = viewTypeFor(key);
      if (_registeredViewTypes.add(viewType)) {
        ui_web.platformViewRegistry.registerViewFactory(
          viewType,
          (int viewId) => div,
        );
      }
      return div;
    });
  }

  /// 供 Flutter 侧引用的视图。同一个 key 可以被多个 Widget 引用，
  /// 底下是同一个 div，天然幂等。
  static Widget buildView(String key) {
    containerFor(key);
    return HtmlElementView(viewType: viewTypeFor(key));
  }

  /// 清空某视频面里挂的 <video>（换一通电话、对端离开时调用）。
  ///
  /// div 本身保留：它可能正被 `HtmlElementView` 挂着，拆不得。
  /// `innerHTML` 的 setter 收 JS 值（TrustedHTML|string 联合），
  /// 传纯 Dart String 会编译不过，须 `.toJS`。
  static void clear(String key) {
    final web.HTMLDivElement? div = _containers[key];
    if (div != null) {
      div.innerHTML = ''.toJS;
    }
  }

  /// 彻底移除视频面（引擎销毁时调用）。
  static void release(String key) {
    clear(key);
    _containers.remove(key);
  }

  static void releaseAll() {
    for (final String key in _containers.keys.toList()) {
      release(key);
    }
  }
}
