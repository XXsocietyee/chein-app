#!/usr/bin/env python3
"""r17 L15 team social layer strings (complementary clues, meeting point, team progress sheet, director takeover).
Mirrors the mini-program copy in pages/playkit/utils/team-social.js and pages/play/utils/team-social.js.
Idempotent: re-running rewrites the same values."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# Owner 12-22: no pause, follow-the-leader or imposter switch in play; their strings are removed from the catalog.
REMOVED = (
    'teamSocial.director.paused',
    'teamSocial.director.resume',
    'teamSocial.follow %@',
    'teamSocial.followUnknown',
    'teamSocial.imposter.off',
    'teamSocial.imposter.on',
    'teamSocial.pause',
    'teamSocial.paused %@',
    'teamSocial.pausedNoName',
    'teamSocial.playOn',
    'teamSocial.resume',
    'teamSocial.pause.help',
    'teamSocial.pause.leave',
)

# key: (en, zh-Hans)
S = {
    'roleView.fragments %lld %lld': ('You hold %1$lld of %2$lld clue pieces. Swap with teammates to answer.', '你手上 %1$lld/%2$lld 块线索，和队友交换才能作答'),
    'roleView.meet.title %lld %lld': ('Meeting point · %1$lld/%2$lld here', '集合点 · %1$lld/%2$lld 人已到'),
    'roleView.meet.waiting %@': ('Still on the way: %@', '还在路上：%@'),
    'roleView.meet.wait %lld': ('Up to %lld more min', '最多再等 %lld 分钟'),
    'roleView.meet.timedOut': ("Time's up. Whoever is here can read on.", '等满时间了，先到的人先看'),
    'teamSocial.title': ('Team', '队伍'),
    'teamSocial.done': ('Done', '完成'),
    'teamSocial.teammate': ('Teammate', '队友'),
    'teamSocial.leader': ('Leader', '队长'),
    'teamSocial.status.arrived': ('Arrived', '已到'),
    'teamSocial.status.moving': ('On the way', '在路上'),
    'teamSocial.status.notStarted': ('Not started', '未出发'),
    'teamSocial.status.done': ('Finished', '已走完'),
    'teamSocial.stations %lld': ('%lld stops', '%lld 站'),
    'teamSocial.imposter.peek': ('Tap to see your role (keep it hidden)', '点一下看你的身份（别让队友看到）'),
    'teamSocial.imposter.you %@': ('You are the imposter: %@', '你是内鬼：%@'),
    'teamSocial.imposter.crew': ('You are crew. One teammate is the imposter.', '你是队员，队里藏着一名内鬼'),
    'teamSocial.imposter.meeting': ('Meeting: find the imposter', '开会：找出内鬼'),
    'teamSocial.vote.accuse': ('Team accusation', '全队指认'),
    'teamSocial.vote.imposter': ('Find the imposter', '找出内鬼'),
    'teamSocial.vote.progress %lld %lld': ('%1$lld/%2$lld voted', '已投 %1$lld/%2$lld'),
    'teamSocial.vote.close': ('Reveal result', '公布结果'),
    'teamSocial.vote.picked %@': ('The team chose: %@', '全队选了：%@'),
    'teamSocial.vote.tie': ('Tied vote, no decision', '票数相同，没有结论'),
    'teamSocial.vote.count %@ %lld': ('%1$@ · %2$lld votes', '%1$@ %2$lld 票'),
    'teamSocial.vote.ballot %@ %@': ('%1$@ → %2$@', '%1$@ → %2$@'),
    'teamSocial.reveal.caught %@ %@': ('Caught! The imposter was %1$@. Goal: %2$@', '抓到了！内鬼是 %1$@，目标：%2$@'),
    'teamSocial.reveal.escaped %@ %@': ('The imposter escaped. It was %1$@. Goal: %2$@', '内鬼逃脱了。内鬼是 %1$@，目标：%2$@'),
    'teamSocial.teamVote': ('Team vote', '全队投票'),
    'teamSocial.failed': ("That didn't go through. Try again.", '没有成功，请重试'),
    'teamSocial.director.title': ('Team imposter', '组队内鬼'),
    'teamSocial.director.on': ('Turn on imposter', '开启内鬼'),
    'teamSocial.director.off': ('Turn off imposter', '关闭内鬼'),
    'teamSocial.director.goal': ('Edit goal', '改目标'),
    'teamSocial.director.goalPlaceholder': ('Information-only goal, up to 60 characters', '只写信息层目标，60 字内'),
    'teamSocial.director.save': ('Save', '保存'),
    'teamSocial.director.cancel': ('Cancel', '取消'),
    'teamSocial.director.openVote': ('Hold vote', '开会投票'),
    'teamSocial.director.closeVote': ('Reveal', '公布'),
    'teamSocial.director.members %lld': ('%lld members', '%lld 人'),
    'teamSocial.director.imposter %@': ('Imposter: %@', '内鬼：%@'),
    'teamSocial.director.imposterOff': ('Imposter mode off', '内鬼模式未开'),
    'teamSocial.director.revealed': ('Revealed', '已揭晓'),
    'teamSocial.director.vote %lld %lld': ('Vote %1$lld/%2$lld', '投票 %1$lld/%2$lld'),
    'teamSocial.director.goalLine %@': ('Goal: %@', '目标：%@'),
    'teamSocial.director.assign %@': ('Make %@ the imposter', '指定%@为内鬼'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key in REMOVED:
        strings.pop(key, None)
    for key, (en, zh) in S.items():
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
        else:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} r17 L15 team social strings written')


if __name__ == '__main__':
    main()
