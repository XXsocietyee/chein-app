#!/usr/bin/env python3
"""cloud-1210 lane burn7: catalog keys for the club activity report screen (App/ClubActivityReportView.swift), whose
copy used to be inline zh/en pairs (`locale.pick`). Same words as before, now in the shipping catalog.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before the existing club
governance keys (not at the end of the file, where parallel lanes append), so the rest of the catalog keeps its exact
formatting (a full json.dumps would rewrite ~1.8k lines that use Xcode's `" : "` separator).
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    'club.activityReport.dialogTitle': ('Report this activity', '举报这场活动', 'Title of the dialog that reports one club activity'),
    'club.activityReport.submitToPlatform': ('Submit to the platform', '提交平台', 'Button in the report dialog that sends the report'),
    'club.activityReport.factPrompt': ('Describe the specific facts (required)', '说明具体事实（必填）', 'Placeholder of the report reason field'),
    'club.activityReport.targetLabel': ('Report target', '举报目标', 'Label above the activity being reported'),
    'club.activityReport.networkTitle': ('Network connection failed', '网络连接失败', 'Report screen: network failure title'),
    'club.activityReport.networkDetail': ('Not connected', '网络没有连上', 'Report screen: network failure detail'),
    'club.activityReport.casesUnavailable': ('Governance cases are temporarily unavailable', '治理工单暂时不可用', 'Report screen: case list could not load'),
    'club.activityReport.submitFailed': ('Could not submit', '提交失败', 'Toast when a report could not be submitted'),
    'club.activityReport.submitNetwork': ('Network error. Try again.', '网络异常，请重试', 'Toast when a report failed on the network'),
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
        anchor = '\n    "club.gov.changed"'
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
    print(f'{len(missing)} burn7 strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
