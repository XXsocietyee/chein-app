#!/usr/bin/env python3
"""Shared merge helper for the cloud-1209 strings-play localization scripts.

`merge(S, label)` adds every `key: (en, zh)` pair to Resources/Localizable.xcstrings with
state `translated`. New keys are inserted at their case-insensitive sorted position so
parallel lanes rarely touch the same lines; existing keys are left untouched (a differing
English value is reported, never overwritten). Output keeps Xcode's `" : "` separators.
Idempotent.
"""
import bisect
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def merge(S, label):
    catalog = json.loads(CATALOG.read_text(encoding='utf-8'))
    strings = catalog['strings']
    keys = list(strings)
    lowered = [k.lower() for k in keys]
    added, kept = [], []
    for key, (en, zh) in S.items():
        entry = strings.get(key)
        if entry is not None:
            locs = entry.setdefault('localizations', {})
            have_en = (locs.get('en') or {}).get('stringUnit', {}).get('value')
            if have_en and have_en != en:
                kept.append((key, have_en, en))
            if 'en' not in locs:
                locs['en'] = unit(en)
            if 'zh-Hans' not in locs:
                locs['zh-Hans'] = unit(zh)
            continue
        strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
        i = bisect.bisect_right(lowered, key.lower())
        keys.insert(i, key)
        lowered.insert(i, key.lower())
        added.append(key)
    catalog['strings'] = {k: strings[k] for k in keys}
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, separators=(',', ' : ')) + '\n', encoding='utf-8')
    print(f'{label}: {len(added)} added, {len(S) - len(added)} already present')
    for key, have, want in kept:
        print(f'  kept existing en for {key!r}: {have!r} (script has {want!r})')
