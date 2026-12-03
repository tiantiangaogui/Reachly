import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import '../../core/models/appointment.dart';
import '../../core/models/bond_milestone.dart';
import '../../core/services/notification_service.dart' as notif;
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
          loading: () => Center(
            child: CircularProgressIndicator(color: ReachlyColors.primary),
          ),
          error: (_, _) => EmptyState(
            icon: Icons.cloud_off_rounded,
            title: AppL10n.of(context).friendLoadError,
            subtitle: AppL10n.of(context).commonTryAgain,
          ),
          data: (data) {
            final Friend? friend = data.friendById(friendId);
            if (friend == null) {
              return EmptyState(
                icon: Icons.person_off_outlined,
                title: AppL10n.of(context).friendGoneTitle,
                subtitle: AppL10n.of(context).friendMaybeRemoved,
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
            semanticLabel: AppL10n.of(context).commonBack,
            onTap: () => context.pop(),
          ),
          SizedBox(height: 20),
          Center(
            child: Column(
              children: [
                ReachlyAvatar(
                  url: friend.avatarUrl,
                  size: 96,
                  borderColor: bondColor,
                  borderWidth: 3,
                ),
                SizedBox(height: 14),
                Text(
                  friend.name,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                  ),
                ),
                SizedBox(height: 8),
                BondBadge(label: friend.bondLabelOf(AppL10n.of(context)), color: bondColor),
                SizedBox(height: 6),
                Text(
                  friend.statusLabelOf(AppL10n.of(context)),
                  style: TextStyle(
                    fontSize: 13,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 24),
          ReachlyCard(
            radius: ReachlyRadius.lg,
            padding: const EdgeInsets.all(ReachlySpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppL10n.of(context).friendBondProgress,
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
                          ? AppL10n.of(context).friendMaxLevel
                          : '$callsWith / $nextTierCalls calls',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ReachlyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                GradientBar(progress: bondProgress, gradient: LinearGradient(
                  colors: [bondColor.withValues(alpha: 0.6), bondColor],
                ), height: 6),
                SizedBox(height: 10),
                Text(
                  remaining == 0
                      ? AppL10n.of(context).friendMaxBond
                      : AppL10n.of(context).friendNextBond(remaining),
                  style: TextStyle(
                    fontSize: 12,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  value: '$callsWith',
                  label: AppL10n.of(context).friendCallsTogether,
                  icon: Icons.videocam_rounded,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  value: friend.lastCallAt == null
                      ? '—'
                      : _daysLabel(
                          AppL10n.of(context),
                          friend.daysSinceLastCall(DateTime.now()),
                        ),
                  label: AppL10n.of(context).friendLastCall,
                  icon: Icons.schedule_rounded,
                ),
              ),
            ],
          ),
          SizedBox(height: 24),
          SectionLabel(AppL10n.of(context).friendRecentCalls),
          SizedBox(height: 12),
          if (history.isEmpty)
            ReachlyCard(
              padding: EdgeInsets.all(20),
              child: Text(
                AppL10n.of(context).friendNoCalls,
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
                      Divider(height: 1, color: ReachlyColors.stroke),
                  ],
                ],
              ),
            ),
          SizedBox(height: 24),
          _BondMilestoneSection(
            friend: friend,
            unlocked: ref.watch(dataProvider).valueOrNull
                    ?.bondMilestones[friend.id] ??
                const <String>[],
          ),
          SizedBox(height: 24),
          PrimaryButton(
            label: friend.isCallable
                ? AppL10n.of(context).friendStartCall
                : '${friend.name} is offline',
            icon: Icons.videocam_rounded,
            onPressed: friend.isCallable
                ? () => context
                    .push(AppRoutes.callSetup('friend:${friend.id}'))
                : null,
          ),
          SizedBox(height: 12),
          SecondaryButton(
            label: AppL10n.of(context).appointCta,
            onPressed: () => _scheduleCall(context, ref, friend),
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: AppL10n.of(context).friendInvite,
                  onPressed: () =>
                      context.push('/friends/add', extra: 'invite:${friend.id}'),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: SecondaryButton(
                  label: AppL10n.of(context).friendReport,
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

  static String _daysLabel(AppL10n l10n, int? days) {
    if (days == null) return '—';
    if (days == 0) return l10n.friendToday;
    if (days == 1) return l10n.friendYesterday;
    return l10n.timeDaysAgo(days);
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
          SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: ReachlyColors.ink,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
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
            decoration: BoxDecoration(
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
          SizedBox(width: 12),
          Expanded(
            child: Text(
              entry.timeLabel,
              style: TextStyle(
                fontSize: 14,
                color: ReachlyColors.ink,
              ),
            ),
          ),
          Text(
            entry.durationLabel,
            style: TextStyle(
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

/// 约定一次通话（§13.5.4）。
///
/// 只做「发起」：真正的确认在对方设备上完成。这里给出发起失败的具体原因，
/// 而不是一句「操作失败」——用户需要知道是太近、名额满，还是当天已约过。
Future<void> _scheduleCall(
  BuildContext context,
  WidgetRef ref,
  Friend friend,
) async {
  final AppL10n l10n = AppL10n.of(context);
  final DateTime now = DateTime.now();
  final DateTime? day = await showDatePicker(
    context: context,
    initialDate: now.add(const Duration(hours: 2)),
    firstDate: now,
    lastDate: now.add(const Duration(days: 30)),
  );
  if (day == null || !context.mounted) return;
  final TimeOfDay? time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 2))),
  );
  if (time == null || !context.mounted) return;

  final DateTime start =
      DateTime(day.year, day.month, day.day, time.hour, time.minute);
  final ({AppointmentIssue issue, Appointment? appointment}) result =
      await ref.read(dataProvider.notifier).createAppointment(
            friend: friend,
            startAtUtc: start.toUtc(),
            durationMin: 30,
          );
  final AppointmentIssue issue = result.issue;
  if (!context.mounted) return;

  final String message = switch (issue) {
    AppointmentIssue.ok => l10n.appointCreated(
        TimeOfDay.fromDateTime(start).format(context),
      ),
    AppointmentIssue.tooSoon => l10n.appointErrSoon,
    AppointmentIssue.tooFar => l10n.appointErrFar,
    AppointmentIssue.tooMany => l10n.appointErrMany,
    AppointmentIssue.sameFriendToday => l10n.appointErrSameDay,
    AppointmentIssue.invalidTime => l10n.appointErrSoon,
  };
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );

  // 发起方自己的三个提醒（T-60 / T-10 / T0）。
  // 对方的提醒要等跨设备同步（Firestore）到位后才能排 —— 见技术交接附录。
  final Appointment? created = result.appointment;
  if (created == null) return;
  for (final int minutes in AppointmentRules.reminderOffsets) {
    final String body = switch (minutes) {
      60 => l10n.appointNotifHour,
      10 => l10n.appointNotifTen,
      _ => l10n.appointNotifNow,
    };
    await notif.NotificationService.instance.scheduleOnce(
      id: AppointmentRules.notificationIdFor(created.id, minutes),
      title: l10n.appointNotifTitle(friend.name),
      body: body,
      whenLocal: created.startAtLocal.subtract(Duration(minutes: minutes)),
    );
  }
}

/// 关系里程碑（§13.5.5）：每对好友各一套，解锁即永久保留。
///
/// 这里刻意不做成"成就墙"——那是账号级的。这一栏回答的是
/// 「我们俩一起走过多远」，所以未解锁的卡也显示名字与进度，而不是问号。
class _BondMilestoneSection extends StatelessWidget {
  const _BondMilestoneSection({required this.friend, required this.unlocked});

  final Friend friend;
  final List<String> unlocked;

  String _name(AppL10n l10n, BondMilestoneId id) => switch (id) {
        BondMilestoneId.firstCall => l10n.mFirstCall,
        BondMilestoneId.calls10 => l10n.mCalls10,
        BondMilestoneId.calls50 => l10n.mCalls50,
        BondMilestoneId.calls100 => l10n.mCalls100,
        BondMilestoneId.hours10 => l10n.mHours10,
        BondMilestoneId.hours50 => l10n.mHours50,
        BondMilestoneId.weeks4 => l10n.mWeeks4,
        BondMilestoneId.weeks12 => l10n.mWeeks12,
        BondMilestoneId.anniversary => l10n.mAnniversary,
        BondMilestoneId.soulBond => l10n.mSoulBond,
      };

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final DateTime now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              l10n.bondMilestones,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ReachlyColors.inkTertiary,
              ),
            ),
            Text(
              l10n.bondMilestonesCount(unlocked.length),
              style: const TextStyle(
                fontSize: 12,
                color: ReachlyColors.inkTertiary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: BondMilestones.all.map((BondMilestone m) {
            final bool done = unlocked.contains(m.id.name);
            final double progress =
                BondMilestones.progressOf(friend, m, now);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: done
                    ? ReachlyColors.primarySoft
                    : ReachlyColors.surface,
                borderRadius: BorderRadius.circular(ReachlyRadius.full),
                border: Border.all(
                  color: done ? ReachlyColors.primary : ReachlyColors.stroke,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    done ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
                    size: 13,
                    color: done
                        ? ReachlyColors.primary
                        : ReachlyColors.inkTertiary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    _name(l10n, m.id),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: done ? FontWeight.w600 : FontWeight.w400,
                      color: done
                          ? ReachlyColors.ink
                          : ReachlyColors.inkTertiary,
                    ),
                  ),
                  if (done) ...[
                    const SizedBox(width: 5),
                    Text(
                      '+${m.ember}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: ReachlyColors.amber,
                      ),
                    ),
                  ] else ...[
                    const SizedBox(width: 5),
                    Text(
                      '${(progress * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 11,
                        color: ReachlyColors.inkTertiary,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
