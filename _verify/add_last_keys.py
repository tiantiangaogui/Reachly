import json
import collections

NEW = {
    'en': ('e.g. Ask how the move went', '{name} is unblocked'),
    'de': ('z. B. Frag, wie der Umzug war', '{name} ist nicht mehr blockiert'),
    'it': ('es. Chiedi com’è andato il trasloco', '{name} non è più bloccato'),
    'fr': ('ex. Demande comment s’est passé le déménagement',
           '{name} n’est plus bloqué'),
    'es': ('p. ej. Pregunta cómo le fue con la mudanza',
           '{name} ya no está bloqueado'),
    'pt': ('ex.: Pergunte como foi a mudança', '{name} não está mais bloqueado'),
    'zh_Hant': ('例如：問問搬家的事', '已解除封鎖 {name}'),
    'zh': ('例如：问问搬家的事', '已解除封锁 {name}'),
}

for loc, (topic, unblocked) in NEW.items():
    path = 'lib/l10n/app_%s.arb' % loc
    with open(path, encoding='utf-8') as f:
        d = json.load(f, object_pairs_hook=collections.OrderedDict)
    d['todayTopicHint'] = topic
    d['blockedUnblocked'] = unblocked
    if loc == 'en':
        d['@blockedUnblocked'] = {'placeholders': {'name': {'type': 'String'}}}
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(d, f, ensure_ascii=False, indent=2)
        f.write('\n')
print('done')
