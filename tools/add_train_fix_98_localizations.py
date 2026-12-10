#!/usr/bin/env python3
"""train-fix #98 strings: the club discover feed sign-in notice and the create wizard's previous-step button and
host-application redirect line.

Idempotent. Inserts or replaces each entry in Resources/Localizable.xcstrings in place (Xcode ` : ` style, at its
sorted position) so the rest of the catalog keeps its bytes.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # MP talent/list: a 401 on the discover feed (ClubCommunityViews notice).
    'club.community.signInRequired': ('Sign in to see posts', '登录后查看帖文'),
    # MP create index.js onBack: the wizard's previous-step button in the toolbar.
    'club.ops.create.previousStep': ('Back', '上一步'),
    # MP create wxml:13-16: a non-host is being sent to the host application.
    'club.ops.create.redirectingHost': ('Taking you to the host application', '正在前往主理人申请'),
}


def entry_text(key, en, zh):
    entry = {'extractionState': 'manual', 'localizations': {
        'en': {'stringUnit': {'state': 'translated', 'value': en}},
        'zh-Hans': {'stringUnit': {'state': 'translated', 'value': zh}},
    }}
    body = json.dumps({key: entry}, ensure_ascii=False, indent=2, separators=(',', ' : '))
    # Drop the outer braces and indent the block to the `strings` level.
    inner = body.split('\n')[1:-1]
    return ['  ' + line for line in inner]


KEY_LINE = re.compile(r'^    "((?:[^"\\]|\\.)*)"\s?: \{$')


def upsert(lines, key, block):
    starts = [(i, json.loads('"' + m.group(1) + '"')) for i, line in enumerate(lines) if (m := KEY_LINE.match(line))]
    for n, (i, existing) in enumerate(starts):
        if existing == key:
            end = i
            while not re.match(r'^    \},?$', lines[end]):
                end += 1
            comma = lines[end].endswith(',')
            lines[i:end + 1] = block[:-1] + [block[-1] + (',' if comma else '')]
            return
    for i, existing in starts:
        if existing > key:
            lines[i:i] = block[:-1] + [block[-1] + ',']
            return
    raise SystemExit(f'no insertion point for {key}')


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    lines = path.read_text(encoding='utf-8').split('\n')
    for key, (en, zh) in S.items():
        upsert(lines, key, entry_text(key, en, zh))
    text = '\n'.join(lines)
    json.loads(text)
    path.write_text(text, encoding='utf-8')
    print(f'{len(S)} train-fix #98 strings written')


if __name__ == '__main__':
    main()
