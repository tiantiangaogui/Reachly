import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/models/friend.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/services/call_signaling_service.dart';
import 'incoming_ring_page.dart';

/// 全局通话覆盖层。
///
/// ## 为什么必须挂在 `MaterialApp.builder` 上
///
/// 来电能发生在**任何**页面之上。如果用 `GoRoute` 做「来电页」，
/// 它只会盖住自己那一层路由 —— 用户在今日页时 push 过来能显示，
/// 但如果用户正停在「设置 → 隐私」这类二级页，或者 shell 的某个
/// branch 里，路由栈的层级关系会让覆盖不完整（底部 tab bar 露出来、
/// 或者干脆盖不住）。
///
/// `MaterialApp.builder` 拿到的是**整个 Navigator 之上**的那一层，
/// 在这里叠一个 `Stack` 就能盖住一切页面（含 dialog 之外的所有内容），
/// 且与路由结构完全解耦 —— 新增页面不需要改这里。
///
/// ## 两道登录门（用户明确要求「只能在登录后才能接到电话」）
///
/// 1. **数据门**：[incomingCallsProvider] 在 `uid` 为空时直接返回空流，
///    未登录连 Firestore 订阅都不建立。
/// 2. **渲染门**：这里再判一次 `signedIn`。两道门是刻意的 ——
///    第一道保证「拿不到数据」，第二道保证「就算数据因某种原因漏过来
///    也不显示」。只做一道的话，将来有人改了 Provider 的判据，
///    覆盖层就会静默开始弹未登录的来电。
///
/// ## 只弹不给「已经接了」的通话
///
/// 覆盖层读的是 `status == 'ringing'` 的流，所以一旦被叫点了接听，
/// 文档变成 `accepted`，这个来电会**自动从流里消失**，覆盖层随之收起，
/// 页面交给 `/call/active` 的路由。不需要在这里手动维护「已弹过」集合。
///
/// ## 屏蔽名单在这里生效
///
/// 这是「拉黑」唯一真正起作用的地方：屏蔽关系只存本地，没有服务端可依赖，
/// 所以拦截必须发生在**接收端**。命中名单的来电被就地静默拒接
/// （写 `declined`），不弹页面也不出声 —— 对方看到的就是一次没接通的呼叫，
/// 与正常无人接听没有区别，符合「不告诉对方你屏蔽了他」的承诺。
class CallOverlay extends ConsumerStatefulWidget {
  const CallOverlay({super.key, required this.child});

  /// 被包裹的整个应用内容（即 `MaterialApp.builder` 的 child）。
  final Widget child;

  @override
  ConsumerState<CallOverlay> createState() => _CallOverlayState();
}

class _CallOverlayState extends ConsumerState<CallOverlay> {
  /// 已经弹过的 callId。
  ///
  /// 为什么要记：被叫点了「稍后」或者因为任何原因离开来电页之后，
  /// 那通电话在云端**仍然是 ringing**（对方还在等）。如果只按「流里有
  /// 来电就弹」来渲染，用户关掉一次会被立刻再弹一次，形成死循环。
  /// 记住处理过的 id，同一通电话只打扰一次；用户仍可从通话中心回拨。
  final Set<String> _presented = <String>{};

  CallSignal? _active;

  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);

    // 覆盖层只服务于「已登录」用户。未登录时连 provider 都不 watch，
    // 避免建立无效订阅 + 避免把登录页盖住。
    if (!session.signedIn) {
      return widget.child;
    }

    ref.listen<AsyncValue<List<CallSignal>>>(incomingCallsProvider, (_, next) {
      final List<CallSignal> list = next.value ?? const <CallSignal>[];
      final CallSignal? fresh = list
          .where((CallSignal s) => !_presented.contains(s.callId))
          .firstOrNull;
      if (fresh == null || !mounted) return;

      // 屏蔽名单拦截：不弹页面、不出声，直接写 declined。
      //
      // 这里**必须**把 callId 记进 `_presented`：不记的话下一次流更新
      // 还会把它当成新来电再拒一次，白写一遍 Firestore。
      if (session.isBlocked(fresh.callerId)) {
        _presented.add(fresh.callId);
        unawaited(CallSignalingService.decline(
          fresh.callId,
          uid: session.userId,
        ));
        return;
      }

      setState(() => _active = fresh);
    });

    // 覆盖层显示期间，那一通电话如果在云端不再是 ringing（比如对方超时
    // 或另一端接听），要主动收起，否则用户会停在一个已经作废的来电页。
    final CallSignal? active = _active;
    if (active != null) {
      ref.listen<AsyncValue<CallSignal?>>(
        outgoingCallProvider(active.callId),
        (_, next) {
          final CallSignal? s = next.value;
          if (s == null ||
              s.status != CallSignalStatus.ringing) {
            if (mounted) setState(() => _active = null);
          }
        },
      );
    }

    return Stack(
      children: <Widget>[
        widget.child,
        if (active != null)
          // 用 Positioned.fill + Material 包一层：来电页有自己的背景，
          // 不包 Material 的话文字会继承到底层页面的默认文本样式。
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: IncomingRingOverlay(
                signal: active,
                onDismissed: () {
                  if (!mounted) return;
                  setState(() {
                    _presented.add(active.callId);
                    _active = null;
                  });
                },
                onAccepted: (CallSignal s) {
                  if (!mounted) return;
                  _presented.add(s.callId);
                  setState(() => _active = null);
                  // 接听后的会话由页面自己按 callId 从信令重建，
                  // 这里只负责跳转，不预先构造 CallSession ——
                  // 构造两遍会让「谁的 uid 是 localUid」出现两个真相。
                  //
                  // 注意：覆盖层在 Navigator **之上**，这里的 `context`
                  // 不属于任何路由，`context.go` 会因找不到 GoRouter 而
                  // 抛 `No GoRouter found in context`，表现为「点了接听
                  // 但页面不动」。所以走 [reachlyRouter]。
                  openActiveCall(context, s.callId);
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// 来电铃声 + 页面。
///
/// 铃声用 `SystemSound` 之外的手段是不现实的（Web 上还需要用户手势才能
/// 起播音频），所以这一版**不播放铃声**，而是用脉冲动画 + 触觉反馈
/// （移动端）表达「有人在找你」。这是刻意的取舍：一个在 Web 上根本
/// 不会响、在 iOS 上要额外音频会话配置的铃声，比「安静但一定会显示」的
/// 来电页更容易让人误解。真实铃声留到接入推送那一批一起做。
class IncomingRingOverlay extends ConsumerWidget {
  const IncomingRingOverlay({
    super.key,
    required this.signal,
    required this.onDismissed,
    required this.onAccepted,
  });

  final CallSignal signal;
  final VoidCallback onDismissed;
  final ValueChanged<CallSignal> onAccepted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String self = ref.watch(sessionProvider).userId;
    return IncomingRingPage(
      signal: signal,
      selfUid: self,
      // 来电页需要知道「这是谁」。名字已冗余在信令文档里（`callerName`），
      // 不必再去读 `users/{uid}` —— 那条规则是仅本人可读的。
      onAccepted: onAccepted,
      onFinished: onDismissed,
    );
  }
}

/// 兜底：把信令里的字段转成 UI 需要的形状。
///
/// 独立成函数而不是塞进 widget，是为了让「被叫看到的对端」这个语义
/// 只有一个实现 —— 目前是「不是我 = 主叫」。将来支持「转接给第三人」
/// 时只改这里。
Friend peerFriendFromSignal(CallSignal signal, String selfUid) {
  final bool iAmCaller = signal.callerId == selfUid;
  return Friend(
    id: iAmCaller ? signal.calleeId : signal.callerId,
    name: iAmCaller ? signal.calleeName : signal.callerName,
    bondLevel: BondLevel.acquaintance,
    bondScore: 0,
    status: PresenceStatus.online,
    tags: const <String>[],
  );
}

/// 从覆盖层跳到通话页。
///
/// ## 为什么不能直接 `context.go`
///
/// 覆盖层挂在 `MaterialApp.builder` 上。`WidgetsApp` 的构建顺序是
/// `Builder(context) → builder(context, routing)` —— 也就是说，
/// `builder` 回调收到的 `context` 是 **`Router` 的父级**，
/// `routing`（Navigator 所在的那棵子树）是它的 child。
///
/// 因此覆盖层里的 `context` 往上找**找不到** `InheritedGoRouter`
/// （那是 `Router` 自己往下插的），`context.go(...)` 就会抛
/// `FlutterError('No GoRouter found in context')`。
///
/// 症状极具误导性：被叫点了接听，`accepted` 也确实写进了云端（主叫因此
/// 顺利进入通话页），但被叫自己页面纹丝不动 —— 因为跳转在抛异常。
/// 而 `_accept()` 里的 `await` 之后没有 try/catch，异常被吞在
/// 未捕获的 Future 里，调试时看不到红屏。
///
/// ## 解法
///
/// 用 [reachlyRouter]（[createRouter] 建好后挂出来的实例）直接导航。
/// 这条路径不依赖任何 `context` 层级，从覆盖层、Service、通知回调里
/// 都成立。
///
/// 公开（非 private）是为了让 `test/call_overlay_navigation_test.dart`
/// 能直接调到**这一段真实代码** —— 而不是在测试里复写一份等价逻辑，
/// 那样一旦这里退化成 `context.go`，测试仍然通过（假绿）。
@visibleForTesting
void openActiveCall(BuildContext context, String callId) {
  final String location = '/call/active?callId=$callId';

  // 先按「覆盖层自己的 context」找，成功就直接用 —— 最直接，
  // 也让将来若把覆盖层移进路由内部时行为自然正确。
  final GoRouter? local = GoRouter.maybeOf(context);
  if (local != null) {
    local.go(location);
    return;
  }

  // 覆盖层挂在 MaterialApp.builder 之上时的正常路径：
  // 那里拿不到 GoRouter，只能走全局实例。
  reachlyRouter.go(location);
}
