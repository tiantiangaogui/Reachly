import io
import json

K = {
    "catMoments": ("Moments", "時刻"),
    "questsTitle": ("Quests", "任務"),
    "questsToday": ("Today", "今天"),
    "questsThisWeek": ("This week", "本週"),
    "questsMonthlyChallenge": ("Monthly challenge", "每月挑戰"),
    "questsNoMonthly": ("No monthly challenge yet.", "目前還沒有每月挑戰。"),
    "inviteTitle": ("Add a friend", "新增好友"),
    "inviteAdded": ("Added — they’re in your friends list", "已加入 —— 對方已在你的好友名單中"),
    "inviteCodeCopied": ("Code copied", "邀請碼已複製"),
    "inviteCopied": ("Copied", "已複製"),
    "inviteCopyCode": ("Copy code", "複製邀請碼"),
    "inviteCopyLink": ("Copy invite link", "複製邀請連結"),
    "inviteLinkCopied": ("Link copied", "連結已複製"),
    "inviteAddFailed": ("Couldn’t add them. Try again.", "無法加入對方，請再試一次。"),
    "inviteCodeLength": ("Invite codes are {n} characters", "邀請碼為 {n} 個字元"),
    "inviteShareBody": (
        "Share your code with them. Once they add you back, you both show up in each other’s friends list.",
        "把邀請碼分享給對方。對方加你之後，你們就會出現在彼此的好友名單中。",
    ),
    "invitePrivacyNote": (
        "Your code only reveals the name you chose. It never exposes your email or phone number.",
        "邀請碼只會顯示你選擇的名稱，不會透露你的電子郵件或電話號碼。",
    ),
    "inviteSignInAgain": ("Sign in again to add friends", "請重新登入才能新增好友"),
    "inviteBadCode": ("That code doesn’t look right", "這個邀請碼格式不對"),
    "inviteOwnCode": ("That’s your own code", "這是你自己的邀請碼"),
    "inviteNoMatch": ("No one has that code", "沒有這個邀請碼"),
    "inviteOrAddByCode": ("Or add by code", "或輸入邀請碼"),
}

for path, idx in [("lib/l10n/app_en.arb", 0), ("lib/l10n/app_zh.arb", 1), ("lib/l10n/app_zh_Hant.arb", 1)]:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in K.items():
        d[k] = v[idx]
    if idx == 0:
        d["@inviteCodeLength"] = {"placeholders": {"n": {"type": "int"}}}
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )

# 1) Moments 分类
p = "lib/core/models/badge_labels.dart"
s = io.open(p, encoding="utf-8").read()
if "'Moments' =>" not in s:
    s = s.replace(
        "      'Social' => l10n.catSocial,",
        "      'Social' => l10n.catSocial,\n      'Moments' => l10n.catMoments,",
        1,
    )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# 2) 任务板
p = "lib/features/quests/quest_board_page.dart"
s = io.open(p, encoding="utf-8").read()
if "l10n/app_localizations.dart" not in s:
    s = s.replace(
        "import '../../app/widgets/common.dart';",
        "import '../../app/widgets/common.dart';\nimport '../../l10n/app_localizations.dart';",
        1,
    )
pairs = [
    ("'Quests'", "AppL10n.of(context).questsTitle"),
    ("const SectionLabel('Today')", "SectionLabel(AppL10n.of(context).questsToday)"),
    ("const SectionLabel('This week')", "SectionLabel(AppL10n.of(context).questsThisWeek)"),
    ("const SectionLabel('Monthly challenge')", "SectionLabel(AppL10n.of(context).questsMonthlyChallenge)"),
    ("'No monthly challenge yet.'", "AppL10n.of(context).questsNoMonthly"),
    ("subtitle: 'Check your connection and try again.'", "subtitle: AppL10n.of(context).friendsConnError"),
    ("semanticLabel: 'Back'", "semanticLabel: AppL10n.of(context).commonBack"),
]
for a, b in pairs:
    if a in s:
        s = s.replace(a, b, 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# 3) 邀请页
p = "lib/features/friends/add_friend_page.dart"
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


s = block(s, "'Share your code with them", "friends list.',", "AppL10n.of(context).inviteShareBody,")
s = block(s, "'Your code only reveals", "phone number.',", "AppL10n.of(context).invitePrivacyNote,")

pairs = [
    ("'Add a friend'", "AppL10n.of(context).inviteTitle"),
    ("'Added — they’re in your friends list'", "AppL10n.of(context).inviteAdded"),
    ("'Code copied'", "AppL10n.of(context).inviteCodeCopied"),
    ("'Copied'", "AppL10n.of(context).inviteCopied"),
    ("label: 'Copy code'", "label: AppL10n.of(context).inviteCopyCode"),
    ("label: 'Copy invite link'", "label: AppL10n.of(context).inviteCopyLink"),
    ("'Link copied'", "AppL10n.of(context).inviteLinkCopied"),
    ("'Couldn’t add them. Try again.'", "AppL10n.of(context).inviteAddFailed"),
    (
        "'Invite codes are ${AccountService.inviteLength} characters'",
        "AppL10n.of(context).inviteCodeLength(AccountService.inviteLength)",
    ),
    ("'Sign in again to add friends'", "AppL10n.of(context).inviteSignInAgain"),
    ("'That code doesn’t look right'", "AppL10n.of(context).inviteBadCode"),
    ("'That’s your own code'", "AppL10n.of(context).inviteOwnCode"),
    ("'No one has that code'", "AppL10n.of(context).inviteNoMatch"),
    ("'Or add by code'", "AppL10n.of(context).inviteOrAddByCode"),
    ("subtitle: 'Invite someone you miss'", "subtitle: AppL10n.of(context).friendsEmptySub"),
    ("semanticLabel: 'Back'", "semanticLabel: AppL10n.of(context).commonBack"),
]
missed = []
for a, b in pairs:
    if a in s:
        s = s.replace(a, b, 1)
    else:
        missed.append(a[:40])
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("邀请页未命中:", missed)
