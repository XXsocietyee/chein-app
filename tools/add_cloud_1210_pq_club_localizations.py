#!/usr/bin/env python3
"""cloud-1210 lane pq-club: catalog keys for the second club parity pass (pages/club/{apply,badges,create,detail,edit,
governance,group-code,join-requests,roles,topic-detail}). zh-Hans is copied verbatim from chengyinhub-xcx; English
follows TRANSLATION.md.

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
    'club.pqClub.detail.quit': ('Leave', '退出', 'Club detail header: quiet text link at the right end of the join-policy row for a joined member (MP detail wxml:79 profile-quit 退出). Opens the leave-club confirmation.'),
    'club.pqClub.dissolve.blockersCopy': ('These money records stay even if the original partnership or topic is hidden. Settle each one; once the system confirms they’re final, you can dissolve the club.', '这些资金事实即使原合作或主题已隐藏也会保留。逐笔处理、系统确认终态后才能解散。', 'Dissolve club pop-up (解散前待处理): lead sentence above the unresolved deposit/settlement rows (MP scene-club-edit wxml:213).'),
    'club.pqClub.topicSettings.coopLabel': ('Merchant partnerships', '开放商家对接', 'Club topic 更多 sheet: small group label above the 开放商家承接 switch (MP topic-detail wxml:504 tset-label).'),
    'club.pqClub.topicSettings.denied': ('You can’t view this topic’s settings right now', '暂时不能查看主题设置', 'Club topic 更多 sheet: shown instead of the settings switches when the viewer has no permission (MP topic-detail wxml:472).'),
    'club.pqClub.topicSettings.failed': ('Couldn’t load the topic settings', '主题设置获取失败', 'Club topic 更多 sheet: error title above a Retry button when the settings read fails (MP topic-detail wxml:473).'),
    'club.pqClub.topicSettings.loading': ('Loading topic settings', '正在读取主题设置', 'Club topic 更多 sheet: VoiceOver label of the skeleton while the settings load (MP topic-detail wxml:471 cy-skeleton).'),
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
    print(f'{len(missing)} pq-club strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
