#!/usr/bin/env python3
"""Merge tools/scan_ar_creator_localizations.json (key -> [en, zh-Hans]) into the string catalog.

Inserts new keys right after `"strings" : {` in Xcode's own layout, so the 10 MB catalog is not reformatted.
Keys that already exist are replaced in place."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def entry(key, en, zh):
    def unit(lang, value):
        return (f'        "{lang}" : {{\n          "stringUnit" : {{\n            "state" : "translated",\n'
                f'            "value" : {json.dumps(value, ensure_ascii=False)}\n          }}\n        }}')
    return (f'    {json.dumps(key, ensure_ascii=False)} : {{\n      "extractionState" : "manual",\n      "localizations" : {{\n'
            f'{unit("en", en)},\n{unit("zh-Hans", zh)}\n      }}\n    }}')


if __name__ == '__main__':
    pairs = json.loads((ROOT / 'tools/scan_ar_creator_localizations.json').read_text(encoding='utf-8'))
    path = ROOT / 'Resources/Localizable.xcstrings'
    raw = path.read_text(encoding='utf-8')
    existing = json.loads(raw)['strings']
    fresh = {k: v for k, v in pairs.items() if k not in existing}
    if len(fresh) != len(pairs):
        catalog = json.loads(raw)
        for key, (en, zh) in pairs.items():
            catalog['strings'][key] = {'extractionState': 'manual', 'localizations': {
                lang: {'stringUnit': {'state': 'translated', 'value': text}} for lang, text in [('en', en), ('zh-Hans', zh)]}}
        raw = json.dumps(catalog, ensure_ascii=False, indent=2, separators=(',', ' : ')) + '\n'
    elif fresh:
        anchor = next(a for a in ('"strings": {\n', '"strings" : {\n') if a in raw)
        at = raw.index(anchor) + len(anchor)
        raw = raw[:at] + ',\n'.join(entry(k, *v) for k, v in fresh.items()) + ',\n' + raw[at:]
    json.loads(raw)
    path.write_text(raw, encoding='utf-8')
    print(f'Merged {len(pairs)} scan AR creator strings ({len(fresh)} new)')
