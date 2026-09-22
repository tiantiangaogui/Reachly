// 本端摄像头采集状态的探针。
//
// ## 这一轮要回答的问题
//
// 用户问：**「能不能确认不是摄像头的权限问题？有一端是 PC Chrome 上测的，
// 会不会存在拿不到摄像头画面的情况？」**
//
// 这个问题**之前答不了**，因为本端只有三个间接指标：
//   - `pubVideo`  —— 只说明"我打算推视频"，是个意图标志位
//   - `preview`   —— 只说明"预览有没有绑上画布"
//   - `camera:`   —— **只在抛异常时才有内容**
//
// 而浏览器上「拿不到摄像头画面」有三类原因，**症状完全相同**：
//   ① 用户拒绝了摄像头权限（Chrome 地址栏的锁图标）
//   ② 摄像头被其它程序 / 另一个标签页占用
//   ③ 设备不存在或驱动异常
//
// 它们的共同点：**都不一定抛异常**。所以「`camera:` 那行没报错」
// 推不出「权限没问题」—— 失败可能整个发生在采集层，Dart 侧毫无知觉。
// 这就是之前那个推理链条最脆弱的环节。
//
// ## 结论靠什么成立
//
// `onLocalVideoStateChanged` 是 SDK 内部采集层的**直接上报**，绕开了这个盲区。
// 它的 `capturing` 状态等价于「摄像头确实在出帧」，权限/占用/设备三类
// 嫌疑一并排除。所以这一轮补的是**判决性观测位**，不是又一个猜测。
//
// ⚠️ 顺带记下一个坑：Web 桥接层**没有实现 `onPermissionError`**
// （`iris-web-rtc.js` 里它直接 `return ERR_NOT_SUPPORTED`）。
// 那个回调名字最贴题，却是死路 —— 在 Web 上收不到任何东西。
// 下面第一条断言就是把这个坑钉住。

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
  group('[探针] 本端摄像头采集状态必须可观测', () {
    test('必须注册 onLocalVideoStateChanged 回调', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      expect(src.contains('onLocalVideoStateChanged:'), isTrue,
          reason: '冻结：这是「是不是摄像头权限问题」的唯一硬证据来源。'
              '没有它，浏览器拒权限/摄像头被占用/无设备这三类失败'
              '在面板上全都表现为「一切正常但对端黑屏」');

      // 三个参数缺一不可：state 是主判据，reason 才能把 failed 拆成
      // 权限/占用/无设备三种可操作的处置。
      expect(src.contains('LocalVideoStreamState state'), isTrue,
          reason: 'state 是主判据（capturing 即证明摄像头在出帧）');
      expect(src.contains('LocalVideoStreamReason reason'), isTrue,
          reason: 'reason 才能区分 NoPermission / DeviceBusy / CaptureFail —— '
              '三者的处置完全不同（开权限 / 关占用程序 / 换设备）');
    });

    test('必须用 onLocalVideoStateChanged 而不是 onPermissionError', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      // ⚠️ 这条是**否定断言**，防止后来者「顺手改得更贴题」。
      expect(src.contains('onPermissionError:'), isFalse,
          reason: '冻结：`onPermissionError` 在 Web 桥接层**未实现**'
              '（iris-web-rtc.js: "onPermissionError_f37c62b not supported '
              'in this platform!" → ERR_NOT_SUPPORTED），'
              '在 Web 上收不到任何回调。名字最贴题但走不通，'
              '加它只会制造「加了观测位却永远没数据」的假象');
    });

    test('接口暴露 localVideoStateListenable / localVideoReasonListenable', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      expect(
          src.contains(
              'ValueListenable<LocalVideoStreamState?> get localVideoStateListenable;'),
          isTrue,
          reason: '冻结：必须是 Listenable —— 采集状态变化发生在通话刚开始时，'
              '普通 getter 的变化不会触发 UI 重建');
      expect(
          src.contains(
              'ValueListenable<LocalVideoStreamReason?> get localVideoReasonListenable;'),
          isTrue,
          reason: 'reason 与 state 是两位，必须各自可订阅，'
              '否则「state 已变但 reason 还是旧值」会让标签短暂撒谎');

      expect(
          src.contains(
              'final ValueNotifier<LocalVideoStreamState?> localVideoStateNotifier'),
          isTrue,
          reason: '实现侧要有对应的 notifier');
      expect(
          src.contains(
              'final ValueNotifier<LocalVideoStreamReason?> localVideoReasonNotifier'),
          isTrue,
          reason: '实现侧要有对应的 notifier');
    });

    test('诊断面板必须显示 camState 这一行', () {
      final String src =
          _read('reachly_app/lib/features/call/active_call_page.dart');
      expect(src.contains("'camState'"), isTrue,
          reason: '冻结：必须能在面板上直接读到摄像头采集状态。'
              '用户截图里出现 `camState: capturing` 就等于当场排除权限问题；'
              '出现 `camState: failed(NoPermission)` 则是权限问题的铁证');

      // 失败时必须能看出具体原因，否则这一行只回答「坏了」不回答「为什么坏」。
      expect(src.contains('_localVideoReasonLabel'), isTrue,
          reason: '冻结：failed 必须带原因标签 —— '
              '「failed」本身对用户没有可操作性，'
              '「failed(NoPermission)」才指向具体动作');
    });

    test('reason 翻译必须覆盖权限/占用/无设备三类', () {
      final String src =
          _read('reachly_app/lib/features/call/active_call_page.dart');

      // 这三个是浏览器上真正会遇到的，必须各有独立标签。
      expect(src.contains("'NoPermission'"), isTrue,
          reason: '权限被拒是用户这次问的那个假设，必须有独立标签');
      expect(src.contains("'DeviceBusy'"), isTrue,
          reason: '摄像头被别的标签页占用是 Web 上极常见的「静默失败」来源');
      expect(src.contains("'CaptureFail'"), isTrue,
          reason: '采集失败（含无设备）必须与权限问题区分开');

      // DeviceSystemPressure 是「浏览器标签页太多 / CPU 打满」在采集层的表现，
      // 与权限无关，容易被误归因到权限上。
      expect(src.contains('localVideoStreamReasonDeviceSystemPressure'), isTrue,
          reason: '系统压力导致的采集不可用 ≠ 权限问题，必须单独可辨');
    });

    test('本端采集状态必须随通话生命周期复位', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      // 换引擎时清：新通话不该继承上一通的 capturing。
      final int engineIdx = src.indexOf('localVideoEpoch.value++;');
      expect(engineIdx, greaterThan(-1));
      expect(
          src.substring(engineIdx, engineIdx + 900)
              .contains('localVideoStateNotifier.value = null;'),
          isTrue,
          reason: '冻结：换引擎必须清 —— 上一通的 capturing 留着会让下一通'
              '误判「摄像头是好的」，从而漏掉真实的权限/占用问题（这恰好'
              '是本轮要防的那类假阴性）');

      // 离会时清。`previewError.value = null;` 出现多次，取最后一个（leave）。
      final int leaveIdx = src.lastIndexOf('previewError.value = null;');
      expect(leaveIdx, greaterThan(-1));
      expect(
          src.substring(leaveIdx, leaveIdx + 500)
              .contains('localVideoStateNotifier.value = null;'),
          isTrue,
          reason: '冻结：离会必须清，否则下一通开始前面板就带着旧结论');
    });
  });
}
