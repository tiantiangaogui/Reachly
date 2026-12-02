import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../l10n/app_localizations.dart';
import '../../core/models/badge_labels.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../core/models/achievement.dart';
import '../../core/providers/reachly_providers.dart';

/// 成就解锁庆祝（p51）。
///
/// 视觉还原 `design-prototype/src/pages/Unlock.tsx`：
/// 深色渐变 + 星点粒子 + 缩放弹出徽章环 + 光射线 + 激励文案 + 奖励。
class UnlockPage extends ConsumerWidget {
  const UnlockPage({super.key, this.code});

  /// 指定要展示的成就 code；为空时取最近解锁的一枚。
  final String? code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ReachlyData? data = ref.watch(dataProvider).value;

    if (data == null) {
      return Scaffold(
        backgroundColor: ReachlyColors.ink,
        body: Center(
          child: CircularProgressIndicator(color: ReachlyColors.primary),
        ),
      );
    }

    Achievement? achievement;
    if (code != null) {
      for (final Achievement a in data.achievements) {
        if (a.code == code) achievement = a;
      }
    }
    achievement ??= data.unlockedAchievements.isEmpty
        ? null
        : data.unlockedAchievements.last;

    if (achievement == null) {
      return Scaffold(
        backgroundColor: ReachlyColors.ink,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(ReachlySpacing.page),
            child: Column(
              children: [
                Spacer(),
                Text(
                  AppL10n.of(context).unlockNoBadges,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  AppL10n.of(context).unlockEmptyHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 15,
                  ),
                ),
                Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: ReachlyColors.ink,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(ReachlyRadius.full),
                      ),
                    ),
                    onPressed: () => context.go('/today'),
                    child: Text(
                      AppL10n.of(context).rewardBackToToday,
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final Color accent =
        Color(Achievement.badgeColor[achievement.code] ?? 0xFFA56BFF);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF2B1A12),
              Color(0xFF4A2010),
              Color(0xFF7A3520),
            ],
            stops: [0, 0.5, 1],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              const Positioned.fill(
                child: ParticleBurst(
                  count: 20,
                  minSize: 3,
                  maxSize: 9,
                  palette: [
                    Color(0xFFFFB35C),
                    ReachlyColors.primary,
                    Color(0xFFFFD36B),
                    Color(0xFFFFF5EE),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    ReachlySpacing.page, 32, ReachlySpacing.page, 24),
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            Text(
                              AppL10n.of(context).unlockHeader,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 3,
                              ),
                            ),
                            SizedBox(height: 28),
                            ScalePop(
                              child: _BadgeMedallion(
                                assetPath: achievement.badgeIconAsset,
                                accent: accent,
                              ),
                            ),
                            SizedBox(height: 32),
                            FloatUp(
                              delay: Duration(milliseconds: 300),
                              child: Text(
                                badgeTitleOf(AppL10n.of(context), achievement.code, achievement.title),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            SizedBox(height: 8),
                            FloatUp(
                              delay: Duration(milliseconds: 400),
                              child: Text(
                                achievement.description,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.6),
                                  fontSize: 15,
                                  height: 1.45,
                                ),
                              ),
                            ),
                            SizedBox(height: 32),
                            FloatUp(
                              delay: Duration(milliseconds: 500),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 24, vertical: 14),
                                decoration: BoxDecoration(
                                  color:
                                      Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(
                                      ReachlyRadius.md),
                                  border: Border.all(
                                    color: Colors.white
                                        .withValues(alpha: 0.15),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('✨',
                                        style: TextStyle(fontSize: 28)),
                                    SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppL10n.of(context).unlockRewardEarned,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.white
                                                .withValues(alpha: 0.6),
                                          ),
                                        ),
                                        Text(
                                          '+${achievement.rewardEmber} Ember · +${achievement.rewardXp} XP',
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFFFFD36B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: ReachlyColors.ink,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(ReachlyRadius.full),
                          ),
                        ),
                        onPressed: () => context.go('/today'),
                        child: Text(
                          'Nice! 🎊',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700),
                        ),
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

/// 徽章奖环：渐变外环 + 深色内芯 + 放射光线。
class _BadgeMedallion extends StatelessWidget {
  const _BadgeMedallion({required this.assetPath, required this.accent});

  final String assetPath;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 放射光线
          for (int i = 0; i < 8; i++)
            Transform.rotate(
              angle: i * 0.7853981, // 45°
              child: Transform.translate(
                offset: Offset(0, -72),
                child: Container(
                  width: 2,
                  height: 24,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(1),
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        ReachlyColors.flameStart.withValues(alpha: 0.8),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          // 光晕
          Container(
            width: 176,
            height: 176,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  ReachlyColors.primary.withValues(alpha: 0.45),
                  accent.withValues(alpha: 0.2),
                  Colors.transparent,
                ],
                stops: const [0, 0.5, 0.7],
              ),
            ),
          ),
          // 徽章本体
          Container(
            width: 120,
            height: 120,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  ReachlyColors.primary,
                  Color(0xFFA56BFF),
                  ReachlyColors.primary,
                ],
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF4A2010), Color(0xFF7A3520)],
                ),
              ),
              child: Center(
                child: BadgeGlyph(assetPath: assetPath, size: 62),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
