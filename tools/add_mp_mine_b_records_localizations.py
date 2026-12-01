#!/usr/bin/env python3
"""mp-mine B lane (P44, 20:40 sweep): 我的 记录 / 徽章 rows above the tabs (App/MemberRecordsSection.swift)."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

S = {
    'member.records.title': ('Records', '记录'),
    'member.records.distance': ('Distance walked', '累计里程'),
    'member.records.walks': ('Walks', '漫游次数'),
    'member.records.empty': ('No walks yet. Start a roam and your distance and stamps show up here.',
                             '还没有漫游记录。开始一次漫游，里程和印章会出现在这里。'),
    'member.records.empty.action': ('Start exploring', '开始探索'),
    'member.records.badges.empty': ('No badges yet. Explore the city to earn your first one.', '还没有徽章。去城市里探索，点亮第一枚。'),
    'member.records.badge.locked': ('Locked', '未解锁'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in S.items():
        strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} mp-mine B records strings written')


if __name__ == '__main__':
    main()
