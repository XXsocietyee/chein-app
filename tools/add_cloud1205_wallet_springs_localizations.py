#!/usr/bin/env python3
"""cloud-1205 wallet-springs strings: VoiceOver names of the peeking tickets in the wallet carousel.

Idempotent. Inserts each missing key as text in Xcode's layout before the first key that sorts after it, so the
catalog's existing bytes do not move (re-serialising the whole file would reformat thousands of lines).
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    'carousel.nextTicket %@': ('Next ticket, %@', '下一张票，%@'),
    'carousel.previousTicket %@': ('Previous ticket, %@', '上一张票，%@'),
}

KEY_LINE = re.compile(r'^    ("(?:[^"\\]|\\.)*") ?: \{$')


def block(key, en, zh):
    def unit(lang, value):
        return (f'        {json.dumps(lang)} : {{\n          "stringUnit" : {{\n            "state" : "translated",\n'
                f'            "value" : {json.dumps(value, ensure_ascii=False)}\n          }}\n        }}')
    return (f'    {json.dumps(key, ensure_ascii=False)} : {{\n      "extractionState" : "manual",\n      "localizations" : {{\n'
            f'{unit("en", en)},\n{unit("zh-Hans", zh)}\n      }}\n    }},\n')


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    lines = text.splitlines(keepends=True)
    added = 0
    for key, (en, zh) in S.items():
        if key in existing:
            continue
        at = None
        for i, line in enumerate(lines):
            m = KEY_LINE.match(line.rstrip('\n'))
            # Only top-level catalog keys count; a nested "localizations" line can sit at the same indent.
            if m and json.loads(m.group(1)) in existing and json.loads(m.group(1)).lower() > key.lower():
                at = i
                break
        if at is None:
            raise SystemExit(f'no insertion point for {key}')
        lines.insert(at, block(key, en, zh))
        added += 1
    out = ''.join(lines)
    json.loads(out)
    path.write_text(out, encoding='utf-8')
    print(f'{added} wallet-springs strings added')


if __name__ == '__main__':
    main()
