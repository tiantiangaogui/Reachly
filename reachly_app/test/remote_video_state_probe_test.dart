// 远端视频状态观测位的探针。
//
// ## 这一轮暴露的真实问题
//
// 用户实测：**只有一端能看到对方，另一端永远看不到**，且方向固定。
// 关键是：上一轮我加的自视图降级（Web 单路渲染）**没有改变这个现象** ——
// 如果病因真是「两路 canvas 互抢资源」，只留一路后就该稳定了。事实说明
// **不是资源争抢**，我上一轮的推论下得太快。
//
// ## 为什么排查长期卡住
//
// 面板上所有视频指标都是**本端的**：
//   - `pubVideo` 说的是我自己在不在推视频
//   - `preview` / `camera` 是我自己的预览与摄像头
//   - `state` / `rtcCh` 是我自己的连接
//
// 「对端到底有没有在推视频」这个问题，面板上**没有任何一栏能回答**。
// 于是下面两种完全不同的病灶在观测上**无法区分**：
//   (a) 对端根本没推视频  → 该改的是对端的发布链路
//   (b) 对端推了、流也到了本端，但本端没渲染 → 该改的是本端的渲染层
//
// `onRemoteVideoStateChanged` 是**唯一**能回答这个问题的回调，而它此前
// 完全没被监听（`grep` 全项目只有 `onRemoteVideoStats`，那只喂质量指标）。
//
// 所以这一轮补的是**观测位**，不是修 bug —— 先把 (a)/(b) 分开，再动手。
//
// 下面的断言把这个教训固定下来。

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
  group('[探针] 对端视频状态必须可观测', () {
    test('必须注册 onRemoteVideoStateChanged 回调', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      expect(src.contains('onRemoteVideoStateChanged:'), isTrue,
          reason: '冻结：这是唯一能回答「对端有没有在推视频」的回调。'
              '没有它，「对端没推」与「对端推了我收不到」在面板上无法区分 —— '
              '排查只能靠猜。曾经正是这个缺口让排查卡了多轮');

      // 签名必须完整：少了 state 或 reason 就分不出「在解码」与「解码完但没渲染」。
      expect(src.contains('RemoteVideoState state'), isTrue,
          reason: 'state 是主判据');
      expect(src.contains('RemoteVideoStateReason reason'), isTrue,
          reason: 'reason 才能区分 decoding 的两种来源：'
              '对端推了 vs 解码完成但没渲染');
    });

    test('接口暴露 remoteVideoStateListenable 作为观测位', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      expect(
          src.contains(
              'ValueListenable<RemoteVideoState?> get remoteVideoStateListenable;'),
          isTrue,
          reason: '冻结：必须是 Listenable —— 状态变化发生在通话中段，'
              '普通 getter 的变化不会触发 UI 重建');

      expect(src.contains('final ValueNotifier<RemoteVideoState?> remoteVideoStateNotifier'),
          isTrue,
          reason: '实现侧要有对应的 notifier');
    });

    test('诊断面板必须显示 rvState 这一行', () {
      final String src =
          _read('reachly_app/lib/features/call/active_call_page.dart');
      expect(src.contains("'rvState'"), isTrue,
          reason: '冻结：必须能在面板上直接读到对端视频状态。'
              '把它显示出来，用户截图就能一次性定位病灶在发布侧还是渲染侧');
    });

    test('decoding 时用更强的证据补上 remoteUid', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      expect(
          src.contains('state == RemoteVideoState.remoteVideoStateDecoding'),
          isTrue,
          reason: '冻结：远端视频开始解码 ⇒ 对端确实在推、流也到了本端。'
              '此时若 remoteUid 还空（onUserJoined 丢失），用这个更硬的证据补上，'
              '避免远端画面永久停在占位图上');
    });

    test('远端视频状态必须随通话生命周期复位', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      // 换引擎时清（新通话不该继承上一通的结论）
      final int engineIdx = src.indexOf('localVideoEpoch.value++;');
      expect(engineIdx, greaterThan(-1));
      expect(
          src.substring(engineIdx, engineIdx + 700)
              .contains('remoteVideoStateNotifier.value = null;'),
          isTrue,
          reason: '冻结：换引擎必须清，否则新通话会显示上一通的 decoding，'
              '让人误以为「对端这次推了」');

      // 离会时清。注意 `previewError.value = null;` 在本文件出现三次
      // （预览重试成功路径、join 开始、leave），所以必须取**最后一个**
      // —— 即 leave() 里那处，它紧跟着我们的复位语句。
      final int leaveIdx = src.lastIndexOf('previewError.value = null;');
      expect(leaveIdx, greaterThan(-1));
      expect(
          src.substring(leaveIdx, leaveIdx + 400)
              .contains('remoteVideoStateNotifier.value = null;'),
          isTrue,
          reason: '冻结：离会必须清，否则下一通开始前面板就带着旧结论');
    });
  });

  group('[探针] 「非确定性」不等于「资源争抢」', () {
    test('远端是唯一的视频路（自视图已整体移除，不是「降级」）', () {
      final String src =
          _read('reachly_app/lib/features/call/active_call_page.dart');

      // 历史：这里原本断言 `if (!r.supportsSelfPreview)` 存在（Web 端降级）。
      // 2026-09-22 自视图窗口被**整个删除**，那条判据随之作废 ——
      // 现在的保证更强：页面里连本地控制器都不取，第二路 canvas 不可能存在。
      //
      // ⚠️ 但这**并未解决**「只有一端有画面」那个问题 —— 它当时的真因是
      // `setChannelProfile`（SDK 6.x 默认 live streaming，不支持双向发布）。
      // 保留这条提醒：若将来有人以为「再砍点东西就好了」，先回看这段历史。
      // 接收者名不写死：只要求「不许取本地视频控制器」。
      // 原来写的是 `r\.localVideoController\(` —— 接收者一改名，
      // 这条断言就变成 0 匹配的**空断言**（照样绿）。
      final int localSites =
          RegExp(r'localVideoController\(').allMatches(src).length;
      expect(localSites, 0,
          reason: '冻结：通话页不得取本地视频控制器（自视图已移除）');

      // 远端渲染入口：2026-09-22 的 web-SDK 重构把它从
      // `r.remoteVideoController(remoteUid)` 搬到了
      // `RtcVideoRenderable` + `RtcVideoSurfaceView` 抽象上。
      // 断言跟着**意图**走，而不是跟着旧字面量走 ——
      // 意图是「远端这一路必须有渲染入口，且 uid 取引擎回调的那个」。
      expect(src.contains('RtcVideoSurfaceView('), isTrue,
          reason: '远端必须保留渲染入口 —— 它是唯一保留的视频路');
      expect(src.contains('remoteUidListenable'), isTrue,
          reason: '★ 远端 uid 必须取自引擎回调（remoteUidListenable），'
              '不能用会话里预估的那个 —— 两者不一致时画面会永久停在占位卡');
    });
  });
}
