#!/usr/bin/env python3
"""cloud-1210 pp5 lane: merchant page structure parity with the mini-program (workbench, ledger, reviews, team, marketing, insight, perks, predict, game node, public profile, coop relation).

Idempotent. Inserts only missing keys into Resources/Localizable.xcstrings, each next to its
sorted neighbour and in the catalog's own `"key" : value` layout, so the file is not rewritten.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans). An en value that is a dict holds plural cases.
S = {
    # group A
    'merchant.perks.permission.mpTitle': ("This role can't edit perks", '当前身份不能编辑权益'),
    'merchant.perks.deleteFailed.title': ("The perk wasn't deleted yet", '常备权益暂未删除'),
    'merchant.perks.form.error.pending': ('Checking whether the perk saved', '常备权益保存状态待确认'),
    'merchant.perks.form.error.notSaved': ("The perk wasn't saved", '常备权益没有保存'),
    'merchant.perks.form.label.name': ('Perk name', '权益名称'),
    'merchant.perks.form.label.cost': ('Cost price', '成本价'),
    'merchant.perks.form.label.validity': ('Validity', '有效期'),
    'merchant.perks.form.placeholder.name': ('e.g. Coffee for two', '例如：双人咖啡券'),
    'merchant.perks.form.placeholder.amount': ('Enter an amount', '请输入金额'),
    'merchant.perks.form.placeholder.quota': ('Enter a whole number', '请输入正整数'),
    'merchant.perks.meta.quota %lld': ({'one': 'Serves %lld', 'other': 'Serves %lld'}, '可接待 %lld 份'),
    'merchant.publicHome.goHome': ('Back to home', '回首页'),
    'merchant.publicHome.failedTitle': ("Couldn't load this profile", '资料加载失败'),
    'cooprelation.posts': ('Posts', '帖文'),
    # group B
    'merchant.predict.giveAnswer': ('Answer', '给答案'),
    'merchant.predict.pickHint': ('Pick the right answer', '选出正确答案'),
    'merchant.predict.notNow': ('Not now', '先不给'),
    'merchant.predict.pickRequired': ('Pick the right answer first', '先选出正确答案'),
    'merchant.predict.unconfirmed.hint': ("Settlement result unconfirmed. Don't publish again.", '结算结果未确认，请勿再次公布'),
    'merchant.predict.unconfirmed.foot': ("Can't be sent again as a new settlement", '不能当作新的结算再提交'),
    'merchant.predict.recheck': ('Check result', '核对结果'),
    'merchant.predict.unconfirmed.title': ('Settlement result unconfirmed', '结算结果未确认'),
    'merchant.predict.unconfirmed.message': ("We couldn't confirm the settlement. Check this round first, and don't send it again as a new settlement.", '结算结果未确认。请先核对这一轮，不要把它当成新的结算再提交。'),
    'merchant.predict.unconfirmed.toast': ("Settlement unconfirmed. Please don't submit twice.", '结算结果未确认，请勿重复提交'),
    'merchant.predict.published %lld': ({'one': 'Published · %lld person guessed right', 'other': 'Published · %lld people guessed right'}, '已公布 · %lld 人猜中'),
    'merchant.predict.publishedNone': ('Published · nobody guessed right', '已公布 · 无人猜中'),
    # group C
    'merchant.home.greeting %@': ('Hi, %@', 'Hi，%@'),
    'merchant.workbench.manualCodeShort': ('Enter code', '手输码'),
    'merchant.workbench.payoutAccount': ('Payout account', '收款账户'),
    'merchant.workbench.brandProfile': ('Brand profile', '品牌资料'),
    'merchant.workbench.otherTools': ('More tools', '更多工具'),
    # group D
    'merchant.ledger.redemptions.undated': ('No date', '未标注日期'),
    'merchant.reviews.filterEmpty': ('No reviews match this filter yet', '还没有符合条件的评价'),
    'merchant.team.inviteTitle %@': ('%@ invite', '%@邀请'),
    'merchant.team.inviteExpires %@': ('Expires %@', '%@ 失效'),
    # group E
    'merchant.insight.metric.repeatRate': ('Repeat rate', '复购率'),
    'merchant.insight.metric.checkins %lld': ({'one': '%lld check-in', 'other': '%lld check-ins'}, '%lld 次打卡'),
    'merchant.insight.metric.checkinsWait %lld %lld': ('%1$lld check-ins · avg wait %2$lld min', '%1$lld 次打卡 · 平均等待 %2$lld 分钟'),
    'merchant.insight.metric.sample %lld': ({'one': 'Based on %lld redeeming customer', 'other': 'Based on %lld redeeming customers'}, '基于 %lld 位核销顾客'),
    'merchant.insightInterpretation.tag.opportunity': ('Opportunity', '机会'),
    'merchant.insightInterpretation.tag.problem': ('Watch out', '问题'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh):
    if isinstance(en, dict):
        en_loc = {'variations': {'plural': {case: unit(value) for case, value in en.items()}}}
    else:
        en_loc = unit(en)
    return {'extractionState': 'manual', 'localizations': {'en': en_loc, 'zh-Hans': unit(zh)}}


def block(key, value):
    body = json.dumps(value, ensure_ascii=False, indent=2, separators=(',', ' : '))
    body = body.replace('\n', '\n    ')
    return '    ' + json.dumps(key, ensure_ascii=False) + ' : ' + body


def main():
    text = CATALOG.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    order = sorted(existing)
    added = 0
    for key in sorted(S):
        if key in existing:
            continue
        en, zh = S[key]
        # Insert before the first existing key that sorts after this one (keeps the diff local).
        after = next((k for k in order if k > key), None)
        new = block(key, entry(en, zh))
        if after is None:
            marker = '\n  },\n  "version"'
            index = text.rindex(marker)
            text = text[:index] + ',\n' + new + text[index:]
        else:
            quoted = '\n    ' + json.dumps(after, ensure_ascii=False)
            index = text.find(quoted + ' : {')
            if index < 0:
                index = text.index(quoted + ': {')
            text = text[:index] + '\n' + new + ',' + text[index:]
        order.append(key)
        order.sort()
        existing[key] = True
        added += 1
    json.loads(text)
    CATALOG.write_text(text, encoding='utf-8')
    print(f'{added} pp5 strings added ({len(S)} defined)')


if __name__ == '__main__':
    main()
