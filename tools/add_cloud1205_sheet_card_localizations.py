#!/usr/bin/env python3
"""cloud-1205 sheet-card strings: the floating card's page announcement and its grow / shrink VoiceOver actions.

Idempotent. Writes Resources/Localizable.xcstrings (the catalog that ships), the same way as
tools/add_g6_a11y_localizations.py.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    'cardSheet.page.position %lld %lld': ('Page %1$lld of %2$lld', '第 %1$lld 页，共 %2$lld 页'),
    'cardSheet.expand': ('Expand', '展开'),
    'cardSheet.collapse': ('Collapse', '收起'),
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
    print(f'{len(S)} sheet-card strings written')


if __name__ == '__main__':
    main()
