#!/usr/bin/env python3
"""parity/g8-play map_hud strings (play map, HUD, run bar, rally screen). MP-verbatim zh-Hans. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # pages/play/index.wxml:458 (end hold: 还有 {{runHoldLeft}} 站未完成), index.js:1577
    'playx.run.end.remaining %lld': ('%lld stops are not done yet', '还有 %lld 站未完成'),
    # pages/play/index.wxml:1103 (leader on the gathering screen, `leadStart`)
    'playx.lead.start': ('Start the journey', '开始行程'),
    # pages/play/index.wxml:236 (team rail aria-label: 跟随 / 不再跟随 + name), index.js:5925 onTeamRailTap
    'nativeR2.city.follow %@': ('Follow %@', '跟随%@'),
    'nativeR2.city.unfollow %@': ('Stop following %@', '不再跟随%@'),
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
    print(f'{len(S)} parity g8 play map_hud strings written')


if __name__ == '__main__':
    main()
