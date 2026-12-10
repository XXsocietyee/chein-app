#!/usr/bin/env python3
"""cloud-1209 test-fix-2: the image-only stamp album collage cell speaks its number and, when present, the
stamp caption, so VoiceOver can tell stamps apart.

Idempotent. Each key is inserted as text right after an anchor key of the same family, in the catalog's
Xcode format, so the rest of Resources/Localizable.xcstrings is left byte-identical (no re-serialisation).
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# anchor key -> {key: (en, zh-Hans)}
LOCALIZABLE = {
    'stampAlbum.openStamp %lld': {
        'stampAlbum.openStamp %lld %@': ('Open stamp %1$lld, %2$@', '放大第 %1$lld 枚邮票，%2$@'),
    },
}

def q(text):
    return json.dumps(text, ensure_ascii=False)


def entry_text(key, en, zh):
    unit = lambda value: (
        '        "%s" : {\n          "stringUnit" : {\n            "state" : "translated",\n'
        '            "value" : %s\n          }\n        }' % ('{lang}', q(value)))
    return ('    %s : {\n      "extractionState" : "manual",\n      "localizations" : {\n%s,\n%s\n      }\n    },\n'
            % (q(key), unit(en).replace('{lang}', 'en'), unit(zh).replace('{lang}', 'zh-Hans')))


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
    print('%d Localizable stamp-album a11y strings written' % add_localizable())


if __name__ == '__main__':
    main()
