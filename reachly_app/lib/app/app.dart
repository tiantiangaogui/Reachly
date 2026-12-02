import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/online_user.dart';
import '../core/providers/reachly_providers.dart';
import '../features/call/call_overlay.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';
import 'theme/theme.dart';

/// 应用根组件：MaterialApp + go_router + 全局通话覆盖层 + 在线心跳。
///
/// ## 为什么在 `builder` 里挂 `CallOverlay`
///
/// `MaterialApp.builder` 拿到的 child 是**整个 Navigator**（含所有路由页）。
/// 把覆盖层套在这里，它就在所有页面**之上**，且与路由表完全解耦：
/// 新增页面、改路由结构都不需要动这里。反过来，如果用 `GoRoute` 实现
/// 来电页，就只能盖住路由栈里位于它下面的页面 —— 底部 tab bar、
/// 二级设置页、shell branch 都可能露出来。
///
/// 另外，来电必须能在**任何**页面被收到，包括用户根本没打开过通话中心
/// 的情况。覆盖层挂在根部 = 订阅从 App 启动就存在。
///
/// ## 代价：`builder` 的 context 在 Navigator 之上
///
/// `WidgetsApp` 的构建顺序是 `Builder(context) → builder(context, routing)`，
/// 即 `builder` 收到的 context 是 `Router` 的**父级**。所以覆盖层里
/// `context.go(...)` 会抛 `No GoRouter found in context`。
/// 需要从覆盖层导航时必须用 [reachlyNavigatorKey]（已传给 routerConfig）。
///
/// ## 在线心跳
///
/// Friends 页的 `Online` 列表按 `directory/{uid}.lastActiveAt` 排序，所以
/// App 在前台时要定期续期：启动、回到前台、以及前台期间每 2 分钟各一次。
/// 心跳失败只记日志 —— 它是锦上添花，不该影响任何主流程。
class ReachlyApp extends ConsumerStatefulWidget {
  const ReachlyApp({super.key});

  @override
  ConsumerState<ReachlyApp> createState() => _ReachlyAppState();
}

class _ReachlyAppState extends ConsumerState<ReachlyApp> {
  Timer? _heartbeat;
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _touchPresence);
    _heartbeat = Timer.periodic(
      OnlineDirectory.heartbeatInterval,
      (_) => _touchPresence(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _touchPresence());
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    _lifecycle?.dispose();
    super.dispose();
  }

  /// 写一次在线心跳。未登录 / 没有 uid 时直接跳过。
  void _touchPresence() {
    final SessionState session = ref.read(sessionProvider);
    if (!session.signedIn || session.userId.isEmpty) return;
    unawaited(OnlineDirectory.touch(
      uid: session.userId,
      displayName: session.displayName,
      avatarUrl: session.avatarUrl,
      discoverable: session.discoverable,
    ));
  }

  /// 把存储的语言标签（`zh_Hant` / `es_419` / `en`）解析成 [Locale]。
  ///
  /// 空串返回 null —— MaterialApp 会走系统语言，这是默认行为。
  Locale? _localeOf(String code) {
    if (code.isEmpty) return null;
    final List<String> parts = code.split('_');
    if (parts.length == 1) return Locale(parts.first);
    return Locale(parts[0], parts[1]);
  }

  @override
  Widget build(BuildContext context) {
    // 登录成功的那一刻就上线，不必等下一次定时器。
    ref.listen<SessionState>(sessionProvider,
        (SessionState? prev, SessionState next) {
      if (next.signedIn && !(prev?.signedIn ?? false)) _touchPresence();
    });

    // 只关心语言标签：其它会话状态变化（通话、结算…）不该重建整个 App。
    final String localeCode = ref.watch(
      sessionProvider.select((SessionState s) => s.localeCode),
    );

    return MaterialApp.router(
      title: 'Reachly',
      debugShowCheckedModeBanner: false,
      theme: ReachlyTheme.light(),
      darkTheme: ReachlyTheme.dark(),
      themeMode: ThemeMode.system,
      // 空串 = 跟随系统；否则按 `zh_Hant` / `es_419` 拆成 script / country。
      locale: _localeOf(localeCode),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      // 目前支持 en / 繁體中文 / Español 等：系统语言不在列表里就回落英文。
      //
      // ⚠️ 这个回调**在显式设置 locale 之后也会被调用**（第一个参数是我们
      // 传进去的 locale，不是系统语言）。早先的写法无脑 `return en`，结果
      // 「设置里选西语、界面还是英文」—— 手动选择必须优先于回落规则。
      localeResolutionCallback: (Locale? requested, Iterable<Locale> supported) {
        if (requested == null) return const Locale('en');
        // 中文一律走繁体（本项目不提供简体）
        if (requested.languageCode == 'zh') {
          return const Locale('zh', 'Hant');
        }
        for (final Locale candidate in supported) {
          if (candidate.languageCode == requested.languageCode) {
            return candidate;
          }
        }
        return const Locale('en');
      },
      routerConfig: createRouter(
        // 守卫要读会话状态；`ProviderScope.containerOf` 在这里可用
        // （ReachlyApp 挂在 ProviderScope 之下）。
        container: ProviderScope.containerOf(context, listen: false),
      ),
      builder: (BuildContext context, Widget? child) {
        // child 理论上非空（Router 一定提供），null 时退化成空盒子
        // 而不是让整个 App 崩掉。
        return CallOverlay(child: child ?? const SizedBox.shrink());
      },
    );
  }
}
