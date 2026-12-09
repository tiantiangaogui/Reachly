"""补首页任务卡所需 2 个文案键（8 语种）。"""
import json
from pathlib import Path

T = {
    "todayMainQuestLabel": {
        "en": "Today's quest", "zh": "今日任务", "zh_Hant": "今日任務",
        "es": "Misión de hoy", "pt": "Missão de hoje",
        "fr": "Mission du jour", "de": "Aufgabe für heute", "it": "Missione di oggi",
    },
    "todayProgressMinutes": {
        "en": "{done} / {total} min", "zh": "{done} / {total} 分钟",
        "zh_Hant": "{done} / {total} 分鐘",
        "es": "{done} / {total} min", "pt": "{done} / {total} min",
        "fr": "{done} / {total} min", "de": "{done} / {total} Min.",
        "it": "{done} / {total} min",
    },
}

for filename, loc in {
    "app_en.arb": "en", "app_zh.arb": "zh", "app_zh_Hant.arb": "zh_Hant",
    "app_es.arb": "es", "app_pt.arb": "pt", "app_fr.arb": "fr",
    "app_de.arb": "de", "app_it.arb": "it",
}.items():
    path = Path("lib/l10n") / filename
    text = path.read_text(encoding="utf-8")
    data = json.loads(text)
    block = []
    for key, by_loc in T.items():
        if key in data:
            continue
        block.append(f'  {json.dumps(key)}: {json.dumps(by_loc[loc], ensure_ascii=False)}')
        if filename == "app_en.arb" and key == "todayProgressMinutes":
            block.append(
                '  "@todayProgressMinutes": {\n'
                '    "description": "",\n'
                '    "placeholders": {\n'
                '      "done": {\n        "type": "int"\n      },\n'
                '      "total": {\n        "type": "int"\n      }\n'
                '    }\n'
                '  }'
            )
    if not block:
        print("skip", filename)
        continue
    idx = text.rstrip().rfind("}")
    head = text[:idx].rstrip()
    new_text = head + ",\n" + ",\n".join(block) + "\n}\n"
    json.loads(new_text)
    path.write_text(new_text, encoding="utf-8")
    print("updated", filename)
