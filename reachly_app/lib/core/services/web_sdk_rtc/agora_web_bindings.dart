/// Agora Web SDK 4.24.8 的 dart:js_interop 窄绑定（仅 Web 可编译）。
///
/// 只绑定 Reachly 实际用到的面（1:1 音视频通话），不追求覆盖全 API ——
/// 面小才好维护，且每一处都对照过 `AgoraRTC_N-4.24.8.js` 的真实导出。
///
/// 加载方式：`web/vendor/AgoraRTC_N-4.24.8.js` 由宿主页面以 <script> 引入，
/// 挂上 `window.AgoraRTC`。脚本缺失时 [agoraWebSdkLoaded] 为 false，
/// 由装配层降级为 no-op，而不是等 join 抛异常。
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('AgoraRTC')
external JSObject? get _agoraRTCNamespace;

/// 宿主页面是否已加载 Agora Web SDK。
bool get agoraWebSdkLoaded => _agoraRTCNamespace != null;

@JS('AgoraRTC.createClient')
external AgoraWebClient _createClient(JSObject config);

@JS('AgoraRTC.createMicrophoneAudioTrack')
external JSPromise<JSObject> _createMicrophoneAudioTrack();

@JS('AgoraRTC.createCameraVideoTrack')
external JSPromise<JSObject> _createCameraVideoTrack();

/// 创建 RTC 客户端。`mode: 'rtc'` 对应原生的 communication 频道模式。
///
/// codec 取 `h264`：对端是 iOS 原生（硬件编解码就是 H.264），
/// Web 端同编解码可免去网关转码，弱网下更稳。demo 里的 vp8 是通用默认，
/// 不是互通推荐值。
AgoraWebClient createAgoraWebClient({String codec = 'h264'}) {
  final JSObject config = JSObject();
  config['mode'] = 'rtc'.toJS;
  config['codec'] = codec.toJS;
  return _createClient(config);
}

Future<AgoraWebTrack> createWebMicrophoneTrack() async {
  final JSObject track = await _createMicrophoneAudioTrack().toDart;
  return AgoraWebTrack._(track);
}

Future<AgoraWebTrack> createWebCameraTrack() async {
  final JSObject track = await _createCameraVideoTrack().toDart;
  return AgoraWebTrack._(track);
}

/// `client` 的绑定。外部方法签名与 agora-rtc-sdk-ng 的
/// `AgoraRTCClient` 一一对应。
extension type AgoraWebClient._(JSObject _) implements JSObject {
  /// 加入频道，返回**网关实际分配**的 uid（可能与请求值不同）。
  ///
  /// [token] 传 null 表示无证书模式（不是空串，对照官方 demo 的
  /// `options.token || null`）。
  external JSPromise<JSAny?> join(String appId, String channel,
      [String? token, int? uid]);

  external JSPromise<JSAny?> publish(JSAny tracks);

  external JSPromise<JSAny?> unpublish(JSAny tracks);

  external JSPromise<JSAny?> subscribe(JSObject user, String mediaType);

  external JSPromise<JSAny?> leave();

  external void renewToken(String token);

  /// 质量采样（返回对象字段随版本浮动，用 [numField] 防御性读取）。
  external JSObject? getRTCStats();

  external JSObject? getLocalVideoStats();

  external JSObject? getRemoteVideoStats([JSObject? user]);

  external void on(String event, JSFunction handler);
}

/// 本地/远端媒体轨道的绑定（音频、视频共用同一组方法）。
extension type AgoraWebTrack._(JSObject _) implements JSObject {
  /// 把画面渲染进 [container]（一个 div）。多路渲染就是多个 div，
  /// 这是 iris 桥 `setupRemoteVideo` 缺失的那半个能力，这里是原生支持的。
  /// 音频轨道不传容器（`audioTrack.play()` 直接出声）。
  external void play([JSObject? container]);

  /// 停止采集并释放设备（摄像头灯/麦克风灯熄灭），轨道对象仍可
  /// `setEnabled(true)` 重新采集。
  external void stop();

  /// 彻底销毁轨道。close 之后必须重新 create。
  external void close();

  /// 暂停/恢复发送（设备仍在采集）。
  external void setMuted(bool muted);

  /// 停止/恢复采集（对应原生 `enableLocalVideo` 的语义，关掉时释放设备）。
  external void setEnabled(bool enabled);

  external void setEncoderConfiguration(JSObject config);

  external void on(String event, JSFunction handler);
}

/// 频道里的一个远端用户。
extension type AgoraWebUser._(JSObject _) implements JSObject {
  /// 事件回调把用户对象以 JSObject 递进来，包一层得到本视图。
  static AgoraWebUser from(JSObject o) => AgoraWebUser._(o);

  /// uid 可能是 number 或 string（取决于入会时的类型），统一防御性转换。
  external JSAny? get uid;

  external AgoraWebTrack? get videoTrack;

  external AgoraWebTrack? get audioTrack;
}

/// JS number/string → int（防御性转换，拿不到返回 null）。
///
/// 不用 `raw is JSNumber`：JS 互操作类型之间的 `is` 检查在不同编译目标上
/// 行为不一致（analyzer 也会提示），一律走 `isA` + 显式转换。
int? intOfRaw(JSAny? raw) {
  if (raw == null) return null;
  if (raw.isA<JSNumber>()) return (raw as JSNumber).toDartDouble.toInt();
  if (raw.isA<JSString>()) return int.tryParse((raw as JSString).toDart);
  return null;
}

/// 把 `user.uid` 转成 int。number 直取，string 尝试解析，都失败返回 0。
int uidOf(AgoraWebUser user) => intOfRaw(user.uid) ?? 0;

/// 轨道数组（`client.publish` 接受数组；增量发布时只发需要发的那几条）。
JSArray<JSAny?> trackArrayFrom(List<AgoraWebTrack> tracks) =>
    <JSAny?>[...tracks].toJS;

/// 从 stats 对象里防御性读一个数值字段。
///
/// 各版本 stats 的字段集不完全一致（`frameLossRate` / `freezeRate` 这类
/// 尤其浮动），拿不到就是 null —— 与 [RtcQualitySnapshot] 的契约一致
/// 「拿不到数据时字段为 null，不伪造数字」。
double? numField(JSObject? stats, String name) {
  if (stats == null) return null;
  final JSAny? v = stats[name];
  if (v == null || !v.isA<JSNumber>()) return null;
  return (v as JSNumber).toDartDouble;
}

/// `getRemoteVideoStats` 的返回形状随版本可能是「单个 stats」或
/// 「uid → stats 的映射」，两种都接受：先看本体，再取映射里第一个值。
JSObject? unwrapRemoteStats(JSObject? raw) {
  if (raw == null) return null;
  if (raw['packetLossRate'] != null || raw['receiveBitrate'] != null) {
    return raw;
  }
  for (final JSAny? value in raw.values) {
    if (value != null && value.isA<JSObject>()) return value as JSObject;
  }
  return null;
}

/// JS 对象的全部值（用于上面的映射展开）。
extension on JSObject {
  List<JSAny?> get values {
    final JSAny? keysAny = _objectKeys(this);
    if (keysAny == null) return const [];
    final JSArray<JSAny?> keys = keysAny as JSArray<JSAny?>;
    final List<JSAny?> out = <JSAny?>[];
    for (int i = 0; i < keys.length; i++) {
      out.add(this[(keys[i]! as JSString).toDart]);
    }
    return out;
  }
}

@JS('Object.keys')
external JSArray<JSAny?>? _objectKeys(JSObject o);
