import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import '../../core/models/achievement.dart';
import '../../core/models/call_record.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/models/user.dart';

/// 奖励庆祝（p34）。
///
/// 视觉还原 `design-prototype/src/pages/Reward.tsx`：
/// 粒子动效 + Ember 币呼吸光晕 + 奖励文字 + 连击加成卡 + 今日累计 + 成就预告。
class RewardPage extends ConsumerWidget {
  const RewardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CallResult? result = ref.watch(callResultProvider);
    final ReachlyData? data = ref.watch(dataProvider).value;

    if (result == null || data == null) {
      return Scaffold(
        backgroundColor: ReachlyColors.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(ReachlySpacing.page),
            child: Column(
              children: [
                Spacer(),
                EmptyState(
                  icon: Icons.redeem_outlined,
                  title: AppL10n.of(context).rewardNothingToClaim,
                  subtitle: AppL10n.of(context).rewardClaimHint,
                ),
                Spacer(),
                SecondaryButton(
                  label: AppL10n.of(context).rewardBackToToday,
                  onPressed: () => context.go('/today'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final RewardOutcome reward = result.reward;
    final UserStats stats = data.stats;
    final List<Achievement> newBadges = result.newAchievements;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF5EE), Color(0xFFFFE3D4), Color(0xFFFFF0E8)],
            stops: [0, 0.4, 1],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              const Positioned.fill(child: ParticleBurst(count: 14)),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    ReachlySpacing.page, 24, ReachlySpacing.page, 20),
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            BreathingWidget(
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: 140,
                                    height: 140,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: RadialGradient(
                                        colors: [
                                          ReachlyColors.flameStart
                                              .withValues(alpha: 0.4),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 100,
                                    height: 100,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xFFFFD36B),
                                          ReachlyColors.primary,
                                          ReachlyColors.flameEnd,
                                        ],
                                      ),
                                      boxShadow: ReachlyShadows.elevated,
                                    ),
                                    child: Icon(
                                      Icons.local_fire_department_rounded,
                                      size: 48,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 22),
                            FloatUp(
                              delay: Duration(milliseconds: 100),
                              child: Text(
                                '+${reward.totalEmber} Ember',
                                style: TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w700,
                                  color: ReachlyColors.ink,
                                ),
                              ),
                            ),
                            SizedBox(height: 4),
                            FloatUp(
                              delay: Duration(milliseconds: 200),
                              child: Text(
                                '+${reward.totalXp} XP earned',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w600,
                                  color: ReachlyColors.inkSecondary,
                                ),
                              ),
                            ),
                            SizedBox(height: 28),
                            if (reward.hasStreakBonus)
                              FloatUp(
                                delay: Duration(milliseconds: 300),
                                child: _StreakBonusCard(
                                  streak: stats.streakDays,
                                  multiplier: reward.streakBonusLabel,
                                  bonusEmber: reward.bonusEmber,
                                ),
                              ),
                            SizedBox(height: 14),
                            FloatUp(
                              delay: Duration(milliseconds: 400),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: ReachlyColors.primarySoft,
                                  borderRadius:
                                      BorderRadius.circular(ReachlyRadius.md),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      AppL10n.of(context).rewardBalance,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: ReachlyColors.primary,
                                      ),
                                    ),
                                    Text(
                                      '${stats.emberBalance} Ember · ${stats.totalXp} XP',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: ReachlyColors.ink,
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (newBadges.isNotEmpty) ...[
                              SizedBox(height: 16),
                              FloatUp(
                                delay: Duration(milliseconds: 500),
                                child: GestureDetector(
                                  onTap: () => context.push(
                                    AppRoutes.unlock(newBadges.first.code),
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: ReachlyColors.surface,
                                      borderRadius:
                                          BorderRadius.circular(ReachlyRadius.full),
                                      border: Border.all(
                                          color: ReachlyColors.stroke),
                                      boxShadow: ReachlyShadows.card,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text('🏆',
                                            style: TextStyle(fontSize: 20)),
                                        SizedBox(width: 8),
                                        Text(
                                          newBadges.length == 1
                                              ? AppL10n.of(context).rewardNewBadge
                                              : '${newBadges.length} new badges! Tap to see',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: ReachlyColors.ink,
                                          ),
                                        ),
                                        SizedBox(width: 6),
                                        Icon(Icons.chevron_right_rounded,
                                            size: 16,
                                            color: ReachlyColors.inkTertiary),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    PrimaryButton(
                      label: AppL10n.of(context).rewardAwesome,
                      onPressed: () {
                        ref.read(callResultProvider.notifier).clear();
                        context.go('/today');
                      },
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

class _StreakBonusCard extends StatelessWidget {
  const _StreakBonusCard({
    required this.streak,
    required this.multiplier,
    required this.bonusEmber,
  });

  final int streak;
  final String multiplier;
  final int bonusEmber;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ReachlyColors.surface,
        borderRadius: BorderRadius.circular(ReachlyRadius.lg),
        boxShadow: [
          BoxShadow(
            color: ReachlyColors.primary.withValues(alpha: 0.18),
            offset: Offset(0, 8),
            blurRadius: 32,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [ReachlyColors.flameStart, ReachlyColors.primary],
                  ),
                ),
                child: Center(
                  child: Text('🔥', style: TextStyle(fontSize: 22)),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$streak-day streak!',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    Text(
                      AppL10n.of(context).rewardBonusApplied,
                      style: TextStyle(
                        fontSize: 13,
                        color: ReachlyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                multiplier,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.primary,
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          Divider(height: 1, color: ReachlyColors.stroke),
          SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppL10n.of(context).rewardBonusEmber,
                style: TextStyle(
                  fontSize: 14,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              Text(
                '+$bonusEmber Ember',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.amber,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
