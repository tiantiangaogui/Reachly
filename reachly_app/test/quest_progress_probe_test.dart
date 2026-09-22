import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:reachly_app/core/models/achievement.dart';
import 'package:reachly_app/core/models/call_record.dart';
import 'package:reachly_app/core/models/friend.dart';
import 'package:reachly_app/core/models/quest.dart';
import 'package:reachly_app/core/models/user.dart';
import 'package:reachly_app/core/providers/reachly_providers.dart';
import 'package:reachly_app/core/repository/reachly_store.dart';
import 'package:reachly_app/core/utils/quest_judge.dart';

/// 冻结首页两处「完成通话也不动」的问题。
///
/// ## ① 顶部任务卡完成后不换下一条
///
/// `mainQuest` 原来取 `forToday(...).first`，于是做完当天主任务后那张卡
/// 一直停在同一条（打勾 + 标题划掉），看着像卡住 —— 明明还能做别的。
///
/// ## ② Weekly / Monthly Progress 完成通话也不推进
///
/// 结算只推进 `session.quest`（发起通话时选中的那一条），
/// 于是周任务、月任务永远停在 0。而设计上它们本来就该由任意合格通话累积
/// （「本月累计通话 8 次」「和久未联系的好友聊 10 分钟」）。
///
/// 顺带修掉一个更硬的错误：累计型任务一律累加**秒数**，
/// 而 `monthly_network` 的单位是**次数**（target 8）——
/// 一次 10 秒的通话就把它顶成达成，而不是八次。
void main() {
  /// 真实的四个档位任务（从 assets 读，不用手写的替身 ——
  /// 手写的话门槛改了测试还是绿的）。
  late List<Quest> pool;

  setUpAll(() {
    final String raw =
        File('assets/config/tasks.json').existsSync()
            ? File('assets/config/tasks.json').readAsStringSync()
            : File('../assets/config/tasks.json').readAsStringSync();
    final Map<String, dynamic> json = jsonDecode(raw) as Map<String, dynamic>;
    pool = (json['quests'] as List<dynamic>)
        .map((e) => Quest.fromJson(e as Map<String, dynamic>))
        .where((q) => q.enabled)
        .toList();
  });

  Quest quest(String id) => pool.firstWhere((q) => q.questId == id);

  /// 一个「够高的等级」，让今日副任务槽解锁（`sideSlotUnlockLevel = 11`）。
  /// 不然 `forToday` 只返回主任务一条，测不到「换下一条」。
  ///
  /// 直接用 `LevelSystem.totalXpAtLevel(20)` 反推所需 XP，而不是猜一个数字 ——
  /// 猜小了等级不够，猜大了也行但说不清为什么是这个数。
  const int highXp = 200000;

  ReachlyData dataWith(Map<String, QuestProgress> progress) => ReachlyData(
        stats: const UserStats(
          streakDays: 0,
          maxStreakDays: 0,
          totalCalls: 0,
          totalDurationSec: 0,
          distinctFriendsCalled: 0,
          emberBalance: 0,
          totalEmberEarned: 0,
          totalXp: highXp,
        ),
        friends: const <Friend>[],
        quests: pool,
        achievements: const [],
        progress: progress,
        questProgress: progress,
        unlocked: const <String>{},
        achievementProgress: const <String, int>{},
        counters: RateLimitCounters.empty,
        callHistory: const <CallHistoryEntry>[],
      );

  setUpAll(() {
    // 前提自证：这个 XP 必须真的够到副任务解锁等级，否则下面几条是空转。
    expect(LevelSystem.levelForXp(highXp),
        greaterThanOrEqualTo(QuestRules.sideSlotUnlockLevel),
        reason: '等级不够时 forToday 只返回主任务，本组断言会失去意义');
  });

  group('[机制] 首页顶部任务卡：完成一条就换下一条', () {
    test('★ 全部未完成 → 主卡是第一条；侧栏不含它（不重复）', () {
      final ReachlyData data = dataWith(<String, QuestProgress>{});
      final Quest? main = data.mainQuest;
      final List<Quest> sides = data.sideQuests;

      expect(main, isNotNull);
      expect(sides.length, greaterThanOrEqualTo(1),
          reason: '等级够了就该有副任务；否则这条测试的前提不成立');
      expect(sides.map((q) => q.questId), isNot(contains(main!.questId)),
          reason: '★ 主卡展示的那条不能同时出现在下面小行里 —— '
              '用户会以为有两件一样的任务');
    });

    test('★★ 完成主卡这一条之后，主卡必须换成下一条未完成的', () {
      final ReachlyData fresh = dataWith(<String, QuestProgress>{});
      final String first = fresh.mainQuest!.questId;

      final ReachlyData after = dataWith(<String, QuestProgress>{
        first: QuestProgress(
          questId: first,
          completedCount: 1,
          periodStart: DateTime.now(),
        ),
      });

      expect(after.mainQuest, isNotNull,
          reason: '★ 这就是用户报的「完成后固定在一条」—— '
              '换了实现之后这里必须是**另一条**，不能是 null、更不能还是第一条');
      expect(after.mainQuest!.questId, isNot(first),
          reason: '★ 完成后主卡要换成下一条未完成的');
    });

    test('★ 已完成的**不得出现在首页**（首页是待办区，不做残影）', () {
      final ReachlyData fresh = dataWith(<String, QuestProgress>{});
      final List<Quest> all = fresh.todayQuests;
      expect(all.length, greaterThanOrEqualTo(2),
          reason: '前提：等级够，今天至少有一条副任务');

      final Map<String, QuestProgress> firstDone = <String, QuestProgress>{
        all.first.questId: QuestProgress(
          questId: all.first.questId,
          completedCount: 1,
          periodStart: DateTime.now(),
        ),
      };
      final ReachlyData data = dataWith(firstDone);

      expect(
        data.openTodayQuests.map((Quest q) => q.questId),
        isNot(contains(all.first.questId)),
        reason: '★ 已完成的那条不该出现在待办列表里',
      );
      expect(
        data.todaySideQuests.map((Quest q) => q.questId),
        isNot(contains(all.first.questId)),
        reason: '★ 首页的小行里也不许出现它 —— 用户看到的会是一个'
            '「已经在打勾却还挂在待办区」的条目，读起来像还没做完',
      );
      expect(data.mainQuest!.questId, isNot(all.first.questId),
          reason: '主卡要换成下一条没做的');
    });

    test('★ 今天全做完 → 主卡为 null、首页一片待办都不剩', () {
      final ReachlyData fresh = dataWith(<String, QuestProgress>{});
      final Map<String, QuestProgress> all = <String, QuestProgress>{
        for (final Quest q in fresh.todayQuests)
          q.questId: QuestProgress(
            questId: q.questId,
            completedCount: 1,
            periodStart: DateTime.now(),
          ),
      };
      final ReachlyData done = dataWith(all);
      expect(done.mainQuest, isNull, reason: '全清完就该交给 AllClear 卡片');
      expect(done.openTodayQuests, isEmpty);
      expect(done.todaySideQuests, isEmpty,
          reason: '★ 已完成的一条都不显示（用户明确要求：'
              '「应该只显示未完成的，已完成就不需要显示了」）。'
              '上一轮这里断言的是「侧栏仍列出已完成的」—— '
              '那条断言把错误的期望冻住了，本轮翻转');
    });

    test('任务页仍保留已完成项（与首页是两套口径）', () {
      final ReachlyData fresh = dataWith(<String, QuestProgress>{});
      final Quest first = fresh.todayQuests.first;
      final ReachlyData data = dataWith(<String, QuestProgress>{
        first.questId: QuestProgress(
          questId: first.questId,
          completedCount: 1,
          periodStart: DateTime.now(),
        ),
      });
      expect(data.sideQuests.map((Quest q) => q.questId),
          contains(first.questId),
          reason: 'QuestBoard 是「今天有哪些任务」的完整清单，做完的要带勾可见 —— '
              '所以它用 `sideQuests`，首页用 `todaySideQuests`，两者故意不同');
    });
  });

  group('[机制] 一次通话还能推进哪些任务', () {
    /// 一次合格通话的采样。默认音质/摄像头都达标。
    /// （摄像头比例由 `satisfies` 的 `camera` 参数覆盖。）
    Friend peer({DateTime? lastCall, int totalCallCount = 5}) => Friend(
          id: 'peer-1',
          name: 'Alex',
          bondLevel: BondLevel.closeFriend,
          bondScore: 20,
          status: PresenceStatus.available,
          lastCallAt: lastCall,
          totalCallCount: totalCallCount,
        );

    bool satisfies(
      Quest q, {
      required int durationSec,
      DateTime? lastCall,
      CallMediaType media = CallMediaType.video,
      QuestProgress? previous,
      DateTime? now,
      double camera = 1,
    }) =>
        QuestJudge.alsoSatisfies(
          quest: q,
          friend: peer(lastCall: lastCall),
          durationSec: durationSec,
          mediaType: media,
          quality: CallQualitySample(
            avgRttMs: 80,
            packetLossPercent: 0.2,
            cameraOnRatioSelf: camera,
            cameraOnRatioPeer: camera,
            muteRatioSelf: 0,
            muteRatioPeer: 0,
          ),
          previousProgress: previous,
          now: now ?? DateTime.now(),
        );

    test('★ 周任务「Reconnect」：与久未联系的好友聊够 10 分钟才算', () {
      final Quest q = quest('weekly_reconnect');
      final DateTime tenDaysAgo = DateTime.now().subtract(const Duration(days: 10));
      final DateTime yesterday = DateTime.now().subtract(const Duration(days: 1));

      expect(satisfies(q, durationSec: 600, lastCall: tenDaysAgo), isTrue,
          reason: '久未联系 + 够时长 → 应该推进周任务');
      expect(satisfies(q, durationSec: 300, lastCall: tenDaysAgo), isFalse,
          reason: '只聊了 5 分钟，没到 10 分钟门槛');
      expect(satisfies(q, durationSec: 600, lastCall: yesterday), isFalse,
          reason: '★ 昨天刚聊过，不算「久未联系」（min_last_called_days=7）');
    });

    test('★ 周任务「Weekend Adventure」必须真的在周末才算', () {
      final Quest q = quest('weekly_weekend');
      expect(q.weekday, isNotNull, reason: '这条任务配了 weekday [6,7]');

      // 2026-09-26 周六 / 2026-09-23 周三。
      expect(
        satisfies(q, durationSec: 1200, now: DateTime(2026, 9, 26, 15)),
        isTrue,
      );
      expect(
        satisfies(q, durationSec: 1200, now: DateTime(2026, 9, 23, 15)),
        isFalse,
        reason: '★ 原判定引擎解析了 weekday 却从来没校验 —— '
            '「周末深聊 20 分钟」在周二也判达成',
      );
    });

    test('★ 月任务「People Person」按**次数**累计，不是按秒数', () {
      final Quest q = quest('monthly_network');
      expect(q.accumulate!.isDuration, isFalse,
          reason: '它是 call_count，单位是次数');

      // 已经打了 7 次。再来一次 10 秒的通话就该达成 —— 因为第 8 **次**到了。
      final QuestProgress seven = QuestProgress(
        questId: q.questId,
        completedCount: 7,
        periodStart: DateTime.now(),
        accumulatedValue: 7,
      );
      expect(satisfies(q, durationSec: 10, previous: seven), isTrue,
          reason: '第 8 次通话，累计 8 次 → 达成');

      // 只打过 1 次，这一次无论多久都不该达成「8 次」。
      final QuestProgress one = QuestProgress(
        questId: q.questId,
        completedCount: 1,
        periodStart: DateTime.now(),
        accumulatedValue: 1,
      );
      expect(satisfies(q, durationSec: 3600, previous: one), isFalse,
          reason: '★ 原来是「一律加秒数」——一次 10 秒的通话就把 8 次顶成达成。'
              '改成按类型累加后，一次通话只能 +1');
    });

    test('累计步骤按类型分开（这一条是上面那个缺陷的直接判据）', () {
      expect(QuestJudge.accumulateStep(quest('monthly_network'), 600), 1,
          reason: 'call_count → 每次 +1');
      expect(QuestJudge.accumulateStep(quest('monthly_bond'), 600), 600,
          reason: 'total_duration_sec → 加秒数');
    });

    test('视频任务要求摄像头在线；语音通话不要求', () {
      // 用 `monthly_bond`（对象不限、累计时长 60 分钟）来单独考察摄像头那一项，
      // 免得被 weekday / target 之类的条件串味。
      final Quest q = quest('monthly_bond');
      final QuestProgress prev = QuestProgress(
        questId: q.questId,
        completedCount: 0,
        periodStart: DateTime.now(),
        accumulatedValue: 3000, // 已经攒了 50 分钟，再聊 15 分钟就够 60
      );

      expect(satisfies(q, durationSec: 900, media: CallMediaType.voice,
          previous: prev), isTrue,
          reason: '语音通话不要求摄像头 —— 这是判定引擎第 ⑤ 步的既有设计');
      expect(satisfies(q, durationSec: 900, media: CallMediaType.video,
          previous: prev, camera: 0.2), isFalse,
          reason: '★ 视频任务要求双方摄像头累计在线 ≥50%，只开 20% 不算');
    });

    test('未接通的通话（0 秒）不能推进任何任务', () {
      for (final Quest q in pool) {
        expect(satisfies(q, durationSec: 0), isFalse,
            reason: '${q.questId} 被一次 0 秒通话推进了');
      }
    });
  });

  group('[源码] 首页任务区的每一种卡都是任务列表的入口', () {
    test('★ 主卡 / 副任务行 / AllClear 卡都必须能点进任务列表', () {
      // 这一条是补一个**副作用**留下的洞：
      // 首页顶部原来永远是 `_MainQuestCard`（有 onTap），`_AllClearCard`
      // 几乎见不到。改成「取第一条未完成」之后，今天全做完就会真的切到
      // `_AllClearCard` —— 而它当时没有 onTap，用户看到的就是
      // 「顶部的任务点不进去了」。
      //
      // 三种卡一起钉：只要任务区里还有一种是死的，这个 bug 就会换个形态回来。
      final String page = _stripComments(
          _read('lib/features/home/today_page.dart'));
      for (final String cls in <String>[
        '_MainQuestCard',
        '_SideQuestRow',
        '_AllClearCard',
      ]) {
        final int start = page.indexOf('class $cls');
        expect(start, isNonNegative, reason: '找不到 $cls');
        final int next = page.indexOf('\nclass ', start + 1);
        final String body =
            page.substring(start, next < 0 ? page.length : next);
        expect(body.contains("context.push('/quests')"), isTrue,
            reason: '★ $cls 没有进任务列表的入口 —— '
                '用户点上去没有任何反应');
      }
    });
  });

  group('[源码] 结算链路必须遍历其他生效任务', () {
    late String providers;

    setUpAll(() {
      final File f = File('lib/core/providers/reachly_providers.dart');
      providers = _stripComments(f.existsSync()
          ? f.readAsStringSync()
          : File('../lib/core/providers/reachly_providers.dart')
              .readAsStringSync());
    });

    test('★ settleCall 里必须遍历 activeQuests（否则周/月任务推不动）', () {
      final int idx = providers.indexOf('Future<List<Achievement>> settleCall(');
      expect(idx, isNonNegative);
      final String body = providers.substring(idx, idx + 4200);
      expect(body.contains('current.activeQuests'), isTrue,
          reason: '★ 只推进 session.quest 的话，周任务与月任务永远停在 0');
      expect(body.contains('QuestJudge.alsoSatisfies'), isTrue);
    });

    test('activeQuests 只含真正上架的（今日 + 本周 + 本月）', () {
      final int idx = providers.indexOf('List<Quest> get activeQuests');
      expect(idx, isNonNegative);
      final String body = providers.substring(idx, idx + 420);
      expect(body.contains('todayQuests'), isTrue,
          reason: '今日部分复用 todayQuests（它自己就是 forToday 的结果）');
      expect(body.contains('forWeek'), isTrue);
      expect(body.contains('forMonth'), isTrue);
      expect(body.contains('quests.map'), isFalse,
          reason: '不要拿任务池全表 —— 本周没被选中的周任务不该推进');
    });
  });

  group('[机制] Recent 列表：无效通话要有标注', () {
    CallHistoryEntry entry({
      required bool passed,
      required int durationSec,
      String reason = '',
    }) =>
        CallHistoryEntry(
          friendId: 'peer-1',
          friendName: 'Alex',
          durationSec: durationSec,
          startedAt: DateTime.now().subtract(const Duration(hours: 2)),
          mediaType: 'video',
          passed: passed,
          failReason: reason,
        );

    test('通过判定的通话没有标签（正常通话不需要标注）', () {
      expect(entry(passed: true, durationSec: 1230).outcomeLabel, '');
    });

    test('★ 未通过的要给出原因，而不是让用户看到一个 0:00', () {
      expect(entry(passed: false, durationSec: 0).outcomeLabel, 'No answer');
      expect(entry(passed: false, durationSec: 20).outcomeLabel, 'Too short');
      expect(
        entry(passed: false, durationSec: 400, reason: '4 more min would have done it.')
            .outcomeLabel,
        'Too short',
      );
      expect(
        entry(passed: false, durationSec: 900, reason: 'Turn your camera on next time to count this quest.')
            .outcomeLabel,
        'Camera off',
      );
      expect(
        entry(passed: false, durationSec: 900, reason: 'You have reached your quest limit — try again tomorrow.')
            .outcomeLabel,
        'Daily limit',
      );
      // 认不出来的原因也要有个不出错的兜底，不能吐半句英文。
      expect(
        entry(passed: false, durationSec: 900, reason: 'something unexpected')
            .outcomeLabel,
        "Didn't count",
      );
    });
  });
}

/// 去掉整行注释。
String _stripComments(String src) {
  final StringBuffer out = StringBuffer();
  for (final String line in src.split('\n')) {
    final int slash = line.indexOf('//');
    final bool wholeLine =
        slash >= 0 && line.substring(0, slash).trim().isEmpty;
    out.writeln(wholeLine ? '' : line);
  }
  final String joined = out.toString();
  return joined.endsWith('\n')
      ? joined.substring(0, joined.length - 1)
      : joined;
}

/// 读一个仓库内的文件（兼容从 reachly_app/ 或仓库根目录跑测试）。
String _read(String rel) {
  for (final String path in <String>[rel, '../$rel', '../../$rel']) {
    final File f = File(path);
    if (f.existsSync()) return f.readAsStringSync();
  }
  throw StateError('读不到文件：$rel');
}
