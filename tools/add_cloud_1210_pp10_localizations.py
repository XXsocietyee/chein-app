#!/usr/bin/env python3
"""cloud-1210 lane pp10: catalog keys for the page-structure parity pass (order list/detail, ticket wallet, template
shelf, orient score, points rank, withdrawal support popup, badge wall). zh-Hans copied from the mini-program
(chengyinhub-xcx, master); English per TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before an existing mid-file key
(not at the end of the file, where parallel lanes append), so the rest of the catalog keeps its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    "pp10.templateMine.type": ("Node play", "节点玩法", "Type tag at the top of a node-play card in 我的项目 › 模板 (MP myproject mp-type)"),
    "pp10.templateMine.auditLabel %@": ("View the review record for %@", "查看%@的审核记录", "VoiceOver label of the 审核记录 button on a node-play card; %@ is the template title"),
    "pp10.templateMine.deleteLabel %@": ("Delete %@", "删除%@", "VoiceOver label of the 删除 button on a node-play card; %@ is the template title"),
    "pp10.orientScore.reread": ("Reload", "重新读取", "Button on the orient score empty / signed-out state that reads the round score again"),
    "pp10.orderinfo.when": ("Date and time", "日期与时间", "Order detail (MP 订单明细) row label and hero line: the session / route date and time"),
    "pp10.orderinfo.chapter %lld": ("Chapter %lld", "章节 %lld", "Order detail 权益明细 row when the chapter has no name; %lld is the chapter id (MP '章节 ' + chapterId)"),
    "pp10.orderinfo.refundPolicy.default": ("Once paid, the order's refund deadline decides whether it can go back to the original payment method.", "支付成功后将按订单退款截止时间判断是否可原路退款。", "Order detail 退款与客服 card: default refund rule when the server sends no deadline"),
    "pp10.orderinfo.refundPolicy.free": ("This order was free. Questions about your booking? Contact support.", "本单未收取费用。如需咨询报名安排，请联系客服。", "Order detail 报名与客服 card: extra line for a free order"),
    "pp10.points.rank.title": ("Overall points rank", "总积分排名", "Profile achievements card: label of the overall points rank row (MP cy/profile pc-rank-title)."),
    "pp10.points.rank.reopen": ("Please reopen Chein.", "请重新进入城瘾", "Profile points rank card: subtitle under 登录未成功 when the rank read returns 401 (MP cy/profile sub)."),
    "pp10.withdraw.cs.title": ("Contact support to withdraw", "联系平台客服提现", "Withdrawal page: title of the popup opened by Contact support to withdraw (MP utils/withdraw-cs)."),
    "pp10.withdraw.cs.tip": ("Confirm the amount with support in chat. Chein doesn't pay out directly.", "请在小程序客服会话里确认金额。平台不直接打款。", "Withdrawal popup body: withdrawals are handled by platform support; the platform does not pay out directly."),
    "pp10.withdraw.cs.contact": ("Contact support", "联系客服", "Withdrawal popup: link that opens the platform support contact page."),
    "pp10.withdraw.cs.gotIt": ("Got it", "知道了", "Withdrawal popup: closes the popup."),
    "pp10.badgeWall.notLit": ("Not lit", "未点亮", "Badge detail sheet (MP badge-wall bw-sheet 获得时间 value): a locked badge has no earned day yet."),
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
        anchor = '\n    "playx.phase.paused"'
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
    print(f'{len(missing)} pp10 strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
