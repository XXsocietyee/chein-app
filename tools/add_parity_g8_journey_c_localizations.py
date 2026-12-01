#!/usr/bin/env python3
"""G8-journey sub-lane C: writes Resources/ParityG8JourneyC.xcstrings.

Chinese copy is verbatim from the mini-program (chengyinhub-xcx, origin/feature/wave2-integrated-1130):
subpackageP3 growthcenter / badge-wall / badge-3d / stamp-camera / stamp-album / object-cards and subpackagePass/reveal. A separate table keeps this lane's keys out of the shared
Localizable.xcstrings. Idempotent; rewrites the table."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLE = ROOT / 'Resources' / 'ParityG8JourneyC.xcstrings'

# key: (en, zh-Hans)
S = {
    # key: (en, zh-Hans); zh-Hans verbatim from the mini-program (cite file:line in a comment)
    # subpackageP3/pages/badge-wall/index/index.wxml:41 (locked tile without a condition)
    'g8c.badgeWall.notLit': ('Not lit yet', '尚未点亮'),
    # subpackageP3/pages/stamp-camera/index/index.wxml:18 (✕ aria-label)
    'g8c.stampCamera.close': ('Close viewfinder', '关闭取景框'),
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
