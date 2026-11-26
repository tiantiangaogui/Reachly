import 'package:flutter_test/flutter_test.dart';

import 'package:reachly_app/app/router.dart';
import 'package:reachly_app/core/providers/reachly_providers.dart';

/// 路由守卫（P0-1）的回归测试。
///
/// ## 钉住的缺陷
///
/// 1.0 及之前 `createRouter` **没有任何 `redirect`**，页面层也没有自卫跳转：
/// 未登录用 URL 直达 `/today`、`/settings/delete` 都能进去，
/// **13+ 年龄门可被深链直接绕过** —— 对一个已上架的产品这是合规硬伤。
///
/// 守卫的判据刻意复用 `SessionState.initialLocation`（与启动页同一套规则），
/// 这里直接测那个纯函数，不依赖 BuildContext / Provider。
SessionState _session({
  bool ready = true,
  bool signedIn = false,
  bool ageVerified = false,
  bool permissionsGranted = false,
}) =>
    SessionState(
      ready: ready,
      signedIn: signedIn,
      ageVerified: ageVerified,
      permissionsGranted: permissionsGranted,
      displayName: '',
    );

void main() {
  group('[守卫] 未登录不得直达任何内页', () {
    test('/today 与二级页一律拉回 /signin', () {
      final SessionState s = _session();
      for (final String path in <String>[
        '/today',
        '/settings/delete',
        '/friends/add',
        '/age-gate',
        '/permissions',
        '/call/setup',
      ]) {
        expect(resolveRouteGuard(s, path), '/signin', reason: '$path 应被拦');
      }
    });

    test('公开页放行：welcome / signin / legal', () {
      final SessionState s = _session();
      for (final String path in <String>[
        '/welcome',
        '/signin',
        '/legal/privacy',
        '/legal/terms',
      ]) {
        expect(resolveRouteGuard(s, path), isNull, reason: '$path 应放行');
      }
    });
  });

  group('[守卫] 年龄门不可被深链绕过', () {
    test('已登录但未过年龄门：/today 与 /permissions 都回 /age-gate', () {
      final SessionState s = _session(signedIn: true);
      expect(resolveRouteGuard(s, '/today'), '/age-gate');
      expect(resolveRouteGuard(s, '/permissions'), '/age-gate');
      expect(resolveRouteGuard(s, '/age-gate'), isNull);
    });
  });

  group('[守卫] 权限页同样不可跳过', () {
    test('年龄门已过、权限未过：/today 回 /permissions', () {
      final SessionState s = _session(signedIn: true, ageVerified: true);
      expect(resolveRouteGuard(s, '/today'), '/permissions');
      expect(resolveRouteGuard(s, '/permissions'), isNull);
    });
  });

  group('[守卫] 来电不能被守卫掐断', () {
    test('已登录即放行 /call/*（哪怕还没过权限页）', () {
      final SessionState s = _session(signedIn: true);
      expect(resolveRouteGuard(s, '/call/active'), isNull);
      expect(resolveRouteGuard(s, '/call/setup'), isNull);
    });
  });

  group('[守卫] 启动读盘期间先回启动页', () {
    test('ready=false 时除 /splash 外都回 /splash', () {
      final SessionState s = _session(
        ready: false,
        signedIn: true,
        ageVerified: true,
        permissionsGranted: true,
      );
      expect(resolveRouteGuard(s, '/today'), '/splash');
      expect(resolveRouteGuard(s, '/splash'), isNull);
    });
  });

  group('[守卫] 全部就绪后放行', () {
    test('/today 与二级页都放行', () {
      final SessionState s = _session(
        signedIn: true,
        ageVerified: true,
        permissionsGranted: true,
      );
      for (final String path in <String>[
        '/today',
        '/settings/delete',
        '/friends/add',
        '/calls',
      ]) {
        expect(resolveRouteGuard(s, path), isNull, reason: '$path 应放行');
      }
    });
  });
}
