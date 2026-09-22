import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 冻结「对端挂断、本端不退」的**真根因**：`ref.listen` 的订阅在**下一次
/// build 开始时就被 Riverpod 关掉**，所以「只在第一次 build 注册」的守卫
/// 等于「第二个 build 之后彻底没有订阅」。
///
/// ## 真根因（riverpod 2.6.1 源码级证据）
///
/// `flutter_riverpod/lib/src/consumer.dart` 的 `ConsumerStatefulElement.build`：
///
/// ```dart
/// Widget build() {
///   try {
///     _oldDependencies = _dependencies;
///     for (var i = 0; i < _listeners.length; i++) {
///       _listeners[i].close();     // ← 关掉上一次 build 注册的全部监听
///     }
///     _listeners.clear();          // ← 清空
///     _dependencies = {};
///     return super.build();        // ← 本次 build 里重新注册的才算数
///   } ...
/// }
/// ```
///
/// **`ref.listen` 写在 build 里是「每次 build 都要重新注册」的语义，
/// 而不是「注册一次就一直有效」。**
///
/// ## 这为什么正好打中通话中页
///
/// `active_call_page` 每秒 `setState` 一次（通话计时器）。所以：
///   第 1 次 build → 注册订阅 ✅
///   1 秒后计时器 setState → 第 2 次 build → Riverpod 关掉订阅 →
///   而 `_watchedCallId` 守卫让注册入口**直接 return** → 不再注册
///   ⇒ **通话开始 1 秒后，本端就再没有任何信令订阅了。**
///
/// 对端挂断 → 终态确实写进文档（服务端实测 63 份文档、endedBy 全有值）
/// → 但本端没人在听 → 页面永远停在通话中。
///
/// ## 为什么只有「通话中页」坏了
///
/// `caller_waiting_page` 与 `call_overlay` 都没有「已注册过就不再注册」
/// 的记忆字段，它们的 `ref.listen` 每次 build 都重新注册 → 一直有效。
/// **`active_call_page` 是全项目唯一有那个守卫的地方，也是唯一不同步的地方。**
///
/// ## 本文件的两段分工
///
/// 1. **运行时证明**：把「有守卫」与「无守卫」两种写法各mount 一次，
///    在 rebuild 前后各推一次值，断言前者收不到、后者收得到。
///    —— 这一条不读源码，它直接证明机制。
/// 2. **源码断言**：`active_call_page.dart` 不许再出现那个守卫。
///    —— 万一将来又有人「为了防重复订阅」把它加回来，这里会红。
void main() {
  group('[机制] build 里注册的 ref.listen 会被下一次 build 关掉', () {
    testWidgets('★ 有「已注册过」守卫 → rebuild 之后收不到任何更新（这就是线上现象）',
        (WidgetTester tester) async {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);

      final GlobalKey<_GuardedProbeState> key = GlobalKey<_GuardedProbeState>();
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: _GuardedProbe(key: key)),
      ));

      container.read(_tick.notifier).state = 1;
      await tester.pump();
      expect(key.currentState!.seen, <int>[1],
          reason: '第一个 build 注册的订阅必须生效');

      // 模拟通话计时器触发的重建（实际代码里每秒一次）。
      await tester.tap(find.byType(TextButton));
      await tester.pump();

      container.read(_tick.notifier).state = 2;
      await tester.pump();
      expect(
        key.currentState!.seen,
        <int>[1],
        reason: '★ rebuild 之后守卫挡住了重新注册，而 Riverpod 已经把旧订阅关掉 —— '
            '于是这里只会是 [1]。生产环境的表现就是「对端挂断、本端停在通话页」',
      );
    });

    testWidgets('★ 无守卫（每次 build 重新注册）→ rebuild 之后照旧收得到',
        (WidgetTester tester) async {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);

      final GlobalKey<_UnguardedProbeState> key =
          GlobalKey<_UnguardedProbeState>();
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: _UnguardedProbe(key: key)),
      ));

      container.read(_tick.notifier).state = 1;
      await tester.pump();
      expect(key.currentState!.seen, <int>[1]);

      await tester.tap(find.byType(TextButton));
      await tester.pump();

      container.read(_tick.notifier).state = 2;
      await tester.pump();
      expect(key.currentState!.seen, <int>[1, 2],
          reason: '这才是正确的写法 —— 订阅跨 rebuild 存活');
    });
  });

  group('[源码] active_call_page 不许再出现「已注册过」的守卫', () {
    late String page;

    setUpAll(() {
      page = _readPage();
    });

    test('★ 注册入口不得记住「已订阅的 callId」', () {
      _expectAbsent(
        page,
        '_watchedCallId',
        '这是把 bug 装回去的唯一途径：一旦记住「这个 callId 已注册」并据此 '
            '提前 return，第 2 次 build 之后订阅就没了。'
            'Riverpod 的 ref.listen 是「每次 build 重新注册」语义，'
            '重复注册是**正确**的，不是需要防的浪费',
      );
    });

    test('★ 注册入口不得有基于 callId 相等的提前返回', () {
      final String code = stripComments(page);
      final int idx = code.indexOf('void _ensureCallDocListener(');
      expect(idx, isNonNegative, reason: '注册入口必须收敛在一个方法里');
      final String body = code.substring(idx, idx + 900);
      expect(
        RegExp(r'callId\s*==\s*\w+[^\n]*\)\s*return').hasMatch(body),
        isFalse,
        reason: '★ 形如 `if (callId == _someField) return;` 的守卫会让订阅在'
            '第二次 build 起永久失效',
      );
    });

    test('build 里无条件调用注册入口（只在 callId 为空时才不调）', () {
      final String code = stripComments(page);
      final int call = code.indexOf('_ensureCallDocListener(',
          code.indexOf('Widget build(BuildContext context)'));
      expect(call, isNonNegative, reason: 'build 必须调用注册入口');
      final String around = code.substring(call - 260, call + 120);
      // 允许 `if (watchId.isNotEmpty)`（空 callId 没法订阅），
      // 但不允许任何「已注册过」的记忆判断。
      expect(around.contains('_watched'), isFalse,
          reason: '调用处不得引入任何订阅记忆');
    });

    test('★ 反证：这个文件的 build 确实会反复重建（否则本组断言没有意义）', () {
      expect(page.contains('Timer.periodic'), isTrue,
          reason: '通话计时器每秒 setState 一次 —— 正是它让「只注册一次」'
              '在 1 秒内失效。若哪天计时器改成不触发 rebuild，'
              '这个 bug 的表象会变化，需要重新评估本组断言的现实意义');
      expect(page.contains('_ticker'), isTrue);
    });
  });

  group('[源码] 第二条退出触发（引擎 onUserOffline → 读文档确认）', () {
    late String code;

    setUpAll(() {
      code = stripComments(_readPage());
    });

    test('挂在每秒心跳上（复用现有调度，不另起 Timer）', () {
      final int ticker = code.indexOf('_ticker = Timer.periodic');
      expect(ticker, isNonNegative);
      final String body = code.substring(ticker, ticker + 600);
      expect(body.contains('_probePeerLeftIfNeeded()'), isTrue,
          reason: '兜底必须被真正调用 —— 只定义不调用是典型的「写了但没接上」');
    });

    test('★ 必须「见过对端」才认「对端离开」，否则会把「还没入会」判成「已离开」', () {
      expect(code.contains('_peerSeenInChannel'), isTrue,
          reason: '对端 uid 为空有两种含义：从没来过（对方还在入会）与来过又走了。'
              '不区分就会在通话刚开始时误判');
    });

    test('★ 确认读到的必须是「终态 且 不是本端写的」才收尾', () {
      final int idx = code.indexOf('Future<void> _confirmPeerLeft()');
      expect(idx, isNonNegative);
      final String body = code.substring(idx, idx + 700);
      expect(body.contains('s.status.isTerminal && s.endedBy != selfId'), isTrue,
          reason: '弱网抖动也会让引擎报 onUserOffline。不拿文档里的终态做判据，'
              '就会把一次瞬时断流升级成「通话结束」—— 那比不退出更糟');
    });

    test('确认次数有上界（不得无界重试）', () {
      expect(code.contains('_peerLeftProbes = 6'), isTrue,
          reason: '确认窗口必须有界；无界重试会让一次抖动变成永久后台读文档');
    });
  });
}

final StateProvider<int> _tick = StateProvider<int>((Ref ref) => 0);

/// 复刻线上写法：build 里经带守卫的入口注册。
class _GuardedProbe extends ConsumerStatefulWidget {
  const _GuardedProbe({super.key});

  @override
  ConsumerState<_GuardedProbe> createState() => _GuardedProbeState();
}

class _GuardedProbeState extends ConsumerState<_GuardedProbe> {
  final List<int> seen = <int>[];
  String _watched = '';
  int _builds = 0;

  void _ensure(String key) {
    if (key == _watched) return;
    _watched = key;
    ref.listen<int>(_tick, (_, int next) => seen.add(next));
  }

  @override
  Widget build(BuildContext context) {
    _ensure('call-1');
    _builds++;
    return TextButton(
      onPressed: () => setState(() {}),
      child: Text('rebuild $_builds'),
    );
  }
}

/// 修好之后应该长的样子：每次 build 都重新注册。
class _UnguardedProbe extends ConsumerStatefulWidget {
  const _UnguardedProbe({super.key});

  @override
  ConsumerState<_UnguardedProbe> createState() => _UnguardedProbeState();
}

class _UnguardedProbeState extends ConsumerState<_UnguardedProbe> {
  final List<int> seen = <int>[];
  int _builds = 0;

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(_tick, (_, int next) => seen.add(next));
    _builds++;
    return TextButton(
      onPressed: () => setState(() {}),
      child: Text('rebuild $_builds'),
    );
  }
}

/// 去掉整行注释，用于「不得出现 X」这类断言。
///
/// 本仓库习惯在注释里写「原来有 `_watchedCallId`，已删除，因为……」——
/// 不剥注释的话，断言会命中那句解释本身，得出与事实相反的结论。
/// （这个坑在本项目已经踩过五次。）
String stripComments(String src) {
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

String _readPage() {
  final List<String> candidates = <String>[
    'lib/features/call/active_call_page.dart',
    '../lib/features/call/active_call_page.dart',
  ];
  for (final String path in candidates) {
    final File f = File(path);
    if (f.existsSync()) return f.readAsStringSync();
  }
  throw StateError('找不到 active_call_page.dart');
}

void _expectAbsent(String src, String needle, String reason) {
  expect(stripComments(src).contains(needle), isFalse, reason: reason);
}
