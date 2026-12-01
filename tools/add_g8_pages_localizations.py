#!/usr/bin/env python3
"""G8-pages strings (docs/parity-g8/pages.md): MP-verbatim copy for the non-game player pages.

Idempotent. Reads every tools/g8_pages_strings/*.json ({key: [en, zh-Hans]}, one file per screen group so parallel
audits merge cleanly), writes Resources/Localizable.xcstrings (the catalog that ships) and mirrors any key that
already exists in a Resources/*.fragment.json so a later regeneration cannot bring the old copy back.
Existing keys are overwritten, so an MP copy fix to an existing key goes here too.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

S = {}
for part in sorted((ROOT / 'tools/g8_pages_strings').glob('*.json')):
    S.update({k: tuple(v) for k, v in json.loads(part.read_text(encoding='utf-8')).items()})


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
    print(f'{total} G8-pages strings written')


if __name__ == '__main__':
    main()
