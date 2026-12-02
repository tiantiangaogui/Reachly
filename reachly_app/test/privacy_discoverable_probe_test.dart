import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 「可被发现」开关与隐私披露的契约。
///
/// 公开目录把昵称/头像列给所有用户看，所以三件事必须同时成立，缺一条就是
/// 合规缺口（也是提审常见问题）：
///   1. 用户能关掉它（默认开，但必须有出口）；
///   2. 关掉后**立刻**生效，不是等下一次心跳（最长 2 分钟仍可见）；
///   3. 隐私政策把"别人能看到你"说清楚，并指出开关在哪。
void main() {
  String read(String rel) => File(rel).readAsStringSync();

  group('[可被发现] 设置项与默认值', () {
    test('默认开启，但有关闭开关（本地持久化）', () {
      final String store = read('lib/core/repository/reachly_store.dart');
      expect(store.contains("_kDiscoverable = 'reachly.discoverable'"), isTrue);
      expect(
        store.contains('getBool(_kDiscoverable) ?? true'),
        isTrue,
        reason: '默认必须是开启（产品要求），但不能是恒真 —— 必须有 ?? 兜底值',
      );
      expect(store.contains('setDiscoverable(bool value)'), isTrue);
    });

    test('删号时一并清除该设置', () {
      final String store = read('lib/core/repository/reachly_store.dart');
      expect(store.contains('_kDiscoverable,'), isTrue,
          reason: '删号要删掉我们知道的关于你的一切，设置项也在内');
    });
  });

  group('[可被发现] 关掉后必须立刻生效', () {
    test('setter 既落本地、又改写目录文档', () {
      final String providers =
          read('lib/core/providers/reachly_providers.dart');
      final int start = providers.indexOf('Future<void> setDiscoverable(');
      expect(start, greaterThan(-1), reason: '找不到 setDiscoverable');
      final String body = providers.substring(start, start + 900);

      expect(body.contains('_store.setDiscoverable(value)'), isTrue,
          reason: '要记住，下次启动仍是关');
      expect(body.contains('state = state.copyWith(discoverable: value)'),
          isTrue);
      expect(body.contains('OnlineDirectory.touch('), isTrue,
          reason: '只改本地不够 —— 目录文档仍写着 true，别人照样看得到');
      expect(body.contains('discoverable: value'), isTrue);
    });

    test('心跳每次都带上当前设置，而不是写死 true', () {
      final String app = read('lib/app/app.dart');
      expect(app.contains('discoverable: session.discoverable'), isTrue,
          reason: '心跳写死 true 会把关掉的开关又打开');
    });
  });

  group('[可被发现] 界面入口', () {
    test('隐私页有开关且接到 setDiscoverable', () {
      final String page = read('lib/features/settings/privacy_settings_page.dart');
      // 文案已接入多语言（privacyShowMe）—— 判键名，不判英文原文
      expect(
        page.contains('privacyShowMe') || page.contains('Show me to others'),
        isTrue,
      );
      expect(page.contains('Switch('), isTrue);
      expect(page.contains('setDiscoverable'), isTrue,
          reason: '开关必须真的调用 setter，不能只是本地 UI 状态');
    });
  });

  group('[可被发现] 隐私政策披露', () {
    test('说明昵称与头像会对其他用户可见', () {
      final String legal = read('lib/core/legal/legal_documents.dart');
      expect(legal.contains('visible to other Reachly'), isTrue);
      expect(legal.contains('online list'), isTrue);
    });

    test('指出开关位置与效果', () {
      final String legal = read('lib/core/legal/legal_documents.dart');
      expect(legal.contains('Show me to others'), isTrue,
          reason: '要告诉用户去哪儿关，而不是只说"你可以关"');
    });

    test('不得同时声明"只与帮忙运营的公司共享"', () {
      final String legal = read('lib/core/legal/legal_documents.dart');
      expect(
        legal.contains('We share data only with the companies that help us run'),
        isFalse,
        reason: '现在还会把昵称/头像展示给其他用户，"only companies" 属于失实',
      );
    });
  });

  group('[合规] 不申请 ATT 就不要写追踪描述', () {
    test('Info.plist 不含 NSUserTrackingUsageDescription', () {
      final String plist = read('ios/Runner/Info.plist');
      expect(
        plist.contains('NSUserTrackingUsageDescription'),
        isFalse,
        reason: '未申请 ATT 却声明追踪用途，审核会追问"到底追踪了什么"',
      );
    });
  });
}
