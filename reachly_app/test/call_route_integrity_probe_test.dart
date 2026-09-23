// 通话链路路由/会话完整性探针。
//
// 断言写成**当前实际行为**而不是期望行为 —— 这样测试是绿的，
// 缺陷被冻结成一条可翻转的守卫：修好之后把期望值改掉即可，
// 不需要重新设计测试。
//
// 本轮冻结的两条（见 `docs/history/通话链路全面核查报告.md` D3 / D4）：
//   D3 主叫跳转 `/call/active` 不带 callId，而路由只读 query → 主叫拿不到 callId
//   D4 主叫会话的 callId 是「先建会话、后 bindCallId」，存在半成品中间态
//
// 为什么值得单独测：这两条合起来会让 `_watchCallDoc` 因 callId 为空直接跳过，
// 于是「对端挂断、本端不退出」—— 一个已经在真机上反复复现的现象。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 仓库根目录（测试从 `reachly_app/` 运行，缓存上溯一层）。
Directory get _repoRoot {
  Directory d = Directory.current;
  for (int i = 0; i < 3; i++) {
    if (Directory('${d.path}/reachly_app').existsSync()) return d;
    d = d.parent;
  }
  return Directory.current;
}

String _read(String rel) => File('${_repoRoot.path}/$rel').readAsStringSync();

/// 去掉整行注释。
///
/// 「不得出现 X」这类断言**必须**剥注释：本仓库习惯在注释里写
/// 「原来有 `_watchedCallId`，已删除，因为……」，直接搜原文会命中那句
/// 解释本身，得到与事实相反的结论。（这个坑在本项目已经踩过五次。）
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

void main() {
  group('[探针] D3 主叫跳转必须带 callId', () {
    test('主叫等待页跳 /call/active 时必须带 callId', () {
      final String src =
          _read('reachly_app/lib/features/call/caller_waiting_page.dart');

      // ✅ 已修复：主叫这条跳转现在带上 callId。
      // 曾经是裸跳 `'/call/active'`，导致 `_watchCallDoc` 被
      // `if (callId.isEmpty) return;` 挡掉 → 主叫永不订阅 calls/{callId}
      // → 「对端挂断、本端不退出」。
      expect(RegExp(r"pushReplacement\('/call/active\?callId=").hasMatch(src),
          isTrue,
          reason: '冻结：callId 必须显式传递。此前靠 _bootstrap 里 '
              'existing.callId 兜底，但页面重建时兜底会失效 —— '
              '信令文档的 id 不该靠全局单例去猜');

      // 反向确认：不能退回裸跳。
      expect(src.contains("pushReplacement('/call/active')"), isFalse,
          reason: '冻结：裸跳就是那个缺陷本身，不得回退');
    });

    test('路由只从 query 读 callId（所以 callId 必须走 query 传）', () {
      final String src = _read('reachly_app/lib/app/router.dart');
      final bool readsQuery = src.contains(
          "callId: state.uri.queryParameters['callId'] ?? ''");
      expect(readsQuery, isTrue,
          reason: '路由的 callId 来源是 queryParameters，不是 extra —— '
              '所以调用方必须用 ?callId= 形式，写成 extra 会被静默丢弃');
    });

    test('被叫那条跳转也是带 callId 的（两端行为一致）', () {
      final String src = _read('reachly_app/lib/features/call/call_overlay.dart');
      expect(src.contains("'/call/active?callId=\$callId'"), isTrue,
          reason: '两端都必须带 —— 只修主叫而漏掉被叫会留下一半的缺陷');
    });
  });

  group('[探针] D4 主叫会话必须在构造时给全 callId', () {
    test('CallSetupPage 必须在 start() 之前生成好 callId 并传入', () {
      final String src = _read('reachly_app/lib/features/call/call_setup_page.dart');

      final int newIdAt = src.indexOf('CallSignalingService.newCallId()');
      final int startAt = src.indexOf('.start(');
      expect(newIdAt, greaterThan(-1), reason: '应当生成 callId');
      expect(startAt, greaterThan(-1), reason: '应当有 start()');

      // ✅ 已修复：callId 在 start() **之前**生成 —— 这样构造出的会话
      // 一开始就带 id，不存在"半成品"窗口。
      expect(newIdAt, lessThan(startAt),
          reason: '冻结：callId 必须在构造会话之前生成。'
              '原先的顺序是 start() → 等 placeCall 网络往返 → bindCallId()，'
              '留下一个长度等于一次往返的"会话存在但 callId 为空"窗口，'
              '该窗口内页面重建就会永久缺 id');

      // 而且必须真的传进去（不只是生成了）。
      expect(src.contains('callId: callId,'), isTrue,
          reason: '冻结：生成后必须作为 start() 的参数传入');
    });

    test('start() 必须接受 callId 参数并写进会话', () {
      final String src =
          _read('reachly_app/lib/core/providers/reachly_providers.dart');
      expect(src.contains('String? callId,'), isTrue,
          reason: '冻结：start() 要能一次给全 callId，'
              '而不是让调用方事后 bindCallId 补救');
      expect(src.contains("callId: callId ?? ''"), isTrue,
          reason: '冻结：参数必须真的写进 CallSession');
    });

    test('bindCallId 不再被主叫链路使用（callId 已提前给全）', () {
      final String src = _read('reachly_app/lib/features/call/call_setup_page.dart');
      expect(src.contains('.bindCallId('), isFalse,
          reason: '冻结：主叫链路已不需要补救步骤。'
              '若它回来了，说明"先建后补"的半成品窗口也回来了');
    });

    test('订阅入口的空 callId 守卫必须保留（它是最后一道防线）', () {
      final String src =
          _read('reachly_app/lib/features/call/active_call_page.dart');
      // 保留守卫本身 —— 它的存在让"callId 为空"变成静默跳过而不是崩溃。
      // 修复的方向是**让 callId 不为空**，不是拆掉守卫。
      // 回归测试见 `test/call_doc_subscription_probe_test.dart`。
      //
      // ⚠️ 这里曾经还断言了 `|| callId == _watchedCallId`（"已注册过就不再注册"）。
      // 那条断言是**反的，而且是把「对端挂断、本端不退」锁死的那一条**：
      // Riverpod 会在每次 build 开头 close 掉上一次注册的监听，所以 build 里的
      // `ref.listen` 必须**每次 build 重新注册**；"只注册一次"等于"只活一次
      // build"，而本页计时器每秒 setState ⇒ 通话 1 秒后订阅就没了。
      expect(src.contains('if (callId.isEmpty) return;'), isTrue,
          reason: '冻结：守卫必须留着 —— 拆掉它只会把"不订阅"变成"用空 id 订阅"');
      expect(_stripComments(src).contains('_watchedCallId'), isFalse,
          reason: '★ 不得回退到「已注册过就不再注册」：那会让订阅只活一次 build');
    });
  });

  group('[探针] 部署产物的缓存破坏约定', () {
    test('入口必须重命名成内容哈希形式（否则 CDN 会缓存旧版）', () {
      // 曾经这条断言绑死了一个具体的产物名（`main.f92f39e5490638aa.js`），
      // 产物一重建文件名就变、`existsSync()` 为 false 后**静默跳过** ——
      // 一条永远不跑的假测试。改成检查**命名约定**而不是某个具体文件：
      // 只要入口仍以 `main.<16位十六进制>.js` 形式存在，约定就成立。
      final Directory webDir =
          Directory('${_repoRoot.path}/reachly_app/build/web');
      if (!webDir.existsSync()) {
        // 没编译过就跳过（不该因为没构建而红）。
        return;
      }

      final Iterable<File> entries = webDir.listSync().whereType<File>().where(
          (File f) => RegExp(r'main\.[0-9a-f]{16}\.js$')
              .hasMatch(f.uri.pathSegments.last));

      expect(entries, isNotEmpty,
          reason: '冻结：必须存在 main.<16位hex>.js 形式的入口 —— '
              'CloudStudio 的边缘节点按**路径**缓存且忽略查询串，'
              '入口名不变就永远拿到旧版本');

      // 顺带确认它是个完整 bundle 而不是残片。
      expect(entries.first.lengthSync(), greaterThan(3000000),
          reason: '入口应是一个完整的 bundle（残片说明构建被中断）');
    });

    test('入口改名后 index.html 与 flutter_bootstrap.js 必须同步指向新文件', () {
      final File webDirIndex =
          File('${_repoRoot.path}/reachly_app/build/web/index.html');
      if (!webDirIndex.existsSync()) return;

      final String html = webDirIndex.readAsStringSync();
      expect(RegExp(r'main\.[0-9a-f]{16}\.js').hasMatch(html), isTrue,
          reason: '冻结：index.html 必须引用哈希化入口。'
              '若这里还是 main.dart.js，说明 postbuild_cachebust.py 没跑 —— '
              '那就是 D1/D2 那类"改了代码但线上没变"的成因');
    });

    test('token 端点的默认值是同域相对路径（所以线上必须有 token 服务）', () {
      final String src = _read('reachly_app/lib/core/config/env.dart');
      expect(src.contains("defaultValue: '/api/agora/token'"), isTrue,
          reason: '冻结：客户端默认打同域 /api/agora/token。'
              '线上这个路径一旦 404，就会带着空 token 入会并被网关拒绝');
    });
  });
}
