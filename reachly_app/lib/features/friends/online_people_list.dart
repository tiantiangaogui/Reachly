import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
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
///
/// 这里**不区分好友与非好友**：点进去看资料、点通话就拨。
/// 早先非好友只弹「先加好友」，可产品里没有好友申请流程 ——
/// 那条提示等于把唯一能联系陌生人的入口封住了。
class OnlinePeopleList extends ConsumerWidget {
  const OnlinePeopleList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<OnlineUser>> async = ref.watch(
      onlineDirectoryProvider,
    );

    return async.when(
      loading: () => Center(
        child: CircularProgressIndicator(color: ReachlyColors.primary),
      ),
      error: (_, _) => EmptyState(
        icon: Icons.cloud_off_rounded,
        title: AppL10n.of(context).onlineLoadError,
        subtitle: AppL10n.of(context).onlineConnHint,
      ),
      data: (users) {
        if (users.isEmpty) {
          return EmptyState(
            icon: Icons.wifi_tethering_rounded,
            title: AppL10n.of(context).onlineNobody,
            subtitle: AppL10n.of(context).onlineNobodySub,
          );
        }
        return RefreshIndicator(
          color: ReachlyColors.primary,
          onRefresh: () async => ref.invalidate(onlineDirectoryProvider),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              ReachlySpacing.page,
              0,
              ReachlySpacing.page,
              24,
            ),
            itemCount: users.length,
            separatorBuilder: (_, _) => SizedBox(height: 12),
            itemBuilder: (BuildContext context, int i) {
              final OnlineUser u = users[i];
              // 不看好友关系：这里的人一律可看资料、可拨。
              // 原来非好友只弹一句「先加好友」，而产品里根本没有好友申请
              // 流程 —— 那句提示实际上是把唯一能联系陌生人的路堵死了。
              return _OnlineTile(
                user: u,
                onTap: () => context.push(
                  AppRoutes.friendDetail(
                    u.uid,
                    name: u.displayName,
                    avatar: u.avatarUrl,
                  ),
                ),
                onCall: () => context.push(
                  AppRoutes.callSetup(
                    'friend:${u.uid}',
                    name: u.displayName,
                    avatar: u.avatarUrl,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _OnlineTile extends StatelessWidget {
  const _OnlineTile({
    required this.user,
    required this.onTap,
    required this.onCall,
  });

  final OnlineUser user;
  final VoidCallback onTap;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final String initial = user.displayName.characters.first.toUpperCase();

    return ReachlyCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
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
                        style: TextStyle(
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
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  _freshness(context, user.idle),
                  style: TextStyle(
                    fontSize: 13,
                    color: ReachlyColors.inkSecondary,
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
                color: ReachlyColors.primary,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onCall,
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

  /// 「刚刚 / 3 分钟前」——比一个绝对时间更好读。
  static String _freshness(BuildContext context, Duration idle) {
    if (idle.inMinutes < 1) return AppL10n.of(context).onlineNow;
    return AppL10n.of(context).onlineActiveMinutes(idle.inMinutes);
  }
}
