import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/models/appointment.dart';

/// 预约规则与状态机（§13.5.4）。
///
/// 这块的 bug 都很"安静"：提前量算错 → 用户约不了 30 分钟内；时区算错 →
/// 对方看到的时间差一小时；24h 不失效 → 列表里堆着永远等不到的邀请。
/// 所以全部用纯函数测，不依赖 UI。
Appointment _a({
  required DateTime startUtc,
  required DateTime createdAtUtc,
  AppointmentStatus status = AppointmentStatus.accepted,
  String friend = 'f1',
}) =>
    Appointment(
      id: 'a1',
      creatorUid: 'me',
      inviteeUid: friend,
      inviteeName: 'Alex',
      startAtUtc: startUtc,
      durationMin: 30,
      status: status,
      creatorTz: 'Asia/Shanghai',
      createdAtUtc: createdAtUtc,
    );

void main() {
  final DateTime now = DateTime.utc(2026, 12, 3, 12);

  group('[预约] 创建校验', () {
    test('30 分钟以内不行', () {
      final AppointmentCheck c = AppointmentGuard.canCreate(
        nowUtc: now,
        startAtUtc: now.add(const Duration(minutes: 29)),
        friendId: 'f1',
        existing: <Appointment>[],
      );
      expect(c.issue, AppointmentIssue.tooSoon);
    });

    test('刚好 30 分钟可以', () {
      final AppointmentCheck c = AppointmentGuard.canCreate(
        nowUtc: now,
        startAtUtc: now.add(const Duration(minutes: 30)),
        friendId: 'f1',
        existing: <Appointment>[],
      );
      expect(c.ok, isTrue);
    });

    test('超过 30 天不行', () {
      final AppointmentCheck c = AppointmentGuard.canCreate(
        nowUtc: now,
        startAtUtc: now.add(const Duration(days: 31)),
        friendId: 'f1',
        existing: <Appointment>[],
      );
      expect(c.issue, AppointmentIssue.tooFar);
    });

    test('已有 3 个未完成预约时不能再建', () {
      final List<Appointment> existing = List<Appointment>.generate(
        3,
        (int i) => _a(
          startUtc: now.add(Duration(days: i + 1)),
          createdAtUtc: now,
          friend: 'f$i',
        ),
      );
      final AppointmentCheck c = AppointmentGuard.canCreate(
        nowUtc: now,
        startAtUtc: now.add(const Duration(days: 5)),
        friendId: 'f9',
        existing: existing,
      );
      expect(c.issue, AppointmentIssue.tooMany);
    });

    test('已结束的预约不占名额', () {
      final List<Appointment> existing = List<Appointment>.generate(
        3,
        (int i) => _a(
          startUtc: now.add(Duration(days: i + 1)),
          createdAtUtc: now,
          status: AppointmentStatus.completed,
          friend: 'f$i',
        ),
      );
      final AppointmentCheck c = AppointmentGuard.canCreate(
        nowUtc: now,
        startAtUtc: now.add(const Duration(days: 5)),
        friendId: 'f9',
        existing: existing,
      );
      expect(c.ok, isTrue);
    });

    test('同一好友同一天只能约一次', () {
      final DateTime tomorrow = now.add(const Duration(days: 1));
      final Appointment existing = _a(
        startUtc: tomorrow,
        createdAtUtc: now,
        friend: 'f1',
      );
      final AppointmentCheck c = AppointmentGuard.canCreate(
        nowUtc: now,
        startAtUtc: tomorrow.add(const Duration(hours: 3)),
        friendId: 'f1',
        existing: <Appointment>[existing],
      );
      expect(c.issue, AppointmentIssue.sameFriendToday);
    });

    test('同一好友换一天可以', () {
      final Appointment existing = _a(
        startUtc: now.add(const Duration(days: 1)),
        createdAtUtc: now,
        friend: 'f1',
      );
      final AppointmentCheck c = AppointmentGuard.canCreate(
        nowUtc: now,
        startAtUtc: now.add(const Duration(days: 2)),
        friendId: 'f1',
        existing: <Appointment>[existing],
      );
      expect(c.ok, isTrue);
    });
  });

  group('[预约] 状态与超时', () {
    test('开始 +15 分钟后判 missed', () {
      final Appointment a = _a(
        startUtc: now,
        createdAtUtc: now.subtract(const Duration(days: 1)),
      );
      expect(a.isMissedBy(now.add(const Duration(minutes: 14))), isFalse);
      expect(a.isMissedBy(now.add(const Duration(minutes: 16))), isTrue);
      expect(
        AppointmentGuard.applyMissed(a, now.add(const Duration(minutes: 20)))
            .status,
        AppointmentStatus.missed,
      );
    });

    test('待确认的不判 missed', () {
      final Appointment a = _a(
        startUtc: now,
        createdAtUtc: now,
        status: AppointmentStatus.pending,
      );
      expect(
        AppointmentGuard.applyMissed(a, now.add(const Duration(hours: 1))).status,
        AppointmentStatus.pending,
      );
    });

    test('24h 未响应 → shouldExpire', () {
      final Appointment a = _a(
        startUtc: now.add(const Duration(days: 3)),
        createdAtUtc: now.subtract(const Duration(hours: 25)),
        status: AppointmentStatus.pending,
      );
      expect(a.shouldExpire(now), isTrue);
    });

    test('23h 未响应还不失效', () {
      final Appointment a = _a(
        startUtc: now.add(const Duration(days: 3)),
        createdAtUtc: now.subtract(const Duration(hours: 23)),
        status: AppointmentStatus.pending,
      );
      expect(a.shouldExpire(now), isFalse);
    });

    test('已接受的不会被 24h 规则清掉', () {
      final Appointment a = _a(
        startUtc: now.add(const Duration(days: 3)),
        createdAtUtc: now.subtract(const Duration(hours: 30)),
        status: AppointmentStatus.accepted,
      );
      expect(a.shouldExpire(now), isFalse);
    });

    test('只有 pending/accepted 算未完成', () {
      expect(AppointmentStatus.pending.isOpen, isTrue);
      expect(AppointmentStatus.accepted.isOpen, isTrue);
      for (final AppointmentStatus s in <AppointmentStatus>[
        AppointmentStatus.declined,
        AppointmentStatus.cancelled,
        AppointmentStatus.completed,
        AppointmentStatus.missed,
        AppointmentStatus.expired,
      ]) {
        expect(s.isOpen, isFalse, reason: '$s 不该算未完成');
      }
    });
  });

  group('[预约] 序列化', () {
    test('往返不丢字段，且时间保持 UTC', () {
      final Appointment a = _a(
        startUtc: DateTime.utc(2026, 12, 5, 12, 30),
        createdAtUtc: DateTime.utc(2026, 12, 3, 9),
        status: AppointmentStatus.pending,
      );
      final Appointment? b = Appointment.fromJson(a.toJson());
      expect(b, isNotNull);
      expect(b!.startAtUtc.isUtc, isTrue);
      expect(b.startAtUtc, a.startAtUtc);
      expect(b.status, AppointmentStatus.pending);
      expect(b.createdAtUtc, a.createdAtUtc);
    });

    test('坏数据返回 null，不抛异常', () {
      expect(Appointment.fromJson(<String, dynamic>{}), isNull);
      expect(
        Appointment.fromJson(<String, dynamic>{'id': 'x', 'startAtUtc': 'nonsense'}),
        isNull,
      );
    });
  });
}
