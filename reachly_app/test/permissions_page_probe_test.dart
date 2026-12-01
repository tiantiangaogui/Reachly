import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:reachly_app/app/widgets/common.dart';
import 'package:reachly_app/core/providers/reachly_providers.dart';
import 'package:reachly_app/core/repository/reachly_store.dart';
import 'package:reachly_app/core/services/call_permissions.dart';
import 'package:reachly_app/features/onboarding/permissions_page.dart';
import 'package:reachly_app/l10n/app_localizations.dart';

/// 权限页「真的向系统申请」的回归测试。
///
/// ## 这条测试钉住的缺陷
///
/// 权限页原来的 `Allow` 只有一句
/// `setState(() => _granted.add(_PermissionKind.camera))` —— 点一下界面就
/// 打勾、`Continue` 就亮，**系统从没弹过窗**。构建绿、测试绿、指引齐全，
/// 用户直到打电话时才发现黑屏无麦。
///
/// 所以这里断言两件事：
///   1. 通道**真的被调用**（旧代码根本不调通道）；
///   2. **只有系统回执为真才打勾**（拒绝时不许出现对勾）。
///
/// 只断言「点完有对勾」是不够的 —— 那恰好是旧代码能通过的写法。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('reachly/call_permissions');
  const TargetPlatformVariant androidOnly =
      TargetPlatformVariant(<TargetPlatform>{TargetPlatform.android});
  late List<MethodCall> calls;

  setUp(() {
    calls = <MethodCall>[];
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  /// 扮演系统侧：`status` 回 [status]，`request` 回 [afterRequest]（默认同 status）。
  void mockSystem({
    required Map<String, bool> status,
    Map<String, bool>? afterRequest,
  }) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      calls.add(call);
      switch (call.method) {
        case 'status':
          return status;
        case 'request':
          return afterRequest ?? status;
        case 'openSettings':
          return true;
      }
      return null;
    });
  }

  /// 纯 Dart 测试里跑「Android 平台」分支。
  ///
  /// 不用 `setUp` 设：`debugDefaultTargetPlatformOverride` 必须在本体结束前
  /// 还原（框架会校验 foundation 调试变量），所以只能包在 try/finally 里。
  /// widget 测试那边用 `variant:`，框架自己就是这么做的。
  Future<void> onAndroid(Future<void> Function() body) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await body();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  Future<void> pumpPage(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final ReachlyStore store = await ReachlyStore.open();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[storeProvider.overrideWithValue(store)],
        child: MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: const PermissionsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapAllow(WidgetTester tester, String rowTitle) async {
    final Finder card = find.ancestor(
      of: find.text(rowTitle),
      matching: find.byType(ReachlyCard),
    );
    expect(card, findsOneWidget, reason: '找不到「$rowTitle」那一行');
    final Finder allow = find.descendant(
        of: card, matching: find.widgetWithText(TextButton, 'Allow'));
    expect(allow, findsOneWidget, reason: '「$rowTitle」行没有 Allow 按钮');
    await tester.tap(allow);
    await tester.pumpAndSettle();
  }

  group('[权限页] 申请必须真的落到系统', () {
    testWidgets('点 Allow 会调系统通道，且按真实回执打勾', (WidgetTester tester) async {
      mockSystem(
        status: <String, bool>{'camera': false, 'microphone': false},
        afterRequest: <String, bool>{'camera': true, 'microphone': false},
      );
      await pumpPage(tester);
      await tapAllow(tester, 'Camera');

      final Iterable<MethodCall> requests =
          calls.where((MethodCall c) => c.method == 'request');
      expect(requests, isNotEmpty,
          reason: '必须真的向系统发起申请 —— 旧实现只 setState，通道一次都不会被调用');
      final Map<Object?, Object?> args =
          requests.first.arguments as Map<Object?, Object?>;
      expect(args['camera'], isTrue, reason: '点 Camera 那一行就该申请摄像头');
      expect(args['microphone'], isFalse, reason: '不该顺手把麦克风也弹一次');

      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget,
          reason: '系统给了，才打勾');
    }, variant: androidOnly);

    testWidgets('系统拒绝时不得打勾，并给出系统设置入口', (WidgetTester tester) async {
      mockSystem(
        status: <String, bool>{'camera': false, 'microphone': false},
        afterRequest: <String, bool>{'camera': false, 'microphone': false},
      );
      await pumpPage(tester);
      await tapAllow(tester, 'Camera');

      expect(find.byIcon(Icons.check_circle_rounded), findsNothing,
          reason: '★ 这条就是旧缺陷的形态：界面上打了勾，系统里没给权限');
      expect(find.text('Denied — enable it in system settings'), findsOneWidget);
      expect(find.text('Open system settings'), findsOneWidget,
          reason: 'Android 连续拒绝后系统不再弹窗，必须给手动开启的入口');
    }, variant: androidOnly);

    testWidgets('进入页面先读真实状态：已授权的直接打勾，不重复申请', (WidgetTester tester) async {
      mockSystem(status: <String, bool>{'camera': true, 'microphone': true});
      await pumpPage(tester);

      expect(calls.map((MethodCall c) => c.method), contains('status'),
          reason: '进页面要同步一次系统状态');
      expect(calls.where((MethodCall c) => c.method == 'request'), isEmpty,
          reason: '已经给了权限就不该再弹一次窗');
      expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(2));
    }, variant: androidOnly);
  });

  group('[通话路径] 按媒体类型只申请需要的权限', () {
    test('语音通话只申请麦克风（不弹摄像头授权框）', () async {
      await onAndroid(() async {
        mockSystem(status: <String, bool>{'camera': false, 'microphone': true});
        await ensureCallPermissions(video: false);

        final MethodCall req =
            calls.firstWhere((MethodCall c) => c.method == 'request');
        final Map<Object?, Object?> args =
            req.arguments as Map<Object?, Object?>;
        expect(args['microphone'], isTrue);
        expect(args['camera'], isFalse,
            reason: '纯语音通话弹摄像头授权框会被用户当成「这 App 想干嘛」');
      });
    });

    test('视频通话两样都要', () async {
      await onAndroid(() async {
        mockSystem(
            status: <String, bool>{'camera': false, 'microphone': false});
        await ensureCallPermissions(video: true);

        final MethodCall req =
            calls.firstWhere((MethodCall c) => c.method == 'request');
        final Map<Object?, Object?> args =
            req.arguments as Map<Object?, Object?>;
        expect(args['camera'], isTrue);
        expect(args['microphone'], isTrue);
      });
    });

    test('通道不可用时不抛异常（通话照常尝试，不因权限组件崩溃）', () async {
      await onAndroid(() async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null); // 没有实现 → 会抛
        await expectLater(ensureCallPermissions(video: true), completes);
      });
    });
  });
}
