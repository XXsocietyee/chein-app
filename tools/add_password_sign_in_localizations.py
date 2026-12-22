#!/usr/bin/env python3
"""Password sign-in (chengyin docs/api/password-sign-in.md): catalog keys of the phone number page.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just after `auth.password`, so the rest of
the catalog keeps its exact formatting. The Settings page is in CheinUI, which keeps its words in Swift (`CheinCopy`).
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans); a pair in the English place is (one, other).
S = {
    'auth.password.accountDeleted': ('This account was deleted', '账号已删除'),
    'auth.password.accountFrozen': ('This account is frozen', '账号已被冻结'),
    'auth.password.hide': ('Hide Password', '隐藏密码'),
    'auth.password.incorrect': ('Incorrect phone number or password', '手机号或密码错误'),
    'auth.password.locked': ('Too many attempts. Try again later.', '尝试次数过多，请稍后重试'),
    'auth.password.lockedMinutes %lld': (('Too many attempts. Try again in %lld minute.', 'Too many attempts. Try again in %lld minutes.'),
                                         '尝试次数过多，请 %lld 分钟后重试'),
    'auth.password.show': ('Show Password', '显示密码'),
    'auth.password.unavailable': ('Password sign-in is unavailable. Use a code.', '密码登录暂不可用，请使用验证码'),
    'auth.password.useCode': ('Code Sign-In', '验证码登录'),
    'auth.password.usePassword': ('Password Sign-In', '密码登录'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh):
    if isinstance(en, tuple):
        english = {'variations': {'plural': {'one': unit(en[0]), 'other': unit(en[1])}}}
    else:
        english = unit(en)
    return {'extractionState': 'manual', 'localizations': {'en': english, 'zh-Hans': unit(zh)}}


def main():
    text = CATALOG.read_text(encoding='utf-8')
    strings = json.loads(text)['strings']
    missing = [key for key in S if key not in strings]
    if missing:
        start = text.index('\n    "auth.password": {')
        at = text.index('\n    },', start) + len('\n    },')
        blocks = []
        for key in missing:
            body = json.dumps(entry(*S[key]), ensure_ascii=False, indent=2).replace('\n', '\n    ')
            blocks.append(f'\n    {json.dumps(key, ensure_ascii=False)}: {body},')
        text = text[:at] + ''.join(blocks) + text[at:]
        json.loads(text)
        CATALOG.write_text(text, encoding='utf-8')
    print(f'{len(missing)} password sign-in strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
