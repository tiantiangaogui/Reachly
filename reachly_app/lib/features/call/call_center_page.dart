import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import '../../core/models/call_record.dart';
import '../../core/models/quest.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/repository/reachly_store.dart';

/// 通话中心（p12）。
///
/// 视觉还原 `design-prototype/src/pages/CallCenter.tsx`：
/// 两个大按钮（视频/语音）+ 最近通话列表。
class CallCenterPage extends ConsumerWidget {
  const CallCenterPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            title: AppL10n.of(context).callsLoadError,
            subtitle: AppL10n.of(context).friendsConnError,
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

  /// 选一个默认呼叫对象：优先在线好友。
  String _defaultExtra(CallMediaType mediaType) {
    final List<dynamic> callable = data.friendsByBond
        .where((f) => f.isCallable)
        .toList();
    final String friendId =
        callable.isEmpty ? (data.friends.isEmpty ? '' : data.friends.first.id) : callable.first.id;
    return 'friend:$friendId';
  }

  @override
  Widget build(BuildContext context) {
    final Quest? quest = data.mainQuest;
    // 原来只取 6 条，而数据源本身还只有最近 30 条 —— 两头都窄，
    // 列表看起来「数据很有限」。现在数据源放宽到 200 条（见
    // `ReachlyStore._kCallHistoryLimit`），这里一次显示 20 条。
    final List<CallHistoryEntry> recent = data.callHistory.take(20).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          ReachlySpacing.page, 16, ReachlySpacing.page, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageTitle(AppL10n.of(context).callsTitle),
          SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _BigAction(
                  icon: Icons.videocam_rounded,
                  label: AppL10n.of(context).callsVideo,
                  color: ReachlyColors.primary,
                  onTap: () => context.push(
                    // 有主任务时必须带上它的 id —— 从通话中心发起的这一通
                    // 同样要能推进任务，否则用户在这里打的电话「不算数」，
                    // 而今日页上那个「Call now」却算。
                    //
                    // 此前这里两个分支写的是同一个表达式（`quest == null ?
                    // A : A`），任务上下文从来没传出去过。
                    AppRoutes.callSetup(
                      quest == null
                          ? _defaultExtra(CallMediaType.video)
                          : 'quest:${quest.questId}',
                    ),
                  ),
                ),
              ),
              SizedBox(width: 16),
              Expanded(
                child: _BigAction(
                  icon: Icons.call_rounded,
                  label: AppL10n.of(context).callsVoice,
                  color: ReachlyColors.secondary,
                  onTap: () => context.push(
                    AppRoutes.callSetup(_defaultExtra(CallMediaType.voice)),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppL10n.of(context).callsRecent,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              if (recent.isNotEmpty)
                Text(
                  '${data.stats.totalCalls} total',
                  style: TextStyle(
                    fontSize: 13,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
            ],
          ),
          SizedBox(height: 12),
          if (recent.isEmpty)
            ReachlyCard(
              padding: EdgeInsets.all(20),
              child: Text(
                AppL10n.of(context).callsHistoryEmpty,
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
                  for (int i = 0; i < recent.length; i++) ...[
                    _RecentRow(entry: recent[i]),
                    if (i < recent.length - 1)
                      Divider(height: 1, color: ReachlyColors.stroke),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BigAction extends StatelessWidget {
  const _BigAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(ReachlyRadius.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(ReachlyRadius.lg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 24, color: Colors.white),
              ),
              SizedBox(height: 10),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentRow extends ConsumerWidget {
  const _RecentRow({required this.entry});

  final CallHistoryEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ReachlyData? data = ref.watch(dataProvider).value;
    final String avatar =
        data?.friendById(entry.friendId)?.avatarUrl ?? '';
    final bool callable =
        data?.friendById(entry.friendId)?.isCallable ?? false;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          ReachlyAvatar(url: avatar, size: 44),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.friendName,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.ink,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  // 没通过判定的通话要**标出来**，不能和正常通话长得一样。
                  // 原来两者都渲染成「0:00 · 2h ago」，用户看到一条 0:00 的
                  // 「通话记录」只会以为数据坏了 —— 而它其实是一次
                  // 接通即挂、被判定引擎正确拒绝的通话。
                  entry.passed
                      ? '${entry.durationLabel} · ${entry.timeLabel}'
                      : '${entry.outcomeLabel} · ${entry.timeLabel}',
                  style: TextStyle(
                    fontSize: 12,
                    color: entry.passed
                        ? ReachlyColors.inkSecondary
                        : ReachlyColors.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 36,
            height: 36,
            child: Material(
              color: callable
                  ? ReachlyColors.primarySoft
                  : ReachlyColors.stroke,
              shape: CircleBorder(),
              child: InkWell(
                customBorder: CircleBorder(),
                onTap: callable
                    ? () => context
                        .push(AppRoutes.callSetup('friend:${entry.friendId}'))
                    : null,
                child: Icon(
                  Icons.call_rounded,
                  size: 16,
                  color: callable
                      ? ReachlyColors.primary
                      : ReachlyColors.inkTertiary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
