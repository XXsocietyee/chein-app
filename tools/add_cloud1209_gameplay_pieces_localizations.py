#!/usr/bin/env python3
"""cloud-1209 gameplay-pieces strings: the opening (skip, route map, chapter cube), the prototype palette names,
the 圣诞 look and its finale card, and the design-fixture sample copy.

Idempotent. Adds missing keys to Resources/Localizable.xcstrings as text, in the catalog's own Xcode layout
(`"key" : {`), right before the end of the `strings` object, so the rest of the file is left byte for byte as it is.
An existing key is left alone. The result is checked with json.load.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans) or (en plural dict {'one':…, 'other':…}, zh-Hans)
S = {
    # Opening
    'gameplay.opening.skip': ('Skip', '跳过'),
    'gameplay.opening.route.start': ('Start', '起点'),
    'gameplay.opening.route.finish': ('Finish', '终点'),
    'gameplay.opening.route.a11y %lld': ({'one': 'Route map, %lld stop', 'other': 'Route map, %lld stops'}, '路线图，%lld 站'),
    'gameplay.cube.kicker %lld': ('Chapter %lld', '第 %lld 章'),
    'gameplay.cube.a11y %lld %@': ('Chapter %1$lld, %2$@', '第 %1$lld 章，%2$@'),
    # Prototype palette names (palettes.js PAL_LABELS)
    'gameplay.look.palette.paper.white': ('Rice paper', '宣纸'),
    'gameplay.look.palette.paper.red': ('Red-ruled letter paper', '红格信笺'),
    'gameplay.look.palette.paper.yellow': ('Old paper', '旧纸'),
    'gameplay.look.palette.paper.blue': ('Kraft paper', '牛皮纸'),
    'gameplay.look.palette.paper.default': ('Black-gold paper', '乌金笺'),
    'gameplay.look.palette.survival.yellow': ('Clear sky', '晴'),
    'gameplay.look.palette.survival.blue': ('Snow', '雪'),
    'gameplay.look.palette.survival.default': ('Thunderstorm', '雷暴'),
    'gameplay.look.palette.survival.red': ('Sandstorm', '沙尘暴'),
    'gameplay.look.palette.survival.white': ('Fog', '雾'),
    'gameplay.look.palette.cyber.white': ('Daytime', '白天'),
    'gameplay.look.palette.cyber.blue': ('Overcast', '阴天'),
    'gameplay.look.palette.cyber.red': ('Dawn', '黎明'),
    'gameplay.look.palette.cyber.yellow': ('Dusk', '黄昏'),
    'gameplay.look.palette.cyber.default': ('Night', '夜晚'),
    'gameplay.look.xmas': ('Christmas', '圣诞'),
    # 圣诞 finale card
    'gameplay.xmas.merry': ('Merry Christmas', '圣诞快乐'),
    'gameplay.xmas.card.a11y': ('Christmas card', '圣诞卡'),
    'gameplay.xmas.storyArt': ('Story art', '故事插画'),
    'gameplay.xmas.prize.kicker': ('This card gets you', '这张卡可以领取'),
    'gameplay.xmas.prize.where %@ %@ %@': ('%1$@ · by %2$@ · claim code %3$@', '%1$@ · %2$@前 · 领取码 %3$@'),
    'gameplay.xmas.save': ('Save to Photos', '保存到相册'),
    'gameplay.xmas.share': ('Send to a friend', '发给朋友'),
    'gameplay.xmas.keep': ('Got it', '收好了'),
    # Design fixtures (DEBUG only; translated so the English screenshots read English)
    'gameplay.fixture.replay': ('Play again', '再放一次'),
    'gameplay.fixture.sample': ('The city wakes up under your feet.', '城市在你脚下醒来。'),
    'gameplay.fixture.option': ('Take the river path', '沿江走'),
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
    'gameplay.fixture.xmas.city': ('Shanghai', '上海'),
    'gameplay.fixture.xmas.route': ('North Bund to Waitanyuan', '北外滩到外滩源'),
    'gameplay.fixture.xmas.tree1': ('German Christmas market tree', '德国圣诞市集巨树'),
    'gameplay.fixture.xmas.tree2': ('Peninsula lobby tree', '半岛酒店大堂树'),
    'gameplay.fixture.xmas.tree3': ('A tree along the way', '沿途的圣诞树'),
    'gameplay.fixture.xmas.tree4': ('Bvlgari rooftop tree', '宝格丽节日树'),
    'gameplay.fixture.xmas.tree5': ('The last tree', '最后一棵树'),
    'gameplay.fixture.xmas.badge1': ('The lighthouse tree', '灯塔里的圣诞树'),
    'gameplay.fixture.xmas.badge2': ("Fezziwig's tree", '费昔威的圣诞树'),
    'gameplay.fixture.xmas.badge3': ('The last tree', '最后一棵树'),
    'gameplay.fixture.xmas.prize': ('Christmas postcard set', '圣诞限定明信片一套'),
    'gameplay.fixture.xmas.place': ('Partner stores', '活动合作门店'),
    'gameplay.fixture.xmas.until': ('Dec 31', '12 月 31 日'),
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


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    missing = [(k, v) for k, v in S.items() if k not in existing]
    if missing:
        tail = '\n  },\n  "version" : "1.0"\n}'
        assert text.rstrip('\n').endswith(tail.rstrip('\n')), 'unexpected catalog tail'
        cut = text.rstrip('\n').rfind(tail)
        block = ',\n'.join(entry(k, en, zh) for k, (en, zh) in missing)
        text = text[:cut] + ',\n' + block + text[cut:]
        path.write_text(text, encoding='utf-8')
    catalog = json.loads(path.read_text(encoding='utf-8'))
    for key, (en, zh) in S.items():
        loc = catalog['strings'][key]['localizations']
        assert loc['zh-Hans']['stringUnit']['value'] == zh, key
        assert 'en' in loc, key
    print(f'{len(missing)} gameplay-pieces strings written ({len(S)} total)')


if __name__ == '__main__':
    main()
