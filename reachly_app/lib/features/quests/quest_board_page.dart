import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import '../../core/models/quest.dart';
import '../../core/providers/reachly_providers.dart';

/// 任务面板（p40）。
///
/// 视觉还原 `design-prototype/src/pages/QuestBoard.tsx`：
/// Today（主任务 + 副任务）→ This Week（进度条）→ Monthly Challenge。
class QuestBoardPage extends ConsumerWidget {
  const QuestBoardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ReachlyData> async = ref.watch(dataProvider);

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: async.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: ReachlyColors.primary),
          ),
          error: (_, _) => const EmptyState(
            icon: Icons.cloud_off_rounded,
            title: "Couldn't load quests",
            subtitle: 'Check your connection and try again.',
          ),
          data: (data) => _Body(data: data),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.data});

  final ReachlyData data;

  @override
  Widget build(BuildContext context) {
    final Quest? main = data.mainQuest;
    final List<Quest> sides = data.sideQuests;
    final List<Quest> weekly = data.weeklyQuests;
    final Quest? monthly = data.monthlyQuest;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          ReachlySpacing.page, 12, ReachlySpacing.page, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleIconButton(
                icon: Icons.arrow_back,
                semanticLabel: 'Back',
                onTap: () => context.pop(),
              ),
              const SizedBox(width: 12),
              const Text(
                'Quests',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const SectionLabel('Today'),
          const SizedBox(height: 12),
          if (main != null) _MainQuestTile(quest: main, data: data),
          for (final Quest q in sides)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _SideQuestTile(quest: q, data: data),
            ),
          const SizedBox(height: 26),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SectionLabel('This week'),
              Text(
                '${data.weeklyCompleted} / ${weekly.length} done',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.inkTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < weekly.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _WeeklyQuestTile(
                quest: weekly[i],
                data: data,
                showReroll: i == 0,
              ),
            ),
          const SizedBox(height: 14),
          const SectionLabel('Monthly challenge'),
          const SizedBox(height: 12),
          if (monthly != null)
            _MonthlyTile(quest: monthly, data: data)
          else
            const ReachlyCard(
              padding: EdgeInsets.all(20),
              child: Text(
                'No monthly challenge yet.',
                style: TextStyle(
                  fontSize: 14,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MainQuestTile extends StatelessWidget {
  const _MainQuestTile({required this.quest, required this.data});

  final Quest quest;
  final ReachlyData data;

  @override
  Widget build(BuildContext context) {
    final bool done = data.completedCount(quest) > 0;
    return ReachlyCard(
      radius: ReachlyRadius.lg,
      padding: const EdgeInsets.all(ReachlySpacing.xl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: done
                  ? ReachlyColors.secondarySoft
                  : ReachlyColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.chat_bubble_rounded,
              size: 24,
              color: done ? ReachlyColors.secondary : ReachlyColors.primary,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  quest.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  quest.subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      '+${quest.rewardEmber} Ember',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ReachlyColors.amber,
                      ),
                    ),
                    const Text(' · ',
                        style: TextStyle(
                            fontSize: 12, color: ReachlyColors.inkTertiary)),
                    Text(
                      '+${quest.rewardXp} XP',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ReachlyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (!done)
            SizedBox(
              height: 36,
              child: Material(
                color: ReachlyColors.primary,
                borderRadius: BorderRadius.circular(ReachlyRadius.full),
                child: InkWell(
                  borderRadius: BorderRadius.circular(ReachlyRadius.full),
                  onTap: () => context
                      .push(AppRoutes.callSetup('quest:${quest.questId}')),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    child: Text(
                      AppL10n.of(context).callNow,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            const Icon(Icons.check_circle_rounded,
                color: ReachlyColors.secondary, size: 26),
        ],
      ),
    );
  }
}

class _SideQuestTile extends StatelessWidget {
  const _SideQuestTile({required this.quest, required this.data});

  final Quest quest;
  final ReachlyData data;

  @override
  Widget build(BuildContext context) {
    final bool done = data.completedCount(quest) > 0;
    return ReachlyCard(
      padding: const EdgeInsets.all(ReachlySpacing.lg),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: done
                  ? ReachlyColors.secondarySoft
                  : ReachlyColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.play_arrow_rounded,
              size: 18,
              color: done ? ReachlyColors.secondary : ReachlyColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  quest.title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.ink,
                  ),
                ),
                Text(
                  quest.subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          ProgressRing(
            progress: done ? 1 : 0,
            color: done ? ReachlyColors.secondary : ReachlyColors.primary,
            label: done ? '1/1' : '0/1',
            labelStyle: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: ReachlyColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyQuestTile extends StatelessWidget {
  const _WeeklyQuestTile({
    required this.quest,
    required this.data,
    this.showReroll = false,
  });

  final Quest quest;
  final ReachlyData data;
  final bool showReroll;

  @override
  Widget build(BuildContext context) {
    final bool done = data.completedCount(quest) > 0;

    return ReachlyCard(
      padding: const EdgeInsets.all(ReachlySpacing.lg),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: done
                  ? ReachlyColors.secondarySoft
                  : ReachlyColors.background,
              shape: BoxShape.circle,
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.event_rounded,
              size: 20,
              color: done ? ReachlyColors.secondary : ReachlyColors.inkTertiary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        quest.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: done
                              ? ReachlyColors.inkSecondary
                              : ReachlyColors.ink,
                          decoration:
                              done ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    if (showReroll && !done)
                      Icon(
                        Icons.refresh_rounded,
                        size: 16,
                        color: ReachlyColors.inkTertiary.withValues(alpha: 0.6),
                      ),
                  ],
                ),
                Text(
                  quest.subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
                const SizedBox(height: 8),
                GradientBar(
                  progress: done ? 1 : 0,
                  color: done ? ReachlyColors.secondary : ReachlyColors.primary,
                  height: 4,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '+${quest.rewardEmber}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.amber,
                ),
              ),
              const Text(
                'Ember',
                style: TextStyle(
                  fontSize: 10,
                  color: ReachlyColors.inkTertiary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonthlyTile extends StatelessWidget {
  const _MonthlyTile({required this.quest, required this.data});

  final Quest quest;
  final ReachlyData data;

  @override
  Widget build(BuildContext context) {
    final AccumulateRule? rule = quest.accumulate;
    final int accumulated = data.accumulatedFor(quest);
    final int target = rule?.displayTarget ?? 1;
    final int current = rule?.isDuration == true ? accumulated ~/ 60 : 0;
    final double progress = target == 0 ? 0 : (current / target).clamp(0.0, 1.0);
    final int daysLeft =
        DateTime(DateTime.now().year, DateTime.now().month + 1)
                .difference(DateTime.now())
                .inDays +
            1;

    return ReachlyCard(
      radius: ReachlyRadius.lg,
      padding: const EdgeInsets.all(ReachlySpacing.xl),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: ReachlyColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Text('🤝', style: TextStyle(fontSize: 24)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quest.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    Text(
                      rule?.isDuration == true
                          ? '$target min of calls this month'
                          : quest.description,
                      style: const TextStyle(
                        fontSize: 13,
                        color: ReachlyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text.rich(
                    TextSpan(
                      text: '$current',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                      children: [
                        TextSpan(
                          text: '/$target',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: ReachlyColors.inkTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Text(
                    'min',
                    style: TextStyle(
                      fontSize: 12,
                      color: ReachlyColors.inkTertiary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          GradientBar(
            progress: progress,
            gradient: const LinearGradient(
              colors: [ReachlyColors.flameStart, ReachlyColors.primary],
            ),
            height: 8,
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '+${quest.rewardEmber} Ember · +${quest.rewardXp} XP',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.amber,
                ),
              ),
              Text(
                '$daysLeft days left',
                style: const TextStyle(
                  fontSize: 12,
                  color: ReachlyColors.inkTertiary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
