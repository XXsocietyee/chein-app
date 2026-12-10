#!/usr/bin/env python3
"""train-fix #229 strings: club AI 策划 duration and route-stop counts.

Idempotent. Inserts each missing key into Resources/Localizable.xcstrings in Xcode's layout, at its sorted
place, without rewriting the rest of the catalog (so other branches' catalog edits still merge). A key that
is already present is rewritten in place when its values differ.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans) or (en_variations, zh_variations) where a variations value is {'one': ..., 'other': ...}
S = {
    'clubAIDesign.minutes %lld': ({'one': 'About %lld minute', 'other': 'About %lld minutes'}, '约 %lld 分钟'),
    'clubAIDesign.routeStops %lld': ({'one': 'Route stop · %lld', 'other': 'Route stops · %lld'}, '路线节点 · %lld'),
}


def unit(value):
    if isinstance(value, dict):
        return {'variations': {'plural': {case: {'stringUnit': {'state': 'translated', 'value': text}}
                                          for case, text in value.items()}}}
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh):
    return {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}


def block(key, value):
    body = json.dumps({key: value}, ensure_ascii=False, indent=2, separators=(',', ' : '))
    lines = body.split('\n')[1:-1]  # drop the outer braces
    return '\n'.join('  ' + line for line in lines)


def head(text, key):
    for sep in (' : {', ': {'):
        marker = '\n    ' + json.dumps(key, ensure_ascii=False) + sep
        at = text.find(marker)
        if at != -1:
            return at + 1
    raise SystemExit(f'cannot find {key!r} in the catalog')


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    keys = list(strings)
    written = 0
    for key, (en, zh) in S.items():
        value = entry(en, zh)
        if key in strings:
            if strings[key].get('localizations', {}).get('en') == value['localizations']['en'] and \
                    strings[key].get('localizations', {}).get('zh-Hans') == value['localizations']['zh-Hans']:
                continue
            start = head(text, key)
            nxt = keys[keys.index(key) + 1] if keys.index(key) + 1 < len(keys) else None
            end = head(text, nxt) if nxt else text.rindex('\n  },\n  "version"') + 1
            old = text[start:end]
            tail = ',\n' if old.rstrip().endswith(',') else '\n'
            text = text[:start] + block(key, value) + tail + text[end:]
        else:
            after = next((k for k in keys if k.lower() > key.lower()), None)
            if after is None:
                close = text.rindex('\n    }\n  },\n  "version"') + len('\n    }')
                text = text[:close] + ',\n' + block(key, value) + text[close:]
            else:
                at = head(text, after)
                text = text[:at] + block(key, value) + ',\n' + text[at:]
        strings = json.loads(text)['strings']
        keys = list(strings)
        written += 1
    json.loads(text)
    path.write_text(text, encoding='utf-8')
    print(f'{written} of {len(S)} train-fix #229 strings written')


if __name__ == '__main__':
    main()
