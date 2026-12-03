import io

# ---------- 1) store ----------
p = "lib/core/repository/reachly_store.dart"
s = io.open(p, encoding="utf-8").read()
if "bondMilestones" not in s:
    s = s.replace(
        "  static const String _kAppointments = 'reachly.appointments';",
        """  static const String _kAppointments = 'reachly.appointments';

  /// 关系里程碑：friendId → [{id, at}]（幂等键是 (friendId, milestoneId)）。
  static const String _kBondMilestones = 'reachly.bond_milestones';""",
        1,
    )
    s = s.replace(
        "  List<Appointment> get appointments {",
        """  /// 已解锁的里程碑：friendId → 里程碑 id 列表。
  Map<String, List<String>> get bondMilestones {
    final String? raw = _prefs.getString(_kBondMilestones);
    if (raw == null) return <String, List<String>>{};
    final Map<String, dynamic> json =
        (jsonDecode(raw) as Map).cast<String, dynamic>();
    return json.map(
      (k, v) => MapEntry(k, (v as List).map((e) => e.toString()).toList()),
    );
  }

  Future<void> saveBondMilestones(Map<String, List<String>> data) async {
    await _prefs.setString(_kBondMilestones, jsonEncode(data));
  }

  List<Appointment> get appointments {""",
        1,
    )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# ---------- 2) provider ----------
p = "lib/core/providers/reachly_providers.dart"
s = io.open(p, encoding="utf-8").read()

if "bondMilestones" not in s:
    # ReachlyData 字段
    s = s.replace(
        """    this.appointments = const <Appointment>[],
  });""",
        """    this.appointments = const <Appointment>[],
    this.bondMilestones = const <String, List<String>>{},
  });""",
        1,
    )
    s = s.replace(
        """  /// 预约列表（本地权威）。
  final List<Appointment> appointments;""",
        """  /// 预约列表（本地权威）。
  final List<Appointment> appointments;

  /// 每对好友已解锁的里程碑 id。
  final Map<String, List<String>> bondMilestones;

  bool hasMilestone(String friendId, BondMilestoneId id) =>
      (bondMilestones[friendId] ?? const <String>[]).contains(id.name);""",
        1,
    )
    s = s.replace(
        """      appointments: _sweepAppointments(_store.appointments, DateTime.now().toUtc()),
    );""",
        """      appointments: _sweepAppointments(_store.appointments, DateTime.now().toUtc()),
      bondMilestones: _store.bondMilestones,
    );""",
        1,
    )
    if "models/bond_milestone.dart" not in s:
        s = s.replace(
            "import '../models/appointment.dart';",
            "import '../models/appointment.dart';\nimport '../models/bond_milestone.dart';",
            1,
        )

    # settle：结算后补发里程碑奖励
    old = """    final List<Achievement> newly = AchievementEngine.newlyUnlocked("""
    new = """    // 5.5 关系里程碑：用刚更新的好友计数判一次，只补发「新解锁」的。
    //
    // 放在这里而不是 BondRules.advance 里：advance 是纯函数、只改计数；
    // 发奖需要读写余额与幂等集合，属于 provider 的职责。
    final Friend updatedFriend =
        friends.firstWhere((Friend f) => f.id == friend.id, orElse: () => friend);
    final Set<String> already =
        (current.bondMilestones[friend.id] ?? const <String>[]).toSet();
    final List<BondMilestone> justEarned = BondMilestones.earned(updatedFriend, now)
        .where((BondMilestone m) => !already.contains(m.id.name))
        .toList();
    int milestoneEmber = 0;
    if (justEarned.isNotEmpty) {
      for (final BondMilestone m in justEarned) {
        milestoneEmber += m.ember;
      }
    }
    final Map<String, List<String>> milestones =
        Map<String, List<String>>.from(current.bondMilestones);
    if (justEarned.isNotEmpty) {
      milestones[friend.id] = <String>[
        ...already,
        ...justEarned.map((BondMilestone m) => m.id.name),
      ];
    }
    final UserStats finalStats = justEarned.isEmpty
        ? stats
        : stats.applyReward(
            ember: milestoneEmber,
            xp: 0,
            additionalSeconds: 0,
            distinctFriend: false,
            streakAdvanced: false,
          );

    final List<Achievement> newly = AchievementEngine.newlyUnlocked("""
    assert old in s
    s = s.replace(old, new, 1)

    # 用 finalStats 持久化与重建
    s = s.replace("    await _store.saveStats(stats);", "    await _store.saveStats(finalStats);", 1)
    if justEarned_needed := True:
        pass
    s = s.replace(
        """    state = AsyncData(ReachlyData(
      stats: stats,""",
        """    state = AsyncData(ReachlyData(
      stats: finalStats,""",
        1,
    )
    s = s.replace(
        """      appointments: _sweepAppointments(_store.appointments, DateTime.now().toUtc()),
    ));

    return newly;""",
        """      appointments: _sweepAppointments(_store.appointments, DateTime.now().toUtc()),
      bondMilestones: milestones,
    ));

    return newly;""",
        1,
    )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("bond provider ok")
