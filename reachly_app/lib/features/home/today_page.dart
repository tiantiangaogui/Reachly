import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import '../../core/models/friend.dart';
import '../../core/models/call_record.dart';
import '../../core/models/appointment.dart';
import '../../core/models/local_chat.dart';
import '../../core/models/quest.dart';
import '../../core/models/weekly_challenge.dart';
import '../../core/utils/quest_judge.dart';
import '../../core/models/talk_next_note.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/repository/reachly_store.dart';
import '../chat/chat_controller.dart';
import '../onboarding/identity_gate.dart';

/// 今日首页（p10）。
///
/// 视觉还原 `design-prototype/src/pages/Today.tsx`，数据接本地仓库
/// （阶段 2 换 Firestore 后本页无需改动）。
class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ReachlyData> async = ref.watch(dataProvider);

    return IdentityGate(
      child: Scaffold(
        backgroundColor: ReachlyColors.background,
        body: SafeArea(
          bottom: false,
          child: async.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: ReachlyColors.primary),
            ),
            error: (_, _) => EmptyState(
              icon: Icons.cloud_off_rounded,
              title: AppL10n.of(context).todayLoadErrorTitle,
              subtitle: AppL10n.of(context).todayLoadErrorBody,
            ),
            data: (data) => _TodayBody(data: data),
          ),
        ),
      ),
    );
  }
}

class _TodayBody extends ConsumerWidget {
  const _TodayBody({required this.data});

  final ReachlyData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Quest? main = data.mainQuest;
    // 只取**未完成**的副任务：首页是待办区，做完的立刻让位给下一条。
    // （任务页用 `sideQuests`，那里保留已完成项，是另一套口径。）
    final List<Quest> sides = data.todaySideQuests;
    final List<Friend> friends = data.friendsByBond.take(3).toList();
    final String name = ref.watch(sessionProvider).displayName;

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          ReachlySpacing.page,
          8,
          ReachlySpacing.page,
          24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _GreetingRow(
              name: name.isEmpty ? 'there' : name,
              streak: data.stats.streakDays,
              level: data.level,
            ),
            SizedBox(height: 20),
            if (main != null)
              FloatUp(
                child: _MainQuestCard(quest: main, data: data),
              )
            else
              _AllClearCard(),
            SizedBox(height: 12),
            for (final Quest q in sides)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FloatUp(
                  delay: Duration(milliseconds: 80),
                  child: _SideQuestRow(quest: q, data: data),
                ),
              ),
            SizedBox(height: 12),
            _FriendsToCall(friends: friends),
            SizedBox(height: 12),
            _RecentChatStrip(),
            SizedBox(height: 24),
            _TalkAboutNext(friends: data.friends),
            if (data.nextAppointment != null) ...[
              SizedBox(height: 24),
              _AppointmentStrip(appointment: data.nextAppointment!),
            ],
            if (data.challenge != null) ...[
              SizedBox(height: 24),
              _WeeklyChallengeCard(data: data),
            ],
            SizedBox(height: 24),
            _ProgressCard(data: data),
          ],
        ),
      ),
    );
  }
}

/// 「下次聊聊」—— 给下一次通话准备的短话题小抄（只本地）。
class _TalkAboutNext extends ConsumerWidget {
  const _TalkAboutNext({required this.friends});

  final List<Friend> friends;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<TalkNextNote> notes = ref.watch(talkNextProvider);
    final bool atLimit = notes.length >= ReachlyStore.talkNextNotesLimit;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                AppL10n.of(context).todayTalkAboutNext,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
            ),
            GestureDetector(
              onTap: atLimit
                  ? null
                  : () => _openEditor(context, ref, friends: friends),
              child: Text(
                atLimit
                    ? AppL10n.of(context).todayFull
                    : AppL10n.of(context).todayAdd,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: atLimit
                      ? ReachlyColors.inkTertiary
                      : ReachlyColors.primary,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 4),
        Text(
          AppL10n.of(context).todayJotTopic,
          style: TextStyle(fontSize: 13, color: ReachlyColors.inkSecondary),
        ),
        SizedBox(height: 12),
        if (notes.isEmpty)
          ReachlyCard(
            padding: const EdgeInsets.all(20),
            onTap: () => _openEditor(context, ref, friends: friends),
            child: Row(
              children: [
                Icon(
                  Icons.chat_rounded,
                  size: 20,
                  color: ReachlyColors.primary,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    AppL10n.of(context).todayAddSomething,
                    style: TextStyle(
                      fontSize: 14,
                      color: ReachlyColors.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          for (final TalkNextNote note in notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _TalkNextRow(
                note: note,
                onEdit: () =>
                    _openEditor(context, ref, friends: friends, existing: note),
                onDelete: () =>
                    ref.read(talkNextProvider.notifier).remove(note.id),
              ),
            ),
      ],
    );
  }
}

class _TalkNextRow extends StatelessWidget {
  const _TalkNextRow({
    required this.note,
    required this.onEdit,
    required this.onDelete,
  });

  final TalkNextNote note;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return ReachlyCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      onTap: onEdit,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.bookmark_border_rounded,
              size: 18,
              color: ReachlyColors.primary,
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (note.hasFriend) ...[
                  Text(
                    note.friendName.isEmpty
                        ? AppL10n.of(context).todayAFriend
                        : note.friendName,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: ReachlyColors.primary,
                    ),
                  ),
                  SizedBox(height: 2),
                ],
                Text(
                  note.text,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: ReachlyColors.ink,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: AppL10n.of(context).todayRemove,
            onPressed: onDelete,
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: ReachlyColors.inkTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _openEditor(
  BuildContext context,
  WidgetRef ref, {
  required List<Friend> friends,
  TalkNextNote? existing,
}) async {
  final _TalkNextDraft? draft = await showModalBottomSheet<_TalkNextDraft>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: ReachlyColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (BuildContext ctx) {
      return _TalkNextEditorSheet(friends: friends, existing: existing);
    },
  );

  if (draft == null || !context.mounted) return;

  final TalkNextNotifier notifier = ref.read(talkNextProvider.notifier);
  if (existing == null) {
    final bool ok = await notifier.add(
      text: draft.text,
      friendId: draft.friendId,
      friendName: draft.friendName,
    );
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppL10n.of(context).todayLimitReached)),
      );
    }
  } else {
    await notifier.updateNote(
      existing.id,
      text: draft.text,
      friendId: draft.friendId,
      friendName: draft.friendName,
    );
  }
}

class _TalkNextDraft {
  _TalkNextDraft({
    required this.text,
    required this.friendId,
    required this.friendName,
  });

  final String text;
  final String friendId;
  final String friendName;
}

/// 自管 TextEditingController，避免弹层关掉动画未结束就 dispose 触发断言。
class _TalkNextEditorSheet extends StatefulWidget {
  const _TalkNextEditorSheet({required this.friends, this.existing});

  final List<Friend> friends;
  final TalkNextNote? existing;

  @override
  State<_TalkNextEditorSheet> createState() => _TalkNextEditorSheetState();
}

class _TalkNextEditorSheetState extends State<_TalkNextEditorSheet> {
  late final TextEditingController _controller;
  late String _friendId;
  late String _friendName;

  @override
  void initState() {
    super.initState();
    final TalkNextNote? existing = widget.existing;
    _controller = TextEditingController(text: existing?.text ?? '');
    _friendId = existing?.friendId ?? '';
    _friendName = existing?.friendName ?? '';
    if (_friendId.isNotEmpty &&
        !widget.friends.any((Friend f) => f.id == _friendId)) {
      _friendId = '';
      _friendName = '';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _selectFriend(String id, String name) {
    setState(() {
      _friendId = id;
      _friendName = name;
    });
  }

  void _submit() {
    final String text = _controller.text.trim();
    if (text.isEmpty) return;
    Navigator.of(context).pop(
      _TalkNextDraft(text: text, friendId: _friendId, friendName: _friendName),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return AnimatedPadding(
      duration: Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            ReachlySpacing.page,
            16,
            ReachlySpacing.page,
            20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ReachlyColors.stroke,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              SizedBox(height: 16),
              Text(
                widget.existing == null
                    ? AppL10n.of(context).todayAddTopic
                    : AppL10n.of(context).todayEditTopic,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              SizedBox(height: 4),
              Text(
                AppL10n.of(context).todayTopicPrompt,
                style: TextStyle(
                  fontSize: 13,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              SizedBox(height: 14),
              TextField(
                controller: _controller,
                autofocus: true,
                maxLength: TalkNextNotifier.maxTextLength,
                maxLines: 3,
                minLines: 2,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: AppL10n.of(context).todayTopicHint,
                  filled: true,
                  fillColor: ReachlyColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(ReachlyRadius.md),
                    borderSide: BorderSide(color: ReachlyColors.stroke),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(ReachlyRadius.md),
                    borderSide: BorderSide(color: ReachlyColors.stroke),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(ReachlyRadius.md),
                    borderSide: BorderSide(color: ReachlyColors.primary),
                  ),
                ),
              ),
              if (widget.friends.isNotEmpty) ...[
                SizedBox(height: 4),
                Text(
                  AppL10n.of(context).todayForOptional,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
                SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(AppL10n.of(context).todayAnyone),
                      selected: _friendId.isEmpty,
                      onSelected: (_) => _selectFriend('', ''),
                    ),
                    for (final Friend f in widget.friends)
                      ChoiceChip(
                        label: Text(f.name),
                        selected: _friendId == f.id,
                        onSelected: (_) => _selectFriend(f.id, f.name),
                      ),
                  ],
                ),
              ],
              SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: ReachlyColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ReachlyRadius.full),
                    ),
                  ),
                  child: Text(
                    widget.existing == null
                        ? AppL10n.of(context).todaySave
                        : AppL10n.of(context).todayUpdate,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GreetingRow extends StatelessWidget {
  const _GreetingRow({
    required this.name,
    required this.streak,
    required this.level,
  });

  final String name;
  final int streak;
  final int level;

  String _greetingOf(BuildContext context) {
    final int h = DateTime.now().hour;
    if (h < 12) return AppL10n.of(context).todayGreetingMorning;
    if (h < 18) return AppL10n.of(context).todayGreetingAfternoon;
    return AppL10n.of(context).todayGreetingEvening;
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _greetingOf(context),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: ReachlyColors.inkSecondary,
              ),
            ),
            Text(
              '$name 👋',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: ReachlyColors.ink,
                height: 1.2,
              ),
            ),
          ],
        ),
        Row(
          children: [
            // 连击条**常驻**：0 天也显示（灰态）。
            //
            // 之前是 `if (streak > 0)` —— 新用户永远看不到这个控件的存在，
            // 也就不知道「连击」是这套产品的主线。缺省可见比缺省隐藏好：
            // 灰 0 是一个"还没开始"的入口，空白则什么都不是。
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                gradient: streak > 0
                    ? LinearGradient(
                        colors: [
                          ReachlyColors.flameStart,
                          ReachlyColors.primary,
                        ],
                      )
                    : null,
                color: streak > 0 ? null : ReachlyColors.surface,
                border: streak > 0
                    ? null
                    : Border.all(color: ReachlyColors.stroke),
                borderRadius: BorderRadius.circular(ReachlyRadius.full),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.local_fire_department,
                    color: streak > 0
                        ? Colors.white
                        : ReachlyColors.inkTertiary,
                    size: 14,
                  ),
                  SizedBox(width: 2),
                  Text(
                    '$streak',
                    style: TextStyle(
                      color: streak > 0
                          ? Colors.white
                          : ReachlyColors.inkTertiary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  // 第 7 天起才有加成，把倍数直接写在连击条上（§13.5.2）
                  if (QuestRules.multiplierForStreak(streak) > 1.0)
                    Text(
                      ' · ${QuestRules.multiplierForStreak(streak).toStringAsFixed(1)}×',
                      style: TextStyle(
                        color: streak > 0
                            ? Colors.white
                            : ReachlyColors.inkTertiary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: ReachlyColors.surface,
                border: Border.all(color: ReachlyColors.stroke),
                borderRadius: BorderRadius.circular(ReachlyRadius.full),
              ),
              child: Text(
                'Lv $level',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 任务卡上的奖励：有加成时显示「+15 Ember · 1.5×」，否则「+10 Ember」。
///
/// 数值必须与结算一致（§13.5.2）：只对 daily 任务乘倍数，展示与实发同源。
String _questRewardLabel(BuildContext context, Quest quest, int streakDays) {
  final RewardOutcome r = QuestJudge.previewReward(quest, streakDays);
  final String ember = '+${r.totalEmber} Ember';
  return r.hasStreakBonus ? '$ember · ${r.streakBonusLabel}' : ember;
}

class _MainQuestCard extends StatelessWidget {
  const _MainQuestCard({required this.quest, required this.data});

  final Quest quest;
  final ReachlyData data;

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final bool done = data.completedCount(quest) > 0;
    final double multiplier = QuestRules.multiplierForStreak(
      data.stats.streakDays,
    );

    // 进度条只对「累计时长」型任务有意义：单次任务没有中间态，
    // 次数型累计（打够 3 个人）用分钟当单位会读成笑话。
    final AccumulateRule? acc = quest.accumulate;
    final bool showProgress = acc != null && acc.isDuration;
    final int doneSec = data.accumulatedFor(quest);
    final int targetSec = acc?.target ?? 0;
    final double progress = targetSec <= 0
        ? 0
        : (doneSec / targetSec).clamp(0.0, 1.0);

    return ReachlyCard(
      radius: ReachlyRadius.lg,
      padding: const EdgeInsets.all(ReachlySpacing.xl),
      onTap: () => context.push('/quests'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: SectionLabel(l10n.todayMainQuestLabel)),
              if (multiplier > 1)
                Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department,
                      size: 13,
                      color: ReachlyColors.primary,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '${multiplier.toStringAsFixed(1)}×',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.primary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            questTitleOf(l10n, quest.questId, quest.title),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              height: 1.3,
              color: ReachlyColors.ink,
              decoration: done ? TextDecoration.lineThrough : null,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            quest.subtitleOf(l10n),
            style: const TextStyle(
              fontSize: 13,
              color: ReachlyColors.inkSecondary,
            ),
          ),
          if (showProgress) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(ReachlyRadius.full),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: ReachlyColors.surfaceAlt,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  ReachlyColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.todayProgressMinutes(doneSec ~/ 60, targetSec ~/ 60),
              style: const TextStyle(
                fontSize: 11,
                color: ReachlyColors.inkTertiary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              _RewardChip(
                label: _questRewardLabel(context, quest, data.stats.streakDays),
                background: ReachlyColors.primarySoft,
                foreground: ReachlyColors.primary,
              ),
              const SizedBox(width: 8),
              _RewardChip(
                label: '+${quest.rewardXp} XP',
                background: ReachlyColors.surfaceAlt,
                foreground: ReachlyColors.inkSecondary,
              ),
            ],
          ),
          if (!done) ...[
            const SizedBox(height: 14),
            PrimaryButton(
              label: l10n.callNow,
              height: 48,
              icon: Icons.videocam_rounded,
              onPressed: () =>
                  context.push(AppRoutes.callSetup('quest:${quest.questId}')),
            ),
          ],
        ],
      ),
    );
  }
}

class _RewardChip extends StatelessWidget {
  const _RewardChip({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(ReachlyRadius.full),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}

/// 最近一条私信的单行入口。
///
/// 1.2.0 没有会话列表，首页这一条是回到上次对话的最短路径。
/// 没有聊过就整条不出现 —— 不拿假数据占位。
class _RecentChatStrip extends ConsumerWidget {
  const _RecentChatStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LocalChat? recent = ref.watch(recentChatProvider).valueOrNull;
    if (recent == null) return const SizedBox.shrink();

    final Friend? friend = ref
        .watch(dataProvider)
        .valueOrNull
        ?.friendById(recent.friendId);
    if (friend == null) return const SizedBox.shrink();

    final AppL10n l10n = AppL10n.of(context);
    final String preview = recent.kind == LocalChatKind.image
        ? l10n.chatImageLabel
        : recent.text;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(ReachlyRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(ReachlyRadius.md),
        onTap: () => context.push(AppRoutes.chat(friend.id)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: ReachlyColors.surface,
            borderRadius: BorderRadius.circular(ReachlyRadius.md),
            border: Border.all(color: ReachlyColors.stroke),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.chat_rounded,
                size: 18,
                color: ReachlyColors.inkSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${friend.name}  ',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: ReachlyColors.ink,
                        ),
                      ),
                      TextSpan(
                        text: preview,
                        style: const TextStyle(
                          fontSize: 13,
                          color: ReachlyColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: ReachlyColors.inkTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideQuestRow extends StatelessWidget {
  const _SideQuestRow({required this.quest, required this.data});

  final Quest quest;
  final ReachlyData data;

  @override
  Widget build(BuildContext context) {
    final bool done = data.completedCount(quest) > 0;

    return ReachlyCard(
      padding: const EdgeInsets.all(ReachlySpacing.lg),
      // 副任务行同样要能点进任务列表。理由与 `_AllClearCard` 一致：
      // 整个任务区应当**是同一个入口**。只给其中一张卡加上 onTap 的话，
      // 用户点在旁边一条任务上没有反应 —— 看起来就像「点了没用」。
      onTap: () => context.push('/quests'),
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
              done ? Icons.check_rounded : Icons.today_rounded,
              color: done ? ReachlyColors.secondary : ReachlyColors.primary,
              size: 20,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  questTitleOf(AppL10n.of(context), quest.questId, quest.title),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.ink,
                  ),
                ),
                Text(
                  quest.subtitleOf(AppL10n.of(context)),
                  style: TextStyle(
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
            labelStyle: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: ReachlyColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _AllClearCard extends StatelessWidget {
  const _AllClearCard();

  @override
  Widget build(BuildContext context) {
    // ⚠️ 这张卡**必须也能点进任务列表**。
    //
    // 它是「主卡只取未完成」那次改动的副作用：以前 `mainQuest` 取「今天的第一条」，
    // 不管做完没有都返回一条，所以首页顶部**永远是 `_MainQuestCard`**
    // （那张卡有 `onTap`），`_AllClearCard` 实际只在任务池为空时才会出现 ——
    // 几乎见不到。改成「取第一条未完成」之后，今天全做完时就真的会切到这张卡，
    // 而它当时没有 `onTap` ⇒ 用户看到的是「顶部的任务点不进去了」。
    //
    // 所以：任务区**顶部无论展示哪一种卡，都必须是任务列表的入口**。
    // 顺带加一个 chevron：能点但看不出来能点，和不给点是同一个体验问题。
    return ReachlyCard(
      radius: ReachlyRadius.lg,
      padding: const EdgeInsets.all(ReachlySpacing.xl),
      onTap: () => context.push('/quests'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SectionLabel(AppL10n.of(context).todayMainQuestLabel),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: ReachlyColors.inkTertiary,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                size: 18,
                color: ReachlyColors.secondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  AppL10n.of(context).todayAllClear,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            AppL10n.of(context).todayQuestsRefresh,
            style: const TextStyle(
              fontSize: 13,
              color: ReachlyColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FriendsToCall extends StatelessWidget {
  const _FriendsToCall({required this.friends});

  final List<Friend> friends;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              AppL10n.of(context).todayFriendsToCall,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: ReachlyColors.ink,
              ),
            ),
            GestureDetector(
              onTap: () => context.go('/friends'),
              child: Text(
                AppL10n.of(context).todaySeeAll,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.primary,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12),
        if (friends.isEmpty)
          ReachlyCard(
            padding: const EdgeInsets.all(20),
            child: Text(
              AppL10n.of(context).todayAddFriendEmpty,
              style: TextStyle(fontSize: 14, color: ReachlyColors.inkSecondary),
            ),
          )
        else
          for (final Friend f in friends)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _FriendCard(friend: f),
            ),
      ],
    );
  }
}

class _FriendCard extends StatelessWidget {
  const _FriendCard({required this.friend});

  final Friend friend;

  @override
  Widget build(BuildContext context) {
    final Color dot = switch (friend.status) {
      PresenceStatus.online => ReachlyColors.secondary,
      PresenceStatus.available => ReachlyColors.amber,
      PresenceStatus.offline => ReachlyColors.inkTertiary,
    };
    final Color bondColor = Color(BondRules.colorFor(friend.bondLevel));

    return ReachlyCard(
      radius: ReachlyRadius.lg,
      padding: const EdgeInsets.all(14),
      onTap: () => context.push(AppRoutes.friendDetail(friend.id)),
      child: Row(
        children: [
          ReachlyAvatar(url: friend.avatarUrl, size: 48, statusColor: dot),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        friend.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: ReachlyColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    BondBadge(
                      label: friend.bondLabelOf(AppL10n.of(context)),
                      color: bondColor,
                      soft: true,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  friend.statusLabelOf(AppL10n.of(context)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: AppL10n.of(context).actionCall,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Material(
                // 恒为品牌橙：离线也照拨，不再用灰底暗示「不可用」。
                color: ReachlyColors.primary,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => context.push(
                    AppRoutes.callSetup(
                      'friend:${friend.id}',
                      name: friend.name,
                      avatar: friend.avatarUrl,
                    ),
                  ),
                  child: const Icon(
                    Icons.videocam_rounded,
                    size: 19,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.data});

  final ReachlyData data;

  @override
  Widget build(BuildContext context) {
    final int weeklyTotal = data.weeklyQuests.length;
    final int weeklyDone = data.weeklyCompleted;
    final Quest? monthly = data.monthlyQuest;
    final int accumulated = monthly == null ? 0 : data.accumulatedFor(monthly);
    final int monthlyTarget = monthly?.accumulate?.displayTarget ?? 0;
    final double monthlyProgress = monthlyTarget == 0
        ? 0
        : (accumulated ~/ 60) / monthlyTarget;

    return ReachlyCard(
      padding: const EdgeInsets.all(ReachlySpacing.lg),
      onTap: () => context.push('/quests'),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppL10n.of(context).todayWeeklyProgress,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              Text(
                '$weeklyDone / $weeklyTotal',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          GradientBar(
            progress: weeklyTotal == 0 ? 0 : weeklyDone / weeklyTotal,
            color: ReachlyColors.primary,
            height: 6,
          ),
          SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                monthly == null
                    ? AppL10n.of(context).todayMonthlyChallenge
                    : '${AppL10n.of(context).todayMonthlyPrefix}: ${questTitleOf(AppL10n.of(context), monthly.questId, monthly.title)}',
                style: TextStyle(
                  fontSize: 12,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              Text(
                monthly == null
                    ? '—'
                    : '${accumulated ~/ 60}/$monthlyTarget ${AppL10n.of(context).questMinUnit}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          GradientBar(
            progress: monthlyProgress,
            color: ReachlyColors.amber,
            height: 4,
          ),
        ],
      ),
    );
  }
}

/// 本周挑战卡（§13.5.1）。
///
/// 只在这里「聚拢」既有周任务的完成度，不新增任务；3/3 才出现领取按钮，
/// 领过之后变成「奖励已领取」，不会再出现第二次。
class _WeeklyChallengeCard extends ConsumerWidget {
  const _WeeklyChallengeCard({required this.data});

  final ReachlyData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppL10n l10n = AppL10n.of(context);
    final WeeklyChallenge c = data.challenge!;
    final int done = data.challengeCompletedCount;
    final int total = c.questIds.length;
    final int daysLeft =
        c.endsAt.difference(DateTime.now()).inDays +
        (c.endsAt.difference(DateTime.now()).inHours % 24 > 0 ? 1 : 0);
    final String theme = switch (c.themeId) {
      'reconnect' => l10n.wcThemeReconnect,
      'deep_talk' => l10n.wcThemeDeepTalk,
      'family' => l10n.wcThemeFamily,
      'new_people' => l10n.wcThemeNewPeople,
      _ => c.themeId,
    };

    return ReachlyCard(
      padding: const EdgeInsets.all(ReachlySpacing.lg),
      onTap: () => context.push('/quests'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.wcTitle,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.inkTertiary,
                ),
              ),
              Text(
                done >= total ? l10n.wcClaimed : l10n.wcDaysLeft(daysLeft),
                style: const TextStyle(
                  fontSize: 12,
                  color: ReachlyColors.inkTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            theme,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: ReachlyColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(ReachlyRadius.full),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : done / total,
                    minHeight: 6,
                    backgroundColor: ReachlyColors.stroke,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      ReachlyColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$done/$total',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
            ],
          ),
          if (data.challengeReadyToClaim) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(
                label: '${l10n.wcClaimCta} · +${c.bonusEmber} Ember',
                height: 40,
                onPressed: () async {
                  final bool ok = await ref
                      .read(dataProvider.notifier)
                      .claimChallengeBonus();
                  if (!ok || !context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '+${c.bonusEmber} Ember · +${c.bonusXp} XP',
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 最近一个预约（§13.5.4）。只在有未完成预约时出现。
class _AppointmentStrip extends StatelessWidget {
  const _AppointmentStrip({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final DateTime local = appointment.startAtLocal;
    final DateTime now = DateTime.now();
    final bool today =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    final String day = today ? l10n.questsToday : '${local.month}/${local.day}';
    final String time = TimeOfDay.fromDateTime(local).format(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: ReachlyColors.primarySoft,
        borderRadius: BorderRadius.circular(ReachlyRadius.lg),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.event_available_rounded,
            size: 18,
            color: ReachlyColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$day $time · ${appointment.inviteeName}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  appointment.status == AppointmentStatus.pending
                      ? l10n.appointPending
                      : l10n.appointUpcoming,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
