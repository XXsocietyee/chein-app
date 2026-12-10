#!/usr/bin/env python3
"""cloud-1205 monopoly-island: zh-Hans + en strings of City Monopoly's Dynamic Island / Live Activity.

Widget copy goes to LiveActivityWidget/Localizable.xcstrings; the island intent's title (read by the system from both the
app and the extension) goes to both catalogs, like `liveActivity.intent.*`. Copy follows the owner-approved prototype v26
(`design/prototypes/city-monopoly/src/mono17.js`). Idempotent.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

WIDGET = {
    'cityIsland.minutes %lld': ('%lld min', '%lld 分钟'),
    'cityIsland.arrived': ('Here', '到了'),
    'cityIsland.flap.unit': ('MIN', '分钟'),
    'cityIsland.eyebrow %@': ('Navigation · %@', '导航 · %@'),
    'cityIsland.eyebrow.plain': ('Navigation', '导航'),
    'cityIsland.title.go %@': ('To %@', '去 %@'),
    'cityIsland.title.arrived %@': ('Arrived · %@', '到了 · %@'),
    'cityIsland.sub.door': ('Right at the door', '就在门口'),
    'cityIsland.sub.walking %@': ('%@ · Walking', '%@ · 正在走'),
    'cityIsland.sub.idle %@': ('%@ · Tap the walk button to start', '%@ · 点右下角开始走'),
    'cityIsland.owner.other %@': ("%@'s shop", '%@的店'),
    'cityIsland.owner.mine': ('Your shop', '你的店'),
    'cityIsland.owner.house': ('Unowned', '无人持有'),
    'cityIsland.owner.house.mark': ('—', '空'),
    'cityIsland.foot.pay %lld': ('Pay %lld coins to check in', '到了打卡付 %lld 城币'),
    'cityIsland.foot.chance': ('Draw a chance card when you arrive', '到了能抽一张机会卡'),
    'cityIsland.foot.claim': ('Claim it when you arrive', '到了可以圈下'),
    'cityIsland.foot.mine': ('Drop by and keep it', '回去看看，顺便保住它'),
    'cityIsland.action.end': ('End navigation', '结束导航'),
    'cityIsland.action.walk': ('Start walking', '开始走'),
    'cityIsland.guide.step %@': ('Guide %@', '引导 %@'),
    'cityIsland.tip': ('Tip', '提示'),
    'cityIsland.alert.new': ('New', '新消息'),
    'cityIsland.guide.takeMe': ('Take me there', '带我过去'),
    'cityIsland.guide.gotIt': ('Got it', '知道了'),
    'cityIsland.guide.skip': ('Skip', '跳过'),
    'cityIsland.close': ('Close', '关闭'),
    'cityIsland.map': ('Route map', '路线小地图'),
    'cityIsland.a11y.nav %@': ('Navigating to %@. Open to see the route', '导航去%@，点开看路线'),
    'cityIsland.type.restaurant': ('Restaurant', '餐厅'),
    'cityIsland.type.cafe': ('Café', '咖啡'),
    'cityIsland.type.bakery': ('Bakery', '烘焙'),
    'cityIsland.type.bar': ('Bar', '酒吧'),
    'cityIsland.type.bookstore': ('Bookstore', '书店'),
    'cityIsland.type.shop': ('Shop', '小店'),
    'cityIsland.type.landmark': ('Landmark', '地标'),
    'cityIsland.type.park': ('Park', '公园'),
    'cityIsland.type.lane': ('Lane', '里弄'),
    'cityIsland.type.chance': ('Chance square', '机会格'),
}

INTENT = {
    'cityIsland.intent.action': ('City Monopoly island button', '城市大富翁灵动岛按钮'),
    'cityIsland.intent.action.description': ('Ends navigation, starts walking or closes a step from the island.',
                                             '在灵动岛上结束导航、开始走或关掉引导。'),
    'cityIsland.intent.kind': ('Action', '动作'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def write(path, strings):
    catalog = json.loads(path.read_text(encoding='utf-8'))
    table = catalog['strings']
    for key, (en, zh) in strings.items():
        table[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    return len(strings)


def main():
    n = write(ROOT / 'LiveActivityWidget/Localizable.xcstrings', {**WIDGET, **INTENT})
    m = write(ROOT / 'Resources/Localizable.xcstrings', INTENT)
    print(f'{n} widget and {m} app monopoly-island strings written')


if __name__ == '__main__':
    main()
