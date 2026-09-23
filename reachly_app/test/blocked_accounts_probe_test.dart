import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:reachly_app/core/models/report_entry.dart';
import 'package:reachly_app/core/providers/reachly_providers.dart';
import 'package:reachly_app/core/repository/reachly_store.dart';

/// 举报 / 屏蔽这条链路的行为测试。
///
/// ## 为什么这一条必须用真存储测，而不是读源码断言
///
/// 上一版这里是个纯粹的谎：举报页只 `setState` 就告诉用户「已拉黑、
/// 对方再也不能打给你」，而屏蔽名单页渲染的是硬编码的 `Emma`。文字看着
/// 齐全，**没有任何一行代码在存东西**。所以测「源码里有没有 saveReports」
/// 是不够的 —— 要测的是「写进去之后读得回来、并且真的拦得住」。
///
/// 因此这里建真实的 [ReachlyStore]（SharedPreferences 走内存 mock）和真实的
/// ProviderContainer，调真的 `submitReport` / `unblockAccount`。
void main() {
  Future<ReachlyStore> freshStore() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    return ReachlyStore.open();
  }

  ProviderContainer containerWith(ReachlyStore store) {
    final ProviderContainer c = ProviderContainer(
      overrides: <Override>[storeProvider.overrideWithValue(store)],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('[持久化] 举报记录能存住、能读回', () {
    test('存取往返保留全部字段', () async {
      final ReachlyStore store = await freshStore();
      final DateTime at = DateTime(2026, 9, 23, 10, 30);

      await store.saveReports(<ReportEntry>[
        ReportEntry(
          targetId: 'peer-1',
          targetName: 'Emma',
          reasonCode: 'harassment',
          reportedAt: at,
          blocked: true,
        ),
      ]);

      final List<ReportEntry> back = store.reports;
      expect(back.length, 1);
      expect(back.single.targetId, 'peer-1');
      expect(back.single.targetName, 'Emma');
      expect(back.single.reasonCode, 'harassment');
      expect(back.single.blocked, isTrue);
      expect(back.single.reportedAt.millisecondsSinceEpoch,
          at.millisecondsSinceEpoch,
          reason: '举报时间要原样存回 —— 名单页显示的就是它');
    });

    test('损坏记录被丢掉，不影响其余记录（也不抛）', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'reachly.reports': jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{'targetName': 'NoId'}, // 缺 targetId → 无法参与拦截
          <String, dynamic>{
            'targetId': 'peer-2',
            'targetName': 'Mia',
            'reasonCode': 'spam',
            'reportedAt': 1,
            'blocked': true,
          },
        ]),
      });
      final ReachlyStore store = await ReachlyStore.open();

      final List<ReportEntry> list = store.reports;
      expect(list.length, 1, reason: '没有 uid 的记录存了也拦不住，直接丢');
      expect(list.single.targetId, 'peer-2');
    });

    test('名单页那行小字：原因 + 日期，没原因时只显示日期', () {
      ReportEntry e(String code) => ReportEntry(
            targetId: 'peer-1',
            targetName: 'Emma',
            reasonCode: code,
            reportedAt: DateTime(2026, 8, 14),
            blocked: true,
          );
      expect(e('harassment').subtitle, 'Harassment or bullying · Aug 14');
      expect(e('').subtitle, 'Aug 14',
          reason: '用户直接拉黑、没选原因时不许硬凑一个原因出来');
    });
  });

  group('[行为] submitReport 真的写库、且幂等', () {
    test('提交后：本地有记录、屏蔽位为真、isBlocked 命中', () async {
      final ReachlyStore store = await freshStore();
      final ProviderContainer c = containerWith(store);

      await c.read(sessionProvider.notifier).submitReport(
            targetId: 'peer-9',
            targetName: 'Nina',
            reasonCode: 'spam',
            block: true,
          );

      expect(c.read(sessionProvider).reports.length, 1);
      expect(c.read(sessionProvider).isBlocked('peer-9'), isTrue,
          reason: '来电拦截就是靠这个判据，它必须是真值');
      // 关键：**落盘**了。重启应用后名单还在（store 是唯一读源）。
      expect(store.reports.single.targetId, 'peer-9');
      expect(store.reports.single.blocked, isTrue);
    });

    test('同一个人举报两次不会在名单里叠两行', () async {
      final ReachlyStore store = await freshStore();
      final ProviderContainer c = containerWith(store);
      final SessionNotifier n = c.read(sessionProvider.notifier);

      await n.submitReport(
          targetId: 'peer-9', targetName: 'Nina', reasonCode: 'spam', block: true);
      await n.submitReport(
          targetId: 'peer-9',
          targetName: 'Nina',
          reasonCode: 'harassment',
          block: true);

      expect(c.read(sessionProvider).reports.length, 1, reason: '应当就地更新');
      expect(c.read(sessionProvider).reports.single.reasonCode, 'harassment',
          reason: '后一次的原因应该覆盖前一次');
    });

    test('没有 uid 时不给屏蔽位 —— 拦不住的屏蔽比不屏蔽更糟', () async {
      final ReachlyStore store = await freshStore();
      final ProviderContainer c = containerWith(store);

      await c.read(sessionProvider.notifier).submitReport(
            targetId: '',
            targetName: 'Someone',
            reasonCode: 'other',
            block: true,
          );

      final SessionState s = c.read(sessionProvider);
      expect(s.reports.length, 1, reason: '举报本身仍然记下来');
      expect(s.reports.single.blocked, isFalse,
          reason: '来电拦截按 uid 比对，没有 uid 的屏蔽位永远不会命中，'
              '写 true 只会让页面继续撒一个谎');
      expect(s.isBlocked(''), isFalse, reason: '空 uid 一律不算命中');
    });

    test('开关关掉时只记录、不屏蔽', () async {
      final ReachlyStore store = await freshStore();
      final ProviderContainer c = containerWith(store);

      await c.read(sessionProvider.notifier).submitReport(
            targetId: 'peer-3',
            targetName: 'Kim',
            reasonCode: 'other',
            block: false,
          );

      expect(c.read(sessionProvider).isBlocked('peer-3'), isFalse);
      expect(c.read(sessionProvider).reports.length, 1);
    });
  });

  group('[行为] 解除屏蔽：只翻屏蔽位，不删记录', () {
    test('unblock 之后拦不住了，但举报历史还在', () async {
      final ReachlyStore store = await freshStore();
      final ProviderContainer c = containerWith(store);
      final SessionNotifier n = c.read(sessionProvider.notifier);

      await n.submitReport(
          targetId: 'peer-4', targetName: 'Lee', reasonCode: 'spam', block: true);
      expect(c.read(sessionProvider).isBlocked('peer-4'), isTrue);

      await n.unblockAccount('peer-4');

      final SessionState s = c.read(sessionProvider);
      expect(s.isBlocked('peer-4'), isFalse, reason: '解除后必须能再打进来');
      expect(s.blockedAccounts, isEmpty, reason: '名单页应回到空态');
      expect(s.reports.length, 1,
          reason: '解除屏蔽不是撤回举报 —— 记录要留着');
      expect(store.reports.single.blocked, isFalse, reason: '落盘的也要翻过来');
    });

    test('解除一个不存在的人不会破坏现有名单', () async {
      final ReachlyStore store = await freshStore();
      final ProviderContainer c = containerWith(store);
      final SessionNotifier n = c.read(sessionProvider.notifier);

      await n.submitReport(
          targetId: 'peer-5', targetName: 'Ana', reasonCode: 'spam', block: true);
      await n.unblockAccount('peer-does-not-exist');

      expect(c.read(sessionProvider).isBlocked('peer-5'), isTrue);
    });
  });
}
