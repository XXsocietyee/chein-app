#!/usr/bin/env python3
"""cloud-1211 lane vf-clubs: catalog keys for the club pages' visual-fidelity pass against the mini-program
(pages/club/{detail,enroll,event-ops,governance,topic-story}). zh-Hans is copied verbatim from chengyinhub-xcx;
English follows TRANSLATION.md.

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
    'club.vf.detail.publishLink': ('Publish', '发布', 'Club detail 活动 tab: the 「发布 +」 text link at the right of the section head that publishes a topic (MP detail wxml:208-209).'),
    'club.vf.enroll.deadline %@': ('Closes %@', '截止 %@', 'Club enrollment roster, expanded team summary line, optional last part; %@ = signup deadline date text (MP enroll wxml:54).'),
    'club.vf.enroll.paid %lld': ('%lld paid', '已支付 %lld 人', "Club enrollment roster, expanded team summary line, first part; %lld = paid registrants (MP enroll wxml:53). Joined with ' · '."),
    'club.vf.enroll.refundable %lld': ('%lld refundable', '可退款 %lld 人', 'Club enrollment roster, expanded team summary line, second part; %lld = refundable registrants (MP enroll wxml:53).'),
    'club.vf.eventOps.rosterCheckinOnly': ('Check-in role only', '仅核销权限可见', 'Club event-ops page, 本场管理 card: value of the 本场名册 row when the roster is not on this page (MP event-ops wxml:36).'),
    'club.vf.governance.appealNote': ("If your appeal is upheld, you're unbanned and can rejoin.", '申诉通过后解封，需重新入会', 'Club governance page (appeal mode): action note under the current ban, above the appeal button (MP governance wxml:54 .action-note).'),
    'club.vf.story.answerNone': ('No answer set for this one', '这道题没有配答案', 'Club topic-story answer sheet: shown in the 答案 block when the node has no answer (MP topic-story wxml:128).'),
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
    print(f'{len(missing)} vf-clubs strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
