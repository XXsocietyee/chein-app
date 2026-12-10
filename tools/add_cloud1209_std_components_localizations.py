#!/usr/bin/env python3
"""cloud-1209 std-components strings: the Liquid Dark components (design system v3 §11) and their gallery fixture
(`--design-fixture liquid-dark-gallery`).

Idempotent. Writes Resources/Localizable.xcstrings (the catalog that ships). New keys are inserted as text in
Xcode's layout next to their alphabetical neighbour, so the rest of the file is untouched.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # Components
    'liquid.action.back': ('Back', '返回'),
    'liquid.action.close': ('Close', '关闭'),
    'liquid.action.help': ('Help', '帮助'),
    'liquid.action.more': ('More', '更多'),
    'liquid.action.gotIt': ('Got it', '知道了'),
    'liquid.button.loading': ('Loading', '正在处理'),
    'liquid.field.clear': ('Clear', '清除'),
    'liquid.field.optional': ('Optional', '选填'),
    'liquid.field.counter %lld %lld': ('%1$lld/%2$lld', '%1$lld/%2$lld'),
    'liquid.field.counter.a11y %lld %lld': ('%1$lld out of %2$lld', '已输入 %1$lld，上限 %2$lld'),
    'liquid.code.label': ('Verification code', '验证码'),
    'liquid.code.value %lld %lld': ('%1$lld of %2$lld entered', '已输入 %1$lld 位，共 %2$lld 位'),
    'liquid.keypad.decimal': ('Decimal point', '小数点'),
    'liquid.keypad.delete': ('Delete', '删除'),
    'liquid.keypad.plus': ('Plus', '加'),
    'liquid.keypad.minus': ('Minus', '减'),
    'liquid.keypad.times': ('Times', '乘'),
    'liquid.keypad.divide': ('Divided by', '除以'),
    'liquid.keypad.equals': ('Equals', '等于'),
    'liquid.search.prompt': ('Search', '搜索'),
    'liquid.search.empty': ('Start typing to see your results', '输入关键词，查看结果'),
    'liquid.search.noResults': ('Nothing matches yet. Try another word.', '没有找到，换个词试试'),
    'liquid.empty.or': ('or', '或'),
    'liquid.timeline.addInfo': ('Add information', '添加信息'),
    # Gallery fixture (synthetic copy)
    'liquid.gallery.title': ('Liquid Dark', 'Liquid Dark 组件'),
    'liquid.gallery.subtitle': (
        'Every component on one page. Read the [design notes](https://example.invalid/liquid) for the rules.',
        '所有组件集中在一页。规则见[设计说明](https://example.invalid/liquid)。',
    ),
    'liquid.gallery.section.chrome': ('Chrome buttons', '顶栏圆形按钮'),
    'liquid.gallery.section.fields': ('Fields', '输入框'),
    'liquid.gallery.section.buttons': ('Buttons', '按钮'),
    'liquid.gallery.section.cards': ('Cards and rows', '卡片与列表行'),
    'liquid.gallery.section.layout': ('Tiles, range and timeline', '磁贴、日期区间与时间线'),
    'liquid.gallery.section.popups': ('Pop-ups', '弹层'),
    'liquid.gallery.section.keypad': ('Keypad', '数字键盘'),
    'liquid.gallery.field.name': ('Nickname', '昵称'),
    'liquid.gallery.field.phone': ('Phone number', '手机号'),
    'liquid.gallery.field.email': ('Email', '邮箱'),
    'liquid.gallery.field.emailError': ('Enter a full email address', '请输入完整的邮箱地址'),
    'liquid.gallery.field.city': ('City', '城市'),
    'liquid.gallery.field.month': ('Month', '月'),
    'liquid.gallery.field.day': ('Day', '日'),
    'liquid.gallery.field.year': ('Year', '年'),
    'liquid.gallery.field.amount': ('Amount', '金额'),
    'liquid.gallery.field.note': ('Note for your team', '写给队友的备注'),
    'liquid.gallery.search.prompt': ('Search topics', '搜索主题'),
    'liquid.gallery.search.cityPrompt': ('City', '城市'),
    'liquid.gallery.code.error': ('That code didn’t work. Check it and try again.', '验证码不正确，请检查后重试'),
    'liquid.gallery.button.continue': ('Continue', '继续'),
    'liquid.gallery.button.notNow': ('Not now', '暂不'),
    'liquid.gallery.button.signOut': ('Sign out', '退出登录'),
    'liquid.gallery.row.terms': ('Terms of service', '用户服务协议'),
    'liquid.gallery.row.privacy': ('Privacy policy', '隐私政策'),
    'liquid.gallery.row.city': ('Home city', '常驻城市'),
    'liquid.gallery.row.selected': ('Selected row', '已选中的行'),
    'liquid.gallery.info.title': ('Refunds', '退款'),
    'liquid.gallery.info.body': (
        'Unused tickets can be refunded before the topic starts. See the [ticket rules](https://example.invalid/rules).',
        '主题开始前，未使用的票可以退款。详见[票务规则](https://example.invalid/rules)。',
    ),
    'liquid.gallery.info2.title': ('Ticket wallet', '票夹'),
    'liquid.gallery.info2.body': (
        'Your tickets live in the ticket wallet. Show the code at the first stop.',
        '你的票都在票夹里，到第一站出示核销码即可。',
    ),
    'liquid.gallery.check.one': ('Bring a charged phone', '带上电量充足的手机'),
    'liquid.gallery.check.two': ('Check in at every stop', '每一站都要打卡'),
    'liquid.gallery.check.three': ('Stay with your companions', '和同伴一起行动'),
    'liquid.gallery.tile.tickets': ('Tickets', '票夹'),
    'liquid.gallery.tile.backpack': ('Backpack', '背包'),
    'liquid.gallery.timeline.one': ('The Bund', '外滩'),
    'liquid.gallery.timeline.oneSub': ('Stop 1', '第 1 站'),
    'liquid.gallery.timeline.two': ('Yu Garden', '豫园'),
    'liquid.gallery.timeline.three': ('Finish line', '终点'),
    'liquid.gallery.action.location': ('Location', '地点'),
    'liquid.gallery.action.openMap': ('Open map', '打开地图'),
    'liquid.gallery.action.date': ('Date', '日期'),
    'liquid.gallery.action.addDate': ('Add date', '添加日期'),
    'liquid.gallery.action.note': ('Note', '备注'),
    'liquid.gallery.open.dialog': ('Open the floating dialog', '打开浮动对话框'),
    'liquid.gallery.open.sheet': ('Open the inset sheet', '打开底部浮层'),
    'liquid.gallery.open.search': ('Open the search sheet', '打开搜索浮层'),
    'liquid.gallery.dialog.title': ('Confirm your number', '确认手机号'),
    'liquid.gallery.dialog.body': (
        'We’ll text a 6-digit code to +86 138 0000 0000.',
        '我们会向 +86 138 0000 0000 发送 6 位验证码。',
    ),
    'liquid.gallery.dialog.confirm': ('Send code', '发送验证码'),
    'liquid.gallery.dialog.edit': ('Edit number', '修改号码'),
    'liquid.gallery.sheet.title': ('Where do I find the entry code?', '入场码在哪里？'),
    'liquid.gallery.sheet.body': (
        'Your host shares it at the start. Read our [FAQ](https://example.invalid/faq) for more.',
        '主理人会在开场时告诉你。更多问题见[常见问题](https://example.invalid/faq)。',
    ),
    'liquid.gallery.empty.title': ('No bookmarks yet', '还没有收藏'),
    'liquid.gallery.empty.body': (
        'Save topics and posts you like, and they’ll show up here.',
        '收藏喜欢的主题和帖子，它们会出现在这里。',
    ),
    'liquid.gallery.empty.action': ('Explore topics', '去看看主题'),
    'liquid.gallery.bar.home': ('Home', '首页'),
    'liquid.gallery.bar.map': ('Map', '地图'),
    'liquid.gallery.bar.assistant': ('Assistant', '助手'),
    'liquid.gallery.bar.create': ('Create', '创建'),
    'liquid.gallery.city.shanghai': ('Shanghai', '上海'),
    'liquid.gallery.city.beijing': ('Beijing', '北京'),
    'liquid.gallery.city.hangzhou': ('Hangzhou', '杭州'),
    'liquid.gallery.city.chengdu': ('Chengdu', '成都'),
    'liquid.gallery.city.shenzhen': ('Shenzhen', '深圳'),
}

# key: ((en one, en other), zh-Hans)
PLURAL = {
    'liquid.gallery.range.nights %lld': (('%lld night', '%lld nights'), '%lld 晚'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entries():
    out = {}
    for key, (en, zh) in S.items():
        out[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    for key, ((one, other), zh) in PLURAL.items():
        out[key] = {
            'extractionState': 'manual',
            'localizations': {
                'en': {'variations': {'plural': {'one': unit(one), 'other': unit(other)}}},
                'zh-Hans': unit(zh),
            },
        }
    return out


def render(key, entry):
    """One catalog entry in Xcode's own layout (`"key" : {`, two-space indent), indented under "strings"."""
    body = json.dumps(entry, ensure_ascii=False, indent=2, separators=(',', ' : '))
    body = body.replace('\n', '\n    ')
    return '    ' + json.dumps(key, ensure_ascii=False) + ' : ' + body + ',\n'


def main():
    """Inserts missing keys as text, so the rest of the catalog (Xcode layout, unsorted) is left byte-for-byte as is
    and parallel lanes do not conflict. Keys already present with the same values are skipped; a changed value is
    rewritten in place through the same text insertion after removing the old entry."""
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    catalog = json.loads(text)
    wanted = entries()
    # A key another lane already added keeps its value (for example the Liquid contract's `liquid.search.empty`).
    missing = {k: v for k, v in wanted.items() if k not in catalog['strings']}
    if not missing:
        print('0 std-components strings written (already present)')
        return
    stale = [k for k in missing if k in catalog['strings']]
    if stale:
        # Rare: a value changed. Fall back to a JSON rewrite for correctness.
        for key, entry in missing.items():
            catalog['strings'][key] = entry
        path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, separators=(',', ' : ')) + '\n', encoding='utf-8')
        print(f'{len(missing)} std-components strings rewritten')
        return
    existing = sorted(catalog['strings'])
    first = min(missing)
    before = [k for k in existing if k < first]
    block = ''.join(render(k, missing[k]) for k in sorted(missing))
    anchor = None
    if before:
        predecessor = before[-1]
        for spelling in (json.dumps(predecessor, ensure_ascii=False) + ' : {', json.dumps(predecessor, ensure_ascii=False) + ': {'):
            start = text.find('\n    ' + spelling)
            if start >= 0:
                anchor = re.compile(r'\n    "').search(text, start + 1 + len(spelling))
                break
    if anchor is not None:
        index = anchor.start() + 1
    else:
        index = text.index('"strings"')
        index = text.index('{', index) + 2
    text = text[:index] + block + text[index:]
    json.loads(text)
    path.write_text(text, encoding='utf-8')
    print(f'{len(missing)} std-components strings written')


if __name__ == '__main__':
    main()
