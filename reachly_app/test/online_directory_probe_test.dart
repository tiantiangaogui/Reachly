import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:reachly_app/core/models/online_user.dart';

/// 在线列表（Friends ▸ Online）的契约。
///
/// 这里守三件容易在重构里丢掉的事：
///   1. **不能读 `users/{uid}`** —— 那个集合仅本人可读（含邮箱等私有字段），
///      放开它才能列人等于把私有信息一起暴露。必须走独立的公开目录。
///   2. **窗口与心跳的关系**：窗口(5min) 必须大于心跳(2min)，否则正常用户
///      会在两次心跳之间从列表里消失。
///   3. 入口在 Friends 页同级分段里，且心跳从 App 根部启动（退后台/回前台、
///      换账号都要能续上）。
void main() {
  String read(String rel) => File(rel).readAsStringSync();

  group('[在线列表] 数据源必须用公开目录', () {
    test('路径是 apps/<ns>/directory，不碰 users/', () {
      final String src = read('lib/core/models/online_user.dart');
      expect(src.contains('}/directory'), isTrue,
          reason: '在线列表必须走独立的 directory 集合');
      expect(src.contains('/users/'), isFalse,
          reason: 'users/{uid} 仅本人可读，放开它会泄露邮箱等私有字段');
    });

    test('只放公开字段', () {
      final String src = read('lib/core/models/online_user.dart');
      for (final String field in <String>[
        'displayName',
        'avatarUrl',
        'lastActiveAt',
        'discoverable',
      ]) {
        expect(src.contains(field), isTrue, reason: '缺少字段 $field');
      }
      for (final String priv in <String>['email', 'termsVersion', 'password']) {
        expect(src.contains(priv), isFalse, reason: '公开目录不得写入 $priv');
      }
    });
  });

  group('[在线列表] 时间窗口与心跳', () {
    test('窗口必须大于心跳间隔（否则用户会闪出列表）', () {
      expect(OnlineDirectory.onlineWindow.inMinutes, 5);
      expect(OnlineDirectory.heartbeatInterval.inMinutes, 2);
      expect(
        OnlineDirectory.onlineWindow > OnlineDirectory.heartbeatInterval,
        isTrue,
        reason: '窗口 ≤ 心跳间隔时，活跃用户会在两次心跳之间被判成离线',
      );
    });

    test('心跳从 App 根部启动（回前台/换账号都能续上）', () {
      final String app = read('lib/app/app.dart');
      expect(app.contains('OnlineDirectory.touch'), isTrue,
          reason: 'App 根部要负责写心跳');
      expect(app.contains('Timer.periodic'), isTrue,
          reason: '前台期间需要定时续期');
      expect(app.contains('AppLifecycleListener'), isTrue,
          reason: '回到前台时应立刻续期，不必等下一次定时器');
    });
  });

  group('[在线列表] 入口', () {
    test('Friends 页的分段里有 Online', () {
      final String page = read('lib/features/friends/friends_page.dart');
      expect(
        page.contains('friendsTabOnline') ||
            page.contains("(_FriendFilter.online, 'Online')"),
        isTrue,
          reason: 'Online 必须与 All / Close / Family 同级');
      expect(page.contains('OnlinePeopleList('), isTrue,
          reason: '选中 Online 时要渲染专门的列表');
    });

    test('列表排除自己，并按心跳倒序（新上线在前）', () {
      final String src = read('lib/core/models/online_user.dart');
      expect(src.contains('excludeUid'), isTrue);
      expect(src.contains('descending: true'), isTrue,
          reason: '排序必须倒序，否则新上线的人会排在最后');
    });
  });
}
