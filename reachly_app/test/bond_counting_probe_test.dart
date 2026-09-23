import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:reachly_app/core/models/friend.dart';

/// 冻结「关系进度怎么算」这条规则。
///
/// ## 修之前（实测踩到的现象）
///
/// 一个用户跟同一好友打了 **10 通**，等级一动不动，好友进不了 Close 列表。
/// 用 Admin SDK 拉真实数据后看到的：
///
///   - 信令文档 10 条（都是 `ended`）—— 用户没数错
///   - 其中 **5 通是对方挂断**的 ⇒ 本端当时**完全不结算** ⇒ 零记录
///   - 另外 5 通本端挂断，留下 4 条记录，时长 **5 / 5 / 7 / 8 秒**
///   - `totalCallCount` 只在**判定通过**时 +1，而判定要求任务时长
///     （5～10 分钟）⇒ 计数 = **0** ⇒ 停在 Acquaintance
///
/// 两个原因叠在一起：
///   A. 关系进度被绑在「任务判定通过」上（升 Close 实际要 10 次 5～10 分钟）；
///   B. 谁挂断决定这次通话算不算（对方挂断时本端什么都不记）。
///
/// 现在的口径：
///   A. **≥ 60 秒**的真实通话就算一次，**与判定成败无关**；
///   B. **两端各自结算自己的那一份**（进度都是本端本地的，不会重复计数）。
void main() {
  Friend friend({int count = 0, BondLevel level = BondLevel.acquaintance}) =>
      Friend(
        id: 'peer-1',
        name: 'tt',
        bondLevel: level,
        bondScore: 0,
        status: PresenceStatus.available,
        totalCallCount: count,
      );

  /// 连打 n 通「每通 sec 秒」的电话，返回最终好友状态。
  Friend callTimes(int n, int sec, {int from = 0}) {
    DateTime now = DateTime(2026, 9, 22, 20);
    List<Friend> list = <Friend>[friend(count: from)];
    for (int i = 0; i < n; i++) {
      list = BondRules.advance(
        friends: list,
        friend: list.first,
        durationSec: sec,
        now: now,
      );
      now = now.add(const Duration(minutes: 5));
    }
    return list.first;
  }

  group('[机制] 一次通话什么时候计入关系进度', () {
    test('★ 门槛是 60 秒：5 秒的误触不涨（实测里那 4 条 5～8 秒的记录）', () {
      expect(callTimes(1, 5).totalCallCount, 0);
      expect(callTimes(1, 8).totalCallCount, 0);
      expect(callTimes(1, 59).totalCallCount, 0);
    });

    test('60 秒整算一次（边界是「含」）', () {
      expect(callTimes(1, BondRules.minCountedCallSec).totalCallCount, 1);
    });

    test('★ 与判定成败解耦：时长不够任务、但真聊了 2 分钟 → 照样记一次', () {
      // 这一条是本轮的核心。`BondRules.advance` 只接收时长，
      // **根本不接收 judgement** —— 所以「通过没通过」在类型上就无法影响它。
      expect(callTimes(1, 120).totalCallCount, 1,
          reason: '★ 打满 5 分钟的任务要求才算一次的话，'
              '升到 Close Friend 要 1 小时以上的通话量');
    });

    test('只动目标好友，其他人不受影响', () {
      final List<Friend> before = <Friend>[
        friend(count: 3),
        const Friend(
          id: 'peer-2',
          name: 'someone else',
          bondLevel: BondLevel.bestFriend,
          bondScore: 99,
          status: PresenceStatus.available,
          totalCallCount: 60,
        ),
      ];
      final List<Friend> after = BondRules.advance(
        friends: before,
        friend: before.first,
        durationSec: 300,
        now: DateTime(2026, 9, 22),
      );
      expect(after.first.totalCallCount, 4);
      expect(after.last.totalCallCount, 60, reason: '别人的次数不能被牵连');
      expect(after.last.bondLevel, BondLevel.bestFriend);
    });
  });

  group('[机制] 等级门槛', () {
    test('★★ 用户的场景：连打 10 通 60 秒 → 进 Close Friend', () {
      // 这是「tt 为什么没进 Close 列表」的正面断言。
      // 注意用的是 60 秒 —— 不是任务要求的 5～10 分钟。
      final Friend f = callTimes(10, BondRules.minCountedCallSec);
      expect(f.totalCallCount, 10);
      expect(f.bondLevel, BondLevel.closeFriend,
          reason: '★ 打满 10 次真实通话就该进 Close —— '
              '这正是用户报的那条');
    });

    test('五档门槛逐档可达（3 / 10 / 50 / 100）', () {
      expect(callTimes(2, 300).bondLevel, BondLevel.acquaintance);
      expect(callTimes(3, 300).bondLevel, BondLevel.friend);
      expect(callTimes(10, 300).bondLevel, BondLevel.closeFriend);
      expect(callTimes(50, 300).bondLevel, BondLevel.bestFriend);
      expect(callTimes(100, 300).bondLevel, BondLevel.soulBond);
    });

    test('门槛与成就同一组数（等级升了成就必须亮）', () {
      // 两处各写一遍数字，迟早漂移成「等级升了但成就没亮」。
      expect(BondRules.levelForCalls(BondRules.closeFriendCalls),
          BondLevel.closeFriend);
      expect(BondRules.minCallsFor(BondLevel.closeFriend),
          BondRules.closeFriendCalls);
    });

    test('不满足门槛时原样返回（连列表实例都不重建）', () {
      final List<Friend> before = <Friend>[friend(count: 2)];
      final List<Friend> after = BondRules.advance(
        friends: before,
        friend: before.first,
        durationSec: 30,
        now: DateTime(2026, 9, 22),
      );
      expect(identical(before, after), isTrue);
    });
  });

  group('[源码] 两条路径必须共用同一份规则', () {
    test('★ 失败路径也要推进关系（这是「打了很多次等级不涨」的修法）', () {
      final String src = _stripComments(
          _read('lib/core/providers/reachly_providers.dart'));
      final int idx = src.indexOf('Future<void> logFailedCall(');
      expect(idx, isNonNegative);
      final String body = src.substring(idx, idx + 2600);
      expect(body.contains('BondRules.advance'), isTrue,
          reason: '★ 失败路径不推进的话，够时长但没满足任务时长的通话'
              '仍然一分不涨 —— 用户那 4 条 5～8 秒的记录之外，'
              '「聊了 2 分钟但任务要 5 分钟」也白打');
    });

    test('成功路径同样走 BondRules.advance（规则只有一份）', () {
      final String src = _stripComments(
          _read('lib/core/providers/reachly_providers.dart'));
      final int idx = src.indexOf('Future<List<Achievement>> settleCall(');
      expect(idx, isNonNegative);
      final String body = src.substring(idx, idx + 4200);
      expect(body.contains('BondRules.advance'), isTrue);
      // 不许在别处再手写一遍等级计算 —— 那就是第二份规则。
      expect(body.contains('BondRules.levelForCalls'), isFalse,
          reason: '等级只由 BondRules.advance 内部算，外面不该再算一次');
    });

    test('★ 对端挂断时本端必须结算（否则那 5 通永远丢失）', () {
      final String body = _bodyOf(
          _read('lib/features/call/active_call_page.dart'),
          'void _finishFromPeer(');
      expect(body, isNotEmpty, reason: '找不到 _finishFromPeer');
      expect(body.contains('_settleCall('), isTrue,
          reason: '★ 实测：10 通里有 5 通是对方挂断的，'
              '当时本端完全不结算 ⇒ 零记录、零进度');
      expect(body.contains('beginSettling'), isTrue,
          reason: '要先显示「结算中」，否则摘要页会闪一下'
              '「没有可回顾的通话」');
    });

    test('没接通的通话不结算（declined / cancelled / timeout 不留记录）', () {
      final String body = _bodyOf(
          _read('lib/features/call/active_call_page.dart'),
          'void _finishFromPeer(');
      expect(body, isNotEmpty, reason: '找不到 _finishFromPeer');
      expect(body.contains('CallSignalStatus.ended'), isTrue,
          reason: '只有 ended 才算「真的通过话」');
    });
  });
}

/// 取某个成员方法/函数的方法体（含花括号）。
///
/// ## 为什么不能沿用「找下一个 `\n  ///`」那种定界
///
/// 那套写法要先 `_stripComments`，而**剥注释会把整行 `///` 抹成空行** ——
/// 之后在剥完的文本里找 `'\n  ///'` 必然返回 -1，"方法体"就退化成整个文件。
/// 于是 `body.contains('_settleCall(')` 这类断言变成**恒真**：
/// 真把 `_settleCall` 从 `_finishFromPeer` 里删掉，测试也不会红。
/// （这条假绿实测确认过，见 `代码全面审查报告.md` T-4。）
///
/// 现在的做法：先剥注释（顺带排掉注释里的花括号干扰），再用花括号配平取体。
String _bodyOf(String source, String signature) {
  final String src = _stripComments(source);
  final int start = src.indexOf(signature);
  if (start < 0) return '';
  final int open = src.indexOf('{', start);
  if (open < 0) return '';
  int depth = 0;
  for (int i = open; i < src.length; i++) {
    if (src[i] == '{') {
      depth++;
    } else if (src[i] == '}') {
      depth--;
      if (depth == 0) return src.substring(open, i + 1);
    }
  }
  return src.substring(open);
}

String _read(String rel) {
  for (final String path in <String>[rel, '../$rel', '../../$rel']) {
    final File f = File(path);
    if (f.existsSync()) return f.readAsStringSync();
  }
  throw StateError('读不到文件：$rel');
}

/// 去掉整行注释 —— 「不得出现 X」类断言必须用剥过的源码。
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
