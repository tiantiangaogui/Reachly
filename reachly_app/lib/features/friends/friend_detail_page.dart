import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../core/models/friend.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/repository/reachly_store.dart';

/// 好友详情（p20）。
///
/// 原型未覆盖，按 `docs/ui-design-spec.md` 的关系档案要求实现：
/// Bond 进度、共同通话历史、快捷呼叫与举报入口。
class FriendDetailPage extends ConsumerWidget {
  const FriendDetailPage({super.key, required this.friendId});

  final String friendId;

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
            title: "Couldn't load this friend",
            subtitle: 'Try again in a moment.',
          ),
          data: (data) {
            final Friend? friend = data.friendById(friendId);
            if (friend == null) {
              return const EmptyState(
                icon: Icons.person_off_outlined,
                title: 'This friend is no longer here',
                subtitle: 'They may have removed you.',
              );
            }
            return _Body(data: data, friend: friend);
          },
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.data, required this.friend});

  final ReachlyData data;
  final Friend friend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<CallHistoryEntry> history = data.callHistory
        .where((e) => e.friendId == friend.id)
        .take(5)
        .toList();
    // 用**累计完成次数**（只有判定通过的通话才算），不用通话历史的条数。
    // 历史是最近 30 条的滚动窗口 —— 用它做判据会出现两种错：
    //   · 打得多的好友被挤出列表 ⇒ 进度条倒退、且被反复当成「初次通话」；
    //   · 失败的通话也计入 ⇒ 进度条比真实完成数虚高。
    final int callsWith = friend.totalCallCount;
    final Color bondColor = Color(BondRules.colorFor(friend.bondLevel));
    final int remaining = BondRules.callsToNextTier(callsWith);
    final int nextTierCalls = callsWith + remaining;
    final double bondProgress = remaining == 0
        ? 1
        : (callsWith / nextTierCalls).clamp(0.0, 1.0);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          ReachlySpacing.page, 12, ReachlySpacing.page, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleIconButton(
            icon: Icons.arrow_back,
            semanticLabel: 'Back',
            onTap: () => context.pop(),
          ),
          const SizedBox(height: 20),
          Center(
            child: Column(
              children: [
                ReachlyAvatar(
                  url: friend.avatarUrl,
                  size: 96,
                  borderColor: bondColor,
                  borderWidth: 3,
                ),
                const SizedBox(height: 14),
                Text(
                  friend.name,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                BondBadge(label: friend.bondLabel, color: bondColor),
                const SizedBox(height: 6),
                Text(
                  friend.statusLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          ReachlyCard(
            radius: ReachlyRadius.lg,
            padding: const EdgeInsets.all(ReachlySpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Bond progress',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    Text(
                      // 用 `remaining` 判满级，而不是「下一档门槛是否为 0」——
                      // 后者是个间接判据，改门槛时会悄悄失效。
                      remaining == 0
                          ? 'Max level'
                          : '$callsWith / $nextTierCalls calls',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ReachlyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                GradientBar(progress: bondProgress, gradient: LinearGradient(
                  colors: [bondColor.withValues(alpha: 0.6), bondColor],
                ), height: 6),
                const SizedBox(height: 10),
                Text(
                  remaining == 0
                      ? 'You have built the strongest kind of bond.'
                      : '$remaining more calls to reach the next bond level.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  value: '$callsWith',
                  label: 'Calls together',
                  icon: Icons.videocam_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  value: friend.lastCallAt == null
                      ? '—'
                      : _daysLabel(friend.daysSinceLastCall(DateTime.now())),
                  label: 'Last call',
                  icon: Icons.schedule_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const SectionLabel('Recent calls'),
          const SizedBox(height: 12),
          if (history.isEmpty)
            const ReachlyCard(
              padding: EdgeInsets.all(20),
              child: Text(
                'No calls yet. Be the first to reach out.',
                style: TextStyle(
                  fontSize: 14,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
            )
          else
            ReachlyCard(
              padding: EdgeInsets.zero,
              radius: ReachlyRadius.lg,
              child: Column(
                children: [
                  for (int i = 0; i < history.length; i++) ...[
                    _HistoryRow(entry: history[i]),
                    if (i < history.length - 1)
                      const Divider(height: 1, color: ReachlyColors.stroke),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: friend.isCallable
                ? 'Start a call'
                : '${friend.name} is offline',
            icon: Icons.videocam_rounded,
            onPressed: friend.isCallable
                ? () => context
                    .push(AppRoutes.callSetup('friend:${friend.id}'))
                : null,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Invite to Reachly',
                  onPressed: () =>
                      context.push('/friends/add', extra: 'invite:${friend.id}'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SecondaryButton(
                  label: 'Report',
                  // 名字给页面拼标题用，id 给屏蔽名单用 —— 拦截按 uid 比对，
                  // 少传 id 的话「已拉黑」就只是个写着玩的开关。
                  onPressed: () => context.push(
                    AppRoutes.report(id: friend.id, name: friend.name),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _daysLabel(int? days) {
    if (days == null) return '—';
    if (days == 0) return 'Today';
    if (days == 1) return 'Yesterday';
    return '${days}d ago';
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    required this.label,
    required this.icon,
  });

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ReachlyCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: ReachlyColors.primary),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: ReachlyColors.ink,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: ReachlyColors.inkTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});

  final CallHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: ReachlyColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              entry.mediaType == 'voice'
                  ? Icons.call_rounded
                  : Icons.videocam_rounded,
              size: 16,
              color: ReachlyColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              entry.timeLabel,
              style: const TextStyle(
                fontSize: 14,
                color: ReachlyColors.ink,
              ),
            ),
          ),
          Text(
            entry.durationLabel,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: ReachlyColors.inkSecondary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
