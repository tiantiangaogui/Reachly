"""向 8 个 ARB 文件追加 1.2.0 五个页面所需文案。"""
import json
import re
from pathlib import Path

L10N = Path("lib/l10n")

T = {
    "peopleSearchHint": {
        "en": "Search people", "zh": "搜索用户", "zh_Hant": "搜尋使用者",
        "es": "Buscar personas", "pt": "Buscar pessoas",
        "fr": "Rechercher des personnes", "de": "Personen suchen", "it": "Cerca persone",
    },
    "peopleOnlineCount": {
        "en": "{count} online now", "zh": "{count} 人在线", "zh_Hant": "{count} 人在線",
        "es": "{count} en línea", "pt": "{count} online agora",
        "fr": "{count} en ligne", "de": "{count} jetzt online", "it": "{count} online ora",
    },
    "actionMessage": {
        "en": "Message", "zh": "发消息", "zh_Hant": "傳訊息",
        "es": "Mensaje", "pt": "Mensagem", "fr": "Message", "de": "Nachricht", "it": "Messaggio",
    },
    "actionCall": {
        "en": "Call", "zh": "通话", "zh_Hant": "通話",
        "es": "Llamar", "pt": "Ligar", "fr": "Appeler", "de": "Anrufen", "it": "Chiama",
    },
    "actionSeeAll": {
        "en": "See all", "zh": "查看全部", "zh_Hant": "查看全部",
        "es": "Ver todo", "pt": "Ver tudo", "fr": "Tout voir", "de": "Alle anzeigen", "it": "Vedi tutto",
    },
    "inboxNewMessages": {
        "en": "{count} new messages", "zh": "{count} 条新消息", "zh_Hant": "{count} 則新訊息",
        "es": "{count} mensajes nuevos", "pt": "{count} mensagens novas",
        "fr": "{count} nouveaux messages", "de": "{count} neue Nachrichten", "it": "{count} nuovi messaggi",
    },
    "chatInputHint": {
        "en": "Message…", "zh": "发消息…", "zh_Hant": "傳訊息…",
        "es": "Escribe un mensaje…", "pt": "Escreva uma mensagem…",
        "fr": "Écrire un message…", "de": "Nachricht schreiben…", "it": "Scrivi un messaggio…",
    },
    "chatDateToday": {
        "en": "Today", "zh": "今天", "zh_Hant": "今天",
        "es": "Hoy", "pt": "Hoje", "fr": "Aujourd'hui", "de": "Heute", "it": "Oggi",
    },
    "chatEmptyTitle": {
        "en": "No messages yet", "zh": "还没有消息", "zh_Hant": "還沒有訊息",
        "es": "Aún no hay mensajes", "pt": "Ainda não há mensagens",
        "fr": "Pas encore de messages", "de": "Noch keine Nachrichten", "it": "Ancora nessun messaggio",
    },
    "chatEmptySub": {
        "en": "Say hi — a short message is enough", "zh": "打个招呼吧，一句话就够",
        "zh_Hant": "打個招呼吧，一句話就夠",
        "es": "Saluda: un mensaje corto basta", "pt": "Diga oi — uma mensagem curta basta",
        "fr": "Dites bonjour — un mot suffit", "de": "Sag Hallo — ein kurzer Satz reicht",
        "it": "Saluta: basta un messaggio breve",
    },
    "chatNotSent": {
        "en": "Not sent", "zh": "未发送", "zh_Hant": "未傳送",
        "es": "No enviado", "pt": "Não enviado", "fr": "Non envoyé",
        "de": "Nicht gesendet", "it": "Non inviato",
    },
    "chatRetry": {
        "en": "Retry", "zh": "重试", "zh_Hant": "重試",
        "es": "Reintentar", "pt": "Tentar de novo", "fr": "Réessayer",
        "de": "Erneut senden", "it": "Riprova",
    },
    "statBond": {
        "en": "Bond", "zh": "连结", "zh_Hant": "連結",
        "es": "Vínculo", "pt": "Vínculo", "fr": "Lien", "de": "Bindung", "it": "Legame",
    },
    "statDays": {
        "en": "Days", "zh": "天", "zh_Hant": "天",
        "es": "Días", "pt": "Dias", "fr": "Jours", "de": "Tage", "it": "Giorni",
    },
    "friendFreeNow": {
        "en": "Free now", "zh": "现在有空", "zh_Hant": "現在有空",
        "es": "Libre ahora", "pt": "Disponível agora", "fr": "Disponible",
        "de": "Jetzt frei", "it": "Libero ora",
    },
    "chatImageLabel": {
        "en": "Photo", "zh": "图片", "zh_Hant": "圖片",
        "es": "Foto", "pt": "Foto", "fr": "Photo", "de": "Foto", "it": "Foto",
    },
}

INT_PLACEHOLDERS = {"peopleOnlineCount": "count", "inboxNewMessages": "count"}

FILES = {
    "app_en.arb": "en",
    "app_zh.arb": "zh",
    "app_zh_Hant.arb": "zh_Hant",
    "app_es.arb": "es",
    "app_pt.arb": "pt",
    "app_fr.arb": "fr",
    "app_de.arb": "de",
    "app_it.arb": "it",
}


def jstr(v):
    return json.dumps(v, ensure_ascii=False)


for filename, loc in FILES.items():
    path = L10N / filename
    text = path.read_text(encoding="utf-8")
    existing = json.loads(text)

    block = []
    for key, by_loc in T.items():
        if key in existing:
            continue
        block.append(f'  {jstr(key)}: {jstr(by_loc[loc])}')
        if filename == "app_en.arb":
            if key in INT_PLACEHOLDERS:
                ph = INT_PLACEHOLDERS[key]
                block.append(
                    f'  {jstr("@" + key)}: {{\n'
                    f'    "description": "",\n'
                    f'    "placeholders": {{\n'
                    f'      {jstr(ph)}: {{\n'
                    f'        "type": "int"\n'
                    f'      }}\n'
                    f'    }}\n'
                    f'  }}'
                )
    if not block:
        print("skip", filename)
        continue

    idx = text.rstrip().rfind("}")
    head = text[:idx].rstrip()
    new_text = head + ",\n" + ",\n".join(block) + "\n}\n"
    json.loads(new_text)  # 语法自检
    path.write_text(new_text, encoding="utf-8")
    print("updated", filename, "+", len([b for b in block if b.strip().startswith('"')]))
