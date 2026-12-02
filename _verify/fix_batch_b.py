import io
import json

K = {
    "summaryNoResult": ("We couldn't work out the results for this call.", "這通電話的結果算不出來。"),
    "summaryAlmost": ("Almost there!", "就差一點！"),
    "summaryCallEnded": ("Call ended", "通話結束"),
    "summaryDone": ("Done", "完成"),
    "summaryDuration": ("Duration", "通話時間"),
    "summaryGreatConnection": ("Great connection", "連線良好"),
    "summaryNoCall": ("No call to review", "沒有可回顧的通話"),
    "summaryQuestCheck": ("Quest check", "任務判定"),
    "summaryQuestCompleted": ("Quest completed!", "任務完成！"),
    "friendLoadError": ("Couldn't load this friend", "無法載入這位好友"),
    "friendBondProgress": ("Bond progress", "關係進度"),
    "friendCallsTogether": ("Calls together", "一起通話次數"),
    "friendInvite": ("Invite to Reachly", "邀請加入 Reachly"),
    "friendLastCall": ("Last call", "上次通話"),
    "friendMaxLevel": ("Max level", "最高等級"),
    "friendNoCalls": ("No calls yet. Be the first to reach out.", "還沒有通話紀錄。主動打給對方吧。"),
    "friendRecentCalls": ("Recent calls", "最近通話"),
    "friendReport": ("Report", "檢舉"),
    "unlockHeader": ("ACHIEVEMENT UNLOCKED", "成就解鎖"),
    "unlockNoBadges": ("No badges yet", "還沒有徽章"),
    "unlockEmptyHint": ("Complete your first quest to unlock one.", "完成第一個任務即可解鎖。"),
    "unlockRewardEarned": ("Reward earned", "已獲得獎勵"),
    "reportTitle": ("Report", "檢舉"),
    "reportAlsoBlock": ("Also block this person", "同時封鎖這個人"),
    "reportAnonymousNote": (
        "Reports are anonymous. We never tell the other person who reported them.",
        "檢舉是匿名的，我們不會告訴對方是誰檢舉的。",
    ),
    "reportSubmit": ("Submit report", "送出檢舉"),
    "reportSubmitting": ("Submitting…", "送出中…"),
    "reportThanks": ("Thanks for telling us", "謝謝你告訴我們"),
    "reportBlockedNote": (
        "They have been blocked. They can no longer call you, and they are not told that you blocked them.",
        "對方已被封鎖。他們無法再打電話給你，也不會知道你封鎖了他們。",
    ),
    "reportWillNotCall": ("They will not be able to call you", "對方將無法打電話給你"),
}

for path, idx in [("lib/l10n/app_en.arb", 0), ("lib/l10n/app_zh.arb", 1), ("lib/l10n/app_zh_Hant.arb", 1)]:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in K.items():
        d[k] = v[idx]
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )


def prep(p):
    s = io.open(p, encoding="utf-8").read()
    if "l10n/app_localizations.dart" not in s:
        for anchor in ["import '../../app/widgets/common.dart';", "import '../../app/theme/colors.dart';"]:
            if anchor in s:
                s = s.replace(
                    anchor,
                    anchor + "\nimport '../../l10n/app_localizations.dart';",
                    1,
                )
                break
    return s


def apply(p, pairs, blocks=()):
    s = prep(p)
    for start, end, repl in blocks:
        i = s.index(start)
        j = s.index(end, i) + len(end)
        s = s[:i] + repl + s[j:]
    missed = []
    for a, b in pairs:
        if a in s:
            s = s.replace(a, b, 1)
        else:
            missed.append(a[:44])
    io.open(p, "w", encoding="utf-8", newline="\n").write(s)
    print(p.split("/")[-1], "未命中:", missed)


apply(
    "lib/features/call/call_summary_page.dart",
    [
        ('"We couldn\'t work out the results for this call."', "AppL10n.of(context).summaryNoResult"),
        ("'Almost there!'", "AppL10n.of(context).summaryAlmost"),
        ("label: 'Back to Today'", "label: AppL10n.of(context).rewardBackToToday"),
        ("'Call ended'", "AppL10n.of(context).summaryCallEnded"),
        ("'Done'", "AppL10n.of(context).summaryDone"),
        ("'Duration'", "AppL10n.of(context).summaryDuration"),
        ("'Great connection'", "AppL10n.of(context).summaryGreatConnection"),
        ("'No call to review'", "AppL10n.of(context).summaryNoCall"),
        ("'Quest check'", "AppL10n.of(context).summaryQuestCheck"),
        ("'Quest completed!'", "AppL10n.of(context).summaryQuestCompleted"),
    ],
)

apply(
    "lib/features/friends/friend_detail_page.dart",
    [
        ('"Couldn\'t load this friend"', "AppL10n.of(context).friendLoadError"),
        ("'Bond progress'", "AppL10n.of(context).friendBondProgress"),
        ("'Calls together'", "AppL10n.of(context).friendCallsTogether"),
        ("'Invite to Reachly'", "AppL10n.of(context).friendInvite"),
        ("'Last call'", "AppL10n.of(context).friendLastCall"),
        ("'Max level'", "AppL10n.of(context).friendMaxLevel"),
        ("'No calls yet. Be the first to reach out.'", "AppL10n.of(context).friendNoCalls"),
        ("'Recent calls'", "AppL10n.of(context).friendRecentCalls"),
        ("'Report'", "AppL10n.of(context).friendReport"),
        ("semanticLabel: 'Back'", "semanticLabel: AppL10n.of(context).commonBack"),
    ],
)

apply(
    "lib/features/achievements/unlock_page.dart",
    [
        ("'ACHIEVEMENT UNLOCKED'", "AppL10n.of(context).unlockHeader"),
        ("'No badges yet'", "AppL10n.of(context).unlockNoBadges"),
        ("'Complete your first quest to unlock one.'", "AppL10n.of(context).unlockEmptyHint"),
        ("'Reward earned'", "AppL10n.of(context).unlockRewardEarned"),
        ("label: 'Back to Today'", "label: AppL10n.of(context).rewardBackToToday"),
    ],
)

apply(
    "lib/features/settings/report_page.dart",
    [
        ("'Report'", "AppL10n.of(context).reportTitle"),
        ("'Also block this person'", "AppL10n.of(context).reportAlsoBlock"),
        ("label: 'Submit report'", "label: AppL10n.of(context).reportSubmit"),
        ("'Submitting…'", "AppL10n.of(context).reportSubmitting"),
        ("'Thanks for telling us'", "AppL10n.of(context).reportThanks"),
        ("'They will not be able to call you'", "AppL10n.of(context).reportWillNotCall"),
        ("label: 'Back to Today'", "label: AppL10n.of(context).rewardBackToToday"),
        ("semanticLabel: 'Back'", "semanticLabel: AppL10n.of(context).commonBack"),
    ],
    blocks=[
        ("'Reports are anonymous", "who reported them.',", "AppL10n.of(context).reportAnonymousNote,"),
        ("'They have been blocked", "you blocked them.',", "AppL10n.of(context).reportBlockedNote,"),
    ],
)
