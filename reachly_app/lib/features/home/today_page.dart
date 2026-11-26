import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../core/models/friend.dart';
import '../../core/models/quest.dart';
import '../../core/models/talk_next_note.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/repository/reachly_store.dart';

/// 今日首页（p10）。
///
/// 视觉还原 `design-prototype/src/pages/Today.tsx`，数据接本地仓库
/// （阶段 2 换 Firestore 后本页无需改动）。
class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ReachlyData> async = ref.watch(dataProvider);

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: ReachlyColors.primary),
          ),
          error: (_, _) => const EmptyState(
            icon: Icons.cloud_off_rounded,
            title: "Couldn't load your day",
            subtitle: 'Check your connection and try again.',
          ),
          data: (data) => _TodayBody(data: data),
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
            ReachlySpacing.page, 8, ReachlySpacing.page, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _GreetingRow(
              name: name.isEmpty ? 'there' : name,
              streak: data.stats.streakDays,
              level: data.level,
            ),
            const SizedBox(height: 20),
            if (main != null)
              FloatUp(child: _MainQuestCard(quest: main, data: data))
            else
              const _AllClearCard(),
            const SizedBox(height: 12),
            for (final Quest q in sides)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FloatUp(
                  delay: const Duration(milliseconds: 80),
                  child: _SideQuestRow(quest: q, data: data),
                ),
              ),
            const SizedBox(height: 12),
            _FriendsToCall(friends: friends),
            const SizedBox(height: 24),
            _TalkAboutNext(friends: data.friends),
            const SizedBox(height: 24),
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
            const Expanded(
              child: Text(
                'Talk about next',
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
                atLimit ? 'Full' : 'Add',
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
        const SizedBox(height: 4),
        const Text(
          'Jot a topic for your next call.',
          style: TextStyle(
            fontSize: 13,
            color: ReachlyColors.inkSecondary,
          ),
        ),
        const SizedBox(height: 12),
        if (notes.isEmpty)
          ReachlyCard(
            padding: const EdgeInsets.all(20),
            onTap: () => _openEditor(context, ref, friends: friends),
            child: const Row(
              children: [
                Icon(Icons.chat_bubble_outline_rounded,
                    size: 20, color: ReachlyColors.primary),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Add something you want to remember next time.',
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
                onEdit: () => _openEditor(
                  context,
                  ref,
                  friends: friends,
                  existing: note,
                ),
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
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.bookmark_border_rounded,
                size: 18, color: ReachlyColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (note.hasFriend) ...[
                  Text(
                    note.friendName.isEmpty ? 'A friend' : note.friendName,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: ReachlyColors.primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  note.text,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: ReachlyColors.ink,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            onPressed: onDelete,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded,
                size: 18, color: ReachlyColors.inkTertiary),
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
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (BuildContext ctx) {
      return _TalkNextEditorSheet(
        friends: friends,
        existing: existing,
      );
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
        const SnackBar(
          content: Text('You can keep up to 8 topics on Today.'),
        ),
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
  const _TalkNextDraft({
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
  const _TalkNextEditorSheet({
    required this.friends,
    this.existing,
  });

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
      _TalkNextDraft(
        text: text,
        friendId: _friendId,
        friendName: _friendName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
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
              const SizedBox(height: 16),
              Text(
                widget.existing == null ? 'Add a topic' : 'Edit topic',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'What do you want to talk about next time?',
                style: TextStyle(
                  fontSize: 13,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                autofocus: true,
                maxLength: TalkNextNotifier.maxTextLength,
                maxLines: 3,
                minLines: 2,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'e.g. Ask how the move went',
                  filled: true,
                  fillColor: ReachlyColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(ReachlyRadius.md),
                    borderSide: const BorderSide(color: ReachlyColors.stroke),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(ReachlyRadius.md),
                    borderSide: const BorderSide(color: ReachlyColors.stroke),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(ReachlyRadius.md),
                    borderSide: const BorderSide(color: ReachlyColors.primary),
                  ),
                ),
              ),
              if (widget.friends.isNotEmpty) ...[
                const SizedBox(height: 4),
                const Text(
                  'For (optional)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Anyone'),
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
              const SizedBox(height: 16),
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
                    widget.existing == null ? 'Save' : 'Update',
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

  String get _greeting {
    final int h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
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
              _greeting,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: ReachlyColors.inkSecondary,
              ),
            ),
            Text(
              '$name 👋',
              style: const TextStyle(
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
            if (streak > 0) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [ReachlyColors.flameStart, ReachlyColors.primary],
                  ),
                  borderRadius: BorderRadius.circular(ReachlyRadius.full),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.local_fire_department,
                        color: Colors.white, size: 14),
                    const SizedBox(width: 2),
                    Text(
                      '$streak',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
            ],
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: ReachlyColors.surface,
                border: Border.all(color: ReachlyColors.stroke),
                borderRadius: BorderRadius.circular(ReachlyRadius.full),
              ),
              child: Text(
                'Lv $level',
                style: const TextStyle(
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

class _MainQuestCard extends StatelessWidget {
  const _MainQuestCard({required this.quest, required this.data});

  final Quest quest;
  final ReachlyData data;

  @override
  Widget build(BuildContext context) {
    final bool done = data.completedCount(quest) > 0;
    return ReachlyCard(
      radius: ReachlyRadius.lg,
      padding: const EdgeInsets.all(ReachlySpacing.xl),
      onTap: () => context.push('/quests'),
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
              color: done ? ReachlyColors.secondary : ReachlyColors.primary,
              size: 24,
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
                    const Text('  ·  ',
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
            _CallNowButton(
              onPressed: () =>
                  context.push(AppRoutes.callSetup('quest:${quest.questId}')),
            ),
        ],
      ),
    );
  }
}

class _CallNowButton extends StatelessWidget {
  const _CallNowButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ReachlyColors.primary,
      borderRadius: BorderRadius.circular(ReachlyRadius.full),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(ReachlyRadius.full),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            'Call now',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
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
      padding: const EdgeInsets.all(20),
      onTap: () => context.push('/quests'),
      child: const Row(
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ReachlyColors.secondarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check_rounded,
                  color: ReachlyColors.secondary, size: 24),
            ),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'All clear for today',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Quests refresh at midnight',
                  style: TextStyle(
                    fontSize: 13,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded,
              size: 20, color: ReachlyColors.inkTertiary),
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
            const Text(
              'Friends to call',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: ReachlyColors.ink,
              ),
            ),
            GestureDetector(
              onTap: () => context.go('/friends'),
              child: const Text(
                'See all',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (friends.isEmpty)
          const ReachlyCard(
            padding: EdgeInsets.all(20),
            child: Text(
              'Add a friend to start your first call.',
              style: TextStyle(
                fontSize: 14,
                color: ReachlyColors.inkSecondary,
              ),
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
      padding: const EdgeInsets.all(14),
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
                    Text(
                      friend.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    const SizedBox(width: 8),
                    BondBadge(label: friend.bondLabel, color: bondColor),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  friend.statusLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: friend.isCallable
                ? () => context
                    .push(AppRoutes.callSetup('friend:${friend.id}'))
                : null,
            icon: Icon(
              Icons.call_rounded,
              size: 18,
              color: friend.isCallable
                  ? ReachlyColors.primary
                  : ReachlyColors.inkTertiary,
            ),
            style: IconButton.styleFrom(
              backgroundColor: friend.isCallable
                  ? ReachlyColors.primarySoft
                  : ReachlyColors.stroke,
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
              const Text(
                'Weekly Progress',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              Text(
                '$weeklyDone / $weeklyTotal',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GradientBar(
            progress: weeklyTotal == 0 ? 0 : weeklyDone / weeklyTotal,
            color: ReachlyColors.primary,
            height: 6,
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                monthly == null ? 'Monthly challenge' : 'Monthly: ${monthly.title}',
                style: const TextStyle(
                  fontSize: 12,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              Text(
                monthly == null ? '—' : '${accumulated ~/ 60}/$monthlyTarget min',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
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
