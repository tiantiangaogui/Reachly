import 'dart:async';
import 'dart:math';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/foundation.dart';

import 'call_permissions.dart';

/// Agora 对频道名的硬限制。
///
/// 单独定义为常量而不是散落的魔法数字：频道名超长时**网关不会告诉你
/// 「名字太长」**，只会给一个含糊的鉴权错误，所以这个上限值得在代码里
/// 显式可见，并由 [assertChannelIdValid] 在开发期守住。
///
/// 真实事故：频道名曾用「两个 Firebase uid 拼接」，总长 72 > 64，
/// 两端入会都被拒，UI 显示 `Call authentication failed`，
/// 排查一路被引向 token / 证书方向。
const int kAgoraMaxChannelIdLength = 64;

/// 开发期守卫：频道名超长或含非法字符时立刻失败。
///
/// 放在 `join` 的入口，让这类配置错误在开发期就暴露，
/// 而不是等到线上变成一个误导性的鉴权报错。
void assertChannelIdValid(String channelId) {
  assert(
    channelId.length <= kAgoraMaxChannelIdLength,
    'Agora 频道名超长（${channelId.length} > $kAgoraMaxChannelIdLength）：'
    '$channelId\n这会导致入会被网关拒绝，且客户端只报含糊的鉴权失败。',
  );
  assert(
    RegExp(r'^[A-Za-z0-9_]+$').hasMatch(channelId),
    'Agora 频道名含非法字符：$channelId',
  );
}

/// 通话媒体类型在 RTC 层的投影。
enum RtcMediaProfile { audioVideo, audioOnly }

/// 一次通话的实时质量快照。
///
/// 每个字段都直接来自 Agora 回调，**不做任何本地估算**：
/// `lastmileDelay` 来自 `onRtcStats`，丢包与卡顿来自 `onRemoteVideoStats`。
/// 拿不到数据时字段为 null，由 UI 决定显示占位而不是伪造一个数字。
class RtcQualitySnapshot {
  const RtcQualitySnapshot({
    this.lastmileDelayMs,
    this.packetLossPercent,
    this.frameLossPercent,
    this.frozenPercent,
    this.rxBitrateKbps,
    this.txBitrateKbps,
  });

  /// 本端到边缘节点的往返时延（ms）。
  final int? lastmileDelayMs;

  /// 远端视频下行丢包率（%）。
  final double? packetLossPercent;

  /// 远端视频帧丢失率（%）。
  final double? frameLossPercent;

  /// 远端视频卡顿率（%）。
  final double? frozenPercent;

  final int? rxBitrateKbps;
  final int? txBitrateKbps;

  /// 是否已有任何一项真实数据。UI 用它在「还没采样到」和「质量良好」之间区分。
  bool get hasData =>
      lastmileDelayMs != null ||
      packetLossPercent != null ||
      frameLossPercent != null;

  /// 弱网判定：基于真实采样，而不是本地计时器。
  ///
  /// 阈值取 Agora 建议的体验劣化起点：时延 400ms 或丢包 5%。
  bool get isWeak {
    final int? delay = lastmileDelayMs;
    final double? loss = packetLossPercent;
    final double? frozen = frozenPercent;
    if (delay != null && delay >= 400) return true;
    if (loss != null && loss >= 5) return true;
    if (frozen != null && frozen >= 10) return true;
    return false;
  }

  RtcQualitySnapshot merge({
    int? lastmileDelayMs,
    int? rxKBitRate,
    int? txKBitRate,
    double? packetLossPercent,
    double? frameLossPercent,
    double? frozenPercent,
  }) {
    return RtcQualitySnapshot(
      lastmileDelayMs: lastmileDelayMs ?? this.lastmileDelayMs,
      packetLossPercent: packetLossPercent ?? this.packetLossPercent,
      frameLossPercent: frameLossPercent ?? this.frameLossPercent,
      frozenPercent: frozenPercent ?? this.frozenPercent,
      rxBitrateKbps: rxKBitRate ?? rxBitrateKbps,
      txBitrateKbps: txKBitRate ?? txBitrateKbps,
    );
  }
}

/// 通话引擎的连接状态。
enum RtcConnectionState {
  idle,
  joining,
  joined,
  failed,
  ended,
}

/// RTC 服务抽象。
///
/// 之所以要这层抽象：`agora_rtc_engine` 的 Web 端是 alpha，且依赖一个必须由
/// 宿主页面引入的桥接脚本（`vendor/iris-web-rtc.js`）。桥接脚本缺失、浏览器
/// 不支持、用户拒绝摄像头授权，这些都应当在**进入通话页之前**就暴露出来，
/// 而不是等 `joinChannel` 抛一个看不懂的异常。
abstract class RtcService {
  /// 引擎是否可用（Web 缺桥接脚本时为 false）。
  bool get available => true;

  /// 当前连接状态。
  RtcConnectionState get connectionState;

  /// 最近一次真实质量采样。
  RtcQualitySnapshot get quality => const RtcQualitySnapshot();

  /// 加入频道。[channelId] 由业务侧生成，双方必须一致。
  ///
  /// [token] 为空字符串表示无证书模式；若 App ID 开启了 App Certificate，
  /// 必须传入服务端签发的 AccessToken2，否则网关会拒绝入会。
  Future<void> join({
    required String channelId,
    required RtcMediaProfile profile,
    required int uid,
    String token = '',
  });

  /// 离开频道并释放资源。
  Future<void> leave();

  /// 只接收、不发布视频。
  ///
  /// 被叫在**接听之前**不能开摄像头：浏览器会立刻弹出摄像头授权，
  /// 而用户此时还在看来电页、根本没同意接听。所以被叫的加入方式是
  /// 「以语音身份进频道，等接听后音频已在传输」，这时再把远端视频
  /// 打开 —— `autoSubscribeVideo` 由平台默认开启，不需要额外动作；
  /// 需要额外动作的只有「本端何时开始发布视频」。
  ///
  /// 默认实现是空操作，便于 Noop 实现沿用。
  Future<void> enableLocalVideoPublish(bool enabled) async {}

  /// 开关麦克风。返回是否操作成功。
  Future<bool> setMuted(bool muted);

  /// 开关摄像头。
  Future<bool> setCameraEnabled(bool enabled);

  /// 切换扬声器/听筒路由（移动端有意义，Web 为 no-op）。
  Future<void> setSpeakerphone(bool on);

  /// 前后摄像头切换。
  ///
  /// 注意与"关闭摄像头"区分：这里不改变是否推流，只换镜头。
  /// Web 没有这个概念（多摄像头设备由浏览器/系统选择），默认 no-op；
  /// 原生实现转发引擎的 `switchCamera`。
  Future<void> switchCamera() async {}

  /// 是否真的有一枚活跃引擎正在频道里。
  ///
  /// ## 为什么需要这个
  ///
  /// 服务实例是**进程级单例**（`RtcServiceRegistry`），而通话页是
  /// **每个标签页一份**的前端状态。两者一混，就会出现「本标签页没有
  /// 引擎，却拿到了另一个标签页正在跑的那个引擎」——
  /// 于是调用方会去操作一个不属于自己的通话（真实的线上事故，
  /// 见 `active_call_page.dart` 的 `_join` 注释）。
  ///
  /// 默认返回 true 以兼容 Noop 实现；有引擎的实现应如实反映。
  bool get hasActiveEngine => true;

  /// 生成本实例下一次入会期望的 uid。
  ///
  /// uid 必须**由发起入会的一方现场生成并立刻记住**，不能在别处预算好
  /// 再传进来 —— 预算发生在页面 A、入会发生在页面 B 时，两者可能落在
  /// 不同的标签页，A 生成的值对 B 的引擎毫无意义。
  ///
  /// 默认实现便于测试替身沿用：直接返回入参。
  int allocateLocalUid({required String selfId, required String peerId, String nonce = ''}) =>
      LocalUidFactory.fallback(selfId: selfId, peerId: peerId);

  /// 由装配层报告一条**本地前置检查**的失败原因，让 UI 直接显示出来。
  ///
  /// 为什么需要它：这类原因（最典型的是「这个构建拿不到入会 token」）此前
  /// 只写进 `debugPrint`，而 release 包里没有控制台 —— 用户看到的是一通打不
  /// 通的电话或全黑的画面，日志里那句解释根本不在用户手上，排查只能靠猜。
  /// 实测代价（2026-09-23）：Android 包内 token 端点是相对路径（Web 能靠页面
  /// origin 补全、原生不能），表现为「Web 端一直正常、打成 APK 就两端全黑」。
  void reportLocalFailure(String message);
}

/// 支持视频渲染的服务额外实现这个接口。
///
/// 单独拆出来是因为 `NoopRtcService` 没有引擎可渲染，不该被迫实现一堆
/// 返回 null 的方法。UI 用 `is RtcVideoRenderable` 判断能否挂视频视图。
abstract class RtcVideoRenderable {
  /// 当前平台能否可靠地**同时**渲染远端画面与自视图。
  ///
  /// Web 端为 `false`，这不是我们能修的缺陷，是上游的平台限制：
  ///
  ///   - `agora_rtc_engine` 的 Web 实现官方标注为 **alpha**，且原文写明
  ///     「only been tested on **desktop** web」；
  ///   - 其桥接脚本 `iris-web-rtc.js` 里 `setupRemoteVideo` / `setView`
  ///     等渲染入口直接返回 `ERR_NOT_SUPPORTED`（即错误码 `-4`），
  ///     只有 `setupLocalVideo` 是真实实现的；
  ///   - 于是两路 canvas 并存时会**非确定性**地互相抢渲染资源，实测表现为
  ///     「有时只出远端、有时只出本地、有时两路全黑」，且每次结果都不一样。
  ///
  /// 因此走 iris 桥的 Web 端主动只渲染一路（远端），把自视图降级为状态
  /// 提示；原生端（Android/iOS）该值为 `true`，双路照常渲染。
  /// 直连 Agora Web SDK 4.24.8 的 `WebSdkRtcService` 该值为 `true`：
  /// 两路是各自独立的 <video>，没有渲染资源互抢的问题。
  ///
  /// 用能力位而不是在 UI 里判断平台：原生打包后这个值自动变成 `true`，
  /// 不需要回头改渲染代码。
  bool get supportsSelfPreview;

  /// 供 `AgoraVideoView` 绑定本端画面。
  ///
  /// [localUid] **必须传引擎实际分配的值**（`localUidListenable` 的值），
  /// 而不是入会时请求的 uid。两者不一致时用请求值绑定会得到黑屏：
  /// `VideoCanvas(uid: 0)` 在 Web 上的语义是「绑定本地预览」，
  /// 一旦引擎以别的 uid 入会，预览画面就不在 0 号 canvas 上了。
  ///
  /// 调用方应先确认 [supportsSelfPreview]；在 Web 上仍可调用，但拿到的是
  /// 一个**收不到帧的 canvas**，这正是要避免的。
  VideoViewController? localVideoController(int localUid);

  /// 供 `AgoraVideoView` 绑定指定远端 uid 的画面。
  VideoViewController? remoteVideoController(int remoteUid);

  /// 远端画面 uid（收到首帧后才有值）。
  ValueListenable<int?> get remoteUidListenable;

  /// 连接状态监听。
  ValueListenable<RtcConnectionState> get stateListenable;

  /// 质量监听。
  ValueListenable<RtcQualitySnapshot> get qualityListenable;

  /// 本端摄像头是否可用（false 时 UI 隐藏自视图）。
  ///
  /// 是 `ValueListenable` 而不是普通 getter：摄像头降级发生在 `join` 的
  /// **中段**（第一帧早已 build 完），普通 getter 读到的变化永远不会触发
  /// 重建 —— 自视图会一直挂着上一次的值。实测表现是「自视图是一块黑框，
  /// 但也没显示『摄像头不可用』图标」，因为 UI 从没被通知要重算。
  ValueListenable<bool> get cameraAvailableListenable;

  /// 引擎代次监听：值变化说明引擎被重建，旧的视频控制器已失效，UI 需重建。
  ValueListenable<int> get videoEpochListenable;

  /// 本地预览（`startPreview`）的失败原因，null 表示成功或尚未尝试。
  ///
  /// ## 为什么必须把它暴露出来
  ///
  /// `startPreview` 是**自视图能不能出画面**的直接前置：Web SDK 里
  /// 「打开视频能力」(`enableVideo`) 与「把采集绑到本地画布」
  /// (`startPreview` / `setupLocalVideo`) 是两件独立的事。
  ///
  /// 但它在 Web 上**已知会失败**（返回 -1），而失败被刻意设计成「只记日志、
  /// 不影响发送视频」—— 于是诊断面板看起来一切正常（`state: joined`、
  /// `pubVideo: yes`、`me` 有值），**唯独自视图是黑的**，且面板上没有任何
  /// 线索指向 preview。实测两端自视图同时不显示就是这个情形。
  ///
  /// 把它做成 Listenable 而不是字段：失败可能发生在入会中段，
  /// 第一帧早已 build 完，普通 getter 的变化不会触发重建。
  ValueListenable<String?> get previewErrorListenable;

  /// 本地预览是否已成功建立。
  ///
  /// 与 [previewErrorListenable] 是一对：一个回答「成了没」，
  /// 一个回答「没成是为什么」。自视图的渲染判据要读它，
  /// 而不是自己去猜「有没有画面」。
  ValueListenable<bool> get previewReadyListenable;

  /// 实际生效的本端 uid 监听。
  ///
  /// **不要用「页面自己记的 uid」去绑本地视图** —— 那个值只是入会请求，
  /// 不是网关实际分配的。两者不一致时（多标签页互相顶替最容易触发），
  /// 用请求值绑定会得到一块黑屏，而界面看起来一切正常。
  /// 入会成功后这个 Listenable 会变成真实值，UI 据此重建自视图。
  ValueListenable<int?> get localUidListenable;

  /// 当前频道名监听（未入会时为 null）。
  ///
  /// **远端视图必须监听它。** `remoteVideoController` 需要频道名来构造
  /// `RtcConnection`；如果 UI 在频道名赋值之前取了一次控制器（拿到 null）
  /// 却没人通知它重试，远端画面就会**永久**停在占位头像上 ——
  /// 这正是「两端都进通话页、但都看不见对方」的一种成因。
  ValueListenable<String?> get channelListenable;

  /// 本端是否真的在推摄像头画面。
  ///
  /// 与 [cameraAvailableListenable] 不同：后者是「设备可用」，这个是
  /// 「本通电话在推视频」。UI 用它区分「对方关了摄像头」与「还在等画面」。
  ValueListenable<bool> get publishingVideoListenable;

  /// **对端**视频流的真实状态（`onRemoteVideoStateChanged` 的最新值）。
  ///
  /// 这是排查「只有一端能看到画面」时**唯一能回答"对端到底有没有在推视频"**
  /// 的观测位。此前完全没有监听这个回调，导致面板上所有指标都是**本端的**
  /// ——「`pubVideo: yes`」说的是我自己在推，说明不了对端。
  /// 于是「对端没推」与「对端推了但我收不到」在面板上**完全无法区分**，
  /// 排查因此长期卡在猜测上。
  ///
  /// 取值与推论：
  ///   - `stopped` + `RemoteMuted` —— 对端关了摄像头（不是故障）
  ///   - `stopped` + `RemoteOffline` —— 对端离开了频道
  ///   - `starting` —— 收到对端第一个视频包，正在解码
  ///   - `decoding` —— 对端视频**正常解码播放**。
  ///     若此时本端画面仍是黑的 ⇒ 病灶在**渲染层**而非链路层
  ///   - `failed` / `frozen` —— 对端推流失败或卡住
  ///
  /// 这一位把「发布侧问题」与「渲染侧问题」彻底分开。
  ValueListenable<RemoteVideoState?> get remoteVideoStateListenable;

  /// **本端摄像头采集链路的权威状态**（`onLocalVideoStateChanged` 的最新值）。
  ///
  /// 为什么需要它：`pubVideo` 只说明"我打算推视频"，`preview` 只说明
  /// "预览绑没绑上画布"，`camera:` 只在 **抛异常** 时才有内容。这三者对
  /// 「摄像头到底采集到了没有」都是间接证据 —— 而浏览器拒绝权限、
  /// 摄像头被别的标签页占用、设备不存在这几类故障，**恰恰可能不抛异常**，
  /// 只是在采集层静默失败。
  ///
  /// 这一位直接把采集层的内部状态摊开：
  ///   - `capturing` —— 摄像头**正常工作中**（收到首帧即进入此态）
  ///   - `stopped` —— 未开始采集
  ///   - `encoding` —— 采集中且正在编码
  ///   - `failed` —— 采集失败，看 [localVideoReasonListenable] 判因
  ///
  /// 配合 [localVideoReasonListenable]，可以把"有没有权限"从推测变成事实：
  ///   - `failed` + `DeviceNoPermission` ⇒ 权限被拒（浏览器摄像头权限）
  ///   - `failed` + `DeviceBusy` ⇒ 摄像头被其它程序/标签页占用
  ///   - `failed` + `CaptureFailure` / `(8) 找不到设备` ⇒ 无摄像头或驱动异常
  ///   - `capturing` ⇒ **摄像头采集正常，权限问题被彻底排除**
  ValueListenable<LocalVideoStreamState?> get localVideoStateListenable;

  /// 本端摄像头状态变化的原因（配合 [localVideoStateListenable] 读）。
  ValueListenable<LocalVideoStreamReason?> get localVideoReasonListenable;

  /// 摄像头/视频链路的失败原因（null 表示正常）。
  ///
  /// 与「通话错误」分开：摄像头没起来只影响自视图，通话本身仍然成立。
  ValueListenable<String?> get cameraErrorListenable;

  /// 最近一次失败的可读原因（null 表示无错误）。
  ValueListenable<String?> get errorListenable;
}

/// 可注入 token 续期来源的服务实现额外实现这个接口。
///
/// 由通话页在入会前注入（`active_call_page._join`），避免 RTC 层
/// 反向依赖装配层的 `RtcTokenRegistry`。原生与 Web 两个实现都支持
/// 长通话续期，所以接线判据是这个接口而不是具体类型。
abstract class RtcTokenRefreshable {
  /// token 临期/失效时的重新获取入口。参数是频道名与实际 uid。
  Future<String?> Function(String channelId, int uid)? tokenRefresher;
}

/// 未接入 / 不支持的平台上的实现。
///
/// 不是「静默失败」：`available` 明确为 false，通话页据此显示「此设备无法
/// 建立真实音视频」，而不是让用户以为自己在打电话。
class NoopRtcService implements RtcService {
  NoopRtcService();

  @override
  bool get available => false;

  @override
  bool get hasActiveEngine => false;

  @override
  RtcConnectionState get connectionState => RtcConnectionState.idle;

  @override
  RtcQualitySnapshot get quality => const RtcQualitySnapshot();

  @override
  Future<void> join({
    required String channelId,
    required RtcMediaProfile profile,
    required int uid,
    String token = '',
  }) async {}

  @override
  Future<void> leave() async {}

  @override
  void reportLocalFailure(String message) {}

  @override
  Future<void> switchCamera() async {}

  @override
  Future<void> enableLocalVideoPublish(bool enabled) async {}

  @override
  Future<bool> setMuted(bool muted) async => false;

  @override
  Future<bool> setCameraEnabled(bool enabled) async => false;

  @override
  Future<void> setSpeakerphone(bool on) async {}

  @override
  int allocateLocalUid({
    required String selfId,
    required String peerId,
    String nonce = '',
  }) =>
      LocalUidFactory.fallback(selfId: selfId, peerId: peerId);
}

/// 入会 uid 的生成。
///
/// ## 为什么把它单独抽出来
///
/// uid 必须**由真正发起入会的一方现场生成**。之前的实现把「预算 uid」
/// 和「入会」分在两处：`CallSessionNotifier.start()` 里先算好写进内存，
/// 通话页稍后再拿这个值去入会。
///
/// 在多标签页下这一步是致命的：两个标签页各有一份独立的 Flutter 内存，
/// 但**共用同一个 `RtcServiceRegistry` 单例**。于是标签页 A 生成 uid 后
/// 去入会时会发现「注册表里已经有一个引擎」—— 那是标签页 B 的。
/// 如果实现对已有引擎直接复用，A 就会用 B 的引擎、带着 A 记的 uid 入会，
/// 而 B 的引擎频道根本不在同一个频道上。结果就是两端只有一边能看到画面。
///
/// 抽成工厂后，通话页可以在入会那一刻现取现用，并交由引擎层记住
/// （见 [RtcService.join] 的 `expectedUid` 语义）。
class LocalUidFactory {
  const LocalUidFactory._();

  /// 兜底实现：只做与入参的确定性映射，不引入随机性。
  ///
  /// 仅供没有真引擎的实现（Noop / 测试替身）使用 —— 它们没有
  /// 「跨标签页抢引擎」的问题，确定性反而让断言更好写。
  static int fallback({required String selfId, required String peerId}) {
    final int lo = _fnv1a('$selfId|$peerId', 0x811c9dc5, 0x01000193);
    final int hi = _fnv1a('$peerId|$selfId', 0x01000193, 0x811c9dc5);
    final int mixed = (lo ^ hi) & 0x7FFFFFFF;
    return mixed == 0 ? 1 : mixed;
  }

  static int _fnv1a(String input, int basis, int prime) {
    int hash = basis;
    for (final int unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * prime) & 0xFFFFFFFF;
    }
    return hash;
  }
}

/// Agora RTC 实现。
///
/// 生命周期：`join` 时初始化引擎并加入频道，`leave` 时离开并销毁。
/// 引擎实例刻意不跨通话复用 —— Agora 在重复 init/destroy 的边界上行为不一致，
/// 每次通话新建更可预测，成本也只是几百毫秒。
class AgoraRtcService
    implements RtcService, RtcVideoRenderable, RtcTokenRefreshable {
  AgoraRtcService({required this.appId});

  final String appId;

  /// 详见 [RtcVideoRenderable.supportsSelfPreview] 的技术依据。
  ///
  /// 判定只在编译期发生（`kIsWeb` 是编译期常量），Web 构建里这个分支
  /// 会被整段裁掉，不会有运行时代价。
  @override
  bool get supportsSelfPreview => !kIsWeb;

  RtcEngine? _engine;
  RtcConnectionState _state = RtcConnectionState.idle;
  RtcQualitySnapshot _quality = const RtcQualitySnapshot();

  /// 当前频道名，远端视图绑定需要它构造 RtcConnection。
  ///
  /// 这个字段是**远端画面能否渲染的前提**：`remoteVideoController` 需要
  /// 它来构造 `RtcConnection`。曾经它只是个普通字段，于是「频道名已赋值」
  /// 这件事从没被广播出去 —— 若 UI 恰好在它赋值前就取了控制器（返回 null），
  /// 之后就再也不会重试，远端画面永久停在占位头像上。
  /// 现在改成 [channelNotifier]，赋值/清空都会通知 UI 重建。
  String? _channelId;

  /// 频道名的可监听版本（见 [_channelId]）。
  ///
  /// 独立于 [localUidNotifier]：入会成功会先设 uid 再设频道名，
  /// 两者通知时机不同；只监听其中一个会漏掉另一个的变化。
  final ValueNotifier<String?> channelNotifier = ValueNotifier<String?>(null);

  /// 本端当前这通电话是否在推视频（`profile` 是视频 且 摄像头没有降级）。
  ///
  /// 只在 `joinChannel` 的 options 里用过一次、然后就丢掉是不够的：
  /// [`publishingVideoNotifier`] 需要在入会成功时回答「我到底在推视频吗」，
  /// 而这个答案在摄像头降级之后就不再等于 `profile == audioVideo`。
  bool _videoEnabled = false;

  /// 本端是否在发布摄像头画面。
  ///
  /// 与 [cameraAvailableNotifier] 的区别：那个表示「摄像头设备可用」，
  /// 这个是「当前这通电话是否真的在推视频」。对端关闭摄像头时后者为 false，
  /// 而前者仍为 true —— UI 靠它决定显示「对方关闭了摄像头」还是
  /// 「正在等待画面」。
  final ValueNotifier<bool> publishingVideoNotifier = ValueNotifier<bool>(false);

  /// **对端**视频流的真实状态，来自 `onRemoteVideoStateChanged`。
  ///
  /// 存在的理由见接口 [RtcService.remoteVideoStateListenable] 的注释：
  /// 这是唯一能回答「对端到底有没有在推视频」的观测位。缺了它，
  /// 「只有一端能看到画面」这个现象里，「对端没推」与「对端推了我收不到」
  /// 在面板上完全无法区分 —— 所有既有指标都是**本端的**。
  final ValueNotifier<RemoteVideoState?> remoteVideoStateNotifier =
      ValueNotifier<RemoteVideoState?>(null);

  /// 对端视频状态变化的原因，配合 [remoteVideoStateNotifier] 一起看。
  ///
  /// 同样是 `decoding`，「对端推了、本端在渲染」与「解码完成但没渲染」
  /// 是两种完全不同的病灶，只有 `reason` 能分开。
  final ValueNotifier<RemoteVideoStateReason?> remoteVideoReasonNotifier =
      ValueNotifier<RemoteVideoStateReason?>(null);

  /// **本端摄像头采集链路的权威状态**，来自 `onLocalVideoStateChanged`。
  ///
  /// 与 [remoteVideoStateNotifier] 构成一对：那一位回答「对端推没推」，
  /// 这一位回答「我自己到底采到画面没有」。
  ///
  /// 此前本端只有三个间接指标（`pubVideo` / `preview` / `camera:` 报错），
  /// 它们都无法区分「权限被拒」「设备被占用」「设备不存在」——
  /// 因为浏览器这几类失败**不一定抛异常**，只是采集层静默不工作。
  /// 结果就是「本端看起来一切正常（pubVideo: yes），对端却是黑屏」。
  final ValueNotifier<LocalVideoStreamState?> localVideoStateNotifier =
      ValueNotifier<LocalVideoStreamState?>(null);

  /// 本端摄像头状态变化的原因，配合 [localVideoStateNotifier] 读。
  ///
  /// 只有它能把 `failed` 拆成权限/占用/设备缺失三种可操作的处置：
  ///   - `DeviceNoPermission` → 引导用户开浏览器摄像头权限
  ///   - `DeviceBusy`         → 关掉占用摄像头的其它程序/标签页
  ///   - `CaptureFailure` / `(8)` → 摄像头硬件或驱动问题
  final ValueNotifier<LocalVideoStreamReason?> localVideoReasonNotifier =
      ValueNotifier<LocalVideoStreamReason?>(null);

  /// 续期用的 token 来源。由通话页注入，避免 RTC 层直接依赖
  /// `RtcTokenRegistry`（那是 UI/装配层的单例）。
  @override
  Future<String?> Function(String channelId, int uid)? tokenRefresher;

  /// 防止过期回调在极短时间里连续触发时重复取 token。
  bool _renewing = false;

  /// 入会确认计时器。
  ///
  /// `joining` 阶段的 `onError` 现在只记日志（那些错误常常是瞬时且可恢复的，
  /// 详见 `onError` 注释），失败与否改由「有没有等到 `onJoinChannelSuccess`」
  /// 判定。但这样一来，**真正失败的入会就没人置 failed 了** ——
  /// 界面会永远停在 joining。
  ///
  /// 所以必须有一个兜底计时期：超过 [kJoinConfirmTimeout] 仍未收到成功回调，
  /// 就认定失败并给出提示。这样两边的错都避开：
  /// 瞬时错误不误报，真失败也不会静默挂着。
  Timer? _joinWatchdog;

  static const Duration kJoinConfirmTimeout = Duration(seconds: 12);

  /// 远端有画面时触发（首个远端视频帧）。这是「真的通了」的硬证据。
  final ValueNotifier<int?> remoteUid = ValueNotifier<int?>(null);

  /// 状态变化通知，供 UI 监听。
  final ValueNotifier<RtcConnectionState> stateNotifier =
      ValueNotifier<RtcConnectionState>(RtcConnectionState.idle);

  /// 质量变化通知。
  final ValueNotifier<RtcQualitySnapshot> qualityNotifier =
      ValueNotifier<RtcQualitySnapshot>(const RtcQualitySnapshot());

  /// 引擎级错误，供 UI 显示可读提示。
  final ValueNotifier<String?> lastError = ValueNotifier<String?>(null);

  /// 实际生效的本端 uid。
  ///
  /// 与 [_localUid] 同时更新，额外以 `ValueListenable` 暴露是为了让 UI
  /// **能被通知**：`_localUid` 只在 `onJoinChannelSuccess` 时确定，
  /// 而那一刻通常晚于第一帧 build，没有通知就永远显示旧值。
  final ValueNotifier<int?> localUidNotifier = ValueNotifier<int?>(null);

  /// 本端 uid。
  ///
  /// **唯一可信的赋值来源是 `onJoinChannelSuccess` 回调**，不是 `join` 的入参。
  /// 入参只表达「我希望用这个 uid」，真实生效值以网关回调为准
  /// （频道里已存在同 uid 时 Agora 可能另分配）。UI 若拿入参去绑定本地
  /// 视图，而实际分配值不同，得到的就是一块永远黑着的画布。
  int? _localUid;

  /// 本端摄像头是否可用。
  ///
  /// 无摄像头设备上由 join 内的降级逻辑置 false，
  /// UI 据此隐藏自视图而不是显示一块永远黑着的画布。
  bool _cameraAvailable = true;

  /// 本次通话是否已经为「对端订阅竞态」做过一次视频发布抖动。
  ///
  /// 机制与理由见 [_rebounceLocalVideo] 的注释。这里是幂等标记：
  /// `onUserJoined` 在一通电话里可能触发多次（多端加入、或本端重连），
  /// 但补救只需一次 —— 重复抖动只会让对端画面无谓闪烁。
  bool _videoRebounced = false;

  /// 摄像头可用性的对外通知（见接口注释：必须是 Listenable）。
  final ValueNotifier<bool> cameraAvailableNotifier = ValueNotifier<bool>(true);

  /// 摄像头/视频链路失败的原始原因（null 表示没失败）。
  ///
  /// 只用于诊断展示。有它在，「自视图是黑框」这类问题就不用猜是
  /// 「设备没起来」还是「uid 绑错了」。
  final ValueNotifier<String?> cameraError = ValueNotifier<String?>(null);

  /// 引擎代次。每次 join 新建引擎后自增，用来让 UI 丢弃旧的视频控制器
  /// （`VideoViewController` 与具体引擎实例绑定，引擎换了旧控制器就是死的）。
  final ValueNotifier<int> localVideoEpoch = ValueNotifier<int>(0);

  /// 本地预览失败原因（null = 没失败）。
  ///
  /// 只用于诊断。它存在的理由见接口 [RtcService.previewErrorListenable] 的注释：
  /// `startPreview` 失败时自视图是黑的，而其余面板指标全部正常 ——
  /// 没有这一位就无法把它和「uid 绑错」区分开。
  final ValueNotifier<String?> previewError = ValueNotifier<String?>(null);

  /// 本地预览是否已建立成功。
  final ValueNotifier<bool> previewReady = ValueNotifier<bool>(false);

  /// **本端摄像头采集状态**（见接口 [RtcService.localVideoStateListenable]）。
  ///
  /// 这一位是「是不是权限问题」的唯一硬证据：`capturing` 就等于
  /// 摄像头确实在出帧，权限/占用/设备三类嫌疑一并排除。
  @override
  ValueListenable<LocalVideoStreamState?> get localVideoStateListenable =>
      localVideoStateNotifier;

  @override
  ValueListenable<LocalVideoStreamReason?> get localVideoReasonListenable =>
      localVideoReasonNotifier;

  int? get localUid => _localUid;

  RtcEngine? get engine => _engine;

  @override
  ValueListenable<int?> get remoteUidListenable => remoteUid;

  @override
  ValueListenable<RtcConnectionState> get stateListenable => stateNotifier;

  @override
  ValueListenable<RtcQualitySnapshot> get qualityListenable => qualityNotifier;

  @override
  ValueListenable<bool> get cameraAvailableListenable => cameraAvailableNotifier;

  @override
  ValueListenable<int> get videoEpochListenable => localVideoEpoch;

  @override
  ValueListenable<String?> get previewErrorListenable => previewError;

  @override
  ValueListenable<bool> get previewReadyListenable => previewReady;

  @override
  ValueListenable<int?> get localUidListenable => localUidNotifier;

  @override
  ValueListenable<String?> get channelListenable => channelNotifier;

  @override
  ValueListenable<bool> get publishingVideoListenable => publishingVideoNotifier;

  @override
  ValueListenable<RemoteVideoState?> get remoteVideoStateListenable =>
      remoteVideoStateNotifier;

  @override
  ValueListenable<String?> get cameraErrorListenable => cameraError;

  @override
  ValueListenable<String?> get errorListenable => lastError;

  @override
  void reportLocalFailure(String message) {
    lastError.value = message;
  }

  @override
  VideoViewController? localVideoController(int localUid) {
    final RtcEngine? engine = _engine;
    if (engine == null) return null;
    // 用引擎实际分配的 uid 绑定，而不是 0。
    // `uid: 0` 在 Web 上是「本地预览」的约定，但它和「我以哪个 uid 入会」
    // 是两件事：只在自己**就是** 0 号时才等价。实测多标签页互相顶替后
    // 引擎会分配一个非 0 的 uid，此时 0 号 canvas 收不到任何画面 ——
    // 表现正是「只看得到对方、自己那块是黑的」。
    return VideoViewController(
      rtcEngine: engine,
      canvas: VideoCanvas(uid: localUid),
    );
  }

  @override
  VideoViewController? remoteVideoController(int remoteUid) {
    final RtcEngine? engine = _engine;
    final String? channel = _channelId;
    if (engine == null || channel == null || remoteUid == 0) return null;
    return VideoViewController.remote(
      rtcEngine: engine,
      canvas: VideoCanvas(uid: remoteUid),
      connection: RtcConnection(channelId: channel),
    );
  }

  @override
  bool get available => true;

  @override
  bool get hasActiveEngine => _engine != null;

  @override
  int allocateLocalUid({
    required String selfId,
    required String peerId,
    String nonce = '',
  }) {
    // 随机而非派生：uid 会与「同一频道里的另一端」直接比较。
    // 若两端用对称的哈希派生，任何一处输入偏差都会让两个 uid 撞成同一个值 ——
    // Agora 把同 uid 视为「同一用户重新入会」，表现是后进者把先进者顶掉。
    // 随机值只需保证 31 位内不重复即可。
    final Random random = Random.secure();
    int uid = random.nextInt(0x7FFFFFFF);
    if (uid == 0) uid = 1;
    return uid;
  }

  @override
  RtcConnectionState get connectionState => _state;

  @override
  RtcQualitySnapshot get quality => _quality;

  /// 尝试建立本地预览，带**一次重试**，并把结果写进可观测状态。
  ///
  /// ## 为什么要重试
  ///
  /// `startPreview` 在 Web 上是已知的「慢且易失败」项：冷启动时摄像头的
  /// 授权/设备初始化可能还没完成，第一次调用就返回 `-1`；隔一小段时间
  /// 再调往往就成功了。只调一次的话，用户会永久失去自视图。
  ///
  /// ## 为什么失败也不能抛出
  ///
  /// 预览只影响「自己看到自己」，**绝不该影响通话本身**。所以这里把
  /// 失败吞在内部，改成写 [previewError] / [previewReady] 让 UI 知道 ——
  /// 这比抛异常或静默丢弃都好：前者会打断入会，后者让排查无从下手。
  Future<void> _tryStartPreview(RtcEngine engine) async {
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        await engine.startPreview();
        previewReady.value = true;
        previewError.value = null;
        return;
      } on Object catch (e) {
        debugPrint('[RTC] 本地预览第 ${attempt + 1} 次失败：$e');
        // 第一次失败后等一个帧间隔再重试 —— 给摄像头初始化留时间。
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 400));
        } else {
          previewReady.value = false;
          previewError.value = '$e';
        }
      }
    }
  }

  /// **抖动一次本地视频发布，给对端第二次订阅机会。**
  ///
  /// 调用时机：收到 `onUserJoined`（对端刚进频道）之后。
  ///
  /// 存在的理由见 `onUserJoined` 里那段长注释 —— 简言之：
  /// Web 桥接层在 `user-published` 事件里做自动订阅，但订阅前会检查
  /// `hasVideo`（= `_video_enabled_ && !_video_muted_ && _video_added_`）。
  /// 视频轨道比音频轨道创建得晚，所以对端收到事件时 `_video_added_`
  /// 可能还是 false，订阅**静默放弃且永不重试**，对端面板永久停在
  /// `rvState: stopped`。
  ///
  /// 桥接层没给应用层留显式订阅 API，唯一可行的杠杆是：
  /// **重新触发一次 `user-published`**。取消静音视频就会做到这一点，
  /// 而那时对端的 `hasVideo` 必然已就绪，订阅遂成功。
  ///
  /// ## 为什么是「静音再取消静音」而不是别的
  ///
  /// - `muteLocalVideoStream(true/false)` 在 Web 桥接层**已实现**
  ///   （`startCameraCapture` 那类未实现的 API 调了会让整通电话打不通，
  ///   这里已经确认过实现情况）。
  /// - 它只影响**发布**，不影响本地采集与预览 —— 用户自己的画面不中断。
  /// - 代价是这一瞬间对端可能收到一次 `RemoteMuted` 又 `RemoteUnmuted`，
  ///   在面板上表现为 `rvState` 闪一下，可接受。
  ///
  /// ## 幂等与安全
  ///
  /// 只在本端**确实在推视频**时才做；纯语音通话、或摄像头不可用时
  /// 直接跳过（那时没有视频轨道可抖动）。
  /// 整个过程吞掉异常：这是**补救手段**，它失败不该影响任何主流程。
  void _rebounceLocalVideo() {
    final RtcEngine? engine = _engine;
    if (engine == null) return;
    // 没在推视频就没有可抖动的轨道。这个判断必须与 `joinChannel` 的
    // `publishCameraTrack` 用同一个表达式，否则会在无摄像头的设备上
    // 白做一次无效调用。
    if (!_videoEnabled || !_cameraAvailable) return;

    // 同一个通话可能收到多次 onUserJoined（比如多端加入），
    // 但只有第一次需要补救 —— 后面的抖动只会制造无谓的状态闪烁。
    if (_videoRebounced) return;
    _videoRebounced = true;

    unawaited(() async {
      try {
        await engine.muteLocalVideoStream(true);
        // 300ms 足够让对端的事件循环跑完一轮 `user-published` 处理，
        // 又短到用户几乎无感。
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await engine.muteLocalVideoStream(false);
        debugPrint('[RTC] 已抖动本地视频发布，给对端第二次订阅机会');
      } on Object catch (e) {
        // 补救失败不该影响通话：这里只记日志。
        debugPrint('[RTC] 抖动本地视频发布失败：$e');
      }
    }());
  }

  /// 更新摄像头可用性，并**通知 UI**。
  ///
  /// 必须成对更新而不是只改字段：降级发生在 `join` 中段，
  /// 只改字段的话自视图永远读不到这个变化（见接口注释）。
  void _setCameraAvailable(bool value) {
    _cameraAvailable = value;
    cameraAvailableNotifier.value = value;
  }

  void _setState(RtcConnectionState next) {
    _state = next;
    stateNotifier.value = next;
  }

  void _setQuality(RtcQualitySnapshot next) {
    _quality = next;
    qualityNotifier.value = next;
  }

  @override
  Future<void> join({
    required String channelId,
    required RtcMediaProfile profile,
    required int uid,
    String token = '',
  }) async {
    // Android 的摄像头/麦克风是运行时权限，必须在 initialize/startPreview
    // 之前拿到 —— 否则预览只会静默失败成黑屏、对端听不到声音，UI 无任何
    // 报错。纯语音通话不弹摄像头授权框。iOS/Web 不走这里（内部自带守卫）。
    await ensureCallPermissions(video: profile == RtcMediaProfile.audioVideo);

    if (_engine != null) {
      // **不要**在已有引擎时复用：`_engine != null` 在多标签页下通常意味着
      // 「另一个标签页正在通话」（本实例是进程级单例，而页面是每标签页一份）。
      // 复用会让本标签页带着自己的 uid 去操作别人的频道，两端因此对不上。
      // 所以这里显式销毁（连带通知对方），再建自己的引擎。
      debugPrint('[RTC] join 时发现残留引擎，先释放（uid=$uid channel=$channelId）');
      await leave();
    }

    _localUid = uid;
    _channelId = channelId;
    channelNotifier.value = channelId;
    publishingVideoNotifier.value = false;
    _setCameraAvailable(true);
    cameraError.value = null;
    // 新一通电话：预览尚未建立。不复位的话，第二通开始时会顶着
    // 上一通的结果渲染，自视图的判据就失真了。
    previewReady.value = false;
    previewError.value = null;
    // 新一通电话要重新允许做一次订阅抖动，否则第二通电话会继承
    // 上一通的"已补救"标记，导致对端订阅竞态没人管。
    _videoRebounced = false;
    _setState(RtcConnectionState.joining);
    lastError.value = null;

    // **看门狗不能在这里起。** 它衡量的是「joinChannel 发出去了、多久没
    // 收到成功回调」，而不是「从进入这个函数起多久没收到」。
    //
    // 从这行往下到 `joinChannel` 之间，还压着六个 await 的引擎调用：
    // `initialize` / `enableAudio` / `enableVideo` / `enableLocalVideo` /
    // `setVideoEncoderConfiguration` / `startPreview`。桌面 Chrome 上
    // `startPreview` 是已知的慢且易失败项（本文件上方有专门的容错注释），
    // 冷启动还要等摄像头授权弹窗。这六项加起来超过 12 秒并不罕见。
    //
    // 一旦超了，看门狗就会在 `joinChannel` **还没发出去**的时候把状态置成
    // `failed`；随后 join 照样成功、`onJoinChannelSuccess` 也确实回来了 ——
    // 但两端时序不同（另一端可能更晚），界面上就会留下
    // 「`state: failed` + 红字 `Could not join the call` + 远端画面正常在播」
    // 这种自相矛盾的画面。实测两端截图正是这个组合。
    //
    // 所以：入会前先取消它，真正需要计时的时候（就在 joinChannel 之前）再起。
    _joinWatchdog?.cancel();
    _joinWatchdog = null;

    // 开发期守卫：频道名超长/非法时立刻失败。
    // 线上症状是 `Call authentication failed` —— 一个把排查引向
    // token / 证书方向的误导性报错（实际曾经是名字 72 > 64 上限）。
    assertChannelIdValid(channelId);

    final RtcEngine engine = createAgoraRtcEngine();
    _engine = engine;
    // 换引擎后旧控制器全部失效，交给 UI 重建。
    localVideoEpoch.value++;
    // 新引擎的远端 uid 必须清零：这是上一次通话的残留，
    // 不清的话自视图/远视图会拿旧 uid 去绑新引擎，得到黑屏。
    remoteUid.value = null;
    // 对端视频状态同理：上一通的 decoding/failed 留着会误导排查 ——
    // 会让人以为「对端这次推了」，而实际上还没收到任何对本端的证据。
    remoteVideoStateNotifier.value = null;
    remoteVideoReasonNotifier.value = null;
    // 本端采集状态同理：上一通的 `capturing` 留着会让下一通误判
    // 「摄像头是好的」，从而漏掉真正的权限/占用问题。
    localVideoStateNotifier.value = null;
    localVideoReasonNotifier.value = null;

    final int expectedUid = uid;

    try {
      await engine.initialize(RtcEngineContext(appId: appId));
    } on Object catch (e) {
      debugPrint('[RTC] 引擎初始化失败：$e');
      lastError.value = 'Could not start the call engine.';
      _setState(RtcConnectionState.failed);
      return;
    }

    engine.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
          // **入参 uid 与回调 uid 不一致是必须暴露的事实，不是噪音。**
          // 多标签页下曾出现「页面记着 uid=X、引擎实际以 uid=Y 入会」，
          // 于是本端把 X 当自己、把 Y 当远端 —— 看到的是自己的画面，
          // 却被告知那是对方（回环）。这里把两者都打出来。
          final int actual = connection.localUid ?? expectedUid;
          debugPrint('[RTC] joined channel=${connection.channelId} '
              'uid=$actual (requested=$expectedUid) elapsed=$elapsed');
          if (actual != expectedUid) {
            debugPrint('[RTC] ⚠️ 入会 uid 与请求不一致：请求 $expectedUid，'
                '实际 $actual。UI 必须使用实际值绑定本地视图。');
          }
          _localUid = actual;
          localUidNotifier.value = actual;

          // **入会成功就是成功的最终判据，必须把之前的失败痕迹清掉。**
          //
          // 实测踩到的时序：`joinChannel` 期间引擎会先抛一个 `onError`
          // （常见于「正在建立连接」阶段的瞬时错误），此时状态被置为
          // `failed`、`lastError` 也被写上；随后 join 其实**成功了**，
          // 但没人复位 —— 于是界面挂着红色 `Could not join the call`，
          // 同时远端画面正常在播（`remote` 有值）。
          // 这种「报错与可用画面共存」自相矛盾的画面，就是这条留下的。
          //
          // 成功的回调是**后到的、更权威的**信号，以它为准。
          _joinWatchdog?.cancel();
          lastError.value = null;
          // 是否在推视频：`video && 摄像头可用`。这个事实此前只写进了
          // `joinChannel` 的 options，UI 无从得知 —— 于是对端关摄像头时
          // 两端都永远显示「Waiting for video」，看起来像没连上。
          publishingVideoNotifier.value = _channelId != null && _videoEnabled;
          _setState(RtcConnectionState.joined);
        },
        // 官方文档（rtc/flutter quick-start）是在 onUserJoined 时就绑定远端视图，
        // 而不是等 onFirstRemoteVideoFrame。差别很实际：
        //   - 语音通话永远等不到「视频帧」，只在首帧赋值会导致远端画面永不出现
        //   - 对端关闭摄像头时同理
        //   - 视频通话里也会白白多等一个帧间隔
        // 所以这里**一收到 onUserJoined 就记下 uid**；首帧回调只用于日志诊断。
        onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
          debugPrint('[RTC] remote user joined uid=$remoteUid');
          // **对端已经进来了 —— 这通电话必然已经接通。**
          // 比本端自己的成功回调更强的证据：没有可用的频道，对端不可能出现。
          // 所以这里连同看门狗和失败痕迹一起清掉，避免出现
          // 「远端画面在播、本端却挂着 failed」这种自相矛盾的界面。
          _joinWatchdog?.cancel();
          _joinWatchdog = null;
          lastError.value = null;
          if (_state != RtcConnectionState.joined) {
            _setState(RtcConnectionState.joined);
          }
          this.remoteUid.value = remoteUid;

          // **对端进来后，抖动一次自己的视频发布 —— 绕过 Web 桥接层的订阅竞态。**
          //
          // 这是「只有一端有画面」的真正病根（前四轮的推论全部落空，
          // 包括曾误判的 `setChannelProfile`）。
          //
          // ## 缺陷机制（读 `web/vendor/iris-web-rtc.js` 得到）
          //
          // 自动订阅挂在 `user-published` 事件上，函数体是：
          //
          //   subscribeVideoTrack(e, t) {
          //     let n = ...getIrisClientByConnection(e.connection);
          //     if (!n) return;
          //     let i = n.irisClientState.autoSubscribeVideo || t;
          //     if (this._engine.globalState.enabledVideo && i && n.agoraRTCClient) {
          //       let t = n.agoraRTCClient.remoteUsers.find(t => t.uid === e.uid);
          //       if (!t || !t.hasVideo) return;        // ← 静默放弃，无重试
          //       yield n.agoraRTCClient.subscribe(t, "video")...
          //     }
          //   }
          //
          // 而 `hasVideo` 是三个内部标志的与：
          //   get hasVideo() {
          //     return this._video_enabled_ && !this._video_muted_ && this._video_added_
          //   }
          //
          // **竞态就在 `_video_added_`**：`user-published` 事件到达时，
          // 对端的视频轨道可能还没被加进来（`_video_added_` 仍为 false）。
          // 此时 `if (!t || !t.hasVideo) return;` 直接放弃 ——
          // **不重试、不打日志、不上报错误**，本端面板只会看到 `rvState: stopped`。
          //
          // 为什么音频没事：音频是通话必备项，`user-published(audio)` 触发时
          // `_audio_added_` 必定已就绪；视频轨道的创建**晚于**音频，
          // 所以只有视频落进了这个窗口。这解释了两端音频始终正常。
          //
          // 为什么是「有时这端、有时那端」：竞态的本质就是非确定性的，
          // 取决于两端 join 与发布视频的相对时序。
          //
          // ## 规避手段
          //
          // 桥接层**没有**给应用层留显式的订阅 API（Dart 侧
          // `subscribeRemoteVideoStream` 之类完全不存在），
          // `updateChannelMediaOptions` 也只更新状态、**不重新触发订阅**。
          // 唯一可用的杠杆是 `user-published` 事件本身的**可重复性**：
          // 取消静音视频会让 sdk 重新发 `user-published`，
          // 于是对端获得**第二次订阅机会** —— 而那时 `hasVideo` 必然已就绪。
          //
          // 所以这里做一次「静音 → 短暂等待 → 取消静音」。
          // 抖动窗口取 300ms：足够让对端的事件循环跑完一轮，
          // 又短到用户几乎无感（自己画面不中断，因为本地预览独立于发布）。
          _rebounceLocalVideo();
        },
        onUserOffline:
            (RtcConnection connection, int remoteUid, UserOfflineReasonType reason) {
          debugPrint('[RTC] remote user left uid=$remoteUid reason=$reason');
          this.remoteUid.value = null;
        },
        onFirstRemoteVideoFrame:
            (RtcConnection connection, int remoteUid, int width, int height, int elapsed) {
          debugPrint('[RTC] first remote frame uid=$remoteUid ${width}x$height');
          // 兜底：某些平台/场景下 onUserJoined 可能先于订阅到达，
          // 首帧是「远端画面确实存在」的最终证据，这里再确认一次。
          this.remoteUid.value = remoteUid;
        },
        // **对端视频流的真实状态（这一位回答「对端推没推」）。**
        //
        // 取值与推论（对照 `RemoteVideoState` / `RemoteVideoStateReason`）：
        //   - `stopped`  + `RemoteMuted`   → 对端关掉了摄像头（不是故障）
        //   - `stopped`  + `RemoteOffline` → 对端离开了频道
        //   - `starting`                   → 收到对端第一个视频包，正在解码
        //   - `decoding`                   → 对端视频**正常解码播放**
        //       ⇒ 若此时本端画面仍是黑的，病灶就在**渲染层**而非链路层
        //   - `failed` / `frozen`          → 对端推流失败或卡住
        //
        // 这一位把「发布侧问题」与「渲染侧问题」彻底分开。
        // **本端摄像头采集状态 —— 「是不是权限问题」的硬证据。**
        //
        // 浏览器上「拿不到摄像头画面」有三类原因，且**症状完全相同**：
        //   ① 用户拒绝了摄像头权限（Chrome 地址栏的锁图标）
        //   ② 摄像头被其它程序/另一个标签页占用
        //   ③ 设备压根不存在或驱动异常
        // 它们的共同点是：**都不一定抛异常**。所以只看 `camera:`
        // 那行报错（它只在抛异常时才有内容）会得出"没有权限问题"的
        // 错误结论 —— 实际上权限可能是被拒的，只是失败发生在采集层，
        // Dart 侧没收到任何异常。
        //
        // `onLocalVideoStateChanged` 是 SDK 内部采集层的直接上报，
        // 绕开了这个盲区。读法：
        //   - `capturing`  ⇒ **摄像头确实在出帧，权限已拿到**。
        //        此时若对端仍是黑屏，病灶 100% 在传输/订阅侧，与权限无关。
        //   - `failed` + `DeviceNoPermission` ⇒ 权限被拒（唯一的权限类答案）
        //   - `failed` + `DeviceBusy`         ⇒ 摄像头被占用
        //   - `failed` + `CaptureFailure`/8   ⇒ 无设备或硬件异常
        //
        // ⚠️ 注意 Web 桥接层**没有实现 `onPermissionError`**
        // （`iris-web-rtc.js` 里它直接返回 `ERR_NOT_SUPPORTED`），
        // 所以不能靠那个回调来判断权限 —— 那个回调在 Web 上收不到任何东西。
        // 这个回调在 Web 端是**已实现**的，才是可用路径。
        onLocalVideoStateChanged: (VideoSourceType source,
            LocalVideoStreamState state, LocalVideoStreamReason reason) {
          debugPrint(
              '[RTC] local video state source=$source state=$state reason=$reason');
          localVideoStateNotifier.value = state;
          localVideoReasonNotifier.value = reason;
        },
        // **对端**视频流的真实状态（这一位回答「对端推没推」）。
        onRemoteVideoStateChanged: (RtcConnection connection, int remoteUid,
            RemoteVideoState state, RemoteVideoStateReason reason, int elapsed) {
          debugPrint(
              '[RTC] remote video state uid=$remoteUid state=$state reason=$reason');
          remoteVideoStateNotifier.value = state;
          remoteVideoReasonNotifier.value = reason;
          // 远端视频开始解码 ⇒ 对端确实在推、且流到了本端。
          // 此时若 `remoteUid` 还是空，用这个更强的证据补上，
          // 避免因 onUserJoined 丢失而永久停在占位图上。
          if (state == RemoteVideoState.remoteVideoStateDecoding &&
              remoteUid > 0) {
            this.remoteUid.value = remoteUid;
          }
        },
        // Token 续期。官方 token-server 参考里点名了这两个回调，之前漏掉了：
        // 我们的 token 有效期 1 小时，而通话本身可能超过 1 小时（5 分钟任务循环多轮），
        // 不续期会在通话中途被网关踢出，现象是「通话中突然断线」，且客户端没有任何提示。
        onTokenPrivilegeWillExpire: (RtcConnection connection, String token) {
          debugPrint('[RTC] token 即将过期，尝试续期');
          _renewToken(connection.channelId ?? _channelId ?? '');
        },
        onRequestToken: (RtcConnection connection) {
          debugPrint('[RTC] token 已失效，尝试续期');
          _renewToken(connection.channelId ?? _channelId ?? '');
        },
        onRtcStats: (RtcConnection connection, RtcStats stats) {
          _setQuality(_quality.merge(
            lastmileDelayMs: stats.lastmileDelay,
            rxKBitRate: stats.rxKBitRate,
            txKBitRate: stats.txKBitRate,
          ));
        },
        onRemoteVideoStats:
            (RtcConnection connection, RemoteVideoStats stats) {
          _setQuality(_quality.merge(
            packetLossPercent: stats.packetLossRate?.toDouble(),
            frameLossPercent: stats.frameLossRate?.toDouble(),
            frozenPercent: stats.frozenRate?.toDouble(),
          ));
        },
        onError: (ErrorCodeType err, String msg) {
          debugPrint('[RTC] error $err $msg');
          // 已入会之后引擎仍会零星报错（网络抖动、单路订阅失败、编解码器
          // 回退……），这些**不影响通话本身**。若照样把 lastError 顶上，
          // 界面就会在「画面正常」的同时挂一条红色报错 —— 实测截图里
          // 出现过 `state: failed` 与可用的远端画面共存，就是这一类。
          //
          // 处置：入会成功后只记日志，不再污染用户可见的错误状态。
          // 真正让通话不可用的错误会走 `onLeaveChannel` 或 `onUserOffline`，
          // 那条路径才是用户该知道的「通话断了」。
          if (_state == RtcConnectionState.joined) {
            debugPrint('[RTC] 已入会，本次错误不影响通话，仅记录');
            return;
          }

          // **`joining` 阶段的错误只记日志，不置 failed。**
          //
          // `joinChannel` 内部是异步握手，期间抛出的错误常常是**瞬时且可恢复**的
          // （正在建立连接、ICE 候选重试、单路媒体协商失败……），而随后的
          // `onJoinChannelSuccess` 会证明它其实成功了。
          //
          // 实测事故：界面上同时出现红色 `Could not join the call`、
          // `state: failed`，以及**正常播放的远端画面**。成因就是 joining
          // 期间的这个瞬时 onError 把状态顶掉、而成功回调没被允许覆盖它。
          //
          // 所以 `joining` 阶段只记录；失败与否交给「有没有等到成功回调」
          // 来判定 —— 那个判据是可靠的（成功回调是后到的、更权威的信号）。
          if (_state == RtcConnectionState.joining) {
            debugPrint('[RTC] 入会过程中出现错误（可能是瞬时，等待成功回调确认）：'
                '$err $msg');
            return;
          }
          // 用统一的鉴权判定翻译一遍：SDK 的原始 msg 对用户没有意义，
          // 而「鉴权」和「网络」两类问题的处置方式完全不同。
          lastError.value = _isAuthRejection('$err $msg')
              ? 'Call authentication failed. Sign in again and retry.'
              : 'Connection problem. Check your network and retry.';
          _setState(RtcConnectionState.failed);
        },
        onLeaveChannel: (RtcConnection connection, RtcStats stats) {
          _setState(RtcConnectionState.ended);
        },
      ),
    );

    final bool video = profile == RtcMediaProfile.audioVideo;
    _videoEnabled = video;

    // 媒体准备失败不应该阻断入会：没有摄像头（或用户拒绝授权）时，
    // 仍然可以进频道走语音。所以这里逐项 try/catch，只降级不抛出。
    try {
      await engine.enableAudio();
    } on Object catch (e) {
      debugPrint('[RTC] 音频启用失败：$e');
      lastError.value = 'Microphone is unavailable.';
    }

    try {
      await engine.enableVideo();
      if (video) {
        // 顺序有讲究：先把采集/发送链路点亮，再开本地预览。
        await engine.enableLocalVideo(true);
        await engine.setVideoEncoderConfiguration(
          const VideoEncoderConfiguration(
            dimensions: VideoDimensions(width: 640, height: 480),
            frameRate: 24,
          ),
        );
        // 本地预览**不是**通话的必要条件：它只影响「自己看到自己的画面」。
        // 实测 Web 上 startPreview 会整个失败（返回 -1）却仍成功创建了摄像头轨道
        // （日志里能看到 create camera video success）。若把它和采集链路绑在同一个
        // try 里，一次预览失败就会把可用的摄像头一起丢掉、错降级成语音通话。
        // 所以这里单独兜住：预览失败只记日志，不影响发视频。
        await _tryStartPreview(engine);

        // ⚠️ **不要在这里调 `startCameraCapture`。**
        //
        // 曾经为了「确保采集真的起来」加过这一步，结果**两端同时打不通电话**，
        // 面板显示 `camera: AgoraRtcException(-4, null)`、`me: … (pending)`、
        // `state: failed`、`remote: none`，且两端一模一样。
        //
        // 原因：`startCameraCapture` 在 **Web 桥接层根本没有实现**，
        // `web/vendor/iris-web-rtc.js` 里它直接返回 `ERR_NOT_SUPPORTED`：
        //
        //   startCameraCapture_f3692cc(e){
        //     AgoraConsole.warn("RtcEngine_startCameraCapture_f3692cc
        //       not supported in this platform!");
        //     return this._engine.returnResult(!1, -ERR_NOT_SUPPORTED)
        //   }
        //
        // 而这个异常落在外层 `try` 里，直接把整段视频准备判成失败、
        // `_cameraAvailable` 被置 false → `publishCameraTrack: false` →
        // 引擎根本没开始工作 → `onJoinChannelSuccess` 永不触发 →
        // uid 停在 pending、看门狗 12 秒后报 failed。
        //
        // 官方（rtc/flutter quick-start）对 Web 的推荐顺序只有三步：
        //   enableVideo() → startPreview() → joinChannel(publishCameraTrack: true)
        // **没有任何「手动启动采集」的步骤** —— 摄像头轨道由
        // `enableVideo + startPreview + publishCameraTrack` 三者共同保证。
        // 而 `errJoinChannelRejected` 那类「空轨道」担忧，实际上由
        // `startPreview` 失败时轨道仍然可用这一点自洽解释。
        //
        // 教训：**平台桥接层「未实现」的 API，只会给你一个抽象的错误码，
        // 而后果往往比它看起来的严重得多**（此处：整通电话打不通）。
      } else {
        // 语音通话：不开摄像头，也不发布视频流。
        await engine.enableLocalVideo(false);
        await engine.muteLocalVideoStream(true);
      }
    } on Object catch (e) {
      // 典型情形：设备无摄像头 / 浏览器拒绝权限 / 无头环境无设备 /
      // **另一个标签页已独占摄像头**。降级为「只有音频」，
      // 而不是让整个通话失败。
      debugPrint('[RTC] 视频启用失败，降级为音频：$e');
      // 记下原始原因：诊断面板要显示它。这一条在排查「自视图是黑框」时
      // 是决定性的 —— 它把「摄像头没起来」和「绑定错了 uid」区分开。
      cameraError.value = '$e';
      _setCameraAvailable(false);
      publishingVideoNotifier.value = false;
      _videoEnabled = false;
      try {
        await engine.enableLocalVideo(false);
        await engine.muteLocalVideoStream(true);
      } on Object catch (inner) {
        debugPrint('[RTC] 关闭视频轨道也失败：$inner');
      }
    }

    // **把「我想推视频」收敛成「我实际能推视频」。**
    //
    // `_videoEnabled` 一开始只等于 `profile == audioVideo`（用户的意图）。
    // 但媒体准备阶段可能已经把摄像头降级掉（无设备 / 拒权限 /
    // `startPreview` 失败），这时 `_cameraAvailable` 是 false。
    // 若不对齐，`onJoinChannelSuccess` 里那句
    // `publishingVideoNotifier.value = _channelId != null && _videoEnabled`
    // 就会**撒谎**：面板显示 `pubVideo: yes`，实际上什么都没推 ——
    // 而对端看到的就是永久黑屏，两边都以为是链路问题。
    //
    // 判定必须与 `joinChannel` 的 `publishCameraTrack` 用同一个表达式，
    // 两处不一致本身就是 bug 的来源。
    if (!_cameraAvailable) {
      _videoEnabled = false;
    }

    // 到这里媒体链路已经就绪，紧接着就是真正的入会动作。**看门狗现在才起**：
    // 它计时的区间是「joinChannel 发出 → 收到成功回调」，这段才是它该管的。
    // 放在函数开头会让「开摄像头/开预览」的耗时被误算进入会超时（见上方注释）。
    _joinWatchdog?.cancel();
    _joinWatchdog = Timer(kJoinConfirmTimeout, () {
      if (_state != RtcConnectionState.joining) return;
      debugPrint('[RTC] 入会确认超时（${kJoinConfirmTimeout.inSeconds}s 未收到 '
          'onJoinChannelSuccess），判定失败');
      lastError.value = 'Could not join the call. Check your connection.';
      _setState(RtcConnectionState.failed);
    });

    try {
      // **频道模式：显式设为 communication（入会前，必须）。**
      //
      // ⚠️ **更正一条我说错的结论。** 这里原本写着「默认是 live streaming，
      // 这是「只有一端有画面」的真正病根」—— **那是错的**，两处都错：
      //
      // 1. **Web 桥接层的默认模式本来就是 communication**，不是 live：
      //
      //      // web/vendor/iris-web-rtc.js
      //      this.channelProfile =
      //        a.CHANNEL_PROFILE_TYPE.CHANNEL_PROFILE_COMMUNICATION
      //
      //    而 `setClientConfig()` 里 `t.channelProfile` 非空就直接采用，
      //    兜底的 `"live"` 根本走不到。所以设它等于**把同一个值又设一遍**。
      //
      // 2. 我曾把 Dart 侧枚举注释里的 `(Default)` 当成了 Web 的行为：
      //
      //      /// 1: (Default) Live broadcasting profile.
      //      channelProfileLiveBroadcasting,
      //
      //    那是**原生 SDK** 的默认值，不适用于 Web 桥接层。
      //
      // 实测佐证：加了这一句、部署、复测 —— 现象**毫无变化**。
      //
      // 真正的病根是**对端自动订阅的竞态**（视频轨道比音频晚就绪，
      // 订阅守卫 `if (!t || !t.hasVideo) return;` 静默放弃且永不重试），
      // 修法见 `_rebounceLocalVideo()`。
      //
      // ---
      //
      // 那为什么还留着这一句？因为它本身是**正确且规范**的：
      //
      // - 官方速查表要求视频通话用 `.communication` + `.broadcaster`：
      //     | 场景          | 频道模式        | 角色         |
      //     | Video calling | .communication  | .broadcaster |
      //     | Voice calling | .communication  | .broadcaster |
      // - **原生平台（iOS/Android 打包）的默认值可能确实不同** ——
      //   显式声明可以避免同一份代码在不同平台表现不一致。
      // - `setChannelProfile` 只能在入会前调用，入会后设置无效
      //   （官方："This method must be called and set before joinChannel,
      //   and cannot be set again after joining the channel."）。
      //   放在此处是花零成本买确定性，没有副作用。
      //
      // 结论：**保留，但不要再宣称它修好了什么。**
      await engine.setChannelProfile(
        ChannelProfileType.channelProfileCommunication,
      );
      await engine.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
      await engine.joinChannel(
        token: token, // 有证书模式必须传服务端签发的 AccessToken2；无证书传 ''。
        channelId: channelId,
        uid: uid,
        // 入会后由 autoSubscribeVideo 决定是否收远端视频；本端是否发布视频
        // 取决于摄像头是否可用，避免在无摄像头设备上让 join 直接失败。
        options: ChannelMediaOptions(
          autoSubscribeAudio: true,
          autoSubscribeVideo: video,
          publishCameraTrack: video && _cameraAvailable,
          publishMicrophoneTrack: true,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
        ),
      );
    } on Object catch (e) {
      debugPrint('[RTC] 加入频道失败：$e');
      // 已经明确失败了，看门狗再响一次只会把同一条错误覆盖成另一条，
      // 让用户看到「网络不通」和「入会超时」两条互相矛盾的提示。
      _joinWatchdog?.cancel();
      _joinWatchdog = null;
      _setState(RtcConnectionState.failed);
      // 区分「鉴权被拒」和「网络不通」：前者要用户去配 token，
      // 后者要用户查网络。含糊的「检查网络」会把配置问题引向错误方向。
      //
      // 注意：**频道名非法**也会走到这里，而网关给的是含糊的鉴权错误。
      // 所以本地再校验一次名字，把这类问题从「鉴权失败」里摘出来 ——
      // 否则排查会一路往 token / 证书方向跑偏（真实发生过）。
      final bool channelTooLong =
          channelId.length > kAgoraMaxChannelIdLength;
      lastError.value = channelTooLong
          ? 'This call could not start due to a configuration problem.'
          : _isAuthRejection('$e')
              ? 'Call authentication failed. Sign in again and retry.'
              : 'Could not join the call. Check your connection.';
    }
  }

  /// 网关因鉴权/证书问题拒绝入会时的错误特征。
  ///
  /// 实测有证书模式的 App ID 在 `token: ''` 时会返回
  /// `CAN_NOT_GET_GATEWAY_SERVER: dynamic use static key`，
  /// 以及 `errJoinChannelRejected`。
  static bool _isAuthRejection(String message) {
    final String m = message.toLowerCase();
    return m.contains('dynamic use static key') ||
        m.contains('errjoinchannelrejected') ||
        m.contains('invalid token') ||
        m.contains('invalidtoken') ||
        m.contains('token expired');
  }

  /// 取一枚新 token 并交给引擎续期。
  ///
  /// 失败不做任何用户可见的报错：续期本身是尽力而为的补救动作，
  /// 真过期了 `onRequestToken` 会再触发一次；如果最终仍失败，
  /// 网关会断开连接，届时交由连接状态机表现为「通话结束」。
  Future<void> _renewToken(String channelId) async {
    final RtcEngine? engine = _engine;
    final int? uid = _localUid;
    final Future<String?> Function(String, int)? refresher = tokenRefresher;
    if (engine == null || uid == null || refresher == null || _renewing) return;
    _renewing = true;
    try {
      final String? token = await refresher(channelId, uid);
      if (token == null || token.isEmpty) {
        debugPrint('[RTC] 续期未取到 token');
        return;
      }
      await engine.renewToken(token);
      debugPrint('[RTC] token 续期成功');
    } on Object catch (e) {
      debugPrint('[RTC] token 续期失败：$e');
    } finally {
      _renewing = false;
    }
  }

  @override
  Future<void> leave() async {
    // 离会后不该再有「入会确认」在跑，否则它会在一段时候后把状态顶成 failed，
    // 而那时用户其实已经正常结束了通话。
    _joinWatchdog?.cancel();
    _joinWatchdog = null;
    final RtcEngine? engine = _engine;
    _engine = null;
    _channelId = null;
    channelNotifier.value = null;
    publishingVideoNotifier.value = false;
    _localUid = null;
    // 离会后本端不再属于任何频道，uid 也随之失效。
    // 保留旧值会让「下一通电话的第一帧」用上一个通话的 uid 去绑本地视图。
    localUidNotifier.value = null;
    remoteUid.value = null;
    // 预览状态也是「上一通电话的残留」：不清的话下一通开始前，
    // 自视图会先按「预览已就绪」渲染一帧，然后又跳变。
    previewReady.value = false;
    previewError.value = null;
    // 对端视频状态也是残留：留着会让下一通的面板显示上一通的结论。
    remoteVideoStateNotifier.value = null;
    remoteVideoReasonNotifier.value = null;
    // 本端采集状态同样是残留。
    localVideoStateNotifier.value = null;
    localVideoReasonNotifier.value = null;
    if (engine == null) {
      _setState(RtcConnectionState.idle);
      return;
    }
    try {
      await engine.leaveChannel();
      await engine.release();
    } on Object catch (e) {
      debugPrint('[RTC] leave 时释放引擎失败：$e');
    }
    _setState(RtcConnectionState.idle);
  }

  @override
  Future<bool> setMuted(bool muted) async {
    final RtcEngine? engine = _engine;
    if (engine == null) return false;
    try {
      await engine.muteLocalAudioStream(muted);
      await engine.enableLocalAudio(!muted);
      return true;
    } on Object catch (e) {
      debugPrint('[RTC] 静音失败：$e');
      return false;
    }
  }

  @override
  Future<bool> setCameraEnabled(bool enabled) async {
    final RtcEngine? engine = _engine;
    if (engine == null) return false;
    try {
      await engine.enableLocalVideo(enabled);
      await engine.muteLocalVideoStream(!enabled);
      if (enabled) {
        // 与 join 里的口径一致：预览失败不算失败，开关本身成功即可。
        await _tryStartPreview(engine);
      }
      return true;
    } on Object catch (e) {
      debugPrint('[RTC] 摄像头开关失败：$e');
      return false;
    }
  }

  @override
  Future<void> setSpeakerphone(bool on) async {
    final RtcEngine? engine = _engine;
    if (engine == null) return;
    try {
      await engine.setEnableSpeakerphone(on);
    } on Object catch (e) {
      // Web 无听筒概念，忽略即可。
      debugPrint('[RTC] 扬声器路由设置跳过：$e');
    }
  }

  /// 被叫接听后打开本端视频发布。
  ///
  /// 入会时如果 mediaProfile 是 audioVideo，摄像头其实**已经开着**了
  /// （join 里 publishCameraTrack / enableLocalVideo 都按 video 走）。
  /// 所以这个方法主要服务另一种场景：被叫一开始以「只收不发」进频道
  /// （见 [RtcService.enableLocalVideoPublish] 的注释），接听后调 true。
  ///
  /// 实现刻意与 [setCameraEnabled] 分开：那个方法会 `muteLocalVideoStream`，
  /// 用来表达「我主动关了摄像头」；这里只是「我还没开始发布」。
  /// 两者在引擎里落到同一个开关上，但语义不同 —— 混用会让 UI 的
  /// 「摄像头开/关」按钮状态和真实媒体流对不上。
  @override
  Future<void> enableLocalVideoPublish(bool enabled) async {
    final RtcEngine? engine = _engine;
    if (engine == null) return;
    try {
      await engine.enableLocalVideo(enabled);
      await engine.muteLocalVideoStream(!enabled);
      if (enabled) {
        // 预览失败不影响发送视频（与 join 里的口径一致）。
        await _tryStartPreview(engine);
      }
    } on Object catch (e) {
      debugPrint('[RTC] 切换本端视频发布失败：$e');
    }
  }
  @override
  Future<void> switchCamera() async {
    try {
      await _engine?.switchCamera();
    } on Object catch (e) {
      debugPrint('[RTC] 切换摄像头失败：$e');
    }
  }
}

/// RTC 服务入口，装配方式与 `NotificationService` 一致。
class RtcServiceRegistry {
  RtcServiceRegistry._();

  static RtcService? _impl;

  /// 由 `main()` 装配。未装配时返回 no-op，保证任何平台都能启动。
  static void install(RtcService service) => _impl = service;

  static RtcService get instance => _impl ??= NoopRtcService();
}
