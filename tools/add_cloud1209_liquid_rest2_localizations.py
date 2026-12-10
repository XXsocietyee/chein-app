#!/usr/bin/env python3
"""cloud-1209 liquid-rest2 strings: copy added while moving the lane's screens to the Liquid Dark standard
(docs/cloud-1209/liquid-rest2.md) — dialog tiers replacing bare alerts, sheet chrome, demoted secondary actions,
and CJK literals that moved into the catalog.

Idempotent. Each missing key is inserted as text right after the nearest existing key that sorts before it, in the
catalog's Xcode format, so the rest of Resources/Localizable.xcstrings stays byte-identical (no re-serialisation).
"""
import bisect
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key -> (en, zh-Hans)
LOCALIZABLE = {
    "nativeComponentAuthor.choice.unsetKeepsOriginal": ("Not set (keeps original meaning)", "未配置（保留原语义）"),
    "nativeComponentAuthor.operation.add": ("ADD · Add to the original attribute", "ADD · 加减原属性"),
    "nativeComponentAuthor.operation.clamp": ("CLAMP · Original defined range", "CLAMP · 原定义范围"),
    "nativeComponentAuthor.operation.max": ("MAX · Original attribute upper bound", "MAX · 原属性上限操作"),
    "nativeComponentAuthor.operation.min": ("MIN · Original attribute lower bound", "MIN · 原属性下限操作"),
    "nativeComponentAuthor.operation.reset": ("RESET · Original initial value", "RESET · 原定义初始值"),
}


def q(text):
    return json.dumps(text, ensure_ascii=False)


def entry_text(key, en, zh):
    unit = lambda value: (
        '        "%s" : {\n          "stringUnit" : {\n            "state" : "translated",\n'
        '            "value" : %s\n          }\n        }' % ('{lang}', q(value)))
    return ('    %s : {\n      "extractionState" : "manual",\n      "localizations" : {\n%s,\n%s\n      }\n    },'
            % (q(key), unit(en).replace('{lang}', 'en'), unit(zh).replace('{lang}', 'zh-Hans')))


def add_localizable():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    added = 0
    for key in sorted(LOCALIZABLE):
        existing = json.loads(text)['strings']
        if key in existing:
            continue
        en, zh = LOCALIZABLE[key]
        ordered = sorted(existing)
        index = bisect.bisect_left(ordered, key)
        anchor = ordered[index - 1] if index > 0 else ordered[0]
        lines = text.split('\n')
        start = next(i for i, line in enumerate(lines)
                     if line.startswith('    ' + q(anchor) + ' :') or line.startswith('    ' + q(anchor) + ':'))
        end = next(i for i in range(start + 1, len(lines)) if lines[i] in ('    },', '    }'))
        if lines[end] == '    }':
            # The anchor is the last entry: insert before it instead.
            lines.insert(start, entry_text(key, en, zh))
        else:
            lines.insert(end + 1, entry_text(key, en, zh))
        text = '\n'.join(lines)
        added += 1
    json.loads(text)
    path.write_text(text, encoding='utf-8')
    return added


def main():
    print('%d Localizable liquid-rest2 strings written' % add_localizable())


if __name__ == '__main__':
    main()
