#!/usr/bin/env python3
"""cloud-1209 test-fix strings (branch cloud/1209-test-fix).

  * BADGES - the six game-kind badge labels `PlayKitKindBadge.titleKey` reads (`playkit.badge.<kind>`,
             App/NativeR2/Games/PlayXferParityKit.swift). PR #151 used the keys without adding them to the catalog,
             so the corner badge showed the raw key. zh is the prototype's 问答 / 推理 / 玩一玩 / 挑战 / 运气 / 扫码.
  * LOOKS  - the 城市 look name (owner decision in 4e8e72555, cloud-1209 glossary "城市 City"); the catalog still had
             the older 夜城.

Idempotent. Edits Resources/Localizable.xcstrings as text in the catalog's own Xcode layout with the helpers of
add_cloud1209_gameplay_localizations.py: a changed key has just its own block rewritten, a missing key is inserted
right after the existing key that sorts before it, so the rest of the file stays byte for byte. Checked with json.load.
"""
import json
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from add_cloud1209_gameplay_localizations import block_span, entry, localized  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parents[1]

BADGES = {
    'playkit.badge.qa': ('Q&A', '问答'),
    'playkit.badge.reason': ('Logic', '推理'),
    'playkit.badge.play': ('Play', '玩一玩'),
    'playkit.badge.challenge': ('Challenge', '挑战'),
    'playkit.badge.luck': ('Luck', '运气'),
    'playkit.badge.scan': ('Scan', '扫码'),
}

LOOKS = {
    'fixr8.look.style.cyber': ('City', '城市'),
    'mpd.look.style.cyber': ('City', '城市'),
}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    table = {**BADGES, **LOOKS}
    added = changed = 0
    for key, (en, zh) in table.items():
        existing = json.loads(text)['strings']
        if key in existing:
            if existing[key].get('localizations') != localized(en, zh):
                start, end = block_span(text, key)
                text = text[:start] + entry(key, en, zh) + text[end:]
                changed += 1
            continue
        before = [k for k in existing if k < key]
        anchor = max(before) if before else None
        assert anchor is not None, key
        _, end = block_span(text, anchor)
        text = text[:end] + ',\n' + entry(key, en, zh) + text[end:]
        added += 1
    if added or changed:
        path.write_text(text, encoding='utf-8')
    catalog = json.loads(path.read_text(encoding='utf-8'))
    for key, (en, zh) in table.items():
        assert catalog['strings'][key]['localizations'] == localized(en, zh), key
    print(f'{added} added, {changed} updated ({len(table)} test-fix strings)')


if __name__ == '__main__':
    main()
