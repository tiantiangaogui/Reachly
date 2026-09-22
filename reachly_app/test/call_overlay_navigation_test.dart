import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:reachly_app/app/router.dart';
import 'package:reachly_app/features/call/call_overlay.dart';

/// 覆盖层导航的**回归测试**。
///
/// ## 这条测试钉住的 bug
///
/// `CallOverlay` 挂在 `MaterialApp.builder` 上。`WidgetsApp` 的构建顺序是
/// ```
/// Builder(context) → builder(context, routing)
/// ```
/// 也就是说 `builder` 拿到的 `context` 是 `Router` 的**父级**，
/// 往上找不到 `InheritedGoRouter`。在这里调 `context.go(...)` 会抛
/// `FlutterError('No GoRouter found in context')`。
///
/// 线上表现极具误导性：被叫点接听后 `accepted` 确实写进了云端
/// （主叫因此正常进入通话页），但被叫自己纹丝不动 —— 看起来像
/// 「接听没生效」，实际是跳转抛异常被吞进了未 await 的 Future。
///
/// ## 为什么这些测试必须调 `openActiveCall` 本身
///
/// 最初这组测试在测试里**复写了一份等价逻辑**（`maybeOf ?? global`）。
/// 结果：生产代码退化回 `context.go` 时，测试依然全绿 —— 因为
/// 测的是副本而不是真身。**这是假绿，比没有测试更危险。**
/// （真实发生过：修复被误还原后照旧通过，然后带着 bug 部署了。）
///
/// 所以现在第二条直接调 `openActiveCall(overlayContext, ...)`：
/// 一旦 `call_overlay.dart` 里退化成 `context.go`，它就会抛异常，
/// 测试立刻变红。
void main() {
  /// 造一个最小路由表 —— 不复用 `createRouter()`，因为它的首页是
  /// `SplashPage`，会去读 Riverpod（本测试不需要 ProviderScope）。
  GoRouter buildTestRouter() {
    final GoRouter r = GoRouter(
      navigatorKey: reachlyNavigatorKey,
      initialLocation: '/home',
      routes: <RouteBase>[
        GoRoute(
          path: '/home',
          builder: (BuildContext context, GoRouterState state) =>
              const Text('home-page'),
        ),
        GoRoute(
          path: '/call/active',
          builder: (BuildContext context, GoRouterState state) => Text(
            'active:${state.uri.queryParameters['callId'] ?? ''}',
          ),
        ),
      ],
    );
    // 生产代码的 openActiveCall 读的是这个全局变量。
    reachlyRouter = r;
    return r;
  }

  group('MaterialApp.builder 的 context 层级', () {
    testWidgets('前提锁定：builder 的 context 拿不到 GoRouter', (
      WidgetTester tester,
    ) async {
      bool foundRouter = true;

      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: buildTestRouter(),
          builder: (BuildContext context, Widget? child) {
            foundRouter = GoRouter.maybeOf(context) != null;
            return child ?? const SizedBox.shrink();
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(
        foundRouter,
        isFalse,
        reason: 'MaterialApp.builder 的 context 居然能拿到 GoRouter —— '
            'Flutter 行为已变，请复核 call_overlay.dart 的导航方案。',
      );
      expect(find.text('home-page'), findsOneWidget);
    });

    testWidgets('真实函数 openActiveCall 能在覆盖层位置导航', (
      WidgetTester tester,
    ) async {
      final GoRouter router = buildTestRouter();

      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          // CallOverlay 的真实位置：自带一个不共享 builder context 的
          // widget，其内部再用 Builder 拿一个独立 element。
          builder: (BuildContext context, Widget? child) {
            return _OverlayLikeCallOverlay(
              child: child ?? const SizedBox.shrink(),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('home-page'), findsOneWidget);

      // 覆盖层位置的 context 本就拿不到 GoRouter（第一条已证明），
      // 这里再确认一次，确保测的确实是目标场景。
      expect(
        GoRouter.maybeOf(tester.element(find.text('real-accept'))),
        isNull,
        reason: '覆盖层位置不应能拿到 GoRouter；若能拿到，本用例没复现场景',
      );

      // 调**生产函数本身**。若它退化成 context.go，这里会抛。
      await tester.tap(find.text('real-accept'));
      await tester.pumpAndSettle();

      expect(
        tester.takeException(),
        isNull,
        reason: 'openActiveCall 抛异常了 —— 大概率是退回了 context.go',
      );
      expect(
        find.text('active:c_real'),
        findsOneWidget,
        reason: 'openActiveCall 未能驱动导航 —— '
            '这就是「被叫接听后进不去通话页」的根因',
      );
      expect(
        router.routerDelegate.currentConfiguration.uri
            .queryParameters['callId'],
        'c_real',
        reason: 'callId 必须带到通话页，否则被叫无法重建会话',
      );
    });

    testWidgets('对照组：裸 context.go 在同一位置确实会抛', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: buildTestRouter(),
          builder: (BuildContext context, Widget? child) {
            return _OverlayLikeCallOverlay(
              useRawContextGo: true,
              child: child ?? const SizedBox.shrink(),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('raw-context-go'));
      await tester.pumpAndSettle();

      // 这条是「成因确认」：证明裸 context.go 在覆盖层位置必然失败。
      // 它同时保证第二条的通过不是因为「位置其实没问题」。
      expect(
        tester.takeException(),
        isA<FlutterError>(),
        reason: '裸 context.go 在覆盖层位置本应抛 No GoRouter found in context',
      );
    });
  });
}

/// 模仿 `CallOverlay` 的挂载形态：一个自有 context 的 widget，
/// 被 `MaterialApp.builder` 包着，且**不把 builder 的 context 传下去**。
class _OverlayLikeCallOverlay extends StatelessWidget {
  const _OverlayLikeCallOverlay({
    required this.child,
    this.useRawContextGo = false,
  });

  final Widget child;

  /// true 时额外提供一个「裸 context.go」按钮，用于对照组。
  final bool useRawContextGo;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        child,
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Builder(
                  builder: (BuildContext overlayContext) {
                    return Row(
                      children: <Widget>[
                        GestureDetector(
                          // 走真实生产函数。
                          onTap: () => openActiveCall(overlayContext, 'c_real'),
                          child: const SizedBox(
                            width: 200,
                            height: 50,
                            child: Text('real-accept'),
                          ),
                        ),
                        if (useRawContextGo)
                          GestureDetector(
                            // 对照组：裸 context.go，应当抛。
                            onTap: () => overlayContext
                                .go('/call/active?callId=c_raw'),
                            child: const SizedBox(
                              width: 200,
                              height: 50,
                              child: Text('raw-context-go'),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
