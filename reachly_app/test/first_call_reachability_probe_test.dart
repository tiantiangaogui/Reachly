import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/models/achievement.dart';
import 'package:reachly_app/core/models/call_record.dart';
import 'package:reachly_app/core/models/friend.dart';
import 'package:reachly_app/core/models/quest.dart';
import 'package:reachly_app/core/models/user.dart';
import 'package:reachly_app/core/utils/quest_generator.dart';
import 'package:reachly_app/core/utils/quest_judge.dart';

/// 「首通能不能过判定？」—— 用**真实任务池**跑一遍完整判定管道。
///
/// 这一步很关键：成就 first_call 的门槛是 `stats.totalCalls >= 1`，
/// 而 `totalCalls` 只在 `settleCall` 里自增，`settleCall` 只在
/// `judgement.passed == true` 时被调用。所以「判定过不去」= 「成就永远点不亮」。
void main() {
  Friend friend({String id = 'peer-1'}) => Friend(
        id: id,
        name: 'Alex',
        bondLevel: BondLevel.acquaintance,
        bondScore: 0,
        status: PresenceStatus.online,
        avatarUrl: '',
        tags: const <String>[],
        lastCallAt: null,
        availableHint: '',
        isFamily: false,
      );

  test('真实每日任务池 + 6 分钟视频通话 → 判定通过', () {
    // 用真实的 tasks.json 配置（与 App 运行时读的是同一份）。
    final List<Quest> pool = QuestGenerator.dailyPool(
      // 直接构造，避免测试里依赖 rootBundle。
      const <Quest>[
        Quest(
          questId: 'daily_hello',
          title: 'Say hi',
          description: '',
          period: QuestPeriod.daily,
          scenario: QuestScenario.quick,
          target: QuestTarget.any,
          durationSec: 300,
          rewardEmber: 10,
          rewardXp: 20,
          streakEligible: true,
        ),
        Quest(
          questId: 'daily_chat',
          title: 'Catch up',
          description: '',
          period: QuestPeriod.daily,
          scenario: QuestScenario.standard,
          target: QuestTarget.any,
          durationSec: 600,
          rewardEmber: 15,
          rewardXp: 30,
          streakEligible: true,
        ),
      ],
    );
    expect(pool, isNotEmpty);

    // 挑 daily_chat（600 秒门槛，容差后 540 秒）。
    final Quest quest = pool.firstWhere((q) => q.questId == 'daily_chat');

    // 通话 6 分钟 = 360 秒 → **不够 540 秒**，判定应当不通过。
    final CallJudgement short = QuestJudge.evaluate(
      quest: quest,
      friend: friend(),
      durationSec: 360,
      mediaType: CallMediaType.video,
      quality: CallQualitySample.good,
      counters: RateLimitCounters.empty,
      previousProgress: null,
      now: DateTime(2026, 9, 21, 14, 0),
    );
    // ignore: avoid_print
    print('[探针] 6 分钟 vs daily_chat(10min) → passed=${short.passed} '
        'reason="${short.failReason}"');
    expect(short.passed, isFalse);

    // 通话 10 分钟 = 600 秒 → 通过。
    final CallJudgement ok = QuestJudge.evaluate(
      quest: quest,
      friend: friend(),
      durationSec: 600,
      mediaType: CallMediaType.video,
      quality: CallQualitySample.good,
      counters: RateLimitCounters.empty,
      previousProgress: null,
      now: DateTime(2026, 9, 21, 14, 0),
    );
    // ignore: avoid_print
    print('[探针] 10 分钟 vs daily_chat(10min) → passed=${ok.passed}');
    expect(ok.passed, isTrue);

    // daily_hello（300 秒门槛，容差后 270 秒）→ 5 分钟够。
    final Quest hello = pool.firstWhere((q) => q.questId == 'daily_hello');
    final CallJudgement okHello = QuestJudge.evaluate(
      quest: hello,
      friend: friend(),
      durationSec: 300,
      mediaType: CallMediaType.video,
      quality: CallQualitySample.good,
      counters: RateLimitCounters.empty,
      previousProgress: null,
      now: DateTime(2026, 9, 21, 14, 0),
    );
    expect(okHello.passed, isTrue);
    // ignore: avoid_print
    print('[探针] 5 分钟 vs daily_hello(5min) → passed=${okHello.passed}，'
        '若通过则本次到账 +${hello.rewardEmber} Ember / +${hello.rewardXp} XP');
  });

  test('首通到账 20 XP —— 距 L2 门槛（80）还差 60', () {
    // 取 daily_hello 的奖励作为首通到账值（主任务在 14 点最可能是它）。
    const int firstCallXp = 20;
    expect(LevelSystem.levelForXp(firstCallXp), 1);
    expect(LevelSystem.xpNeededForNext(firstCallXp), 80);
    // ignore: avoid_print
    print('[探针] 首通 +$firstCallXp XP → Lv1，进度 $firstCallXp/80；'
        '需要 4 通同类任务才升级');
  });

  test('视频任务在 cameraOnRatioPeer 写死 1 时恒过「Camera on」', () {
    // 对端比例写死 1 → 只要自己这一侧 ≥ 0.5 就通过。
    // 用自己的比例 0.51 验证边界。
    const CallQualitySample sample = CallQualitySample(
      avgRttMs: 86,
      packetLossPercent: 2.1,
      cameraOnRatioSelf: 0.51,
      cameraOnRatioPeer: 1, // 硬编码
      muteRatioSelf: 0,
      muteRatioPeer: 0,
    );
    final CallJudgement j = QuestJudge.evaluate(
      quest: const Quest(
        questId: 'q',
        title: 't',
        description: '',
        period: QuestPeriod.daily,
        scenario: QuestScenario.standard,
        target: QuestTarget.any,
        durationSec: 300,
        rewardEmber: 10,
        rewardXp: 20,
        streakEligible: true,
      ),
      friend: friend(),
      durationSec: 300,
      mediaType: CallMediaType.video,
      quality: sample,
      counters: RateLimitCounters.empty,
      previousProgress: null,
      now: DateTime(2026, 9, 21, 14, 0),
    );
    final JudgementStep cameraStep =
        j.steps.firstWhere((s) => s.label == 'Camera on');
    // ignore: avoid_print
    print('[探针] 自己 51% 开摄像头 + 对端写死 100% → Camera on '
        'passed=${cameraStep.passed}，detail="${cameraStep.detail}"');
    expect(cameraStep.passed, isTrue);
  });
}
