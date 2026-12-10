#!/usr/bin/env python3
"""cloud-1209 liquid-onboarding lane: sign-in large title, Not now, Settings search empty state.

Idempotent. Inserts only missing keys into Resources/Localizable.xcstrings, each next to its
sorted neighbour and in the catalog's own `"key" : value` layout, so the file is not rewritten.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans).
S = {
    # Sign-in sheet (LoginView): large left title + subtitle, toolbar cancel.
    'auth.login.continueTitle': ('Sign in to continue', '登录后继续'),
    'auth.login.reason': ('Sign in to register, join a club, and post.', '登录后即可报名、加入俱乐部和发帖'),
    'auth.login.notNow': ('Not now', '暂不登录'),
    # Settings search (SettingsView): outlined-card empty state.
    'settings.search.noResults %@': ('No results for “%@”', '没有找到「%@」相关设置'),
    'settings.search.noResults.detail': ('Try another word, like “privacy” or “language”.', '换个关键词试试，比如「隐私」或「语言」。'),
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
    print(f'{added} liquid-onboarding strings added ({len(S)} defined)')


if __name__ == '__main__':
    main()
