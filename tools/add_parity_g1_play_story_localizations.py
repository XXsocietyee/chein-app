#!/usr/bin/env python3
"""parity/g1-play-story strings (docs/parity-g1/play-story.md). MP-verbatim zh-Hans. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # subpackageMember/orient-score/index.wxml:42, 89, 108; index.js:269
    'orientScore.disputeDeadline %@': ('Dispute deadline: %@', '争议提交截止时间：%@'),
    'orientScore.refresh': ('Refresh score', '刷新计分'),
    'orientScore.review.reasonInvalid': ('Enter a reason of 1–500 characters', '请填写 1–500 字的理由'),
    # pages/play/play-help.wxml:46, play-help-panel.js:19, :258
    'playHelp.skip': ('Skip and continue the story', '跳过，继续剧情'),
    'playHelp.type.skip': ('Skip and continue the story', '跳过，继续剧情'),
    'playHelp.skip.title': ('Skip this stage', '跳过这一关'),
    'playHelp.skip.consequence': ('This stage scores 0.', '这一关记 0 分'),
    # pages/play/utils/play-topbar.js:113, :130, :135
    'journey.record.casebookFailed': ("The case book didn't load", '案件册暂时没有读到'),
    'journey.record.backpackFailed': ("Rewards didn't load", '奖励暂时没有读到'),
    'journey.record.reward.claimed': ('Claimed', '已领'),
    'journey.record.reward.claimable': ('Ready to claim', '待领取'),
    'journey.record.reward.afterFinish': ('Claimable after finishing', '完成后可领'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in S.items():
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
        else:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} parity g1 play-story strings written')


if __name__ == '__main__':
    main()
