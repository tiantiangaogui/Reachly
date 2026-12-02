import io
import json

K = {
    "setupNewCall": ("New Call", "新通話"),
    "setupFaceToFace": ("Face to face", "面對面"),
    "summaryViewReward": ("View reward 🎉", "查看獎勵 🎉"),
    "friendMaybeRemoved": ("They may have removed you.", "對方可能已經把你移除。"),
    "friendStartCall": ("Start a call", "發起通話"),
    "privacyShowMe": ("Show me to others", "讓其他人看到我"),
    "privacyYourProfile": ("Your profile", "你的個人資料"),
    "authWeakPassword": ("Use at least 6 characters for your password.", "密碼至少需要 6 個字元。"),
    "authEmailTaken": ("That email is already registered.", "這個電子郵件已經註冊過了。"),
}

for path, idx in [("lib/l10n/app_en.arb", 0), ("lib/l10n/app_zh.arb", 1), ("lib/l10n/app_zh_Hant.arb", 1)]:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in K.items():
        d[k] = v[idx]
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )

JOBS = {
    "lib/features/call/call_setup_page.dart": [
        ("'New Call'", "AppL10n.of(context).setupNewCall"),
        ("'Face to face'", "AppL10n.of(context).setupFaceToFace"),
    ],
    "lib/features/call/call_summary_page.dart": [
        ("'View reward 🎉'", "AppL10n.of(context).summaryViewReward"),
    ],
    "lib/features/friends/friend_detail_page.dart": [
        ("'They may have removed you.'", "AppL10n.of(context).friendMaybeRemoved"),
        ("'Start a call'", "AppL10n.of(context).friendStartCall"),
    ],
    "lib/features/settings/privacy_settings_page.dart": [
        ("'Show me to others'", "AppL10n.of(context).privacyShowMe"),
        ("'Your profile'", "AppL10n.of(context).privacyYourProfile"),
    ],
    "lib/features/auth/email_sign_in_sheet.dart": [
        ("'Use at least 6 characters for your password.'", "AppL10n.of(context).authWeakPassword"),
        ("'That email is already registered.'", "AppL10n.of(context).authEmailTaken"),
    ],
}

for p, pairs in JOBS.items():
    s = io.open(p, encoding="utf-8").read()
    if "l10n/app_localizations.dart" not in s:
        for anchor in ["import '../../app/widgets/common.dart';", "import '../../app/theme/colors.dart';"]:
            if anchor in s:
                s = s.replace(anchor, anchor + "\nimport '../../l10n/app_localizations.dart';", 1)
                break
    missed = []
    for a, b in pairs:
        if a in s:
            s = s.replace(a, b, 1)
        else:
            missed.append(a[:40])
    io.open(p, "w", encoding="utf-8", newline="\n").write(s)
    print(p.split("/")[-1], "未命中:", missed)
