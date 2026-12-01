#!/usr/bin/env python3
"""parity/g8-play help / cast / looks strings (scratchpad cmp/help-cast-looks.md FIX list). MP-verbatim zh-Hans. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # pages/play/utils/play-help-panel.js:287, :352
    'playHelp.saveFailed': ("The original request couldn't be saved, so nothing was sent", '无法保存原请求，暂不提交'),
    # pages/play/cast-play.wxml:16
    'cast.start.next': ('Next', '下一步'),
    # pages/play/cast-play.wxml:27
    'cast.playbill.close': ('Close', '收起'),
    # pages/play/utils/cast-play.js:151
    'cast.card.trustFor %@': ('How %@ sees you', '%@对你'),
    # pages/play/utils/cast-play.js:184
    'cast.ending.count %lld': ('This route has %lld endings.', '这条线有 %lld 种结局。'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in S.items():
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
        else:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} parity g8 play help/cast/looks strings written')


if __name__ == '__main__':
    main()
