#!/usr/bin/env python3
"""G8-journey sub-lane S: writes Resources/ParityG8JourneyS.xcstrings.

Chinese copy is verbatim from the mini-program (chengyinhub-xcx, origin/feature/wave2-integrated-1130):
subpackageJourney/pages/settle, subpackageJourney/utils/share-card.js, pages/play/utils/route-card.js and the
roam / team / poi pages in the G5-journey scope. A separate table keeps this lane's keys out of the shared
Localizable.xcstrings. Idempotent; rewrites the table."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLE = ROOT / 'Resources' / 'ParityG8JourneyS.xcstrings'

# key: (en, zh-Hans)
S = {
    # key: (en, zh-Hans); zh-Hans verbatim from the mini-program (cite file:line in a comment)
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
