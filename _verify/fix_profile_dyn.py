import io
import json

K = {
    "profileXpToLevel": ("{xp} / {need} XP to Level {level}", "{xp} / {need} XP 到等級 {level}"),
    "profileStreakDays": ("{n} days", "{n} 天"),
    "profileEmberUnit": ("Ember", "Ember"),
}

en = json.load(io.open("lib/l10n/app_en.arb", encoding="utf-8"))
zh = json.load(io.open("lib/l10n/app_zh.arb", encoding="utf-8"))
zht = json.load(io.open("lib/l10n/app_zh_Hant.arb", encoding="utf-8"))

en["@profileXpToLevel"] = {
    "placeholders": {
        "xp": {"type": "int"},
        "need": {"type": "int"},
        "level": {"type": "int"},
    }
}
en["@profileStreakDays"] = {"placeholders": {"n": {"type": "int"}}}
for k, (e, z) in K.items():
    en[k] = e
    zh[k] = z
    zht[k] = z

io.open("lib/l10n/app_en.arb", "w", encoding="utf-8", newline="\n").write(
    json.dumps(en, ensure_ascii=False, indent=2) + "\n"
)
io.open("lib/l10n/app_zh.arb", "w", encoding="utf-8", newline="\n").write(
    json.dumps(zh, ensure_ascii=False, indent=2) + "\n"
)
io.open("lib/l10n/app_zh_Hant.arb", "w", encoding="utf-8", newline="\n").write(
    json.dumps(zht, ensure_ascii=False, indent=2) + "\n"
)

# 其他语种补上（其余键保持不变）
EXTRA = {
    "es": {"profileXpToLevel": "{xp} / {need} XP para el nivel {level}", "profileStreakDays": "{n} días"},
    "pt": {"profileXpToLevel": "{xp} / {need} XP para o nível {level}", "profileStreakDays": "{n} dias"},
    "fr": {"profileXpToLevel": "{xp} / {need} XP pour le niveau {level}", "profileStreakDays": "{n} jours"},
}
for loc, vals in EXTRA.items():
    p = f"lib/l10n/app_{loc}.arb"
    d = json.load(io.open(p, encoding="utf-8"))
    d.update(vals)
    d["profileEmberUnit"] = "Ember"
    io.open(p, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )

p = "lib/features/profile/profile_page.dart"
s = io.open(p, encoding="utf-8").read()
s = s.replace(
    "'${data.xpWithinLevel} / ${data.xpForNextLevel} XP to Level ${level + 1}'",
    "AppL10n.of(context).profileXpToLevel(\n                            data.xpWithinLevel,\n                            data.xpForNextLevel,\n                            level + 1)",
    1,
)
s = s.replace("value: '${data.stats.streakDays} days',",
              "value: AppL10n.of(context).profileStreakDays(data.stats.streakDays),", 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("profile 动态串已接入")
