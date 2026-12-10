#!/usr/bin/env python3
"""cloud-1210 lane pp8 (page structure parity with the mini-program): catalog keys for the copy the pp8 pages added.
zh-Hans is copied verbatim from chengyinhub-xcx (XXsocietyee/chengyin master); English follows TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before the existing
`profile.about.joinDate` key (sorted position for `pp8.*`), so the rest of the catalog keeps its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    'pp8.userinfo.more': ('More actions', '打开更多操作', "VoiceOver name of the ··· circle button beside 关注 on another player's public profile (MP cy/profile aria-label); opens 分享主页 / 举报"),
    'pp8.wallet.action.detail': ('Details', '明细', 'Round quick action under the account-earnings balance (MP scene-asset-earnings ae-action 明细); opens Income details'),
    'pp8.wallet.source.invite': ('Invite reward', '邀请奖励', "Income source tag on a This month's income row (MP earnings-view SOURCE eventType 5)"),
    'pp8.wallet.source.other': ('Other income', '其他收入', "Income source tag on a This month's income row when the source is not one of the known kinds (MP earnings-view OTHER)"),
    'pp8.wallet.source.refund': ('Returned withdrawal', '提现退回', "Income source tag on a This month's income row: a withdrawal sent back to the balance (MP earnings-view SOURCE eventType 4)"),
    'pp8.wallet.source.topic': ('Topic sales', '主题售卖', "Income source tag on a This month's income row (MP earnings-view SOURCE eventType 1)"),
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
    missing = [k for k in sorted(S) if k not in strings]
    if missing:
        anchor = '\n    "profile.about.joinDate"'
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
    print(f'{len(missing)} pp8 strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
