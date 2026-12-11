#!/usr/bin/env python3
"""cloud-1211 lane vf-home-search: catalog keys for the mini-program visual-fidelity pass on 首页 (pages/index),
搜索 (pages/search2) and the player tab bar (components/tabBar). zh-Hans is copied verbatim from the mini-program
(chengyinhub-xcx); English per TRANSLATION.md.

Idempotent. Inserts missing keys into Resources/Localizable.xcstrings as text, just before the existing
`homeFeed.nearbyActivities` key (not at the end of the file, where parallel lanes append), so the rest of the catalog
keeps its exact formatting.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans, comment)
S = {
    "homeFeed.mp.themesLabel": ("THEMES", "主题 THEMES", "Home: small label above the 推荐主题 and 附近活动 card rails (MP pages/index hx-label)."),
    "homeFeed.mp.recoFailed": ("Featured topics didn't load", "推荐主题加载失败", "Home: failure line of the 推荐主题 rail with a retry button (MP pages/index sec-reco cy-error)."),
    "homeFeed.mp.recoUpdating": ("Updating featured topics…", "正在更新推荐主题…", "Home: status line while the 推荐主题 rail refreshes (MP pages/index sec-reco v3-sec-sync)."),
    "homeFeed.mp.avatar.a11y": ("Open my profile", "打开我的主页", "Home hero: VoiceOver label of the avatar button at the top right (MP pages/index hx-avatar aria-label)."),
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
        anchor = '\n    "homeFeed.nearbyActivities"'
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
    print(f'{len(missing)} vf-home-search strings added ({len(S)} total)')


if __name__ == '__main__':
    main()
