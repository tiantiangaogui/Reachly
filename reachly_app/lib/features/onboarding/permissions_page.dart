import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/providers/reachly_providers.dart';

/// 权限请求页（p06）。
///
/// 相机与麦克风是通话核心依赖；通知为可选（本地提醒）。
/// 系统权限在阶段 4 接入 `permission_handler`，此处只做产品侧说明与授权意图记录。
class PermissionsPage extends ConsumerStatefulWidget {
  const PermissionsPage({super.key});

  @override
  ConsumerState<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends ConsumerState<PermissionsPage> {
  final Set<_PermissionKind> _granted = {};

  Future<void> _finish() async {
    await ref.read(sessionProvider.notifier).grantPermissions();
    if (mounted) context.go('/today');
  }

  @override
  Widget build(BuildContext context) {
    final bool ready = _granted.contains(_PermissionKind.camera) &&
        _granted.contains(_PermissionKind.microphone);

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ReachlySpacing.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              const Text(
                'A few permissions',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Reachly only asks for what a call actually needs. '
                'Nothing is recorded or uploaded.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 28),
              _PermissionRow(
                icon: Icons.videocam_rounded,
                title: 'Camera',
                subtitle: 'Required for video calls',
                required: true,
                granted: _granted.contains(_PermissionKind.camera),
                onGrant: () => setState(() => _granted.add(_PermissionKind.camera)),
              ),
              const SizedBox(height: 12),
              _PermissionRow(
                icon: Icons.mic_rounded,
                title: 'Microphone',
                subtitle: 'Required for any call',
                required: true,
                granted: _granted.contains(_PermissionKind.microphone),
                onGrant: () =>
                    setState(() => _granted.add(_PermissionKind.microphone)),
              ),
              const SizedBox(height: 12),
              _PermissionRow(
                icon: Icons.notifications_active_rounded,
                title: 'Notifications',
                subtitle: 'At most 2 reminders a day',
                required: false,
                granted: _granted.contains(_PermissionKind.notifications),
                onGrant: () =>
                    setState(() => _granted.add(_PermissionKind.notifications)),
              ),
              const Spacer(),
              if (!ready)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Camera and microphone are needed before your first call.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: ReachlyColors.inkTertiary,
                    ),
                  ),
                ),
              PrimaryButton(
                label: 'Continue',
                onPressed: ready ? _finish : null,
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: _finish,
                  child: const Text(
                    'Not now',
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
    required this.granted,
    required this.onGrant,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool required;
  final bool granted;
  final VoidCallback onGrant;

  @override
  Widget build(BuildContext context) {
    return ReachlyCard(
      padding: const EdgeInsets.all(16),
      child: Row(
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
                        child: const Text(
                          'Required',
                          style: TextStyle(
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
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: ReachlyColors.inkSecondary,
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
              child: const Text(
                'Allow',
                style: TextStyle(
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
