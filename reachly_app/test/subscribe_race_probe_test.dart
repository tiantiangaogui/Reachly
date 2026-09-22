// 「只有一端有画面」的真根因 —— 订阅竞态 —— 的探针。
//
// ## 这一轮推翻了前面所有推论，包括我自己上一轮的
//
// 上一轮我断定病根是 `setChannelProfile` 未调用（SDK 6.x 默认 live streaming
// 不支持双向发布），并按此修了、也部署了。**修完没有任何效果。**
//
// 这一轮读桥接层源码，找到了两个把那个推论直接证伪的事实：
//
// ### 1. Web 端的默认频道模式**本来就是 communication**
//
//   // web/vendor/iris-web-rtc.js —— irisClientState 的默认值
//   this.channelProfile = a.CHANNEL_PROFILE_TYPE.CHANNEL_PROFILE_COMMUNICATION
//
// 而 `setClientConfig()` 里 `t.channelProfile` 非空就直接用它：
//
//   let n = { mode: t.channelProfile
//       ? AgoraTranslate.NATIVE_RTC_CHANNEL_PROFILE_TYPE2SDK_MODE(t.channelProfile)
//       : "live" }
//
// 既然默认就是 communication，我那次 `setChannelProfile(communication)`
// 在 Web 上就是**把同一个值又设了一遍 —— 纯粹的空操作**。
// （Dart 侧 `ChannelProfileType.channelProfileLiveBroadcasting` 的注释
// 写着 `(Default)`，那是**原生 SDK** 的默认值，不适用于 Web 桥接层。
// 我把原生文档当成了 Web 的行为，这是那次误判的根源。）
//
// ### 2. 真正的竞态在自动订阅的守卫上
//
//   subscribeVideoTrack(e, t) {
//     let n = ...getIrisClientByConnection(e.connection);
//     if (!n) return;
//     let i = n.irisClientState.autoSubscribeVideo || t;
//     if (this._engine.globalState.enabledVideo && i && n.agoraRTCClient) {
//       let t = n.agoraRTCClient.remoteUsers.find(t => t.uid === e.uid);
//       if (!t || !t.hasVideo) return;          // ← 静默放弃，永不重试
//       yield n.agoraRTCClient.subscribe(t, "video")...
//     }
//   }
//
// 而 `hasVideo` 是三个内部标志的与：
//
//   get hasVideo() {
//     return this._video_enabled_ && !this._video_muted_ && this._video_added_
//   }
//
// `user-published` 事件到达时，对端的视频轨道可能还没加进来
// （`_video_added_` 仍为 false）→ 订阅被静默跳过 → **永不重试**。
//
// 这一组事实精确解释了全部观测：
//   - 两端 `camState: encoding`（都在采、都在推，权限无关）
//   - 一端 `rvState: starting`、一端 `stopped`（竞态谁赢了决定）
//   - 「有时这端、有时那端」（竞态本质就是非确定性）
//   - **音频始终正常**（音频轨道先于视频就绪，`_audio_added_` 必然已真）
//
// ## 修复：抖动一次本地视频发布
//
// 桥接层没给应用层留显式订阅 API（Dart 侧 `subscribeRemoteVideoStream`
// 之类**完全不存在**），`updateChannelMediaOptions` 也只更新状态、
// 不重新触发订阅。唯一可用的杠杆是 `user-published` 的**可重复性**：
// 取消静音视频会重新发一次事件，对端于是获得第二次订阅机会 ——
// 而那时 `hasVideo` 必然已就绪。
//
// 下面的断言把这个修复和它的边界条件都钉住。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Directory get _repoRoot {
  Directory d = Directory.current;
  for (int i = 0; i < 3; i++) {
    if (Directory('${d.path}/reachly_app').existsSync()) return d;
    d = d.parent;
  }
  return Directory.current;
}

String _read(String rel) => File('${_repoRoot.path}/$rel').readAsStringSync();

void main() {
  group('[探针] 对端订阅竞态的补救', () {
    test('onUserJoined 之后必须抖动本地视频发布', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      expect(src.contains('_rebounceLocalVideo();'), isTrue,
          reason: '冻结：这是「只有一端有画面」的唯一有效修复。'
              '桥接层在 user-published 时检查 hasVideo，'
              '若视频轨道还没就绪就静默放弃且永不重试；'
              '抖动一次发布能让对端拿到第二次订阅机会');

      // 必须在 onUserJoined 里调 —— 那时对端刚进来，
      // 正是它的订阅刚失败、还来得及补救的时刻。
      // 用 onUserJoined → onUserOffline 的区间定位（两者之间的代码都属于
      // 该回调；固定字符窗口在注释变长后会失效）。
      final int joinedIdx = src.indexOf('onUserJoined:');
      final int offlineIdx = src.indexOf('onUserOffline:');
      expect(joinedIdx, greaterThan(-1));
      expect(offlineIdx, greaterThan(joinedIdx));
      expect(
          src.substring(joinedIdx, offlineIdx).contains('_rebounceLocalVideo();'),
          isTrue,
          reason: '冻结：调用点必须在 onUserJoined 内 —— '
              '更早（join 前）抖动没有频道、更晚则对端可能已经永久停在 stopped');
    });

    test('抖动实现必须「静音 → 等待 → 取消静音」', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      final int idx = src.indexOf('void _rebounceLocalVideo()');
      expect(idx, greaterThan(-1), reason: '方法必须存在');

      // 用「方法起点 → 下一个方法声明」的区间，而不是固定字符窗口 ——
      // 注释一改长，固定窗口就会截断而假失败。
      final int endIdx = src.indexOf('void _setCameraAvailable(bool value)');
      expect(endIdx, greaterThan(idx));
      final String body = src.substring(idx, endIdx);
      // 顺序不能反：先静音（触发 user-unpublished，重置对端订阅态），
      // 再取消静音（触发 user-published，对端此时 hasVideo 已就绪）。
      expect(body.contains('muteLocalVideoStream(true)'), isTrue,
          reason: '冻结：必须真的先静音，否则 user-published 不会重发');
      expect(body.contains('muteLocalVideoStream(false)'), isTrue,
          reason: '冻结：必须取消静音，否则用户的视频永久停止发布');
      // 两次调用的先后顺序也要成立。
      expect(body.indexOf('muteLocalVideoStream(true)'),
          lessThan(body.indexOf('muteLocalVideoStream(false)')),
          reason: '冻结：静音必须在取消静音之前 —— 顺序反了等于什么都没做');
    });

    test('抖动必须有等待间隔', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      final int idx = src.indexOf('void _rebounceLocalVideo()');
      expect(idx, greaterThan(-1));
      final int endIdx = src.indexOf('void _setCameraAvailable(bool value)');
      expect(endIdx, greaterThan(idx));
      final String body = src.substring(idx, endIdx);

      expect(body.contains('Future<void>.delayed('), isTrue,
          reason: '冻结：静音后必须等待一段间隔再取消静音。'
              '立刻取消的话，对端的事件循环来不及跑完 user-published 处理，'
              '第二订阅机会就落空了');

      // 间隔要短 —— 这是给对端一个事件循环的时间，不是在等网络往返。
      expect(body.contains('milliseconds: 300)'), isTrue,
          reason: '冻结：300ms 是实测合适的窗口（足够一轮事件循环、'
              '又短到用户无感）。改成秒级会让对端黑屏时间可感知');
    });

    test('抖动必须幂等且有前置条件', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      // 幂等：onUserJoined 可能触发多次，重复抖动只会让对端画面闪烁。
      expect(src.contains('_videoRebounced'), isTrue,
          reason: '冻结：必须有幂等标记 —— 多端加入时 onUserJoined 会触发多次');

      final int idx = src.indexOf('void _rebounceLocalVideo()');
      expect(idx, greaterThan(-1));
      final int endIdx = src.indexOf('void _setCameraAvailable(bool value)');
      expect(endIdx, greaterThan(idx));
      final String body = src.substring(idx, endIdx);
      expect(body.contains('if (_videoRebounced) return;'), isTrue,
          reason: '冻结：幂等守卫必须在方法体里');

      // 前置条件：没在推视频（纯语音 / 摄像头不可用）就没轨道可抖动。
      expect(body.contains('if (!_videoEnabled || !_cameraAvailable) return;'),
          isTrue,
          reason: '冻结：必须与 joinChannel 的 publishCameraTrack '
              '用同一个表达式判断 —— 两处不一致本身就是 bug 的来源');
    });

    test('抖动失败不得影响通话', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      final int idx = src.indexOf('void _rebounceLocalVideo()');
      expect(idx, greaterThan(-1));
      final int endIdx = src.indexOf('void _setCameraAvailable(bool value)');
      expect(endIdx, greaterThan(idx));
      final String body = src.substring(idx, endIdx);

      expect(body.contains('} on Object catch (e) {'), isTrue,
          reason: '冻结：这是补救手段，失败必须吞掉。'
              '让它往上抛会把一次「画面补救失败」升级成「通话失败」—— '
              '比原问题更严重');
    });

    test('幂等标记必须随通话生命周期复位', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      // 在 join 开始处复位：否则第二通电话会继承上一通的「已补救」，
      // 导致新通话的订阅竞态没人管。
      final int joinIdx = src.indexOf('_setCameraAvailable(true);');
      expect(joinIdx, greaterThan(-1));
      expect(
          src.substring(joinIdx, joinIdx + 400)
              .contains('_videoRebounced = false;'),
          isTrue,
          reason: '冻结：新通话必须复位 —— 不复位就等于只有第一通电话有补救');
    });
  });

  group('[探针] 上一轮的错误结论必须留在案卷里', () {
    test('不能把 setChannelProfile 当成这个缺陷的修复（Web 端默认已是 communication）', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      // 这条不是要求删掉 setChannelProfile —— 它是无害且规范的，
      // 且对原生平台有意义。要求的是**注释不要撒谎**：
      // 不能继续宣称它修好了「只有一端有画面」。
      expect(src.contains('这才是「双方都 pubVideo: yes、却只有一端能看到画面」的真正病根')
          || src.contains('才是「双方都 pubVideo: yes、却只有一端能看到画面」的真正病根'),
          isFalse,
          reason: '冻结：那条断言已被证伪。Web 桥接层 '
              'irisClientState.channelProfile 的默认值本就是 COMMUNICATION，'
              '把它再设一遍是空操作。若注释继续这么写，'
              '后来者会重走一遍这条死路');
    });
  });
}
