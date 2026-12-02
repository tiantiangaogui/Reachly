import io
import json

K = {
    "summaryWorking": ("Working out your results…", "正在整理你的結果…"),
    "summaryUnavailable": ("Your last call summary is no longer available.", "上一通電話的摘要已經不在了。"),
    "summaryWith": ("With", "對象"),
    "summaryType": ("Type", "類型"),
    "summaryBothStayed": ("You both stayed", "你們都待到最後"),
    "summaryShaky": ("Shaky connection", "連線不穩"),
}

for path, idx in [("lib/l10n/app_en.arb", 0), ("lib/l10n/app_zh.arb", 1), ("lib/l10n/app_zh_Hant.arb", 1)]:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in K.items():
        d[k] = v[idx]
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )

p = "lib/features/call/call_summary_page.dart"
s = io.open(p, encoding="utf-8").read()
pairs = [
    ("'Working out your results…'", "AppL10n.of(context).summaryWorking"),
    ("subtitle: 'Your last call summary is no longer available.'",
     "subtitle: AppL10n.of(context).summaryUnavailable"),
    ("if (j.bothStayed) const _QualityChip.good('You both stayed')",
     "if (j.bothStayed) _QualityChip.good(AppL10n.of(context).summaryBothStayed)"),
    ("if (!j.connectionGreat) const _QualityChip.warn('Shaky connection')",
     "if (!j.connectionGreat) _QualityChip.warn(AppL10n.of(context).summaryShaky)"),
    ("if (j.connectionGreat) const _QualityChip.neutral(AppL10n.of(context).summaryGreatConnection)",
     "if (j.connectionGreat) _QualityChip.neutral(AppL10n.of(context).summaryGreatConnection)"),
    ("_DetailRow(label: 'With'", "_DetailRow(label: AppL10n.of(context).summaryWith"),
    ("label: 'Type'", "label: AppL10n.of(context).summaryType"),
    ("? 'Video call'", "? AppL10n.of(context).callsVideo"),
    (": 'Voice call'", ": AppL10n.of(context).callsVoice"),
]
missed = []
for a, b in pairs:
    if a in s:
        s = s.replace(a, b, 1)
    else:
        missed.append(a[:44])
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("call_summary 未命中:", missed)

# router：CallSummaryPage 构造已非 const
p = "lib/app/router.dart"
s = io.open(p, encoding="utf-8").read()
s = s.replace("const CallSummaryPage()", "CallSummaryPage()")
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("router patched")
