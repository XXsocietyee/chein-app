#!/usr/bin/env python3
"""Merge tools/scan_ar_creator_localizations.json (key -> [en, zh-Hans]) into the string catalog.

Inserts new keys right after `"strings" : {` in Xcode's own layout, so the 10 MB catalog is not reformatted.
Keys that already exist are replaced in place, entry by entry."""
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
    import sys
    source = sys.argv[1] if len(sys.argv) > 1 else 'tools/scan_ar_creator_localizations.json'
    pairs = json.loads((ROOT / source).read_text(encoding='utf-8'))
    path = ROOT / 'Resources/Localizable.xcstrings'
    raw = path.read_text(encoding='utf-8')
    existing = json.loads(raw)['strings']
    fresh = {k: v for k, v in pairs.items() if k not in existing}
    for key, (en, zh) in pairs.items():
        if key in fresh:
            continue
        head = '\n    ' + json.dumps(key, ensure_ascii=False) + ' : {\n'
        start = raw.index(head) + 1
        end = raw.index('\n    }', start) + len('\n    }')
        raw = raw[:start] + entry(key, en, zh) + raw[end:]
    if fresh:
        anchor = next(a for a in ('"strings": {\n', '"strings" : {\n') if a in raw)
        at = raw.index(anchor) + len(anchor)
        raw = raw[:at] + ',\n'.join(entry(k, *v) for k, v in fresh.items()) + ',\n' + raw[at:]
    json.loads(raw)
    path.write_text(raw, encoding='utf-8')
    print(f'Merged {len(pairs)} scan AR creator strings ({len(fresh)} new)')
