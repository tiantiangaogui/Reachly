// 自视图（本地画面）链路探针。
//
// 冻结的结论来自 2026-09-21 的真机截图：两端 `pubVideo: yes`、`state: joined`、
// `remote` 都有值、`preview: ready` **双端都成立**，**但两端的自视图都不显示**
// （一端白框、一端黑块），且面板上**没有** `camera:` 红字。
//
// 关键推理链：
//   ① 没有 `camera:` 红字 → `_cameraAvailable == true`
//      （因为 `cameraError` 与 `_setCameraAvailable(false)` 是成对写入的）
//   ② `me` 有值 → `localUid != null`
//   ③ 于是自视图会走到 `localVideoController()` 并拿到一个**非 null** 控制器
//   ④ 但画面仍然是死的 → 说明「控制器有、帧没有」
//   ⑤ **`preview: ready` 也成立却仍然黑** → 排除了「startPreview 没成功」，
//      把病因逼到了渲染层本身
//
// 最终结论（已被上游文档与桥接源码双证）：这是**平台限制**，不是我们的缺陷 ——
//   - pub.dev 官方：`agora_rtc_engine` 的 Web 实现是 **alpha**，
//     原文「only been tested on **desktop** web」；
//   - 桥接脚本 `iris-web-rtc.js` 里 `setupRemoteVideo` / `setView` 直接返回
//     `ERR_NOT_SUPPORTED`（错误码 `-4`），只有 `setupLocalVideo` 有真实实现；
//   - 两路 canvas 并存时非确定性地互抢资源 → 实测「有时只出远端、有时只出本地」。
//
// 因此 Web 端**主动只渲染一路**（远端），自视图降级为摄像头状态图标。
// 下面把这两条因果都固定下来。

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
  group('[探针] 自视图的平台能力位（A 方案：Web 单路）', () {
    test('接口暴露 supportsSelfPreview 能力位', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      expect(src.contains('bool get supportsSelfPreview;'), isTrue,
          reason: '冻结：能力位必须在接口上，UI 才能据此决定渲不渲染自视图');
    });

    test('Web 端能力位为 false（平台限制，非缺陷）', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      expect(src.contains('bool get supportsSelfPreview => !kIsWeb;'), isTrue,
          reason: '冻结：Web = false。若有人改成 true，两路 canvas 会重新互抢资源，'
              '「有时只出远端、有时只出本地」的随机现象会复现');
    });

    test('自视图窗口已整体移除（比「降级」更强：不再有第二路渲染）', () {
      final String src =
          _read('reachly_app/lib/features/call/active_call_page.dart');

      // 历史：这里原本断言 `if (!r.supportsSelfPreview)` 存在 —— 也就是
      // 「保留自视图容器，但 Web 端不取本地控制器」。
      // 2026-09-22 按需求把自视图窗口**整个删掉**了：它在 Web 上一直是个
      // 空框（平台不出画面），占位置又没有信息量。移除是比降级更强的保证 ——
      // 连容器都没有，就不可能再创建第二路 canvas 去跟远端抢资源。
      expect(src.contains('_SelfPreview'), isFalse,
          reason: '_SelfPreview 已被移除，不得复活。'
              'Web 端两路 canvas 并存时互抢资源的随机现象靠「根本不做第二路」规避');
      expect(src.contains('supportsSelfPreview'), isFalse,
          reason: '通话页不再引用能力位 —— 自视图已无条件移除，'
              '不再需要按平台判断渲不渲染');

      // 决定性判据：页面里**零**个本地控制器调用点。
      final int callSites =
          RegExp(r'r\.localVideoController\(').allMatches(src).length;
      expect(callSites, 0,
          reason: '冻结：通话页不得再取本地视频控制器。'
              '数量非 0 说明有人把自视图接回来了');
    });

    test('本端摄像头状态仍有正向提示（降级不等于留白）', () {
      final String src =
          _read('reachly_app/lib/features/call/active_call_page.dart');
      // 自视图窗口删了，但「我的摄像头到底开没开」这件事必须还能看出来 ——
      // 否则用户无法区分「平台限制/已移除」与「我摄像头坏了」。
      expect(src.contains('_ConnectionBanner'), isTrue,
          reason: '冻结：通话页必须保留连接/采集状态提示条，'
              '它是自视图移除后唯一还能回答「我这边正常吗」的地方');
    });
  });

  group('[探针] 远端这一路必须被优先保证', () {
    test('远端渲染入口存在且绑定的是引擎回调给的 uid', () {
      final String src =
          _read('reachly_app/lib/features/call/active_call_page.dart');
      // 同 `remote_video_state_probe_test`：远端渲染入口在 2026-09-22 的
      // web-SDK 重构里换了承载物（`RtcVideoRenderable` + `RtcVideoSurfaceView`），
      // 断言随之指向新结构，但守的是同一件事：**远端这一路不能被挡掉**。
      expect(src.contains('RtcVideoSurfaceView('), isTrue,
          reason: '冻结：远端是唯一保留的视频路，不能被任何守卫挡掉');
      expect(src.contains('remoteUidListenable'), isTrue,
          reason: '冻结：远端 uid 必须来自引擎回调');
    });

    test('远端 uid 在 onUserJoined 就落位（不等首帧）', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      expect(src.contains('this.remoteUid.value = remoteUid;'), isTrue,
          reason: '冻结：语音通话与「对端关摄像头」都永远等不到视频帧，'
              '只靠 onFirstRemoteVideoFrame 赋值会让远端画面永不出现');
    });
  });

  group('[探针] 预览状态仍是有效观测位（诊断用）', () {
    test('previewReady 来自 startPreview 的真实结果（不是猜的）', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      expect(src.contains('await engine.startPreview();'), isTrue,
          reason: '必须真的调用 startPreview');
      expect(src.contains('previewReady.value = true;'), isTrue,
          reason: '成功路径要把它置 true');
      expect(src.contains('previewReady.value = false;'), isTrue,
          reason: '失败路径要把它置 false');
    });

    test('startPreview 失败必须被观测，而不是只进 debugPrint', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      expect(src.contains("previewError.value = '\$e';"), isTrue,
          reason: '冻结：失败原因必须写进可观测 notifier。'
              '此前只 debugPrint，导致面板全绿、自视图全黑，排查无从下手');
    });

    test('startPreview 有一次重试（Web 上它慢且易失败）', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      final bool hasRetryLoop = src.contains('for (int attempt = 0; attempt < 2; attempt++)');
      expect(hasRetryLoop, isTrue,
          reason: '冷启动时摄像头初始化可能还没好，第一次调用常返回 -1，'
              '重试一次能提高发布链路的成功率（发布仍需要它）');
    });

    test('诊断面板必须有一行 preview', () {
      final String src =
          _read('reachly_app/lib/features/call/active_call_page.dart');
      expect(src.contains("'preview',"), isTrue,
          reason: '冻结：面板要显示 preview 状态。'
              '「pubVideo: yes 但自视图黑」这一组合是 startPreview 失败的指纹');
    });
  });

  group('[探针] 预览状态的生命周期', () {
    test('离会时清掉预览状态（否则下一通顶着上一通的结果渲染）', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      // 取 leave() 的实现体（跳过接口里的空实现 stub）。
      final int leaveIdx =
          src.indexOf('Future<void> leave() async {', src.indexOf('class AgoraRtcService'));
      expect(leaveIdx, greaterThan(-1), reason: '应当有 AgoraRtcService.leave 实现');
      // 窗口取到下一个方法定义为止，而不是拍一个固定长度 ——
      // leave() 里有长注释，固定窗口会截断（这个探针自己踩过）。
      final int nextMethod = src.indexOf('\n  @override', leaveIdx + 10);
      final String leaveBody = src.substring(
        leaveIdx,
        nextMethod > leaveIdx ? nextMethod : leaveIdx + 3000,
      );
      expect(leaveBody.contains('previewReady.value = false;'), isTrue,
          reason: 'leave() 里必须复位');
      expect(leaveBody.contains('previewError.value = null;'), isTrue,
          reason: '失败原因也要清，否则下一通会顶着上一通的红字');
    });

    test('入会开始时清掉预览状态', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      final int joinIdx = src.indexOf('_setCameraAvailable(true);');
      expect(joinIdx, greaterThan(-1));
      final String joinBody = src.substring(joinIdx, joinIdx + 400);
      expect(joinBody.contains('previewReady.value = false;'), isTrue,
          reason: 'join 开头必须复位');
    });
  });

  group('[探针] 相机降级与预览失败必须可区分', () {
    test('cameraError 与 previewError 是两条独立通道', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      expect(src.contains('final ValueNotifier<String?> cameraError'), isTrue);
      expect(src.contains('final ValueNotifier<String?> previewError'), isTrue,
          reason: '两者处置完全不同：前者是设备/权限问题，'
              '后者是预览通道问题，混一条会看不出是哪一种');
    });

    test('接口把两者都暴露成 Listenable 而非普通 getter', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      expect(src.contains('ValueListenable<String?> get previewErrorListenable'), isTrue);
      expect(src.contains('ValueListenable<bool> get previewReadyListenable'), isTrue,
          reason: '失败/成功可能发生在入会中段，普通 getter 的变化不会触发重建');
    });
  });
}
