import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../l10n/app_localizations.dart';
import '../../core/models/badge_labels.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../core/models/achievement.dart';
import '../../core/providers/reachly_providers.dart';

/// 成就墙（p13）。
///
/// 视觉还原 `design-prototype/src/pages/Achievements.tsx`：
/// 汇总卡 + 分类筛选胶囊 + 3 列徽章网格（含进度环与隐藏成就）。
class AchievementsPage extends ConsumerStatefulWidget {
  const AchievementsPage({super.key});

  @override
  ConsumerState<AchievementsPage> createState() => _AchievementsPageState();
}

class _AchievementsPageState extends ConsumerState<AchievementsPage> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final AsyncValue<ReachlyData> async = ref.watch(dataProvider);

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: ReachlyColors.primary),
          ),
          error: (_, _) => EmptyState(
            icon: Icons.cloud_off_rounded,
            title: AppL10n.of(context).achievementsLoadError,
            subtitle: AppL10n.of(context).friendsConnError,
          ),
          data: (data) {
            final List<Achievement> shown = _filter == 'All'
                ? data.achievements
                : data.achievements
                    .where((a) =>
                        AchievementCategoryLabel.names[a.category] == _filter)
                    .toList();
            final int unlocked = data.unlocked.length;
            final int total = data.achievements.length;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      ReachlySpacing.page, 16, ReachlySpacing.page, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PageTitle(AppL10n.of(context).achievementsTitle),
                      SizedBox(height: 16),
                      ReachlyCard(
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  AppL10n.of(context).achievementsUnlocked(unlocked, total),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: ReachlyColors.ink,
                                  ),
                                ),
                                Text(
                                  total == 0
                                      ? '0%'
                                      : '${(unlocked / total * 100).round()}%',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: ReachlyColors.inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 10),
                            GradientBar(
                              progress: total == 0 ? 0 : unlocked / total,
                              color: ReachlyColors.primary,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 14),
                      SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: AchievementCategoryLabel.filterOrder.length,
                          separatorBuilder: (_, _) => SizedBox(width: 8),
                          itemBuilder: (context, i) {
                            final String label =
                                AchievementCategoryLabel.filterOrder[i];
                            return _FilterPill(
                              label: achievementCategoryOf(AppL10n.of(context), label),
                              selected: _filter == label,
                              onTap: () => setState(() => _filter = label),
                            );
                          },
                        ),
                      ),
                      SizedBox(height: 16),
                    ],
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(
                        ReachlySpacing.page, 0, ReachlySpacing.page, 24),
                    gridDelegate:
                        SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 20,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: shown.length,
                    itemBuilder: (context, i) {
                      final Achievement a = shown[i];
                      final bool isUnlocked = data.unlocked.contains(a.code);
                      return _BadgeCell(
                        achievement: a,
                        unlocked: isUnlocked,
                        progress: data.achievementProgress[a.code] ?? 0,
                        onTap: isUnlocked || !a.hidden
                            ? () => context.push(AppRoutes.badge(a.code))
                            : null,
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? ReachlyColors.primary : ReachlyColors.surface,
          borderRadius: BorderRadius.circular(ReachlyRadius.full),
          border: selected
              ? null
              : Border.all(color: ReachlyColors.stroke),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : ReachlyColors.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _BadgeCell extends StatelessWidget {
  const _BadgeCell({
    required this.achievement,
    required this.unlocked,
    required this.progress,
    required this.onTap,
  });

  final Achievement achievement;
  final bool unlocked;
  final int progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color color =
        Color(Achievement.badgeColor[achievement.code] ?? 0xFF9A928A);
    final int? goal = achievement.displayGoal;
    final int displayProgress = achievement.displayProgressFor(progress);
    final double ratio =
        goal == null || goal == 0 ? 0 : (displayProgress / goal).clamp(0.0, 1.0);
    final bool luminescent =
        goal != null && progress >= (achievement.luminescentGoal ?? goal);

    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (achievement.hidden && !unlocked)
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: ReachlyColors.stroke,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(Achievement.hiddenGlyph,
                          style: TextStyle(fontSize: 28)),
                    ),
                  )
                else if (unlocked)
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.13),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: luminescent
                            ? color
                            : color.withValues(alpha: 0.27),
                        width: luminescent ? 3 : 2,
                      ),
                      boxShadow: luminescent
                          ? [
                              BoxShadow(
                                color: color.withValues(alpha: 0.35),
                                blurRadius: 16,
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: BadgeGlyph(
                        assetPath: achievement.badgeIconAsset,
                        size: 40,
                      ),
                    ),
                  )
                else
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: ReachlyColors.stroke.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: BadgeGlyph(
                            assetPath: achievement.badgeIconAsset,
                            size: 36,
                            opacity: 0.4,
                          ),
                        ),
                      ),
                      ProgressRing(
                        progress: ratio,
                        size: 72,
                        strokeWidth: 3,
                        color: color,
                        backgroundColor: Colors.transparent,
                      ),
                    ],
                  ),
              ],
            ),
          ),
          SizedBox(height: 8),
          Text(
            achievement.hidden && !unlocked
                ? '???'
                : badgeTitleOf(AppL10n.of(context), achievement.code, achievement.title),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              height: 1.25,
              color: ReachlyColors.inkSecondary,
            ),
          ),
          if (!unlocked && goal != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '$displayProgress/$goal',
                style: TextStyle(
                  fontSize: 10,
                  color: ReachlyColors.inkTertiary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
