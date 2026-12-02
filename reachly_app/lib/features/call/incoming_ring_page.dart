import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../core/services/call_signaling_service.dart';
import '../../l10n/app_localizations.dart';

/// 来电页（真正的被叫界面）。
///
/// 与 `incoming_call_page.dart` 的区别是本质性的，不是改个标题：
///
/// | | `IncomingCallPage`（旧） | `IncomingRingPage`（本文件） |
/// |---|---|---|
/// | 谁看 | **主叫**在等对方接 | **被叫**被吵醒 |
/// | 数据源 | 本地 `callSessionProvider` | 云端 `calls/{callId}` 文档 |
/// | 标题 | "Starting video call" | 呼叫者的名字 |
/// | 按钮 | Cancel / Connect（自欺） | Decline / Accept（真信令） |
///
/// 旧的 `IncomingCallPage` 里那句注释说得没错：「无远程推送时，MVP 以
/// 呼出方本地展示同屏状态实现闭环」—— 它是个**自我演示**。现在有了
/// 信令文档，被叫是真的会收到（同标签页之外的另一台设备 / 另一个标签）。
///
/// ## 接听后端上的动作顺序（顺序错了会「接了但没画面」）
///
/// 1. 先把云端状态写成 `accepted` —— 主叫靠它推进页面。**先写它**，
///    因为这是用户按下按钮这个意图的唯一凭证；音频链路可以慢一点建立，
///    但「谁接了」这件事必须立刻落库，否则主叫那边会一直显示 Calling。
/// 2. 再用信令里的 `channelId` / `calleeRtcUid` 入会。
///    入会放在 `active_call_page` 里做（与主叫共用同一条入会路径），
///    所以这里只负责跳转。
class IncomingRingPage extends ConsumerStatefulWidget {
  const IncomingRingPage({
    super.key,
    required this.signal,
    required this.selfUid,
    required this.onAccepted,
    required this.onFinished,
  });

  final CallSignal signal;
  final String selfUid;

  /// 用户点了接听。参数是**当前**的信令快照（可能已被对端更新过）。
  final ValueChanged<CallSignal> onAccepted;

  /// 用户拒接、或者这通电话在云端作废了 —— 覆盖层应当收起。
  final VoidCallback onFinished;

  @override
  ConsumerState<IncomingRingPage> createState() => _IncomingRingPageState();
}

class _IncomingRingPageState extends ConsumerState<IncomingRingPage> {
  /// 防连点：拒绝/接听的写入是异步的，按钮要立刻失效。
  bool _responding = false;

  /// 无人接听多久后自动作废。
  ///
  /// 与主叫侧的超时用**同一个值**（见 `CallerWaitingPage._ringTimeout`）：
  /// 两端各自定超时会出现「我这边还响着，对面已经显示无人接听」。
  /// 谁先写谁生效，规则允许任一端写 `timeout`。
  ///
  /// 被叫这一侧的定时器不是多余的：主叫可能已经关掉标签页
  /// （那他的定时器也没了），此时只有被叫还在跑，需要它来收尾。
  static const Duration _ringTimeout = Duration(seconds: 40);

  Timer? _timeout;

  @override
  void initState() {
    super.initState();
    _timeout = Timer(_ringTimeout, _onTimeout);
  }

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }

  /// 超过 [_ringTimeout] 没人接 —— 由本端把文档推到 `timeout` 并收起。
  ///
  /// 这里刻意**不弹「未接来电」提示**：用户自己就是把手机放在一边的人，
  /// 提醒他「你刚错过一个电话」是多余的噪音。主叫那边才会看到
  /// "No answer"，因为那是对他有用的事实。
  Future<void> _onTimeout() async {
    if (_responding || !mounted) return;
    _responding = true;
    _timeout?.cancel();
    await CallSignalingService.markTimeout(widget.signal.callId, uid: widget.selfUid);
    if (!mounted) return;
    widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    final CallSignal s = widget.signal;
    final bool isVideo = s.isVideo;
    final String callerName = s.peerNameOf(widget.selfUid);

    return Scaffold(
      backgroundColor: Colors.transparent,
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
              const SizedBox(height: 56),
              Text(
                isVideo
                    ? AppL10n.of(context).callIncomingVideo
                    : AppL10n.of(context).callIncomingVoice,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.88),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  callerName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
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
                      isVideo
                          ? AppL10n.of(context).setupVideo
                          : AppL10n.of(context).setupVoice,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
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
                        ReachlyAvatar(url: '', size: 140, borderColor: Colors.white, borderWidth: 4),
                      ],
                    ),
                  ),
                ),
              ),
              if (_responding)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    AppL10n.of(context).callConnecting,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(40, 0, 40, 52),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    _RingAction(
                      icon: Icons.call_end_rounded,
                      label: AppL10n.of(context).callRingDecline,
                      color: ReachlyColors.danger,
                      onTap: _responding ? null : _decline,
                    ),
                    const SizedBox(width: 64),
                    _RingAction(
                      icon: isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                      label: AppL10n.of(context).callRingAccept,
                      color: const Color(0xFF3E8E5A),
                      onTap: _responding ? null : _accept,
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

  Future<void> _accept() async {
    if (_responding) return;
    setState(() => _responding = true);
    final CallSignal s = widget.signal;

    // 先落库：主叫靠这个状态推进页面。
    final bool ok = await CallSignalingService.accept(s.callId, uid: widget.selfUid);
    if (!mounted) return;
    if (!ok) {
      // 写失败通常意味着这通电话已经不在 ringing 了（对方撤销 / 超时）。
      // 不能继续跳转 —— 会在通话页里对着一个不存在的会话干等。
      setState(() => _responding = false);
      widget.onFinished();
      return;
    }

    // 跳转本身也可能失败（历史上踩过一次：覆盖层的 `context` 不在路由里，
    // `context.go` 抛 `No GoRouter found in context`）。这里必须兜住 ——
    // 否则异常落进未 await 的 Future，用户停在死掉的来电页上，
    // 而日志里什么都没有。至少让 `_responding` 复位，页面可重试。
    try {
      widget.onAccepted(s);
    } catch (error, stack) {
      debugPrint('[Call] 接听后跳转失败：$error\n$stack');
      if (mounted) setState(() => _responding = false);
    }
  }

  Future<void> _decline() async {
    if (_responding) return;
    setState(() => _responding = true);
    await CallSignalingService.decline(widget.signal.callId, uid: widget.selfUid);
    if (!mounted) return;
    widget.onFinished();
  }
}

class _RingAction extends StatelessWidget {
  const _RingAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: <Widget>[
          Opacity(
            opacity: enabled ? 1 : 0.55,
            child: Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: ReachlyShadows.elevated,
              ),
              child: Icon(icon, size: 30, color: Colors.white),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: enabled ? 0.95 : 0.6),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
