import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/models/call_record.dart';
import 'package:reachly_app/core/models/friend.dart';
import 'package:reachly_app/core/models/quest.dart';
import 'package:reachly_app/core/models/user.dart';
import 'package:reachly_app/core/services/call_signaling_service.dart';
import 'package:reachly_app/core/utils/quest_judge.dart';

/// 锁死「对端挂断时本端如何判断该不该收尾」这条规则。
///
/// 背景（真实事故）：T1 复测时「一端挂断、另一端没退出通话页」。
/// 通话页只靠 `onUserOffline` 反应，而那个回调**只切画面、不结束页面** ——
/// 于是对端走了以后，本端还挂着计时器。修法是让信令文档的终态成为权威，
/// 本端读到终态就跟着收尾。
///
/// 这里不测 UI（那要起整棵 widget 树），只锁住判定所依赖的**数据前提**：
/// `endedBy` 必须能从文档里读出来，否则「是不是我自己挂的」无从判断，
/// 而判错的后果是对端挂断被当成自己挂断、静默不退。
void main() {
  group('信令终态：endedBy 必须可读', () {
    test('endedBy / endedReason 能从文档解析出来', () {
      final CallSignal? s = CallSignal.from('c_1', <String, dynamic>{
        'callId': 'c_1',
        'callerId': 'alice',
        'calleeId': 'bob',
        'status': 'ended',
        'mediaType': 'video',
        'channelId': 'reachly_x_20260921',
        'participants': <String>['alice', 'bob'],
        'endedBy': 'bob',
        'endedReason': 'hangup',
      });

      expect(s, isNotNull);
      expect(s!.endedBy, 'bob');
      expect(s.endedReason, 'hangup');
      expect(s.status.isTerminal, isTrue);
    });

    test('旧文档没有 endedBy 时退化为空串而不是崩溃', () {
      // 规则上线前写下的文档没有这两个字段。解析必须容错 ——
      // 否则历史通话一被读到就抛，通话列表整页空白。
      final CallSignal? s = CallSignal.from('c_2', <String, dynamic>{
        'callId': 'c_2',
        'callerId': 'alice',
        'calleeId': 'bob',
        'status': 'accepted',
        'mediaType': 'video',
        'channelId': 'reachly_x_20260921',
        'participants': <String>['alice', 'bob'],
      });

      expect(s, isNotNull);
      expect(s!.endedBy, isEmpty);
      expect(s.endedReason, isEmpty);
      // accepted 不是终态 —— 本端收到它时绝不能收尾。
      expect(s.status.isTerminal, isFalse);
    });

    test('每个终态都被 isTerminal 认出来', () {
      // 「对端挂断本端要退」依赖这条集合完整。漏一个（比如 declined）
      // 就会出现「对方拒接，主叫永远停在等待页」。
      const List<CallSignalStatus> terminal = <CallSignalStatus>[
        CallSignalStatus.ended,
        CallSignalStatus.declined,
        CallSignalStatus.cancelled,
        CallSignalStatus.timeout,
      ];
      for (final CallSignalStatus s in terminal) {
        expect(s.isTerminal, isTrue, reason: '${s.name} 应当是终态');
      }
      // 非终态：还在进行中，收到它们不该收尾。
      expect(CallSignalStatus.ringing.isTerminal, isFalse);
      expect(CallSignalStatus.accepted.isTerminal, isFalse);
      // archived 是「看完后归档」，也不该触发退出通话页（那页早就不在了）。
      expect(CallSignalStatus.archived.isTerminal, isFalse);
    });
  });

  group('判定时长门槛有绝对下限', () {
    // 背景：挂断时如果 `_seconds` 是 0 或极小，判定管道只有 `durationSec > 0`
    // 这一条守卫。一旦有秒级测试任务（durationSec * 0.9 四舍五入后 ≤ 1），
    // 「刚接起来就挂」会被算成一次**有效通话**并写进连击统计。
    test('极短任务的门槛被抬到绝对下限', () {
      const Quest twoSecond = Quest(
        questId: 'q_tiny',
        title: 'Tiny',
        description: '',
        period: QuestPeriod.daily,
        scenario: QuestScenario.quick,
        target: QuestTarget.any,
        durationSec: 2, // 2 * 0.9 = 1.8 → round 得 2
        rewardEmber: 1,
        rewardXp: 1,
        streakEligible: true,
      );
      expect(twoSecond.effectiveDurationSec, QuestRules.minCallDurationSec);
      expect(twoSecond.effectiveDurationSec > 2, isTrue);
    });

    test('零秒任务不会退化成「一秒也算过」', () {
      const Quest zero = Quest(
        questId: 'q_zero',
        title: 'Zero',
        description: '',
        period: QuestPeriod.daily,
        scenario: QuestScenario.quick,
        target: QuestTarget.any,
        durationSec: 0,
        rewardEmber: 0,
        rewardXp: 0,
        streakEligible: false,
      );
      expect(zero.effectiveDurationSec, QuestRules.minCallDurationSec);
    });

    test('正常任务（5 分钟）的门槛不受下限影响', () {
      // 下限保护不能改变现有任务的行为 —— 5 分钟仍是 270 秒。
      const Quest fiveMin = Quest(
        questId: 'daily_hello',
        title: 'Daily Hello',
        description: '',
        period: QuestPeriod.daily,
        scenario: QuestScenario.quick,
        target: QuestTarget.any,
        durationSec: 300,
        rewardEmber: 10,
        rewardXp: 20,
        streakEligible: true,
      );
      expect(fiveMin.effectiveDurationSec, 270);
      expect(fiveMin.effectiveDurationSec > QuestRules.minCallDurationSec,
          isTrue);
    });
  });

  group('CallSignal 对分组的健壮性', () {
    test('participants 缺失时退化为空列表而不是崩溃', () {
      // participants 是查询/授权的基础字段，但历史文档或手工写入的
      // 文档可能缺它。解析要容错，否则一个坏文档会让整条流抛异常。
      final CallSignal? s = CallSignal.from('c_3', <String, dynamic>{
        'status': 'ringing',
        'callerId': 'alice',
        'calleeId': 'bob',
      });
      expect(s, isNotNull);
      expect(s!.participants, isEmpty);
    });

    test('status 缺失/非法时返回 null（由调用方跳过该文档）', () {
      expect(CallSignal.from('c_4', <String, dynamic>{'callerId': 'a'}), isNull);
      expect(
        CallSignal.from('c_5', <String, dynamic>{'status': 'not-a-status'}),
        isNull,
      );
    });
  });

  group('CallMediaType 与语音任务', () {
    test('语音通话不要求摄像头（判定管线里的那条短路）', () {
      // ⚠️ 这一条原先只写了 `expect(voice, isNot(video))` 和一个本地 list 的
      // 长度断言 —— 拿枚举常量与局部变量互测，**永远为真**，与判题逻辑毫无
      // 关系。判定里真正的短路在 `quest_judge.dart`：
      //   mediaOk = mediaType == voice || (双方摄像头比例 >= 0.5)
      // 所以这里把语音通话真的喂进判定：摄像头比例全 0 也必须通过。
      const CallQualitySample cameraOff = CallQualitySample(
        avgRttMs: 86,
        packetLossPercent: 2.1,
        cameraOnRatioSelf: 0,
        cameraOnRatioPeer: 0,
        muteRatioSelf: 0,
        muteRatioPeer: 0,
      );
      const Friend peer = Friend(
        id: 'f_probe',
        name: 'Tom',
        bondLevel: BondLevel.friend,
        bondScore: 30,
        status: PresenceStatus.online,
      );
      const Quest quest = Quest(
        questId: 'q_probe',
        title: 'Daily Hello',
        description: '',
        period: QuestPeriod.daily,
        scenario: QuestScenario.standard,
        target: QuestTarget.any,
        durationSec: 300,
        rewardEmber: 10,
        rewardXp: 20,
        streakEligible: true,
      );

      CallJudgement judge(CallMediaType media) => QuestJudge.evaluate(
            quest: quest,
            friend: peer,
            durationSec: 300,
            mediaType: media,
            quality: cameraOff,
            counters: RateLimitCounters.empty,
            previousProgress: null,
            now: DateTime(2026, 9, 20, 14),
          );

      expect(judge(CallMediaType.voice).passed, isTrue,
          reason: '语音通话压根没有摄像头，要求「50% 时间开着」会让语音任务'
              '永远无法达成 —— 这条短路必须存在');
      expect(judge(CallMediaType.video).passed, isFalse,
          reason: '视频通话摄像头全程关着仍应判失败（短路不能反过来漏到视频）');
    });
  });

  group('好友状态与 BondLevel（诊断面板依赖的展示来源）', () {
    test('Friend 缺 avatarUrl 时退化为空串而不是 null', () {
      // 通话页远端占位用 friend.avatarUrl 画头像；缺字段不该抛，
      // 且必须是空串（ReachlyAvatar 按「非空才加载网络图」判断，
      // 给 null 会让它走进另一条分支）。
      const Friend f = Friend(
        id: 'peer',
        name: 'Peer',
        bondLevel: BondLevel.acquaintance,
        bondScore: 0,
        status: PresenceStatus.online,
        tags: <String>[],
      );
      expect(f.avatarUrl, isEmpty);
      expect(f.name, 'Peer');
    });
  });
}
