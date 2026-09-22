import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 冻结「A 挂断、B 不退出」的根因，防止它再回来。
///
/// ## 病根
///
/// `active_call_page` 曾把 `ref.listen` 注册在
/// `initState → addPostFrameCallback` 里。这看起来是「等首帧之后再订阅」
/// 的合理做法，但 Riverpod 明确**只允许在 build 期间**调用 `ref.listen`：
///
/// ```
/// ref.listen can only be used within the build method of a ConsumerWidget
/// Failed assertion: 'debugDoingBuild'
/// ```
///
/// 断言在 postFrame 回调里抛出 → 页面已经画完 → 异常只落进 console，
/// **订阅从来没建立过**。于是对端写的终态本端永远收不到：
///   - 表现一：`peer: not reported`（对端 uid 同步不过来）
///   - 表现二：A 挂断后 B 停在通话页（本文件锁的就是这个）
///
/// ## 为什么只有「通话中页」坏了
///
/// 同一份 `ref.listen` 在 `caller_waiting_page` 里写在 `build` 中，
/// 所以主叫等待页是好的。**能收到推送与否，取决于注册时机，
/// 而不取决于 provider 本身** —— 这是本组测试要固化下来的认知。
/// 把源码里的**注释**去掉，只留下真正会编译的代码。
///
/// ## 为什么必须做
///
/// 本文件的断言是「源码里不许在某处出现 `ref.listen` 调用」，
/// 而解释这条规则的注释里**必然会写到 `ref.listen` 这个词**。
/// 不剥注释的话，断言会命中自己的说明文字 —— 测试会因为没有 bug 而失败，
/// 这比漏测更糟：它会把后来的人引向「删掉注释让测试变绿」。
///
/// ## 为什么最后选了「逐行」而不是「逐字符状态机」
///
/// 逐字符状态机（维护 inString/inLine/inBlock 三态）看着更严谨，
/// 在这个仓库里却是**错的**，而且错得很隐蔽：
///
/// 本项目的注释大量使用 Markdown 行内代码，实测 `active_call_page.dart`
/// 里有 **198 个反引号**。行内代码是靠反引号成对出现的，**奇数个**的行
/// 会让任何「按引号配对」的实现把后续若干行都当成字符串 ——
/// 于是那些行的注释剥不掉，代码反而被吞掉。第一版就是这样，
/// 剥完之后 offset 614 处还留着一个「注释里的 ref.listen」，
/// 报出「initState 到 build 之间有订阅」，看着像真 bug，其实全是假的。
///
/// Dart 的注释不吃 `/* */`（本仓库也基本不用块注释），行注释 `//` 的判定
/// 只要「`//` 之前全是空白」就够准确 —— 因为字符串里的 `//`（如 `https://`）
/// 前面一定不是空白。**简化到没有状态，就没有状态机的 bug。**
String stripComments(String src) {
  final StringBuffer out = StringBuffer();
  for (final String line in src.split('\n')) {
    final int slash = line.indexOf('//');
    // `slash >= 0` 且其左侧全是空白 → 整行是注释，丢掉。
    // 否则保留原行（字符串里的 `//` 不受影响）。
    final bool wholeLineComment =
        slash >= 0 && line.substring(0, slash).trim().isEmpty;
    out.writeln(wholeLineComment ? '' : line);
  }
  final String joined = out.toString();
  // `writeln` 会多出一个末尾换行，去掉以保持与原文等长语义。
  return joined.endsWith('\n')
      ? joined.substring(0, joined.length - 1)
      : joined;
}

/// 所有**真实调用**（非注释）的 `ref.listen<` 位置。
///
/// ## ⚠️ 返回的偏移是**剥注释后字符串**上的，不能和原串索引混用
///
/// `stripComments` 是**删字符**的（注释整段消失），所以剥后的偏移比原串小。
/// 第一版就是拿剥后的偏移去和 `pageSource.indexOf('Widget build...')`
/// （原串偏移）比大小 —— 于是「173 行有个 build 之外的 ref.listen」这种
/// 假警报出现了两次，每次看着都像真 bug。
///
/// 一个**真实调用**（非注释）的 `ref.listen<` 位置。
///
/// ## 为什么用行号而不是字符偏移
///
/// 第一版比的是字符偏移，结果反复出现假警报：`stripComments` 删掉注释后，
/// 剥后串的偏移比原串小，两套偏移一混用就会得出「173 行有个 build 之外的
/// ref.listen」——而 173 行明明就在 build（528 行）之后。
///
/// 行号是**两套串共有**的不变量（剥注释逐行进行，行号一一对应），
/// 拿它比较既直观又不会串味。
class ListenSite {
  const ListenSite(this.line, this.text);

  /// 原始源码里的 1 基行号。
  final int line;

  /// 该行的去空白内容，断言失败时报出来便于定位。
  final String text;
}

/// 所有**真实调用**（非注释）的 `ref.listen<` 所在行。
List<ListenSite> listenCallSites(String rawSource) {
  final List<ListenSite> sites = <ListenSite>[];
  final List<String> lines = stripComments(rawSource).split('\n');
  for (int i = 0; i < lines.length; i++) {
    if (lines[i].contains('ref.listen<')) {
      sites.add(ListenSite(i + 1, lines[i].trim()));
    }
  }
  return sites;
}

/// 订阅注册入口 `_ensureCallDocListener(...)` 的**调用点**行号。
///
/// ## ★ 为什么不能拿「`ref.listen<` 那行」当判据
///
/// 这一条差点让整组测试废掉：`ref.listen<` 物理上写在
/// `_ensureCallDocListener` 的**方法体**里，而方法定义在类顶部（第 170 行），
/// `build` 在第 528 行。若直接断言「`ref.listen<` 必须在 build 之后」，
/// 就会得出「173 行有 bug」的结论 —— 但那里根本没有 bug：
///
/// **Riverpod 校验的是「调用 `ref.listen` 的那一刻是否处于 build 阶段」，
/// 是运行期调用栈上的事情，与 `ref.listen` 这个 token 写在文件第几行无关。**
/// 只要 `build` 里调到 `_ensureCallDocListener`，那一刻就在 build 阶段，
/// 断言不会触发；反过来，若谁在 `initState` 里调它，就会炸。
///
/// 所以本组测试锁的正确对象是：**谁在什么时候调用这个注册入口**。
/// `ref.listen` 的实现留在这里，注册时机靠构建期调用点保证 —— 两者分工明确。
List<ListenSite> listenerCallSites(String rawSource) {
  final List<ListenSite> sites = <ListenSite>[];
  final List<String> lines = stripComments(rawSource).split('\n');
  for (int i = 0; i < lines.length; i++) {
    final String line = lines[i];
    if (!line.contains('_ensureCallDocListener(')) continue;
    // 定义行形如 `void _ensureCallDocListener(` —— 不是调用点。
    if (RegExp(r'^\s*(void|Future|Widget|bool|int|String|dynamic)\b')
        .hasMatch(line)) {
      continue;
    }
    sites.add(ListenSite(i + 1, line.trim()));
  }
  return sites;
}

/// `State` 那个 `Widget build(...)` 的行号（1 基）。
///
/// 页面里还有子组件的 build，所以匹配 `class` 缩进两格的那个 ——
/// 它是 `_ActiveCallPageState` 的 build。
int buildAnchorLine(String rawSource) {
  final List<String> lines = stripComments(rawSource).split('\n');
  for (int i = 0; i < lines.length; i++) {
    if (lines[i].startsWith('  Widget build(BuildContext context)')) {
      return i + 1;
    }
  }
  return -1;
}

/// 某一行的**缩进宽度**（空格数）。
int _indentOf(String line) => line.length - line.trimLeft().length;

/// 某个 `State` 成员方法体的结束行号（1 基，含右花括号那一行）。
///
/// 做法：从方法签名行往下找**同一缩进**的 `}`。对
/// `_ActiveCallPageState` 来说成员都是两空格缩进，够用，
/// 不需要完整的括号配对。
int _methodEndLine(List<String> lines, int signatureLine) {
  final int sigIndent = _indentOf(lines[signatureLine - 1]);
  for (int i = signatureLine; i < lines.length; i++) {
    if (lines[i].trim() == '}' && _indentOf(lines[i]) == sigIndent) {
      return i + 1;
    }
  }
  return lines.length;
}

/// `State` 的 `build` 方法区间（1 基，闭区间）。
///
/// 需要它是因为「注册入口必须在 build 里」这条断言要判**落在哪一段代码**里，
/// 而不是「在 build 那一行之后」—— 后者会把类里排在前面的其它方法也算进去，
/// 正好是上一版误报的原因。
({int start, int end}) buildRange(String rawSource) {
  final List<String> lines = stripComments(rawSource).split('\n');
  final int start = buildAnchorLine(rawSource);
  if (start < 0) return (start: -1, end: -1);
  return (start: start, end: _methodEndLine(lines, start));
}

void main() {
  late String pageSource;

  setUpAll(() {
    // 从 test/ 出发上溯找仓库根，不硬编码相对层数。
    Directory dir = Directory.current;
    File? target;
    for (int i = 0; i < 5; i++) {
      final File candidate =
          File('${dir.path}/lib/features/call/active_call_page.dart');
      if (candidate.existsSync()) {
        target = candidate;
        break;
      }
      dir = dir.parent;
    }
    expect(target, isNotNull,
        reason: '找不到 active_call_page.dart，测试的工作目录假设已失效');
    pageSource = target!.readAsStringSync();
  });

  group('[探针] 剥注释工具自身先自证可用', () {
    test('注释里的 ref.listen 不算数，代码里的算', () {
      // 这条防的是「测试因为自己的说明文字而失败」。
      expect(listenCallSites('// ref.listen< 这样写不行').length, 0);
      expect(listenCallSites('/// ref.listen< 必须在 build 里').length, 0);
      expect(listenCallSites('  ref.listen<int>(p, (_, __) {});').length, 1);
    });

    test('字符串里的 // 不被当注释，行内反引号不吞掉后续代码', () {
      // 反例一：字符串里的 `//`（`https://`）不能被当成注释开头。
      expect(
        listenCallSites("final u = 'https://a'; ref.listen<int>(p, (_, __) {});").length,
        1,
      );
      // 反例二：★ 这是把逐字符状态机坑掉的元凶 ——
      // 奇数个反引号的行内代码，会让「按引号配对」的实现把后续行当字符串。
      expect(
        listenCallSites(
          '/// 看 `ref.listen` 与 `build` 的搭配\n  ref.listen<int>(p, (_, __) {});',
        ).length,
        1,
        reason: '反引号是 Markdown 行内代码，不是字符串引号',
      );
      // 反例三：夹在非空白之后的 `//` 不当注释。
      expect(
        listenCallSites('  final x = 1; // ref.listen 只是注释尾\n').length,
        0,
      );
    });

    test('★ 报出的行号是**原始源码**行号，不受剥注释影响', () {
      // 前面垫 5 行注释；真实调用应在第 6 行。
      final String src = '// a\n// b\n// c\n// d\n// e\nref.listen<int>(p, (_, __) {});';
      final List<ListenSite> sites = listenCallSites(src);
      expect(sites.length, 1);
      expect(sites.single.line, 6,
          reason: '行号与源码一一对应，剥注释不会让它偏移');
    });
  });

  group('[探针] 订阅注册必须发生在 build 期间', () {
    test('★ 注册入口被调用，且每一次调用都落在 build 方法体之内', () {
      // ⚠️ 断言的是**调用点**，不是 `ref.listen<` 那行 —— 详见
      // [listenerCallSites] 的注释：后者写在类顶部的方法体里，
      // 拿它当判据会得出「173 行有 bug」的假结论（实测踩过）。
      final ({int start, int end}) range = buildRange(pageSource);
      expect(range.start, greaterThan(0),
          reason: '找不到 State 的 build 方法（两空格缩进）');
      expect(range.end, greaterThan(range.start));

      final List<ListenSite> calls = listenerCallSites(pageSource);
      expect(calls, isNotEmpty,
          reason: 'build 必须调用注册入口，否则对端挂断收不到');

      final List<ListenSite> outside = calls
          .where((ListenSite s) => s.line < range.start || s.line > range.end)
          .toList(growable: false);

      expect(
        outside.map((ListenSite s) => 'L${s.line}: ${s.text}').toList(),
        isEmpty,
        reason: '★ 有注册调用落在 build（第 ${range.start}~${range.end} 行）之外 —— '
            'Riverpod 会抛 `debugDoingBuild` 断言，异常只落进 console，'
            '订阅静默失败。「对端挂断本端不退出」就是这个原因',
      );
    });

    test('★ 注册入口在 initState / postFrame 回调区内不得被调用', () {
      final List<String> code = stripComments(pageSource).split('\n');
      int initStateLine = -1;
      for (int i = 0; i < code.length; i++) {
        if (code[i].contains('void initState()')) {
          initStateLine = i + 1;
          break;
        }
      }
      final ({int start, int end}) range = buildRange(pageSource);
      expect(initStateLine, greaterThan(0));
      expect(range.start, greaterThan(initStateLine),
          reason: 'build 应当排在 initState 之后，否则本断言的区间无意义');

      // [initState, build) 正是「注册不上」的那一段。
      final List<ListenSite> bad = listenerCallSites(pageSource)
          .where((ListenSite s) =>
              s.line >= initStateLine && s.line < range.start)
          .toList(growable: false);

      expect(
        bad.map((ListenSite s) => 'L${s.line}: ${s.text}').toList(),
        isEmpty,
        reason: '★ initState 到 build（第 $initStateLine~${range.start - 1} 行）'
            '之间调用了注册入口。那一刻不在 build 阶段，Riverpod 会抛 '
            '`debugDoingBuild`，且异常只落进 console —— 订阅从未建立',
      );
    });

    test('postFrame 回调只做「取数据」，不碰注册入口', () {
      // 允许 postFrameCallback 存在（首帧后再 join 是对的），
      // 但不允许它内部调用注册入口 —— 那正好是最初的 bug 形态。
      final List<String> code = stripComments(pageSource).split('\n');
      int cbLine = -1;
      for (int i = 0; i < code.length; i++) {
        if (code[i].contains('addPostFrameCallback')) {
          cbLine = i + 1;
          break;
        }
      }
      expect(cbLine, greaterThan(0), reason: '首帧后 join 是刻意保留的设计');

      final ({int start, int end}) range = buildRange(pageSource);
      expect(range.start, greaterThan(cbLine),
          reason: 'postFrameCallback 应当排在 build 之前');

      final List<ListenSite> bad = listenerCallSites(pageSource)
          .where((ListenSite s) => s.line >= cbLine && s.line < range.start)
          .toList(growable: false);

      expect(
        bad.map((ListenSite s) => 'L${s.line}: ${s.text}').toList(),
        isEmpty,
        reason: 'postFrame 回调里注册监听等于没注册（断言被吞）',
      );
    });
  });

  group('[探针] callId 通过字段中转，由 build 消费', () {
    test('存在待订阅字段，供 build 读取', () {
      expect(pageSource.contains('_pendingWatchCallId'), isTrue,
          reason: 'callId 是异步确定的，必须经字段中转给 build');
    });

    test('★ 注册入口必须每次 build 都重新注册（不得「同 callId 只注册一次」）', () {
      // ⚠️ 这条断言曾经是**反的**，而且正是它把 bug 锁住的。
      //
      // 上一版这里写的是：
      //   expect(fn.contains('callId == _watchedCallId'), isTrue,
      //       reason: 'build 会重建多次，必须有幂等守卫，否则监听会叠加');
      //
      // 理由听着很合理（「重复注册会叠加」），事实恰好相反：riverpod 2.6.1 的
      // `ConsumerStatefulElement.build` 会在**每次 build 开头**把上一次注册的
      // 监听全部 close 掉，所以 build 里的 `ref.listen` 是「每次 build 重新
      // 注册」的语义。**带了幂等守卫 = 订阅只活一次 build。**
      //
      // 本页计时器每秒 setState，于是通话 1 秒后订阅就没了 ——
      // 「A 挂断 B 不退出」的真正根因。机制证据见
      // `test/call_doc_subscription_probe_test.dart`（两种写法各 mount 一次
      // 做对照，带守卫的 rebuild 之后收不到更新）。
      // ⚠️ 偏移只能取一套：这里先在**剥注释后**的串上找位置，再在同一串上切。
      // 混用两套偏移会得到「明明在 build 后面却报前面」的假结论 ——
      // 本文件顶部已经为这个坑写过两遍注释，第三次不再犯。
      final String code = stripComments(pageSource);
      final int fnIdx = code.indexOf('void _ensureCallDocListener(');
      expect(fnIdx, isNonNegative, reason: '注册必须收敛到一个方法里');
      final String fn = code.substring(fnIdx, fnIdx + 900);
      expect(
        fn.contains('_watchedCallId'),
        isFalse,
        reason: '★ 一旦按「已注册过就不再注册」做幂等，订阅会在第二次 build 起'
            '永久失效。「重复注册」是 Riverpod 要求的正确行为，不是浪费',
      );
    });
  });

  group('[探针] 对端挂断的判定式', () {
    test('两个条件缺一不可：终态 且 不是我自己写的', () {
      final int idx = pageSource.indexOf('s.status.isTerminal && s.endedBy != selfId');
      expect(idx, isNonNegative,
          reason: '★ 判定式必须同时看 status 与 endedBy：'
              '只看 status 会把我自己挂断也走一遍收尾（判定跑两次）');
    });

    test('终态集合覆盖挂断/拒接/取消/超时', () {
      final File f = File(
        '${Directory.current.path}/lib/core/services/call_signaling_service.dart',
      );
      final File alt = File(
        '${Directory.current.parent.path}/lib/core/services/call_signaling_service.dart',
      );
      final File src = f.existsSync() ? f : alt;
      expect(src.existsSync(), isTrue);
      final String s = src.readAsStringSync();
      final int idx = s.indexOf('bool get isTerminal');
      expect(idx, isNonNegative);
      final String body = s.substring(idx, idx + 320);
      for (final String st in <String>['ended', 'declined', 'cancelled', 'timeout']) {
        expect(body.contains('CallSignalStatus.$st'), isTrue,
            reason: '★ 少了 $st，对端以该方式结束时本端就不会退出');
      }
    });

    test('挂断写入方必须带 endedBy（否则对方的判定式不成立）', () {
      final File src = File(
        '${Directory.current.path}/lib/core/services/call_signaling_service.dart',
      );
      final File alt = File(
        '${Directory.current.parent.path}/lib/core/services/call_signaling_service.dart',
      );
      final String s = (src.existsSync() ? src : alt).readAsStringSync();
      final int idx = s.indexOf('static Future<bool> end(');
      expect(idx, isNonNegative);
      final String body = s.substring(idx, idx + 260);
      expect(body.contains('endedBy: uid'), isTrue,
          reason: '★ 不写 endedBy，对端 `s.endedBy != selfId` 恒不成立，'
              '「对端挂断本端退出」整条路径失效');
    });
  });
}
