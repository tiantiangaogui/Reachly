import io
import json

# ---------- 1) 模型：通知 id 与提醒时点 ----------
p = "lib/core/models/appointment.dart"
s = io.open(p, encoding="utf-8").read()
if "reminderOffsets" not in s:
    s = s.replace(
        """  /// 可选时长（分钟）。
  static const List<int> durations = <int>[15, 30, 60];""",
        """  /// 可选时长（分钟）。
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
  }""",
        1,
    )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# ---------- 2) Notifier 接口 + 两个实现 ----------
p = "lib/core/services/notification_service.dart"
s = io.open(p, encoding="utf-8").read()
if "scheduleOnce" not in s:
    s = s.replace(
        """  Future<void> cancelAll();
}""",
        """  /// 一次性提醒（预约用）。时间已过则静默跳过，不补发。
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime whenLocal,
  });

  /// 取消单条提醒（按 id）。
  Future<void> cancel(int id);

  Future<void> cancelAll();
}""",
        1,
    )
    # Noop
    s = s.replace(
        """  @override
  Future<void> showNow({required String title, required String body}) async {}""",
        """  @override
  Future<void> showNow({required String title, required String body}) async {}

  @override
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime whenLocal,
  }) async {}

  @override
  Future<void> cancel(int id) async {}""",
        1,
    )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# ---------- 3) LocalNotifier 实现 ----------
p = "lib/core/services/local_notifier.dart"
s = io.open(p, encoding="utf-8").read()
if "scheduleOnce" not in s:
    anchor = "  @override\n  Future<void> showNow("
    impl = """  @override
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime whenLocal,
  }) async {
    if (!_ready) return;
    final tz.TZDateTime when = tz.TZDateTime.from(whenLocal, tz.local);
    // 时间已过就不排：补发一条「20:00 的通话」在 20:40 弹出来，比不弹更糟。
    if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: when,
      notificationDetails: _details(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      // 一次性：不传 matchDateTimeComponents，否则会变成每天同一时刻重复。
    );
  }

  @override
  Future<void> cancel(int id) async {
    if (!_ready) return;
    await _plugin.cancel(id: id);
  }

"""
    assert anchor in s
    s = s.replace(anchor, impl + anchor, 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# ---------- 4) ARB：提醒文案 ----------
KEYS = {
    "appointNotifTitle": ("Call with {name}", "和 {name} 的通話", "和 {name} 的通话", "Llamada con {name}", "Ligação com {name}", "Appel avec {name}", "Anruf mit {name}", "Chiamata con {name}"),
    "appointNotifHour": ("In an hour", "一小時後", "一小时后", "En una hora", "Em uma hora", "Dans une heure", "In einer Stunde", "Tra un'ora"),
    "appointNotifTen": ("In 10 minutes", "10 分鐘後", "10 分钟后", "En 10 minutos", "Em 10 minutos", "Dans 10 minutes", "In 10 Minuten", "Tra 10 minuti"),
    "appointNotifNow": ("You can start now", "現在可以開始了", "现在可以开始了", "Ya puedes empezar", "Já pode começar", "Vous pouvez commencer", "Du kannst jetzt starten", "Puoi iniziare ora"),
}
for path, idx in [
    ("lib/l10n/app_en.arb", 0), ("lib/l10n/app_zh_Hant.arb", 1), ("lib/l10n/app_zh.arb", 2),
    ("lib/l10n/app_es.arb", 3), ("lib/l10n/app_pt.arb", 4), ("lib/l10n/app_fr.arb", 5),
    ("lib/l10n/app_de.arb", 6), ("lib/l10n/app_it.arb", 7),
]:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in KEYS.items():
        d[k] = v[idx]
    if idx == 0:
        d["@appointNotifTitle"] = {"placeholders": {"name": {"type": "String"}}}
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )
print("notifier + ARB ok")
