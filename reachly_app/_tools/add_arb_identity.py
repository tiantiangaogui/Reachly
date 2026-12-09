"""补充对外用户 ID 相关文案（8 语种）。"""
import json
from pathlib import Path

T = {
    "identitySetupTitle": {
        "en": "One last thing", "zh": "最后一步", "zh_Hant": "最後一步",
        "es": "Una última cosa", "pt": "Só falta uma coisa",
        "fr": "Une dernière chose", "de": "Noch eine Kleinigkeit", "it": "Un'ultima cosa",
    },
    "identitySetupBody": {
        "en": "Pick your gender — we use it to create your Reachly ID. It can't be changed later.",
        "zh": "选择性别，我们会据此生成你的 Reachly ID。生成后不可修改。",
        "zh_Hant": "選擇性別，我們會據此生成你的 Reachly ID。生成後不可修改。",
        "es": "Elige tu género: lo usamos para crear tu ID de Reachly. No se puede cambiar después.",
        "pt": "Escolha seu gênero — usamos para criar seu ID do Reachly. Não pode ser alterado depois.",
        "fr": "Choisissez votre genre : il sert à créer votre ID Reachly. Il ne pourra plus être modifié.",
        "de": "Wähle dein Geschlecht — daraus entsteht deine Reachly-ID. Sie lässt sich später nicht ändern.",
        "it": "Scegli il genere: serve a creare il tuo ID Reachly. Non potrà essere modificato.",
    },
    "identityFemale": {
        "en": "Female", "zh": "女性", "zh_Hant": "女性",
        "es": "Mujer", "pt": "Mulher", "fr": "Femme", "de": "Weiblich", "it": "Donna",
    },
    "identityMale": {
        "en": "Male", "zh": "男性", "zh_Hant": "男性",
        "es": "Hombre", "pt": "Homem", "fr": "Homme", "de": "Männlich", "it": "Uomo",
    },
    "identityYourId": {
        "en": "Your ID", "zh": "我的 ID", "zh_Hant": "我的 ID",
        "es": "Tu ID", "pt": "Seu ID", "fr": "Votre ID", "de": "Deine ID", "it": "Il tuo ID",
    },
    "identityCreated": {
        "en": "Your ID is {id}", "zh": "你的 ID 是 {id}", "zh_Hant": "你的 ID 是 {id}",
        "es": "Tu ID es {id}", "pt": "Seu ID é {id}", "fr": "Votre ID est {id}",
        "de": "Deine ID ist {id}", "it": "Il tuo ID è {id}",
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
        if filename == "app_en.arb" and key == "identityCreated":
            block.append(
                '  "@identityCreated": {\n'
                '    "description": "",\n'
                '    "placeholders": {\n'
                '      "id": {\n        "type": "String"\n      }\n'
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
