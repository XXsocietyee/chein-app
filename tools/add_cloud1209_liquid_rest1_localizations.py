#!/usr/bin/env python3
"""cloud-1209 liquid-rest1 lane (Liquid Dark pass): strings moved out of hard-coded literals.

Idempotent. Inserts only missing keys into Resources/Localizable.xcstrings, each next to its
sorted neighbour and in the catalog's own `"key" : value` layout, so the file is not rewritten.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans).
S = {
    # External HTML games index footer (ExternalGameReviewScreens.indexNotice); %1$@ bridge version, %2$@ bridge actions.
    'externalGame.index.notice %@ %@': (
        'HTML and JavaScript only. No native code is downloaded. Bridge %1$@ allows only %2$@. Monetization is NONE. '
        'A submission still pending is escalated after the server review window (default 3 days, reason REVIEW_TIMEOUT). '
        'A game that leaves the approved catalog is removed from this device on the next launch. '
        'A report stays open until the server marks it resolved.',
        '仅 HTML / JavaScript，不下载原生代码。桥接 %1$@ 只开放 %2$@。收费为 NONE。仍在待审核的提交会在服务器审核窗口后升级（默认 3 天，原因 REVIEW_TIMEOUT）。'
        '已从已通过目录下架的游戏会在下次启动时从本机删除。举报保持未处理，直到服务器标为已解决。'),
    # City voucher code page (VerificationCodeView): loading label while the live QR code is fetched.
    'verificationCode.voucher.loadingQR': ('Loading the QR code', '二维码加载中'),
}
def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh):
    if isinstance(en, dict):
        en_loc = {'variations': {'plural': {case: unit(value) for case, value in en.items()}}}
    else:
        en_loc = unit(en)
    return {'extractionState': 'manual', 'localizations': {'en': en_loc, 'zh-Hans': unit(zh)}}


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
        en, zh = S[key]
        # Insert before the first existing key that sorts after this one (keeps the diff local).
        after = next((k for k in order if k > key), None)
        new = block(key, entry(en, zh))
        if after is None:
            marker = '\n  },\n  "version"'
            index = text.rindex(marker)
            text = text[:index] + ',\n' + new + text[index:]
        else:
            quoted = '\n    ' + json.dumps(after, ensure_ascii=False)
            index = text.find(quoted + ' : {')
            if index < 0:
                index = text.index(quoted + ': {')
            text = text[:index] + '\n' + new + ',' + text[index:]
        order.append(key)
        order.sort()
        existing[key] = True
        added += 1
    json.loads(text)
    CATALOG.write_text(text, encoding='utf-8')
    print(f'{added} liquid-rest1 strings added ({len(S)} defined)')


if __name__ == '__main__':
    main()
