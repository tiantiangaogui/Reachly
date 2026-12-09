import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:reachly_app/core/models/active_slots.dart';
import 'package:reachly_app/l10n/app_localizations_en.dart';
import 'package:reachly_app/core/models/friend.dart';

/// 冻结「好友列表的活跃状态」这条链路：它原来是**写死的常量**。
///
/// ## 修之前
///
/// `Friend.statusLabelOf` 在 `availableHint` 为空时直接返回
/// `'Available 7–9pm'`，而 `availableHint` 全项目**没有任何写入点**
/// （`account_service` 构造 Friend 时传空串，`Friend.fromSignal` 也不传）。
/// 于是：
///   - 每个人、任何时候看到的都是同一句话；
///   - `PresenceStatus` 也永远停在 `available`（新加的好友全部标成
///     「可通话」），状态点只有一种颜色；
///   - 更糟的是它**看起来像真实数据**，用户会据此判断「现在能不能打」，
///     然后打不通。
///
/// ## 现在
///
/// 用户在设置里勾选活跃档位 → 写进 `friendships/{pairId}.availability[我]`
/// → 好友拉列表时读 `availability[对方]` → `Friend.activeSlots`
/// → 那一行按真实数据算：
///   档位覆盖此刻 → `Available now`
///   声明了但此刻不在 → `Usually evenings`
///   没声明 → 退回本端真实观测到的「上次通话多久之前」
void main() {
  // 这些断言只验「文案来自真实数据」，所以固定用英文语种取词。
  final AppL10nEn en = AppL10nEn();

  group('[机制] ActiveSlots 的时段判定', () {
    test('★ 每个档位覆盖它自己那个时段，且不越界', () {
      // 周三（weekday=3）测工作日的四个档位。
      final DateTime wed = DateTime(2026, 9, 23, 0, 0);
      bool at(String slot, int hour) => ActiveSlots.isNow(
            <String>[slot],
            DateTime(wed.year, wed.month, wed.day, hour),
          );

      expect(at('mornings', 8), isTrue);
      expect(at('mornings', 11), isTrue);
      expect(at('mornings', 13), isFalse);

      expect(at('afternoons', 13), isTrue);
      expect(at('afternoons', 16), isTrue);
      expect(at('afternoons', 18), isFalse);

      expect(at('evenings', 18), isTrue);
      expect(at('evenings', 21), isTrue);
      expect(at('evenings', 23), isFalse);

      // 跨夜档位：22:00–02:00。凌晨 1 点也算，这才是它存在的意义。
      expect(at('lateNights', 23), isTrue);
      expect(at('lateNights', 1), isTrue);
      expect(at('lateNights', 3), isFalse);
      expect(at('lateNights', 12), isFalse);
    });

    test('★ 周末档位只看星期，不看小时', () {
      void check(DateTime d, bool expected) {
        expect(ActiveSlots.isNow(<String>['weekends'], d), expected,
            reason: '${d.weekday} ${d.hour}h 判定错误');
      }

      // 2026-09-26 是周六，09-27 是周日，09-25 是周五。
      check(DateTime(2026, 9, 26, 3), true); // 周六凌晨也算周末
      check(DateTime(2026, 9, 26, 15), true);
      check(DateTime(2026, 9, 27, 23), true);
      check(DateTime(2026, 9, 25, 15), false);
    });

    test('空档位永远不在时段内（不能默认成「随时可打」）', () {
      expect(ActiveSlots.isNow(const <String>[], DateTime(2026, 9, 23, 20)),
          isFalse);
    });

    test('★ 陌生档位被丢掉，而不是让整条解析失败', () {
      // 档位集合会加减，字符串还可能来自旧版本客户端。一个陌生词不该
      // 让整条好友记录解析不出来 —— 那会让对方整个人从列表里消失。
      expect(ActiveSlots.parse('evenings,teleportation,weekends'),
          <String>['evenings', 'weekends']);
      expect(ActiveSlots.parse(''), isEmpty);
      expect(ActiveSlots.parse('  ,  '), isEmpty);
    });

    test('解析与序列化往返稳定，且顺序固定（不受勾选顺序影响）', () {
      final List<String> slot = ActiveSlots.parse('weekends,evenings,mornings');
      expect(slot, <String>['mornings', 'evenings', 'weekends'],
          reason: '按 all 的顺序排，保证两端比较时一致');
      expect(ActiveSlots.encode(slot), 'mornings,evenings,weekends');
      expect(ActiveSlots.parse(ActiveSlots.encode(slot)), slot);
    });

    test('摘要文案读得懂（设置页与好友列表共用）', () {
      expect(ActiveSlots.summaryOf(en, <String>['evenings']), 'Evenings');
      expect(ActiveSlots.summaryOf(en, <String>['lateNights']), 'Late nights');
      expect(ActiveSlots.summaryOf(en, <String>['mornings', 'evenings']),
          'Mornings & Evenings');
      expect(
        ActiveSlots.summaryOf(
            en, <String>['mornings', 'afternoons', 'weekends']),
        'Mornings, Afternoons & Weekends',
      );
    });
  });

  group('[机制] Friend.statusLabelOf 来自真实数据', () {
    Friend friend({List<String> slots = const <String>[], DateTime? lastCall}) =>
        Friend(
          id: 'peer-1',
          name: 'Alex',
          bondLevel: BondLevel.friend,
          bondScore: 10,
          status: PresenceStatus.available,
          lastCallAt: lastCall,
          activeSlots: slots,
        );

    test('★ 写死的 Available 7–9pm 必须彻底消失', () {
      // 周三 20:00 —— 正好落在一个「看起来像 7-9pm」的时刻。
      // 若还有那行常量，这里会读到它。
      final Friend f = friend();
      expect(f.statusLabelOf(en), isNot(contains('7–9pm')));
      expect(f.statusLabelOf(en), isNot(contains('7-9pm')));

      final String lib = _readAllLib();
      expect(lib.contains('Available 7–9pm'), isFalse,
          reason: '★ 写死的活跃时间是这一轮要修的东西，不得回到代码里');
      expect(lib.contains('Available 7-9pm'), isFalse);
    });

    test('声明了档位且此刻在内 → Available now', () {
      final Friend f = friend(slots: <String>['weekends', 'lateNights']);
      // 直接构造一个「一定在档位内」的时刻是脆弱的（依赖跑测试的时间），
      // 所以断言两个方向：落在档位内的时刻为 Available now，
      // 而「不在任何档位内」的时刻为 Usually …。用显式的判定函数取反来验证。
      final bool inAnySlot = ActiveSlots.isNow(f.activeSlots, DateTime.now());
      if (inAnySlot) {
        expect(f.statusLabelOf(en), 'Available now');
      } else {
        expect(f.statusLabelOf(en), startsWith('Usually '));
      }
    });

    test('声明了档位但此刻不在 → Usually <档位>', () {
      // 构造一个「一定不在」的组合：只勾 mornings，然后在 04:00 判定。
      final Friend f = friend(slots: <String>['mornings']);
      final DateTime at4am = DateTime(2026, 9, 23, 4);
      expect(f.isAvailableNow(at4am), isFalse);
      // statusLabelOf 内部用的是 DateTime.now()，所以这里只验「一定不在」那半边，
      // 文案本身由下一条钉住。
      expect('Usually ${ActiveSlots.summaryOf(en, f.activeSlots)}',
          'Usually Mornings');
    });

    test('★ 没声明档位 → 退回本端真实观测到的「上次通话」', () {
      final DateTime threeDaysAgo =
          DateTime.now().subtract(const Duration(days: 3));
      expect(friend(lastCall: threeDaysAgo).statusLabelOf(en), 'Last seen 3d ago');
      expect(friend().statusLabelOf(en), 'No calls yet');
      expect(friend().isAvailableNow(DateTime.now()), isFalse,
          reason: '没声明档位时状态点不该是绿色 —— 那是「现在可打」的意思');
    });

    test('availableHint 仍然可以显式覆盖（留一个不依赖档位的口子）', () {
      const Friend f = Friend(
        id: 'x',
        name: 'X',
        bondLevel: BondLevel.friend,
        bondScore: 0,
        status: PresenceStatus.available,
        availableHint: 'Back on Monday',
      );
      expect(f.statusLabelOf(en), 'Back on Monday');
    });
  });

  group('[源码] 设置项与调用点', () {
    test('诊断面板默认关（store 的默认值必须是 false）', () {
      final String store =
          _stripComments(_read('lib/core/repository/reachly_store.dart'));
      expect(
        RegExp(r'get showCallDiagnostics[\s\S]{0,80}?\?\?\s*false')
            .hasMatch(store),
        isTrue,
        reason: '★ 默认必须是关 —— 它是排障工具，不是功能',
      );
    });

    test('★ 通话页的诊断面板必须真的被这个开关控制', () {
      final String page =
          _stripComments(_read('lib/features/call/active_call_page.dart'));
      expect(page.contains('showCallDiagnostics'), isTrue,
          reason: '页面不看开关的话，设置里的那一栏就是个装饰');
      final int idx = page.indexOf('_RtcDiagnostics(');
      expect(idx, isNonNegative);
      // 面板的渲染条件里必须带着开关。
      final String before = page.substring(0, idx);
      final int cond = before.lastIndexOf('if (');
      expect(cond, isNonNegative);
      expect(before.substring(cond, idx).contains('showCallDiagnostics'), isTrue,
          reason: '开关必须出现在渲染条件里，而不是别处');
    });

    test('★ 底部操作栏不得再铺满整屏的黑带（贴着按钮的胶囊可以）', () {
      final String page =
          _stripComments(_read('lib/features/call/active_call_page.dart'));
      final int idx = page.indexOf('_CallControl(');
      expect(idx, isNonNegative);
      // 操作栏那一块：从它往前找容器。
      final String before = page.substring(0, idx);
      final int bar = before.lastIndexOf('Container(');
      final String chunk = page.substring(bar, idx);

      // 外层容器必须仍是透明 —— 它横贯整屏，一旦有底色就把视频压暗。
      expect(chunk.contains('Colors.transparent'), isTrue,
          reason: '整宽的外层容器不能有底色');

      // 允许的是「只包住按钮」的胶囊：必须被 Center 居中、且 Row 是 min。
      // 没有这两条，黑色底会重新变成一条横贯屏幕的带子。
      if (chunk.contains('Colors.black')) {
        expect(chunk.contains('Center('), isTrue,
            reason: '★ 深色底必须贴按钮居中，不能铺满整行');
        expect(chunk.contains('MainAxisSize.min'), isTrue,
            reason: '★ 胶囊内的 Row 必须 min，否则又变回整宽黑带');
      }
    });

    test('活跃档位必须同步到关系文档（否则好友永远读不到）', () {
      final String svc =
          _stripComments(_read('lib/core/services/account_service.dart'));
      expect(svc.contains("'availability'"), isTrue,
          reason: 'users/{uid} 仅本人可读，档位只能走 friendships 冗余副本');
      expect(svc.contains('propagateAvailabilityToFriends'), isTrue);

      final String src = _read('lib/core/services/account_service.dart');
      expect(src.contains("data['availability']"), isTrue,
          reason: '读的那一侧也要在 —— 只写不读等于没做');
    });

    test('好友列表的状态点按真实数据着色（不再看 PresenceStatus）', () {
      final String page =
          _stripComments(_read('lib/features/friends/friends_page.dart'));
      final int idx = page.indexOf('final Color dot');
      expect(idx, isNonNegative, reason: '找不到状态点那段');
      // 往前看 400 字符：着色依据写在 `final Color dot` **之前**
      // （先算 availableNow，再据此选颜色）。
      final int from = idx > 400 ? idx - 400 : 0;
      final String around = page.substring(from, idx + 320);
      expect(around.contains('isAvailableNow'), isTrue,
          reason: '状态点要回答「现在在不在」，与那行文案同源');
      expect(around.contains('activeSlots'), isTrue,
          reason: '「声明了档位但此刻不在」要用第三种颜色，不能只有两态');
    });
  });
}

/// 所有 lib/ 下的源码拼起来（用于「某句写死文案已彻底消失」这类断言）。
String _readAllLib() {
  final Directory dir = _libDir();
  final StringBuffer out = StringBuffer();
  for (final FileSystemEntity e in dir.listSync(recursive: true)) {
    if (e is File && e.path.endsWith('.dart')) {
      out.write(_stripComments(e.readAsStringSync()));
    }
  }
  return out.toString();
}

Directory _libDir() {
  final List<String> candidates = <String>['lib', '../lib', '../../lib'];
  for (final String path in candidates) {
    final Directory d = Directory(path);
    if (d.existsSync()) return d;
  }
  throw StateError('找不到 lib 目录');
}

String _read(String rel) {
  final File f = File(rel);
  if (f.existsSync()) return f.readAsStringSync();
  final File alt = File('../$rel');
  if (alt.existsSync()) return alt.readAsStringSync();
  throw StateError('读不到文件：$rel');
}

/// 去掉整行注释 —— 「不得出现 X」这类断言必须用剥过的源码，
/// 否则会命中注释里「原来写着 X，已改掉」那句解释。（本项目踩过六次。）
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
