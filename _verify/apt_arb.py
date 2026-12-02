import io
import json

KEYS = {
    "appointCta": ("Schedule a call", "約定通話", "约定通话", "Agendar una llamada", "Agendar uma ligação", "Planifier un appel", "Anruf planen", "Pianifica una chiamata"),
    "appointCreated": ("Set for {time}", "已約好 {time}", "已约好 {time}", "Acordado para {time}", "Marcado para {time}", "Prévu à {time}", "Geplant für {time}", "Fissato per {time}"),
    "appointErrSoon": ("Pick a time at least 30 minutes ahead", "至少要提前 30 分鐘", "至少要提前 30 分钟", "Elige una hora con 30 minutos de margen", "Escolha um horário com 30 minutos de antecedência", "Choisissez au moins 30 minutes à l'avance", "Wähle einen Termin mindestens 30 Minuten später", "Scegli un orario con almeno 30 minuti di anticipo"),
    "appointErrFar": ("That is more than 30 days away", "最多只能提前 30 天", "最多只能提前 30 天", "Falta más de 30 días", "Faltam mais de 30 dias", "Cela dépasse 30 jours", "Das liegt über 30 Tage entfernt", "Mancano più di 30 giorni"),
    "appointErrMany": ("You already have 3 upcoming calls", "同時最多 3 個預約", "同时最多 3 个预约", "Ya tienes 3 llamadas pendientes", "Você já tem 3 ligações marcadas", "Tu as déjà 3 appels prévus", "Du hast schon 3 geplante Anrufe", "Hai già 3 chiamate in programma"),
    "appointErrSameDay": ("You already have a call with them that day", "那天已經約過他了", "那天已经约过他了", "Ese día ya tienen una llamada", "Você já tem uma ligação com essa pessoa nesse dia", "Vous avez déjà un appel ce jour-là", "An dem Tag ist schon ein Anruf geplant", "Quel giorno hai già una chiamata"),
    "appointUpcoming": ("Upcoming call", "即將到來的通話", "即将到来的通话", "Próxima llamada", "Próxima ligação", "Appel à venir", "Nächster Anruf", "Prossima chiamata"),
    "appointPending": ("Waiting for them to accept", "等待對方確認", "等待对方确认", "Esperando su respuesta", "Aguardando a resposta", "En attente de sa réponse", "Wartet auf Antwort", "In attesa di risposta"),
}

for path, idx in [
    ("lib/l10n/app_en.arb", 0),
    ("lib/l10n/app_zh_Hant.arb", 1),
    ("lib/l10n/app_zh.arb", 2),
    ("lib/l10n/app_es.arb", 3),
    ("lib/l10n/app_pt.arb", 4),
    ("lib/l10n/app_fr.arb", 5),
    ("lib/l10n/app_de.arb", 6),
    ("lib/l10n/app_it.arb", 7),
]:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in KEYS.items():
        d[k] = v[idx]
    if idx == 0:
        d["@appointCreated"] = {"placeholders": {"time": {"type": "String"}}}
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )
print("appointment ARB：8 键 × 8 语种")
