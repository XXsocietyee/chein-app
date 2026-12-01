#!/usr/bin/env python3
"""G2 pages-ops: MP-verbatim copy for operator pages. Writes new keys to Resources/Localizable.xcstrings and
overrides existing keys wherever they live (Localizable.xcstrings and any Resources/*.fragment.json /
*.xcstrings that already carry the key). Idempotent. Evidence per key: docs/parity-g2/pages-ops.md."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / 'Resources'

# key: (en, zh-Hans)
S = {
    # coop/finance (subpackageA/components/scene-merchant-profit/index.wxml:48)
    'cooperation.finance.issue.denied.title': ("You can't view profit share with this role", '当前身份不能查看分润'),
    'cooperation.finance.issue.failed.title': ("Couldn't load profit share", '分润数据加载失败'),
    # coop/settlement-detail (pages/coop/settlement-detail/index.wxml:35)
    'cooperation.settlement.failed': ("Couldn't load settlement details", '结算详情加载失败'),
    # club/topic-detail 结束主题 row (pages/club/topic-detail/index.wxml:534-539)
    'club.gov.action.endTopic': ('End topic', '结束主题'),
    'club.gov.endTopic.subtitle': ('Unredeemed tickets are refunded at full price', '未核销票原价退回'),
    'club.gov.endTopic.footer': ('Redeemed orders are handed to the platform', '已核销订单转平台处理'),
    # publish/fabu cloud-draft result (pages/publish/fabu/index.js:8340); key was referenced but never defined
    'cloudDraft.saved': ('Draft saved to the cloud', '草稿已保存到云端'),
    # merchant/ledger/order-detail (index.wxml:29)
    'merchant.ledger.detail.redeemedAt': ('Redeemed at', '核销时间'),
    # topic/merchantapply (index.wxml:21, 203-206)
    'merchantApply.title.create': ('Merchant registration', '商家报名'),
    'merchantApply.submit': ('Submit registration', '提交报名'),
    'merchantApply.saveEdit': ('Save changes', '保存修改'),
    # merchant/index (index.wxml:29-41)
    'merchant.home.applicationProgress': ('View application progress', '查看申请进度'),
    # merchant/relation (index.wxml:57-66)
    'cooprelation.loadFailed': ("Couldn't load cooperation data", '合作数据加载失败'),
    'cooprelation.partial': ('Some club profiles are unavailable', '部分俱乐部资料暂不可用'),
    'coopflow.discovery': ('Discover', '发现'),
    # merchant/apply (index.js:401-410, index.wxml:297)
    'merchant.onboarding.required.name': ('Enter a store name', '请填写店铺名称'),
    'merchant.onboarding.required.phone': ('Enter a contact phone', '请填写联系电话'),
    'merchant.onboarding.required.address': ('Enter the store address', '请填写店铺地址'),
    'merchant.onboarding.required.license': ('Upload your business license', '请上传营业执照'),
    'merchant.onboarding.next': ('Continue', '继续'),
    # merchant/decor (index.wxml:497-503) and decor/perks (index.js, utils/danger-actions.js:266-269)
    'merchant.operations.discardTitle': ('Not saved yet', '还没有保存'),
    'merchant.operations.discardBody': ("If you leave, these changes won't be kept.", '离开后，本次修改不会保留。'),
    'merchant.perks.delete.title': ('Delete this standing perk?', '删除常备权益？'),
    'merchant.perks.delete.message': ("Perks already issued are unaffected; this one just can't be attached again.", '已经发出去的权益不受影响，只是之后不能再挂这一条。'),
    'merchant.perks.form.hint.quota': ('Enter a whole number of servings', '请填写正整数可接待份数'),
    'merchant.perks.form.hint.retailValue': ('Retail price: up to 8 digits and 2 decimals', '零售价最多8位整数和2位小数'),
    'merchant.perks.form.save': ('Save perk', '保存权益'),
    # merchant/team (index.wxml)
    'merchant.operatorRoster.membersEmpty': ('No staff yet', '还没有员工'),
    # merchant/customer (index.js:562-605) and customer/detail (index.wxml)
    'merchant.customerEmpty.action.clearAdvanced': ('Clear filters', '清除筛选'),
    'merchant.customerEmpty.search.hint': ('Try another keyword', '换个关键词试试'),
    'merchant.customerEmpty.searchInGroup.hint': ('Try another filter', '换个筛选试试'),
    'merchant.customerEmpty.advanced.hint': ('Try another filter', '换个筛选试试'),
    'merchant.customerEmpty.group.hint': ('Try another filter', '换个筛选试试'),
    'merchant.business.noteContent': ('Preferences, commitments or next contact plan', '记录偏好、承诺事项或下次联系计划'),
    # merchant/aftercare (index.wxml, detail/index.wxml)
    'merchant.business.responseContent': ('Facts about the order for platform review', '写下可供平台审核的订单事实'),
    'merchant.business.aftercare.search': ('Search customer, activity, number or reason', '搜索客户、活动、单号或原因'),
    'merchant.business.aftercare.clearSearch': ('Clear search', '清除搜索'),
    'merchant.business.aftercare.loadMore': ('Load more', '加载更多'),
    # merchant/ledger/batch-detail (index.wxml:16)
    'merchant.business.field.paidAt': ('Paid on', '打款日期'),
    # club/detail 开放设置 (index.wxml:822)
    'club.ops.publicVisible': ('Club is publicly visible', '俱乐部公开可见'),
    # merchant/index 更多 (index.js:1495-1510)
    'merchant.workbench.manualCode': ('Enter code manually', '手输核销码'),
    # merchant/verify-records 今天 (index.wxml:18-46, view-model.js:69-112)
    'merchant.verifyToday.title': ('Today', '今天'),
    'merchant.verifyToday.count %lld': ('%lld orders', '%lld 单'),
    'merchant.verifyToday.failed': ("Couldn't load today's redemptions", '今天的核销加载失败'),
    'merchant.verifyToday.freeExplore': ('Free explore', '自由探索'),
    'merchant.verifyToday.store': ('This store', '本店站点'),
    # merchant/apply 主理人身份处理 (index.wxml:61-77; utils/merchant-identity-policy.js:52-66)
    'merchantApply.club.header': ('Club host status', '主理人身份处理'),
    'merchantApply.club.title': ('Hand over your clubs before the merchant account takes effect', '商家账号生效前，须完成俱乐部移交'),
    'merchantApply.club.sub': ('Only active clubs can be handed over', '仅已生效的俱乐部可移交'),
    'merchantApply.club.transfer': ('Hand over', '前往移交'),
    'merchantApply.club.unnamed': ('Unnamed club', '未命名俱乐部'),
    'merchantApply.club.status.active': ('Active · hand over first', '已生效，须先移交'),
    'merchantApply.club.status.pending': ('Under review · cannot hand over yet', '待审核，暂不能移交'),
    'merchantApply.club.status.rejected': ('Not approved · resolve first', '审核未通过，需先处置'),
    'merchantApply.club.status.unknown': ('Status unconfirmed · cannot hand over yet', '状态待确认，暂不能移交'),
    # topic/merchantinfo chapter actions (merchantinfo.wxml:299-368)
    'merchant.content.apply': ('Apply to host', '申请承接'),
    'merchant.content.submitNode': ('Set up node', '配置节点'),
    'merchant.content.applications': ('My hosting applications', '我的承接申请'),
    'merchant.content.reconcile': ('Refresh result', '刷新结果'),
    'merchant.content.retryOriginal': ('Retry', '重试'),
    # merchant/ledger/batch-detail empty title (index.wxml)
    # merchant/predict settle confirm (index.wxml:54-74, index.js:185-205)
    'merchantPredict.pick': ('This is the answer', '就是这个'),
    'merchantPredict.confirm.title %@': ('Publish the answer “%@”?', '公布答案「%@」？'),
    'merchantPredict.confirm.message': ('Players who chose it get rewards under your rules. A round can be published only once and cannot be changed afterwards.', '选对的人会按你配的规则拿到奖励。这一轮只能公布一次，公布后不能改。'),
    'merchantPredict.confirm.publish': ('Publish and settle', '公布并结算'),
    'merchantPredict.confirm.cancel': ('Not yet', '再想想'),
    # merchant/customer (index.js:725)
    'merchant.customers.batchTagAdded': ('Tag added', '标签已添加'),
    # merchant/decor 店铺地址 (index.wxml:376-378)
    'merchantDecor.location.title': ('Store address', '店铺地址'),
    'merchantDecor.location.choose': ('Choose the store location', '选择门店位置'),
    'merchantDecor.location.pinned': ('Location set', '已选择门店位置'),
    # club/detail 俱乐部设置 (index.wxml:725-760)
    'club.settings.toolsSection': ('Project tools', '项目工具'),
    'club.settings.publishTopic': ('Publish a topic', '发布主题'),
    'club.settings.aiDesign': ('AI planning', 'AI 策划'),
    'club.settings.membersSection': ('Members and permissions', '成员与权限'),
    'club.settings.members': ('Manage members', '成员管理'),
    'club.settings.pendingJoin %lld': ('%lld join requests', '%lld 条入会申请'),
    'merchant.engagement.segmentSaveFailed': ("Couldn't save the segment", '保存分群失败'),
    'merchant.content.noTaskGuide': ('No task guide yet', '暂无任务向导'),
    'merchant.gate.batch.notVisible': ('Settlement batch not visible', '结算批次不可见'),
    # merchant/aftercare/detail step-1 button
    'merchant.business.aftercare.continue': ('Continue', '继续'),
    # utils/withdraw-cs.js:9
    # club/badges create validation (pages/club/utils/club-badge.js:59-61)
    'clubBadge.validation.nameRequired': ('Enter a badge name', '请填写勋章名'),
    'clubBadge.validation.nameTooLong': ('Badge names can be up to 120 characters', '勋章名最多 120 个字'),
    'clubBadge.validation.descTooLong': ('Descriptions can be up to 255 characters', '说明最多 255 个字'),
    'cooperation.withdraw.detail': ('Add the support WeChat account; the amount is confirmed and handled offline.', '添加客服微信，确认金额后线下处理'),
}

# Overrides only: never added to Localizable.xcstrings when the key lives in another table.
O = {
    # publish/fabu bottom bar (pages/publish/fabu/index.wxml:925) — ProjectCloudDraftReceipt table
    'action.saveCloud': ('Save draft', '保存草稿'),
    # publish/fabu: a server draft also reads 下一步 (index.wxml:928) and opens the publish preview first
    'action.submitDraft': ('Next', '下一步'),
    # DesignR1Merchant table: merchant/apply step-4 button (index.wxml:297)
    'r1merchant.onboarding.submit': ('Submit application', '提交申请'),
    # MerchantCoopCenter table (coop-center/index.wxml)
    'merchantCoopCenter.official.error.title': ("Couldn't load official events", '官方活动加载失败'),
    'merchantCoopCenter.plaza.error.title': ("Couldn't load routes", '路线加载失败'),
    # ClubOpsJoinNotify table: club/notify (index.wxml:98), club/join-requests (index.js:41-46)
    'clubOpsJN.notify.processing': ('Delivering', '投递中'),
    'clubOpsJN.join.intro.pending %lld': ('%lld pending', '%lld 条待审'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def apply(path, strings, add_missing):
    changed = 0
    for key, (en, zh) in list(S.items()) + list(O.items()):
        entry = strings.get(key)
        if entry is None:
            if not add_missing or key in O:
                continue
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
            changed += 1
            continue
        locs = entry.setdefault('localizations', {})
        for lang, value in (('en', en), ('zh-Hans', zh)):
            cur = locs.get(lang)
            if cur and 'variations' in cur:
                continue  # keep plural/device variations untouched
            if (cur or {}).get('stringUnit', {}).get('value') != value:
                locs[lang] = unit(value)
                changed += 1
    return changed


def main():
    total = 0
    main_path = RES / 'Localizable.xcstrings'
    for path in [main_path] + sorted(p for p in RES.glob('*.fragment.json')) + sorted(p for p in RES.glob('*.xcstrings') if p != main_path):
        text = path.read_text(encoding='utf-8')
        if path != main_path and not any('"%s"' % k in text for k in list(S) + list(O)):
            continue
        catalog = json.loads(text)
        strings = catalog['strings'] if 'strings' in catalog else catalog  # some fragments are flat key maps
        n = apply(path, strings, path == main_path)
        if n:
            path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
            print(f'{path.name}: {n} values')
            total += n
    print(f'{total} values written')


if __name__ == '__main__':
    main()
