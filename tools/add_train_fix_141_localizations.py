#!/usr/bin/env python3
"""train-fix #141 strings: the invoice history card's amount label (source orderbox_li_bot 开票金额：).

Idempotent. Appends missing keys to Resources/Localizable.xcstrings as text, in the same entry layout the
tail of the catalog already uses, so the rest of the file is not reformatted. An existing key is rewritten
in place only when its en / zh-Hans values differ.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
P = 'invoiceLaunch.'

# key: (en, zh-Hans)
S = {
    'history.amountLabel': ('Invoice amount:', '开票金额：'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry_text(key, en, zh):
    body = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    text = json.dumps({key: body}, ensure_ascii=False, indent=2)
    # Drop the wrapping braces and indent one level, like the other entries under "strings".
    inner = text.split('\n')[1:-1]
    return '\n'.join('  ' + line for line in inner)


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    tail = '\n  },\n  "version"'
    assert text.count(tail) == 1, 'unexpected catalog tail'
    written = 0
    for suffix, (en, zh) in S.items():
        key = P + suffix
        if key in strings:
            locs = strings[key].get('localizations', {})
            have = (locs.get('en', {}).get('stringUnit', {}).get('value'),
                    locs.get('zh-Hans', {}).get('stringUnit', {}).get('value'))
            assert have == (en, zh), f'{key} already exists with other values: {have}'
            continue
        text = text.replace(tail, ',\n' + entry_text(key, en, zh) + tail)
        written += 1
    json.loads(text)
    path.write_text(text, encoding='utf-8')
    print(f'{written} invoice history strings written')


if __name__ == '__main__':
    main()
