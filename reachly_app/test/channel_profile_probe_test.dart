// 频道模式（channel profile）探针。
//
// ## 背景：这是「只有一端能看到画面」的真正病根
//
// 用户连续多轮实测，视频画面始终**只有一端能出**，且方向固定；语音一直正常。
// 最终定位到：**从未调用 `setChannelProfile`**，于是 SDK 用了默认模式。
//
// 关键事实（有官方文档原文支撑）：
//
//   1. **SDK 6.x 的默认频道模式是 live streaming（直播）**：
//        "The default channel profile after SDK initialization is
//         **live streaming**."
//      而 5.3.0 的文档写的是「默认 communication」——
//      **6.x 之后默认值变了**，这正是这个缺陷出现的时机。
//
//   2. 官方速查表要求视频通话必须用 communication 模式：
//        | 场景          | 频道模式        | 角色         |
//        | Video calling | .communication  | .broadcaster |
//        | Voice calling | .communication  | .broadcaster |
//
//   3. `setChannelProfile` **只能**在入会前调用：
//        "This method must be called and set before joinChannel,
//         and cannot be set again after joining the channel."
//
// ## 为什么现象能全部对上
//
// 直播模式的设计意图是「少数人推流、多数人观看」，**不支持双向对等推流** ——
// 而这正是视频通话的核心场景。于是：
//   - 两端 `pubVideo: yes`（都是 broadcaster，都想推）
//   - 一端 `rvState: stopped`（认为对端没推视频）
//   - 另一端 `rvState: starting` 卡住（收到首包但推不进 decoding）
//   - **只有一端有画面**，且方向固定
//   - **语音正常**（音频转发在两种模式下都可用 —— 这一路掩盖了问题，
//     让排查长期以为「链路是通的，只是视频有问题」）
//
// 下面的断言把这个结论固化成可翻转的守卫。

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
  group('[探针] 频道模式必须是 communication', () {
    test('setChannelProfile 必须被调用（且是 communication 模式）', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      expect(src.contains('setChannelProfile('), isTrue,
          reason: '冻结：必须显式设置频道模式。'
              'SDK 6.x 默认是 live streaming（直播），而直播模式**不支持'
              '双向对等推流** —— 视频通话会退化成「只有一端有画面」。'
              '这条断言是整轮排查的结论，改成注释掉就等于把病根放回去');

      expect(
          src.contains('ChannelProfileType.channelProfileCommunication'),
          isTrue,
          reason: '冻结：必须是 communication。用 liveBroadcasting 会让'
              '「少数人推、多数人看」的模型套在双向通话上，'
              '表现为一端 stopped、一端 starting 卡住');
    });

    test('setChannelProfile 必须在 joinChannel 之前调用', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      final int profileIdx = src.indexOf('setChannelProfile(');
      final int joinIdx = src.indexOf('await engine.joinChannel(');

      expect(profileIdx, greaterThan(-1));
      expect(joinIdx, greaterThan(-1));
      expect(profileIdx, lessThan(joinIdx),
          reason: '冻结：官方明确「must be called and set **before** joinChannel,'
              'and cannot be set again after joining」。'
              '放到 join 之后调用等于没设，且不会有任何报错提示 —— '
              '是最难查的一类失效');

      // 两者必须落在同一个 try 块里（紧邻），否则可能是散落在别处。
      expect(joinIdx - profileIdx, lessThan(400),
          reason: '冻结：设置点应与入会紧邻，避免出现'
              '「设了但被后续某处覆盖」的时序问题');
    });

    test('入会前不得把模式设成 liveBroadcasting', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');

      // 断言必须匹配**实际调用**，不能匹配裸字样 ——
      // 注释里会提到 `channelProfileLiveBroadcasting`（解释为什么不用它），
      // 用 `contains(...)` 会把解释性注释也判成违规。
      // 这里要求「枚举名 + 紧跟的调用形式」同时出现才算真的设置了。
      expect(
          RegExp(r'setChannelProfile\s*\(\s*'
                  r'ChannelProfileType\.channelProfileLiveBroadcasting')
              .hasMatch(src),
          isFalse,
          reason: '冻结：本项目是双向视频通话，任何地方都不该**设置**直播模式。'
              '若将来要支持直播场景，应当按通话类型分支，而不是全局改掉');

      // 反向确认：真正该设的那个必须存在（否则这条断言可能因为
      // 整个方法被删掉而假通过）。
      //
      // ⚠️ 这里原来写的是**带缩进的字面量**：
      //     'setChannelProfile(\n        ChannelProfileType.channelProfileCommunication'
      // 于是 2026-09-22 的 web-SDK 重构只给调用加了个**尾逗号**，
      // 断言就红了 —— 而 communication 明明设得好好的。
      // **源码断言不能把缩进和标点写死**：那测的是排版，不是行为。
      // 换成容错的正则：允许任意空白、允许尾逗号。
      expect(
          RegExp(r'setChannelProfile\s*\(\s*'
                  r'ChannelProfileType\.channelProfileCommunication\s*,?\s*\)')
              .hasMatch(src),
          isTrue,
          reason: '冻结：communication 是视频通话的正确模式，'
              '必须真的被设置（入会前），不能只出现在注释里');
    });
  });

  group('[探针] 角色与订阅必须与通话模型一致', () {
    test('必须是 broadcaster（双向通话双方对等）', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      expect(src.contains('ClientRoleType.clientRoleBroadcaster'), isTrue,
          reason: '冻结：双向通话双方都要推流，必须是 broadcaster');
      expect(src.contains('ClientRoleType.clientRoleAudience'), isFalse,
          reason: 'audience 只能收不能发，用在通话里会让对方永远看不到你');
    });

    test('视频通话必须自动订阅视频', () {
      final String src = _read('reachly_app/lib/core/services/rtc_service.dart');
      expect(src.contains('autoSubscribeVideo: video'), isTrue,
          reason: '冻结：不自动订阅视频，就收不到对端画面');
    });
  });
}
