#!/usr/bin/env python3
"""mp-activity: K50-P03 lane-layout copy for pages/activity/list and official-inbox (en + zh-Hans)."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources' / 'Localizable.xcstrings'

STRINGS = {
    'official.list.loadFailed': ("The activity list couldn't open", '活动列表没能打开'),
    'official.inbox.organizerHandover': ('To change the organizer, invite them to accept first, then hand over.',
                                         '要换主办，先邀请对方接受，再由你转交'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    catalog = json.loads(CATALOG.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in STRINGS.items():
        strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
