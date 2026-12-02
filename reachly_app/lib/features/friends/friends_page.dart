import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import '../../core/models/friend.dart';
import '../../core/providers/reachly_providers.dart';
import 'online_people_list.dart';

/// 好友列表（p11）。
///
/// 视觉还原 `design-prototype/src/pages/Friends.tsx`：分段筛选 + Bond 排序列表。
class FriendsPage extends ConsumerStatefulWidget {
  const FriendsPage({super.key});

  @override
  ConsumerState<FriendsPage> createState() => _FriendsPageState();
}

enum _FriendFilter { all, close, family, online }

class _FriendsPageState extends ConsumerState<FriendsPage> {
  _FriendFilter _filter = _FriendFilter.all;

  List<Friend> _apply(List<Friend> source) {
    switch (_filter) {
      case _FriendFilter.all:
        return source;
      case _FriendFilter.close:
        return source
            .where((f) =>
                f.bondLevel == BondLevel.closeFriend ||
                f.bondLevel == BondLevel.bestFriend ||
                f.bondLevel == BondLevel.soulBond)
            .toList();
      case _FriendFilter.family:
        return source.where((f) => f.isFamily).toList();
      case _FriendFilter.online:
        // 在线列表不走本地好友数据（见 OnlinePeopleList）。
        return const <Friend>[];
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<ReachlyData> async = ref.watch(dataProvider);

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: ReachlyColors.primary),
          ),
          error: (_, _) => EmptyState(
            icon: Icons.cloud_off_rounded,
            title: AppL10n.of(context).friendsLoadError,
            subtitle: AppL10n.of(context).friendsConnError,
          ),
          data: (data) {
            final List<Friend> list = _apply(data.friendsByBond);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      ReachlySpacing.page, 16, ReachlySpacing.page, 0),
                  child: Column(
                    children: [
                      PageTitle(
                        AppL10n.of(context).friendsTitle,
                        trailing: CircleIconButton(
                          icon: Icons.person_add_alt_1_rounded,
                          iconSize: 18,
                          background: ReachlyColors.primarySoft,
                          iconColor: ReachlyColors.primary,
                          onTap: () => context.push('/friends/add'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _SegmentedControl(
                        current: _filter,
                        onChanged: (f) => setState(() => _filter = f),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
                Expanded(
                  child: _filter == _FriendFilter.online
                      ? OnlinePeopleList(friends: data.friendsByBond)
                      : RefreshIndicator(
                    color: ReachlyColors.primary,
                    onRefresh: () => ref
                        .read(dataProvider.notifier)
                        .syncFriendsFromCloud(deleteOnEmpty: true),
                    child: list.isEmpty
                        ? EmptyState(
                            icon: Icons.people_outline_rounded,
                            title: _filter == _FriendFilter.family
                                ? AppL10n.of(context).friendsEmptyFamily
                                : AppL10n.of(context).friendsEmptyAll,
                            subtitle: AppL10n.of(context).friendsEmptySub,
                            action: SizedBox(
                              width: 200,
                              child: PrimaryButton(
                                label: AppL10n.of(context).friendsInviteCta,
                                height: 46,
                                onPressed: () => context.push('/friends/add'),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                                ReachlySpacing.page, 0, ReachlySpacing.page, 24),
                            itemCount: list.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, i) =>
                                _FriendTile(friend: list[i]),
                          ),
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

class _SegmentedControl extends StatelessWidget {
  const _SegmentedControl({required this.current, required this.onChanged});

  final _FriendFilter current;
  final ValueChanged<_FriendFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final List<(_FriendFilter, String)> items = [
      (_FriendFilter.all, l10n.friendsTabAll),
      (_FriendFilter.close, l10n.friendsTabClose),
      (_FriendFilter.family, l10n.friendsTabFamily),
      (_FriendFilter.online, l10n.friendsTabOnline),
    ];

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: ReachlyColors.stroke,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          for (final (filter, label) in items)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(filter),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: current == filter
                        ? ReachlyColors.primary
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: current == filter
                            ? Colors.white
                            : ReachlyColors.inkSecondary,
                      ),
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

class _FriendTile extends StatelessWidget {
  const _FriendTile({required this.friend});

  final Friend friend;

  @override
  Widget build(BuildContext context) {
    // 状态点按**真实数据**着色，与那行文案同源：
    //   绿 = 对方声明的活跃时段覆盖此刻
    //   黄 = 声明了时段但此刻不在其中
    //   灰 = 没声明过（这时文案是「上次通话多久之前」，不该给绿色）
    final DateTime now = DateTime.now();
    final bool availableNow = friend.isAvailableNow(now);
    final Color dot = availableNow
        ? ReachlyColors.secondary
        : (friend.activeSlots.isNotEmpty
            ? ReachlyColors.amber
            : ReachlyColors.inkTertiary);
    final Color bondColor = Color(BondRules.colorFor(friend.bondLevel));

    return ReachlyCard(
      padding: const EdgeInsets.all(16),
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
                    Text(
                      friend.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    const SizedBox(width: 8),
                    BondBadge(label: friend.bondLabelOf(AppL10n.of(context)), color: bondColor),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  friend.statusLabelOf(AppL10n.of(context)),
                  style: const TextStyle(
                    fontSize: 12,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 40,
            height: 40,
            child: Material(
              color: friend.isCallable
                  ? ReachlyColors.primary
                  : ReachlyColors.stroke,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: friend.isCallable
                    ? () => context
                        .push(AppRoutes.callSetup('friend:${friend.id}'))
                    : null,
                child: Icon(
                  Icons.videocam_rounded,
                  size: 18,
                  color: friend.isCallable
                      ? Colors.white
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
