#!/usr/bin/env python3
"""cloud-1211 lane vf-merchant: catalog keys for the visual-fidelity pass (mini-program merchant-light pages → native
merchant workbench, apply, ledger, aftercare, predict, reviews, marketing, relation and city-node screens). zh-Hans is
copied verbatim from the mini-program (chengyinhub-xcx).

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before the existing
`walking.accuracy` key (not at the end of the file, where parallel lanes append), so the rest of the catalog keeps
its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    "vfMerchant.apply.namePlaceholder": ("Brand name", "品牌名称", "Merchant apply step 1: placeholder in the store name field (MP pages/merchant/apply/index.wxml:117)"),
    "vfMerchant.apply.phonePlaceholder": ("11-digit mobile number", "11位手机号", "Merchant apply step 1: placeholder in the contact phone field (MP pages/merchant/apply/index.wxml:130)"),
    "vfMerchant.apply.businessTime": ("Business hours", "经营时间", "Merchant apply step 2: label above the business hours picker row (MP pages/merchant/apply/index.wxml:145)"),
    "vfMerchant.apply.license": ("Business license", "营业执照", "Merchant apply step 3: label beside the business license upload box (MP pages/merchant/apply/index.wxml:166)"),
    "vfMerchant.apply.statusHeader": ("Merchant application", "商家入驻申请", "Merchant apply status mode: section label above the application status card (MP pages/merchant/apply/index.wxml:84)"),
    "vfMerchant.apply.realNamePlaceholder": ("As shown on your ID", "与身份证一致", "Merchant apply step 4, owner's real name: placeholder in the legal name field (MP pages/merchant/apply/index.wxml:229)"),
    "vfMerchant.apply.idCardPlaceholder": ("18 characters", "18 位", "Merchant apply step 4, owner's real name: placeholder in the resident ID number field (MP pages/merchant/apply/index.wxml:236)"),
    "vfMerchant.batch.copySuffix": ("· Copy", "· 复制", "Ledger batch detail: suffix after the payment voucher number in the 打款凭证 row; tapping the row copies the number (MP pages/merchant/ledger/batch-detail/index.wxml:17 \"{{payVoucherNo}} · 复制\")."),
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
        anchor = '\n    "walking.accuracy"'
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
    print(f'{len(missing)} vf-merchant strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
