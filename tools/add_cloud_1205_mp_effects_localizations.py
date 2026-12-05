#!/usr/bin/env python3
"""cloud-1205 mp-effects strings (hold-to-end on roam and play, topic story fan). MP-verbatim zh-Hans. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # pages/roam/index.wxml:570 and pages/play/index.wxml:459 (松开取消 while the hold fills)
    'cy.holdEnd.release': ('Release to cancel', '松开取消'),
    # pages/roam/index.wxml:560 (aria-label: 长按 3 秒结束本次漫游)
    'roam.live.finish.hold': ('Hold 3 s to end', '长按 3 秒结束'),
    # pages/play/index.wxml:459 (长按结束这一局)
    'playx.run.end.hold': ('Hold to end', '长按结束'),
    # pages/topic/components/cy/story-fan/index.wxml:17 (点一张卡片，翻到背面看这一章)
    'topic.storyFan.hint': ('Tap a card to turn it over', '点一张卡片，翻到背面看这一章'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in S.items():
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
        else:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} cloud-1205 mp-effects strings written')


if __name__ == '__main__':
    main()
