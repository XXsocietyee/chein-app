#!/usr/bin/env python3
"""cloud-1209 liquid-commerce: Liquid Dark pass over orders, tickets, wallet, coupons, invoices and member pages.

Idempotent. Inserts each missing key as text in Xcode's layout before the first key that sorts after it, so the
catalog's existing bytes do not move (re-serialising the whole file would reformat thousands of lines).
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    "coupon.safety.capabilities.fail": ("SponsoredRewardCapabilities: something is on without approval", "SponsoredRewardCapabilities：存在未授权开启项"),
    "coupon.safety.capabilities.ok": ("SponsoredRewardCapabilities: off by default (fail-closed) verified", "SponsoredRewardCapabilities：默认关闭（Fail-Closed）已核验"),
    "coupon.safety.empty": ("No coupon or sponsored pool safety checks yet", "暂无卡券与赞助奖池安全检查项"),
    "coupon.safety.frozen.fail": ("Frozen coupon protection: FROZEN lock or replay-safe readback off", "冻结券回读保护：FROZEN 锁定或防重放回读未启用"),
    "coupon.safety.frozen.ok": ("Frozen coupon protection: FROZEN lock and replay-safe readback on", "冻结券回读保护：FROZEN 锁定与防重放回读已启用"),
    "coupon.safety.journey.fail": ("w2-05 coupon runtime: read-only readback or redeem status check not ready", "w2-05 卡券运行态：只读回读或核销状态核验未就绪"),
    "coupon.safety.journey.ok": ("w2-05 coupon runtime: read-only readback and redeem status check ready", "w2-05 卡券运行态：只读回读与核销状态核验已就绪"),
    "coupon.safety.overall.fail": ("Overall: some coupon or sponsored pool safeguards are not on (%1$lld/%2$lld)", "整体状态：存在未生效的卡券或赞助奖池安全围栏（%1$lld/%2$lld）"),
    "coupon.safety.overall.ok": ("Overall: all four coupon and sponsored pool safeguards are on (%1$lld/%2$lld)", "整体状态：卡券与赞助奖池四大安全围栏全部生效（%1$lld/%2$lld）"),
    "coupon.safety.pool.fail": ("G-W07 pool disclosure: sponsor or non-cash notice missing", "G-W07 奖池披露：赞助主体或非现金声明缺失"),
    "coupon.safety.pool.ok": ("G-W07 pool disclosure: sponsor, validity and non-cash notice all present", "G-W07 奖池披露：赞助主体、有效期与非现金声明已齐备"),
    "coupon.safety.row.active": ("Active", "已生效"),
    "coupon.safety.row.capabilities.summary": ("Unreviewed sponsored pool claim and redeem writes stay off by default and never send a network write", "未审阅的赞助奖池申领与核销写接口默认全部关闭，不触发任何网络写请求"),
    "coupon.safety.row.capabilities.title": ("SponsoredRewardCapabilities off by default", "SponsoredRewardCapabilities 默认关闭围栏"),
    "coupon.safety.row.evidence %@": ("Evidence: %@", "核验凭据：%@"),
    "coupon.safety.row.frozen.evidence": ("No resubmits while FROZEN · readback only", "FROZEN 状态禁止重复提交 · 仅提供重新回读"),
    "coupon.safety.row.frozen.summary": ("Coupons that are FROZEN or have an unknown network result lock their actions at once; only a read-only server refresh is allowed", "处于 FROZEN 或网络结果未知的券码立即锁定操作按钮，仅允许服务端只读刷新核对"),
    "coupon.safety.row.frozen.title": ("Frozen and unknown-result coupon protection", "冻结券与未知结果回读保护"),
    "coupon.safety.row.journey.evidence": ("couponRuntime.readOnlyConfirm mounted · no locally made redemption receipts", "couponRuntime.readOnlyConfirm 已挂载 · 禁止本地自造核销回执"),
    "coupon.safety.row.journey.summary": ("Coupon lists, details, redeem codes and status readback follow the server exactly; no local redemption is ever faked", "卡券列表、详情、核销码展示与状态回读严格遵循服务端事实，不伪造本地核销成功"),
    "coupon.safety.row.journey.title": ("w2-05 coupon runtime read-only check", "w2-05 卡券运行态只读核验链路"),
    "coupon.safety.row.needsFix": ("Needs fix", "待修复"),
    "coupon.safety.row.pool.evidence": ("Sponsor and validity present · non-cash notice always shown", "赞助方与有效期齐备 · 非现金声明已固定展示"),
    "coupon.safety.row.pool.summary": ("Shows the sponsor, pool balance, usage threshold, validity and the non-cash notice in full", "完整展示赞助商主体、奖池余量、使用门槛、有效期与非现金兑换声明"),
    "coupon.safety.row.pool.title": ("G-W07 sponsored pool disclosure", "G-W07 赞助奖池透明披露"),
    "coupon.safety.title": ("Coupon & sponsored pool safety check", "卡券运行态与赞助奖池安全审计"),
    "invoice.apply.issuerUnconfigured": ("Issuer not configured", "待配置开票主体"),
    "invoice.order.registrationFallback": ("Registration order", "报名订单"),
    "invoice.title.namePlaceholder": ("Enter the title", "输入抬头名称"),
    "invoice.title.taxPlaceholder": ("Enter the tax ID", "输入税号"),
    "member.attributes.archetype": ("Archetype", "原型"),
    "member.attributes.axpProgress": ("AXP progress", "AXP 进度"),
    "member.attributes.empty": ("No attributes yet", "六维暂未生成"),
    "member.attributes.equip": ("Equip", "佩戴"),
    "member.attributes.equipTitle.a11y %@": ("Equip title: %@", "佩戴称号：%@"),
    "member.attributes.header": ("Six attributes", "城瘾六维"),
    "member.attributes.nextUnlock": ("Next unlock", "下一个解锁"),
    "member.attributes.refresh": ("Refresh attributes", "刷新六维"),
    "member.attributes.title": ("Title", "称号"),
    "member.attributes.titleNone": ("None", "未佩戴"),
    "member.attributes.todayAxp": ("Today AXP / soft cap", "今日 AXP / 软上限"),
    "member.attributes.unavailable %@": ("Attributes unavailable: %@", "六维暂不可用：%@"),
    "member.attributes.unequip": ("Unequip", "卸下"),
    "member.attributes.unequipTitle.a11y %@": ("Unequip title: %@", "卸下称号：%@"),
    "member.report.viewAllMine": ("View all my reports", "查看我的全部举报"),
    "member.score.detail.openRoundScore": ("Open this round’s score", "打开本局计分"),
    "memberPopup.bundleSwapConfirmSheet.confirm": ("OK", "确定"),
    "memberTemplate.failed.network": ("The network failed, so this play’s details didn’t load.", "网络异常，玩法详情加载失败。"),
    "memberTemplate.failed.retry": ("This play’s details didn’t load. Try again.", "玩法详情加载失败，请重试。"),
    "memberTemplate.notice.viewOnly": ("This personal template is view only. Choose a play under Games in the template square. Save your own copy to see the full setup.", "此个人模板仅供查看，请到模板广场的“游戏”中选用玩法；保存为自己的副本后可查看完整配置。"),
    "ticketPass.allTickets": ("All tickets", "全部票券"),
    "ticketPass.detailsAndChanges": ("Ticket details and changes", "票券详情与退改"),
    "ticketPass.switchTicket": ("Switch ticket", "切换票券"),
    "wallet.loadAnnouncement.updated": ("Wallet figures updated", "钱包数据已更新"),
}

KEY_LINE = re.compile(r'^    ("(?:[^"\\]|\\.)*") ?: \{$')


def block(key, en, zh):
    def unit(lang, value):
        return (f'        {json.dumps(lang)} : {{\n          "stringUnit" : {{\n            "state" : "translated",\n'
                f'            "value" : {json.dumps(value, ensure_ascii=False)}\n          }}\n        }}')
    return (f'    {json.dumps(key, ensure_ascii=False)} : {{\n      "extractionState" : "manual",\n      "localizations" : {{\n'
            f'{unit("en", en)},\n{unit("zh-Hans", zh)}\n      }}\n    }},\n')


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    lines = text.splitlines(keepends=True)
    added = 0
    for key, (en, zh) in S.items():
        if key in existing:
            continue
        at = None
        for i, line in enumerate(lines):
            m = KEY_LINE.match(line.rstrip('\n'))
            # Only top-level catalog keys count; a nested "localizations" line can sit at the same indent.
            if m and json.loads(m.group(1)) in existing and json.loads(m.group(1)).lower() > key.lower():
                at = i
                break
        if at is None:
            raise SystemExit(f'no insertion point for {key}')
        lines.insert(at, block(key, en, zh))
        added += 1
    out = ''.join(lines)
    json.loads(out)
    path.write_text(out, encoding='utf-8')
    print(f'{added} cloud-1209 liquid-commerce strings added')


if __name__ == '__main__':
    main()
