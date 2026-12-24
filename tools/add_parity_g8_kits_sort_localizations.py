#!/usr/bin/env python3
"""parity/g8-kits sort-group strings (docs/parity-g8/kits-parts/sort.md; MP chengyinhub-xcx/pages/playkit on
feature/wave2-integrated-1130). Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # playkit-match/index.wxml:40 `ma__fb` is-no
    'playkit.match.fb.retryUnpair': ('Some pairs are wrong. Tap one to undo it and link again', '还有没连对的，点一下解开重连'),
    # playkit-silentorder/body.wxml:9 QR image aria-label
    'playkit.silent.qrA11y': ('Witness code, for the staff to scan', '见证码，请店员扫描'),
    # playkit-barter/index.js onPick toast
    'playkit.barter.alreadyUsed': ('This swap is already done', '这一步已经换过了'),
    'playkit.barter.notInBag %@': ('“%@” is not in your bag yet', '背包里还没有「%@」'),
    'playkit.barter.neededItem': ('the item it needs', '所需物品'),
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
    print(f'{len(S)} G8 kits sort strings written')


if __name__ == '__main__':
    main()
