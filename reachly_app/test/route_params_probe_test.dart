import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/app/route_params.dart';

/// 传参通道契约探针。
///
/// ## 这份探针守的是什么缺陷
///
/// 真实发生过两件事，症状都是「参数悄悄丢了，页面退化成兜底分支」：
///
///   1. `RewardPage` 用 `extra:` 传成就 code，`/unlock` 路由却读
///      `queryParameters['code']` —— 通道不匹配，code 恒为 null。
///      （当时测试还把这件事冻成了「期望行为」，见
///      `settlement_chain_probe_test.dart` 里那条已翻转的断言。）
///   2. `/friends/detail`、`/call/setup`、`/badge`、`/report` 全用 `extra`
///      传参。`extra` 只存在于那一次跳转的内存里，Web 上刷新页面或从
///      链接直达时它是 null —— 地址栏里明明写着是谁，页面却显示
///      「friend not found」。
///
/// 修法是把「位置 + 键名」收到 [AppRoutes] 一处。这份探针盯三件事：
/// 构造器的输出能被解析回来、路由读的是同一批键、生产代码里不再出现
/// 自己拼的路由字面量。任一条不成立，同类缺陷都会以新形式回来。
void main() {
  group('[契约] 位置构造器的输出必须能被解析回原值', () {
    test('五条路由的构造器都产出可解析的 query 位置', () {
      expect(Uri.parse(AppRoutes.friendDetail('u_1')),
          predicate<Uri>((Uri u) =>
              u.path == '/friends/detail' &&
              u.queryParameters[AppRoutes.kFriendId] == 'u_1'),
          reason: '好友详情：friendId 必须落在 query 里');

      expect(Uri.parse(AppRoutes.callSetup('quest:q_9')),
          predicate<Uri>((Uri u) =>
              u.path == '/call/setup' &&
              u.queryParameters[AppRoutes.kTarget] == 'quest:q_9'),
          reason: '发起通话：target 必须原样带出去，`quest:` 前缀不能丢');

      expect(Uri.parse(AppRoutes.badge('deep_1h')),
          predicate<Uri>((Uri u) =>
              u.path == '/badge' &&
              u.queryParameters[AppRoutes.kCode] == 'deep_1h'),
          reason: '成就详情：code 必须落在 query 里');

      expect(Uri.parse(AppRoutes.unlock('deep_1h')),
          predicate<Uri>((Uri u) =>
              u.path == '/unlock' &&
              u.queryParameters[AppRoutes.kCode] == 'deep_1h'),
          reason: '解锁动效页：必须知道是哪一枚');

      expect(Uri.parse(AppRoutes.report(id: 'u_2', name: 'Emma')),
          predicate<Uri>((Uri u) =>
              u.path == '/report' &&
              u.queryParameters[AppRoutes.kReportId] == 'u_2' &&
              u.queryParameters[AppRoutes.kReportName] == 'Emma'),
          reason: '举报页：id 用于屏蔽拦截、name 用于页面标题，两个都要');
    });

    test('名字里的空格与 & 必须被编码，不能被当成参数分隔符', () {
      final Uri uri =
          Uri.parse(AppRoutes.report(id: 'u_3', name: 'Emma & Mia Lee'));
      expect(uri.queryParameters.length, 2,
          reason: '未编码的 & 会把 qs 拆成三段，name 只剩前半截');
      expect(uri.queryParameters[AppRoutes.kReportName], 'Emma & Mia Lee');
    });
  });

  group('[契约] 路由读的键必须与构造器同源', () {
    final String router = File('lib/app/router.dart').readAsStringSync();

    test('五条路由都从 query 读，且键名取自 AppRoutes', () {
      // 断言的是**常量名**（`AppRoutes.kFriendId`）而不是键值（`'friendId'`）：
      // 就地写字符串正是要防的事，所以这里要求路由必须引用常量本身。
      for (final String read in <String>[
        'queryParameters[AppRoutes.kFriendId]',
        'queryParameters[AppRoutes.kTarget]',
        'queryParameters[AppRoutes.kCode]',
        'queryParameters[AppRoutes.kReportId]',
        'queryParameters[AppRoutes.kReportName]',
      ]) {
        expect(router.contains(read), isTrue,
            reason: '路由里找不到 `$read` —— 调用方传了也收不到。'
                '键名必须走 AppRoutes 常量，不许就地写字符串');
      }
    });

    test('路由层不得再出现 state.extra —— 它撑不过一次刷新', () {
      expect(router.contains('state.extra'), isFalse,
          reason: '冻结：这些页面一律走 query。`extra` 在 Web 刷新 / 链接直达时'
              '是 null，页面会静默退化成「not found」，而地址栏里参数还在。'
              '新增页面若确实需要传对象，请序列化进 query 而不是回退 extra');
    });
  });

  group('[契约] 生产代码不得自己拼这些路由的位置', () {
    test('lib/ 下（除 router 与 route_params 外）不出现路由字面量', () {
      final List<String> offenders = <String>[];
      const List<String> paths = <String>[
        '/friends/detail',
        '/call/setup',
        '/badge',
        '/unlock',
        '/report',
      ];

      for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        final String path = e.path.replaceAll(r'\', '/');
        if (path.endsWith('app/router.dart') ||
            path.endsWith('app/route_params.dart')) {
          continue;
        }
        final String src = e.readAsStringSync();
        for (final String route in paths) {
          if (src.contains("'$route'") || src.contains('"$route"')) {
            offenders.add('$path → $route');
          }
        }
      }

      expect(offenders, isEmpty,
          reason: '这些位置必须经 AppRoutes 构造：$offenders。'
              '自己拼字符串的后果是「键名写错也不报错」——参数被静默丢弃，'
              '页面看起来只是「没数据」');
    });
  });
}
