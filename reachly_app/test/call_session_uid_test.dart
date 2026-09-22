import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/models/call_record.dart';
import 'package:reachly_app/core/models/friend.dart';
import 'package:reachly_app/core/models/quest.dart';
import 'package:reachly_app/core/providers/reachly_providers.dart';

void main() {
  group('CallSession uid 的语义', () {
    // 这一组锁死「uid 只能由入会方现场生成 + 回报」这条规则。
    //
    // 背景（真实事故）：`peerUid` 曾经靠本地推导，两端输入一退化就撞号，
    // 表现是「一端有双方画面、一端只有自己」。修掉推导后 `peerUid` 在
    // 会话刚建好时必然是 0（对方还没入会、还没回报），
    // 所以**不能**把 0 解读成「对方没来」。

    test('withPeerUid 只改 peerUid，其余原样保留', () {
      final CallSession base = _session(localUid: 111, peerUid: 0);
      final CallSession updated = base.withPeerUid(222);

      expect(updated.peerUid, 222);
      // 其余字段必须一字不动 —— 否则会把 channelId / callId 冲掉。
      expect(updated.localUid, 111);
      expect(updated.channelId, base.channelId);
      expect(updated.callId, base.callId);
      expect(updated.friend.id, base.friend.id);
      expect(updated.isCaller, base.isCaller);
    });

    test('withLocalUid 只改 localUid，其余原样保留', () {
      final CallSession base = _session(localUid: 0, peerUid: 333);
      final CallSession updated = base.withLocalUid(444);

      expect(updated.localUid, 444);
      expect(updated.peerUid, 333);
      expect(updated.channelId, base.channelId);
      expect(updated.callId, base.callId);
    });

    test('peerUid 为 0 是合法的「尚未回报」，不是错误值', () {
      // 会话构造时还不知道对方的号 —— 这是正常时序，不是异常。
      // 若哪天有人给它填一个「推导出来的」非 0 值，这条不变量就被破坏了。
      final CallSession fresh = _session(localUid: 0, peerUid: 0);
      expect(fresh.peerUid, 0);
      expect(fresh.localUid, 0);
    });
  });
}

CallSession _session({required int localUid, required int peerUid}) {
  return CallSession(
    quest: _quest,
    friend: const Friend(
      id: 'peer-uid',
      name: 'Peer',
      bondLevel: BondLevel.acquaintance,
      bondScore: 0,
      status: PresenceStatus.online,
      tags: <String>[],
    ),
    mediaType: CallMediaType.video,
    channelId: 'reachly_0123456789abcdef_20260921',
    localUid: localUid,
    peerUid: peerUid,
    callId: 'c_abc',
    isCaller: true,
  );
}

const Quest _quest = Quest(
  questId: 'q1',
  title: 'Daily Hello',
  description: '',
  period: QuestPeriod.daily,
  scenario: QuestScenario.quick,
  target: QuestTarget.any,
  durationSec: 300,
  rewardEmber: 10,
  rewardXp: 10,
  streakEligible: true,
);
