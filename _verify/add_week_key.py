import json
import collections

WEEKS = {
    'en': ('{n}w ago', 'int'),
    'de': ('vor {n} Wo.', 'int'),
    'it': ('{n} sett. fa', 'int'),
    'fr': ('il y a {n} sem.', 'int'),
    'es': ('hace {n} sem.', 'int'),
    'pt': ('há {n} sem.', 'int'),
    'zh_Hant': ('{n} 週前', 'int'),
    'zh': ('{n} 周前', 'int'),
}

for loc, (text, kind) in WEEKS.items():
    path = 'lib/l10n/app_%s.arb' % loc
    with open(path, encoding='utf-8') as f:
        d = json.load(f, object_pairs_hook=collections.OrderedDict)
    d['timeWeeksAgo'] = text
    if loc == 'en':
        d['@timeWeeksAgo'] = {'placeholders': {'n': {'type': kind}}}
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(d, f, ensure_ascii=False, indent=2)
        f.write('\n')
print('done')
