#!/usr/bin/env python3
"""G6-a11y strings (docs/parity-g6/a11y.md): VoiceOver labels, hints and custom-action names.

Idempotent. Writes Resources/Localizable.xcstrings (the catalog that ships) and mirrors any key that already
exists in a Resources/*.fragment.json so a later regeneration cannot bring the old copy back.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # NativeGameKitsC accusation deck: VoiceOver twin of tap / horizontal swipe
    # Reader-locale punctuation for player text and spoken table cells
    'g6a11y.quoted %@': ('“%@”', '「%@」'),
    'g6a11y.labelValue %@ %@': ('%1$@: %2$@', '%1$@：%2$@'),
    # CityNodeRedeemView: the "redeem another" pill was hard-coded Chinese in every language
    'g6a11y.cityRedeem.nextOther': ('Redeem another player or stop', '核销其他玩家或节点'),
    'g6a11y.accusation.flip.hint': ('Swipe up or down to see the next or previous suspect.', '上下轻扫可查看下一位或上一位嫌疑人。'),
}

# Screen-audit strings (one file so parallel audits merge cleanly): key -> [en, zh-Hans].
S.update({k: tuple(v) for k, v in json.loads((ROOT / 'tools/g6_a11y_strings.json').read_text(encoding='utf-8')).items()})


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def write(path, strings_only_existing):
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog.get('strings')
    if not isinstance(strings, dict):
        return 0
    changed = 0
    for key, (en, zh) in S.items():
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
            changed += 1
        elif not strings_only_existing:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
            changed += 1
    if changed:
        path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    return changed


def main():
    total = write(ROOT / 'Resources/Localizable.xcstrings', False)
    for fragment in sorted((ROOT / 'Resources').glob('*.fragment.json')):
        write(fragment, True)
    print(f'{total} G6-a11y strings written')


if __name__ == '__main__':
    main()
