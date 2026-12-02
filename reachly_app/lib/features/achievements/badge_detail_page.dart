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

/// 徽章详情（p50）。
///
/// 展示单枚成就的条件、进度、奖励与发光态（luminescent）门槛。
class BadgeDetailPage extends ConsumerWidget {
  const BadgeDetailPage({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ReachlyData? data = ref.watch(dataProvider).value;

    if (data == null) {
      return Scaffold(
        backgroundColor: ReachlyColors.background,
        body: Center(
          child: CircularProgressIndicator(color: ReachlyColors.primary),
        ),
      );
    }

    Achievement? achievement;
    for (final Achievement a in data.achievements) {
      if (a.code == code) achievement = a;
    }

    if (achievement == null) {
      return Scaffold(
        backgroundColor: ReachlyColors.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(ReachlySpacing.page),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: CircleIconButton(
                    icon: Icons.arrow_back,
                    semanticLabel: AppL10n.of(context).commonBack,
                    onTap: () => context.pop(),
                  ),
                ),
                Expanded(
                  child: EmptyState(
                    icon: Icons.search_off_rounded,
                    title: AppL10n.of(context).badgeNotFound,
                    subtitle: AppL10n.of(context).badgeUnavailable,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final Achievement a = achievement;
    final bool unlocked = data.unlocked.contains(a.code);
    final int rawProgress = data.achievementProgress[a.code] ?? 0;
    final int progress = a.displayProgressFor(rawProgress);
    final int? goal = a.displayGoal;
    final double ratio =
        goal == null || goal == 0 ? 0 : (progress / goal).clamp(0.0, 1.0);
    final bool luminescent =
        goal != null && rawProgress >= (a.luminescentGoal ?? goal);
    final Color color = Color(Achievement.badgeColor[a.code] ?? 0xFF9A928A);

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              ReachlySpacing.page, 12, ReachlySpacing.page, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleIconButton(
                icon: Icons.arrow_back,
                semanticLabel: AppL10n.of(context).commonBack,
                onTap: () => context.pop(),
              ),
              SizedBox(height: 24),
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: unlocked
                            ? color.withValues(alpha: 0.13)
                            : ReachlyColors.stroke.withValues(alpha: 0.5),
                        border: Border.all(
                          color: unlocked
                              ? (luminescent
                                  ? color
                                  : color.withValues(alpha: 0.27))
                              : ReachlyColors.stroke,
                          width: luminescent ? 4 : 2,
                        ),
                        boxShadow: luminescent
                            ? [
                                BoxShadow(
                                  color: color.withValues(alpha: 0.4),
                                  blurRadius: 24,
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: BadgeGlyph(
                          assetPath: a.badgeIconAsset,
                          size: 62,
                          hidden: a.hidden && !unlocked,
                          opacity: unlocked ? 1 : 0.35,
                        ),
                      ),
                    ),
                    SizedBox(height: 18),
                    Text(
                      a.hidden && !unlocked
                          ? AppL10n.of(context).achievementsHiddenBadge
                          : badgeTitleOf(AppL10n.of(context), a.code, a.title),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    SizedBox(height: 8),
                    Builder(
                      builder: (context) {
                        if (luminescent) {
                          return _StatusChip(
                            label: AppL10n.of(context).badgeLuminescent,
                            color: color,
                            filled: true,
                          );
                        }
                        if (unlocked) {
                          return _StatusChip(
                            label: AppL10n.of(context).badgeUnlocked,
                            color: ReachlyColors.secondary,
                            filled: true,
                          );
                        }
                        return _StatusChip(
                          label: AppL10n.of(context).badgeLocked,
                          color: ReachlyColors.inkTertiary,
                          filled: false,
                        );
                      },
                    ),
                  ],
                ),
              ),
              SizedBox(height: 28),
              ReachlyCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionLabel(AppL10n.of(context).badgeHowToEarn),
                    SizedBox(height: 10),
                    Text(
                      a.hidden && !unlocked
                          ? AppL10n.of(context).badgeHiddenHint
                          : badgeDescriptionOf(AppL10n.of(context), a.code, a.description),
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    if (goal != null) ...[
                      SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppL10n.of(context).badgeProgress,
                            style: TextStyle(
                              fontSize: 13,
                              color: ReachlyColors.inkSecondary,
                            ),
                          ),
                          Text(
                            '$progress / $goal'
                            '${a.progressUnit.isEmpty ? '' : ' ${a.progressUnit}'}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: ReachlyColors.ink,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 10),
                      GradientBar(
                        progress: ratio,
                        color: color,
                      ),
                      if (luminescent || unlocked) ...[
                        SizedBox(height: 14),
                        Text(
                          luminescent
                              ? AppL10n.of(context).badgeLuminescentDoubled
                              : AppL10n.of(context).badgeGlowGoal(a.luminescentGoal ?? 0),
                          style: TextStyle(
                            fontSize: 12,
                            color: ReachlyColors.inkTertiary,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              SizedBox(height: 14),
              ReachlyCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            ReachlyColors.flameStart,
                            ReachlyColors.primary,
                          ],
                        ),
                      ),
                      child: Icon(Icons.local_fire_department_rounded,
                          size: 22, color: Colors.white),
                    ),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppL10n.of(context).badgeReward,
                            style: TextStyle(
                              fontSize: 13,
                              color: ReachlyColors.inkSecondary,
                            ),
                          ),
                          Text(
                            '+${a.rewardEmber} Ember · +${a.rewardXp} XP',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: ReachlyColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (unlocked)
                      Icon(Icons.check_circle_rounded,
                          color: ReachlyColors.secondary, size: 24),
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.color,
    required this.filled,
  });

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: filled ? color : Colors.transparent,
        borderRadius: BorderRadius.circular(ReachlyRadius.full),
        border: filled ? null : Border.all(color: ReachlyColors.stroke),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: filled ? Colors.white : ReachlyColors.inkTertiary,
        ),
      ),
    );
  }
}
