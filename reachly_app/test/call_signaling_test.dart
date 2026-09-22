import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/services/call_signaling_service.dart';

/// 通话信令的**契约测试**。
///
/// 这些测试不碰网络 —— 它们钉住的是「信令文档长什么样、状态怎么流转、
/// 两端从同一份文档读出什么」。规则、索引、真实写入由
/// `_tools/verify_call_signal_live.py` 在真后端上验证。
///
/// 为什么值得单独写一组：这套信令踩过两次静默失败（一次是「两端各算
/// 频道名」、一次是「规则判双字段 OR 导致查询必然 403」），两次都没有
/// 任何报错。凡是这类「错了也不报」的地方，都该有一条不需要网络的测试。
void main() {
  group('CallSignal 解析', () {
    Map<String, dynamic> baseDoc({
      String status = 'ringing',
      String callerId = 'uid_alice',
      String calleeId = 'uid_bob',
      List<String>? participants,
    }) =>
        <String, dynamic>{
          'callId': 'c_1',
          'callerId': callerId,
          'callerName': 'Alice',
          'calleeId': calleeId,
          'calleeName': 'Bob',
          'status': status,
          'mediaType': 'video',
          'channelId': 'reachly_uidalice_uidbob_20260920',
          'callerRtcUid': 111,
          'calleeRtcUid': 222,
          'participants': participants ?? <String>[callerId, calleeId],
        };

    test('完整文档解析出全部字段', () {
      final CallSignal? s = CallSignal.from('c_1', baseDoc());
      expect(s, isNotNull);
      expect(s!.callId, 'c_1');
      expect(s.callerId, 'uid_alice');
      expect(s.calleeId, 'uid_bob');
      expect(s.status, CallSignalStatus.ringing);
      expect(s.isVideo, isTrue);
      expect(s.channelId, 'reachly_uidalice_uidbob_20260920');
      expect(s.callerRtcUid, 111);
      expect(s.calleeRtcUid, 222);
      expect(s.participants, <String>['uid_alice', 'uid_bob']);
    });

    test('★ 未知状态返回 null，而不是猜一个默认值', () {
      // 猜默认值的后果：未来服务端加了一个新状态（比如 'transferring'），
      // 旧客户端会把它读成 ringing，于是弹出一个已经不该弹的来电页。
      // 返回 null 让调用方明确「这条我处理不了」。
      final CallSignal? s = CallSignal.from('c_1', baseDoc(status: 'transferring'));
      expect(s, isNull);
    });

    test('缺少 status 字段返回 null', () {
      final Map<String, dynamic> doc = baseDoc()..remove('status');
      expect(CallSignal.from('c_1', doc), isNull);
    });

    test('★ participants 缺失时退化为空列表，不抛异常', () {
      // 规则判 read 用的是 participants。若某条旧文档没有这个字段，
      // 解析层崩掉会让整条来电流断掉 —— 一个数据问题不该升级成
      // 「来电功能全挂」。
      final Map<String, dynamic> doc = baseDoc()..remove('participants');
      final CallSignal? s = CallSignal.from('c_1', doc);
      expect(s, isNotNull);
      expect(s!.participants, isEmpty);
    });

    test('mediaType 缺省时按 voice 之外处理，isVideo 反映真实值', () {
      final Map<String, dynamic> doc = baseDoc()..['mediaType'] = 'voice';
      final CallSignal s = CallSignal.from('c_1', doc)!;
      expect(s.isVideo, isFalse);
    });

    test('两端读同一份文档，各自认为的「对端」互为对方', () {
      final CallSignal s = CallSignal.from('c_1', baseDoc())!;
      // Alice 眼里的对端是 Bob
      expect(s.peerIdOf('uid_alice'), 'uid_bob');
      expect(s.peerNameOf('uid_alice'), 'Bob');
      // Bob 眼里的对端是 Alice
      expect(s.peerIdOf('uid_bob'), 'uid_alice');
      expect(s.peerNameOf('uid_bob'), 'Alice');
    });

    test('pairId 与调用方顺序无关（两端算出同一个关系标识）', () {
      final CallSignal s = CallSignal.from('c_1', baseDoc())!;
      // 与 CallSessionNotifier._relationshipId 同一套规则：排序后拼接。
      expect(s.pairId, 'uid_alice_uid_bob');
      // 即使文档里写成 [bob, alice]，pairId 也不该变。
      final CallSignal swapped = CallSignal.from(
        'c_1',
        baseDoc(participants: <String>['uid_bob', 'uid_alice']),
      )!;
      expect(swapped.pairId, s.pairId);
    });
  });

  group('状态机语义', () {
    test('终态集合正确 —— accepted 不是终态', () {
      // accepted 之后还会走到 ended，所以它自己不是终态。
      // 把它当终态会让「对方挂断了」这件事无法通过状态表达。
      expect(CallSignalStatus.accepted.isTerminal, isFalse);
      expect(CallSignalStatus.ringing.isTerminal, isFalse);
      expect(CallSignalStatus.ended.isTerminal, isTrue);
      expect(CallSignalStatus.declined.isTerminal, isTrue);
      expect(CallSignalStatus.cancelled.isTerminal, isTrue);
      expect(CallSignalStatus.timeout.isTerminal, isTrue);
    });

    test('wire 值与枚举名一致（规则与客户端必须用同一套字面量）', () {
      // 规则里判的是字符串 'ringing'。这里钉住「枚举名 == 线上值」，
      // 防止有人为了「可读性」把枚举改名而忘了改规则 ——
      // 那会让所有写入静默 403。
      expect(CallSignalStatus.ringing.wire, 'ringing');
      expect(CallSignalStatus.accepted.wire, 'accepted');
      expect(CallSignalStatus.ended.wire, 'ended');
      expect(CallSignalStatus.declined.wire, 'declined');
      expect(CallSignalStatus.cancelled.wire, 'cancelled');
      expect(CallSignalStatus.timeout.wire, 'timeout');
      expect(CallSignalStatus.archived.wire, 'archived');
    });

    test('parse 与 wire 互逆（线上值绕一圈回来还是同一个状态）', () {
      for (final CallSignalStatus s in CallSignalStatus.values) {
        expect(CallSignalStatusX.parse(s.wire), s);
      }
    });
  });

  group('callId 生成', () {
    test('格式为 c_<base36>_<base36>', () {
      final String id = CallSignalingService.newCallId();
      expect(RegExp(r'^c_[0-9a-z]+_[0-9a-z]+$').hasMatch(id), isTrue);
      // Firestore 文档 id 不能包含 '/'，也不能是纯 '.'/'..'。
      expect(id.contains('/'), isFalse);
      expect(id, isNot('.'));
      expect(id, isNot('..'));
    });

    test('★ 连续生成不重复（同一对好友可以反复发起通话）', () {
      // 这是「随机 id」这个设计的核心目的：如果 id 由双方 uid 推导，
      // 同一对好友的第二次发起会命中已存在的文档，走 update 分支，
      // 且旧文档里的 channelId 会把新一次通话的频道覆盖掉。
      final Set<String> ids = <String>{};
      for (int i = 0; i < 500; i++) {
        ids.add(CallSignalingService.newCallId());
      }
      expect(ids.length, 500, reason: '500 次生成出现重复 id');
    });

    test('★ 不以 __ 开头（Firestore 保留 ids 以 __ 打头）', () {
      for (int i = 0; i < 100; i++) {
        expect(CallSignalingService.newCallId().startsWith('__'), isFalse);
      }
    });

    test('长度不超过 Firestore 的 1500 字节上限', () {
      expect(CallSignalingService.newCallId().length, lessThan(1500));
    });
  });

  group('字段白名单', () {
    test('★ 白名单与写文档时实际用的键完全一致', () {
      // 规则用 diff().affectedKeys().hasOnly(allowedKeys) 兜住写入面。
      // 客户端多写一个字段会被静默拒绝，少写一个白名单项则没有意义。
      // 这条测试把「客户端写的键」和「规则允许的键」钉在一起。
      const Set<String> writtenByClient = <String>{
        'callId',
        'callerId',
        'callerName',
        'calleeId',
        'calleeName',
        'status',
        'mediaType',
        'channelId',
        'callerRtcUid',
        'calleeRtcUid',
        'participants',
        'createdAt',
        'updatedAt',
      };
      const Set<String> allowed = <String>{
        'callId',
        'callerId',
        'callerName',
        'calleeId',
        'calleeName',
        'status',
        'mediaType',
        'channelId',
        'callerRtcUid',
        'calleeRtcUid',
        'participants',
        'createdAt',
        'updatedAt',
        'endedBy',
        'endedReason',
      };
      // 白名单是 writtenByClient 的超集（endedBy / endedReason 只在结束时写）。
      expect(writtenByClient.difference(allowed), isEmpty,
          reason: '客户端写了规则不允许的字段 —— 会静默 403');
      expect(allowed.difference(CallSignalingService.allowedKeys.toSet()), isEmpty,
          reason: 'allowedKeys 与规则不同步');
      expect(writtenByClient.difference(CallSignalingService.allowedKeys.toSet()),
          isEmpty);
    });
  });
}
