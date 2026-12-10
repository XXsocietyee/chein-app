#!/usr/bin/env python3
"""train-fix #146 strings: author confirm-price fee line and the partner-terms footnotes (MP wording).

Idempotent. Edits Resources/Localizable.xcstrings as text so the rest of the catalog is not reformatted:
a missing key is appended in the entry layout the catalog tail already uses; an existing key whose
value differs gets only that value string replaced in place.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
P = 'publisherPricing.'

# key: (en, zh-Hans)
S = {
    # Fee with its platform rate, `¥1.20（6%）` (MP feeText).
    'feeWithRate %@ %@': ('%1$@ (%2$@%%)', '%1$@（%2$@%%）'),
    # MP partner-terms footnotes (pricing-confirm index.wxml), zh wording from the live page.
    'termsFreezeWhenSalesOpenSettlement': ('Terms freeze when sales open; settlement shares actual ticket revenue.', '开售后条款锁定，按实际票款分成结算'),
    'termsFreezeWhenSalesOpenSettlement44': ('Terms freeze when sales open; settlement counts actual redeemed people.', '开售后条款锁定，按实际核销人数结算'),
    'theLineupFreezesWhenSalesOpen': ('The lineup freezes when sales open; referral partnerships have no cash share.', '开售后阵容锁定，引流型合作不产生现金分成'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry_text(key, en, zh):
    body = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    text = json.dumps({key: body}, ensure_ascii=False, indent=2)
    inner = text.split('\n')[1:-1]
    return '\n'.join('  ' + line for line in inner)


def value_of(entry, language):
    return entry.get('localizations', {}).get(language, {}).get('stringUnit', {}).get('value')


def replace_value(text, old, new):
    for sep in ('" : ', '": '):
        needle = '"value' + sep + json.dumps(old, ensure_ascii=False)
        if text.count(needle) == 1:
            return text.replace(needle, '"value' + sep + json.dumps(new, ensure_ascii=False))
    raise SystemExit(f'cannot place a unique value {old!r}')


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    tail = '\n  },\n  "version"'
    assert text.count(tail) == 1, 'unexpected catalog tail'
    written = 0
    for suffix, (en, zh) in S.items():
        key = P + suffix
        if key not in strings:
            text = text.replace(tail, ',\n' + entry_text(key, en, zh) + tail)
            written += 1
            continue
        for language, want in (('en', en), ('zh-Hans', zh)):
            have = value_of(strings[key], language)
            assert have is not None, f'{key} has no {language} value'
            if have != want:
                text = replace_value(text, have, want)
                written += 1
    after = json.loads(text)['strings']
    for suffix, (en, zh) in S.items():
        assert (value_of(after[P + suffix], 'en'), value_of(after[P + suffix], 'zh-Hans')) == (en, zh), suffix
    path.write_text(text, encoding='utf-8')
    print(f'{written} publisher pricing value(s) written')


if __name__ == '__main__':
    main()
