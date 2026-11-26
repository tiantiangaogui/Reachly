import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/models/friend.dart';
import '../../core/models/online_user.dart';
import '../../core/providers/reachly_providers.dart';

/// 在线列表的数据源。
///
/// 订阅自己的 uid 只是为了「换账号/退出」时重建订阅；自己被排除在列表外。
/// autoDispose：离开 Online 分页即释放，下次进入重新拉取（数据本来就该是新的）。
final AutoDisposeFutureProvider<List<OnlineUser>> onlineDirectoryProvider =
    FutureProvider.autoDispose<List<OnlineUser>>((Ref ref) {
  final String selfId = ref.watch(
    sessionProvider.select((SessionState s) => s.userId),
  );
  return OnlineDirectory.fetchRecent(excludeUid: selfId);
});

/// Friends 页的 `Online` 分页：最近 5 分钟活跃、且允许被发现的用户。
///
/// 排序由数据源保证（心跳时间倒序），所以**刚上线的人排最前**。
class OnlinePeopleList extends ConsumerWidget {
  const OnlinePeopleList({super.key, required this.friends});

  /// 已有好友（用来判断「能不能直接拨」）。
  final List<Friend> friends;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<OnlineUser>> async = ref.watch(onlineDirectoryProvider);

    return async.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: ReachlyColors.primary),
      ),
      error: (_, _) => const EmptyState(
        icon: Icons.cloud_off_rounded,
        title: "Couldn't load who's online",
        subtitle: 'Check your connection, then pull to refresh.',
      ),
      data: (users) {
        if (users.isEmpty) {
          return const EmptyState(
            icon: Icons.wifi_tethering_rounded,
            title: 'Nobody else is on right now',
            subtitle: 'People show up here while they have Reachly open.',
          );
        }
        return RefreshIndicator(
          color: ReachlyColors.primary,
          onRefresh: () async => ref.invalidate(onlineDirectoryProvider),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(
                ReachlySpacing.page, 0, ReachlySpacing.page, 24),
            itemCount: users.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (BuildContext context, int i) {
              final OnlineUser u = users[i];
              final Friend? friend = _findFriend(u.uid);
              return _OnlineTile(
                user: u,
                canCall: friend != null,
                onTap: () {
                  if (friend == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Add them as a friend before calling.'),
                      ),
                    );
                    return;
                  }
                  context.push(AppRoutes.callSetup('friend:${u.uid}'));
                },
              );
            },
          ),
        );
      },
    );
  }

  Friend? _findFriend(String uid) {
    for (final Friend f in friends) {
      if (f.id == uid) return f;
    }
    return null;
  }
}

class _OnlineTile extends StatelessWidget {
  const _OnlineTile({
    required this.user,
    required this.canCall,
    required this.onTap,
  });

  final OnlineUser user;
  final bool canCall;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String initial = user.displayName.characters.first.toUpperCase();

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ReachlyCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: ReachlyColors.primarySoft,
                  backgroundImage: user.avatarUrl.isEmpty
                      ? null
                      : NetworkImage(user.avatarUrl),
                  child: user.avatarUrl.isEmpty
                      ? Text(
                          initial,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: ReachlyColors.primary,
                          ),
                        )
                      : null,
                ),
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      color: ReachlyColors.secondary,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: ReachlyColors.background,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: ReachlyColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _freshness(user.idle),
                    style: const TextStyle(
                      fontSize: 13,
                      color: ReachlyColors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (canCall)
              const Icon(
                Icons.videocam_rounded,
                size: 22,
                color: ReachlyColors.primary,
              ),
          ],
        ),
      ),
    );
  }

  /// 「刚刚 / 3 分钟前」——比一个绝对时间更好读。
  static String _freshness(Duration idle) {
    if (idle.inMinutes < 1) return 'Online now';
    return 'Active ${idle.inMinutes} min ago';
  }
}
