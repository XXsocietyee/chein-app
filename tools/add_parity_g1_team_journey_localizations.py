#!/usr/bin/env python3
"""G1-team-journey parity lane: writes Resources/ParityG1TeamJourney.xcstrings.

Chinese copy is verbatim from the mini-program (chengyinhub-xcx) pages in scope: pages/team/{detail,join},
subpackageJourney/pages/{landing,seats,settle,report,promo} and rank-board, pages/play/{circle,merchant,poi-challenge}.
A separate table keeps this lane's keys out of the shared Localizable.xcstrings. Idempotent; rewrites the table."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLE = ROOT / 'Resources' / 'ParityG1TeamJourney.xcstrings'

# key: (en, zh-Hans)
S = {
    # pages/team/utils/team-applicant-rows.js applicantRows `sub`: 持本场票 · <ago> · <left>后失效
    'g1tj.applicant.ticket': ('Holds a ticket for this session', '持本场票'),
    'g1tj.applicant.justNow': ('Applied just now', '刚刚申请'),
    'g1tj.applicant.minutesAgo %lld': ('Applied %lld min ago', '%lld 分钟前申请'),
    'g1tj.applicant.hoursAgo %lld': ('Applied %lld h ago', '%lld 小时前申请'),
    'g1tj.applicant.daysAgo %lld': ('Applied %lld d ago', '%lld 天前申请'),
    'g1tj.applicant.expiresMinutes %lld': ('Expires in %lld min', '%lld 分钟后失效'),
    'g1tj.applicant.expiresHours %lld': ('Expires in %lld h', '%lld 小时后失效'),
    # subpackageJourney/components/rank-board/index.js load(): per-board failure copy
    'g1tj.rank.teamsFailed': ("The team board didn't load", '队伍榜暂未加载'),
    'g1tj.rank.teamFailed': ("The in-team board didn't load", '队内榜暂未加载'),
    'g1tj.rank.teamMembersOnly': ('Only members of this team can see the in-team board', '队内榜仅本队成员可看'),
    # journey-view.js teamRankView: a member row without a name
    'g1tj.rank.teammate': ('Teammate', '队员'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    strings = {}
    for key in sorted(S):
        en, zh = S[key]
        strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    data = {'sourceLanguage': 'en', 'strings': strings, 'version': '1.0'}
    TABLE.write_text(json.dumps(data, ensure_ascii=False, indent=2, separators=(',', ': ')) + '\n', encoding='utf-8')
    print(f'{TABLE.relative_to(ROOT)}: {len(strings)} keys')


if __name__ == '__main__':
    main()
