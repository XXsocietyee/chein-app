#!/usr/bin/env python3
"""迷雾 Mist v2 strings (cloud-1205 mist-app). zh-Hans is the owner-approved prototype copy verbatim
(chengyin `design/mist-monopoly-prototypes`: design/prototypes/mist/src/mist.js); en is a plain translation. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # walking stat card (pcard)
    'mist.stat.city': ('City streets', '全城的街'),
    'mist.stat.pocket': ('Pocket · tap to open', '口袋 · 点开看'),
    'mist.stat.pocket.a11y %lld': ('Pocket, %lld finds', '口袋，%lld 样'),
    'mist.stat.loops': ('Blocks looped', '圈住的街块'),
    'mist.street.done': ('Done', '走完'),
    'mist.street.riddlesLeft %lld': ('%lld riddles left', '还有 %lld 个谜'),
    'mist.street.riddlesAll': ('All three riddles solved', '三个谜都解开了'),
    'mist.street.noData': ('No street data here yet', '这片还没有街道数据'),
    'mist.riddle.button': ("Today's riddles", '今天的谜'),
    # passport home
    'mist.home.title': ('Roam passport', '漫游护照'),
    'mist.home.line %@ %lld %lld': ('%1$@ · streets walked · %2$lld done · %3$lld looped', '%1$@ · 走过的街 · %2$lld 条走完 · 圈住 %3$lld 块'),
    'mist.home.atlas %lld': ('Atlas %lld', '图鉴 %lld'),
    'mist.home.go': ('Go', '出发'),
    'mist.home.walks %lld': ('Walks %lld', '足迹 %lld'),
    'mist.tier.0': ('First look', '初见'),
    'mist.tier.1': ('Regular', '熟客'),
    'mist.tier.2': ('Lit', '点亮'),
    'mist.tier.3': ('Clear through', '通透'),
    'mist.tier.none': ('Not yet', '未到'),
    'mist.letter.title': ("Today's letter", '今天的信'),
    'mist.letter.sub': ('Three riddles, any order', '三个谜，解哪个都行'),
    # riddles
    'mist.riddle.tag.1': ('1', '一'),
    'mist.riddle.tag.2': ('2', '二'),
    'mist.riddle.tag.3': ('3', '三'),
    'mist.riddle.name.text': ('One street hides a province in its name. Walk it end to end.', '有条路，名字里藏着一个省。把它从头走到尾。'),
    'mist.riddle.name.hint %@': ("It's right around you. Look on the map for “%@”.", '就在你脚下这一片。地图上找找「%@」字。'),
    'mist.riddle.name.solved %@': ("%@. A province. That's all.", '%@。一个省。就这么简单。'),
    'mist.riddle.loop.text': ('Walk all the way around the building with the most books.', '绕着藏书最多的那栋楼走一整圈。'),
    'mist.riddle.loop.hint': ('Close the loop: come back onto your own path and the fog inside clears at once.', '圈要闭合：绕回到你走过的路上，圈住的雾会一下子散开。'),
    'mist.riddle.loop.solved': ('All the way round. The books are inside.', '一整圈。书都在里面。'),
    'mist.riddle.dead.text': ('Find a lane with no way out, and walk to its end.', '找一条没有出口的弄堂，走到底。'),
    'mist.riddle.dead.hint': ('The thin dashed lines on the map are often dead ends.', '地图上细细的虚线，往往走不通。'),
    'mist.riddle.dead.solved': ("That's the end. Turn back; there's no other way.", '走到底了。回头吧，没别的路。'),
    'mist.riddle.crossed': ('One line crossed off the letter.', '信上划掉一条。'),
    'mist.riddles.lede': ('Three riddles, any order. Stuck? Ask for one hint.', '三个谜，先解哪个都行。想不出来，可以要一个提示。'),
    'mist.riddles.solved %@': ('Solved · %@', '解开了 · %@'),
    'mist.riddles.deadAnswer': ('a dead-end lane', '走到底的弄堂'),
    'mist.riddles.hint': ('Hint', '提示'),
    # stamps (slam)
    'mist.slam.street %@': ('%@ · walked end to end', '%@ · 走完了'),
    'mist.slam.street.sub': ('Street sign in your pocket', '路牌进了口袋'),
    'mist.slam.riddle': ('Solved', '解开了'),
    'mist.slam.lit %@': ('%@ · lit', '%@ · 点亮'),
    'mist.slam.lit.sub': ('This district is complete', '这个片区完成了'),
    # loops
    'mist.loop.title': ('Looped a block', '圈住了一块'),
    'mist.loop.found %lld': ('%lld finds showed up inside', '里面有 %lld 样东西露出来了'),
    'mist.loop.clear': ('The fog inside cleared', '里面的雾散了'),
    'mist.loop.hectares %@': ('%@ ha looped', '圈住了 %@ 公顷'),
    # district tiers
    'mist.tier.title %@ %@': ('%1$@ · %2$@', '%1$@ · %2$@'),
    'mist.tier.lit.sub': ("This area is lit now. Come back at night; it'll be different.", '这片算是点亮了。夜里再来，会不一样。'),
    'mist.tier.stamp': ('A district stamp', '盖了一枚片区邮票'),
    'mist.tier.walked %lld': ("You've walked %lld%% of its streets", '走过了 %lld%% 的街'),
    # the cat guide
    'mist.cat.start': ('Three riddles in the letter. Start with any.', '信上三个谜，随便先解哪个。'),
    'mist.cat.start.sub': ("The fog isn't going anywhere.", '雾不会跑。'),
    'mist.cat.firstPick': ('Picked something up.', '捡到东西了。'),
    'mist.cat.firstPick.sub': ('No rush to look. Wait till you stop.', '不急着看。停下来再说。'),
    'mist.cat.pocketEmpty': ('Your pocket is empty.', '口袋是空的。'),
    'mist.cat.pocketEmpty.sub': ('Head for the lights.', '朝有光的地方走。'),
    'mist.coach.0.title': ('Walk', '往前走'),
    'mist.coach.0.sub': ('The fog clears only along the path you walk.', '雾只沿着你走的路散开。'),
    'mist.coach.1.title': ('Head for the lights', '朝有光的地方走'),
    'mist.coach.1.sub': ("A light in the fog means something's there. Walk past it to pick it up; no tapping.", '雾里的光就是有东西。走过去就捡到了，不用点。'),
    'mist.coach.2.title': ('Walk a loop', '绕一个圈'),
    'mist.coach.2.sub': ('Turn a few corners and come back onto your path. The fog you loop clears at once.', '拐几个弯，绕回你走过的路上。圈住的雾会一下子散开。'),
    'mist.coach.done': ("That's all: walk, pick, loop.", '就这三件事：走，捡，圈。'),
    'mist.coach.done.sub': ('The letter has three riddles. Those you work out yourself.', '信上还有三个谜。那个得你自己想。'),
    'mist.checkin.title %@': ('Checked in at %@', '在%@打了卡'),
    'mist.checkin.sub': ('Stamp in your pocket', '邮票进了口袋'),
    # 信 signal
    'mist.signal.title %@ %@': ('About %2$@ to the %1$@', '%1$@方向，约 %2$@'),
    'mist.signal.sub': ("Something's stirring over there. It isn't on the map. Follow the arrow.", '那边有点动静。地图上不会标。跟着箭头走。'),
    'mist.dir.0': ('east', '东'),
    'mist.dir.1': ('southeast', '东南'),
    'mist.dir.2': ('south', '南'),
    'mist.dir.3': ('southwest', '西南'),
    'mist.dir.4': ('west', '西'),
    'mist.dir.5': ('northwest', '西北'),
    'mist.dir.6': ('north', '北'),
    'mist.dir.7': ('northeast', '东北'),
    'mist.meters %lld': ('%lld m', '%lld 米'),
    'mist.km %@': ('%@ km', '%@ 公里'),
    # finds
    'mist.kind.cat': ('Shop cat', '店猫'),
    'mist.kind.doorplate': ('Door plate', '门牌'),
    'mist.kind.leaf': ('Plane-tree leaf', '梧桐叶'),
    'mist.kind.manhole': ('Manhole cover', '井盖'),
    'mist.kind.mailbox': ('Postbox', '邮筒'),
    'mist.kind.window': ('Old window', '老窗'),
    'mist.kind.bike': ('Bicycle', '单车'),
    'mist.find.objectName %@ %@': ('%2$@ on %1$@', '%1$@的%2$@'),
    'mist.find.doorplate %@ %lld': ('No. %2$lld, %1$@', '%1$@ %2$lld 号'),
    'mist.find.letterName %@': ('An old story from %@', '%@的旧事'),
    'mist.find.thisCorner': ('this corner', '这个街角'),
    'mist.line.cat.1': ('Lying on the counter. It looked at you, then went back to sleep.', '趴在收银台上，看了你一眼，又睡了。'),
    'mist.line.cat.2': ("It knows the regulars. You're not one yet.", '它认得常来的人。你还不算。'),
    'mist.line.doorplate.1': ('White on blue, with a chip of paint missing at the corner.', '蓝底白字，边角的漆掉了一块。'),
    'mist.line.doorplate.2': ('This number has lived on this street for decades.', '这个号码在这条街上住了几十年。'),
    'mist.line.leaf.1': ('The size of a palm, the stem still green.', '巴掌大，叶柄还是绿的。'),
    'mist.line.leaf.2': ('The trees on this street were planted in the 1920s.', '这条街的树是一九二几年种下的。'),
    'mist.line.manhole.1': ('The pattern is worn shiny by shoes.', '花纹被鞋底磨得发亮。'),
    'mist.line.manhole.2': ('The characters on it are traditional.', '上面的字是繁体的。'),
    'mist.line.mailbox.1': ('The slot is still open. Collection at four.', '投信口还开着，下午四点取信。'),
    'mist.line.mailbox.2': ('Nobody has posted anything in a long time.', '很久没人往里投东西了。'),
    'mist.line.window.1': ('Wooden frame, iron latch, a pot of spring onions on the sill.', '木框，铁插销，窗台上一盆葱。'),
    'mist.line.window.2': ('This window lights up in the evening.', '傍晚这扇窗会亮灯。'),
    'mist.line.bike.1': ('Leaning on the wall. The bell is broken.', '靠在墙上，车铃是坏的。'),
    'mist.line.bike.2': ("There's a bag of oranges left in the basket.", '车筐里有一袋没拿走的橘子。'),
    'mist.line.sign': ('End to end. You know this street now.', '从头走到尾了。这条路现在是你认得的路。'),
    'mist.line.letter': ('In the 1940s there was a photo studio here. The people in its window have all left this street since.', '一九四几年，这里有家照相馆。橱窗里的人，后来都不在这条街上了。'),
    'mist.line.stamp': ('The stamp from your check-in.', '打卡盖的邮票。'),
    # pocket reveal
    'mist.reveal.label.stamp': ('Stamp', '邮票'),
    'mist.reveal.label.letter': ('Letter from the fog', '雾里的信'),
    'mist.reveal.label.sign': ('Street sign', '路牌'),
    'mist.reveal.flip': ('Tap to turn over', '轻点翻面'),
    'mist.reveal.next': ('Next', '下一样'),
    'mist.reveal.done': ('Keep them all', '都收好'),
    'mist.reveal.kept %@': ('%@ · in your atlas', '%@ · 收进图鉴'),
    # atlas
    'mist.atlas.title': ('Atlas', '图鉴'),
    'mist.atlas.streets': ('streets done', '条街走完'),
    'mist.atlas.loops': ('blocks looped', '块圈住'),
    'mist.atlas.finds': ('finds', '样东西'),
    'mist.atlas.signs %lld %lld': ('Street signs %1$lld/%2$lld', '路牌 %1$lld/%2$lld 条街'),
    'mist.atlas.signs.empty': ('Walk a street end to end and its sign is yours.', '把一条街从头走到尾，路牌就归你。'),
    'mist.atlas.stamps': ('Stamps · riddles, districts and check-ins', '邮票 · 谜、片区和打卡'),
    'mist.atlas.stamps.empty': ('Solve a riddle or light a district to get a stamp.', '解开一个谜，或者点亮一个片区，就有邮票。'),
    'mist.atlas.stamp.riddle %@': ('Riddle %@', '第%@个谜'),
    'mist.atlas.notFound': ('Not found yet', '还没找到'),
    # rules
    'mist.rules.title': ('How to play', '玩法'),
    'mist.rules.lede': ("The fog clears only along the path you've walked, in a narrow band. Cleared fog never comes back.", '雾只沿着你走过的路散开，窄窄一条。散开的雾不会再回来。'),
    'mist.rules.street.title': ('Finish a street', '走完一条街'),
    'mist.rules.street.body': ("Walk 90% of a street and it's done; its sign is yours.", '一条街走过九成，就算走完，路牌归你。'),
    'mist.rules.loop.title': ('Walk a loop', '绕一个圈'),
    'mist.rules.loop.body': ('Come back onto your path; the fog you loop clears at once and everything inside shows.', '绕回你走过的路上，圈住的雾一下子全散，里面的东西都露出来。'),
    'mist.rules.pick.title': ('Pick things up', '捡东西'),
    'mist.rules.pick.body': ('Walk past to pick up; no tapping. Quick pickups chain.', '从旁边走过就捡到了，不用点。连着捡有连击。'),
    'mist.rules.riddle.title': ('Riddles', '解谜'),
    'mist.rules.riddle.body': ("Work the letter's riddles out yourself. The answers are all on the map.", '信上的谜要自己想。答案都在地图上。'),
    'mist.rules.foot %lld': ("Walk %lld%% of a district's streets and it's lit. The rest is up to you.", '一个片区的街走过 %lld%% 就算点亮。剩下的，愿意走再走。'),
    # settlement
    'mist.settle.title': ('This walk', '这段足迹'),
    'mist.settle.streets': ('Streets done', '走完的街'),
    'mist.settle.solved %lld': ('Solved %lld riddles', '解开了 %lld 个谜'),
    'mist.settle.unsolved': ("The letter's riddles are still open. Keep them for tomorrow.", '信上的谜还没解开，留到明天'),
    'mist.settle.noFinds': ('Nothing picked up this time. Clearing fog still counts.', '这次没捡到东西。雾散了也算数。'),
    'mist.settle.home': ('Back to passport', '回到护照'),
    'mist.story.route %@ %@': ('From %1$@ to %2$@. ', '从%1$@走到%2$@。'),
    'mist.story.fromFallback': ('your door', '家门口'),
    'mist.story.toFallback': ('around here', '这一带'),
    'mist.story.streets %@': ('walked %@ end to end', '把%@从头走到了尾'),
    'mist.story.loops %lld': ('looped %lld times', '绕了 %lld 个圈'),
    'mist.story.cats %lld': ("met %lld cats; none of them cared", '碰到 %lld 只猫，都没理你'),
    'mist.story.comma': (', ', '，'),
    'mist.story.stop': ('. ', '。'),
    'mist.story.nothing': ('No street finished, no loop closed. ', '没走完哪条街，也没绕成圈。'),
    'mist.story.empty': ("Pocket's empty, but a strip of fog cleared. That counts. ", '口袋是空的，但雾散了一条。也算数。'),
    'mist.story.end': ("You'll know these streets from now on.", '这些路，你以后会认得。'),
    'mist.list.separator': (', ', '、'),
}

# English singular forms: these keys become Xcode plural variations in English (Chinese has no plural).
EN_ONE = {
    'mist.story.loops %lld': 'looped %lld time',
    'mist.story.cats %lld': "met %lld cat; it didn't care",
    'mist.street.riddlesLeft %lld': '%lld riddle left',
    'mist.stat.pocket.a11y %lld': 'Pocket, %lld find',
    'mist.loop.found %lld': '%lld find showed up inside',
    'mist.settle.solved %lld': 'Solved %lld riddle',
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    text = path.read_text(encoding='utf-8')
    tail = '\n  },\n  "version"'
    if not any(key in strings for key in S) and text.count(tail) == 1:
        # cloud-1209 rebase: splice the new keys in before the end of "strings" so the rest of the shared catalog
        # keeps its bytes (smaller diffs against the other open PRs). Same entries as the full rewrite below.
        blocks = []
        for key, (en, zh) in S.items():
            english = unit(en)
            if key in EN_ONE:
                english = {'variations': {'plural': {'one': unit(EN_ONE[key]), 'other': unit(en)}}}
            entry = {'extractionState': 'manual', 'localizations': {'en': english, 'zh-Hans': unit(zh)}}
            body = json.dumps(entry, ensure_ascii=False, indent=2).replace('\n', '\n    ')
            blocks.append('    ' + json.dumps(key, ensure_ascii=False) + ': ' + body)
        text = text.replace(tail, ',\n' + ',\n'.join(blocks) + tail)
        json.loads(text)
        path.write_text(text, encoding='utf-8')
        print(f'{len(S)} mist v2 strings written')
        return
    changed = False
    for key, (en, zh) in S.items():
        english = unit(en)
        if key in EN_ONE:
            english = {'variations': {'plural': {'one': unit(EN_ONE[key]), 'other': unit(en)}}}
        loc = strings.get(key, {}).get('localizations', {})
        if loc.get('en') == english and loc.get('zh-Hans') == unit(zh):
            continue
        changed = True
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = english
            strings[key]['localizations']['zh-Hans'] = unit(zh)
        else:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': english, 'zh-Hans': unit(zh)}}
    if not changed:
        print(f'{len(S)} mist v2 strings already up to date')
        return
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} mist v2 strings written')


if __name__ == '__main__':
    main()
