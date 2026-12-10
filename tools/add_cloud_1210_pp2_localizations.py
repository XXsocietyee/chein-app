#!/usr/bin/env python3
"""cloud-1210 lane pp2: catalog keys for the club pages whose native structure now follows the mini-program
(pages/club/{create,edit,detail,customers,customer-detail,settlement,notify,enroll,event-ops,governance,roles,
group-code,join-requests}). zh-Hans is copied verbatim from chengyinhub-xcx; English follows TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before the existing
`club.preferences` key (not at the end of the file, where parallel lanes append), so the rest of the
catalog keeps its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    'club.pp2.detail.joinRejectedReason %@': ('Application not approved: %@', '申请未通过：%@', "Club detail header: declined join request with the host's reason (MP wxml:82 「申请未通过：{{reason}}」); %@ is the server reason, verbatim. Replaces a locale.pick literal."),
    'club.pp2.enroll.checkingPermission': ('Checking who can view the roster', '正在确认报名名册查看权限', 'club sign-up roster, skeleton label while the viewing permission is checked (MP enroll wxml:10 loading-label)'),
    'club.pp2.eventOps.hostTip': ('Host tips', '主持小费', 'Event ops (活动运营) 本场管理 card: row title, above 取消本场 (MP event-ops wxml:40). Same words as clubOpsEvent.hostTip.title, re-keyed because ClubOpsEventView keys named clubOpsEvent.* must live in the ClubOpsEvent table.'),
    'club.pp2.eventOps.hostTipUnavailable': ('Not available yet', '暂不可开通', 'Event ops 本场管理 card: trailing value of the 主持小费 row (MP event-ops wxml:41).'),
    'club.pp2.eventOps.topicsFailed': ('Couldn’t load the topics you can schedule', '可开场主题加载失败', 'Event ops 重复方式 section: inline error when the schedulable-topics read fails, next to a Retry button (MP event-ops wxml:181).'),
    'club.pp2.governance.duration': ('Choose a ban term', '选择期限', 'Club governance 对成员执行 card: title (and search placeholder) of the ban-term picker sheet, 7/30/90 days (MP governance wxml:150 cy-sheet title).'),
    'club.pp2.notify.permissionUnavailable': ('Notification permissions aren’t available right now', '通知权限暂时不可用', 'club notify audience card, error sub line when the permission read fails without a server sentence (MP notify/index.js successStatusAbnormal fallback)'),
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
        anchor = '\n    "club.preferences"'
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
    print(f'{len(missing)} pp2 strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
