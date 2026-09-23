import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 通话页（简化后）与挂断时序的源码断言。
///
/// ## 背景
///
/// 2026-09-22 用户提出两条：
///   1. 通话界面只保留「静音 + 挂断」两个功能，删掉摄像头开关、扬声器开关、
///      右上角网络监控、自己画面的空白窗口；
///   2. 「通话中挂断双方没同时退出通话界面」。
///
/// 第 2 条的真因是一个**时序**问题，不是「退出逻辑写错了」：原 `_hangUp`
/// 用 `await` 等终态写入完成、再等结算（多次网络写入）跑完，最后才跳转。
/// 于是本端退出时间 = 写往返 + 结算往返，而对端还要再多等一次推送 ——
/// 两端退出必然差一截。修法是「写出去就不等、先退出再结算」。
///
/// 这类「顺序错了但功能都对」的缺陷，行为测试很难稳定复现（依赖网络快慢），
/// 所以用源码断言把它钉住。
void main() {
  final String page = _read('lib/features/call/active_call_page.dart');
  // 断言「不得出现 X」时必须用**剥过注释的源码** ——
  // 本项目习惯在注释里写「原来有 `_camOff`，已删除」，直接搜原文会命中
  // 那句解释性注释，得到与事实相反的结论。（这个坑在探针测试里踩过多次。）
  final String pageCode = _stripComments(page);
  final String summary = _read('lib/features/call/call_summary_page.dart');
  final String providers =
      _read('lib/core/providers/reachly_providers.dart');

  group('[通话页] 只保留静音与挂断', () {
    test('控制条里恰好两个 _CallControl，且是 Mute 与 End', () {
      final String body = _methodBody(page, 'Widget build(BuildContext context)');
      expect(body, isNotEmpty, reason: '找不到通话页 build');

      final int controls =
          RegExp(r'_CallControl\(').allMatches(body).length;
      expect(
        controls,
        2,
        reason: '通话控制条应恰好有 2 个按钮（静音 + 挂断）。'
            '数量变多说明有人把摄像头/扬声器开关加回来了',
      );
      expect(body.contains("label: 'End'"), isTrue,
          reason: '必须有挂断按钮');
      expect(
        body.contains("label: _muted ? 'Unmute' : 'Mute'"),
        isTrue,
        reason: '必须有静音按钮',
      );
    });

    test('不得再有摄像头开关', () {
      expect(
        pageCode.contains('_toggleCamera'),
        isFalse,
        reason: '摄像头开关已按需求删除。它留着会让人以为关掉后对方看不到画面',
      );
      expect(
        pageCode.contains('setCameraEnabled'),
        isFalse,
        reason: '通话页不得再切换摄像头 —— 视频通话全程开启',
      );
      expect(
        pageCode.contains('_camOff'),
        isFalse,
        reason: '_camOff 状态已删除；留一个恒为 false 的字段会误导后续读者',
      );
    });

    test('不得再有扬声器开关', () {
      expect(
        pageCode.contains('setSpeakerphone'),
        isFalse,
        reason: 'Web 端没有听筒/扬声器之分，这个按钮点了没有可观测效果',
      );
    });

    test('不得再有右上角网络质量监控', () {
      final String body = _methodBody(page, 'Widget build(BuildContext context)');
      expect(
        body.contains('_QualityChip'),
        isFalse,
        reason: '右上角的网络质量 chip 已按需求删除',
      );
      expect(
        body.contains('rtcVideoProvider'),
        isTrue,
        reason: '远端画面与诊断面板仍需要 rtcVideoProvider —— '
            '删 chip 不等于把整个 provider 摘掉',
      );
    });

    test('不得再有自视图窗口', () {
      expect(pageCode.contains('_SelfPreview'), isFalse,
          reason: '自视图空白窗口已按需求删除');
      final int localSites =
          RegExp(r'r\.localVideoController\(').allMatches(pageCode).length;
      expect(localSites, 0,
          reason: '页面里不应再取本地视频控制器');
    });

    test('左下角诊断面板保留（用户要求删的是右上角那个）', () {
      expect(
        pageCode.contains('_RtcDiagnostics('),
        isTrue,
        reason: '排查「看不见对方」一直在用这个面板；'
            '用户明确要求删的是右上角网络监控，不是它',
      );
    });
  });

  group('[挂断] 不得在网络写入上阻塞退出', () {
    final String hangUp = _methodBody(page, 'Future<void> _hangUp()');

    test('写终态必须发出去就不等', () {
      expect(hangUp, isNotEmpty, reason: '找不到 _hangUp');
      expect(
        RegExp(r'await\s+CallSignalingService\.end\(').hasMatch(hangUp),
        isFalse,
        reason: '★ 回归风险点：`await CallSignalingService.end(...)` 会让本端退出'
            '多等一次完整网络往返，弱网下就是「挂了但半天不退」。'
            '对端还要再多等一次推送 —— 这正是「两端没同时退出」的来源',
      );
      expect(
        RegExp(r'unawaited\(\s*CallSignalingService\.end\(').hasMatch(hangUp),
        isTrue,
        reason: '终态写入必须是 unawaited 的（写失败只记日志，不阻断退出）',
      );
    });

    test('跳转发生在结算之前（不 await 结算）', () {
      final int nav = hangUp.indexOf("context.pushReplacement('/call/summary')");
      final int settle = hangUp.indexOf('_settleCall(');
      expect(nav, greaterThan(-1), reason: '_hangUp 必须跳转到摘要页');
      expect(settle, greaterThan(-1), reason: '找不到 _settleCall 调用');

      // 判据：跳转在结算调用**之前**。反过来写就等于让用户等结算。
      expect(
        nav < settle,
        isTrue,
        reason: '必须先退出通话页、再在后台结算。'
            '顺序反过来用户就要盯着通话页等结算写完',
      );
      // ⚠️ 这里原先断言的是 `await _settleAfterHangUp\(` **不出现** ——
      // 而那个方法名早已改成 `_settleCall`，lib 里查无此名，
      // 于是这条断言**永远为真**（假绿：真要有人写出 `await _settleCall(`
      // 它也不会红）。现在正面钉住真实写法。
      expect(
        RegExp(r'unawaited\(\s*_settleCall\(').hasMatch(hangUp),
        isTrue,
        reason: '结算必须 unawaited —— 它是「通话之外」的记账，不该拖住退出',
      );
      expect(
        RegExp(r'await\s+_settleCall\(').hasMatch(hangUp),
        isFalse,
        reason: '不得 await 结算：弱网下用户要盯着通话页等记账写完',
      );
    });

    test('采样必须在离会之前（离会后 quality 归零）', () {
      final int sample = hangUp.indexOf('_buildSample()');
      final int leave = hangUp.indexOf('rtcServiceProvider).leave()');
      expect(sample, greaterThan(-1));
      expect(leave, greaterThan(-1));
      expect(
        sample < leave,
        isTrue,
        reason: '判定依赖本次通话的真实质量；先离会再采样会拿到空值，'
            '让所有通话都被判成弱网',
      );
    });
  });

  group('[挂断] 收尾状态必须能自证「正在结算」', () {
    test('结算全程包在 try/finally 里，finally 一定复位', () {
      final String body = _methodBody(page, 'Future<void> _settleCall(');
      expect(body, isNotEmpty, reason: '找不到 _settleAfterHangUp');
      expect(body.contains('catch'), isTrue,
          reason: '结算失败不能抛出去 —— 它已经跑在页面之外，'
              '异常只会落进 console，而摘要页会永远转圈');
      expect(
        RegExp(r'finally\s*\{[\s\S]*?callEndPhaseProvider\.notifier\)\.reset\(\)')
            .hasMatch(body),
        isTrue,
        reason: '必须在 finally 里复位收尾状态，否则摘要页永远停在「结算中」',
      );
    });

    test('挂断方标记 settling；对端若真通过话也 settling，没接通才 peerEnded', () {
      expect(
        _methodBody(page, 'Future<void> _settleCall(')
            .contains('beginSettling()'),
        isTrue,
        reason: '挂断方要标记「结算中」',
      );
      // ⚠️ 这条在 2026-09-22 改口径：原来断言「被叫方一律 markPeerEnded」，
      // 那是旧模型（对端挂断时本端**完全不结算**）。实测那个模型会让
      // 「对方挂断的通话」在本端零记录、零等级进度。
      // 现在两端各自结算自己的那一份：真通过话 → beginSettling；
      // 没接通（declined/cancelled/timeout）才 markPeerEnded。
      final String peer = _methodBody(page, 'void _finishFromPeer(');
      expect(peer.contains('beginSettling()'), isTrue,
          reason: '真的通过话就要结算，摘要页才有真实结果');
      expect(peer.contains('markPeerEnded()'), isTrue,
          reason: '没接通时仍要给一句诚实的说明，而不是「没有可回顾的通话」');
    });

    test('摘要页区分「结算中」与「确实没有结果」', () {
      expect(
        summary.contains('CallEndPhase.settling'),
        isTrue,
        reason: '摘要页必须处理「还在结算」—— 否则挂断后第一眼看到的是'
            '「No call to review」，会被理解成通话记录丢了',
      );
      expect(
        summary.contains('CallEndPhase.peerEnded'),
        isTrue,
        reason: '摘要页必须处理「对端挂断、本端不结算」这一路',
      );
      expect(
        providers.contains('enum CallEndPhase'),
        isTrue,
        reason: 'CallEndPhase 枚举不存在',
      );
    });
  });
}

String _read(String relative) {
  final File f = File(relative);
  if (!f.existsSync()) {
    throw StateError('读不到文件：${f.absolute.path}');
  }
  return f.readAsStringSync();
}

/// 从方法签名处截出方法体（先剥注释、再跳过命名参数表）。
///
/// 两个坑都是实测踩过的，见 `avatar_profile_probe_test.dart` 同名 helper 的注释：
///   1. `///` 文档注释里会出现 `{}`，直接 `indexOf('{')` 会截错位置；
///   2. `foo({bool x = false}) async {` 里第一个 `{` 是**参数表**不是方法体。
String _methodBody(String source, String signature) {
  final int start = source.indexOf(signature);
  if (start < 0) return '';
  final String from = _stripComments(source.substring(start));

  int idx = from.indexOf('{');
  final int paren = from.indexOf('(');
  if (paren >= 0) {
    final int closeParen = _matchingParen(from, paren);
    if (closeParen > 0 && idx >= 0 && idx < closeParen) {
      idx = from.indexOf('{', closeParen);
    }
  }
  if (idx < 0) return '';

  int depth = 0;
  for (int i = idx; i < from.length; i++) {
    final String c = from[i];
    if (c == '{') {
      depth++;
    } else if (c == '}') {
      depth--;
      if (depth == 0) return from.substring(idx, i + 1);
    }
  }
  return from.substring(idx);
}

int _matchingParen(String s, int open) {
  int depth = 0;
  for (int i = open; i < s.length; i++) {
    if (s[i] == '(') {
      depth++;
    } else if (s[i] == ')') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

String _stripComments(String src) {
  final StringBuffer out = StringBuffer();
  for (final String line in src.split('\n')) {
    final int slash = line.indexOf('//');
    final bool wholeLineComment =
        slash >= 0 && line.substring(0, slash).trim().isEmpty;
    out.writeln(wholeLineComment ? '' : line);
  }
  final String joined = out.toString();
  return joined.endsWith('\n')
      ? joined.substring(0, joined.length - 1)
      : joined;
}
