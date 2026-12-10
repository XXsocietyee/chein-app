#!/usr/bin/env python3
"""train-fix (#153): free-explore catalog chapter line when the per-person uses are unknown (live `每人{{unitsText}}`).

Idempotent. Each missing key is inserted as one Xcode-style entry ("key" : value, as the rest of
Resources/Localizable.xcstrings is written) before the first top-level key that sorts after it, so the
rest of the catalog is left byte for byte. A key that is already present gets its en / zh-Hans values set.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    'freeBundle.catalog.unitsUnknownPerPerson': ('Uses per person to be confirmed', '每人次数待确认'),
}

TOP_KEY = re.compile(r'^    ("(?:[^"\\]|\\.)*")\s?: \{$')


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry_text(key, en, zh):
    entry = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    body = json.dumps(entry, indent=2, ensure_ascii=False, separators=(',', ' : '))
    lines = body.split('\n')
    head = '    ' + json.dumps(key, ensure_ascii=False) + ' : ' + lines[0]
    return '\n'.join([head] + ['    ' + line for line in lines[1:]]) + ',\n'


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    for key, (en, zh) in S.items():
        if key in strings:
            loc = strings[key].get('localizations', {})
            if loc.get('en') == unit(en) and loc.get('zh-Hans') == unit(zh):
                continue
            raise SystemExit(f'{key!r} exists with other values; edit it by hand')
        lines = text.split('\n')
        at = None
        for index, line in enumerate(lines):
            m = TOP_KEY.match(line)
            if m and json.loads(m.group(1)) > key:
                at = index
                break
        assert at is not None, key
        lines.insert(at, entry_text(key, en, zh).rstrip('\n'))
        text = '\n'.join(lines)
    json.loads(text)
    path.write_text(text, encoding='utf-8')
    print(f'{len(S)} train-fix #153 strings present')


if __name__ == '__main__':
    main()
