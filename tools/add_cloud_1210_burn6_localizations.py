#!/usr/bin/env python3
"""cloud-1210 burn6: localization check for the Liquid Dark burn-down lane.

The burn6 lane adds no new user-visible strings: every label it moved into a Liquid component (floating card
titles, the inset thanks sheet, the appeal retry dialog, the case-picture grouped cards, bottom CTAs) reuses a key
that already has `zh-Hans` and `en` values. This script verifies that, so a later catalog edit that drops one of
them fails loudly. It never writes the catalog.

Usage: python3 tools/add_cloud_1210_burn6_localizations.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

KEYS: dict[str, tuple[str, ...]] = {
    'Resources/Localizable.xcstrings': (
        'mp.rank.title', 'mp.report.photos.title', 'mp.settle.toShare', 'mp.settle.thanks',
        'liquid.action.gotIt', 'topicPurchase.goCheckout', 'searchMap.searchArea',
        'profile.caseRemoval.count', 'profile.caseRemoval.hint', 'profile.caseRemoval.empty',
        'profile.caseRemoval.staged', 'profile.caseRemoval.restore', 'profile.caseRemoval.remove',
        'profile.caseRemoval.explanation', 'profile.caseSubset.choose', 'profile.caseSubset.remaining',
        'profile.caseSubset.originalImage',
    ),
    'Resources/NativeChannelAppealDetails.xcstrings': ('retry.confirmation', 'retry.confirm', 'action.cancel'),
}


def main() -> int:
    missing = []
    for rel, keys in KEYS.items():
        strings = json.loads((ROOT / rel).read_text(encoding='utf-8'))['strings']
        for key in keys:
            locs = strings.get(key, {}).get('localizations', {})
            for lang in ('zh-Hans', 'en'):
                unit = locs.get(lang, {}).get('stringUnit', {})
                if not unit.get('value'):
                    missing.append(f'{rel}: {key} [{lang}]')
    if missing:
        print('FAIL burn6 localizations:\n  ' + '\n  '.join(missing))
        return 1
    print(f'PASS burn6 localizations: {sum(len(k) for k in KEYS.values())} keys have zh-Hans + en (no new keys)')
    return 0


if __name__ == '__main__':
    sys.exit(main())
