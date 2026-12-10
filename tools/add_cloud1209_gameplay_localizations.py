#!/usr/bin/env python3
"""cloud-1209 gameplay-merge strings (branch cloud/1209-gameplay).

Three groups:
  * XFER  - the keys PR #151 (`xfer/app`) added or changed: prototype palette names, the 圣诞 look name and the
            圣诞寻树 client. Re-applied here instead of a hand merge of the catalog conflict.
  * MERGE - the keys that replace #151's hard-coded Chinese literals (route summary, durations, brush gate, prize,
            souvenir a11y, item art / rest-place lookup tokens).
  * PIECES - the opening and reading pieces kept from PR #235 (`cloud/1209-gameplay-pieces`) and their fixtures.

Idempotent. Edits Resources/Localizable.xcstrings as text in the catalog's own Xcode layout (`"key" : {`): a missing
key is added before the end of the `strings` object, a key whose values differ has just its own block rewritten, so
the rest of the file stays byte for byte. The result is checked with json.load.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans) or (en plural dict {'one': …, 'other': …}, zh-Hans)
XFER = {
    'fixr8.look.style.cyber': ('City', '夜城'),
    'mpd.look.style.cyber': ('City', '夜城'),
    'mpd.look.palette.xmas': ('Christmas', '圣诞'),
    'mpd.look.palette.paper.default': ('Black gold paper', '乌金笺'),
    'mpd.look.palette.paper.blue': ('Kraft paper', '牛皮纸'),
    'mpd.look.palette.paper.red': ('Ruled letter paper', '红格信笺'),
    'mpd.look.palette.paper.yellow': ('Old paper', '旧纸'),
    'mpd.look.palette.paper.white': ('Rice paper', '宣纸'),
    'mpd.look.palette.paper.xmas': ('Black gold paper', '乌金笺'),
    'mpd.look.palette.survival.default': ('Thunderstorm', '雷暴'),
    'mpd.look.palette.survival.blue': ('Snow', '雪'),
    'mpd.look.palette.survival.red': ('Sandstorm', '沙尘暴'),
    'mpd.look.palette.survival.yellow': ('Clear', '晴'),
    'mpd.look.palette.survival.white': ('Fog', '雾'),
    'mpd.look.palette.survival.xmas': ('Thunderstorm', '雷暴'),
    'mpd.look.palette.cyber.default': ('Night', '夜晚'),
    'mpd.look.palette.cyber.blue': ('Overcast', '阴天'),
    'mpd.look.palette.cyber.red': ('Dawn', '黎明'),
    'mpd.look.palette.cyber.yellow': ('Dusk', '黄昏'),
    'mpd.look.palette.cyber.white': ('Daytime', '白天'),
    'mpd.look.palette.cyber.xmas': ('Night', '夜晚'),
    'playkit.photo.skipShot': ('Skip photo', '跳过拍照'),
    'xmasHunt.title': ('Christmas tree hunt', '圣诞寻树'),
    'xmasHunt.entry.meta %lld %lld': ('%1$lld cities · %2$lld Christmas trees · a Dickens Christmas story', '%1$lld 座城 · %2$lld 棵圣诞树 · 一个狄更斯的圣诞故事'),
    'xmasHunt.resume.again': ('See it again', '再看一遍'),
    'xmasHunt.resume.continue': ('Continue', '继续'),
    'xmasHunt.unavailable': ('The tree hunt is not available right now', '圣诞寻树暂时打不开'),
    'xmasHunt.city.counts %lld %lld': ('%1$lld routes · %2$lld trees', '%1$lld 条路线 · %2$lld 棵树'),
    'xmasHunt.city.footer': ('Pick a city, then a route on its map. Each route is its own ticket.', '先选城市，再在地图上选一条路线。每条路线单独购买。'),
    'xmasHunt.city.title %@': ('%@ · Christmas tree hunt', '%@ · 圣诞寻树'),
    'xmasHunt.city.hint': ('Tap a route on the map, or one below', '点地图上的路线，或下面的一条'),
    'xmasHunt.route.a11y %@ %@': ('Route %1$@: %2$@', '路线 %1$@：%2$@'),
    'xmasHunt.route.from %@': ('Starts at %@', '从 %@ 出发'),
    'xmasHunt.tree.paid %@': ('Ticket needed %@', '需购票 %@'),
    'xmasHunt.route.back': ('Back', '返回'),
    'xmasHunt.route.choose': ('Choose this route', '选择这条路线'),
    'xmasHunt.route.notOnSale': ('This route is not on sale yet.', '这条路线还没上架。'),
    'xmasHunt.rest.at %@ %lld': ('Sit down at %1$@ first: the next stretch is about %2$lld m', '先在 %1$@ 坐一下：下一段约 %2$lld 米'),
    'xmasHunt.rest.generic %lld': ('A long stretch next (about %lld m): rest first if anyone is tired', '下一段较长（约 %lld 米），累了先歇一下再走'),
    'xmasHunt.cards.mine': ('My Christmas cards', '我的圣诞卡'),
    'xmasHunt.cards.count %lld': ('%lld cards', '%lld 张'),
    'xmasHunt.cards.empty': ('No Christmas cards yet', '还没有圣诞卡'),
    'xmasHunt.cards.code %@': ('Claim code %@', '领取码 %@'),
    'xmasHunt.finale.greeting': ('Merry Christmas', '圣诞快乐'),
    'xmasHunt.finale.walked %lld %lld': ('Tonight you walked past %1$lld trees and took %2$lld photos', '这一晚，你们走过 %1$lld 棵树，拍下 %2$lld 张'),
    'xmasHunt.finale.wish': ('May every one of us be safe and happy', '愿我们每一个人，都平安喜乐'),
    'xmasHunt.finale.makeCard': ('Make the Christmas card', '拼成圣诞卡'),
    'xmasHunt.card.prizeKicker': ('This card can be exchanged for', '这张卡可以领取'),
    'xmasHunt.card.prizeWhere %@ %@': ('%1$@ · before %2$@ · claim code', '%1$@ · %2$@前 · 领取码'),
    'xmasHunt.card.save': ('Save to Photos', '保存到相册'),
    'xmasHunt.card.saved': ('Saved', '已保存'),
    'xmasHunt.card.saveFailed': ('Could not save, try again', '没存上，再试一次'),
    'xmasHunt.card.share': ('Send to a friend', '发给朋友'),
    'xmasHunt.card.shareTitle': ('My Christmas card', '我的圣诞卡'),
    'xmasHunt.card.keep': ('Keep it', '收好了'),
    'xmasHunt.done.title': ("Tonight's Christmas trees are all kept", '今晚的圣诞树都收好了'),
    'xmasHunt.done.kept': ('The card and its claim code are saved on this phone.', '圣诞卡和领取码都存在本机。'),
    'xmasHunt.done.ending %@': ('This story has two endings. You saw “%@”; next time you can follow the other ghost.', '这个故事有两个结局 · 你看到了「%@」，下次可以跟另一个幽灵走。'),
    'xmasHunt.done.another': ('Walk another route', '再走一条'),
    'xmasHunt.done.home': ('Back to home', '回到首页'),
}

MERGE = {
    'finish.recap.title': ('Your run', '本局回顾'),
    'souvenir.card.kicker': ('Chein souvenir', '城瘾纪念卡'),
    'souvenir.card.back': ('Card back', '卡片背面'),
    'souvenir.card.flipHint': ('Tap to flip the card', '轻点翻面'),
    # 纸本 brush gate: 「第三章」 (zh numeral from CYChineseNumeral) / "Chapter 3".
    'chapterGate.brush.title %@': ('Chapter %@', '第%@章'),
    # 圣诞寻树 route row: distance · time · trees · paid stops.
    'xmasHunt.route.summary %@ %@ %@': ('%1$@ walk · about %2$@ · %3$@', '走路 %1$@ · 约 %2$@ · %3$@'),
    'xmasHunt.route.km %@': ('%@ km', '%@ 公里'),
    'xmasHunt.route.trees %lld': ({'one': '%lld tree', 'other': '%lld trees'}, '%lld 棵树'),
    'xmasHunt.route.paid %lld': ({'one': '%lld paid stop', 'other': '%lld paid stops'}, '含 %lld 处收费'),
    'xmasHunt.duration.minutes %lld': ('%lld min', '%lld 分钟'),
    'xmasHunt.duration.hours %@': ('%@ hr', '%@ 小时'),
    # The prize on the Christmas card (prototype XM_PRIZE).
    'xmasHunt.prize.title': ('Christmas postcard set', '圣诞限定明信片一套'),
    'xmasHunt.prize.place': ('Partner stores', '活动合作门店'),
    # Lookup tokens (never shown): landmark words that mark a rest place, item words that pick the item art.
    'xmasHunt.restWord.mall': ('Mall', '商场'),
    'xmasHunt.restWord.square': ('Plaza', '广场'),
    'xmasHunt.restWord.centre': ('Center', '中心'),
    'xmasHunt.restWord.complex': ('Shopping complex', '城'),
    'xmasHunt.restWord.hub': ('Hub', '汇'),
    'playkit.itemArt.cake': ('Cake', '糕'),
    'playkit.itemArt.tea': ('Tea', '茶'),
    'playkit.itemArt.charm': ('Charm', '护身符'),
    'playkit.itemArt.plaster': ('Bandage', '创可贴'),
    'playkit.itemArt.ticket': ('Ticket', '车票'),
    # 边走边听 walk mode (PlayWalkModeView, from #151's uncommitted-work commit, which had no strings for it).
    'play.walk.title': ('Walk & listen', '边走边听'),
    'play.walk.progress %lld %lld': ('%1$lld of %2$lld stops', '%1$lld / %2$lld 站'),
    'play.walk.noStop': ('No next stop', '没有下一站了'),
    'play.walk.close': ('Close', '关闭'),
    'play.walk.arrived': ("You're here", '到了'),
    'play.walk.minutes %lld': ('About %lld min', '约 %lld 分钟'),
}

PIECES = {
    # Opening (boot line → cloud descent → chapter cube)
    'gameplay.opening.skip': ('Skip', '跳过'),
    'gameplay.opening.route.start': ('Start', '起点'),
    'gameplay.opening.route.finish': ('Finish', '终点'),
    'gameplay.opening.route.a11y %lld': ({'one': 'Route map, %lld stop', 'other': 'Route map, %lld stops'}, '路线图，%lld 站'),
    'gameplay.cube.kicker %lld': ('Chapter %lld', '第 %lld 章'),
    'gameplay.cube.a11y %lld %@': ('Chapter %1$lld, %2$@', '第 %1$lld 章，%2$@'),
    # Design fixtures (DEBUG only; translated so the English screenshots read English)
    'gameplay.fixture.replay': ('Play again', '再放一次'),
    'gameplay.fixture.chapterTitle': ('The Lamplighter', '点灯人'),
    'gameplay.fixture.para1': (
        'At dusk the lamplighter walks the old street one lamp at a time. You follow the warm light he leaves '
        'behind, and the first stop waits where the lane bends towards the river.',
        '黄昏时分，点灯人沿着老街一盏一盏地点灯。你跟着他身后留下的暖光往前走，第一站就在小巷拐向江边的地方等你。'),
    'gameplay.fixture.para2': (
        'A brass plate on the wall carries a date nobody remembers. Read it closely: the number is the key to '
        'the next door.',
        '墙上一块铜牌刻着一个没人记得的日子。看仔细些：这个数字就是打开下一扇门的钥匙。'),
    'gameplay.fixture.para3': (
        'When the last lamp is lit, the street looks the way it did a hundred years ago — just for a moment, '
        'just for you.',
        '最后一盏灯亮起时，整条街像一百年前一样——只有一瞬间，只给你看。'),
}


IND = '  '


def q(text):
    return json.dumps(text, ensure_ascii=False)


def unit(value, depth):
    pad = IND * depth
    return (f'{{\n{pad}{IND}"stringUnit" : {{\n{pad}{IND}{IND}"state" : "translated",\n'
            f'{pad}{IND}{IND}"value" : {q(value)}\n{pad}{IND}}}\n{pad}}}')


def plural(forms, depth):
    pad = IND * depth
    rows = ',\n'.join(f'{pad}{IND}{IND}{IND}{q(k)} : {unit(v, depth + 3)}' for k, v in forms.items())
    return (f'{{\n{pad}{IND}"variations" : {{\n{pad}{IND}{IND}"plural" : {{\n{rows}\n'
            f'{pad}{IND}{IND}}}\n{pad}{IND}}}\n{pad}}}')


def entry(key, en, zh):
    en_text = plural(en, 4) if isinstance(en, dict) else unit(en, 4)
    return (f'{IND * 2}{q(key)} : {{\n{IND * 3}"extractionState" : "manual",\n{IND * 3}"localizations" : {{\n'
            f'{IND * 4}"en" : {en_text},\n{IND * 4}"zh-Hans" : {unit(zh, 4)}\n{IND * 3}}}\n{IND * 2}}}')


def localized(en, zh):
    def one(value):
        if isinstance(value, dict):
            return {'variations': {'plural': {k: {'stringUnit': {'state': 'translated', 'value': v}}
                                              for k, v in value.items()}}}
        return {'stringUnit': {'state': 'translated', 'value': value}}
    return {'en': one(en), 'zh-Hans': one(zh)}


def block_span(text, key):
    """Start and end offsets of `"key" : {…}` (either spacing around the colon) inside the strings object."""
    decoder = json.JSONDecoder()
    for marker in (f'\n{IND * 2}{q(key)} : {{', f'\n{IND * 2}{q(key)}: {{'):
        at = text.find(marker)
        if at != -1:
            start = at + 1
            brace = at + len(marker) - 1
            _, end = decoder.raw_decode(text, brace)
            return start, end
    raise KeyError(key)


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    table = {**XFER, **MERGE, **PIECES}
    assert len(table) == len(XFER) + len(MERGE) + len(PIECES), 'duplicate key across groups'
    changed = 0
    for key, (en, zh) in table.items():
        if key in existing and existing[key].get('localizations') != localized(en, zh):
            start, end = block_span(text, key)
            text = text[:start] + entry(key, en, zh) + text[end:]
            changed += 1
    missing = [(k, v) for k, v in table.items() if k not in existing]
    if missing:
        tail = '\n  },\n  "version" : "1.0"\n}'
        assert text.rstrip('\n').endswith(tail), 'unexpected catalog tail'
        cut = text.rstrip('\n').rfind(tail)
        block = ',\n'.join(entry(k, en, zh) for k, (en, zh) in missing)
        text = text[:cut] + ',\n' + block + text[cut:]
    if missing or changed:
        path.write_text(text, encoding='utf-8')
    catalog = json.loads(path.read_text(encoding='utf-8'))
    for key, (en, zh) in table.items():
        assert catalog['strings'][key]['localizations'] == localized(en, zh), key
    print(f'{len(missing)} added, {changed} updated ({len(table)} gameplay-merge strings)')


if __name__ == '__main__':
    main()
