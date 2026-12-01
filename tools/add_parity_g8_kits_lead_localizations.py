#!/usr/bin/env python3
"""parity/g8-kits lead strings (docs/parity-g8/kits.md; MP chengyinhub-xcx/pages/playkit on feature/wave2-integrated-1130). Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # play-stage/index.wxml:9-11 st__back (backLabel 退出, aria 退出这个玩法)
    'nativeGames.exit': ('Exit', '退出'),
    'nativeGames.exit.a11y': ('Exit this game', '退出这个玩法'),
    # stage.win(text): playkit-hidden/index.js:64, playkit-typein/index.js:123, playkit-ballshake/index.js:340
    'playkit.verdict.hiddenAll': ('Found them all', '全找到了'),
    'playkit.verdict.typeInExact': ('Word for word', '一字不差'),
    'playkit.verdict.ballShakeFull': ('All hits landed', '撞满了'),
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
    print(f'{len(S)} G8 kits lead strings written')


if __name__ == '__main__':
    main()
