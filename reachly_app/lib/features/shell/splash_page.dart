import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/flame_logo.dart';
import '../../core/providers/reachly_providers.dart';

/// 启动页：读会话状态并落到正确的首个页面。
class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _route());
  }

  Future<void> _route() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    final SessionState session = ref.read(sessionProvider);

    // 已登录的冷启动：把云端好友关系拉回本地。
    //
    // 必须在这里做而不是等好友页——否则会出现「我加了对方，重启 App 后
    // 好友列表空了」。`deleteOnEmpty: false` 是刻意的：冷启动时网络
    // 还没热起来，一次拉取失败就会把本地好友全删掉。
    if (session.signedIn) {
      // 并行等待，但都加超时兜底：启动流程不能被网络拖住。
      await Future.wait(<Future<void>>[
        ref
            .read(sessionProvider.notifier)
            .ensureProfileReady()
            .timeout(const Duration(seconds: 5), onTimeout: () {}),
        ref
            .read(dataProvider.notifier)
            .syncFriendsFromCloud()
            .timeout(
              const Duration(seconds: 5),
              // 超时兜底：启动流程不能被网络拖住。这里放弃的是「本次同步」，
              // 不是本地数据 —— `syncFriendsFromCloud()` 用
              // `deleteOnEmpty: false` 调用，超时前若已进入清空分支才可能动本地，
              // 而该分支只在调用方显式传 true 时才会走到。
              onTimeout: () => FriendSyncOutcome.offline,
            ),
      ]);
      if (!mounted) return;
    }

    context.go(session.initialLocation);
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: ReachlyColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            FlameLogo(size: 72),
            SizedBox(height: 20),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ReachlyColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
