#!/usr/bin/env python3
"""cloud-1210 lane pp1: catalog keys for the page-structure parity pass (mini-program → native) on the registration
checkout, official event pages, participants, legal document, club host apply / check-in detail and club badges.
zh-Hans is copied verbatim from chengyinhub-xcx; English follows TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before the existing
`profile.participants.title` key (not at the end of the file, where parallel lanes append), so the rest of the
catalog keeps its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    "pp1.baoming.ticketSheetTitle": ("Choose a ticket", "选择票种", "Checkout (baoming): title of the ticket picker sheet opened from the ticket row in Price details"),
    "pp1.baoming.participantSheetTitle": ("Choose a participant", "选择参与人信息", "Checkout (baoming): title of the participant picker sheet"),
    "pp1.baoming.deadline": ("Signup closes", "截止日期", "Checkout (baoming): Price details row label for the ticket / activity signup deadline"),
    "pp1.baoming.payPending.title": ("Payment status pending", "支付结果待确认", "Checkout (baoming): floating dialog title when the payment result is not yet confirmed"),
    "pp1.baoming.payPending.detailed": ("This payment is still being confirmed. Please don't pay again — check Me > Orders shortly.", "这笔付款还在确认中，请勿重复支付。稍后可到「我的-订单」查看最终状态。", "Checkout (baoming): payment-pending dialog body before the order is known"),
    "pp1.baoming.payPending.short": ("Please don't pay again — check your orders shortly for the result.", "请勿重复支付，稍后到订单中查看结果", "Checkout (baoming): payment-pending dialog body once the order exists"),
    "pp1.baoming.payPending.viewOrders": ("View orders", "查看订单", "Checkout (baoming): payment-pending dialog primary button"),
    "pp1.baoming.payPending.later": ("Later", "稍后再看", "Checkout (baoming): payment-pending dialog secondary button"),
    "pp1.baoming.payPending.checkOrders": ("Check the final status in Me > Orders", "请在“我的 - 订单”查看支付结果", "Checkout (baoming): toast after tapping View orders in the payment-pending dialog"),
    "pp1.official.card.noCover %@": ("%@, no cover yet", "%@ 暂无封面", "VoiceOver label of an official event card cover with no image (pages/activity/list/index.wxml cover-error aria-label); %@ is the event title"),
    "pp1.official.recover.confirm": ("OK", "确定", "official-mine 安全恢复原投递 floating dialog: primary button (cy-modal-host default confirm)"),
    "pp1.clubBadges.listError": ("Couldn't load the badge list", "勋章列表没加载成功", "Club badges page: load failure state title (MP cy-state-shell)"),
    "pp1.clubBadges.notAvailable": ("Club badges aren't available yet.", "俱乐部勋章暂未开放。", "Club badges page: badge service not configured for this build"),
    "pp1.clubBadges.empty": ("No club badges yet", "还没有俱乐部勋章", "Club badges page: empty state title (MP cy-state-shell kind=empty)"),
    "pp1.clubBadges.membersEmpty": ("No members yet", "暂无成员", "Club badges 颁给谁？ sheet: empty member list"),
    "pp1.clubBadges.grantShort": ("Award", "颁发", "Club badges page: per-badge award button (MP badge-grant)"),
    "pp1.clubBadges.createSubmit": ("Create", "创建", "Club badges 创建勋章 sheet: footer primary button"),
}


def entry(en, zh, comment):
    return {
        'comment': comment,
        'extractionState': 'manual',
        'localizations': {
            'en': {'stringUnit': {'state': 'translated', 'value': en}},
            'zh-Hans': {'stringUnit': {'state': 'translated', 'value': zh}},
        },
    }


def main():
    text = CATALOG.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    missing = [k for k in S if k not in strings]
    if missing:
        anchor = '\n    "profile.participants.title"'
        at = text.find(anchor)
        assert at > 0, 'anchor key not found'
        blocks = []
        for key in missing:
            body = json.dumps(entry(*S[key]), ensure_ascii=False, indent=2)
            body = '\n'.join('    ' + line for line in body.splitlines()).lstrip()
            blocks.append(f'    {json.dumps(key, ensure_ascii=False)}: {body}')
        text = text[:at] + '\n' + ',\n'.join(blocks) + ',' + text[at:]
        json.loads(text)  # still valid
        CATALOG.write_text(text, encoding='utf-8')
    print(f'{len(missing)} pp1 strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
