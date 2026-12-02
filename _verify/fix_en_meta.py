import json
import collections

path = 'lib/l10n/app_en.arb'
with open(path, encoding='utf-8') as f:
    d = json.load(f, object_pairs_hook=collections.OrderedDict)

if '@friendDaysAgo' in d:
    d['@timeDaysAgo'] = d.pop('@friendDaysAgo')

meta = {
    'statusUsually': {'slots': 'String'},
    'statusLastSeen': {'when': 'String'},
    'timeMinutesAgo': {'n': 'int'},
    'timeHoursAgo': {'n': 'int'},
}
for key, holders in meta.items():
    d['@' + key] = {'placeholders': {name: {'type': t} for name, t in holders.items()}}

with open(path, 'w', encoding='utf-8', newline='\n') as f:
    json.dump(d, f, ensure_ascii=False, indent=2)
    f.write('\n')
print('ok', len([k for k in d if not k.startswith('@')]))
