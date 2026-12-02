import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/models/appointment.dart';

/// 预约提醒的 id 与调度方式（§13.5.4）。
///
/// 这类 bug 不会崩，只会"静默地不响"：id 冲突导致后一条覆盖前一条、
/// 用每日重复模式导致昨天的预约今天还响、时间已过还补发一条迟到的提醒。
void main() {
  group('[预约提醒] 通知 id', () {
    test('同一预约同一时点，id 稳定', () {
      final int a = AppointmentRules.notificationIdFor('ap_123', 60);
      final int b = AppointmentRules.notificationIdFor('ap_123', 60);
      expect(a, b);
    });

    test('同一预约的三个时点互不冲突', () {
      final Set<int> ids = AppointmentRules.reminderOffsets
          .map((m) => AppointmentRules.notificationIdFor('ap_123', m))
          .toSet();
      expect(ids.length, AppointmentRules.reminderOffsets.length);
    });

    test('不同预约互不冲突（抽样 50 个，不能有碰撞）', () {
      final Set<int> ids = <int>{};
      for (int i = 0; i < 50; i++) {
        ids.add(AppointmentRules.notificationIdFor('ap_$i', 10));
      }
      expect(ids.length, 50);
    });

    test('id 必须是正数（Android 负 id 行为未定义）', () {
      for (final int m in AppointmentRules.reminderOffsets) {
        expect(AppointmentRules.notificationIdFor('ap_x', m), greaterThan(0));
      }
    });

    test('提醒时点就是 60 / 10 / 0', () {
      expect(AppointmentRules.reminderOffsets, <int>[60, 10, 0]);
    });
  });

  group('[预约提醒] 调度方式', () {
    test('一次性提醒不能带 matchDateTimeComponents（否则每天重复）', () {
      final String src =
          File('lib/core/services/local_notifier.dart').readAsStringSync();
      final int start = src.indexOf('Future<void> scheduleOnce');
      expect(start, greaterThan(0));
      final int end = src.indexOf('Future<void> cancel(int id)', start);
      // 注释里也会出现这个词（"不传 matchDateTimeComponents"），先剔掉注释
      final String body = src
          .substring(start, end)
          .split(String.fromCharCode(10))
          .where((String l) => !l.trimLeft().startsWith('//'))
          .join(String.fromCharCode(10));
      expect(body.contains('matchDateTimeComponents'), isFalse,
          reason: '一次性提醒带上它就会变成每天同一时刻重复，'
              '表现为「昨天的约今天还在响」');
    });

    test('时间已过不排（不补发迟到的提醒）', () {
      final String src =
          File('lib/core/services/local_notifier.dart').readAsStringSync();
      final int start = src.indexOf('Future<void> scheduleOnce');
      final int end = src.indexOf('Future<void> cancel(int id)', start);
      final String body = src.substring(start, end);
      expect(body.contains('isAfter'), isTrue);
    });

    test('取消预约时会撤掉提醒', () {
      final String src =
          File('lib/core/providers/reachly_providers.dart').readAsStringSync();
      final int start = src.indexOf('Future<bool> cancelAppointment');
      expect(start, greaterThan(0));
      final int end = src.indexOf('ReachlyData _withAppointments', start);
      final String body = src.substring(start, end);
      expect(body.contains('notificationIdFor'), isTrue,
          reason: '取消后还响，用户会以为取消没生效');
    });
  });
}
