#!/usr/bin/env python3
"""train-fix #133: nearby my-teams / recruiting retry lines (visible · and spoken ， forms) and the place card's
资料来源 展开 / 收起 toggle, moved from inline Chinese/English pairs into the catalog.

Idempotent. Inserts only its own entries into Resources/Localizable.xcstrings, in the catalog's own layout.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans). `nearby.w208.mine.failed` (the visible my-teams line) already exists.
S = {
    'nearby.w208.mine.failedSpoken': ("Couldn't load your teams, tap to retry", '队伍获取失败，轻点重试'),
    'nearby.w208.recruit.failedLine': ("Couldn't load nearby teams · tap to retry", '附近的队伍获取失败 · 轻点重试'),
    'nearby.w208.recruit.failedSpoken': ("Couldn't load nearby teams, tap to retry", '附近的队伍获取失败，轻点重试'),
    'nearby.w208.recruit.noAreaLine': ('Location is needed to see nearby teams · tap to retry', '需要定位才能看附近的队伍 · 轻点重试'),
    'nearby.w208.recruit.noAreaSpoken': ('Location is needed to see nearby teams, tap to retry', '需要定位才能看附近的队伍，轻点重试'),
    'roam.place.sources.show': ('Show sources', '资料来源 展开'),
    'roam.place.sources.hide': ('Hide sources', '资料来源 收起'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh):
    if isinstance(en, dict):
        # Plural: {'one': ..., 'other': ...} per language.
        def plural(forms):
            return {'variations': {'plural': {k: unit(v) for k, v in forms.items()}}}
        return {'extractionState': 'manual', 'localizations': {'en': plural(en), 'zh-Hans': plural(zh)}}
    return {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}


def block(key, value):
    # Same layout as the catalog's Xcode-written entries (`"key" : {`, two-space indent), so the
    # rest of the file is left byte-for-byte as it is.
    text = json.dumps({key: value}, ensure_ascii=False, indent=2, separators=(',', ' : '))
    return ['  ' + line for line in text.splitlines()[1:-1]]


HEAD = re.compile(r'^    ("(?:[^"\\]|\\.)*") ?: ?\{$')


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    catalog = json.loads(text)
    lines = text.split('\n')
    written = 0
    for key, (en, zh) in sorted(S.items()):
        want = entry(en, zh)
        if catalog['strings'].get(key) == want:
            continue
        starts = [(json.loads(m.group(1)), i) for i, m in ((i, HEAD.match(l)) for i, l in enumerate(lines)) if m]
        new = block(key, want)
        old = next((i for k, i in starts if k == key), None)
        if old is not None:
            end = next(j for j in range(old, len(lines)) if lines[j] in ('    }', '    },'))
            if lines[end].endswith(','):
                new[-1] += ','
            lines[old:end + 1] = new
        else:
            after = next((i for k, i in starts if k > key), None)
            if after is None:
                last = max(i for _, i in starts)
                end = next(j for j in range(last, len(lines)) if lines[j] in ('    }', '    },'))
                lines[end] = '    },'
                lines[end + 1:end + 1] = new
            else:
                new[-1] += ','
                lines[after:after] = new
        written += 1
        catalog = json.loads('\n'.join(lines))
    path.write_text('\n'.join(lines), encoding='utf-8')
    json.loads(path.read_text(encoding='utf-8'))
    print(f'{written} of {len(S)} strings written')


if __name__ == '__main__':
    main()
