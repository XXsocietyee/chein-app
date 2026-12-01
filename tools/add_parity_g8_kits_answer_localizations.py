#!/usr/bin/env python3
"""parity/g8-kits answer group strings (docs/parity-g8/kits-parts/answer.md; MP chengyinhub-xcx/pages/playkit on
feature/wave2-integrated-1130). Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # playkit-hangman/index.wxml:65 g-btn while submitting
    'playkit.answer.submitting': ('Submitting…', '提交中…'),
    # playkit-hangman/index.wxml:17 hm__board aria-label (unsolved, keyboard mode)
    'playkit.hangman.boardLabel': ('Answer cells', '答案格'),
    # playkit-qa/index.wxml:34 lp__slots aria-label, playkit-hangman/index.wxml:17 (pool mode)
    'playkit.letterPool.answerRowReturn': ('Answer cells; tap a filled cell to return its character', '答案格，点已填的格子把字退回'),
    # playkit-profile/index.wxml:32 pf__ava-t once a photo is in
    'playkit.profile.avatarChange': ('Change photo', '换一张'),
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
    print(f'{len(S)} G8 kits answer strings written')


if __name__ == '__main__':
    main()
