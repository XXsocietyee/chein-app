#!/usr/bin/env python3
"""cloud-1205 wallet-springs strings: VoiceOver names of the peeking tickets in the wallet carousel.

Idempotent. Writes Resources/Localizable.xcstrings (the catalog that ships).
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    'carousel.nextTicket %@': ('Next ticket, %@', '下一张票，%@'),
    'carousel.previousTicket %@': ('Previous ticket, %@', '上一张票，%@'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in S.items():
        entry = strings.setdefault(key, {'extractionState': 'manual', 'localizations': {}})
        entry.setdefault('localizations', {})
        entry['localizations']['en'] = unit(en)
        entry['localizations']['zh-Hans'] = unit(zh)
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} wallet-springs strings written')


if __name__ == '__main__':
    main()
