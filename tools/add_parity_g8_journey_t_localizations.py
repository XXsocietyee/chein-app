#!/usr/bin/env python3
"""G8-journey sub-lane T: writes Resources/ParityG8JourneyT.xcstrings.

Chinese copy is verbatim from the mini-program (chengyinhub-xcx, origin/feature/wave2-integrated-1130):
pages/topic/index (route detail, 出发前), pages/templatedetail (template detail, topic-preview, topic-detail). A separate table keeps this lane's keys out of the shared
Localizable.xcstrings. Idempotent; rewrites the table."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLE = ROOT / 'Resources' / 'ParityG8JourneyT.xcstrings'

# key: (en, zh-Hans)
S = {
    # key: (en, zh-Hans); zh-Hans verbatim from the mini-program (cite file:line in a comment)
    # pages/topic/index/index.wxml:191 `topic-story-paywall__title`
    'g8jt.paywall.title': ('Unlock the full experience', '解锁完整体验'),
    # pages/topic/utils/topic-detail-facts.js:64 free-explore 有效期 cell (label / sub)
    'g8jt.stat.valid': ('Valid for', '有效期'),
    'g8jt.stat.validUnit': ('days', '天'),
    # pages/topic/utils/topic-detail-facts.js:67 free-explore 路线 cell (label / value / sub)
    'g8jt.stat.route': ('Route', '路线'),
    'g8jt.stat.routeAny': ('Any', '不限'),
    'g8jt.stat.routeAnyOrder': ('any order', '任意顺序'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    strings = {}
    for key in sorted(S):
        en, zh = S[key]
        strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    data = {'sourceLanguage': 'en', 'strings': strings, 'version': '1.0'}
    TABLE.write_text(json.dumps(data, ensure_ascii=False, indent=2, separators=(',', ': ')) + '\n', encoding='utf-8')
    print(f'{TABLE.relative_to(ROOT)}: {len(strings)} keys')


if __name__ == '__main__':
    main()
