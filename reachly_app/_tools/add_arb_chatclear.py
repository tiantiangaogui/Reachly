"""补一个 chatClear 文案键（8 语种）。"""
import json
from pathlib import Path

T = {
    "en": "Clear chat",
    "zh": "清空聊天记录",
    "zh_Hant": "清空聊天紀錄",
    "es": "Borrar chat",
    "pt": "Apagar conversa",
    "fr": "Effacer la conversation",
    "de": "Chat löschen",
    "it": "Cancella chat",
}

for filename, loc in {
    "app_en.arb": "en", "app_zh.arb": "zh", "app_zh_Hant.arb": "zh_Hant",
    "app_es.arb": "es", "app_pt.arb": "pt", "app_fr.arb": "fr",
    "app_de.arb": "de", "app_it.arb": "it",
}.items():
    path = Path("lib/l10n") / filename
    text = path.read_text(encoding="utf-8")
    data = json.loads(text)
    if "chatClear" in data:
        print("skip", filename)
        continue
    idx = text.rstrip().rfind("}")
    head = text[:idx].rstrip()
    new_text = head + ',\n  "chatClear": ' + json.dumps(T[loc], ensure_ascii=False) + "\n}\n"
    json.loads(new_text)
    path.write_text(new_text, encoding="utf-8")
    print("updated", filename)
