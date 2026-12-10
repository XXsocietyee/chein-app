#!/usr/bin/env python3
"""cloud-1210 lane pp4: catalog keys for the merchant page-structure parity pass (mini-program pages/merchant/*).
zh-Hans copied verbatim from chengyinhub-xcx; English per TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before the existing
merchant.* keys (not at the end of the file, where parallel lanes append), so the rest of the catalog keeps its exact
formatting (a full json.dumps would rewrite ~1.8k lines that use Xcode's `" : "` separator).
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    "merchant.customers.manage": ("Manage", "管理", "Customer list: the 管理 menu button next to 筛选 (pages/merchant/customer/index.wxml)"),
    "merchant.customers.batchSelect": ("Tag in bulk", "批量标签", "Customer list 管理 menu: start picking customers to tag together"),
    "merchant.customers.batchCancel": ("Cancel bulk", "取消批量", "Customer list: leave bulk-tag picking mode"),
    "merchant.customerFilters.segment": ("Customer type", "客户类型", "Customer filter sheet: first group header (全部 / 回头客 / 新客 / 有备注)"),
    "merchant.onboarding.wizardMeta": ("Merchant sign-up", "商家入驻", "Merchant application wizard head, left meta label (apply/index.wxml:8)"),
    "merchant.onboarding.stepCount %lld %lld": ("%1$lld / %2$lld", "%1$lld / %2$lld", "Merchant application wizard head, current step / step count"),
    "merchant.onboarding.headline.1": ("First, meet your store", "先认识你的店", "Merchant application step 1 headline"),
    "merchant.onboarding.headline.2": ("Show players how to find you", "告诉大家怎样找到你", "Merchant application step 2 headline"),
    "merchant.onboarding.headline.3": ("Add what review needs", "补齐审核需要的资料", "Merchant application step 3 headline"),
    "merchant.onboarding.headline.identity": ("Owner's real name", "经营者实名", "Merchant application identity step headline"),
    "merchant.onboarding.headline.review": ("Check your application", "确认这份入驻信息", "Merchant application review step headline"),
    "merchant.onboarding.hoursPlaceholder": ("Tap to set days and hours", "点击设置营业日与时段", "Merchant application business hours row placeholder"),
    "merchant.onboarding.descriptionPlaceholder": ("Tell people about your brand, signature products or services.", "介绍你的品牌、特色产品或服务，让用户快速了解你。", "Merchant application store intro field placeholder"),
    "merchantCoop.decor.reload": ("Reload", "重新载入", "Brand center / hosting settings load-failure retry button (MP cy-error retry=\"重新载入\")."),
    "merchantCoop.aiNpc.intro.back": ("Back", "上一步", "AI store character first-visit intro card: VoiceOver label of the round back button that returns to the previous step."),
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
        anchor = '\n    "merchant.acceptedProject.boundary"'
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
    print(f'{len(missing)} pp4 strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
