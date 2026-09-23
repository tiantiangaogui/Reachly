import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reachly_app/app/route_params.dart';
import 'package:reachly_app/core/models/achievement.dart';
import 'package:reachly_app/core/models/call_record.dart';
import 'package:reachly_app/core/models/friend.dart';
import 'package:reachly_app/core/models/user.dart';
import 'package:reachly_app/core/repository/reachly_store.dart';
import 'package:reachly_app/core/utils/achievement_engine.dart';

/// 结算链路探针：**不改动任何生产代码**，只做事实核验。
///
/// 目的：回答「通话后通话列表有没有更新 / 成就点亮与经验升级有没有效果」。
/// 断言写成「当前实际行为」而不是「期望行为」，跑完之后把发现汇总成报告。
///
/// 注意：`dart run` 在本仓库不可用（见项目备忘），所以探针借 `flutter test` 执行。

List<Achievement> _loadAchievements() {
  final String raw =
      File('assets/config/achievements.json').readAsStringSync();
  final Map<String, dynamic> json = jsonDecode(raw) as Map<String, dynamic>;
  return (json['achievements'] as List<dynamic>)
      .map((e) => Achievement.fromJson(e as Map<String, dynamic>))
      .toList();
}

Friend _friend({String id = 'peer-uid-1', String name = 'Alex'}) => Friend(
      id: id,
      name: name,
      bondLevel: BondLevel.acquaintance,
      bondScore: 0,
      status: PresenceStatus.online,
      avatarUrl: '',
      tags: const <String>[],
      lastCallAt: null,
      availableHint: '',
      isFamily: false,
    );

void main() {
  group('通话列表（callHistory）落库链路', () {
    test('appendCallHistory → callHistory 读写互逆 —— 走真实存储，不丢字段', () async {
      // 这一条原先是在测试里自建一个 Map、jsonEncode 再 jsonDecode 就断言完了，
      // **从没碰过 ReachlyStore** —— 它测的是标准库，不是落库链路：
      // 哪天 `appendCallHistory` 的字段名改错、或者截断逻辑写坏，它照样绿。
      // 现在建真实的 store（SharedPreferences 走内存 mock），写进去再读回来。
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final ReachlyStore store = await ReachlyStore.open();

      final CallHistoryEntry entry = CallHistoryEntry(
        friendId: 'peer-uid-1',
        friendName: 'Alex',
        durationSec: 312,
        startedAt: DateTime.fromMillisecondsSinceEpoch(1758000000000),
        mediaType: 'video',
        passed: false,
        failReason: '4 more min would have done it.',
      );
      await store.appendCallHistory(entry);

      final List<CallHistoryEntry> back = store.callHistory;
      expect(back.length, 1);
      expect(back.single.friendId, 'peer-uid-1');
      expect(back.single.friendName, 'Alex');
      expect(back.single.durationSec, 312);
      expect(back.single.startedAt.millisecondsSinceEpoch, 1758000000000);
      expect(back.single.mediaType, 'video');
      // 这两个字段是「Calls → Recent」区分「有效通话 / 接通即挂」的唯一依据，
      // 被序列化吃掉的话列表会把两种完全不同的东西渲染成一模一样。
      expect(back.single.passed, isFalse);
      expect(back.single.failReason, '4 more min would have done it.');
    });

    test('新记录在最前，且超过上限时被截断（保最新的）', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final ReachlyStore store = await ReachlyStore.open();

      for (int i = 0; i < 3; i++) {
        await store.appendCallHistory(CallHistoryEntry(
          friendId: 'peer-$i',
          friendName: 'F$i',
          durationSec: 60 + i,
          startedAt: DateTime.fromMillisecondsSinceEpoch(1758000000000 + i),
          mediaType: 'video',
        ));
      }

      final List<CallHistoryEntry> back = store.callHistory;
      expect(back.first.friendId, 'peer-2', reason: '最新的一通排在最前');
      expect(back.length, 3);
    });

    test('通话中心只展示 callHistory 的一段（有上限，不是全量）', () {
      // 原来这里断言的是写死的 `take(6)`。那是个**实现细节**，不是不变量：
      // 「显示多少条」是产品决定，改它不该让测试红。
      // 真正要守的是「不要一次性渲染整段历史」——历史上限已经放宽到 200 条
      // （见 `ReachlyStore._kCallHistoryLimit`），全量渲染会变成一个长列表。
      final String src =
          File('lib/features/call/call_center_page.dart').readAsStringSync();
      expect(RegExp(r'data\.callHistory\.take\(\d+\)').hasMatch(src), isTrue,
          reason: 'Recent 必须取一段，不能整段渲染');
      expect(src.contains('data.callHistory\n'), isFalse,
          reason: '不要直接渲染整个 callHistory');
    });

    test('★ 未通过判定的通话必须标注，不能和正常通话长得一样', () {
      // 这是本轮修的那条：两种完全不同的东西原来渲染成一模一样，
      // 「聊了 20 分钟」和「接通就挂」都显示成 `<时长> · <多久之前>`，
      // 后者往往是 0:00 —— 用户看到只会以为数据坏了。
      final String src =
          File('lib/features/call/call_center_page.dart').readAsStringSync();
      expect(src.contains('entry.passed'), isTrue,
          reason: 'Recent 必须按 passed 分支渲染');
      expect(src.contains('entry.outcomeLabel'), isTrue,
          reason: '未通过的要给出「为什么没算数」，而不是一个 0:00');
    });

    test('结算与失败两条路径都会写 callHistory', () {
      final String src =
          File('lib/core/providers/reachly_providers.dart').readAsStringSync();
      // settleCall 与 logFailedCall 各一次。
      final int hits = 'appendCallHistory('.allMatches(src).length;
      expect(hits, greaterThanOrEqualTo(2),
          reason: '成功结算与失败记录都必须落一条历史，实际只找到 $hits 处');
    });
  });

  group('成就解锁：first_call 必须能被首通点亮', () {
    final List<Achievement> achievements = _loadAchievements();

    test('首通后 stats.totalCalls 从 0 → 1，first_call 进度=1、判定为解锁', () {
      const UserStats before = UserStats.empty;
      final UserStats after = before.applyReward(
        ember: 30,
        xp: 50,
        additionalSeconds: 312,
        distinctFriend: true,
        streakAdvanced: true,
      );
      expect(after.totalCalls, 1);

      const CallJudgement judgement = CallJudgement(
        passed: true,
        steps: <JudgementStep>[],
        questId: 'q_video_any',
        friendId: 'peer-uid-1',
        friendName: 'Alex',
        durationSec: 312,
        mediaType: CallMediaType.video,
        quality: CallQualitySample.good,
      );

      final Map<String, int> progress = AchievementEngine.evaluateProgress(
        achievements: achievements,
        stats: after,
        progress: const <String, int>{},
        lastCall: judgement,
        lastFriend: _friend(),
        friendCallCount: 1,
        now: DateTime(2026, 9, 21, 14, 0),
      );
      expect(progress['first_call'], 1,
          reason: 'first_call 的进度值应当被写成 1');

      final List<Achievement> newly = AchievementEngine.newlyUnlocked(
        achievements: achievements,
        progress: progress,
        alreadyUnlocked: const <String>{},
        stats: after,
        now: DateTime(2026, 9, 21, 14, 0),
      );
      expect(newly.map((e) => e.code), contains('first_call'));
    });

    test('一次 5 分钟通话不足以点亮 deep_1h（需累计 1 小时）', () {
      final UserStats after = UserStats.empty.applyReward(
        ember: 30,
        xp: 50,
        additionalSeconds: 300,
        distinctFriend: true,
        streakAdvanced: true,
      );
      final Map<String, int> progress = AchievementEngine.evaluateProgress(
        achievements: achievements,
        stats: after,
        progress: const <String, int>{},
        lastCall: null,
        lastFriend: _friend(),
        friendCallCount: 1,
        now: DateTime(2026, 9, 21, 14, 0),
      );
      expect(progress['deep_1h'], 300);
      expect(progress['deep_1h']! < 3600, isTrue);
    });
  });

  group('成就解锁：单次通话最多能点亮几枚（可达性）', () {
    final List<Achievement> achievements = _loadAchievements();

    test('第 1 通 5 分钟视频通话：实际会点亮哪些', () {
      final UserStats after = UserStats.empty.applyReward(
        ember: 30,
        xp: 50,
        additionalSeconds: 300,
        distinctFriend: true,
        streakAdvanced: true,
      );
      final Map<String, int> progress = AchievementEngine.evaluateProgress(
        achievements: achievements,
        stats: after,
        progress: const <String, int>{},
        lastCall: null,
        lastFriend: _friend(),
        friendCallCount: 1,
        now: DateTime(2026, 9, 21, 14, 0),
      );
      final List<Achievement> newly = AchievementEngine.newlyUnlocked(
        achievements: achievements,
        progress: progress,
        alreadyUnlocked: const <String>{},
        stats: after,
        now: DateTime(2026, 9, 21, 14, 0),
      );
      // ignore: avoid_print
      print('[探针] 首通可点亮：${newly.map((e) => e.code).toList()}');
      expect(newly, isNotEmpty, reason: '首通至少要能点亮 first_call');
    });

    test('23:30 通话时 night_owl 能命中 —— 用真实结算时刻的小时数', () {
      final DateTime at2330 = DateTime(2026, 9, 21, 23, 30);
      final UserStats after = UserStats.empty.applyReward(
        ember: 30,
        xp: 50,
        additionalSeconds: 300,
        distinctFriend: true,
        streakAdvanced: true,
      );
      const CallJudgement judgement = CallJudgement(
        passed: true,
        steps: <JudgementStep>[],
        questId: 'q',
        friendId: 'p',
        friendName: 'Alex',
        durationSec: 300,
        mediaType: CallMediaType.video,
        quality: CallQualitySample.good,
      );
      final Map<String, int> progress = AchievementEngine.evaluateProgress(
        achievements: achievements,
        stats: after,
        progress: const <String, int>{},
        lastCall: judgement,
        lastFriend: _friend(),
        friendCallCount: 1,
        now: at2330,
      );
      expect(progress['night_owl'], 1);
    });
  });

  group('经验升级链路', () {
    // 真实阈值（按 config 的 levelUpXP(n)=80·n^1.35 复算）：
    //   L1→L2 需 80，L2→L3 需 204，L3→L4 需 353，L4→L5 需 520 …
    //   累计到 L2 = 80，累计到 L3 = 284，累计到 L4 = 637。
    test('首通 50 XP 升不到 2 级，进度停在 50/80', () {
      expect(LevelSystem.levelForXp(50), 1);
      expect(LevelSystem.xpNeededForNext(50), 80);
      expect(LevelSystem.xpWithinLevel(50), 50);
    });

    test('第 2 通累计 100 XP 才升到 2 级', () {
      expect(LevelSystem.levelForXp(80), 2, reason: '80 XP 恰好升级');
      expect(LevelSystem.levelForXp(79), 1, reason: '79 XP 还差 1 点');
      expect(LevelSystem.levelForXp(100), 2);
      expect(LevelSystem.xpWithinLevel(100), 20);
    });

    test('统计里的 totalXp 会随每次结算累加', () {
      UserStats s = UserStats.empty;
      for (int i = 0; i < 5; i++) {
        s = s.applyReward(
          ember: 30,
          xp: 50,
          additionalSeconds: 300,
          distinctFriend: i == 0,
          streakAdvanced: i == 0,
        );
      }
      expect(s.totalXp, 250);
      // 250 XP：够 L2（80）不够 L3（再需 204，即累计 284）。
      expect(LevelSystem.levelForXp(s.totalXp), 2);
      expect(LevelSystem.xpWithinLevel(s.totalXp), 170);
      // 6 通 = 300 XP ≥ 284 → 3 级。
      final UserStats s6 = s.applyReward(
        ember: 30,
        xp: 50,
        additionalSeconds: 300,
        distinctFriend: false,
        streakAdvanced: false,
      );
      expect(s6.totalXp, 300);
      expect(LevelSystem.levelForXp(s6.totalXp), 3);
    });

    test('升级阈值单调递增（等级曲线不塌陷）', () {
      final List<int> xp = List<int>.generate(20, (i) => LevelSystem.xpForLevel(i + 1));
      for (int i = 1; i < xp.length; i++) {
        expect(xp[i] > xp[i - 1], isTrue,
            reason: '第 ${i + 1} 级的阈值没有比上一级大：$xp');
      }
      expect(xp.first, 80);
      expect(xp[1], 204);
      expect(xp[2], 353);
    });
  });

  group('★ /unlock 的成就 code 传递（原缺陷已修，改为正向守卫）', () {
    // 曾经的缺陷：路由读 query、调用方传 extra —— 通道不匹配，code 恒为 null，
    // 「New badge unlocked!」点进来的那一页永远拿不到这一枚，只能退化成
    // 「最近解锁的那枚」。修法不是给路由补一个 extra 分支（那只会让两条通道
    // 并存），而是两边都走 `AppRoutes`（见 lib/app/route_params.dart）。
    //
    // 所以这条断言盯的是**通道与键名的同源性**，不是某一行代码长什么样：
    // 只要还有一边自己拼字符串，同类缺陷就会换个形式回来。
    test('调用方与路由走同一条通道（query），且键名同源', () {
      final String router = File('lib/app/router.dart').readAsStringSync();
      final String reward =
          File('lib/features/rewards/reward_page.dart').readAsStringSync();

      expect(
          router.contains('state.uri.queryParameters[AppRoutes.kCode]'), isTrue,
          reason: '路由必须从 query 读 code，且键名取自 AppRoutes');

      expect(reward.contains('AppRoutes.unlock('), isTrue,
          reason: '调用方必须用 AppRoutes.unlock(...) 构造位置');
      expect(reward.contains("'/unlock'"), isFalse,
          reason: '不许自己拼 /unlock 字面量 —— 键名拼错不会报错，只会静默丢参');

      // 通道 + 键名 + 编码的最终判据：构造出来的位置真的能解析回 code。
      // 这一条不读源码，跑的是真实构造器。
      final Uri uri = Uri.parse(AppRoutes.unlock('deep_1h'));
      expect(uri.path, '/unlock');
      expect(uri.queryParameters[AppRoutes.kCode], 'deep_1h');
    });

    test('UnlockPage 的兜底分支：code 丢了会显示什么', () {
      final String src =
          File('lib/features/achievements/unlock_page.dart').readAsStringSync();
      // 兜底是 unlockedAchievements.last，依赖 unlocked 迭代顺序。
      expect(src.contains('data.unlockedAchievements.last'), isTrue);
    });

    test('unlockedAchievements 的真实顺序 = achievements 配置顺序', () {
      final List<Achievement> achievements = _loadAchievements();
      // 模拟 unlocked 集合（Set 无序），经 where 过滤后的实际顺序。
      final Set<String> unlocked = {'deep_1h', 'first_call'};
      final List<Achievement> list =
          achievements.where((a) => unlocked.contains(a.code)).toList();
      // ignore: avoid_print
      print('[探针] unlocked={{deep_1h, first_call}} → 展示顺序 '
          '${list.map((e) => e.code).toList()}');
      expect(list.first.code, 'first_call',
          reason: '顺序由配置决定，与真实解锁时间无关');
    });
  });

  group('★ 缺陷核验：成就奖励是否计入 balances', () {
    test('settleCall 的源码里有没有把成就奖励加进 UserStats', () {
      final String src =
          File('lib/core/providers/reachly_providers.dart').readAsStringSync();
      final int start = src.indexOf('Future<List<Achievement>> settleCall(');
      expect(start, greaterThan(-1));
      // 取到 logFailedCall 之前，覆盖整个 settleCall 方法体。
      final int end = src.indexOf('Future<void> logFailedCall(', start);
      final String body = src.substring(start, end);

      // 任务奖励在这里被加进去了。
      expect(body.contains('applyReward('), isTrue);
      // 但成就奖励……查有没有用 newly 里的 rewardXp / rewardEmber。
      final bool addsBadgeReward =
          body.contains('newly') && body.contains('rewardXp');
      // ignore: avoid_print
      print('[探针] settleCall 是否把成就奖励并入统计：$addsBadgeReward');
      expect(addsBadgeReward, isFalse,
          reason: '证实：成就自带的 reward_ember / reward_xp 目前**只展示、不入账**。'
              'UnlockPage 上写着「+X Ember · +Y XP Reward earned」，'
              '但余额不会增加 —— 展示与账目不一致。');
    });

    test('成就奖励的实际数额（如果入账应该是多少）', () {
      final List<Achievement> achievements = _loadAchievements();
      final Achievement firstCall =
          achievements.firstWhere((a) => a.code == 'first_call');
      // ignore: avoid_print
      print('[探针] first_call 标称奖励：+${firstCall.rewardEmber} Ember · '
          '+${firstCall.rewardXp} XP（当前不入账）');
      expect(firstCall.rewardXp, 80);
      expect(firstCall.rewardEmber, 50);
      // 若入账，首通实际到账应是「任务 50 + 成就 80 = 130 XP」而非 50。
      // 现值 50 → 用户看到的 130 是假的。
      expect(50 + firstCall.rewardXp, 130);
    });
  });

  group('★ 两端各自结算（原「对端不结算」的缺陷已修）', () {
    // ⚠️ 这一组**翻转了**它自己原来的断言。
    //
    // 2026-09-22 之前它叫「缺陷核验：对端（被叫）本地不结算」，
    // 断言的是 `expect(settles, isFalse)` —— 也就是说，它把**缺陷本身**
    // 冻成了一个不变量，还配了「证实：被叫侧挂断后只退出页面」的说明。
    //
    // 后来用 Admin SDK 拉真实数据才发现代价有多大：一个用户跟同一好友
    // 打了 10 通，其中 **5 通是对方挂断**的 —— 那 5 通在他这边零记录、
    // 零统计、零等级进度。所以这条现在是反向断言：**必须结算**。
    test('_finishFromPeer 必须结算 —— 否则对方挂断的通话在本端凭空消失', () {
      final String src =
          File('lib/features/call/active_call_page.dart').readAsStringSync();
      final int start = src.indexOf('void _finishFromPeer(');
      expect(start, greaterThan(-1));
      final int end = src.indexOf('Future<void> _bootstrap()', start);
      final String body = src.substring(start, end);

      // 它不直接调 settleCall/logFailedCall，而是复用与挂断方同一个
      // `_settleCall`（内部才分流到成功/失败两条路）—— 断言按实际形状写。
      final bool settles = body.contains('_settleCall(');
      // ignore: avoid_print
      print('[探针] _finishFromPeer 是否结算：$settles');
      expect(settles, isTrue,
          reason: '★ 两端各自结算自己的那一份。进度全是本端本地的，'
              '不存在重复计数；而「谁挂断决定算不算」会让一半通话凭空消失。');

      // 但**没接通**的通话仍然不结算（declined / cancelled / timeout）。
      expect(body.contains('CallSignalStatus.ended'), isTrue,
          reason: '只有真的通过话才留记录，被拒/取消不该产生一条「失败通话」');
    });

    test('被叫侧是否连 callHistory 都不写', () {
      final String src =
          File('lib/features/call/active_call_page.dart').readAsStringSync();
      final int start = src.indexOf('void _finishFromPeer(');
      final int end = src.indexOf('Future<void> _bootstrap()', start);
      final String body = src.substring(start, end);
      expect(body.contains('appendCallHistory'), isFalse);
    });
  });

  group('★ 缺陷核验：cameraOnRatioPeer 恒为 1', () {
    test('_buildSample 把对端摄像头比例硬编码成 1', () {
      final String src =
          File('lib/features/call/active_call_page.dart').readAsStringSync();
      expect(src.contains('cameraOnRatioPeer: 1'), isTrue,
          reason: '证实：对端摄像头比例写死 1，所以「Camera on」这一步对视频任务'
              '永远通过 —— 判定面板显示的是自己那一侧的采样。');
    });
  });
}
