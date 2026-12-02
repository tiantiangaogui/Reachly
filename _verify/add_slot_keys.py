import json
import collections

NEW = {
    'en': {
        'slotWeekends': 'All day, Saturday and Sunday',
        'slotNameMornings': 'Mornings', 'slotNameAfternoons': 'Afternoons',
        'slotNameEvenings': 'Evenings', 'slotNameLateNights': 'Late nights',
        'slotNameWeekends': 'Weekends',
        'slotLateNights': '10pm – 2am',
        'statusAvailableNow': 'Available now', 'statusUsually': 'Usually {slots}',
        'statusNoCalls': 'No calls yet', 'statusLastSeen': 'Last seen {when}',
        'timeMinutesAgo': '{n}m ago', 'timeHoursAgo': '{n}h ago',
        'bondAcquaintance': 'Acquaintance', 'bondFriend': 'Friend',
        'bondCloseFriend': 'Close friend', 'bondBestFriend': 'Best friend',
        'bondSoulBond': 'Soul bond',
    },
    'de': {
        'slotWeekends': 'Den ganzen Tag, Samstag und Sonntag',
        'slotNameMornings': 'Morgens', 'slotNameAfternoons': 'Nachmittags',
        'slotNameEvenings': 'Abends', 'slotNameLateNights': 'Spätabends',
        'slotNameWeekends': 'Wochenende',
        'slotLateNights': '22–2 Uhr',
        'statusAvailableNow': 'Jetzt erreichbar', 'statusUsually': 'Meist {slots}',
        'statusNoCalls': 'Noch keine Anrufe', 'statusLastSeen': 'Zuletzt {when}',
        'timeMinutesAgo': 'vor {n} Min.', 'timeHoursAgo': 'vor {n} Std.',
        'bondAcquaintance': 'Bekanntschaft', 'bondFriend': 'Freund',
        'bondCloseFriend': 'Gute Freunde', 'bondBestFriend': 'Beste Freunde',
        'bondSoulBond': 'Seelenverwandt',
    },
    'it': {
        'slotWeekends': 'Tutto il giorno, sabato e domenica',
        'slotNameMornings': 'Mattina', 'slotNameAfternoons': 'Pomeriggio',
        'slotNameEvenings': 'Sera', 'slotNameLateNights': 'Notte fonda',
        'slotNameWeekends': 'Fine settimana',
        'slotLateNights': '22–2',
        'statusAvailableNow': 'Disponibile ora', 'statusUsually': 'Di solito {slots}',
        'statusNoCalls': 'Ancora nessuna chiamata', 'statusLastSeen': 'Visto {when}',
        'timeMinutesAgo': '{n} min fa', 'timeHoursAgo': '{n} h fa',
        'bondAcquaintance': 'Conoscenza', 'bondFriend': 'Amico',
        'bondCloseFriend': 'Amico stretto', 'bondBestFriend': 'Migliore amico',
        'bondSoulBond': 'Legame d’anima',
    },
    'fr': {
        'slotWeekends': 'Toute la journée, samedi et dimanche',
        'slotNameMornings': 'Le matin', 'slotNameAfternoons': 'L’après-midi',
        'slotNameEvenings': 'Le soir', 'slotNameLateNights': 'Tard le soir',
        'slotNameWeekends': 'Le week-end',
        'slotLateNights': '22 h – 2 h',
        'statusAvailableNow': 'Disponible maintenant',
        'statusUsually': 'Souvent {slots}',
        'statusNoCalls': 'Pas encore d’appel', 'statusLastSeen': 'Vu {when}',
        'timeMinutesAgo': 'il y a {n} min', 'timeHoursAgo': 'il y a {n} h',
        'bondAcquaintance': 'Connaissance', 'bondFriend': 'Ami',
        'bondCloseFriend': 'Ami proche', 'bondBestFriend': 'Meilleur ami',
        'bondSoulBond': 'Lien d’âme',
    },
    'es': {
        'slotWeekends': 'Todo el día, sábado y domingo',
        'slotNameMornings': 'Mañanas', 'slotNameAfternoons': 'Tardes',
        'slotNameEvenings': 'Noches', 'slotNameLateNights': 'Madrugada',
        'slotNameWeekends': 'Fines de semana',
        'slotLateNights': '22:00 – 2:00',
        'statusAvailableNow': 'Disponible ahora',
        'statusUsually': 'Normalmente {slots}',
        'statusNoCalls': 'Aún sin llamadas', 'statusLastSeen': 'Visto {when}',
        'timeMinutesAgo': 'hace {n} min', 'timeHoursAgo': 'hace {n} h',
        'bondAcquaintance': 'Conocido', 'bondFriend': 'Amigo',
        'bondCloseFriend': 'Amigo cercano', 'bondBestFriend': 'Mejor amigo',
        'bondSoulBond': 'Vínculo de alma',
    },
    'pt': {
        'slotWeekends': 'O dia todo, sábado e domingo',
        'slotNameMornings': 'Manhãs', 'slotNameAfternoons': 'Tardes',
        'slotNameEvenings': 'Noites', 'slotNameLateNights': 'Madrugada',
        'slotNameWeekends': 'Fins de semana',
        'slotLateNights': '22h – 2h',
        'statusAvailableNow': 'Disponível agora', 'statusUsually': 'Costuma {slots}',
        'statusNoCalls': 'Ainda sem chamadas', 'statusLastSeen': 'Visto {when}',
        'timeMinutesAgo': 'há {n} min', 'timeHoursAgo': 'há {n} h',
        'bondAcquaintance': 'Conhecido', 'bondFriend': 'Amigo',
        'bondCloseFriend': 'Amigo próximo', 'bondBestFriend': 'Melhor amigo',
        'bondSoulBond': 'Laço de alma',
    },
    'zh_Hant': {
        'slotWeekends': '週六日全天',
        'slotNameMornings': '上午', 'slotNameAfternoons': '下午',
        'slotNameEvenings': '晚上', 'slotNameLateNights': '深夜',
        'slotNameWeekends': '週末',
        'slotLateNights': '晚上 10 點 – 凌晨 2 點',
        'statusAvailableNow': '現在可通話', 'statusUsually': '通常 {slots}',
        'statusNoCalls': '還沒有通話', 'statusLastSeen': '上次通話 {when}',
        'timeMinutesAgo': '{n} 分鐘前', 'timeHoursAgo': '{n} 小時前',
        'bondAcquaintance': '認識的人', 'bondFriend': '好友',
        'bondCloseFriend': '摯友', 'bondBestFriend': '最好的朋友',
        'bondSoulBond': '靈魂伴侶',
    },
    'zh': {
        'slotWeekends': '周六日全天',
        'slotNameMornings': '上午', 'slotNameAfternoons': '下午',
        'slotNameEvenings': '晚上', 'slotNameLateNights': '深夜',
        'slotNameWeekends': '周末',
        'slotLateNights': '晚上 10 点 – 凌晨 2 点',
        'statusAvailableNow': '现在可通话', 'statusUsually': '通常 {slots}',
        'statusNoCalls': '还没有通话', 'statusLastSeen': '上次通话 {when}',
        'timeMinutesAgo': '{n} 分钟前', 'timeHoursAgo': '{n} 小时前',
        'bondAcquaintance': '认识的人', 'bondFriend': '好友',
        'bondCloseFriend': '挚友', 'bondBestFriend': '最好的朋友',
        'bondSoulBond': '灵魂伴侣',
    },
}

for loc, kv in NEW.items():
    path = 'lib/l10n/app_%s.arb' % loc
    with open(path, encoding='utf-8') as f:
        d = json.load(f, object_pairs_hook=collections.OrderedDict)
    if 'friendDaysAgo' in d:
        d['timeDaysAgo'] = d.pop('friendDaysAgo')
    for k, v in kv.items():
        d[k] = v
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(d, f, ensure_ascii=False, indent=2)
        f.write('\n')
    print(loc, 'ok')
