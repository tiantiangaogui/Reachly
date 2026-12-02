import io

# 1) unlock：单独一行，没有 label: 前缀
p = "lib/features/achievements/unlock_page.dart"
s = io.open(p, encoding="utf-8").read()
s = s.replace("                      'Back to Today',",
              "                      AppL10n.of(context).rewardBackToToday,", 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# 2) report：两条长文本的结束标记与源码不一致（第二条结尾没有逗号）
p = "lib/features/settings/report_page.dart"
s = io.open(p, encoding="utf-8").read()
if "l10n/app_localizations.dart" not in s:
    s = s.replace(
        "import '../../app/widgets/common.dart';",
        "import '../../app/widgets/common.dart';\nimport '../../l10n/app_localizations.dart';",
        1,
    )


def block(text, start, end, repl):
    i = text.index(start)
    j = text.index(end, i) + len(end)
    return text[:i] + repl + text[j:]


s = block(s, "'Reports are anonymous", "who reported them.',", "AppL10n.of(context).reportAnonymousNote,")
s = block(s, "'They have been blocked", "you blocked them.'", "AppL10n.of(context).reportBlockedNote")

pairs = [
    ("'Also block this person'", "AppL10n.of(context).reportAlsoBlock"),
    ("label: 'Submit report'", "label: AppL10n.of(context).reportSubmit"),
    ("'Submitting…'", "AppL10n.of(context).reportSubmitting"),
    ("'Thanks for telling us'", "AppL10n.of(context).reportThanks"),
    ("'They will not be able to call you'", "AppL10n.of(context).reportWillNotCall"),
    ("label: 'Back to Today'", "label: AppL10n.of(context).rewardBackToToday"),
    ("semanticLabel: 'Back'", "semanticLabel: AppL10n.of(context).commonBack"),
]
missed = []
for a, b in pairs:
    if a in s:
        s = s.replace(a, b, 1)
    else:
        missed.append(a[:40])
# 标题单独处理：避免把 'Report' 出现在其他句子里
s = s.replace("'Report',", "AppL10n.of(context).reportTitle,", 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("report 未命中:", missed)
