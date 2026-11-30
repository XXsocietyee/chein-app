#!/usr/bin/env python3
"""parity/g1-collect strings (docs/parity-g1/collect.md). MP-verbatim Chinese; English kept or added.

Idempotent: re-running rewrites the same values. Existing keys keep their other fields; only the
localizations listed here are replaced (an existing English plural variation is kept when `en` is None).
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en or None to keep the existing English, zh-Hans[, English plural `one` form])
S = {
    # exploration-goals wxml:7 以原操作重试
    'roam.goals.retryOriginal': ('Retry', '以原操作重试'),
    # exploration-goals index.js:4 METRIC.DISTINCT_ROUTES row unit 条路线 (the form keeps 条不同路线)
    'roam.goals.rowUnit.routes %lld': ('%lld routes', '%lld 条路线', '%lld route'),
    # exploration-export wxml:36 / index.js:16
    'roam.export.save': ('Save to Files', '保存到手机'),
    'roam.export.sourceChanged': ('Your records changed while preparing. Prepare the export again.', '来源已变化，已有部分不完整，请重新准备'),
    # monthly-recap wxml:12 fallback message
    'roam.tools.recap.failed': ("Couldn't load this month. Try again.", '暂时没读到，请重试'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh, *en_one) in S.items():
        english = {'variations': {'plural': {'one': unit(en_one[0]), 'other': unit(en)}}} if en_one else (unit(en) if en is not None else None)
        if key in strings and 'localizations' in strings[key]:
            loc = strings[key]['localizations']
            if english is not None:
                loc['en'] = english
            loc['zh-Hans'] = unit(zh)
        else:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': english, 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} parity g1-collect strings written')


if __name__ == '__main__':
    main()
