#!/usr/bin/env python3
"""cloud-1210 lane pp11: catalog keys for the page-structure parity pass (mini-program → native) on the leaderboard,
object cards, stamp album / camera / city stamp, city-node code, roam history / session, nearby teams / my teams,
official routes and roam POI detail screens. zh-Hans is copied verbatim from the mini-program (chengyinhub-xcx).

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before the existing
`officialRoute.badge` key (not at the end of the file, where parallel lanes append), so the rest of the catalog keeps
its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    "pp11.history.fogMap.fog": ("Still in fog", "仍有迷雾", "Roam history fog map legend: areas not yet explored (MP scene-roam-history hs-fogmap)."),
    "pp11.history.fogMap.lit": ("Lit up", "已点亮区域", "Roam history fog map legend: areas lit by past walks (MP scene-roam-history hs-fogmap)."),
    "pp11.nearby.leader.heading %@": ("My team · %@", "我的队伍 · %@", "Nearby teams map: leader approval section heading; %@ is the session or team name (MP subpackageRoam/nearby leader sheet ph1)"),
    "pp11.nearby.leader.applicants %lld": ("Join requests (%lld)", "申请加入(%lld)", "Nearby teams map: leader approval label with the number of join requests (MP subpackageRoam/nearby leader sheet mt-label)"),
    "pp11.nearby.poi.swipeUp": ("Swipe up to expand", "上滑展开", "Nearby teams map: collapsed place card footer action that expands the card (MP subpackageRoam/nearby pb__hint)"),
    "pp11.poiDetail.merchantGallery": ("Shop photos", "店铺相册", "POI detail: section header over the merchant photo gallery (MP scene-roam-poi-detail 店铺相册)"),
    "pp11.stampAlbum.flyLabel": ("Stamp", "邮票", "VoiceOver label of the enlarged stamp shown after tapping a stamp in the stamp album (MP stamp-album al-fly aria-label 邮票)."),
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
        anchor = '\n    "officialRoute.badge"'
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
    print(f'{len(missing)} pp11 strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
