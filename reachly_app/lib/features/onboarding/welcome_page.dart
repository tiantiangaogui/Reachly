import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../app/widgets/flame_logo.dart';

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
              const FloatUp(
                child: Text(
                  'Reachly',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: ReachlyColors.ink,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const FloatUp(
                delay: Duration(milliseconds: 120),
                child: Text(
                  'Stay close to who matters',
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
                label: 'Get started',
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

  static const List<(IconData, String, String)> _items = [
    (
      Icons.chat_bubble_rounded,
      'Daily quests',
      'One small call a day keeps the bond alive'
    ),
    (
      Icons.videocam_rounded,
      'One-tap calls',
      'Video or voice, no scheduling back-and-forth'
    ),
    (
      Icons.emoji_events_rounded,
      'Earn together',
      'Collect Ember, XP and badges as you talk'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0; i < _items.length; i++)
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
                      child: Icon(_items[i].$1,
                          size: 22, color: ReachlyColors.primary),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _items[i].$2,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: ReachlyColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _items[i].$3,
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
