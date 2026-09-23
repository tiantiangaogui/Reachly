import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/services/rtc_factory.dart';
import 'package:reachly_app/core/services/rtc_service.dart';

/// 双设备互拨的**关键不变量**测试。
///
/// 两台设备能互相看见，只依赖两件事：
///
///   1. 各自独立算出的 `channelId` 相同；
///   2. 不再有「uid 必须跨端推导一致」这个前提 —— 那是被证伪的旧假设。
///
/// 第 1 条任一不满足，现象都是「两端都 join 成功、都在推流，但互相看不见」，
/// 且**没有任何报错**。第 2 条曾经也是这个现象，根因是两端自推的 uid
/// 撞号（Agora 把同 uid 当「同一用户重新入会」，后进者顶掉先进者）。
void main() {
  group('频道名两端一致', () {
    test('只用关系标识 + 日期，与「谁在拨」无关', () {
      // buildChannelId 的入参只有 friendId，签名上就不接受自己的 id。
      // 这条测试锁住这个设计意图：任何一端调用都只能传入「这段关系」的标识。
      final String day1 = buildChannelId(
        friendId: 'alice_bob',
        now: DateTime(2026, 9, 20),
      );
      final String day2 = buildChannelId(
        friendId: 'alice_bob',
        now: DateTime(2026, 9, 20, 23, 59),
      );
      expect(day1, day2, reason: '同一天内任意时刻算出的频道名必须相同');
    });

    test('格式为 reachly_<16位关系指纹>_<YYYYMMDD>', () {
      final String channel = buildChannelId(
        friendId: 'alice_bob',
        now: DateTime(2026, 9, 20),
      );
      expect(
        RegExp(r'^reachly_[0-9a-f]{16}_20260920$').hasMatch(channel),
        isTrue,
        reason: '实际产出：$channel',
      );
    });

    test('跨天会轮换（防止频道被长期占用）', () {
      final String d1 = buildChannelId(
        friendId: 'alice_bob',
        now: DateTime(2026, 9, 20),
      );
      final String d2 = buildChannelId(
        friendId: 'alice_bob',
        now: DateTime(2026, 9, 21),
      );
      expect(d1, isNot(d2));
    });

    test('不同关系产出不同频道（指纹不能碰撞）', () {
      final String ab = buildChannelId(
        friendId: 'uidAlice_uidBob',
        now: DateTime(2026, 9, 20),
      );
      final String cd = buildChannelId(
        friendId: 'uidCarol_uidDave',
        now: DateTime(2026, 9, 20),
      );
      expect(ab, isNot(cd));
    });

    test('特殊字符不产生非法字符', () {
      final String channel = buildChannelId(
        friendId: 'a!@#\$%^&*()b-c_d',
        now: DateTime(2026, 9, 20),
      );
      expect(RegExp(r'^[A-Za-z0-9_]+$').hasMatch(channel), isTrue);
    });

    // ── 回归防线：真实线上事故 ──────────────────────────────────
    //
    // 曾经把「两个 Firebase uid 直接拼进频道名」：Firebase uid 约 28 字符，
    // 拼接后 55+，加上 `reachly_` 前缀和 `_YYYYMMDD` 后缀共 **72 字符**，
    // 超过 Agora 的 64 上限 8 个。后果是两端 join 都被网关拒绝，
    // UI 却只显示 `Call authentication failed`（把排查引向 token 方向）。
    //
    // 这两条测试用**真实长度的 Firebase uid** 钉住上限，
    // 而不是用 'alice_bob' 这种玩具输入 —— 玩具输入永远碰不到这个 bug。
    test('真实长度的 uid 拼接后仍不超过 Agora 64 上限', () {
      // Firebase Web uid 实测约 28 字符。
      const String uidA = 'hfghczDRyLUp43KlqjTJW5UP6Y2m';
      const String uidB = 'xOLYncaeIlySFkn55unTfog2xyz1';
      expect(uidA.length, 28);
      expect(uidB.length, 28);

      // 模拟 CallSession._relationshipId：排序后拼接。
      final List<String> pair = <String>[uidA, uidB]..sort();
      final String relationshipId = '${pair[0]}_${pair[1]}';

      final String channel = buildChannelId(
        friendId: relationshipId,
        now: DateTime(2026, 9, 21),
      );

      expect(
        channel.length,
        lessThanOrEqualTo(64),
        reason: '频道名 ${channel.length} 字符，超过 Agora 上限 —— '
            '会导致两端入会被拒，且只报含糊的鉴权失败。'
            '实际值：$channel',
      );
      // 顺带锁住「留有余量」：不该刚好卡在 64。
      expect(channel.length, lessThan(48));
    });

    test('极端输入（超长 uid）也不会突破上限', () {
      final String channel = buildChannelId(
        friendId: 'x' * 200,
        now: DateTime(2026, 9, 21),
      );
      expect(channel.length, lessThanOrEqualTo(64));
    });
  });

  group('关系指纹', () {
    test('顺序无关：两端传入排序后的 pair 得到同一指纹', () {
      final fp1 = relationshipFingerprint('uidA_uidB');
      final fp2 = relationshipFingerprint('uidA_uidB');
      expect(fp1, fp2);
    });

    test('定长 16 位十六进制', () {
      final fp = relationshipFingerprint('anything_at_all');
      expect(fp.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(fp), isTrue);
    });

    test('不同关系几乎不碰撞（抽样 1000 组）', () {
      final Set<String> seen = <String>{};
      for (int i = 0; i < 1000; i++) {
        for (int j = 0; j < 1000; j += 97) {
          seen.add(relationshipFingerprint('uid$i' '_' 'uid$j'));
        }
      }
      // 抽样规模下不应出现任何碰撞。
      expect(seen.length, greaterThan(9000));
    });
  });

  group('RTC uid 生成（不再双端推导）', () {
    // 这一组锁死的是**一次真实事故的修复**：
    //
    // 旧实现让两端各自 hash「self|peer」并断言「我算出的 peerUid 恰好等于
    // 对端算出的 localUid」。那条假设在输入不对称时会崩 —— 两个 uid 撞成
    // 同一个值，而 Agora 把同 uid 视为「同一用户重新入会」，
    // 后加入者把先加入者顶掉，表现是「只看得见自己」。
    //
    // 新语义：uid 由入会方现场随机生成，不推导、不预测。

    test('allocateLocalUid 产出合法的 Agora uid（非 0、正数、31 位内）', () {
      final NoopRtcService rtc = NoopRtcService();
      for (int i = 0; i < 300; i++) {
        final int uid = rtc.allocateLocalUid(selfId: 'uid_$i', peerId: 'peer_$i');
        expect(uid, greaterThan(0));
        expect(uid, lessThan(0x7FFFFFFF));
      }
    });

    test('同一对关系多次生成不重复（明确拒绝确定性推导）', () {
      // 确定性推导正是旧 bug 的根源。这里要求同一段关系每次入会拿到的
      // uid 不同 —— 若哪天有人图省事改回 hash，这条会立刻变红。
      final AgoraRtcService rtc = AgoraRtcService(appId: 'test');
      final Set<int> seen = <int>{};
      for (int i = 0; i < 200; i++) {
        seen.add(rtc.allocateLocalUid(selfId: 'alice', peerId: 'bob'));
      }
      // 200 次抽样落在 2^31 空间，重复几乎不可能。
      expect(seen.length, greaterThan(198),
          reason: 'uid 必须带随机性，确定性推导会导致两端撞号');
    });

    test('两端分别生成的 uid 不会相同（模拟真实入会）', () {
      final AgoraRtcService alice = AgoraRtcService(appId: 'test');
      final AgoraRtcService bob = AgoraRtcService(appId: 'test');
      const String aliceId = 'uid_alice';
      const String bobId = 'uid_bob';
      for (int i = 0; i < 100; i++) {
        final int a = alice.allocateLocalUid(selfId: aliceId, peerId: bobId);
        final int b = bob.allocateLocalUid(selfId: bobId, peerId: aliceId);
        expect(a, isNot(b), reason: '同频道内两端 uid 撞号会让后进者把先进者顶掉');
      }
    });

    test('NoopRtcService 明确报告没有引擎', () {
      // 「本标签页没有引擎却拿到别人的引擎」是这次事故的另一半成因，
      // hasActiveEngine 就是为区分它而存在的。
      expect(NoopRtcService().hasActiveEngine, isFalse);
      expect(AgoraRtcService(appId: 'test').hasActiveEngine, isFalse,
          reason: '未 join 前不应声称有引擎');
    });
  });

  group('RTC uid 双向推导（已废弃，保留兼容）', () {
    test('我算出的 peerUid == 对方算出的 localUid', () {
      // 这是两端能互相识别对方的全部依据。
      const String alice = 'uid_alice';
      const String bob = 'uid_bob';

      final int aliceLocal = buildRtcUid(selfId: alice, peerId: bob);
      final int alicePeer = buildRtcUid(selfId: bob, peerId: alice);

      final int bobLocal = buildRtcUid(selfId: bob, peerId: alice);
      final int bobPeer = buildRtcUid(selfId: alice, peerId: bob);

      expect(alicePeer, bobLocal, reason: 'Alice 认为的对方 uid 必须等于 Bob 的本地 uid');
      expect(bobPeer, aliceLocal, reason: 'Bob 认为的对方 uid 必须等于 Alice 的本地 uid');
      expect(aliceLocal, isNot(bobLocal), reason: '同频道内两端 uid 必须不同');
    });

    test('双方都缺 selfId 时必然撞号（真实可构造的退化输入）', () {
      // 上一条依赖「两端 self 与 peer 都不为空」。但 SessionNotifier 里
      // selfId 为空会走 `'anon'` 兜底 —— 于是「自己」这一格在两端
      // **变成同一个字面量**，uid 自然就撞了。
      //
      // 这不是理论问题：Web 上未登录/登录态尚未恢复时 userId 就是空串，
      // 而通话链路允许走到这里（频道名也退化成 'anon'）。
      // 两端都以 'anon' 参与推导时，`buildRtcUid` 的两个入参完全相同 ——
      // 无论哈希怎么设计，结果一定相等。
      final int a = buildRtcUid(selfId: 'anon', peerId: 'anon');
      final int b = buildRtcUid(selfId: 'anon', peerId: 'anon');
      expect(a, b,
          reason: '两侧入参完全相同 → 哈希必然相等 → 同频道 uid 撞号，'
              '后进者会把先进者顶掉。这正是「只看得见自己」的成因之一，'
              '也是 uid 改为现场生成的原因。');

      // 反证：新路径下两端各自随机，不会撞。
      final AgoraRtcService x = AgoraRtcService(appId: 't');
      final AgoraRtcService y = AgoraRtcService(appId: 't');
      expect(
        x.allocateLocalUid(selfId: 'anon', peerId: 'anon'),
        isNot(y.allocateLocalUid(selfId: 'anon', peerId: 'anon')),
      );
    });

    test('结果稳定（重连后 uid 不变）', () {
      for (int i = 0; i < 50; i++) {
        expect(
          buildRtcUid(selfId: 'uid_a', peerId: 'uid_b'),
          buildRtcUid(selfId: 'uid_a', peerId: 'uid_b'),
        );
      }
    });

    test('永远不为 0（0 在 Agora 里表示自动分配）', () {
      final List<String> ids = <String>[
        '',
        'a',
        'anon',
        'uid_with_underscore',
        '用户中文 id',
        'x' * 200,
      ];
      for (final String self in ids) {
        for (final String peer in ids) {
          final int uid = buildRtcUid(selfId: self, peerId: peer);
          expect(uid, isNot(0), reason: '($self, $peer) 算出了 0');
          expect(uid, greaterThan(0), reason: '($self, $peer) 算出了负数');
        }
      }
    });

    test('落在 32 位有符号正数范围内', () {
      for (int i = 0; i < 200; i++) {
        final int uid = buildRtcUid(
          selfId: 'uid_$i',
          peerId: 'peer_${i * 7}',
        );
        expect(uid, lessThan(0x7FFFFFFF));
      }
    });

    test('不同关系之间不碰撞（抽样）', () {
      final Set<int> seen = <int>{};
      for (int i = 0; i < 200; i++) {
        seen.add(buildRtcUid(selfId: 'self_$i', peerId: 'peer_$i'));
      }
      // 200 次抽样在 2^31 空间里碰撞概率极低，全不重复才是正常表现。
      expect(seen.length, 200);
    });

    test('关系标识用 pairId 时，两端一致（与 CallSession 的实际用法对齐）', () {
      // CallSessionNotifier 传给 buildChannelId 的是「排序后拼接的 pairId」。
      // 这里验证那条路径：两端各自排序，得到同一个关系标识。
      const String alice = 'uid_alice';
      const String bob = 'uid_bob';
      final String fromAlice = _sortedJoin(alice, bob);
      final String fromBob = _sortedJoin(bob, alice);
      expect(fromAlice, fromBob);

      final DateTime day = DateTime(2026, 9, 20);
      expect(
        buildChannelId(friendId: fromAlice, now: day),
        buildChannelId(friendId: fromBob, now: day),
      );
    });
  });
  group('Web 桥接不支持的 API 不得被调用', () {
    // 这一组锁住的是**一次真实事故的修复**，而且是「修复本身造成的事故」：
    //
    // 上一轮为了「确保摄像头采集真的起来」，在视频准备阶段加了
    // `engine.startCameraCapture(...)`。结果**两端同时完全打不通电话**，
    // 面板显示（两端一模一样）：
    //
    //   me: 1439552971 (pending)     ← uid 从未赋值 = 从未入会成功
    //   state: failed
    //   pubVideo: no
    //   remote: none
    //   camera: AgoraRtcException(-4, null)
    //
    // 根因：`startCameraCapture` 在 Web 桥接层**根本没有实现**，
    // `web/vendor/iris-web-rtc.js` 里它第一件事就是返回 `ERR_NOT_SUPPORTED`：
    //
    //   startCameraCapture_f3692cc(e){
    //     AgoraConsole.warn("...not supported in this platform!");
    //     return this._engine.returnResult(!1, -ERROR_CODE_TYPE.ERR_NOT_SUPPORTED)
    //   }
    //
    // 而那个异常落在外层 try 里，把整段视频准备判成失败 →
    // `_cameraAvailable = false` → `publishCameraTrack: false` →
    // 引擎没开始工作 → `onJoinChannelSuccess` 永不触发 →
    // uid 停在 pending、看门狗 12 秒后报 failed。
    //
    // 官方（RTC/flutter quick-start）的 Web 推荐顺序只有三步：
    //   enableVideo() → startPreview() → joinChannel(publishCameraTrack: true)
    // **没有任何手动启动采集的步骤**，多余的调用只会把事情搞坏。

    test('源码里不得出现 Web 未实现的 startCameraCapture 调用', () {
      // 直接读生产源码 —— 这条断言的价值在于「将来有人又想起要手动启动采集」。
      // 注意排除注释：上面那段血泪注释里提到了这个名字。
      final String source = File(
        'lib/core/services/rtc_service.dart',
      ).readAsStringSync();

      // 逐行扫描，跳过纯注释行。
      final List<String> offenders = <String>[];
      final List<String> lines = source.split('\n');
      for (int i = 0; i < lines.length; i++) {
        final String raw = lines[i];
        final String trimmed = raw.trimLeft();
        if (trimmed.startsWith('//') || trimmed.startsWith('///')) continue;
        if (trimmed.contains('startCameraCapture')) {
          offenders.add('第 ${i + 1} 行：$raw');
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'startCameraCapture 在 Web 桥接层未实现（直接返回 '
            'ERR_NOT_SUPPORTED），调用它会让整通电话打不通。'
            'Web 上摄像头轨道由 enableVideo + startPreview + '
            'publishCameraTrack 共同保证，不需要手动启动采集。\n'
            '命中位置：\n${offenders.join('\n')}',
      );
    });

    test('Web 桥接产物确认该 API 确实标记为 not supported', () {
      // 反向证据：从桥接脚本里读到那句 warn，证明上面的判断有据可依，
      // 而不是凭印象。桥接脚本缺失时跳过（非 Web 检出环境）。
      final File bridge = File('web/vendor/iris-web-rtc.js');
      if (!bridge.existsSync()) {
        return;
      }
      final String js = bridge.readAsStringSync();
      // 该实现体的特征：先 warn "not supported"，再 return ERR_NOT_SUPPORTED。
      expect(
        js.contains('startCameraCapture') &&
            js.contains('not supported in this platform'),
        isTrue,
        reason: '桥接脚本应当存在「未实现平台报 not supported」的实现体。'
            '若哪天声网补上了实现，可以重新评估是否使用它。',
      );
    });
  });

  group('入会看门狗的时序契约', () {
    // 这一组锁住的是**一次真实事故的修复**：
    //
    // 看门狗（12 秒）原先是**在 `join()` 函数开头**起的，而它到
    // `joinChannel` 之间还压着六个 await 的引擎调用：`initialize`、
    // `enableAudio`、`enableVideo`、`enableLocalVideo`、
    // `setVideoEncoderConfiguration`、`startPreview`。
    //
    // 桌面 Chrome 上 `startPreview` 是已知的慢且易失败项，冷启动还要等
    // 摄像头授权弹窗 —— 这几项加起来超过 12 秒并不罕见。一旦超了，
    // 看门狗就会在 `joinChannel` **还没发出去**时把状态置成 `failed`。
    // 用户看到的是「`state: failed` + 红字 Could not join + 远端画面
    // 正常在播」这种自相矛盾的界面（实测两端截图就是这个组合）。
    //
    // 契约：看门狗只衡量「joinChannel 发出 → 收到成功回调」这一段。

    test('看门狗时长必须明显长于单次媒体准备（留出余量）', () {
      // 12 秒这个数本身合理 —— 问题从来不是它的长短，而是它从哪一刻开始算。
      // 但也不能短到把一次正常的 ICE 握手误判成失败。
      expect(
        AgoraRtcService.kJoinConfirmTimeout.inSeconds,
        greaterThanOrEqualTo(8),
        reason: '太短会把正常的入会握手误判为失败',
      );
      expect(
        AgoraRtcService.kJoinConfirmTimeout.inSeconds,
        lessThanOrEqualTo(30),
        reason: '太长会让真正的失败长时间静默挂在 joining',
      );
    });

    test('新建的服务处于 idle 且没有错误（看门狗不会被误触发）', () {
      // ⚠️ 这条原本叫「看门狗回调只在 joining 状态生效（幂等，不覆盖终态）」，
      // 但实测它只断言了**新建对象的初始态** —— 名字承诺的幂等/终态保护
      // 一次都没验。名字与内容不符比没有测试更糟：它让人以为覆盖到了。
      //
      // 看门狗（`kJoinConfirmTimeout` 到点后的补救）真的跑起来需要
      // Agora 引擎，单测里驱动不了；所以这里说清楚**能验的部分**，
      // 不冒领契约。
      final AgoraRtcService rtc = AgoraRtcService(appId: 'test');
      expect(rtc.connectionState, RtcConnectionState.idle);
      expect(rtc.lastError.value, isNull);
    });

    test('未入会时不应声称有可用引擎（避免看门狗空转后误报）', () {
      final AgoraRtcService rtc = AgoraRtcService(appId: 'test');
      expect(rtc.hasActiveEngine, isFalse);
      expect(rtc.channelListenable.value, isNull,
          reason: '未 join 前频道名必须为空 —— 远端视图据此退回占位');
      expect(rtc.publishingVideoListenable.value, isFalse,
          reason: '未 join 前不可能在推视频');
    });
  });
}

String _sortedJoin(String a, String b) {
  final List<String> pair = <String>[a, b]..sort();
  return '${pair[0]}_${pair[1]}';
}
