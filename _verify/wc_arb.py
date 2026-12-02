import io
import json

KEYS = {
    "wcTitle": ("This week's challenge", "本週挑戰", "本周挑战"),
    "wcClaimCta": ("Claim bonus", "領取獎勵", "领取奖励"),
    "wcClaimed": ("Bonus claimed", "獎勵已領取", "奖励已领取"),
    "wcDaysLeft": ("{n} days left", "剩 {n} 天", "剩 {n} 天"),
    "wcThemeReconnect": ("Reconnect", "重新連上", "重新连上"),
    "wcThemeDeepTalk": ("Say something real", "說點真的", "说点真的"),
    "wcThemeFamily": ("The call home", "家裡那通電話", "家里那通电话"),
    "wcThemeNewPeople": ("Meet someone new", "認識新的人", "认识新的人"),
}

LANG = {
    "es": {
        "wcTitle": "Reto de la semana",
        "wcClaimCta": "Reclamar bono",
        "wcClaimed": "Bono reclamado",
        "wcDaysLeft": "Quedan {n} días",
        "wcThemeReconnect": "Reconectar",
        "wcThemeDeepTalk": "Hablar en serio",
        "wcThemeFamily": "La llamada de casa",
        "wcThemeNewPeople": "Gente nueva",
    },
    "pt": {
        "wcTitle": "Desafio da semana",
        "wcClaimCta": "Resgatar bônus",
        "wcClaimed": "Bônus resgatado",
        "wcDaysLeft": "Faltam {n} dias",
        "wcThemeReconnect": "Reconectar",
        "wcThemeDeepTalk": "Conversa de verdade",
        "wcThemeFamily": "A ligação de casa",
        "wcThemeNewPeople": "Gente nova",
    },
    "fr": {
        "wcTitle": "Défi de la semaine",
        "wcClaimCta": "Récupérer le bonus",
        "wcClaimed": "Bonus récupéré",
        "wcDaysLeft": "Encore {n} jours",
        "wcThemeReconnect": "Renouer",
        "wcThemeDeepTalk": "Parler vrai",
        "wcThemeFamily": "L'appel à la maison",
        "wcThemeNewPeople": "De nouvelles têtes",
    },
}

for path, idx in [
    ("lib/l10n/app_en.arb", 0),
    ("lib/l10n/app_zh_Hant.arb", 1),
    ("lib/l10n/app_zh.arb", 2),
]:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in KEYS.items():
        d[k] = v[idx]
    if idx == 0:
        d["@wcDaysLeft"] = {"placeholders": {"n": {"type": "int"}}}
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )

for loc, vals in LANG.items():
    p = f"lib/l10n/app_{loc}.arb"
    d = json.load(io.open(p, encoding="utf-8"))
    d.update(vals)
    io.open(p, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )
print("ARB：8 键 × 6 语种")
