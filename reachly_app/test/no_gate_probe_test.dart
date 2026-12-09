import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/app/route_params.dart';
import 'package:reachly_app/core/models/friend.dart';

/// 「看人 / 通话」不设前置条件的契约。
///
/// ## 这份探针守的是什么
///
/// 1.2.0 之前，通话按钮要过两道门：`friend != null`（必须已加好友）和
/// `friend.isCallable`（对方必须在线）。两道门叠在一起的实际后果是：
/// 在线目录里点一个陌生人，只弹一句「先加好友」，而产品里**没有任何
/// 好友申请流程** —— 那条提示等于把唯一能联系陌生人的入口封死了。
///
/// 现在改成：只要有 uid 就能拨，接不接是通话结果，不是按钮该替人决定的事。
/// 这里锁住三件事，防止以后有人以「更严谨」的名义把门加回来：
///   - 界面上不出现 `isCallable` 这类门禁；
///   - 非好友有可用的兜底资料（`Friend.guest`）；
///   - 路由会把非好友的名字头像带过去（否则页面只能显示 uid）。
void main() {
  String read(String rel) => File(rel).readAsStringSync();

  group('[不设门禁] 通话只要求一个 uid', () {
    test('所有通话入口都不再按 isCallable 决定能不能点', () {
      for (final String f in <String>[
        'lib/features/friends/friends_page.dart',
        'lib/features/friends/friend_detail_page.dart',
        'lib/features/friends/online_people_list.dart',
        'lib/features/home/today_page.dart',
        'lib/features/chat/chat_page.dart',
        'lib/features/call/call_center_page.dart',
      ]) {
        expect(
          read(f).contains('isCallable'),
          isFalse,
          reason: '$f 仍在用 isCallable 拦截通话：离线好友会变成点不动的灰按钮',
        );
      }
    });

    test('在线目录不再要求「先加好友」', () {
      final String src = read('lib/features/friends/online_people_list.dart');
      expect(
        src.contains('onlineAddFriendFirst'),
        isFalse,
        reason: '陌生人点了只弹提示、不给拨号，等于把入口封了',
      );
    });

    test('顶部「N 人在綫」与「綫上」分页同源', () {
      final String src = read('lib/features/friends/friends_page.dart');
      expect(
        src.contains('onlineDirectoryProvider'),
        isTrue,
        reason: '两处各数一遍，就会出现「0 人在线」但列表里明明有人的自相矛盾',
      );
    });
  });

  group('[不设门禁] 非好友也能看资料', () {
    test('Friend.guest 造出来的人被标成访客，关系字段为零', () {
      final Friend g = Friend.guest(id: 'u_9', name: 'Ada');
      expect(g.isGuest, isTrue);
      expect(g.bondLevel, BondLevel.acquaintance);
      expect(g.totalCallCount, 0);
      expect(g.firstCallAt, isNull);
    });

    test('真实好友不会被当成访客（Bond 为 0 也是好友）', () {
      const Friend f = Friend(
        id: 'u_1',
        name: 'Bo',
        bondLevel: BondLevel.acquaintance,
        bondScore: 0,
        status: PresenceStatus.online,
      );
      expect(f.isGuest, isFalse);
    });

    test('copyWith 保留访客标记', () {
      final Friend g = Friend.guest(id: 'u_9', name: 'Ada')
          .copyWith(status: PresenceStatus.offline);
      expect(g.isGuest, isTrue);
    });

    test('个人页与聊天页在查不到好友时都有 guest 兜底', () {
      for (final String f in <String>[
        'lib/features/friends/friend_detail_page.dart',
        'lib/features/chat/chat_page.dart',
        'lib/features/call/call_setup_page.dart',
      ]) {
        expect(
          read(f).contains('Friend.guest'),
          isTrue,
          reason: '$f 缺少非好友兜底：陌生人进来会停在「找不到人」',
        );
      }
    });

    test('个人页把关系区块按 isFriend 收起来', () {
      final String src = read('lib/features/friends/friend_detail_page.dart');
      expect(
        src.contains('if (isFriend)'),
        isTrue,
        reason: '非好友不该看到 Bond 0 / 0 calls —— 那不是「关系浅」，是没关系',
      );
    });
  });

  group('[不设门禁] 拨号不能卡死在按钮上', () {
    test('写信令必须有超时上限，超时后要重置按钮并撤销幽灵来电', () {
      final String src = read('lib/features/call/call_setup_page.dart');
      expect(
        src.contains('_placeCallTimeout'),
        isTrue,
        reason: '没有上限时，网络不通会让按钮永久停在「正在連線…」',
      );
      expect(src.contains('on TimeoutException'), isTrue);
      expect(
        src.contains('CallSignalingService.cancel'),
        isTrue,
        reason: '超时后那份 ringing 文档要撤掉，否则网络恢复会给对方一个幽灵来电',
      );
    });
  });

  group('[不设门禁] 路由要把非好友的资料带过去', () {
    test('callSetup 能把名字头像带到准备页', () {
      final Uri u = Uri.parse(
        AppRoutes.callSetup('friend:u_7', name: 'Ada', avatar: 'x.png'),
      );
      expect(u.path, '/call/setup');
      expect(u.queryParameters[AppRoutes.kTarget], 'friend:u_7');
      expect(u.queryParameters[AppRoutes.kDisplayName], 'Ada');
      expect(u.queryParameters[AppRoutes.kAvatar], 'x.png');
    });

    test('friendDetail 与 chat 同理', () {
      final Uri d = Uri.parse(AppRoutes.friendDetail('u_7', name: 'Ada'));
      expect(d.queryParameters[AppRoutes.kFriendId], 'u_7');
      expect(d.queryParameters[AppRoutes.kDisplayName], 'Ada');

      final Uri c = Uri.parse(AppRoutes.chat('u_7', name: 'Ada'));
      expect(c.queryParameters[AppRoutes.kFriendId], 'u_7');
      expect(c.queryParameters[AppRoutes.kDisplayName], 'Ada');
    });

    test('没有名字时不拼空参数（好友走云端资料，不需要这些）', () {
      expect(AppRoutes.friendDetail('u_7').contains('name='), isFalse);
      expect(AppRoutes.chat('u_7').contains('avatar='), isFalse);
      expect(AppRoutes.callSetup('friend:u_7').contains('name='), isFalse);
    });

    test('名字里的空格与 & 必须编码', () {
      final Uri u = Uri.parse(AppRoutes.callSetup('friend:u_7', name: 'A & B'));
      expect(u.queryParameters[AppRoutes.kDisplayName], 'A & B');
    });
  });
}
