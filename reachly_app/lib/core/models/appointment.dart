/// 预约状态（§13.5.4）。
///
/// ```
/// pending ──接受──▶ accepted ──接通──▶ completed
///    │                 ├──超时15min──▶ missed
///    │                 └──取消──────▶ cancelled
///    ├──拒绝──▶ declined
///    └──24h 无响应──▶ expired
/// ```
enum AppointmentStatus {
  pending,
  accepted,
  declined,
  cancelled,
  completed,
  missed,
  expired,
}

extension AppointmentStatusX on AppointmentStatus {
  bool get isOpen => this == AppointmentStatus.pending || this == AppointmentStatus.accepted;
  bool get isFinal => !isOpen;

  static AppointmentStatus fromName(String? raw) => switch (raw) {
        'accepted' => AppointmentStatus.accepted,
        'declined' => AppointmentStatus.declined,
        'cancelled' => AppointmentStatus.cancelled,
        'completed' => AppointmentStatus.completed,
        'missed' => AppointmentStatus.missed,
        'expired' => AppointmentStatus.expired,
        _ => AppointmentStatus.pending,
      };
}

/// 预约规则（集中在这里，UI 与 provider 都读同一份，避免各写一套数字）。
class AppointmentRules {
  const AppointmentRules._();

  /// 至少要提前多久（分钟）。
  static const int minLeadMinutes = 30;

  /// 最多能提前多久（天）。
  static const int maxLeadDays = 30;

  /// 每人同时最多几个未完成预约。
  static const int maxUpcoming = 3;

  /// 同一对好友每天最多几个预约。
  static const int perFriendPerDay = 1;

  /// 对方多久不响应就自动失效。
  static const Duration responseWindow = Duration(hours: 24);

  /// 到点后多久没接通算错过。
  static const Duration missGrace = Duration(minutes: 15);

  /// 可选时长（分钟）。
  static const List<int> durations = <int>[15, 30, 60];

  /// 提醒时点：开始前 60 / 10 分钟，以及开始时刻。每次预约最多 3 条。
  static const List<int> reminderOffsets = <int>[60, 10, 0];

  /// 通知 id：必须稳定且互不冲突，否则取消时找不到自己排的那条。
  ///
  /// 用「预约 id + 提前分钟」哈希，而不是全局自增：自增值重启后会回退，
  /// 旧通知就再也取消不掉了。
  static int notificationIdFor(String appointmentId, int minutesBefore) {
    final int h = Object.hash(appointmentId, minutesBefore) & 0x7fffffff;
    return h == 0 ? 1 : h;
  }
}

/// 一次约定好的通话。
///
/// ## 为什么存 UTC + creatorTz
///
/// 双方可能在不同时区，且会跨夏令时。存本地时间会在 DST 那天差一小时；
/// 存 UTC 则永远只有一个真值，展示时再按各自时区换算（「他那边的 21:00」）。
class Appointment {
  const Appointment({
    required this.id,
    required this.creatorUid,
    required this.inviteeUid,
    required this.inviteeName,
    required this.startAtUtc,
    required this.durationMin,
    required this.status,
    required this.creatorTz,
    required this.createdAtUtc,
    this.respondedAtUtc,
    this.cancelledBy,
    this.note,
  });

  final String id;
  final String creatorUid;
  final String inviteeUid;
  final String inviteeName;
  final DateTime startAtUtc;
  final int durationMin;
  final AppointmentStatus status;
  final String creatorTz;

  /// 创建时刻（UTC）。判断 24h 未响应要用它，不能拿 startAt 猜。
  final DateTime createdAtUtc;
  final DateTime? respondedAtUtc;
  final String? cancelledBy;
  final String? note;

  bool get isOpen => status.isOpen;

  DateTime get endAtUtc => startAtUtc.add(Duration(minutes: durationMin));

  /// 展示用：本地时间。
  DateTime get startAtLocal => startAtUtc.toLocal();

  /// 是否已经过了「该开始」的时间。
  bool hasStarted(DateTime nowUtc) => !nowUtc.isBefore(startAtUtc);

  /// 是否已经超过宽限（可以判 missed）。
  bool isMissedBy(DateTime nowUtc) =>
      nowUtc.isAfter(startAtUtc.add(AppointmentRules.missGrace));

  /// 待确认且超过 24h 未响应。
  bool shouldExpire(DateTime nowUtc) =>
      status == AppointmentStatus.pending &&
      nowUtc.difference(createdAtUtc) > AppointmentRules.responseWindow;

  Appointment copyWith({
    AppointmentStatus? status,
    DateTime? respondedAtUtc,
    String? cancelledBy,
  }) {
    return Appointment(
      id: id,
      creatorUid: creatorUid,
      inviteeUid: inviteeUid,
      inviteeName: inviteeName,
      startAtUtc: startAtUtc,
      durationMin: durationMin,
      status: status ?? this.status,
      creatorTz: creatorTz,
      createdAtUtc: createdAtUtc,
      respondedAtUtc: respondedAtUtc ?? this.respondedAtUtc,
      cancelledBy: cancelledBy ?? this.cancelledBy,
      note: note,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'creatorUid': creatorUid,
        'inviteeUid': inviteeUid,
        'inviteeName': inviteeName,
        'startAtUtc': startAtUtc.toUtc().toIso8601String(),
        'durationMin': durationMin,
        'status': status.name,
        'creatorTz': creatorTz,
        'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
        'respondedAtUtc': respondedAtUtc?.toUtc().toIso8601String(),
        'cancelledBy': cancelledBy,
        'note': note,
      };

  static Appointment? fromJson(Map<String, dynamic> json) {
    final DateTime? start =
        DateTime.tryParse(json['startAtUtc'] as String? ?? '')?.toUtc();
    final String? id = json['id'] as String?;
    if (start == null || id == null || id.isEmpty) return null;
    return Appointment(
      id: id,
      creatorUid: (json['creatorUid'] as String?) ?? '',
      inviteeUid: (json['inviteeUid'] as String?) ?? '',
      inviteeName: (json['inviteeName'] as String?) ?? '',
      startAtUtc: start,
      durationMin: (json['durationMin'] as num?)?.toInt() ?? 30,
      status: AppointmentStatusX.fromName(json['status'] as String?),
      creatorTz: (json['creatorTz'] as String?) ?? '',
      createdAtUtc: DateTime.tryParse(json['createdAtUtc'] as String? ?? '')
              ?.toUtc() ??
          start,
      respondedAtUtc:
          DateTime.tryParse(json['respondedAtUtc'] as String? ?? '')?.toUtc(),
      cancelledBy: json['cancelledBy'] as String?,
      note: json['note'] as String?,
    );
  }
}

/// 创建预约的校验结果（UI 要能说清「为什么不行」）。
enum AppointmentIssue {
  ok,

  /// 太近：少于 30 分钟。
  tooSoon,

  /// 太远：超过 30 天。
  tooFar,

  /// 已有 3 个未完成预约。
  tooMany,

  /// 今天已经和这个人约过了。
  sameFriendToday,

  /// 时间不合法（比如结束时间已过）。
  invalidTime,
}

class AppointmentCheck {
  const AppointmentCheck(this.issue);

  final AppointmentIssue issue;

  bool get ok => issue == AppointmentIssue.ok;
}

/// 规则校验：纯函数，UI 预校验 + provider 兜底都调它。
class AppointmentGuard {
  const AppointmentGuard._();

  static AppointmentCheck canCreate({
    required DateTime nowUtc,
    required DateTime startAtUtc,
    required String friendId,
    required List<Appointment> existing,
  }) {
    final Duration lead = startAtUtc.difference(nowUtc);
    if (lead.inMinutes < AppointmentRules.minLeadMinutes) {
      return const AppointmentCheck(AppointmentIssue.tooSoon);
    }
    if (lead.inDays > AppointmentRules.maxLeadDays) {
      return const AppointmentCheck(AppointmentIssue.tooFar);
    }

    final List<Appointment> open =
        existing.where((a) => a.isOpen).toList();
    if (open.length >= AppointmentRules.maxUpcoming) {
      return const AppointmentCheck(AppointmentIssue.tooMany);
    }

    final DateTime startLocal = startAtUtc.toLocal();
    final bool sameFriendSameDay = open.any((a) {
      if (a.inviteeUid != friendId) return false;
      final DateTime d = a.startAtLocal;
      return d.year == startLocal.year &&
          d.month == startLocal.month &&
          d.day == startLocal.day;
    });
    if (sameFriendSameDay) {
      return const AppointmentCheck(AppointmentIssue.sameFriendToday);
    }

    return const AppointmentCheck(AppointmentIssue.ok);
  }

  /// 到点未接通 → missed（只对 accepted 生效）。
  static Appointment applyMissed(Appointment a, DateTime nowUtc) {
    if (a.status != AppointmentStatus.accepted) return a;
    if (!a.isMissedBy(nowUtc)) return a;
    return a.copyWith(status: AppointmentStatus.missed);
  }
}
