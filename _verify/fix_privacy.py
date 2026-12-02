import io
import json
import re

# key: (en, zh)
K = {
    "pvCollect": ("What we collect", "我們收集什麼"),
    "pvNever": ("What we never do", "我們絕不做的事"),
    "pvWhoHelps": ("Who helps us run Reachly", "誰協助我們營運 Reachly"),
    "pvControls": ("Your controls", "你的控制權"),
    "pvFullDocs": ("The full documents", "完整文件"),
    "pvAccount": ("Account", "帳號"),
    "pvAccountBody": (
        "A user id from Apple, plus the display name and email you choose to share when signing in.",
        "Apple 提供的使用者 ID，以及你登入時選擇分享的顯示名稱與電子郵件。",
    ),
    "pvProfile": ("Profile", "個人資料"),
    "pvProfileBody": (
        "Your display name, your photo if you add one, and your invite code.",
        "你的顯示名稱、你新增的照片，以及邀請碼。",
    ),
    "pvCalls": ("Calls", "通話"),
    "pvCallsBody": (
        "Who you called, when, how long, and whether it was voice or video — recorded as call details, never as content.",
        "你打給誰、什麼時候、講了多久，以及是語音還是視訊 —— 只記錄通話資訊，不記錄內容。",
    ),
    "pvProgress": ("Progress", "進度"),
    "pvProgressBody": (
        "Streaks, call totals, minutes, badges, Ember and XP.",
        "連續天數、通話總數、分鐘數、徽章、火花與 XP。",
    ),
    "pvOnDevice": ("On your device", "在你的裝置上"),
    "pvOnDeviceBody": (
        "Your age confirmation, notification settings, and the photo you picked are stored locally.",
        "年齡確認、通知設定與你選的照片只存在本機。",
    ),
    "pvNoRecording": ("No recording", "不錄音"),
    "pvNoRecordingBody": (
        "Reachly cannot record your calls, and call audio or video is never stored.",
        "Reachly 無法錄製你的通話，通話的聲音與影像都不會被保存。",
    ),
    "pvNoContact": ("No contact upload", "不上傳通訊錄"),
    "pvNoContactBody": (
        "Your address book stays on your device. Reachly never asks for it.",
        "你的通訊錄留在裝置上，Reachly 從不要求存取。",
    ),
    "pvNoLocation": ("No location", "不收集位置"),
    "pvNoLocationBody": ("We do not collect where you are.", "我們不收集你所在的地點。"),
    "pvNoTracking": ("No tracking", "不追蹤"),
    "pvNoTrackingBody": (
        "We do not follow you across other apps or websites, and we do not use your data for advertising.",
        "我們不會跨其他 App 或網站追蹤你，也不會把你的資料用於廣告。",
    ),
    "pvNoSelling": ("No selling data", "不販售資料"),
    "pvNoSellingBody": (
        "Your personal information is never sold, and never shared for anyone else’s marketing.",
        "你的個人資料絕不會被販售，也不會提供給他人的行銷用途。",
    ),
    "pvApple": ("Apple", "Apple"),
    "pvAppleBody": ("Signs you in with your Apple ID.", "用你的 Apple ID 幫你登入。"),
    "pvFirebase": ("Google Firebase", "Google Firebase"),
    "pvFirebaseBody": (
        "Stores your account, call details and progress (servers in the United States).",
        "儲存你的帳號、通話資訊與進度（伺服器在美國）。",
    ),
    "pvAgora": ("Agora", "Agora"),
    "pvAgoraBody": (
        "Carries the live audio and video of your calls, so it handles your IP address and the call identifiers.",
        "負責通話的即時聲音與影像，因此會處理你的 IP 位址與通話識別碼。",
    ),
    "pvCloudinary": ("Cloudinary", "Cloudinary"),
    "pvCloudinaryBody": (
        "Stores the profile photo you upload.",
        "儲存你上傳的個人照片。",
    ),
    "pvExport": ("Export", "匯出"),
    "pvExportBody": (
        "Ask us for a copy of your call history and stats at any time.",
        "隨時向我們索取通話紀錄與統計的副本。",
    ),
    "pvDelete": ("Delete", "刪除"),
    "pvDeleteBody": (
        "Deleting your account removes your profile, history, connections and rewards.",
        "刪除帳號會移除你的個人資料、紀錄、關係與獎勵。",
    ),
    "pvReadPrivacy": ("Read the Privacy Policy", "閱讀隱私權政策"),
    "pvReadTerms": ("Read the Terms of Service", "閱讀服務條款"),
    "pvAgeReq": ("Age requirement", "年齡要求"),
    "pvAgeReqBody": (
        "Reachly is intended for people 13 and older. We do not knowingly collect data from children under 13.",
        "Reachly 適合 13 歲以上的使用者。我們不會刻意收集 13 歲以下兒童的資料。",
    ),
    "pvDeleteAccountTitle": ("Deleting your account", "刪除你的帳號"),
    "pvDeleteAccountBody": (
        "You can delete your account and everything Reachly knows about you at any time. This cannot be undone.",
        "你隨時可以刪除帳號與 Reachly 所知道的一切。此操作無法復原。",
    ),
    "pvDeleteCta": ("Delete my account →", "刪除我的帳號 →"),
    "pvSummaryNote": (
        "This page is the summary. The current version is v{v}, effective {date}.",
        "此頁為摘要。目前版本為 v{v}，生效日 {date}。",
    ),
    "pvAgreedNote": (
        "You agreed to v{agreed}. The current version is v{current} — we will ask you to accept it next time you sign in.",
        "你已同意 v{agreed}。目前版本為 v{current} —— 下次登入時我們會請你同意新版本。",
    ),
    "pvTitle": ("Privacy & Data", "隱私與資料"),
}

for path, idx in [("lib/l10n/app_en.arb", 0), ("lib/l10n/app_zh.arb", 1), ("lib/l10n/app_zh_Hant.arb", 1)]:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in K.items():
        d[k] = v[idx]
    if idx == 0:
        d["@pvSummaryNote"] = {"placeholders": {"v": {"type": "String"}, "date": {"type": "String"}}}
        d["@pvAgreedNote"] = {"placeholders": {"agreed": {"type": "String"}, "current": {"type": "String"}}}
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )

# 整段（可能跨行拼接的字符串）→ key 前缀映射
PREFIX = [
    ("Privacy & Data", "pvTitle"),
    ("What we collect", "pvCollect"),
    ("What we never do", "pvNever"),
    ("Who helps us run Reachly", "pvWhoHelps"),
    ("Your controls", "pvControls"),
    ("The full documents", "pvFullDocs"),
    ("A user id from Apple", "pvAccountBody"),
    ("Your display name, your photo", "pvProfileBody"),
    ("Who you called, when", "pvCallsBody"),
    ("Streaks, call totals", "pvProgressBody"),
    ("Your age confirmation", "pvOnDeviceBody"),
    ("Reachly cannot record your calls", "pvNoRecordingBody"),
    ("Your address book stays", "pvNoContactBody"),
    ("We do not collect where you are", "pvNoLocationBody"),
    ("We do not follow you across", "pvNoTrackingBody"),
    ("Your personal information is never sold", "pvNoSellingBody"),
    ("Signs you in with your Apple ID", "pvAppleBody"),
    ("Stores your account, call details", "pvFirebaseBody"),
    ("Carries the live audio and video", "pvAgoraBody"),
    ("Stores the profile photo you upload", "pvCloudinaryBody"),
    ("Ask us for a copy of your call history", "pvExportBody"),
    ("Deleting your account removes your profile", "pvDeleteBody"),
    ("Read the Privacy Policy", "pvReadPrivacy"),
    ("Read the Terms of Service", "pvReadTerms"),
    ("Age requirement", "pvAgeReq"),
    ("Reachly is intended for people 13 and older.", "pvAgeReqBody"),
    ("Deleting your account", "pvDeleteAccountTitle"),
    ("You can delete your account", "pvDeleteAccountBody"),
    ("Delete my account →", "pvDeleteCta"),
    # 短标签放在后面，避免先命中长句
    ("Account", "pvAccount"),
    ("Profile", "pvProfile"),
    ("Calls", "pvCalls"),
    ("Progress", "pvProgress"),
    ("On your device", "pvOnDevice"),
    ("No recording", "pvNoRecording"),
    ("No contact upload", "pvNoContact"),
    ("No location", "pvNoLocation"),
    ("No tracking", "pvNoTracking"),
    ("No selling data", "pvNoSelling"),
    ("Apple", "pvApple"),
    ("Google Firebase", "pvFirebase"),
    ("Agora", "pvAgora"),
    ("Cloudinary", "pvCloudinary"),
    ("Export", "pvExport"),
    ("Delete", "pvDelete"),
]
PREFIX.sort(key=lambda x: -len(x[0]))

p = "lib/features/settings/privacy_settings_page.dart"
s = io.open(p, encoding="utf-8").read()
if "l10n/app_localizations.dart" not in s:
    s = s.replace(
        "import '../../app/widgets/common.dart';",
        "import '../../app/widgets/common.dart';\nimport '../../l10n/app_localizations.dart';",
        1,
    )

GROUP = re.compile(r"((?:'[^'\n]*'\s*\n?\s*)+)")
out = []
pos = 0
used = []
for m in GROUP.finditer(s):
    body = m.group(0)
    joined = " ".join(re.findall(r"'([^']*)'", body))
    joined = re.sub(r"\s+", " ", joined).strip()
    key = None
    for prefix, k in PREFIX:
        if joined.startswith(prefix):
            key = k
            break
    if key is None or not re.search(r"[A-Za-z]", joined):
        continue
    out.append(s[pos:m.start()])
    out.append("AppL10n.of(context)." + key)
    pos = m.end()
    used.append(key)
out.append(s[pos:])
s = "".join(out)

# 标题与两条带插值的说明
s = s.replace("AppL10n.of(context).pvSummaryNote",
              "AppL10n.of(context).pvSummaryNote(kLegalVersion, kLegalEffectiveDate)")
s = s.replace("AppL10n.of(context).pvAgreedNote",
              "AppL10n.of(context).pvAgreedNote('${session.termsVersion}', kLegalVersion)")

io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("替换:", len(used), "处")
print("未使用:", [k for _, k in PREFIX if k not in used])
