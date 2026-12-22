#!/usr/bin/env python3
"""r17 port, lane A: story badges, the full-screen entitlement state, first arrival, 查看票夹.
Same words as the mini program. Idempotent: re-running rewrites the same values."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # L08
    'profile.badges.story': ('Story badges', '剧情徽章'),
    'playx.refusal.close': ('Back', '返回'),
    # L06
    'firstArrival.kicker': ('To the start', '去起点'),
    'firstArrival.distance %@ %lld': ('About %1$@ · %2$lld min walk', '约 %1$@ · 步行 %2$lld 分钟'),
    'firstArrival.arrived': ("I'm at the start", '我到起点了'),
    'nativeR2.city.arrived %@': ("You're here: %@", '你到了：%@'),
    # L05
    'topicReveal.viewWallet': ('View ticket wallet', '查看票夹'),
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
    print(f'{len(S)} r17 port A strings written')


if __name__ == '__main__':
    main()
