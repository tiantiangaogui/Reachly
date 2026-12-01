import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../app/widgets/flame_logo.dart';
import '../../l10n/app_localizations.dart';

/// 欢迎页（p01）。
///
/// 原型未覆盖此页，按 `docs/ui-design-spec.md` 的 Welcome 布局实现，
/// 视觉向 `design-prototype/src/pages/SignIn.tsx` 对齐。
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ReachlySpacing.page),
          child: Column(
            children: [
              const Spacer(flex: 2),
              const BreathingWidget(child: FlameLogo(size: 64)),
              const SizedBox(height: 20),
              FloatUp(
                child: Text(
                  AppL10n.of(context).appName,
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: ReachlyColors.ink,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FloatUp(
                delay: const Duration(milliseconds: 120),
                child: Text(
                  AppL10n.of(context).welcomeHeadline,
                  style: TextStyle(
                    fontSize: 16,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
              ),
              const Spacer(flex: 2),
              const _FeatureList(),
              const Spacer(flex: 3),
              PrimaryButton(
                label: AppL10n.of(context).welcomeGetStarted,
                onPressed: () => context.go('/signin'),
              ),
              const SizedBox(height: 16),
              Text(
                'Made for real conversations,\nnot endless feeds.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: ReachlyColors.inkTertiary,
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

class _FeatureList extends StatelessWidget {
  const _FeatureList();

  /// 文案要跟随语言，不能是 `static const` —— 改成按当前 l10n 现取。
  static List<(IconData, String, String)> _itemsOf(AppL10n l10n) => [
        (
          Icons.chat_bubble_rounded,
          l10n.welcomeF1Title,
          l10n.welcomeF1Body
        ),
        (
          Icons.videocam_rounded,
          l10n.welcomeF2Title,
          l10n.welcomeF2Body
        ),
        (
          Icons.emoji_events_rounded,
          l10n.welcomeF3Title,
          l10n.welcomeF3Body
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final List<(IconData, String, String)> items =
        _itemsOf(AppL10n.of(context));
    return Column(
      children: [
        for (int i = 0; i < items.length; i++)
          FloatUp(
            delay: Duration(milliseconds: 180 + i * 100),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ReachlyCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: ReachlyColors.primarySoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(items[i].$1,
                          size: 22, color: ReachlyColors.primary),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            items[i].$2,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: ReachlyColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items[i].$3,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              color: ReachlyColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
