import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:reachly_app/core/models/friend.dart';
import 'package:reachly_app/core/repository/reachly_store.dart';

/// 冻结「好友关系等级」这条链路的两个缺陷，以及它们的修复。
///
/// ## 修之前是什么样
///
/// 等级是从**本地通话历史**里数出来的：
///
/// ```dart
/// newCallCount = current.callCountWith(friend.id) + 1   // 数历史条数
/// bondLevel    = BondRules.levelForCalls(newCallCount)
/// ```
///
/// 而通话历史是 `list.take(30)` —— **只留最近 30 条**。两个后果：
///
/// **① 等级封顶在 Close Friend。** `callCountWith ≤ 30` ⇒
/// `newCallCount ≤ 31`，而 Best Friend 要 50、Soul Bond 要 100。
/// 两个等级、连同 `bond_50`（Ride or Die）与 `bond_100`（Soul Bond）
/// **两枚成就**，都是用户永远拿不到的死内容 —— 它们各自的颜色和徽章
/// 都做好了，只是永远显示不出来。
///
/// **② 门槛数错了对象。** `logFailedCall`（接通即挂、时长不够等）
/// 写的是**同一个**通话历史，而 `callCountWith` 不区分通过与否。
/// 于是「10 次通话升 Close Friend」实际是「10 条通话记录」。
///
/// ## 修之后
///
/// 新增独立的持久化计数 `Friend.totalCallCount`：
///   - 单调递增、无上限；
///   - 只在 `settleCall`（判定通过）里 +1，失败路径不碰；
///   - 随好友持久化，云端同步保留本端这份。
///
/// ## 本文件的三段分工
///
/// 1. **机制级**：用真实 `BondRules` 算清「旧写法封顶在哪、新写法能到哪」。
/// 2. **持久化 + 迁移**：走真实 `ReachlyStore` 的存取，证明计数能存住，
///    且老数据（没有该字段）回填后**等级不会掉**。
/// 3. **源码级**：钉住「谁给它 +1」这件事，防止有人在失败路径上也加一次。
void main() {
  group('[机制] 旧写法的封顶 vs 新写法的可达范围', () {
    // 旧写法里 `callCountWith` 的上界 = 通话历史上限（reachly_store 的 take(30)）。
    const int historyLimit = 30;

    test('★ 旧写法：无论打多少次，最高只能到 closeFriend', () {
      BondLevel highest = BondLevel.acquaintance;
      for (int n = 1; n <= 500; n++) {
        final int occupied = n >= historyLimit ? historyLimit : n;
        // settleCall 里 `newCallCount = callCountWith(id) + 1`
        final BondLevel lv = BondRules.levelForCalls(occupied + 1);
        if (lv.index > highest.index) highest = lv;
      }
      expect(highest, BondLevel.closeFriend,
          reason: '这就是缺陷本身：上界 31，永远到不了 bestFriend(50) 与 '
              'soulBond(100)');
      expect(BondRules.levelForCalls(historyLimit + 1),
          isNot(BondLevel.bestFriend));
    });

    test('★ 新写法：五档全部可达', () {
      final Map<BondLevel, int> firstReached = <BondLevel, int>{};
      for (int n = 0; n <= 500; n++) {
        final BondLevel lv = BondRules.levelForCalls(n);
        firstReached.putIfAbsent(lv, () => n);
      }
      expect(firstReached[BondLevel.friend], BondRules.friendCalls);
      expect(firstReached[BondLevel.closeFriend], BondRules.closeFriendCalls);
      expect(firstReached[BondLevel.bestFriend], BondRules.bestFriendCalls);
      expect(firstReached[BondLevel.soulBond], BondRules.soulBondCalls);
      // 上限不再是 30 条历史，而是「用户打多少次就多少次」。
      expect(BondRules.levelForCalls(31), BondLevel.closeFriend);
      expect(BondRules.levelForCalls(50), BondLevel.bestFriend);
      expect(BondRules.levelForCalls(100), BondLevel.soulBond);
      expect(BondRules.levelForCalls(9999), BondLevel.soulBond);
    });

    test('★ 等级门槛与成就门槛必须是同一组数（否则会出现「升级了但没成就」）', () {
      // 成就 bond_10 / bond_50 / bond_100 的 condition_value 写在配置里，
      // BondRules 里再写一遍 —— 两处漂移的话，用户会看到
      // 「已经 Close Friend 了，Getting Closer 那枚成就却没亮」。
      final String cfg = _readAsset('achievements.json');
      final Map<String, dynamic> decoded =
          jsonDecode(cfg) as Map<String, dynamic>;
      final List<dynamic> all = decoded['achievements'] as List<dynamic>;

      final Map<String, int> bondAchievements = <String, int>{};
      for (final dynamic raw in all) {
        final Map<String, dynamic> a = raw as Map<String, dynamic>;
        if (a['condition_type'] == 'bond_calls') {
          bondAchievements[a['code'] as String] = (a['condition_value'] as num).toInt();
        }
      }
      expect(bondAchievements['bond_10'], BondRules.closeFriendCalls);
      expect(bondAchievements['bond_50'], BondRules.bestFriendCalls);
      expect(bondAchievements['bond_100'], BondRules.soulBondCalls);
    });

    test('callsToNextTier 与 levelForCalls 自洽（进度条不会说谎）', () {
      for (int n = 0; n <= 120; n++) {
        final int remaining = BondRules.callsToNextTier(n);
        if (remaining == 0) {
          expect(BondRules.levelForCalls(n), BondLevel.soulBond);
          continue;
        }
        // 「还差 remaining 次」的意思是：再打 remaining 次就换档。
        expect(BondRules.levelForCalls(n + remaining),
            isNot(BondRules.levelForCalls(n)),
            reason: 'n=$n 时进度条说还差 $remaining 次，但打完并没有升级 —— '
                '这个断言失败说明门槛与进度条用了两套数');
        // 而且 remaining 必须是最小的那个数。
        expect(BondRules.levelForCalls(n + remaining - 1),
            BondRules.levelForCalls(n),
            reason: 'n=$n 的 remaining=$remaining 不是最小值，进度条会低估');
      }
    });
  });

  group('[持久化] totalCallCount 能存住、且老数据迁移不会降级', () {
    test('★ 存取往返保留计数与等级', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final ReachlyStore store = await ReachlyStore.open();

      await store.saveFriends(<Friend>[
        _friend('peer-1', BondLevel.soulBond, totalCallCount: 137),
        _friend('peer-2', BondLevel.friend, totalCallCount: 4),
      ]);

      final List<Friend> back = store.friends;
      expect(back.length, 2);
      final Friend a = back.firstWhere((Friend f) => f.id == 'peer-1');
      expect(a.totalCallCount, 137, reason: '计数必须原样存回，不能被序列化吃掉');
      expect(a.bondLevel, BondLevel.soulBond);
      final Friend b = back.firstWhere((Friend f) => f.id == 'peer-2');
      expect(b.totalCallCount, 4);
    });

    test('★ 老数据（没有该字段）按等级下限回填 —— 只增不减', () async {
      // 模拟升级前存下来的 JSON：只有 bondLevel，没有 totalCallCount。
      final String legacy = jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'peer-old-1',
          'name': 'Old Best',
          'bondLevel': 'bestFriend',
          'bondScore': 100,
          'status': 'available',
          'avatarUrl': '',
          'tags': <String>[],
          'lastCallAt': null,
          'availableHint': '',
          'isFamily': false,
        },
        <String, dynamic>{
          'id': 'peer-old-2',
          'name': 'Old New',
          'bondLevel': 'acquaintance',
          'bondScore': 0,
          'status': 'offline',
          'avatarUrl': '',
          'tags': <String>[],
          'lastCallAt': null,
          'availableHint': '',
          'isFamily': false,
        },
      ]);
      SharedPreferences.setMockInitialValues(<String, Object>{
        'flutter.reachly.friends': legacy,
      });
      final ReachlyStore store = await ReachlyStore.open();

      final List<Friend> back = store.friends;
      final Friend best = back.firstWhere((Friend f) => f.id == 'peer-old-1');
      final Friend fresh = back.firstWhere((Friend f) => f.id == 'peer-old-2');

      expect(best.totalCallCount, BondRules.bestFriendCalls,
          reason: '★ 迁移必须至少给到该等级的下限 —— 给少了用户会当场降级');
      expect(best.bondLevel, BondLevel.bestFriend,
          reason: '迁移不得改变已得等级');
      expect(
        BondRules.levelForCalls(best.totalCallCount),
        BondLevel.bestFriend,
        reason: '回填值与等级必须自洽，否则下一次通话就把用户降级了',
      );
      expect(fresh.totalCallCount, 0,
          reason: 'acquaintance 的好友回填 0。判据是「键存在与否」而不是'
              '「值是否为 0」，所以这里必须真的是 0 而不是又被当成缺失');
    });

    test('迁移是幂等的：存回再读出，值不变', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final ReachlyStore store = await ReachlyStore.open();
      await store.saveFriends(<Friend>[
        _friend('peer-1', BondLevel.bestFriend, totalCallCount: 62),
      ]);
      // 再读一次（第二次会走「键已存在」的分支），值不该变。
      expect(store.friends.single.totalCallCount, 62);
    });
  });

  group('[源码] 只有 settleCall 能推进计数', () {
    late String providers;

    setUpAll(() {
      providers = _stripComments(_readLib('core/providers/reachly_providers.dart'));
    });

    test('settleCall 通过 BondRules.advance 推进关系（规则只有一份）', () {
      final int idx = providers.indexOf('Future<List<Achievement>> settleCall(');
      expect(idx, isNonNegative, reason: '找不到 settleCall');
      final String body = providers.substring(idx, idx + 4200);
      // 2026-09-22 起，推进逻辑（含 60 秒下限、与判定成败解耦）收进了
      // `BondRules.advance`，成功/失败两条路径共用同一份。
      // 原来这里断言的是内联的 `BondRules.levelForCalls(newCallCount)` +
      // `totalCallCount: newCallCount` —— 那是实现形状，不是不变量。
      expect(body.contains('BondRules.advance('), isTrue,
          reason: '等级与计数只由 BondRules.advance 推进');
      expect(body.contains('BondRules.levelForCalls'), isFalse,
          reason: '外面不许再手写一遍等级计算 —— 那就是第二份规则');
      expect(body.contains('callCountWith'), isFalse,
          reason: '★ settleCall 里不得再出现 callCountWith —— 它是滚动窗口的'
              '函数，就是「等级封顶」的根因');
      // 成就次数取自推进后的结果，避免「等级升了但成就没亮」。
      expect(body.contains('friendCallCount: newCallCount'), isTrue);
    });

    test('★ logFailedCall 也要推进，但必须走同一个下限（接通即挂仍不涨）', () {
      // ⚠️ 这条在 2026-09-22 **被刻意推翻**。原来断言「失败路径不得推进计数」，
      // 理由是「否则接通即挂也能升级」。那个理由本身没错，但它把门槛挂到了
      // **任务判定**上，于是顺带产生一个没人预期的规则：
      // 升到 Close Friend 要 10 次**合格通话**（每次 5～10 分钟）。
      // 实测：一个用户跟同一好友打了 10 通，等级纹丝不动。
      //
      // 现在的防线换到「60 秒」这条与判定无关的下限上，
      // 而且**下限只有一份实现**（BondRules.advance）——
      // 所以这里要断言的不是「不许推进」，而是「不许绕过下限自己推进」。
      final int idx = providers.indexOf('Future<void> logFailedCall(');
      expect(idx, isNonNegative, reason: '找不到 logFailedCall');
      final String body = providers.substring(idx, idx + 2200);
      expect(body.contains('BondRules.advance('), isTrue,
          reason: '★ 够时长的失败通话要计入关系 —— 否则「聊了 2 分钟但任务'
              '要 5 分钟」白打，而等级门槛文档写的是「累计通话次数」');
      expect(body.contains('totalCallCount:'), isFalse,
          reason: '★ 不许在这里自己写计数：绕过 BondRules.advance 就等于'
              '绕过 60 秒下限，「接通即挂也能升级」会立刻回来');
    });

    test('★ 云端同步保留本端计数（刷新一次不能清零进度）', () {
      final int idx = providers.indexOf('final List<Friend> merged');
      expect(idx, isNonNegative);
      final String body = providers.substring(idx, idx + 1600);
      expect(body.contains('totalCallCount: local.totalCallCount'), isTrue,
          reason: '★ friendships 文档里没有这个字段；用云端的（默认 0）'
              '会把用户的等级进度在一次同步刷新后清零');
    });

    test('distinctFriend 不得再看通话历史', () {
      final int idx = providers.indexOf('final bool distinctFriend');
      expect(idx, isNonNegative);
      final String line = providers.substring(idx, idx + 160);
      expect(line.contains('callCountWith'), isFalse,
          reason: '通话历史只留 30 条，打得多的好友会被挤出列表 ⇒ '
              '一个打了半年的人被反复判成「初次通话」，反复发首通奖励');
    });

    test('详情页的进度用累计计数（进度条不得说谎）', () {
      final String page =
          _stripComments(_readLib('features/friends/friend_detail_page.dart'));
      final int idx = page.indexOf('final int callsWith');
      expect(idx, isNonNegative);
      final String line = page.substring(idx, idx + 120);
      expect(line.contains('totalCallCount'), isTrue,
          reason: '显示「还差 N 次升级」必须基于累计完成次数');
      expect(page.contains('BondRules.callsToNextTier'), isTrue,
          reason: '门槛只应有一份定义 —— 页面自己写一遍就会出现'
              '「显示还差 49 次，打完却不升级」');
    });
  });
}

Friend _friend(String id, BondLevel level, {required int totalCallCount}) =>
    Friend(
      id: id,
      name: id,
      bondLevel: level,
      bondScore: totalCallCount * 2,
      status: PresenceStatus.available,
      totalCallCount: totalCallCount,
    );

/// 去掉整行注释 —— 「不得出现 X」这类断言必须用剥过的源码，
/// 否则会命中注释里「原来用了 X，已改掉」那句解释。（本项目踩过六次。）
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

String _readLib(String rel) => _readFile('lib/$rel');

String _readAsset(String rel) => _readFile('assets/config/$rel');

String _readFile(String rel) {
  final List<String> candidates = <String>[
    rel,
    '../$rel',
    '../../$rel',
  ];
  for (final String path in candidates) {
    final File f = File(path);
    if (f.existsSync()) return f.readAsStringSync();
  }
  throw StateError('读不到文件：$rel');
}
