import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/providers/reachly_providers.dart';

/// 年龄门（p04）。
///
/// 合规要求：Reachly 定位 13+（COPPA / App Store 4+ 之外的最低互动社交基准），
/// 未满 13 岁不允许继续使用，且不提供任何绕过路径。
class AgeGatePage extends ConsumerStatefulWidget {
  const AgeGatePage({super.key});

  @override
  ConsumerState<AgeGatePage> createState() => _AgeGatePageState();
}

class _AgeGatePageState extends ConsumerState<AgeGatePage> {
  bool _confirmed = false;
  bool _blocked = false;

  Future<void> _continue() async {
    if (!_confirmed) return;
    await ref.read(sessionProvider.notifier).verifyAge();
    if (mounted) context.go('/permissions');
  }

  @override
  Widget build(BuildContext context) {
    if (_blocked) return const _AgeBlockedView();

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      appBar: AppBar(
        backgroundColor: ReachlyColors.background,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: CircleIconButton(
              icon: Icons.arrow_back,
              semanticLabel: 'Back',
              onTap: () => context.go('/signin'),
            ),
          ),
        ),
        leadingWidth: 60,
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ReachlySpacing.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              const Text(
                'How old are you?',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Reachly is for people 13 and older. We ask once, '
                'and we never show this to anyone else.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 28),
              _AgeOption(
                icon: Icons.verified_user_rounded,
                title: 'I am 13 or older',
                subtitle: 'Continue setting up your account',
                selected: _confirmed,
                onTap: () => setState(() {
                  _confirmed = true;
                  _blocked = false;
                }),
              ),
              const SizedBox(height: 12),
              _AgeOption(
                icon: Icons.child_care_rounded,
                title: 'I am under 13',
                subtitle: 'Reachly is not available for you yet',
                selected: _blocked,
                danger: true,
                onTap: () => setState(() {
                  _blocked = true;
                  _confirmed = false;
                }),
              ),
              const Spacer(),
              PrimaryButton(
                label: 'Continue',
                onPressed: _confirmed ? _continue : null,
              ),
              const SizedBox(height: 12),
              const Text(
                'We store your age confirmation on this device only.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: ReachlyColors.inkTertiary,
                ),
              ),
              const SizedBox(height: 4),
              // 原来这里写的是「Read how we handle data in Settings → Privacy」——
              // 一句指路，而 13 岁的用户和审核者都不会真的走去设置页找。
              // 这是全流程里第一次提到数据如何处理，就该能直接点到全文。
              GestureDetector(
                onTap: () => context.push('/settings/privacy-policy'),
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    'Read our Privacy Policy',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                      color: ReachlyColors.primary,
                      decoration: TextDecoration.underline,
                      decorationColor: ReachlyColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgeOption extends StatelessWidget {
  const _AgeOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final Color accent = danger ? ReachlyColors.danger : ReachlyColors.primary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected
              ? (danger ? const Color(0xFFFCEEEE) : ReachlyColors.primarySoft)
              : ReachlyColors.surface,
          borderRadius: BorderRadius.circular(ReachlyRadius.md),
          border: Border.all(
            color: selected ? accent : ReachlyColors.stroke,
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.18),
                    offset: const Offset(0, 8),
                    blurRadius: 24,
                  ),
                ]
              : ReachlyShadows.card,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: selected ? accent : ReachlyColors.background,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 22,
                color: selected ? Colors.white : ReachlyColors.inkTertiary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: selected ? accent : ReachlyColors.ink,
                    ),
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
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 22,
              color: selected ? accent : ReachlyColors.inkTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _AgeBlockedView extends StatelessWidget {
  const _AgeBlockedView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ReachlySpacing.page),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                  color: ReachlyColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_outline_rounded,
                    size: 40, color: ReachlyColors.primary),
              ),
              const SizedBox(height: 24),
              const Text(
                "You're not eligible yet",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Reachly is designed for people 13 and older, so we '
                "can't set up an account for you right now. "
                'Come back when you are old enough — we will be here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              const Spacer(),
              SecondaryButton(
                label: 'Back to sign in',
                onPressed: () => context.go('/signin'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
