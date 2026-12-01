#!/usr/bin/env python3
"""parity/g8-kits chance group strings (docs/parity-g8/kits-parts/chance.md; MP chengyinhub-xcx/pages/playkit on
feature/wave2-integrated-1130). Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # playkit-diceroll/index.wxml:59 full-screen `dz` aria
    'playkit.dice.tapHint': ('Shake the phone or tap the screen to roll', '摇一摇手机，或点屏幕扔一次'),
    # playkit-diceroll/index.wxml:53 inline 掷骰子 aria
    'playkit.dice.inlineA11y': ('Shake the phone or tap here to roll the dice', '摇一摇手机，或点这里掷骰子'),
    # playkit-diceroll/index.wxml:20 d20 stage aria
    'playkit.d20.a11y.rolling': ('The twenty-sided die is spinning', '二十面骰旋转中'),
    'playkit.d20.a11y.idle': ('3D twenty-sided die', '立体二十面骰'),
    'playkit.d20.a11y.values %@': ('This roll: %@', '本次骰点：%@'),
    # playkit-diceroll/index.wxml:26 d20 outcome aria
    'playkit.d20.outcome.pass %lld': ('Total %lld, check passed', '总分 %lld，检定成功'),
    'playkit.d20.outcome.fail %lld': ('Total %lld, check failed', '总分 %lld，检定失败'),
    # playkit-dailysign/index.js HINT.print, index.wxml:69 / 83-84
    'playkit.daily.printing': ('Printing', '出票中'),
    'playkit.daily.tearAlt': ("Can't tear it? Tap here", '撕不下来？点这里'),
    'playkit.daily.tearAlt.a11y': ('Tear off the slip', '直接撕下小票'),
    'playkit.daily.tearFirst': ('Tear it off first', '先撕下来'),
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
    print(f'{len(S)} G8 kits chance strings written')


if __name__ == '__main__':
    main()
