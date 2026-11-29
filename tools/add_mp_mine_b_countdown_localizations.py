#!/usr/bin/env python3
"""mp-mine B lane (K50 mycanyuinfo): participation countdown in hours under 24 h, the 活动 noun for activities,
and the 403 / 404 链接已失效 · 返回 state.

MP subpackageMember/components/scene-member-participation-detail/index.js calculateTimeStatus:
`距离${subject}开始还剩N小时` when fewer than 24 hours are left, else `…N天`; subject is 路线 or 活动.
readFailure: 403 / 404 / GONE_RECORD_MSG → missing-param 链接已失效 · 返回.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en one, en other, zh)
S = {
    'playerJourney.parity.countdown.activity %lld': ('Activity starts in %lld day', 'Activity starts in %lld days', '距离活动开始还剩%lld天'),
    'playerJourney.parity.countdownHours %lld': ('Route starts in %lld hour', 'Route starts in %lld hours', '距离路线开始还剩%lld小时'),
    'playerJourney.parity.countdownHours.activity %lld': ('Activity starts in %lld hour', 'Activity starts in %lld hours', '距离活动开始还剩%lld小时'),
}

PLAIN = {
    'playerJourney.parity.detail.gone': ('This link is no longer valid', '链接已失效'),
    'playerJourney.parity.detail.goneBack': ('Back', '返回'),
}

# K50 orient-score: the unconfirmed appeal / dispute line. en was the placeholder "—"; zh is the MP wxml:109 copy.
CATALOG_ONLY = {
    'orientScore.review.unknown': ('Your last step is still being confirmed. Check back later for the result.',
                                   '上一步还在确认中，稍后回来看结果'),
}

# K50 myinvite: the next-page failure row (MP scene-member-invite-history wxml:59 `没加载出来 · 重试`). New key, catalog only.
CATALOG_NEW = {
    'social.invites.moreFailed': ("Didn't load · Retry", '没加载出来 · 重试'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entries():
    out = {}
    for key, (one, other, zh) in S.items():
        out[key] = {'localizations': {
            'en': {'variations': {'plural': {'one': unit(one), 'other': unit(other)}}},
            'zh-Hans': unit(zh)}}
    for key, (en, zh) in PLAIN.items():
        out[key] = {'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    return out


def write(path, new):
    catalog = json.loads(path.read_text(encoding='utf-8'))
    catalog['strings'].update(new)
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def main():
    new = entries()
    # Same entries in the catalog and the W204 participation fragment (test_w2_04 compares them).
    write(ROOT / 'Resources/Localizable.xcstrings', new)
    write(ROOT / 'Resources/W204ParticipationLocalizations.fragment.json', new)
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    for key, (en, zh) in CATALOG_ONLY.items():
        entry = catalog['strings'][key]
        entry['localizations']['en'] = unit(en)
        entry['localizations']['zh-Hans'] = unit(zh)
    for key, (en, zh) in CATALOG_NEW.items():
        catalog['strings'][key] = {'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(new)} mp-mine B countdown strings written')


if __name__ == '__main__':
    main()
