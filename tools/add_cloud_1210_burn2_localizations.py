#!/usr/bin/env python3
"""cloud-1210 burn2 strings: the club plan-fallback (默认结局收尾) reason sheet, restyled to Liquid Dark, now reads its
field prompt and caption from the catalog instead of inline zh/en pairs.

Idempotent. Each key is inserted as text right after an anchor key of the same family, in the neighbours' format, so
the rest of Resources/Localizable.xcstrings is left byte-identical (no re-serialisation).
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# anchor key -> {key: (en, zh-Hans)}
LOCALIZABLE = {
    'club.topic.planFallback.reason %@': {
        'club.topic.planFallback.reasonPrompt': ("Say why this session can't keep following the plan",
                                                 '说明本场无法继续执行方案的原因'),
    },
    'club.topic.planFallback.title': {
        'club.topic.planFallback.wrapUpCaption': ('Confirm the wrap-up to continue', '确认收尾后继续'),
    },
}


def q(text):
    return json.dumps(text, ensure_ascii=False)


def entry_text(key, en, zh):
    unit = lambda lang, value: (
        '        "%s": {\n          "stringUnit": {\n            "state": "translated",\n'
        '            "value": %s\n          }\n        }' % (lang, q(value)))
    return ('    %s: {\n      "extractionState": "manual",\n      "localizations": {\n%s,\n%s\n      }\n    },\n'
            % (q(key), unit('en', en), unit('zh-Hans', zh)))


def add_localizable():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    added = 0
    for anchor, entries in LOCALIZABLE.items():
        missing = {k: v for k, v in entries.items() if k not in existing}
        if not missing:
            continue
        lines = text.split('\n')
        start = next(i for i, line in enumerate(lines) if line.startswith('    ' + q(anchor) + ' :')
                     or line.startswith('    ' + q(anchor) + ':'))
        end = next(i for i in range(start + 1, len(lines)) if lines[i] in ('    },', '    }'))
        if lines[end] == '    }':
            raise SystemExit('anchor %r is the last entry; pick another anchor' % anchor)
        block = ''.join(entry_text(k, en, zh) for k, (en, zh) in missing.items()).rstrip('\n')
        lines.insert(end + 1, block)
        text = '\n'.join(lines)
        added += len(missing)
    json.loads(text)
    path.write_text(text, encoding='utf-8')
    return added


def main():
    print('%d Localizable burn2 strings written' % add_localizable())


if __name__ == '__main__':
    main()
