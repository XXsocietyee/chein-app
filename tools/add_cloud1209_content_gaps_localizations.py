#!/usr/bin/env python3
"""cloud-1209 content-gaps strings: chapter runtime rows (章节奖励 / 章末配给 / 章末消耗 / 互斥选项 / 背包 / 途中彩蛋),
the shared-template choice (仅为本站另存副本 / 修改原模板), 参与商家 cards, the topic category page, and the
hard-coded strings this lane moved into the catalog.

Idempotent. Writes Resources/Localizable.xcstrings (the catalog that ships), like
tools/add_cloud1205_sheet_card_localizations.py, but appends in Xcode's style so no other catalog line moves. A value may be a (one, other) pair for an English plural.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans); en may be a (one, other) tuple for a plural on the first %lld.
S = {
    # 章节奖励
    'contentGaps.reward.title': ('Chapter reward', '章节奖励'),
    'contentGaps.reward.placeholder': ('Optional', '选填'),
    'contentGaps.reward.footer': ('One line on the card players see when this chapter ends. Leave empty for none.',
                                  '玩家在本章结束卡上看到的一行奖励，留空则不显示。'),
    'contentGaps.chapterRules.title': ('Chapter rules', '章节规则'),
    'contentGaps.common.notSet': ('Not set', '未设置'),
    'contentGaps.common.configure': ('Set up', '配置'),
    'contentGaps.common.count %lld': (('%lld item', '%lld items'), '%lld 项'),
    'contentGaps.common.remove': ('Remove', '移除'),
    'contentGaps.item.unnamed': ('Unnamed item', '未命名物品'),
    # 章末配给
    'contentGaps.ration.title': ('End-of-chapter ration', '章末配给'),
    'contentGaps.ration.on': ('On', '已开启'),
    'contentGaps.ration.off': ('No item used', '不消耗物品'),
    'contentGaps.ration.footer': ('When this chapter ends, each team or player uses the item once. Without it, the value below drops instead.',
                                  '本章结束时每队或每人消耗一次物品；没有物品时改为扣下面的数值。'),
    'contentGaps.ration.item': ('Item used', '消耗物品'),
    'contentGaps.ration.quantity': ('Amount each time', '每次数量'),
    'contentGaps.ration.fallbackStat': ('If out of the item, lower', '物品不够时减少'),
    'contentGaps.ration.fallbackAmount': ('Lower by', '减少数量'),
    'contentGaps.ration.reason.mode': ('Choose how the topic is played first', '请先选择进行方式'),
    'contentGaps.ration.reason.saveNodes': ("Save this chapter's stops first", '请先保存本章节点'),
    'contentGaps.ration.reason.noPlay': ("This chapter's stops have no gameplay yet", '本章节点还没有绑定玩法'),
    'contentGaps.ration.reason.noItems': ('Add an item to the topic first', '请先在主题里添加物品'),
    'contentGaps.ration.issue.item': ('Pick the item to use', '请选择章末配给的物品'),
    'contentGaps.ration.issue.quantity': ('Ration amount must be a whole number from 1 to 999', '配给数量须为 1 到 999 的整数'),
    'contentGaps.ration.issue.fallback': ('The amount to lower must be a whole number from 0 to 999', '物品不足时减少的数值须为 0 到 999 的整数'),
    # 章末消耗
    'contentGaps.cost.title': ('End-of-chapter cost', '章末消耗'),
    'contentGaps.cost.add': ('Add a cost', '添加章末消耗'),
    'contentGaps.cost.footer': ('Taken from each team or player when this chapter ends.', '本章结束时从每队或每人扣除。'),
    'contentGaps.cost.issue.amount': ('A cost must be a whole number from 0 to 999', '消耗须为 0 到 999 的整数'),
    # 互斥选项
    'contentGaps.exclusive.title': ('Either-or stops', '互斥选项'),
    'contentGaps.exclusive.groups %lld': (('%lld group', '%lld groups'), '%lld 组'),
    'contentGaps.exclusive.group %lld': ('Group %lld', '第 %lld 组'),
    'contentGaps.exclusive.add': ('Add a group', '添加互斥组'),
    'contentGaps.exclusive.unnamedNode %lld': ('Stop %lld', '节点 %lld'),
    'contentGaps.exclusive.footer': ('Players do one stop from each group; the chapter then counts the group once.',
                                     '每组只需完成其中一站，完成要求按组计一次。'),
    'contentGaps.exclusive.issue.size': ('Each group needs at least 2 saved stops', '互斥选项每组至少选择 2 个节点'),
    'contentGaps.exclusive.issue.overlap': ('A stop can be in only one group or extra slot', '节点不能同时属于多个互斥组或额外节点'),
    'contentGaps.exclusive.issue.unsaved': ('Stops must be saved and belong to this chapter', '互斥选项须先保存，且必须属于本章'),
    # 背包
    'contentGaps.bag.title': ('Backpack', '背包'),
    'contentGaps.bag.theme': ('Backpack for the whole topic', '整个主题的背包'),
    'contentGaps.bag.themeFooter': ('Add items and badges under Clues & items in the topic settings.', '物品和勋章在主题设置的「线索与物品」里添加。'),
    'contentGaps.bag.capacity': ('Slots', '物品容量'),
    'contentGaps.bag.allowDiscard': ('Players can discard items', '允许玩家丢弃物品'),
    'contentGaps.bag.empty': ('No items yet.', '还没有物品。'),
    'contentGaps.bag.timing': ('Given in this chapter', '本章发放'),
    'contentGaps.bag.timing.off': ('Not given', '不自动发放'),
    'contentGaps.bag.timing.start': ('At chapter start', '章节开始'),
    'contentGaps.bag.timing.end': ('At chapter end', '章节结束'),
    'contentGaps.bag.quantity': ('Amount', '数量'),
    'contentGaps.bag.badge': ('Badge', '勋章'),
    'contentGaps.bag.issue.capacity': ('Slots must be a whole number from 1 to 999', '物品容量请输入 1 到 999 的整数'),
    'contentGaps.bag.issue.grantQuantity': ('Amount must be a whole number from 1 to 99', '发放数量请输入 1 到 99 的整数'),
    # 途中彩蛋
    'contentGaps.eggs.title': ('Surprises on the way', '途中彩蛋'),
    'contentGaps.eggs.item %lld': ('Surprise %lld', '彩蛋 %lld'),
    'contentGaps.eggs.add': ('Add a surprise', '添加彩蛋'),
    'contentGaps.eggs.remove': ('Delete surprise', '删除彩蛋'),
    'contentGaps.eggs.name': ('Name', '名称'),
    'contentGaps.eggs.content': ('What players see', '内容'),
    'contentGaps.eggs.trigger': ('Shows after', '触发方式'),
    'contentGaps.eggs.trigger.time': ('Time', '时间'),
    'contentGaps.eggs.trigger.steps': ('Steps', '步数'),
    'contentGaps.eggs.threshold': ('After', '触发数值'),
    'contentGaps.eggs.threshold.minutes %lld': (('%lld min', '%lld min'), '%lld 分钟'),
    'contentGaps.eggs.threshold.steps %lld': (('%lld step', '%lld steps'), '%lld 步'),
    'contentGaps.eggs.reward': ('Reward', '奖励'),
    'contentGaps.eggs.pickReward': ('Choose an item or badge', '选择物品或勋章'),
    'contentGaps.eggs.addReward': ('Add a reward', '添加奖励'),
    'contentGaps.eggs.footer': ('A surprise pops up once a team has walked long enough in this chapter.', '在本章走到设定的时间或步数时弹出一次彩蛋。'),
    'contentGaps.eggs.issue.text': ('Give each surprise a name and content', '请填写彩蛋名称和内容'),
    'contentGaps.eggs.issue.trigger': ('Set when each surprise shows (1 to 99,999)', '请填写彩蛋触发方式与数值'),
    'contentGaps.eggs.issue.reward': ('Pick each reward and an amount from 1 to 99', '请选择彩蛋奖励并填写数量'),
    # 共用玩法模板
    'contentGaps.sharedTemplate.usedBy %lld': (('This gameplay is used at %lld stop', 'This gameplay is used at %lld stops'), '此玩法用于 %lld 个节点'),
    'contentGaps.sharedTemplate.site %lld %@': ('Chapter %1$lld · %2$@', '第 %1$lld 章 · %2$@'),
    'contentGaps.sharedTemplate.siteUnnamed %lld': ('Chapter %lld · Unnamed stop', '第 %lld 章 · 未命名节点'),
    'contentGaps.sharedTemplate.copy': ('Save a copy for this stop only', '仅为本站另存副本'),
    'contentGaps.sharedTemplate.copying': ('Saving a copy…', '正在另存…'),
    'contentGaps.sharedTemplate.edit': ('Edit the original', '修改原模板'),
    'contentGaps.sharedTemplate.editAll': ('Edit the original for every stop', '修改原模板（所有节点一起变）'),
    'contentGaps.sharedTemplate.affects %lld': (('Affects %lld stop', 'Affects %lld stops'), '影响 %lld 个节点'),
    'contentGaps.sharedTemplate.askTitle %lld': (('%lld other stop uses this gameplay. Change it for all of them?',
                                                  '%lld other stops use this gameplay. Change it for all of them?'),
                                                 '还有 %lld 个节点在用这个玩法，要一起修改吗？'),
    'contentGaps.sharedTemplate.error.source': ("Couldn't load the gameplay. Try again.", '玩法详情未加载，请重试'),
    'contentGaps.sharedTemplate.error.failed': ("Couldn't save the copy", '另存副本失败'),
    'contentGaps.sharedTemplate.error.unconfirmed': ('Not sure the copy was saved. Check My gameplay before trying again.', '保存结果未确认，请先到我的玩法确认，避免重复创建'),
    'contentGaps.sharedTemplate.error.rebind': ('The copy is saved. Check My gameplay, then bind it to this stop.', '副本已保存，请到我的玩法确认后重新绑定'),
    # Topic detail / shelves
    'contentGaps.merchants.title %lld': (('Partner shops · %lld', 'Partner shops · %lld'), '参与商家 · %lld 家'),
    'contentGaps.shelf.categoryEmpty': ('No topics in this category yet.', '这个分类还没有主题。'),
    'contentGaps.stop.photos %lld': (('%lld photo', '%lld photos'), '%lld 图'),
    'contentGaps.places.count %lld': (('%lld place', '%lld places'), '%lld 个地点'),
    'contentGaps.storyRules.count %lld': (('%lld rule', '%lld rules'), '%lld 条'),
    'contentGaps.price.example': ('e.g. 19.9', '如 19.9'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def en_value(value):
    if isinstance(value, tuple):
        one, other = value
        return {'variations': {'plural': {'one': unit(one), 'other': unit(other)}}}
    return unit(value)


def main():
    """Appends new keys as text before the end of `strings` (Xcode's ` : ` style), so no other line of the
    catalog changes; when a key already exists, rewrites the whole file in Xcode's style instead."""
    path = ROOT / 'Resources/Localizable.xcstrings'
    raw = path.read_text(encoding='utf-8')
    catalog = json.loads(raw)
    strings = catalog['strings']
    entries = {key: {'extractionState': 'manual',
                     'localizations': {'en': en_value(en), 'zh-Hans': unit(zh)}} for key, (en, zh) in S.items()}
    if all(strings.get(key) == entry for key, entry in entries.items()):
        print('content-gaps strings already present')
        return
    if any(key in strings for key in entries):
        for key, entry in entries.items():
            strings[key] = entry
        path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, separators=(',', ' : ')) + '\n', encoding='utf-8')
    else:
        tail = '\n  },\n  "version"'
        at = raw.rindex(tail)
        block = ''.join(',\n    ' + json.dumps(key, ensure_ascii=False) + ' : '
                        + json.dumps(entry, ensure_ascii=False, indent=2, separators=(',', ' : ')).replace('\n', '\n    ')
                        for key, entry in entries.items())
        path.write_text(raw[:at] + block + raw[at:], encoding='utf-8')
    json.loads(path.read_text(encoding='utf-8'))
    print(f'{len(S)} content-gaps strings written')


if __name__ == '__main__':
    main()
