#!/usr/bin/env python3
"""12-10 Liquid Dark primitives (CYLiquidDark.swift).

Idempotent. Writes Resources/Localizable.xcstrings (the catalog that ships), the same way as
tools/add_g6_a11y_localizations.py.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    'liquid.code.label': ('Verification code', '验证码'),
    'liquid.close': ('Close', '关闭'),
    'liquid.search.empty': ('Start typing to see your results', '输入关键词查看结果'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in S.items():
        entry = strings.setdefault(key, {'extractionState': 'manual', 'localizations': {}})
        entry.setdefault('localizations', {})
        entry['localizations']['en'] = unit(en)
        entry['localizations']['zh-Hans'] = unit(zh)
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f"{len(S)} liquid strings written")


if __name__ == '__main__':
    main()
