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

/// 用户列表（1.2.0 设计稿 02）。
///
/// 与 1.1.0 的差异：
///   - 顶部加了搜索（名单变长后，纯筛选不够用）
///   - 分段控件换成胶囊 chips，和设计稿一致
///   - 卡片补回 Bond 徽标，并增加「发消息」入口
///
/// 数据仍然是真实的 [Friend]，不接 Poka 用户目录 —— 目录接口未就绪，
/// 先不把假数据放进用户看得见的列表。
class FriendsPage extends ConsumerStatefulWidget {
  const FriendsPage({super.key});

  @override
  ConsumerState<FriendsPage> createState() => _FriendsPageState();
}

enum _FriendFilter { all, close, family, online }

class _FriendsPageState extends ConsumerState<FriendsPage> {
  _FriendFilter _filter = _FriendFilter.all;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Friend> _apply(List<Friend> source) {
    final List<Friend> filtered = switch (_filter) {
      _FriendFilter.all => source,
      _FriendFilter.close =>
        source
            .where(
              (f) =>
                  f.bondLevel == BondLevel.closeFriend ||
                  f.bondLevel == BondLevel.bestFriend ||
                  f.bondLevel == BondLevel.soulBond,
            )
            .toList(),
      _FriendFilter.family => source.where((f) => f.isFamily).toList(),
      // 在线列表走云端在场数据（见 OnlinePeopleList），本地好友里没有这个口径。
      _FriendFilter.online => const <Friend>[],
    };

    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) return filtered;
    return filtered
        .where(
          (f) =>
              f.name.toLowerCase().contains(q) ||
              f.tags.any((t) => t.toLowerCase().contains(q)),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<ReachlyData> async = ref.watch(dataProvider);
    final AppL10n l10n = AppL10n.of(context);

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
            title: l10n.friendsLoadError,
            subtitle: l10n.friendsConnError,
          ),
          data: (data) {
            final List<Friend> list = _apply(data.friendsByBond);
            // 「N 人在綫」必须和下面的「綫上」分页同源，否则会自相矛盾：
            // 原来这里数的是「好友里声明了活跃档位且此刻在档位内的人」，
            // 而好友基本没设过档位 → 恒为 0，可列表里明明有刚上线的陌生人。
            final int onlineCount =
                ref.watch(onlineDirectoryProvider).valueOrNull?.length ?? 0;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ReachlySpacing.page,
                    12,
                    ReachlySpacing.page,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PageTitle(
                        l10n.friendsTitle,
                        trailing: CircleIconButton(
                          icon: Icons.person_add_alt_1_rounded,
                          iconSize: 18,
                          background: ReachlyColors.primarySoft,
                          iconColor: ReachlyColors.primary,
                          semanticLabel: l10n.friendsInviteCta,
                          onTap: () => context.push('/friends/add'),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: ReachlyColors.secondary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            l10n.peopleOnlineCount(onlineCount),
                            style: const TextStyle(
                              fontSize: 13,
                              color: ReachlyColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _SearchField(
                        controller: _search,
                        hint: l10n.peopleSearchHint,
                        onChanged: (v) => setState(() => _query = v),
                      ),
                      const SizedBox(height: 12),
                      _FilterChips(
                        current: _filter,
                        onChanged: (f) => setState(() => _filter = f),
                      ),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
                Expanded(
                  child: _filter == _FriendFilter.online
                      ? const OnlinePeopleList()
                      : RefreshIndicator(
                          color: ReachlyColors.primary,
                          onRefresh: () => ref
                              .read(dataProvider.notifier)
                              .syncFriendsFromCloud(deleteOnEmpty: true),
                          child: list.isEmpty
                              ? ListView(
                                  children: [
                                    SizedBox(
                                      height:
                                          MediaQuery.sizeOf(context).height *
                                          .5,
                                      child: EmptyState(
                                        icon: Icons.people_outline_rounded,
                                        title: _query.isNotEmpty
                                            ? l10n.peopleSearchHint
                                            : (_filter == _FriendFilter.family
                                                  ? l10n.friendsEmptyFamily
                                                  : l10n.friendsEmptyAll),
                                        subtitle: _query.isNotEmpty
                                            ? l10n.friendsEmptySub
                                            : l10n.friendsEmptySub,
                                        action: _query.isNotEmpty
                                            ? null
                                            : SizedBox(
                                                width: 200,
                                                child: PrimaryButton(
                                                  label: l10n.friendsInviteCta,
                                                  height: 46,
                                                  onPressed: () => context.push(
                                                    '/friends/add',
                                                  ),
                                                ),
                                              ),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    ReachlySpacing.page,
                                    0,
                                    ReachlySpacing.page,
                                    24,
                                  ),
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

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: const TextStyle(fontSize: 15, color: ReachlyColors.ink),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: ReachlyColors.surface,
          hintText: hint,
          hintStyle: const TextStyle(
            fontSize: 15,
            color: ReachlyColors.inkTertiary,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: ReachlyColors.inkTertiary,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 44,
            minHeight: 44,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(ReachlyRadius.sm),
            borderSide: const BorderSide(color: ReachlyColors.stroke),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(ReachlyRadius.sm),
            borderSide: const BorderSide(
              color: ReachlyColors.primary,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.current, required this.onChanged});

  final _FriendFilter current;
  final ValueChanged<_FriendFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final List<(_FriendFilter, String)> items = [
      (_FriendFilter.all, l10n.friendsTabAll),
      (_FriendFilter.online, l10n.friendsTabOnline),
      (_FriendFilter.close, l10n.friendsTabClose),
      (_FriendFilter.family, l10n.friendsTabFamily),
    ];

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final (filter, label) = items[i];
          final bool active = current == filter;
          return GestureDetector(
            onTap: () => onChanged(filter),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? ReachlyColors.primary : ReachlyColors.surface,
                borderRadius: BorderRadius.circular(ReachlyRadius.full),
                border: active ? null : Border.all(color: ReachlyColors.stroke),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: active ? Colors.white : ReachlyColors.ink,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FriendTile extends StatelessWidget {
  const _FriendTile({required this.friend});

  final Friend friend;

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);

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
                      label: friend.bondLabelOf(l10n),
                      color: bondColor,
                      soft: true,
                    ),
                  ],
                ),
                if (friend.tags.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      for (final String tag in friend.tags.take(2)) ...[
                        _TagChip(label: tag),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: 3),
                Text(
                  friend.statusLabelOf(l10n),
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
          _RowAction(
            icon: Icons.chat_rounded,
            background: ReachlyColors.surfaceAlt,
            foreground: ReachlyColors.ink,
            semanticLabel: l10n.actionMessage,
            onTap: () => context.push(AppRoutes.chat(friend.id)),
          ),
          const SizedBox(width: 8),
          _RowAction(
            icon: Icons.videocam_rounded,
            // 按钮不再因「对方离线」变灰：拨得出去、接不接是对方的事，
            // 把按钮做成灰的等于替人提前拒绝。
            background: ReachlyColors.primary,
            foreground: Colors.white,
            semanticLabel: l10n.actionCall,
            onTap: () => context.push(
              AppRoutes.callSetup(
                'friend:${friend.id}',
                name: friend.name,
                avatar: friend.avatarUrl,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: ReachlyColors.surfaceAlt,
        borderRadius: BorderRadius.circular(ReachlyRadius.full),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 11, color: ReachlyColors.inkSecondary),
      ),
    );
  }
}

/// 列表行内的小圆形动作按钮（40pt，符合触控下限）。
class _RowAction extends StatelessWidget {
  const _RowAction({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.semanticLabel,
    this.onTap,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Material(
          color: background,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Icon(icon, size: 19, color: foreground),
          ),
        ),
      ),
    );
  }
}
