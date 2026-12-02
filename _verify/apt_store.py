import io

# ---------- store ----------
p = "lib/core/repository/reachly_store.dart"
s = io.open(p, encoding="utf-8").read()
if "appointments" not in s:
    s = s.replace(
        "  static const String _kShopEquipped = 'reachly.shop_equipped';",
        """  static const String _kShopEquipped = 'reachly.shop_equipped';

  /// 预约（§13.5.4）。本地权威，云端仅备份。
  static const String _kAppointments = 'reachly.appointments';""",
        1,
    )
    s = s.replace(
        "  Future<List<Achievement>> loadAchievementTemplates() async {",
        """  List<Appointment> get appointments {
    final String? raw = _prefs.getString(_kAppointments);
    if (raw == null) return const <Appointment>[];
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Appointment.fromJson((e as Map).cast<String, dynamic>()))
        .whereType<Appointment>()
        .toList();
  }

  Future<void> saveAppointments(List<Appointment> items) async {
    await _prefs.setString(
      _kAppointments,
      jsonEncode(items.map((a) => a.toJson()).toList()),
    );
  }

  Future<List<Achievement>> loadAchievementTemplates() async {""",
        1,
    )
    if "models/appointment.dart" not in s:
        s = s.replace(
            "import '../models/quest.dart';",
            "import '../models/appointment.dart';\nimport '../models/quest.dart';",
            1,
        )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# ---------- provider ----------
p = "lib/core/providers/reachly_providers.dart"
s = io.open(p, encoding="utf-8").read()

if "appointments" not in s:
    s = s.replace(
        """    this.ownedItems = const <String>{},
    this.equipped = const <String, String>{},
  });""",
        """    this.ownedItems = const <String>{},
    this.equipped = const <String, String>{},
    this.appointments = const <Appointment>[],
  });""",
        1,
    )
    s = s.replace(
        """  /// 已装备：slotKey → itemId。
  final Map<String, String> equipped;""",
        """  /// 已装备：slotKey → itemId。
  final Map<String, String> equipped;

  /// 预约列表（本地权威）。
  final List<Appointment> appointments;

  /// 下一个还没到点的预约（首页/好友页用）。
  Appointment? get nextAppointment {
    final List<Appointment> open =
        appointments.where((a) => a.isOpen).toList()
          ..sort((a, b) => a.startAtUtc.compareTo(b.startAtUtc));
    return open.isEmpty ? null : open.first;
  }""",
        1,
    )
    s = s.replace(
        """      shopItems: shopItems,
      ownedItems: _store.ownedItems,
      equipped: _store.equippedItems,
    );""",
        """      shopItems: shopItems,
      ownedItems: _store.ownedItems,
      equipped: _store.equippedItems,
      appointments: _sweepAppointments(_store.appointments, DateTime.now().toUtc()),
    );""",
        1,
    )

    # 建预约 / 取消 + 过期清扫
    anchor = "  /// 购买装扮（§13.5.3）。"
    methods = '''  /// 一次清扫：把到点没接通的标 missed、把 24h 没响应的标 expired。
  ///
  /// 放成纯函数方便测试，也让 build 与 UI 刷新走同一条路径。
  static List<Appointment> _sweepAppointments(
    List<Appointment> items,
    DateTime nowUtc,
  ) {
    bool changed = false;
    final List<Appointment> out = items.map((Appointment a) {
      Appointment next = AppointmentGuard.applyMissed(a, nowUtc);
      if (next.status == AppointmentStatus.pending && next.shouldExpire(nowUtc)) {
        next = next.copyWith(status: AppointmentStatus.expired);
      }
      if (next.status != a.status) changed = true;
      return next;
    }).toList();
    return changed ? out : items;
  }

  /// 建一个预约（§13.5.4）。
  ///
  /// 返回的不是 bool 而是具体原因：UI 需要区分「太近」「名额满」
  /// 「今天已经约过他」，否则用户只会看到一句没用的「操作失败」。
  Future<AppointmentIssue> createAppointment({
    required Friend friend,
    required DateTime startAtUtc,
    required int durationMin,
    String? note,
  }) async {
    final ReachlyData current = state.requireValue;
    final DateTime nowUtc = DateTime.now().toUtc();
    final AppointmentCheck check = AppointmentGuard.canCreate(
      nowUtc: nowUtc,
      startAtUtc: startAtUtc,
      friendId: friend.id,
      existing: current.appointments,
    );
    if (!check.ok) return check.issue;

    final Appointment appointment = Appointment(
      id: 'ap_${nowUtc.millisecondsSinceEpoch}',
      creatorUid: _store.userId,
      inviteeUid: friend.id,
      inviteeName: friend.name,
      startAtUtc: startAtUtc,
      durationMin: durationMin,
      status: AppointmentStatus.pending,
      creatorTz: DateTime.now().timeZoneName,
      createdAtUtc: nowUtc,
      note: note,
    );

    final List<Appointment> items = <Appointment>[
      ...current.appointments,
      appointment,
    ];
    await _store.saveAppointments(items);
    state = AsyncData(_withAppointments(current, items));
    return AppointmentIssue.ok;
  }

  /// 取消一个预约（双方都可取消）。
  Future<bool> cancelAppointment(String id) async {
    final ReachlyData current = state.requireValue;
    final int idx = current.appointments.indexWhere((a) => a.id == id);
    if (idx < 0) return false;
    final Appointment a = current.appointments[idx];
    if (!a.isOpen) return false;
    final List<Appointment> items = <Appointment>[...current.appointments];
    items[idx] = a.copyWith(
      status: AppointmentStatus.cancelled,
      cancelledBy: _store.userId,
    );
    await _store.saveAppointments(items);
    state = AsyncData(_withAppointments(current, items));
    return true;
  }

  ReachlyData _withAppointments(ReachlyData base, List<Appointment> items) {
    return ReachlyData(
      stats: base.stats,
      friends: base.friends,
      quests: base.quests,
      achievements: base.achievements,
      progress: base.progress,
      questProgress: base.questProgress,
      unlocked: base.unlocked,
      achievementProgress: base.achievementProgress,
      counters: base.counters,
      callHistory: base.callHistory,
      challenge: base.challenge,
      challengeClaimed: base.challengeClaimed,
      shopItems: base.shopItems,
      ownedItems: base.ownedItems,
      equipped: base.equipped,
      appointments: items,
    );
  }

'''
    assert anchor in s
    s = s.replace(anchor, methods + anchor, 1)

    if "models/appointment.dart" not in s:
        s = s.replace(
            "import '../models/call_record.dart';",
            "import '../models/appointment.dart';\nimport '../models/call_record.dart';",
            1,
        )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("appointment store+provider ok")
