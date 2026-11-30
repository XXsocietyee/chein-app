#!/usr/bin/env python3
"""parity/g1-roam strings (docs/parity-g1/roam.md). MP chengyinhub-xcx copy verbatim. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # G1R-ROUTES-1: MP official-routes / official-route cy-error title="线路加载失败" (no sub line)
    'officialRoute.list.error': ("Couldn't load routes", '线路加载失败'),
    'officialRoute.detail.error': ("Couldn't load routes", '线路加载失败'),
    # G1R-TEAMS-1: MP my-teams guest gate cy-empty title="登录后查看"
    'nearby.mine.signInTitle': ('Sign in to view', '登录后查看'),
    # G1R-TEAMS-2: MP my-teams loadOpen openError
    'nearby.w208.recruit.failedTitle': ("Couldn't load nearby teams", '附近的队伍获取失败'),
    # G1R-TEAMS-3: MP my-teams _render application sub lines
    'nearby.mine.leaderSub %@': ('Leader %@', '队长 %@'),
    'nearby.mine.leaderSub.player': ('Leader Player', '队长 玩家'),
    'nearby.mine.rejectedSub': ("You can't apply to this team again", '不能再申请这支队伍'),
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
    print(f'{len(S)} parity-g1 roam strings written')


if __name__ == '__main__':
    main()
