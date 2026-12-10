#!/usr/bin/env python3
"""train-fix #108 strings: the square feed list (帖文 tab) failure line, the rejected-post note, the play-card
VoiceOver labels and the 通关 mark.

Idempotent. Inserts or replaces each entry in Resources/Localizable.xcstrings in place (Xcode ` : ` style, at its
sorted position) so the rest of the catalog keeps its bytes.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    'square.feed.failedRetry': ('Couldn’t load posts. Try again.', '动态加载失败，请重试'),
    # Two keys joined with ` · ` in the view: the joined sentence must stay out of the catalog
    # (Tests/ContractChecks/test_mylike_page_ready.py lists it as mylike copy that has no key).
    'square.post.rejected': ('Not approved', '未通过审核'),
    'square.post.onlyYou': ('Only you can see this', '仅自己可见'),
    'square.post.viewTemplate.adapt.a11y': ('View template, remix this template', '看看模板，改编这个模板'),
    'square.post.viewTemplate.topic.a11y': ('View template, see the topic details', '看看模板，查看主题详情'),
    'square.post.tryPlay.a11y': ('Try it, start roaming this topic', '试玩，开始漫游这个主题'),
    'square.post.cleared': ('Cleared', '通关'),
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
    print(f'{len(S)} train-fix #108 strings written')


if __name__ == '__main__':
    main()
