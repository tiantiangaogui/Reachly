import io
import json

K = {
    "judgeBothStayed": ("Both stayed", "雙方都在"),
    "judgeCallConnected": ("Call connected", "通話已接通"),
    "judgeCameraOn": ("Camera on", "鏡頭已開啟"),
    "judgeConnectionQuality": ("Connection quality", "連線品質"),
    "judgeDailyLimit": ("Daily limit", "今日次數已滿"),
    "judgeRightPerson": ("Right person", "對象正確"),
    "judgeTimeAccumulated": ("Time accumulated", "已累積時長"),
    "judgeLongEnough": ("Long enough", "時長足夠"),
    "judgeUnstable": ("Connection too unstable to count", "連線太不穩，不計入"),
    "slotMornings": ("6am – 12pm", "早上 6 點 – 中午 12 點"),
    "slotAfternoons": ("12pm – 5pm", "中午 12 點 – 下午 5 點"),
    "slotEvenings": ("5pm – 10pm", "下午 5 點 – 晚上 10 點"),
    "slotWeekends": ("Weekends", "週末"),
}

for path, idx in [("lib/l10n/app_en.arb", 0), ("lib/l10n/app_zh.arb", 1), ("lib/l10n/app_zh_Hant.arb", 1)]:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in K.items():
        d[k] = v[idx]
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )

# quest_judge：加展示层映射（模型本身不持有 l10n）
p = "lib/core/utils/quest_judge.dart"
s = io.open(p, encoding="utf-8").read()
if "judgeLabelOf" not in s:
    s = s.replace(
        "import '../models/call_record.dart';",
        "import '../../l10n/app_localizations.dart';\nimport '../models/call_record.dart';",
        1,
    )
    s += """

/// 判定步骤的展示名：模型里存英文原文（判据用），展示时再翻。
/// 不做字符串匹配之外的耦合 —— 改判据文案时记得同步这里。
String judgeLabelOf(AppL10n l10n, String raw) => switch (raw) {
      'Both stayed' => l10n.judgeBothStayed,
      'Call connected' => l10n.judgeCallConnected,
      'Camera on' => l10n.judgeCameraOn,
      'Connection quality' => l10n.judgeConnectionQuality,
      'Daily limit' => l10n.judgeDailyLimit,
      'Right person' => l10n.judgeRightPerson,
      'Time accumulated' => l10n.judgeTimeAccumulated,
      'Long enough' => l10n.judgeLongEnough,
      'Connection too unstable to count' => l10n.judgeUnstable,
      _ => raw,
    };
"""
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# 时段标签
p = "lib/core/models/active_slots.dart"
s = io.open(p, encoding="utf-8").read()
if "slotLabelOf" not in s:
    s = s.replace(
        "enum ActiveSlot",
        "import '../../l10n/app_localizations.dart';\n\nenum ActiveSlot",
        1,
    ) if "enum ActiveSlot" in s else s
    s += """

/// 时段展示名。数据里存的是 id 与英文区间，展示时按语言取。
String slotLabelOf(AppL10n l10n, String id, String fallback) => switch (id) {
      'mornings' => l10n.slotMornings,
      'afternoons' => l10n.slotAfternoons,
      'evenings' => l10n.slotEvenings,
      'weekends' => l10n.slotWeekends,
      _ => fallback,
    };
"""
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# 展示点 1：通话摘要里的判定步骤
p = "lib/features/call/call_summary_page.dart"
s = io.open(p, encoding="utf-8").read()
s = s.replace("                          step.label,",
              "                          judgeLabelOf(AppL10n.of(context), step.label),", 1)
if "core/utils/quest_judge.dart" not in s:
    s = s.replace("import '../../l10n/app_localizations.dart';",
                  "import '../../core/utils/quest_judge.dart';\nimport '../../l10n/app_localizations.dart';", 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# 展示点 2：可通话时段的标签
p = "lib/features/settings/settings_page.dart"
s = io.open(p, encoding="utf-8").read()
s = s.replace("final String label = ActiveSlots.labels[slot] ?? slot;",
              "final String label = slotLabelOf(AppL10n.of(context), slot, ActiveSlots.labels[slot] ?? slot);", 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("done")
