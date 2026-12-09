import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'route_params.dart';
import '../core/providers/reachly_providers.dart';
import '../features/achievements/achievements_page.dart';
import '../features/achievements/badge_detail_page.dart';
import '../features/achievements/unlock_page.dart';
import '../features/auth/sign_in_page.dart';
import '../features/call/active_call_page.dart';
import '../features/call/call_center_page.dart';
import '../features/call/call_setup_page.dart';
import '../features/call/call_summary_page.dart';
import '../features/call/caller_waiting_page.dart';
import '../features/chat/chat_page.dart';
import '../features/friends/add_friend_page.dart';
import '../features/friends/friend_detail_page.dart';
import '../features/friends/friends_page.dart';
import '../features/home/home_shell.dart';
import '../features/home/today_page.dart';
import '../features/onboarding/age_gate_page.dart';
import '../features/onboarding/permissions_page.dart';
import '../features/onboarding/welcome_page.dart';
import '../features/profile/edit_profile_page.dart';
import '../features/profile/profile_page.dart';
import '../features/quests/quest_board_page.dart';
import '../features/rewards/reward_page.dart';
import '../core/legal/legal_documents.dart';
import '../features/settings/blocked_accounts_page.dart';
import '../features/settings/legal_document_page.dart';
import '../features/settings/privacy_settings_page.dart';
import '../features/settings/report_page.dart';
import '../features/settings/settings_page.dart';
import '../features/shop/shop_page.dart';
import '../features/settings/support_page.dart';
import '../features/shell/not_found_page.dart';
import '../features/shell/splash_page.dart';

/// 全局导航键。
///
/// ## 为什么必须存在
///
/// 有些跳转发生在**路由之外** —— 最典型的是 `CallOverlay`：它挂在
/// `MaterialApp.builder` 上，而 `WidgetsApp` 的构建顺序是
/// `Builder(context) → builder(context, routing)`，也就是说 `builder`
/// 拿到的 `context` 是 `Router` 的**父级**，往上找不到
/// `InheritedGoRouter`。在这种位置拿 `context.go(...)` 不成立，
/// 会抛 `FlutterError('No GoRouter found in context')`。
///
/// 症状非常像「代码没跑」：被叫点了接听、`accepted` 也确实写进了云端
/// （主叫因此正常进入通话页），但被叫自己页面纹丝不动 —— 因为跳转那一步
/// 在抛异常，且异常落在未被 await 的 Future 里，调试时看不到红屏。
///
/// 用 `navigatorKey` 挂在 `MaterialApp.router` 上，就能从任何地方
/// （包括覆盖层、Service、通知回调）安全地驱动导航。
final GlobalKey<NavigatorState> reachlyNavigatorKey =
    GlobalKey<NavigatorState>();

/// 当前生效的 `GoRouter` 实例。
///
/// [createRouter] 创建后写在这里，供路由外的地方（覆盖层 / 服务 / 通知
/// 回调）直接调用 [GoRouter.go]，不必再靠 `context` 反查 —— 反查在
/// `MaterialApp.builder` 那一层是注定失败的。
///
/// 冗余于 [reachlyNavigatorKey] 存在是刻意的：navigatorKey 只能定位到
/// `Navigator`，而 `Navigator` 上挂着的是 `GoRouterDelegate`（不是
/// `GoRouter` 本身，无法安全地还原），拿不到 `.go()`。
late GoRouter reachlyRouter;

/// 路由配置（对应 design-prototype 的 App.tsx screen 流转）。
///
/// 全屏流转：splash → signin → age-gate → permissions → today
/// 主任务链：today → quests → call/setup → call/waiting → call/active
///           → call/summary → reward → unlock
/// 路由守卫的**纯函数**实现（便于单测，不依赖 BuildContext / Provider）。
///
/// 修复 P0-1：此前 `createRouter` 没有任何 `redirect`，页面层也没有自卫跳转
/// （全项目只有登出后 `go('/signin')`）—— 于是未登录也能用 URL 直达
/// `/today`、`/settings/delete` 等页面，**13+ 年龄门可被深链直接绕过**。
///
/// 判据刻意复用 [SessionState.initialLocation]：启动流程（Splash）与守卫
/// 必须给出同一个答案，否则会出现「启动落在 A、守卫又把人拽回 B」的抖动。
///
/// 返回 `null` 表示放行；返回路径表示应重定向到该位置。
String? resolveRouteGuard(SessionState session, String path) {
  // 启动读盘还没完成：除启动页外一律先回启动页，由它读完再决定落点。
  // 直接放行会让深链接在「还没读盘」的窗口里看到本不该看到的页面。
  if (!session.ready) return path == '/splash' ? null : '/splash';

  // 启动页自己负责 `go(initialLocation)`，别在这里抢它的活。
  if (path == '/splash') return null;

  // 公开页：登录前的欢迎页、登录页，以及法律文本（审核要求未登录也能看）。
  if (path == '/welcome' || path == '/signin' || path.startsWith('/legal')) {
    return null;
  }

  // 通话链路优先级最高：只要登录了就放行。
  // 否则「还没过权限页的用户被叫」会被守卫拽回权限页，而那通电话还在响。
  if (session.signedIn && (path == '/call' || path.startsWith('/call/'))) {
    return null;
  }

  const List<String> stages = <String>[
    '/signin',
    '/age-gate',
    '/permissions',
    '/today',
  ];
  final String landing = session.initialLocation;
  final int allowed = stages.indexOf(landing);
  // 不在四段式里的页面（设置、好友详情、通话摘要等）一律按「全部就绪」要求：
  // 这正是 P0-1 的关键 —— 未登录不能靠 URL 直达任何二级页。
  final int target = stages.contains(path)
      ? stages.indexOf(path)
      : stages.length - 1;

  return target <= allowed ? null : landing;
}

GoRouter createRouter({ProviderContainer? container}) {
  final GoRouter router = GoRouter(
    navigatorKey: reachlyNavigatorKey,
    initialLocation: '/splash',
    // 未登录 / 未过年龄门 / 未过权限页时的兜底拦截（P0-1）。
    // 没有 container（个别测试自建路由）时不做拦截，避免把测试拖进依赖。
    redirect: (BuildContext context, GoRouterState state) {
      final ProviderContainer? c = container;
      if (c == null) return null;
      return resolveRouteGuard(c.read(sessionProvider), state.matchedLocation);
    },
    routes: <RouteBase>[
      GoRoute(path: '/splash', builder: (context, state) => const SplashPage()),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomePage(),
      ),
      GoRoute(path: '/signin', builder: (context, state) => const SignInPage()),
      GoRoute(
        path: '/age-gate',
        builder: (context, state) => const AgeGatePage(),
      ),
      GoRoute(
        path: '/permissions',
        builder: (context, state) => const PermissionsPage(),
      ),

      // 5 Tab 主框架
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeShell(navigationShell: navigationShell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(path: '/today', builder: (context, state) => TodayPage()),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/friends',
                builder: (context, state) => const FriendsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/calls',
                builder: (context, state) => const CallCenterPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/achievements',
                builder: (context, state) => const AchievementsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),

      // 好友
      GoRoute(
        path: '/friends/add',
        builder: (context, state) => AddFriendPage(),
      ),
      GoRoute(
        path: '/friends/detail',
        // 参数走 query（不是 `extra`）：`extra` 只活在这一个进程的那一次跳转里，
        // Web 上刷新页面或从链接直达时它就是空的 —— 页面会显示
        // 「friend not found」，而地址栏里明明写着是谁。见 `AppRoutes`。
        builder: (context, state) => FriendDetailPage(
          friendId: state.uri.queryParameters[AppRoutes.kFriendId] ?? '',
          knownName: state.uri.queryParameters[AppRoutes.kDisplayName] ?? '',
          knownAvatar: state.uri.queryParameters[AppRoutes.kAvatar] ?? '',
        ),
      ),

      // 私聊。1.2.0 没有会话列表，一律从「人」进来。
      GoRoute(
        path: '/chat',
        builder: (context, state) => ChatPage(
          friendId: state.uri.queryParameters[AppRoutes.kFriendId] ?? '',
          knownName: state.uri.queryParameters[AppRoutes.kDisplayName] ?? '',
          knownAvatar: state.uri.queryParameters[AppRoutes.kAvatar] ?? '',
        ),
      ),

      // 任务
      GoRoute(path: '/shop', builder: (context, state) => const ShopPage()),
      GoRoute(path: '/quests', builder: (context, state) => QuestBoardPage()),

      // 通话
      GoRoute(
        path: '/call/setup',
        builder: (context, state) => CallSetupPage(
          args: state.uri.queryParameters[AppRoutes.kTarget] ?? '',
          knownName: state.uri.queryParameters[AppRoutes.kDisplayName] ?? '',
          knownAvatar: state.uri.queryParameters[AppRoutes.kAvatar] ?? '',
        ),
      ),
      // 呼出中（主叫）。订阅 calls/{callId} 等待对方接听。
      //
      // ⚠️ 路径在 曾从 `/call/incoming` 改名而来。旧名字是错的：
      // 它挂的一直是**主叫的等待页**（页面标题「Starting video call」），
      // 而「来电」那一路走的是 `IncomingRingOverlay` 覆盖层，根本不经过路由。
      // 名字与内容不符会让人在这里找错页面（很容易让人找错页面）。
      // 设计文档 `docs/ui-design-spec.md` 里仍写作 `/call/incoming`，
      // 属于历史命名，以代码为准。
      GoRoute(
        path: '/call/waiting',
        builder: (context, state) => const CallerWaitingPage(),
      ),
      // 通话中。`callId` 由被叫从覆盖层跳转时带上（此时会话还没构造）；
      // 主叫不带，直接用自己发起时建好的会话。
      GoRoute(
        path: '/call/active',
        builder: (context, state) =>
            ActiveCallPage(callId: state.uri.queryParameters['callId'] ?? ''),
      ),
      GoRoute(
        path: '/call/summary',
        builder: (context, state) => CallSummaryPage(),
      ),

      // 奖励
      GoRoute(path: '/reward', builder: (context, state) => const RewardPage()),
      GoRoute(
        path: '/unlock',
        builder: (context, state) =>
            UnlockPage(code: state.uri.queryParameters[AppRoutes.kCode]),
      ),
      GoRoute(
        path: '/badge',
        builder: (context, state) => BadgeDetailPage(
          code: state.uri.queryParameters[AppRoutes.kCode] ?? '',
        ),
      ),

      // 编辑资料（头像 + 昵称）
      GoRoute(
        path: '/profile/edit',
        builder: (context, state) => const EditProfilePage(),
      ),

      // 设置
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
      ),
      // 设置子页。路径名与 `settings_page.dart` 里的入口一一对应 ——
      // 那里有什么入口，这里就得有什么路由，少一条就是「点了没反应」。
      GoRoute(
        path: '/settings/availability',
        builder: (context, state) => const AvailabilitySettingsPage(),
      ),
      GoRoute(
        path: '/settings/privacy',
        builder: (context, state) => const PrivacySettingsPage(),
      ),
      GoRoute(
        path: '/settings/delete',
        builder: (context, state) => const DeleteAccountPage(),
      ),
      GoRoute(
        path: '/settings/blocked',
        builder: (context, state) => const BlockedAccountsPage(),
      ),
      GoRoute(
        path: '/settings/support',
        builder: (context, state) => const SupportPage(),
      ),
      GoRoute(
        path: '/settings/terms',
        builder: (context, state) =>
            const LegalDocumentPage(document: kTermsOfService),
      ),
      GoRoute(
        path: '/settings/privacy-policy',
        builder: (context, state) =>
            const LegalDocumentPage(document: kPrivacyPolicy),
      ),
      GoRoute(
        path: '/report',
        // 调用方传的是**名字**（不是 `friend:{id}`）：这一页会把
        // targetName 直接嵌进「What happened with X?」这句话里，
        // 传 id 会显示成「What happened with friend:abc123?」。
        //
        // `id` 与 `name` 是两个参数而不是一个：屏蔽拦截按 uid 比对，
        // 只有名字的话这一页就只剩记录能力了（见 ReportPage 的说明）。
        builder: (context, state) => ReportPage(
          targetId: state.uri.queryParameters[AppRoutes.kReportId] ?? '',
          targetName: state.uri.queryParameters[AppRoutes.kReportName] ?? '',
        ),
      ),
    ],
    errorBuilder: (context, state) => const NotFoundPage(),
  );
  reachlyRouter = router;
  return router;
}
