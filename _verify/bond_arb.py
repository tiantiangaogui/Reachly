import io
import json

NAMES = {
    "mFirstCall": ("First call", "初次通話", "初次通话", "Primera llamada", "Primeira ligação", "Premier appel", "Erster Anruf", "Prima chiamata"),
    "mCalls10": ("Ten calls", "十次陪伴", "十次陪伴", "Diez llamadas", "Dez ligações", "Dix appels", "Zehn Anrufe", "Dieci chiamate"),
    "mCalls50": ("Fifty calls", "五十次", "五十次", "Cincuenta llamadas", "Cinquenta ligações", "Cinquante appels", "Fünfzig Anrufe", "Cinquanta chiamate"),
    "mCalls100": ("A hundred calls", "一百次", "一百次", "Cien llamadas", "Cem ligações", "Cent appels", "Hundert Anrufe", "Cento chiamate"),
    "mHours10": ("Ten hours", "十小時", "十小时", "Diez horas", "Dez horas", "Dix heures", "Zehn Stunden", "Dieci ore"),
    "mHours50": ("Fifty hours", "五十小時", "五十小时", "Cincuenta horas", "Cinquenta horas", "Cinquante heures", "Fünfzig Stunden", "Cinquanta ore"),
    "mWeeks4": ("Four weeks in a row", "連續四週", "连续四周", "Cuatro semanas seguidas", "Quatro semanas seguidas", "Quatre semaines d'affilée", "Vier Wochen in Folge", "Quattro settimane di fila"),
    "mWeeks12": ("Twelve weeks in a row", "連續十二週", "连续十二周", "Doce semanas seguidas", "Doze semanas seguidas", "Douze semaines d'affilée", "Zwölf Wochen in Folge", "Dodici settimane di fila"),
    "mAnniversary": ("One year", "一週年", "一周年", "Un año", "Um ano", "Un an", "Ein Jahr", "Un anno"),
    "mSoulBond": ("Soul bond", "靈魂紐帶", "灵魂纽带", "Vínculo de alma", "Vínculo de alma", "Lien d'âme", "Seelenband", "Legame d'anima"),
    "bondMilestones": ("Milestones", "里程碑", "里程碑", "Hitos", "Marcos", "Jalons", "Meilensteine", "Traguardi"),
    "bondMilestonesCount": ("{done}/10 unlocked", "已解鎖 {done}/10", "已解锁 {done}/10", "{done}/10 desbloqueados", "{done}/10 desbloqueados", "{done}/10 débloqués", "{done}/10 freigeschaltet", "{done}/10 sbloccati"),
}

for path, idx in [
    ("lib/l10n/app_en.arb", 0), ("lib/l10n/app_zh_Hant.arb", 1), ("lib/l10n/app_zh.arb", 2),
    ("lib/l10n/app_es.arb", 3), ("lib/l10n/app_pt.arb", 4), ("lib/l10n/app_fr.arb", 5),
    ("lib/l10n/app_de.arb", 6), ("lib/l10n/app_it.arb", 7),
]:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in NAMES.items():
        d[k] = v[idx]
    if idx == 0:
        d["@bondMilestonesCount"] = {"placeholders": {"done": {"type": "int"}}}
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )
print("bond ARB：12 键 × 8 语种")
