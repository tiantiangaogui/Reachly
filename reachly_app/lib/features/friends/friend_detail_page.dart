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

/// 用户个人页（p20）。
///
/// 原型未覆盖，按 `docs/ui-design-spec.md` 的关系档案要求实现：
/// Bond 进度、共同通话历史、快捷呼叫与举报入口。
///
/// 这一页**不要求好友关系**：从在线目录点进来的陌生人也要能看资料、
/// 发消息、直接呼叫。对方不在好友列表里时，路由会带上显示名与头像
/// （[knownName] / [knownAvatar]），页面用它们兜底构造一份临时资料，
/// 并把 Bond 进度、通话历史这些"关系区块"整段藏起来 —— 那是好友才有的东西。
class FriendDetailPage extends ConsumerWidget {
  const FriendDetailPage({
    super.key,
    required this.friendId,
    this.knownName = '',
    this.knownAvatar = '',
  });

  final String friendId;

  /// 非好友时由路由带上来的资料；好友用不到。
  final String knownName;
  final String knownAvatar;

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
            final Friend? known = data.friendById(friendId);
            if (known != null) {
              return _Body(data: data, friend: known, isFriend: true);
            }
            // 不是好友 → 用路由带上来的名字/头像临时成页。
            // id 为空说明链接本身坏的，这时才真的没东西可显示。
            if (friendId.isEmpty) {
              return EmptyState(
                icon: Icons.person_off_outlined,
                title: AppL10n.of(context).friendGoneTitle,
                subtitle: AppL10n.of(context).friendMaybeRemoved,
              );
            }
            return _Body(
              data: data,
              friend: Friend.guest(
                id: friendId,
                name: knownName.isEmpty ? friendId : knownName,
                avatarUrl: knownAvatar,
              ),
              isFriend: false,
            );
          },
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.data,
    required this.friend,
    required this.isFriend,
  });

  final ReachlyData data;
  final Friend friend;

  /// 对方是否在好友列表里。false 时整段隐藏关系区块（Bond、通话历史、里程碑）。
  final bool isFriend;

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
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CoverHeader(friend: friend, bondColor: bondColor),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ReachlySpacing.page,
              14,
              ReachlySpacing.page,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Column(
                    children: [
                      Text(
                        friend.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: ReachlyColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _StatusPill(
                        label: friend.statusLabelOf(AppL10n.of(context)),
                        // guest 一定来自在线目录（5 分钟内有过心跳），
                        // 但没有 activeSlots，isAvailableNow 会判成 false ——
                        // 单看那个判据会把一个刚上线的人显示成"不在"。
                        online:
                            friend.isGuest ||
                            friend.isAvailableNow(DateTime.now()),
                      ),
                      if (friend.tags.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final String tag in friend.tags.take(4))
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: ReachlyColors.surfaceAlt,
                                  borderRadius: BorderRadius.circular(
                                    ReachlyRadius.full,
                                  ),
                                ),
                                child: Text(
                                  tag,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: ReachlyColors.inkSecondary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (isFriend) ...[
                  _StatsCard(
                    bond: friend.bondScore,
                    calls: callsWith,
                    days: friend.firstCallAt == null
                        ? null
                        : DateTime.now().difference(friend.firstCallAt!).inDays,
                    bondColor: bondColor,
                  ),
                  const SizedBox(height: 14),
                ],
                Row(
                  children: [
                    Expanded(
                      child: _ProfileAction(
                        label: AppL10n.of(context).actionMessage,
                        icon: Icons.chat_rounded,
                        filled: true,
                        onTap: () => context.push(
                          AppRoutes.chat(
                            friend.id,
                            name: friend.name,
                            avatar: friend.avatarUrl,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ProfileAction(
                        label: AppL10n.of(context).actionCall,
                        icon: Icons.call_outlined,
                        filled: false,
                        // 通话不看好友关系、也不看在不在线：点了就拨。
                        // 对方没接是通话结果，不该由按钮提前替人决定。
                        onTap: () => context.push(
                          AppRoutes.callSetup(
                            'friend:${friend.id}',
                            name: friend.name,
                            avatar: friend.avatarUrl,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                // 以下整段都是「关系档案」，只有好友才有。
                // 陌生人不该看到 Bond 0 / 0 calls —— 那读起来像认识很久却
                // 毫无往来，而真实情况是根本不认识。
                if (isFriend) ...[
                  const SizedBox(height: 18),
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
                              style: const TextStyle(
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
                                  : '$callsWith / $nextTierCalls',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: ReachlyColors.inkSecondary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        GradientBar(
                          progress: bondProgress,
                          gradient: LinearGradient(
                            colors: [
                              bondColor.withValues(alpha: 0.6),
                              bondColor,
                            ],
                          ),
                          height: 6,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          remaining == 0
                              ? AppL10n.of(context).friendMaxBond
                              : AppL10n.of(context).friendNextBond(remaining),
                          style: const TextStyle(
                            fontSize: 12,
                            color: ReachlyColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SectionLabel(AppL10n.of(context).friendRecentCalls),
                  const SizedBox(height: 12),
                  if (history.isEmpty)
                    ReachlyCard(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        AppL10n.of(context).friendNoCalls,
                        style: const TextStyle(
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
                              const Divider(
                                height: 1,
                                color: ReachlyColors.stroke,
                              ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                  _BondMilestoneSection(
                    friend: friend,
                    unlocked:
                        ref
                            .watch(dataProvider)
                            .valueOrNull
                            ?.bondMilestones[friend.id] ??
                        const <String>[],
                  ),
                  const SizedBox(height: 24),
                  SecondaryButton(
                    label: AppL10n.of(context).appointCta,
                    onPressed: () => _scheduleCall(context, ref, friend),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    // 「邀请」是给已有好友的（分享邀请码拉新）；对面还不是
                    // 好友时这一颗没有意义，只留举报。
                    if (isFriend) ...[
                      Expanded(
                        child: SecondaryButton(
                          label: AppL10n.of(context).friendInvite,
                          onPressed: () => context.push(
                            '/friends/add',
                            extra: 'invite:${friend.id}',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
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
          ),
        ],
      ),
    );
  }
}

/// 封面头图 + 叠压头像。
///
/// 头图用**浅暖渐变**（`primarySoft → flameStart`），不是饱和橙：
/// 设计稿的封面是淡桃色，头像压在上面时不能抢人像的注意力。
/// 头像直径 96，圆心正好落在头图下沿，形成叠压。
class _CoverHeader extends StatelessWidget {
  const _CoverHeader({required this.friend, required this.bondColor});

  final Friend friend;
  final Color bondColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 178,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            height: 132,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [ReachlyColors.primarySoft, ReachlyColors.flameStart],
              ),
            ),
          ),
          Positioned(
            top: 8,
            left: ReachlySpacing.page,
            right: ReachlySpacing.page,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CircleIconButton(
                  icon: Icons.arrow_back,
                  semanticLabel: AppL10n.of(context).commonBack,
                  onTap: () => context.pop(),
                ),
                CircleIconButton(
                  icon: Icons.more_horiz,
                  semanticLabel: AppL10n.of(context).friendReport,
                  onTap: () => context.push(
                    AppRoutes.report(id: friend.id, name: friend.name),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Center(
              child: ReachlyAvatar(
                url: friend.avatarUrl,
                size: 96,
                borderColor: ReachlyColors.surface,
                borderWidth: 4,
                statusColor:
                    friend.isGuest || friend.isAvailableNow(DateTime.now())
                    ? ReachlyColors.secondary
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 个人页的两颗主按钮：等高、等宽、圆角 26。
///
/// 设计稿里 Message 与 Call 是**同宽**的（不是 3:2）——
/// 两颗都是主动作，谁更宽就是在暗示「哪个更重要」，而这里没有这个含义。
class _ProfileAction extends StatelessWidget {
  const _ProfileAction({
    required this.label,
    required this.icon,
    required this.filled,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final Color fg = filled
        ? Colors.white
        : (enabled ? ReachlyColors.ink : ReachlyColors.inkTertiary);

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: SizedBox(
        height: 52,
        child: Material(
          color: filled
              ? (enabled ? ReachlyColors.primary : ReachlyColors.stroke)
              : ReachlyColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
            side: filled
                ? BorderSide.none
                : const BorderSide(color: ReachlyColors.stroke),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
            onTap: onTap,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 19, color: fg),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 在线状态胶囊。
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.online});

  final String label;
  final bool online;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: ReachlyColors.surface,
        borderRadius: BorderRadius.circular(ReachlyRadius.full),
        border: Border.all(color: ReachlyColors.stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: online
                  ? ReachlyColors.secondary
                  : ReachlyColors.inkTertiary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: ReachlyColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bond / Calls / Days 三格统计卡。
class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.bond,
    required this.calls,
    required this.days,
    required this.bondColor,
  });

  final int bond;
  final int calls;
  final int? days;
  final Color bondColor;

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    return ReachlyCard(
      radius: ReachlyRadius.lg,
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: _StatCell(
              value: '$bond',
              label: l10n.statBond,
              valueColor: bondColor,
            ),
          ),
          const _StatDivider(),
          Expanded(
            child: _StatCell(value: '$calls', label: l10n.friendCallsTogether),
          ),
          const _StatDivider(),
          Expanded(
            child: _StatCell(
              value: days == null ? '—' : '$days',
              label: l10n.statDays,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 30, color: ReachlyColors.stroke);
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.value, required this.label, this.valueColor});

  final String value;
  final String label;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: valueColor ?? ReachlyColors.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11,
            color: ReachlyColors.inkTertiary,
          ),
        ),
      ],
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
              style: TextStyle(fontSize: 14, color: ReachlyColors.ink),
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

  final DateTime start = DateTime(
    day.year,
    day.month,
    day.day,
    time.hour,
    time.minute,
  );
  final ({AppointmentIssue issue, Appointment? appointment}) result = await ref
      .read(dataProvider.notifier)
      .createAppointment(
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
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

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
            final double progress = BondMilestones.progressOf(friend, m, now);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: done ? ReachlyColors.primarySoft : ReachlyColors.surface,
                borderRadius: BorderRadius.circular(ReachlyRadius.full),
                border: Border.all(
                  color: done ? ReachlyColors.primary : ReachlyColors.stroke,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    done
                        ? Icons.check_circle_rounded
                        : Icons.lock_outline_rounded,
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
