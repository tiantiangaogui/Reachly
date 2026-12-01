import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/services/call_permissions.dart';
import '../../core/services/notification_service.dart';

/// 权限请求页（p06）。
///
/// 相机与麦克风是通话核心依赖；通知为可选（本地提醒）。
///
/// **Android 上这一页真的会弹系统弹窗**：每一行的 `Allow` 都走
/// `call_permissions.dart` 的原生通道，并且**只按系统的真实回执打勾**。
/// 早先这里是 `setState` 直接画对勾 —— 点一下界面就绿了，系统从没弹过窗，
/// 用户到打电话时才发现黑屏无麦（`permissions_page_probe_test` 现在钉住这点）。
/// 被拒绝的行会就地给出「Open system settings」：Android 连续拒绝两次后
/// 系统不再弹窗，只能手动开。
///
/// iOS 上系统在首次真正使用摄像头/麦克风时弹窗（由 Agora 触发），Web 由
/// 浏览器管理 —— 这两端本页仍是「说明 + 记录意图」，不会谎报授权结果。
class PermissionsPage extends ConsumerStatefulWidget {
  const PermissionsPage({super.key});

  @override
  ConsumerState<PermissionsPage> createState() => _PermissionsPageState();
}

/// 单行的授权状态。
enum _PermState {
  /// 还没申请过（可以点 Allow 去申请）。
  notAsked,

  /// 系统明确给了（或非 Android 端由系统在使用时弹窗）。
  granted,

  /// 系统明确拒了 —— 再点一次也弹不出来，要给去设置的入口。
  denied,
}

class _PermissionsPageState extends ConsumerState<PermissionsPage> {
  final Map<_PermissionKind, _PermState> _state = <_PermissionKind, _PermState>{
    _PermissionKind.camera: _PermState.notAsked,
    _PermissionKind.microphone: _PermState.notAsked,
    _PermissionKind.notifications: _PermState.notAsked,
  };

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _syncFromSystem();
  }

  /// 进入页面时同步一次真实状态：已经授过权的直接打勾，不再重复弹窗。
  Future<void> _syncFromSystem() async {
    final CallPermissionStatus? s = await readCallPermissions();
    if (!mounted || s == null) return;
    setState(() {
      if (s.camera) _state[_PermissionKind.camera] = _PermState.granted;
      if (s.microphone) {
        _state[_PermissionKind.microphone] = _PermState.granted;
      }
      // 未授予的保持 notAsked：没申请过与「拒过」是两回事。
    });
  }

  Future<void> _request(_PermissionKind kind) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (kind == _PermissionKind.notifications) {
        await _requestNotifications();
      } else {
        await _requestCameraOrMic(kind);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestCameraOrMic(_PermissionKind kind) async {
    final CallPermissionStatus? s = await requestCallPermissions(
      camera: kind == _PermissionKind.camera,
      microphone: kind == _PermissionKind.microphone,
    );
    if (!mounted) return;
    setState(() {
      if (s == null) {
        // 非 Android（iOS / Web）：这里没有可发起的系统申请，系统会在首次
        // 真正使用时自己弹窗 —— 记录意图即可，不假装已经拿到权限。
        _state[kind] = _PermState.granted;
        return;
      }
      final bool ok =
          kind == _PermissionKind.camera ? s.camera : s.microphone;
      _state[kind] = ok ? _PermState.granted : _PermState.denied;
    });
  }

  Future<void> _requestNotifications() async {
    // Web 上没有本地通知实现（NoopNotifier），不能谎报授权。
    final bool available = NotificationService.available;
    final bool ok = available
        ? await NotificationService.instance.requestPermission()
        : false;
    if (!mounted) return;
    setState(() {
      _state[_PermissionKind.notifications] =
          !available || ok ? _PermState.granted : _PermState.denied;
    });
  }

  Future<void> _finish() async {
    await ref.read(sessionProvider.notifier).grantPermissions();
    if (mounted) context.go('/today');
  }

  @override
  Widget build(BuildContext context) {
    final bool ready =
        _state[_PermissionKind.camera] == _PermState.granted &&
            _state[_PermissionKind.microphone] == _PermState.granted;

    // 小屏（或出现「被拒绝」提示后）内容会超出视口 —— 页面可滚动，
    // 但不能牺牲「按钮贴底」的观感，所以用 minHeight + IntrinsicHeight。
    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: ReachlySpacing.page),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 20),
                        Text(
                          AppL10n.of(context).permTitle,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: ReachlyColors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppL10n.of(context).permBody,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.45,
                            color: ReachlyColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 28),
                        _PermissionRow(
                          icon: Icons.videocam_rounded,
                          title: AppL10n.of(context).permCamera,
                          subtitle: AppL10n.of(context).permCameraSub,
                          required: true,
                          state: _state[_PermissionKind.camera]!,
                          onGrant: () => _request(_PermissionKind.camera),
                        ),
                        const SizedBox(height: 12),
                        _PermissionRow(
                          icon: Icons.mic_rounded,
                          title: AppL10n.of(context).permMic,
                          subtitle: AppL10n.of(context).permMicSub,
                          required: true,
                          state: _state[_PermissionKind.microphone]!,
                          onGrant: () => _request(_PermissionKind.microphone),
                        ),
                        const SizedBox(height: 12),
                        _PermissionRow(
                          icon: Icons.notifications_active_rounded,
                          title: AppL10n.of(context).permNotifications,
                          subtitle: AppL10n.of(context).permNotifSub,
                          required: false,
                          state: _state[_PermissionKind.notifications]!,
                          onGrant: () =>
                              _request(_PermissionKind.notifications),
                        ),
                        const Spacer(),
                        if (!ready)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              AppL10n.of(context).permNeedBoth,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: ReachlyColors.inkTertiary,
                              ),
                            ),
                          ),
                        PrimaryButton(
                          label: AppL10n.of(context).permContinue,
                          onPressed: ready ? _finish : null,
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: TextButton(
                            onPressed: _finish,
                            child: Text(
                              AppL10n.of(context).permNotNow,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: ReachlyColors.inkSecondary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

enum _PermissionKind { camera, microphone, notifications }

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.required,
    required this.state,
    required this.onGrant,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool required;
  final _PermState state;
  final VoidCallback onGrant;

  @override
  Widget build(BuildContext context) {
    final bool granted = state == _PermState.granted;
    final bool denied = state == _PermState.denied;

    return ReachlyCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: granted
                  ? ReachlyColors.secondarySoft
                  : ReachlyColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 22,
              color: granted ? ReachlyColors.secondary : ReachlyColors.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    if (required) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: ReachlyColors.background,
                          borderRadius:
                              BorderRadius.circular(ReachlyRadius.full),
                        ),
                        child: Text(
                          AppL10n.of(context).permRequired,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: ReachlyColors.inkSecondary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  denied ? AppL10n.of(context).permDenied : subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: denied
                        ? ReachlyColors.inkTertiary
                        : ReachlyColors.inkSecondary,
                  ),
                ),
                if (denied && callPermissionsSupported)
                  // 就地放：系统不再弹窗了，用户需要一眼看到「去哪儿开」。
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => openSystemPermissionSettings(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        AppL10n.of(context).permOpenSettings,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: ReachlyColors.primary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (granted)
            const Icon(Icons.check_circle_rounded,
                size: 26, color: ReachlyColors.secondary)
          else
            TextButton(
              onPressed: onGrant,
              style: TextButton.styleFrom(
                backgroundColor: ReachlyColors.primarySoft,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ReachlyRadius.full),
                ),
              ),
              child: Text(
                AppL10n.of(context).permAllow,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
