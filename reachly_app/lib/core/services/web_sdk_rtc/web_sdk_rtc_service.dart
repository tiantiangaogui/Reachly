/// Web 端 RTC 实现：直接封装 Agora Web SDK 4.24.8（`window.AgoraRTC`）。
///
/// 与 [AgoraRtcService]（原生端）语义逐条对齐，差异只在「JS 轨道模型」
/// 与「引擎 API 模型」的机械映射上。对齐的依据是 `rtc_service.dart` 里
/// 各字段的实测注释（看门狗时序、降级链、uid 以回调为准……），这里不重复。
///
/// 为什么 Web 不走 `agora_rtc_engine`：它的 Web 后端是官方标注 alpha 的
/// iris 桥（封 Web SDK 4.22.0），`setupRemoteVideo`/`setView` 直接返回
/// `ERR_NOT_SUPPORTED`，两路画面非确定性互抢、自视图被迫禁用 —— 这些是
/// 桥接层的结构性缺陷。直连生产级 Web SDK 后该层整体消失，
/// `_viewMap` 泄漏 / 事件句柄泄漏等白屏根因也随之不存在。
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/foundation.dart';

import '../rtc_service.dart';
import '../rtc_video_surface.dart';
import 'agora_web_bindings.dart' as web_sdk;
import 'web_video_registry.dart';

class WebSdkRtcService
    implements
        RtcService,
        RtcVideoRenderable,
        RtcWebVideoSurface,
        RtcTokenRefreshable {
  WebSdkRtcService({required this.appId});

  final String appId;

  web_sdk.AgoraWebClient? _client;
  web_sdk.AgoraWebTrack? _micTrack;
  web_sdk.AgoraWebTrack? _camTrack;

  bool _joined = false;
  bool _cameraAvailable = true;
  bool _videoEnabled = false;
  bool _renewing = false;
  int? _localUid;
  String? _channelId;
  RtcConnectionState _state = RtcConnectionState.idle;
  RtcQualitySnapshot _quality = const RtcQualitySnapshot();

  Timer? _joinWatchdog;
  Timer? _qualityTimer;
  static const Duration kJoinConfirmTimeout = Duration(seconds: 12);

  @override
  Future<String?> Function(String channelId, int uid)? tokenRefresher;

  // ---- 对外可观测状态（与 AgoraRtcService 同名同义） ----

  final ValueNotifier<RtcConnectionState> stateNotifier =
      ValueNotifier<RtcConnectionState>(RtcConnectionState.idle);
  final ValueNotifier<RtcQualitySnapshot> qualityNotifier =
      ValueNotifier<RtcQualitySnapshot>(const RtcQualitySnapshot());
  final ValueNotifier<String?> lastError = ValueNotifier<String?>(null);
  final ValueNotifier<int?> localUidNotifier = ValueNotifier<int?>(null);
  final ValueNotifier<String?> channelNotifier = ValueNotifier<String?>(null);
  final ValueNotifier<bool> publishingVideoNotifier =
      ValueNotifier<bool>(false);
  final ValueNotifier<int?> remoteUid = ValueNotifier<int?>(null);
  final ValueNotifier<RemoteVideoState?> remoteVideoStateNotifier =
      ValueNotifier<RemoteVideoState?>(null);
  final ValueNotifier<RemoteVideoStateReason?> remoteVideoReasonNotifier =
      ValueNotifier<RemoteVideoStateReason?>(null);
  final ValueNotifier<LocalVideoStreamState?> localVideoStateNotifier =
      ValueNotifier<LocalVideoStreamState?>(null);
  final ValueNotifier<LocalVideoStreamReason?> localVideoReasonNotifier =
      ValueNotifier<LocalVideoStreamReason?>(null);
  final ValueNotifier<bool> cameraAvailableNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<String?> cameraError = ValueNotifier<String?>(null);
  final ValueNotifier<int> localVideoEpoch = ValueNotifier<int>(0);
  final ValueNotifier<String?> previewError = ValueNotifier<String?>(null);
  final ValueNotifier<bool> previewReady = ValueNotifier<bool>(false);

  /// 视频面集合变化（轨道创建/销毁、引擎重建），驱动视频 Widget 重建。
  final ValueNotifier<int> surfaceEpoch = ValueNotifier<int>(0);

  @override
  bool get available => web_sdk.agoraWebSdkLoaded;

  /// 直连 Web SDK 后，本端/远端是两路独立的 <video>，没有 iris 时代的
  /// 渲染资源互抢问题 —— Web 从此可以双路渲染（自视图 UI 若恢复，直接可用）。
  @override
  bool get supportsSelfPreview => true;

  @override
  RtcConnectionState get connectionState => _state;

  @override
  RtcQualitySnapshot get quality => _quality;

  /// 与原生实现同口径：`_client != null` 表示本实例持有一枚引擎。
  /// 多标签页语义见 [RtcService.hasActiveEngine] 的注释。
  @override
  bool get hasActiveEngine => _client != null;

  @override
  int allocateLocalUid({
    required String selfId,
    required String peerId,
    String nonce = '',
  }) {
    // 与原生实现同口径：随机而非派生（派生会撞号，同 uid 互相顶掉）。
    final Random random = Random.secure();
    int uid = random.nextInt(0x7FFFFFFF);
    if (uid == 0) uid = 1;
    return uid;
  }

  // ---- 状态写入（字段与 Notifier 必须成对更新） ----

  void _setState(RtcConnectionState next) {
    _state = next;
    stateNotifier.value = next;
  }

  void _setQuality(RtcQualitySnapshot next) {
    _quality = next;
    qualityNotifier.value = next;
  }

  /// 成对更新而不是只改字段：降级发生在 `join` 中段，
  /// 只改字段的话 UI 永远读不到这个变化（见接口注释）。
  void _setCameraAvailable(bool value) {
    _cameraAvailable = value;
    cameraAvailableNotifier.value = value;
  }

  // ---- Listenable 暴露 ----

  @override
  ValueListenable<int?> get remoteUidListenable => remoteUid;
  @override
  ValueListenable<RtcConnectionState> get stateListenable => stateNotifier;
  @override
  ValueListenable<RtcQualitySnapshot> get qualityListenable => qualityNotifier;
  @override
  ValueListenable<bool> get cameraAvailableListenable =>
      cameraAvailableNotifier;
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
  ValueListenable<bool> get publishingVideoListenable =>
      publishingVideoNotifier;
  @override
  ValueListenable<RemoteVideoState?> get remoteVideoStateListenable =>
      remoteVideoStateNotifier;
  @override
  ValueListenable<LocalVideoStreamState?> get localVideoStateListenable =>
      localVideoStateNotifier;
  @override
  ValueListenable<LocalVideoStreamReason?> get localVideoReasonListenable =>
      localVideoReasonNotifier;
  @override
  ValueListenable<String?> get cameraErrorListenable => cameraError;
  @override
  ValueListenable<String?> get errorListenable => lastError;

  @override
  void reportLocalFailure(String message) {
    lastError.value = message;
  }

  /// Web 没有"切镜头"这个概念：多摄像头设备由浏览器/系统自己挑。
  /// 界面在 Web 端也不渲染这个按钮（见 `active_call_page` 的控制栏）。
  @override
  Future<void> switchCamera() async {}
  @override
  ValueListenable<int> get surfaceEpochListenable => surfaceEpoch;

  /// 原生类型的视频控制器在 Web 上无意义（渲染走 [RtcWebVideoSurface]）。
  @override
  VideoViewController? localVideoController(int localUid) => null;

  @override
  VideoViewController? remoteVideoController(int remoteUid) => null;

  // ---- 视频面（RtcWebVideoSurface） ----

  @override
  String? localSurfaceKey() =>
      _camTrack == null ? null : 'l_${localVideoEpoch.value}';

  @override
  String? remoteSurfaceKey(int remoteUid) {
    if (_channelId == null || remoteUid <= 0) return null;
    return 'r_${localVideoEpoch.value}_$remoteUid';
  }

  // ---- 入会/离会 ----

  @override
  Future<void> join({
    required String channelId,
    required RtcMediaProfile profile,
    required int uid,
    String token = '',
  }) async {
    if (_client != null) {
      // 与原生同口径：残留引擎多半是别的标签页/上一通的，不复用，先清掉。
      debugPrint('[RTC] join 时发现残留引擎，先释放（uid=$uid channel=$channelId）');
      await leave();
    }

    _localUid = uid;
    _channelId = channelId;
    channelNotifier.value = channelId;
    publishingVideoNotifier.value = false;
    _setCameraAvailable(true);
    cameraError.value = null;
    previewReady.value = false;
    previewError.value = null;
    _setState(RtcConnectionState.joining);
    lastError.value = null;
    remoteUid.value = null;
    remoteVideoStateNotifier.value = null;
    remoteVideoReasonNotifier.value = null;
    localVideoStateNotifier.value = null;
    localVideoReasonNotifier.value = null;

    // 与原生同口径：看门狗只覆盖「client.join 发出 → 成功确认」这一段，
    // 媒体准备（建轨、授权弹窗）的耗时不算进会超时。
    _joinWatchdog?.cancel();
    _joinWatchdog = null;

    // 开发期守卫：频道名超长/非法立刻失败（线上症状是误导性的鉴权报错）。
    assertChannelIdValid(channelId);

    final web_sdk.AgoraWebClient client = web_sdk.createAgoraWebClient();
    _client = client;
    // 引擎代次 +1：旧视频面全部失效，UI 据此重建。
    localVideoEpoch.value++;
    surfaceEpoch.value++;
    WebRtcVideoRegistry.releaseAll();

    final int expectedUid = uid;
    final bool video = profile == RtcMediaProfile.audioVideo;
    _videoEnabled = video;

    // 媒体准备失败不阻断入会：没有麦克风/摄像头时照样能进频道走降级通话。
    try {
      _micTrack = await web_sdk.createWebMicrophoneTrack();
    } on Object catch (e) {
      debugPrint('[RTC] 麦克风轨道创建失败：$e');
      lastError.value = 'Microphone is unavailable.';
    }

    if (video) {
      // 摄像头轨道创建 = 浏览器弹授权。调用方保证这发生在用户已表达
      // 接听意愿之后（被叫先以语音入会，见 enableLocalVideoPublish）。
      await _createCameraTrack();
      // 与原生收敛逻辑一致：「我想推视频」→「我实际能推视频」。
      if (!_cameraAvailable) {
        _videoEnabled = false;
      }
    }

    _attachClientEvents(client);

    _joinWatchdog?.cancel();
    _joinWatchdog = Timer(kJoinConfirmTimeout, () {
      if (_state != RtcConnectionState.joining) return;
      debugPrint('[RTC] 入会确认超时（${kJoinConfirmTimeout.inSeconds}s），判定失败');
      lastError.value = 'Could not join the call. Check your connection.';
      _setState(RtcConnectionState.failed);
    });

    try {
      // token 空串 = 无证书模式，按官方约定传 null。
      final JSAny? rawUid = await client
          .join(appId, channelId, token.isEmpty ? null : token, uid)
          .toDart;
      final int actual = web_sdk.intOfRaw(rawUid) ?? uid;
      _onJoinSucceeded(expectedUid: expectedUid, actual: actual);
    } on Object catch (e) {
      debugPrint('[RTC] 加入频道失败：$e');
      _joinWatchdog?.cancel();
      _joinWatchdog = null;
      _setState(RtcConnectionState.failed);
      // 与原生同口径：把「鉴权被拒」「频道名非法」「网络不通」分开提示。
      final bool channelTooLong =
          channelId.length > kAgoraMaxChannelIdLength;
      lastError.value = channelTooLong
          ? 'This call could not start due to a configuration problem.'
          : _isAuthRejection('$e')
              ? 'Call authentication failed. Sign in again and retry.'
              : 'Could not join the call. Check your connection.';
      return;
    }

    // 发布本地轨道：被叫以语音身份入会时只发音频，视频等接听后
    // 由 enableLocalVideoPublish 补发（浏览器授权时机的关键，见接口注释）。
    await _publishLocalTracks();

    _startQualitySampling();
  }

  void _onJoinSucceeded({required int expectedUid, required int actual}) {
    debugPrint('[RTC] joined channel=$_channelId uid=$actual '
        '(requested=$expectedUid)');
    if (actual != expectedUid) {
      debugPrint('[RTC] ⚠️ 入会 uid 与请求不一致：请求 $expectedUid，'
          '实际 $actual。UI 必须使用实际值绑定本地视图。');
    }
    _localUid = actual;
    localUidNotifier.value = actual;
    _joined = true;
    // 成功是最终判据：清掉此前的失败痕迹（与原生 onJoinChannelSuccess 同理）。
    _joinWatchdog?.cancel();
    _joinWatchdog = null;
    lastError.value = null;
    publishingVideoNotifier.value = _channelId != null && _videoEnabled;
    _setState(RtcConnectionState.joined);
  }

  /// 发布当前已创建的本地轨道（增量发布是 Web SDK 的原生能力）。
  Future<void> _publishLocalTracks() async {
    final web_sdk.AgoraWebClient? client = _client;
    if (client == null) return;
    try {
      final List<web_sdk.AgoraWebTrack> tracks = <web_sdk.AgoraWebTrack>[
        ?_micTrack,
        if (_camTrack != null && _videoEnabled) _camTrack!,
      ];
      if (tracks.isEmpty) return;
      await client.publish(web_sdk.trackArrayFrom(tracks)).toDart;
      if (_camTrack != null && _videoEnabled) {
        // 对应原生「采集中且正在编码」。
        localVideoStateNotifier.value =
            LocalVideoStreamState.localVideoStreamStateEncoding;
        localVideoReasonNotifier.value =
            LocalVideoStreamReason.localVideoStreamReasonOk;
      }
    } on Object catch (e) {
      debugPrint('[RTC] 本地轨道发布失败：$e');
      lastError.value = 'Connection problem. Check your network and retry.';
    }
  }

  /// 创建摄像头轨道。失败只降级、不抛出（与原生 join 的降级链一致）：
  /// 无设备 / 拒绝授权 / 被别的标签页独占都走这里。
  Future<void> _createCameraTrack() async {
    if (_camTrack != null) return;
    try {
      final web_sdk.AgoraWebTrack track = await web_sdk.createWebCameraTrack();
      // 与原生一致的编码档位：640x480@24。
      final JSObject encoder = JSObject();
      encoder['width'] = 640.toJS;
      encoder['height'] = 480.toJS;
      encoder['frameRate'] = 24.toJS;
      track.setEncoderConfiguration(encoder);
      // 本地预览 = 直接 play 进本端视频面。没有 iris 的 startPreview 那种
      // 「慢且易失败」问题，一次 play 即建立；失败也只影响自视图。
      final String key = localSurfaceKey() ?? 'l_${localVideoEpoch.value}';
      try {
        track.play(WebRtcVideoRegistry.containerFor(key));
        previewReady.value = true;
        previewError.value = null;
      } on Object catch (e) {
        debugPrint('[RTC] 本地预览失败：$e');
        previewReady.value = false;
        previewError.value = '$e';
      }
      _camTrack = track;
      surfaceEpoch.value++;
      _setCameraAvailable(true);
      localVideoStateNotifier.value =
          LocalVideoStreamState.localVideoStreamStateCapturing;
      localVideoReasonNotifier.value =
          LocalVideoStreamReason.localVideoStreamReasonOk;
      // 权限/占用/设备问题被拔掉摄像头或吊销权限时上报（对应 track-ended）。
      track.on(
        'track-ended',
        (JSAny? _) {
          debugPrint('[RTC] 摄像头轨道中断（设备拔出或权限被吊销）');
          localVideoStateNotifier.value =
              LocalVideoStreamState.localVideoStreamStateFailed;
          localVideoReasonNotifier.value =
              LocalVideoStreamReason.localVideoStreamReasonCaptureFailure;
          cameraError.value = 'Camera device was disconnected or revoked.';
          _setCameraAvailable(false);
          publishingVideoNotifier.value = false;
        }.toJS,
      );
    } on Object catch (e) {
      debugPrint('[RTC] 摄像头轨道创建失败，降级为音频：$e');
      cameraError.value = '$e';
      _setCameraAvailable(false);
      publishingVideoNotifier.value = false;
      _videoEnabled = false;
      localVideoStateNotifier.value =
          LocalVideoStreamState.localVideoStreamStateFailed;
      final (LocalVideoStreamState, LocalVideoStreamReason) mapped =
          _mapCameraFailure(e);
      localVideoStateNotifier.value = mapped.$1;
      localVideoReasonNotifier.value = mapped.$2;
    }
  }

  /// 浏览器异常 → 原生采集状态枚举。
  ///
  /// 这是「是不是权限问题」的硬证据来源（与原生
  /// `onLocalVideoStateChanged` 的诊断价值对齐）：
  /// `NotAllowedError` ⇒ DeviceNoPermission；设备占用 ⇒ DeviceBusy；
  /// 找不到设备 ⇒ DeviceNotFound；其余按 CaptureFailure 兜底。
  (LocalVideoStreamState, LocalVideoStreamReason) _mapCameraFailure(
      Object error) {
    final String message = '$error';
    final LocalVideoStreamReason reason = switch (message) {
      final String m
          when m.contains('NotAllowedError') || m.contains('Permission') =>
        LocalVideoStreamReason.localVideoStreamReasonDeviceNoPermission,
      final String m
          when m.contains('NotReadableError') || m.contains('TrackStart') =>
        LocalVideoStreamReason.localVideoStreamReasonDeviceBusy,
      final String m
          when m.contains('NotFoundError') || m.contains('Overconstrained') =>
        LocalVideoStreamReason.localVideoStreamReasonDeviceNotFound,
      _ => LocalVideoStreamReason.localVideoStreamReasonCaptureFailure,
    };
    return (LocalVideoStreamState.localVideoStreamStateFailed, reason);
  }

  // ---- 客户端事件（对照原生 RtcEngineEventHandler 的语义） ----

  void _attachClientEvents(web_sdk.AgoraWebClient client) {
    // 连接状态机。瞬时态（RECONNECTING 等）只记日志 —— 与原生
    // 「瞬时错误不误报」的口径一致，失败判定交给看门狗/离线事件。
    //
    // 入会成功的判据**不在这里**：`join()` 的 promise 以网关实际分配的
    // uid 兑现，那才是 `_onJoinSucceeded` 的唯一入口。若在这里也置成功，
    // 会把「请求 uid」当「实际 uid」发出去 —— 网关另分配时 UI 会拿错号
    // 绑视频面（黑屏）。
    client.on(
      'connection-state-change',
      (JSAny? cur, JSAny? prev, JSAny? reason) {
        final String state = (cur as JSString?)?.toDart ?? '';
        debugPrint('[RTC] connection-state-change $state');
        if (state == 'DISCONNECTED') {
          // 对应原生 onLeaveChannel → ended。joining 阶段的失败由
          // 看门狗裁决（可能是瞬时断开）。
          if (_state == RtcConnectionState.joined) {
            _setState(RtcConnectionState.ended);
          }
        }
      }.toJS,
    );

    // 对端进频道立刻记 uid（不等视频首帧 —— 语音通话永远等不到首帧，
    // 这是原生注释里踩过的坑）。对端出现即证明通话已接通。
    client.on(
      'user-joined',
      (JSAny? userJs) {
        final web_sdk.AgoraWebUser user =
            web_sdk.AgoraWebUser.from(userJs as JSObject);
        final int uid = web_sdk.uidOf(user);
        debugPrint('[RTC] remote user joined uid=$uid');
        _joinWatchdog?.cancel();
        _joinWatchdog = null;
        lastError.value = null;
        if (_state != RtcConnectionState.joined) {
          _setState(RtcConnectionState.joined);
        }
        remoteUid.value = uid;
        // 注意：这里不需要原生实现的 _rebounceLocalVideo（订阅竞态补救）——
        // 那是 iris 桥自动订阅的缺陷；直连模型里订阅由下面的
        // user-published 显式执行，没有「静默放弃且永不重试」的窗口。
      }.toJS,
    );

    client.on(
      'user-left',
      (JSAny? userJs, JSAny? reason) {
        final web_sdk.AgoraWebUser user =
            web_sdk.AgoraWebUser.from(userJs as JSObject);
        debugPrint('[RTC] remote user left uid=${web_sdk.uidOf(user)}');
        remoteUid.value = null;
        remoteVideoStateNotifier.value = RemoteVideoState.remoteVideoStateStopped;
        remoteVideoReasonNotifier.value =
            RemoteVideoStateReason.remoteVideoStateReasonRemoteOffline;
        WebRtcVideoRegistry.clear(
            'r_${localVideoEpoch.value}_${web_sdk.uidOf(user)}');
      }.toJS,
    );

    // 显式订阅：这就是 iris 缺失的那半个能力（它自动订阅会静默失败）。
    client.on(
      'user-published',
      (JSAny? userJs, JSAny? mediaTypeJs) {
        final web_sdk.AgoraWebUser user =
            web_sdk.AgoraWebUser.from(userJs as JSObject);
        final String mediaType = (mediaTypeJs as JSString?)?.toDart ?? '';
        unawaited(_subscribeRemote(user, mediaType));
      }.toJS,
    );

    client.on(
      'user-unpublished',
      (JSAny? userJs, JSAny? mediaTypeJs) {
        final web_sdk.AgoraWebUser user =
            web_sdk.AgoraWebUser.from(userJs as JSObject);
        final String mediaType = (mediaTypeJs as JSString?)?.toDart ?? '';
        debugPrint('[RTC] remote unpublished uid=${web_sdk.uidOf(user)} $mediaType');
        if (mediaType == 'video') {
          // 对端关了摄像头（不是故障）。
          remoteVideoStateNotifier.value =
              RemoteVideoState.remoteVideoStateStopped;
          remoteVideoReasonNotifier.value =
              RemoteVideoStateReason.remoteVideoStateReasonRemoteMuted;
          WebRtcVideoRegistry.clear(
              'r_${localVideoEpoch.value}_${web_sdk.uidOf(user)}');
        }
      }.toJS,
    );

    // Token 续期（与原生一致：token 有效期 1 小时，长通话必须续）。
    client.on(
      'token-privilege-will-expire',
      (JSAny? _) {
        debugPrint('[RTC] token 即将过期，尝试续期');
        unawaited(_renewToken());
      }.toJS,
    );
    client.on(
      'token-privilege-did-expire',
      (JSAny? _) {
        debugPrint('[RTC] token 已失效，尝试续期');
        unawaited(_renewToken());
      }.toJS,
    );

    // exception 事件大多是可恢复的质量告警。与原生 onError 的口径一致：
    // 不污染用户可见的错误状态，只记日志（真正不可用会走断线/超时路径）。
    client.on(
      'exception',
      (JSAny? event) {
        debugPrint('[RTC] exception（不影响通话，仅记录）：$event');
      }.toJS,
    );
  }

  Future<void> _subscribeRemote(
      web_sdk.AgoraWebUser user, String mediaType) async {
    final web_sdk.AgoraWebClient? client = _client;
    if (client == null) return;
    final int uid = web_sdk.uidOf(user);
    try {
      await client.subscribe(user, mediaType).toDart;
      if (mediaType == 'video') {
        remoteVideoStateNotifier.value =
            RemoteVideoState.remoteVideoStateStarting;
        final web_sdk.AgoraWebTrack? videoTrack = user.videoTrack;
        if (videoTrack != null) {
          final String key = 'r_${localVideoEpoch.value}_$uid';
          videoTrack.play(WebRtcVideoRegistry.containerFor(key));
          // 已订阅并开始渲染 ⇒ 对端视频正常解码播放。
          // 与原生 onRemoteVideoStateChanged(decoding) 的诊断价值一致：
          // 此时若画面仍黑，病灶在渲染层而非链路层。
          remoteVideoStateNotifier.value =
              RemoteVideoState.remoteVideoStateDecoding;
          remoteVideoReasonNotifier.value =
              RemoteVideoStateReason.remoteVideoStateReasonRemoteUnmuted;
          remoteUid.value = uid;
        }
      } else if (mediaType == 'audio') {
        user.audioTrack?.play();
      }
    } on Object catch (e) {
      // 订阅失败不影响通话（音频可能仍正常）。与原生「入会后零星错误
      // 只记日志」的口径一致。
      debugPrint('[RTC] 订阅远端 $mediaType 失败（uid=$uid）：$e');
    }
  }

  // ---- 质量采样 ----

  void _startQualitySampling() {
    _qualityTimer?.cancel();
    // Web SDK 没有 onRtcStats/onRemoteVideoStats 推送，用 2s 轮询等价。
    _qualityTimer =
        Timer.periodic(const Duration(seconds: 2), (_) => _sampleQuality());
  }

  void _sampleQuality() {
    final web_sdk.AgoraWebClient? client = _client;
    if (client == null || !_joined) return;
    try {
      final JSObject? rtc = client.getRTCStats();
      final JSObject? local = client.getLocalVideoStats();
      final JSObject? remote =
          web_sdk.unwrapRemoteStats(client.getRemoteVideoStats());
      _setQuality(_quality.merge(
        lastmileDelayMs: web_sdk.numField(rtc, 'RTT')?.round() ??
            web_sdk.numField(rtc, 'lastmileDelay')?.round(),
        rxKBitRate: web_sdk.numField(remote, 'receiveBitrate')?.round(),
        txKBitRate: web_sdk.numField(local, 'sendBitrate')?.round(),
        packetLossPercent: web_sdk.numField(remote, 'packetLossRate'),
        frameLossPercent: web_sdk.numField(remote, 'frameLossRate'),
        frozenPercent: web_sdk.numField(remote, 'freezeRate'),
      ));
    } on Object catch (e) {
      // 采样失败不值得打扰任何人：拿不到数据时字段保持 null。
      debugPrint('[RTC] 质量采样失败：$e');
    }
  }

  // ---- Token 续期（与原生 _renewToken 同口径） ----

  Future<void> _renewToken() async {
    final web_sdk.AgoraWebClient? client = _client;
    final int? uid = _localUid;
    final Future<String?> Function(String, int)? refresher = tokenRefresher;
    if (client == null || uid == null || refresher == null || _renewing) return;
    _renewing = true;
    try {
      final String? token = await refresher(_channelId ?? '', uid);
      if (token == null || token.isEmpty) {
        debugPrint('[RTC] 续期未取到 token');
        return;
      }
      client.renewToken(token);
      debugPrint('[RTC] token 续期成功');
    } on Object catch (e) {
      debugPrint('[RTC] token 续期失败：$e');
    } finally {
      _renewing = false;
    }
  }

  static bool _isAuthRejection(String message) {
    final String m = message.toLowerCase();
    return m.contains('dynamic use static key') ||
        m.contains('errjoinchannelrejected') ||
        m.contains('invalid token') ||
        m.contains('invalidtoken') ||
        m.contains('token expired') ||
        m.contains('can_not_get_gateway_server') ||
        m.contains('ticket is invalid');
  }

  // ---- 控制面 ----

  @override
  Future<void> leave() async {
    _joinWatchdog?.cancel();
    _joinWatchdog = null;
    _qualityTimer?.cancel();
    _qualityTimer = null;

    final web_sdk.AgoraWebClient? client = _client;
    final web_sdk.AgoraWebTrack? mic = _micTrack;
    final web_sdk.AgoraWebTrack? cam = _camTrack;
    _client = null;
    _micTrack = null;
    _camTrack = null;
    _joined = false;
    _channelId = null;
    channelNotifier.value = null;
    publishingVideoNotifier.value = false;
    _localUid = null;
    // 与原生同口径：离会即清空所有「上一通的残留」。
    localUidNotifier.value = null;
    remoteUid.value = null;
    previewReady.value = false;
    previewError.value = null;
    remoteVideoStateNotifier.value = null;
    remoteVideoReasonNotifier.value = null;
    localVideoStateNotifier.value = null;
    localVideoReasonNotifier.value = null;

    WebRtcVideoRegistry.releaseAll();
    surfaceEpoch.value++;

    // 先停轨道再离会：释放摄像头/麦克风设备（灯要灭）。
    for (final web_sdk.AgoraWebTrack? track in <web_sdk.AgoraWebTrack?>[cam, mic]) {
      try {
        track?.stop();
        track?.close();
      } on Object catch (e) {
        debugPrint('[RTC] 释放轨道失败：$e');
      }
    }
    if (client == null) {
      _setState(RtcConnectionState.idle);
      return;
    }
    try {
      await client.leave().toDart;
    } on Object catch (e) {
      debugPrint('[RTC] leave 时离开频道失败：$e');
    }
    _setState(RtcConnectionState.idle);
  }

  @override
  Future<bool> setMuted(bool muted) async {
    final web_sdk.AgoraWebTrack? mic = _micTrack;
    if (mic == null) return false;
    try {
      // 与原生 enableLocalAudio 语义一致：关掉时释放麦克风设备。
      mic.setEnabled(!muted);
      return true;
    } on Object catch (e) {
      debugPrint('[RTC] 静音失败：$e');
      return false;
    }
  }

  @override
  Future<bool> setCameraEnabled(bool enabled) async {
    try {
      if (_camTrack == null && enabled) {
        await _createCameraTrack();
        final web_sdk.AgoraWebTrack? cam = _camTrack;
        if (cam == null) return false;
        if (_joined) {
          await _client
              ?.publish(web_sdk.trackArrayFrom(<web_sdk.AgoraWebTrack>[cam]))
              .toDart;
        }
        return true;
      }
      final web_sdk.AgoraWebTrack? cam = _camTrack;
      if (cam == null) return false;
      // 与原生 enableLocalVideo 语义一致：关掉时释放摄像头设备。
      cam.setEnabled(enabled);
      return true;
    } on Object catch (e) {
      debugPrint('[RTC] 摄像头开关失败：$e');
      return false;
    }
  }

  @override
  Future<void> setSpeakerphone(bool on) async {
    // Web 没有听筒/扬声器路由概念（与接口注释一致，no-op）。
  }

  /// 被叫接听后打开本端视频发布（浏览器摄像头授权发生在这个用户动作里）。
  ///
  /// 与原生实现分开于 [setCameraEnabled] 的理由相同（语义不同：
  /// 「我还没开始发布」≠「我主动关了摄像头」）。
  @override
  Future<void> enableLocalVideoPublish(bool enabled) async {
    if (_client == null) return;
    try {
      if (enabled) {
        _videoEnabled = true;
        await _createCameraTrack();
        final web_sdk.AgoraWebTrack? cam = _camTrack;
        if (cam == null) return;
        await _client!
            .publish(web_sdk.trackArrayFrom(<web_sdk.AgoraWebTrack>[cam]))
            .toDart;
        localVideoStateNotifier.value =
            LocalVideoStreamState.localVideoStreamStateEncoding;
        localVideoReasonNotifier.value =
            LocalVideoStreamReason.localVideoStreamReasonOk;
        // 与原生不同点（刻意的修正）：这里同步 publishingVideoNotifier。
        // 原生实现漏了这一步，被叫接听后面板会一直显示 pubVideo: no。
        publishingVideoNotifier.value = true;
      } else {
        _videoEnabled = false;
        final web_sdk.AgoraWebTrack? cam = _camTrack;
        if (cam != null) {
          await _client!
              .unpublish(web_sdk.trackArrayFrom(<web_sdk.AgoraWebTrack>[cam]))
              .toDart;
        }
        publishingVideoNotifier.value = false;
        localVideoStateNotifier.value =
            LocalVideoStreamState.localVideoStreamStateStopped;
        localVideoReasonNotifier.value =
            LocalVideoStreamReason.localVideoStreamReasonOk;
      }
    } on Object catch (e) {
      debugPrint('[RTC] 切换本端视频发布失败：$e');
    }
  }
}
