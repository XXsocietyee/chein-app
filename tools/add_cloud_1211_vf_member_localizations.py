#!/usr/bin/env python3
"""cloud-1211 lane vf-member (visual fidelity with the mini-program member pages): zh-Hans verbatim from the
mini-program pages (chengyinhub-xcx/subpackageMember/**), English per TRANSLATION.md.

Idempotent. Inserts only missing keys into Resources/Localizable.xcstrings, each next to its
sorted neighbour and in the catalog's own `"key" : value` layout, so the file is not rewritten.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans). A plural English value is a dict of plural cases.
S = {
    "vfMember.appealMine.title": ("My appeals", "我的申诉"),
    "vfMember.myinvite.issuing": ("On its way", "发放中"),
    "vfMember.myinvite.locked": ("Locked", "待解锁"),
    "vfMember.reportMine.title": ("My reports", "我的举报"),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh):
    if isinstance(en, dict):
        en_loc = {'variations': {'plural': {case: unit(value) for case, value in en.items()}}}
    else:
        en_loc = unit(en)
    return {'extractionState': 'manual', 'localizations': {'en': en_loc, 'zh-Hans': unit(zh)}}


def block(key, value):
    body = json.dumps(value, ensure_ascii=False, indent=2, separators=(',', ' : '))
    body = body.replace('\n', '\n    ')
    return '    ' + json.dumps(key, ensure_ascii=False) + ' : ' + body


def main():
    text = CATALOG.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    order = sorted(existing)
    added = 0
    for key in sorted(S):
        if key in existing:
            continue
        en, zh = S[key]
        # Insert before the first existing key that sorts after this one (keeps the diff local).
        after = next((k for k in order if k > key), None)
        new = block(key, entry(en, zh))
        if after is None:
            marker = '\n  },\n  "version"'
            index = text.rindex(marker)
            text = text[:index] + ',\n' + new + text[index:]
        else:
            quoted = '\n    ' + json.dumps(after, ensure_ascii=False)
            index = text.find(quoted + ' : {')
            if index < 0:
                index = text.index(quoted + ': {')
            text = text[:index] + '\n' + new + ',' + text[index:]
        order.append(key)
        order.sort()
        existing[key] = True
        added += 1
    json.loads(text)
    CATALOG.write_text(text, encoding='utf-8')
    print(f'{added} vf-member strings added ({len(S)} defined)')


if __name__ == '__main__':
    main()
