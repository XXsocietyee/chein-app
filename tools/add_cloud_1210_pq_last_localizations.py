#!/usr/bin/env python3
"""cloud-1210 lane pq-last: catalog keys for the last four structural gaps vs the mini-program —
pages/club/detail (开放设置 in the 俱乐部设置 sheet), pages/topic/merchantinfo (multi-station switcher and the
chapterProject join variant) and pages/merchant/customer (export strip, 我的分群 / 存为分群 on the list).
pages/club/group-code reuses existing keys. zh-Hans is copied verbatim from chengyinhub-xcx; English follows
TRANSLATION.md (站 = stop, 主题 = topic, 章节 = chapter).

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before the existing
`merchant.predict.unnamedNode` key (not at the end of the file, where parallel lanes append), so the rest of the
catalog keeps its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'
ANCHOR = '\n    "merchant.predict.unnamedNode"'

# key: (en, zh-Hans, comment) — en may be a (one, other) tuple for a plural %lld key.
S = {
    # pages/club/detail — 俱乐部设置 sheet · 开放设置 (MP wxml:815-863)
    'club.settings.open.loading': ('Loading openness settings', '正在读取开放设置', 'Club settings sheet, 开放设置: skeleton label while the switches load.'),
    'club.settings.open.saving': ('Saving…', '保存中…', 'Club settings sheet, 开放设置: under a switch while its change is being saved (MP 「保存中…」).'),
    'club.settings.open.saveFailed': ("The switch didn't save", '开关没有保存成功', 'Club settings sheet, 开放设置: inline error title under a switch whose save failed (MP cy-inline-error title).'),
    'club.settings.open.retry': ('Retry', '重试', 'Club settings sheet, 开放设置: link that resends the failed switch change (MP cy-inline-error action 重试).'),

    # pages/topic/merchantinfo — multi-station switcher (MP project-join wxml:15-21)
    'pql.merchantinfo.stations.hint %lld': (('You run %lld stop on this topic', 'You run %lld stops on this topic'), '你在本主题承接了 %lld 站',
        'Merchant project page (join view): line above the station chips when the merchant runs several stops on one topic; %lld = number of stops.'),
    'pql.merchantinfo.stations.unnamed': ('Unnamed stop', '未命名节点', 'Merchant project page: chip / row title for a stop without a node or chapter name (MP 「未命名节点」).'),

    # pages/topic/merchantinfo — chapterProject join variant (MP project-join wxml:80-128)
    'pql.merchantinfo.chapter.myNodes': ('My stops', '我的节点', 'Merchant project page, chapter merchant: section title for the stops this merchant submitted.'),
    'pql.merchantinfo.chapter.nodesLoading': ('Loading your stops', '正在加载我的节点', 'Merchant project page, chapter merchant: skeleton label while 我的节点 loads.'),
    'pql.merchantinfo.chapter.nodesFailed': ("Couldn't load your stops", '我的节点加载失败', 'Merchant project page, chapter merchant: error line above Retry when 我的节点 fails to load (MP cy-error title).'),
    'pql.merchantinfo.chapter.noNodes': ('No stops of your own yet', '还没有自己的节点', 'Merchant project page, chapter merchant: empty 我的节点 (MP cy-empty title).'),
    'pql.merchantinfo.chapter.noAddress': ('No address yet', '未填地址', 'Merchant project page, chapter merchant: a stop row with no address (MP 「未填地址」).'),
    'pql.merchantinfo.chapter.rejectReason %@': ('Reason for rejection: %@', '驳回原因：%@', "Merchant project page, chapter merchant: a rejected stop's reason; %@ is the reviewer's text, verbatim."),
    'pql.merchantinfo.chapter.nodeNpc': ('Stop character', '节点NPC', 'Merchant project page, chapter merchant: link on an approved stop to its NPC settings (MP button 节点NPC).'),
    'pql.merchantinfo.chapter.afterApproval': ('You can set this stop up once it’s approved', '审核通过后可配置节点内容', 'Merchant project page, chapter merchant: note on a stop that is not approved (MP chapter-project-meta).'),
    'pql.merchantinfo.chapter.mySupply': ('My chapter supply', '我的章节供给', 'Merchant project page, chapter merchant: section title for the chapter applications and their supply.'),
    'pql.merchantinfo.chapter.unnamedChapter': ('Untitled chapter', '未命名章节', 'Merchant project page, chapter merchant: application row without a chapter name.'),
    'pql.merchantinfo.chapter.approved': ('Approved', '已通过', 'Merchant project page, chapter merchant: stop / application status (MP chapterNodeAuditLabel 1).'),
    'pql.merchantinfo.chapter.rejected': ('Rejected', '已驳回', 'Merchant project page, chapter merchant: stop / application status (MP label 2).'),
    'pql.merchantinfo.chapter.pending': ('Pending review', '待审核', 'Merchant project page, chapter merchant: stop / application status (MP default label).'),
    'pql.merchantinfo.chapter.withdrawn': ('Supply withdrawn', '已退出供给', 'Merchant project page, chapter merchant: application whose supply offer was withdrawn.'),
    'pql.merchantinfo.chapter.awaitingInvite': ('Invitation to accept', '待接受邀请', 'Merchant project page, chapter merchant: application that is an invitation the merchant has not accepted yet.'),
    'pql.merchantinfo.chapter.terms.perk': ('Perk hosting', '权益承接', 'Merchant project page, chapter merchant: terms mode PERK (same words as merchant.content.enum.termsMode.PERK).'),
    'pql.merchantinfo.chapter.terms.revshare': ('Paid hosting', '计酬承接', 'Merchant project page, chapter merchant: terms mode REVSHARE.'),
    'pql.merchantinfo.chapter.terms.traffic': ('Traffic hosting', '引流承接', 'Merchant project page, chapter merchant: terms mode TRAFFIC.'),
    'pql.merchantinfo.chapter.offerActive': ('Supply is live', '实际供给已生效', 'Merchant project page, chapter merchant: the supply offer for this chapter is active.'),
    'pql.merchantinfo.chapter.quotaLeft %@ %@': ('%1$@ of %2$@ left', '剩余 %1$@ / %2$@', 'Merchant project page, chapter merchant: remaining redemption quota; first %@ = left, second = total, both formatted numbers.'),
    'pql.merchantinfo.chapter.checkedAt %@': ('Last confirmed %@', '最近确认 %@', 'Merchant project page, chapter merchant: date the circle supply was last confirmed (YYYY-MM-DD from the server).'),
    'pql.merchantinfo.chapter.offerPending': ('Supply under review', '实际供给待审核', 'Merchant project page, chapter merchant: a replacement supply offer waiting for review.'),
    'pql.merchantinfo.chapter.termsUnread': ("Couldn't read the supply tier yet. Try again later.", '章节供给档位暂未读取，请稍后重试', 'Merchant project page, chapter merchant: approved application whose terms mode is unknown.'),
    'pql.merchantinfo.chapter.configureNode': ('Set up stop', '配置节点', 'Merchant project page, chapter merchant: opens the stop authoring form for this chapter.'),
    'pql.merchantinfo.chapter.submitOffer': ('Fill in supply', '填写实际供给', 'Merchant project page, chapter merchant: write without a native route yet; tapping explains it is not available.'),
    'pql.merchantinfo.chapter.withdraw': ('Withdraw application', '撤回申请', 'Merchant project page, chapter merchant: write without a native route here; tapping explains it is not available.'),
    'pql.merchantinfo.chapter.reconfirm': ('No change — confirm again', '供给无变化，重新确认', 'Merchant project page, chapter merchant: circle supply reconfirm; gated (explainer).'),
    'pql.merchantinfo.chapter.pause': ('Pause supply', '暂停供给', 'Merchant project page, chapter merchant: circle supply pause; gated (explainer).'),

    # pages/merchant/customer — export strip + 我的分群 / 存为分群 on the list (MP wxml:39-52, 132-178)
    'pql.customers.export.running': ('Making a privacy-safe Excel file. You can keep browsing customers.', '正在生成脱敏 Excel，可继续浏览客户', 'Merchant customer list: export strip while the export runs.'),
    'pql.customers.export.ready %lld': (('Export ready (%lld row)', 'Export ready (%lld rows)'), '导出已就绪（%lld 行）', 'Merchant customer list: export strip when the file is ready; %lld = row count.'),
    'pql.customers.export.expired': ('This export expired. Create a new one.', '导出已过期，请重新创建', 'Merchant customer list: export strip when the export expired.'),
    'pql.customers.export.failed': ('Export failed', '导出失败', 'Merchant customer list: export strip when the export failed.'),
    'pql.customers.export.statusUpdating': ('Updating export status', '导出状态更新中', 'Merchant customer list: export strip inline note when the status check failed while running.'),
    'pql.customers.export.download': ('Download and open', '下载并打开', 'Merchant customer list: export strip button; opens the customer workspace where the reviewed download lives.'),
    'pql.customers.export.requery': ('Check again', '重新查询', 'Merchant customer list: export strip button that re-reads the export status.'),
    'pql.customers.segments.title': ('My segments', '我的分群', 'Merchant customer list, filter sheet: saved segments at the top; tapping one applies it.'),
    'pql.customers.segments.failed': ("Saved segments aren't up to date", '保存分群暂未更新', 'Merchant customer list, filter sheet: inline error when saved segments could not be read, above Retry.'),
    'pql.customers.segments.apply %@': ('Apply segment %@', '套用分群%@', 'Merchant customer list, filter sheet: VoiceOver label of a saved-segment chip; %@ = segment name.'),
    'pql.customers.segments.saving': ('Saving', '保存中', 'Merchant customer list, filter sheet: 存为分群 while the save runs.'),
}


def entry(en, zh, comment):
    if isinstance(en, tuple):
        en_loc = {'variations': {'plural': {
            'one': {'stringUnit': {'state': 'translated', 'value': en[0]}},
            'other': {'stringUnit': {'state': 'translated', 'value': en[1]}},
        }}}
    else:
        en_loc = {'stringUnit': {'state': 'translated', 'value': en}}
    return {
        'comment': comment,
        'extractionState': 'manual',
        'localizations': {
            'en': en_loc,
            'zh-Hans': {'stringUnit': {'state': 'translated', 'value': zh}},
        },
    }


def main():
    text = CATALOG.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    missing = [k for k in sorted(S) if k not in strings]
    if missing:
        at = text.find(ANCHOR)
        assert at > 0, 'anchor key not found'
        blocks = []
        for key in missing:
            body = json.dumps(entry(*S[key]), ensure_ascii=False, indent=2)
            body = '\n'.join('    ' + line for line in body.splitlines()).lstrip()
            blocks.append(f'    {json.dumps(key, ensure_ascii=False)}: {body}')
        text = text[:at] + '\n' + ',\n'.join(blocks) + ',' + text[at:]
        json.loads(text)  # still valid
        CATALOG.write_text(text, encoding='utf-8')
    print(f'{len(missing)} pq-last strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
