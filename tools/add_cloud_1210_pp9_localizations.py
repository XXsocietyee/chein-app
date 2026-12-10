#!/usr/bin/env python3
"""cloud-1210 lane pp9: catalog keys for the page-structure parity pass (mini-program structure, Liquid Dark look)
over the coupon, invoice, free-explore, participation and invite pages. zh-Hans copied verbatim from the
mini-program (XXsocietyee/chengyin master, chengyinhub-xcx/subpackageMember/**).

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text just before an existing key (not at the
end of the file, where parallel lanes append), so the rest of the catalog keeps its exact formatting. Count keys get
an English plural variation (one/other).
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment, en singular for %lld plural keys or None)
S = {
    'pp9.couponQr.signInPending': ("Let's confirm it's you. Sign in and try again.", '登录状态待确认，请登录后重试', 'Coupon code sheet (AccountCollectionCouponDetailView): signed-out state title, from scene-qr-coupon requireOwner', None),
    'pp9.couponQr.codeUnopenable': ("This code can't be opened", '这个核销码无法打开', 'Coupon code sheet (AccountCollectionCouponDetailView): missing coupon id state title, followed by Back', None),
    'pp9.couponQr.pollNotSynced': ("Redemption status hasn't synced yet", '核销状态暂未同步', 'Coupon code sheet (AccountCollectionCouponDetailView): inline note under a live code when status polling slips', None),
    'pp9.couponQr.checkingStatus': ('Checking this coupon…', '正在确认券状态', 'Coupon code sheet (AccountCollectionCouponDetailView): title when the coupon status is unknown, with Retry', None),
    'pp9.couponQr.issueTimedOut': ('The code took too long. Get a new one.', '二维码生成超时，请重新获取', 'Coupon code sheet (AccountCollectionCouponDetailView): error when the QR code issue timed out', None),
    'pp9.couponQr.statusUnconfirmed': ("Can't confirm this coupon right now. Try again soon.", '券状态暂时无法确认，请稍后重试', "Coupon code sheet (AccountCollectionCouponDetailView): error when the coupon status can't be parsed", None),
    'pp9.coupon.loadFailed': ("Couldn't load coupons", '优惠券加载失败', 'Published coupons (coupon/coupon): load-failure state title; also CouponListFailureCopy.title', None),
    'pp9.coupon.serviceError': ('Something went wrong on our side. Try again later.', '服务返回异常，请稍后再试', 'Published coupons: load-failure detail when the service reply is malformed/server error (CouponListFailureCopy.detail)', None),
    'pp9.coupon.validityChina': ('Valid dates (China time)', '有效期（北京时间）', 'Coupon detail sheet: header of the validity card (start/end rows)', None),
    'pp9.coupon.remain': ('Left', '剩余', 'Coupon detail sheet: remaining stock row label (value is a number or an em dash)', None),
    'pp9.couponInfo.quantity': ('Quantity', '投放数', 'Create coupon form: label above the quantity field', None),
    'pp9.couponInfo.quantityPlaceholder': ('How many to issue', '请输入投放数量', 'Create coupon form: quantity field placeholder', None),
    'pp9.couponInfo.descriptionPlaceholder': ('Describe your coupon', '请输入优惠券说明', 'Create coupon form: description field placeholder', None),
    'pp9.couponInfo.startPlaceholder': ('Start date', '开始日期', 'Create coupon form: validity field, shown until a start time is picked', None),
    'pp9.couponInfo.endPlaceholder': ('End date', '结束日期', 'Create coupon form: validity field, shown until an end time is picked', None),
    'pp9.couponRange.title': ('Pick coupon dates', '选择优惠券有效期', 'Coupon validity range sheet: navigation title', None),
    'pp9.participation.untitled': ('Activity details pending', '活动信息待补充', 'My participation list/detail: record whose topic/activity has no name (mycanyu.js sourceName fallback)', None),
    'pp9.participation.cancel': ('Cancel participation', '取消参与', 'Participation detail bottom CTA: opens the order screen to cancel (participation-detail wxml)', None),
    'pp9.freeExplore.refresh': ('Refresh', '刷新', 'Free exploration bundle page: secondary button at the top that reloads the bundle (free-explore/index.wxml)', None),
    'pp9.freeExplore.usedMerchants': ("Merchants you've visited", '已使用的商家', 'Free exploration bundle page: section header over the merchant review buttons for fulfilled merchants', None),
    'pp9.freeExplore.viewRefundQuote': ('See refundable amount', '查看可退金额', 'Free exploration bundle page: secondary button that reads the refund quote (read only)', None),
    'pp9.freeExplore.quoteFailed': ("Couldn't load the refundable amount", '可退金额加载失败', 'Free exploration bundle page: inline error under the refundable-amount button', None),
}


def entry(en, zh, comment, one):
    if one is None:
        en_unit = {'stringUnit': {'state': 'translated', 'value': en}}
    else:
        en_unit = {'variations': {'plural': {
            'one': {'stringUnit': {'state': 'translated', 'value': one}},
            'other': {'stringUnit': {'state': 'translated', 'value': en}},
        }}}
    return {
        'comment': comment,
        'extractionState': 'manual',
        'localizations': {
            'en': en_unit,
            'zh-Hans': {'stringUnit': {'state': 'translated', 'value': zh}},
        },
    }


def main():
    text = CATALOG.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    missing = [k for k in S if k not in strings]
    if missing:
        anchor = '\n    "pages.crop.back"'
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
    print(f'{len(missing)} pp9 strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
