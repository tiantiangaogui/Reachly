import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../core/models/call_record.dart';
import '../../core/models/friend.dart';
import '../../core/models/quest.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/services/call_signaling_service.dart';
import '../../core/services/ringtone_player.dart';
import '../../l10n/app_localizations.dart';

/// 呼出中（主叫侧）。
///
/// 与旧版 `IncomingCallPage` 最关键的差别：**它不再是一个自我演示**。
/// 旧版点 "Connect" 就直接跳通话页，无论对面有没有人 ——
/// 页面标题写着 "Starting video call"，但没有任何东西在确认对面收到了。
///
/// 现在这一页订阅 `calls/{callId}`：
///   - 云端仍是 `ringing` → 显示 "Calling <名字>"（对方还没接）
///   - 云端变成 `accepted` → 对方接了，跳 `/call/active`
///   - 云端变成 `declined` / `timeout` / `ended` → 对方没接，回上一页并提示
///
/// 页面显示什么，由**云端那一份文档**决定 —— 两端看到的是同一份事实。
///
/// ## 40 秒超时为什么放在两处
///
/// 这里有一个 `Timer`，被叫的来电页也有一个同样的 `Timer`。看起来重复，
/// 但两边都必须有：
///   - 只有主叫有 → 被叫关了标签页，谁都不写 `timeout`，主叫永远转圈
///   - 只有被叫有 → 被叫根本没打开过 App（没有订阅），同样没人写
/// 两端都写、规则允许任一端写、写第二次被前置状态校验挡掉，是这套
/// 无服务端定时器下唯一能收敛的方案。
class CallerWaitingPage extends ConsumerStatefulWidget {
  const CallerWaitingPage({super.key});

  @override
  ConsumerState<CallerWaitingPage> createState() => _CallerWaitingPageState();
}

class _CallerWaitingPageState extends ConsumerState<CallerWaitingPage> {
  static const Duration _ringTimeout = Duration(seconds: 40);

  Timer? _timeout;

  /// 回铃音。主叫按下「Call now」进到这一页，手势已经存在，
  /// 所以 Web 上不会被自动播放策略拦（与来电侧不同，理由见
  /// `RingtonePlayer` 的注释）。
  final RingtonePlayer _ringtone = RingtonePlayer.create();

  /// 保证「跳转 / 写超时」只发生一次。流可能会连推好几次相同状态。
  bool _settled = false;

  @override
  void initState() {
    super.initState();
    _timeout = Timer(_ringTimeout, _onTimeout);
    unawaited(_ringtone.start());
  }

  @override
  void dispose() {
    _timeout?.cancel();
    // ★ 铃声只在 dispose 里停。
    //
    // 这一页的出口有六条以上（接听 / 拒接 / 超时 / 取消 / 对方结束 /
    // 手动返回），逐个分支去停必然会漏一条 —— 而漏掉的表现是
    // 「人都已经在通话页里说话了，铃声还在响」。
    // dispose 是所有出口的必经之路，所以停在这里是唯一不会漏的位置。
    unawaited(_ringtone.stop());
    super.dispose();
  }

  Future<void> _onTimeout() async {
    if (_settled || !mounted) return;
    final CallSession? session = ref.read(callSessionProvider);
    final String self = ref.read(sessionProvider).userId;
    if (session == null || session.callId.isEmpty || self.isEmpty) return;
    _settled = true;
    await CallSignalingService.markTimeout(session.callId, uid: self);
    if (!mounted) return;
    _finish('No answer', '${session.friend.name} didn\'t pick up.');
  }

  /// 收起页面并返回上一页，顺带把会话清掉。
  void _finish(String title, String subtitle) {
    ref.read(callSessionProvider.notifier).clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$title — $subtitle'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/today');
    }
  }

  /// 处理云端来的状态变化。
  void _onSignal(CallSignal? s) {
    if (_settled || s == null || !mounted) return;
    switch (s.status) {
      case CallSignalStatus.accepted:
        _settled = true;
        _timeout?.cancel();
        // 对方接了。会话已经在发起时构造好（channelId / uid 都写进信令了），
        // 直接进通话页即可 —— 通话页只认会话，不重新推导任何东西。
        //
        // **必须把 callId 带上。** 曾经这里是裸跳 `'/call/active'`，
        // 而路由只从 query 读 callId：
        //
        //   ActiveCallPage(callId: state.uri.queryParameters['callId'] ?? '')
        //
        // 于是主叫进通话页时 `widget.callId` 是空串，
        // `_watchCallDoc` 被 `if (callId.isEmpty) return;` 直接挡掉 ——
        // **主叫永远不订阅 `calls/{callId}`**。
        //
        // 后果就是「对端挂断、本端不退出」：对端把终态写进文档，
        // 但主叫根本没在听，于是留在通话页只能手动返回。
        //
        // 此前靠 `_bootstrap` 里 `existing.callId` 的兜底掩盖了这个缺陷，
        // 但那要求 `callSessionProvider` 有值 —— 页面一旦重建
        // （浏览器刷新、热重载、切后台被回收）兜底就失效。
        // 从源头带上 callId 才是正解：信令文档的 id 本来就该显式传递，
        // 不该靠一个全局单例去猜。
        context.pushReplacement('/call/active?callId=${s.callId}');
      case CallSignalStatus.declined:
        {
          _settled = true;
          _timeout?.cancel();
          final AppL10n l10n = AppL10n.of(context);
          _finish(l10n.callDeclinedTitle, l10n.callDeclinedBody(s.calleeName));
        }
      case CallSignalStatus.timeout:
        {
          _settled = true;
          _timeout?.cancel();
          final AppL10n l10n = AppL10n.of(context);
          _finish(l10n.callNoAnswerTitle, l10n.callNoAnswerBody(s.calleeName));
        }
      case CallSignalStatus.ended:
      case CallSignalStatus.cancelled:
        _settled = true;
        _timeout?.cancel();
        _finish(
          AppL10n.of(context).callEndedTitle,
          AppL10n.of(context).callEndedByPeer,
        );
      case CallSignalStatus.archived:
        _settled = true;
        _timeout?.cancel();
        _finish(
          AppL10n.of(context).callEndedTitle,
          AppL10n.of(context).callEndedOver,
        );
      case CallSignalStatus.ringing:
        break;
    }
  }

  Future<void> _cancel() async {
    if (_settled) return;
    _settled = true;
    _timeout?.cancel();
    final CallSession? session = ref.read(callSessionProvider);
    final String self = ref.read(sessionProvider).userId;
    if (session != null && session.callId.isNotEmpty && self.isNotEmpty) {
      await CallSignalingService.cancel(session.callId, uid: self);
    }
    if (!mounted) return;
    ref.read(callSessionProvider.notifier).clear();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/today');
    }
  }

  @override
  Widget build(BuildContext context) {
    final CallSession? session = ref.watch(callSessionProvider);
    if (session == null) {
      return Scaffold(
        backgroundColor: ReachlyColors.background,
        body: EmptyState(
          icon: Icons.phone_disabled_rounded,
          title: AppL10n.of(context).callEndedTitle,
          subtitle: AppL10n.of(context).callEndedNotActive,
        ),
      );
    }

    // 有信令就订阅它；没有 callId（极端退化路径）就不订阅，页面退化成
    // 「纯本地等待」，用户仍可用 Cancel 退出。
    if (session.callId.isNotEmpty) {
      ref.listen<AsyncValue<CallSignal?>>(
        outgoingCallProvider(session.callId),
        (_, AsyncValue<CallSignal?> next) => _onSignal(next.value),
      );
    }

    final Quest quest = session.quest;
    final Friend friend = session.friend;
    final bool isVideo = session.mediaType == CallMediaType.video;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFFFF7A45), Color(0xFFFFB35C), Color(0xFFFFC87A)],
            stops: <double>[0, 0.6, 1],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              const SizedBox(height: 48),
              Text(
                isVideo
                    ? AppL10n.of(context).callStartingVideo
                    : AppL10n.of(context).callStartingVoice,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                friend.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(ReachlyRadius.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppL10n.of(context).callQuestLine(
                        isVideo
                            ? AppL10n.of(context).setupVideo
                            : AppL10n.of(context).setupVoice,
                        questTitleOf(AppL10n.of(context), quest.questId,
                            quest.title),
                      ),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                AppL10n.of(context).callCalling,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
              Expanded(
                child: Center(
                  child: SizedBox(
                    width: 200,
                    height: 200,
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        PulseRing(size: 200, color: Colors.white),
                        PulseRing(
                          size: 175,
                          color: Colors.white,
                          delay: const Duration(milliseconds: 400),
                        ),
                        ReachlyAvatar(
                          url: friend.avatarUrl,
                          size: 140,
                          borderColor: Colors.white,
                          borderWidth: 4,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(40, 0, 40, 48),
                child: Column(
                  children: <Widget>[
                    GestureDetector(
                      onTap: _cancel,
                      child: Column(
                        children: <Widget>[
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: ReachlyColors.danger,
                              shape: BoxShape.circle,
                              boxShadow: ReachlyShadows.elevated,
                            ),
                            child: const Icon(
                              Icons.call_end_rounded,
                              size: 28,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            AppL10n.of(context).commonCancel,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
