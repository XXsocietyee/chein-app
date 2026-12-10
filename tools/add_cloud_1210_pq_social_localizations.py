#!/usr/bin/env python3
"""cloud-1210 lane pq-social: catalog keys for the second page-structure pass on the registration checkout
(pages/activity/baoming/baoming 优惠码), the message list and the chat (subpackageB/pages/im/chat 生成时记录 sheet,
城瘾小助手 notice expand/collapse). zh-Hans is copied verbatim from chengyinhub-xcx; English follows TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before the existing
`messaging.title` key (not at the end of the file, where parallel lanes append), so the rest of the catalog keeps
its exact formatting. Also re-words `im.full.reviewResult` to the MP button text 查看生成时记录.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    "pqsocial.registration.promo.applied %@": ("%@ applied", "%@ 已生效", "Checkout (baoming) 优惠码: applied-code row title; %@ is the promo code (MP pm-applied__t)"),
    "pqsocial.registration.promo.deducted %@": ("%@ off", "已减免 %@", "Checkout (baoming) 优惠码: applied-code saving line; %@ is the deducted amount with currency (MP promoSuccessText)"),
    "pqsocial.registration.promo.fixedPrice %@": ("Fixed price %@", "一口价 %@", "Checkout (baoming) 优惠码: applied fixed-price code line; %@ is the amount to pay with currency (MP promoSuccessText)"),
    "pqsocial.registration.promo.clear": ("Remove promo code", "清除优惠码", "Checkout (baoming) 优惠码: VoiceOver label of the clear button on the applied-code row (MP pm-applied__x aria-label)"),
    "pqsocial.registration.promo.network": ("Network error. Please try again.", "网络异常，请重试", "Checkout (baoming) 优惠码: error under the field when the quote request failed (MP promoCodeError)"),
    "pqsocial.chat.record.title": ("Record at creation", "生成时记录", "Chat: title of the sheet showing what a system review notice recorded when it was generated (MP cy-sheet title)"),
    "pqsocial.chat.notice.expandHint": ("Tap to read the full notice", "轻点展开全文", "Chat (城瘾小助手): VoiceOver hint on a notice clamped to three lines"),
    "pqsocial.chat.notice.collapseHint": ("Tap to collapse", "轻点收起", "Chat (城瘾小助手): VoiceOver hint on an expanded notice"),
}

# key: ((old en, new en), (old zh, new zh))
UPDATE = {
    "im.full.reviewResult": (("View review result", "View record at creation"), ("查看处理结果", "查看生成时记录")),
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
        anchor = '\n    "messaging.title"'
        at = text.find(anchor)
        assert at > 0, 'anchor key not found'
        blocks = []
        for key in missing:
            body = json.dumps(entry(*S[key]), ensure_ascii=False, indent=2)
            body = '\n'.join('    ' + line for line in body.splitlines()).lstrip()
            blocks.append(f'    {json.dumps(key, ensure_ascii=False)}: {body}')
        text = text[:at] + '\n' + ',\n'.join(blocks) + ',' + text[at:]
    updated = 0
    for key, pairs in UPDATE.items():
        start = text.find('\n    ' + json.dumps(key, ensure_ascii=False) + ':')
        assert start > 0, key
        end = text.find('\n    "', start + 1)
        block = text[start:end]
        new = block
        for old, value in pairs:
            new = new.replace('"value" : ' + json.dumps(old, ensure_ascii=False), '"value" : ' + json.dumps(value, ensure_ascii=False))
            new = new.replace('"value": ' + json.dumps(old, ensure_ascii=False), '"value": ' + json.dumps(value, ensure_ascii=False))
        if new != block:
            text = text[:start] + new + text[end:]
            updated += 1
    json.loads(text)  # still valid
    CATALOG.write_text(text, encoding='utf-8')
    print(f'{len(missing)} pq-social strings added ({len(S)} total), {updated} updated')


if __name__ == '__main__':
    main()
