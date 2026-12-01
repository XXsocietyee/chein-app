#!/usr/bin/env python3
"""G8-journey sub-lane J: writes Resources/ParityG8JourneyJ.xcstrings.

Chinese copy is verbatim from the mini-program (chengyinhub-xcx, origin/feature/wave2-integrated-1130):
subpackageJourney/pages/settle, subpackageJourney/utils/share-card.js, pages/play/utils/route-card.js and the
roam / team / poi pages in the G5-journey scope. A separate table keeps this lane's keys out of the shared
Localizable.xcstrings. Idempotent; rewrites the table."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLE = ROOT / 'Resources' / 'ParityG8JourneyJ.xcstrings'

# key: (en, zh-Hans)
S = {
    # key: (en, zh-Hans); zh-Hans verbatim from the mini-program (cite file:line in a comment)
    # subpackageJourney/utils/journey-view.js:337 referralView: inviter without a nickname
    'g8jj.landing.friend': ('Friend', '朋友'),
    # subpackageJourney/pages/landing/index.js:192 seat claimed fact 席位
    'g8jj.landing.seatNo %@': ('Seat %@', '第 %@ 席'),
    # subpackageRoam/components/cy/share-card/index.js:98 invite heading
    'g8jj.invite.heading': ('Invite friends', '邀请好友'),
    # subpackageRoam/components/cy/share-card/index.js:53 invite eyebrow
    'g8jj.invite.eyebrow': ('Invite · Walk this route with me', '邀请 · 和我一起走这条路'),
    # subpackageRoam/components/cy/share-card/index.js:41-45 inviterLine
    'g8jj.invite.inviter %@': ('%@ invited you', '%@ 邀请你'),
    'g8jj.invite.inviterSeats %@ %lld': ('%1$@ invited you · %2$lld seats left', '%1$@ 邀请你 · 还有 %2$lld 个席位'),
    # subpackageRoam/components/cy/share-card/index.wxml:55 (no unused seat link yet)
    'g8jj.invite.preparing': ('Preparing the next seat', '正在准备下一席'),
    # subpackageRoam/components/cy/share-card/index.wxml:23 sc-brand
    'g8jj.brand': ('Questify', '城瘾'),
    # subpackageJourney/pages/settle/index.wxml:97-99 st-next-route
    'g8jj.settle.nextRoute': ('Next route', '推荐下一程'),
    'g8jj.settle.nextRouteA11y %@': ('Next route: %@', '推荐下一程：%@'),
    # subpackageJourney/pages/promo/index.js:29 requireLogin reason
    # pages/team/utils/team-seats.js:15 BLOCKER_TEXT.INVITE_EXPIRED (join hint)
    'g8jj.team.inviteExpired': ('Invite expired', '邀请已过期'),
    # pages/team/detail/index.js:235 refused read (TEAM_INFO_REFUSED) fallback title
    'g8jj.team.refused': ("Can't view this team", '无法查看这支队伍'),
    # pages/team/join/index.js:167 refused invitation sub line
    'g8jj.team.reshare': ('Ask the captain to share it again', '请让队长重新分享'),
    'g8jj.promo.signInReason': ('Sign in to see earnings', '登录后查看收益'),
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
