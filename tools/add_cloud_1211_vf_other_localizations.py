#!/usr/bin/env python3
"""cloud-1211 lane vf-other (visual fidelity with the mini-program, 17 pages): new catalog keys.
zh-Hans verbatim from the mini-program (chengyinhub-xcx, master); English per TRANSLATION.md.

Idempotent. Inserts only missing keys into Resources/Localizable.xcstrings, each next to its sorted
neighbour and in the catalog's own `"key" : value` layout, so the rest of the file is not rewritten.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en or {plural case: en}, zh-Hans, comment)
S = {
    "vfo.club.card.ownedTag": ("Created by me", "我创建的",
        "Club list (发现 › 俱乐部) photo card: first glass tag on a club the viewer created (MP components/cy/club-card 我创建的). Swift defaultValue is the English text so the l10n gate does not count a CJK literal."),
    "vfo.coop.detail.target.go": ("Topic details", "主题详情",
        "Cooperation details hero card: trailing link text that opens the topic (MP invite-detail .iv-target-go)"),
    "vfo.coop.detail.target.station": ("You're invited to host", "邀请你承接",
        "Cooperation details hero card: caption above the redeem station the invite asks you to host (MP invite-detail .iv-target-k)"),
    "vfo.coop.detail.target.topicValue": ("Chapters, stops and play", "章节、节点与玩法",
        "Cooperation details hero card: value under 查看主题 when the invite has no station (MP invite-detail .iv-target-v)"),
    "vfo.coop.invite.target.selected": ("Selected", "已选",
        "New cooperation invitation, ③ 邀请对象: pill on a chosen club / merchant row (MP coop/invite .target-action--selected); 邀请 reuses mp.seats.invite"),
    "vfo.coop.list.apply.message %@": ("Note: %@", "留言：%@",
        "Cooperation list: the applicant's message on a lead application card; %@ = message text written by a user (MP coop/list .inv-terms)"),
    "vfo.coop.list.apply.subReceived": ("Club wants to lead", "俱乐部申请带队",
        "Cooperation list (收到的): sub line under the topic title on a club's lead application card (MP coop/list .inv-sub)"),
    "vfo.coop.list.apply.subSent %@": ("Lead request · %@", "申请带队 · %@",
        "Cooperation list (我发出的): sub line on my lead application card; %@ = club name, do not translate (MP coop/list .inv-sub)"),
    "vfo.coop.list.apply.subSentPlain": ("Lead request", "申请带队",
        "Cooperation list (我发出的): sub line on my lead application card when the club name is missing"),
    "vfo.coop.list.viewerParty.received %@": ("Receiving club: %@", "接收俱乐部：%@",
        "Cooperation list (收到的): which of my clubs received the invite; %@ = club name, do not translate"),
    "vfo.coop.list.viewerParty.sent %@": ("Sending club: %@", "发起俱乐部：%@",
        "Cooperation list (我发出的): which of my clubs sent the invite; %@ = club name, do not translate"),
    "vfo.coop.nearby.tag.capacity %lld": ({"one": "Holds %lld person", "other": "Holds %lld people"}, "可承接 %lld 人",
        "coop/nearby venue photo card: top-right tag with how many people the venue can host (MP merchant-card capacity); plural"),
    "vfo.coop.nearby.tag.free": ("Free venue", "场地免费",
        "coop/nearby venue photo card: top-right tag when the merchant's venue is free (MP merchant-card chargeType 0)"),
    "vfo.coop.nearby.tag.paid": ("Paid venue", "场地收费",
        "coop/nearby venue photo card: top-right tag when the venue charges a fee (MP merchant-card chargeType 1)"),
    "vfo.deregister.eligible.lead": ("Once closed, your account can't be restored. Public content is anonymized, and records we must keep by law stop being used for anything else.", "注销后账号无法恢复；公开内容将匿名化，依法需要留存的交易记录将停止用于其他目的。",
        "Account deletion (pages/deregister scene-settings-deregister ELIGIBLE card): the one consequence sentence above the notice link. Replaces an inline locale.pick pair in App/AccountComplianceViews.swift."),
    "vfo.deregister.notice.link": ("View the Account Closure Notice", "查看《账号注销须知》",
        "Account deletion ELIGIBLE card: underlined link that opens the account-closure notice sheet. Replaces an inline locale.pick pair in App/AccountComplianceViews.swift.")
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh, comment):
    if isinstance(en, dict):
        en_loc = {'variations': {'plural': {case: unit(value) for case, value in en.items()}}}
    else:
        en_loc = unit(en)
    return {'comment': comment, 'extractionState': 'manual', 'localizations': {'en': en_loc, 'zh-Hans': unit(zh)}}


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
        new = block(key, entry(*S[key]))
        after = next((k for k in order if k > key), None)
        if after is None:
            index = text.rindex('\n  },\n  "version"')
            text = text[:index] + ',\n' + new + text[index:]
        else:
            quoted = '\n    ' + json.dumps(after, ensure_ascii=False)
            index = text.find(quoted + ' : {')
            if index < 0:
                index = text.index(quoted + ': {')
            text = text[:index] + '\n' + new + ',' + text[index:]
        order.append(key)
        order.sort()
        added += 1
    json.loads(text)
    CATALOG.write_text(text, encoding='utf-8')
    print(f'{added} vf-other strings added ({len(S)} defined)')


if __name__ == '__main__':
    main()
