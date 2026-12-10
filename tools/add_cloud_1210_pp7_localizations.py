#!/usr/bin/env python3
"""Add the cloud-1210 lane pp7 (page structure parity with the mini-program) strings.

zh-Hans copied verbatim from chengyinhub-xcx; en per TRANSLATION.md. Idempotent.
"""
import json
from pathlib import Path

CATALOG = Path(__file__).resolve().parent.parent / 'Resources' / 'Localizable.xcstrings'

S = {
    "pp7.about.versionLine %@": ("Version %@", "版本 %@", "About page: version line under the app name (MP about.wxml 「版本 {{version}}」); argument is “1.2.0 (45)” or an em dash"),
    "pp7.merchantApply.dates.range %@ %@": ("%1$@ – %2$@", "%1$@ 至 %2$@", "Merchant apply: chosen 可配合日期 range (start, end)"),
    "pp7.merchantApply.dates.sheetTitle": ("Pick the dates you can host", "选择可配合日期", "Merchant apply: date-range sheet title"),
    "pp7.merchantApply.dates.title": ("Dates you can host", "可配合日期", "Merchant apply: date range row label"),
    "pp7.merchantApply.discard.confirm": ("Discard", "放弃", "Merchant apply: discard dialog confirm"),
    "pp7.merchantApply.discard.message": ("The place, dates and other details you filled in won't be saved.", "已填写的承接地点、时间等信息不会保存", "Merchant apply: discard dialog body"),
    "pp7.merchantApply.discard.title": ("Give up this application?", "放弃这次报名？", "Merchant apply: discard dialog title"),
    "pp7.merchantApply.error.address": ("Choose a hosting location", "请选择承接地点", "Merchant apply: field error under location"),
    "pp7.merchantApply.error.dates": ("Choose the dates you can host", "请选择可配合日期", "Merchant apply: field error under dates"),
    "pp7.merchantApply.error.description": ("Add your hosting details", "请输入承接说明", "Merchant apply: field error under hosting details"),
    "pp7.merchantApply.error.hours": ("Pick a full time slot. The end must be later than the start.", "请选择完整时段，结束时间必须晚于开始时间", "Merchant apply: field error under daily hours"),
    "pp7.merchantApply.error.photos": ("Upload a site photo", "请上传承接图片", "Merchant apply: field error under photos"),
    "pp7.merchantApply.hours.end": ("End time", "结束时间", "Merchant apply: hours sheet end column"),
    "pp7.merchantApply.hours.placeholder": ("Tap to pick hours", "点击选择时段", "Merchant apply: daily hours placeholder"),
    "pp7.merchantApply.hours.title": ("Daily hosting hours", "每日可接待时段", "Merchant apply: daily hours row label"),
    "pp7.merchantApply.hours.to": ("to", "至", "Merchant apply: between start and end time wheels"),
    "pp7.merchantApply.identityBlocked": ("This account can't apply as a shop", "当前身份不能提交商家报名", "Merchant apply: permission empty-state title"),
    "pp7.merchantApply.limit.placeholder": ("Leave blank for no limit", "不填则不限", "Merchant apply: guest limit placeholder"),
    "pp7.merchantApply.limit.title": ("Guest limit", "限定人数", "Merchant apply: guest limit field label"),
    "pp7.merchantApply.loadFailed": ("Couldn't load your application", "报名信息加载失败", "Merchant apply: load-failed empty-state title"),
    "pp7.merchantApply.pic.add": ("Add photos", "添加照片", "Merchant apply: add more site photos"),
    "pp7.merchantApply.pic.upload": ("Upload site photos", "上传现场照片", "Merchant apply: first site photo upload"),
    "pp7.merchantApply.signInTitle": ("Sign in to fill in your application", "登录后填写报名", "Merchant apply: signed-out empty-state title"),
    "pp7.merchantApply.stateBlocked": ("This can't be changed right now", "当前状态不能修改", "Merchant apply: permission empty-state body fallback"),
    "pp7.merchantInfo.circleReview.note": ("We'll recheck 3–4 current suppliers. It won't refresh if there are fewer than 3, details are out of date, or a shop repeats.", "系统会重新校验3—4家当前供给；少于3家、资料过期或商家重复时不会刷新。", "Merchant project host: 30-day supply review explainer"),
    "pp7.merchantInfo.sales": ("Sales", "售卖", "Merchant project host: sales section header"),
    "pp7.merchantInfo.schedule %@ %@": ("%1$@ – %2$@", "%1$@ - %2$@", "Merchant project host: open dates (start, end)"),
    "pp7.merchantInfo.scheduleTBD": ("Dates to be announced", "开放时间待定", "Merchant project host: no open dates yet"),
    "pp7.merchantInfo.sold": ("Tickets sold", "已售份数", "Merchant project host: sold metric label"),
    "pp7.merchantInfo.status.full": ("All stops filled", "已招满", "Merchant project host status"),
    "pp7.merchantInfo.status.lifecycle0": ("Draft", "草稿", "Merchant project host status (lifecycle 0)"),
    "pp7.merchantInfo.status.lifecycle1": ("Recruiting", "招募中", "Merchant project host status (lifecycle 1)"),
    "pp7.merchantInfo.status.lifecycle2": ("Awaiting pricing", "待定价", "Merchant project host status (lifecycle 2)"),
    "pp7.merchantInfo.status.lifecycle3": ("On sale", "售票中", "Merchant project host status (lifecycle 3)"),
    "pp7.merchantInfo.status.lifecycle4": ("In progress", "进行中", "Merchant project host status (lifecycle 4)"),
    "pp7.merchantInfo.status.lifecycle5": ("Settling", "结算中", "Merchant project host status (lifecycle 5)"),
    "pp7.merchantInfo.status.lifecycle6": ("Closed", "已关闭", "Merchant project host status (lifecycle 6)"),
    "pp7.merchantInfo.status.lifecycle7": ("Proposal under review", "立项待审", "Merchant project host status (lifecycle 7)"),
    "pp7.merchantInfo.status.pending": ("Pending review", "待审核", "Merchant project host status"),
    "pp7.merchantInfo.status.rejected": ("Not approved", "审核未通过", "Merchant project host status"),
    "pp7.merchantInfo.status.unknown": ("Status to be confirmed", "状态待确认", "Merchant project host status"),
    "pp7.merchantInfo.unnamedRoute": ("Untitled route", "未命名路线", "Merchant project host: topic without a name"),
    "pp7.merchantInfo.verify": ("Redemptions", "核销", "Merchant project host: redemption section header"),
    "pp7.merchantInfo.verify.done": ("Redeemed", "已核销", "Merchant project host: redeemed metric"),
    "pp7.merchantInfo.verify.pending": ("To redeem", "待核销", "Merchant project host: pending redemption metric"),
    "pp7.pricing.highest %@": ("Max %@", "最高 %@", "Topic pricing: slider maximum label"),
    "pp7.pricing.lineupTerms %@": ("Settlement terms for %@", "查看%@的结算条款", "Topic pricing: VoiceOver label on a partner lineup row"),
    "pp7.pricing.pendingFailed": ("Couldn't load pending settlements. Try again.", "待处理结算加载失败，请重试", "Topic pricing: toast"),
    "pp7.pricing.recalculating": ("Recalculating the minimum from your new costs", "正在按新成本重算最低价", "Topic pricing: toast on disabled confirm"),
    "pp7.pricing.refreshing": ("Checking the latest pricing…", "正在确认最新定价…", "Topic pricing: refreshing line"),
    "pp7.pricing.saleStatusFailed": ("Couldn't load the sale status. Try again.", "开售状态加载失败，请重试", "Topic pricing: toast"),
    "pp7.pricing.teamSizeError": ("Enter a group size above 0", "请填写大于 0 的成团人数", "Topic pricing: group size field error"),
    "pp7.pricing.ticket.empty": ("Enter a final price", "请填写终价", "Topic pricing: per-ticket field error"),
    "pp7.pricing.ticket.invalid": ("Enter a valid price", "请填写正确的价格", "Topic pricing: per-ticket field error"),
    "pp7.pricing.ticket.wholeYuan": ("Whole yuan only, no decimals", "须为整数元，不能有小数", "Topic pricing: per-ticket field error"),
    "pp7.templateDetail.report": ("Report", "举报", "Template detail: centred text link at the foot of a library play template that opens the report sheet (MP templatedetail.wxml ugc-report)"),
    "pp7.topicDetail.tab.story": ("Story", "剧情", "Topic detail: second tab (story fan, characters, chapter cards), MP topicTabs 详情 / 剧情 / 路线"),
    "pp7.topicDetail.transfer.pickClub": ("Pick a host club", "选择承接俱乐部", "Topic detail (owner): title of the single-choice sheet listing clubs that can take over the topic"),
}
PLURAL = {
    "pp7.merchantInfo.soldCount %lld": {
        "plural": {
            "one": [
                "%lld ticket sold",
                "已售 %lld 份"
            ],
            "other": [
                "%lld tickets sold",
                "已售 %lld 份"
            ]
        },
        "comment": "Merchant project host: head chip with sold count"
    },
    "pp7.pricing.ticketNumber %lld": {
        "plural": {
            "one": [
                "Ticket %lld",
                "票种 %lld"
            ],
            "other": [
                "Ticket %lld",
                "票种 %lld"
            ]
        },
        "comment": "Topic pricing: fallback name of the Nth ticket type"
    }
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh, comment):
    return {
        'comment': comment,
        'extractionState': 'manual',
        'localizations': {'en': unit(en), 'zh-Hans': unit(zh)},
    }


def plural_entry(spec):
    p = spec['plural']
    return {
        'comment': spec['comment'],
        'extractionState': 'manual',
        'localizations': {
            'en': {'variations': {'plural': {form: unit(v[0]) for form, v in p.items()}}},
            'zh-Hans': {'variations': {'plural': {form: unit(v[1]) for form, v in p.items()}}},
        },
    }


def main():
    text = CATALOG.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    wanted = {k: entry(*v) for k, v in S.items()}
    wanted.update({k: plural_entry(v) for k, v in PLURAL.items()})
    missing = sorted(k for k in wanted if k not in strings)
    if missing:
        anchor = '\n    "club.gov.changed"'
        at = text.find(anchor)
        assert at > 0, 'anchor key not found'
        blocks = []
        for key in missing:
            body = json.dumps(wanted[key], ensure_ascii=False, indent=2)
            body = '\n'.join('    ' + line for line in body.splitlines()).lstrip()
            blocks.append(f'    {json.dumps(key, ensure_ascii=False)}: {body}')
        text = text[:at] + '\n' + ',\n'.join(blocks) + ',' + text[at:]
        json.loads(text)  # still valid
        CATALOG.write_text(text, encoding='utf-8')
    print(f'{len(missing)} pp7 strings added ({len(wanted)} total)')


if __name__ == '__main__':
    main()
