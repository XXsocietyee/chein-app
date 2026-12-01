#!/usr/bin/env python3
"""parity/g8-kits camera group strings (docs/parity-g8/kits-parts/camera.md; MP chengyinhub-xcx/pages/playkit on
feature/wave2-integrated-1130). Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # playkit-photocheck/index.wxml:56 `pcv__tip` — {{title || '这一景'}} —— 把它套进轮廓里
    'playkit.photo.frameTip %@': ('%@ — fit it inside the outline', '%@ —— 把它套进轮廓里'),
    'playkit.photo.frameTip.scene': ('This scene — fit it inside the outline', '这一景 —— 把它套进轮廓里'),
    # playkit-hidden/index.wxml:9 hd__scene aria-label
    'playkit.hidden.sceneTarget': ('Tap the hidden target in the picture', '在图上点中藏起来的目标'),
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
    print(f'{len(S)} G8 kits camera strings written')


if __name__ == '__main__':
    main()
