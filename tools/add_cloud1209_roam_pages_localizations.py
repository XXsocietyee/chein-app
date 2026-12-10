#!/usr/bin/env python3
"""cloud-1209 roam-pages strings: map home (demo pins, 足迹边缘, 去这儿, layer sheet) and the
play d20 属性 HUD line. (The session share card and the swap empty state now come from the base.)

Idempotent. Each key is inserted as text right after an anchor key of the same family, in the catalog's
Xcode format, so the rest of Resources/Localizable.xcstrings is left byte-identical (no re-serialisation).
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# anchor key -> {key: (en, zh-Hans)}
LOCALIZABLE = {
    'nativeR2.mapHome.walkMinutes %lld': {
        'nativeR2.mapHome.searchPlaceholder': ('Search activities or places', '搜索活动或地点'),
        'nativeR2.mapHome.history': ('History', '记录'),
        'nativeR2.mapHome.layerContent': ('Show on map', '显示内容'),
        'nativeR2.mapHome.layers.title': ('Map Layers', '选择地图图层'),
        'nativeR2.mapHome.empty.moveMap': ('Move the map to explore other areas', '移动地图看看其他区域'),
        'nativeR2.mapHome.goHere': ('Go here', '去这儿'),
        'nativeR2.mapHome.goHere.a11y %@': ('Go to %@', '去%@'),
        'nativeR2.mapHome.demo.tag.merchant': ('Demo spot · not a real shop', '演示点 · 非真实商家'),
        'nativeR2.mapHome.demo.tag.place': ('Demo spot · not a real place', '演示点 · 非真实地点'),
        'nativeR2.mapHome.demo.card': ('Demo spot · browse only (not a real place)', '演示点 · 仅浏览（非真实地点）'),
        'nativeR2.mapHome.demo.browseOnly': ('Browse only', '仅浏览'),
        'nativeR2.mapHome.footprintEdge.title': ('Footprint edge', '足迹边缘'),
        'nativeR2.mapHome.footprintEdge.body': ("Your last walk ended here, and there's ground nearby you haven't lit up yet.",
                                                '上次的足迹边缘仍留在这里；附近还有尚未点亮的区域。'),
    },
    'playHUD.hint': {
        'playHUD.character.title': ('My character', '我的角色'),
        'playHUD.character.loading': ('Reading attributes', '正在读取属性'),
        'playHUD.character.failed': ("Couldn't read attributes", '属性暂时没有读到'),
        'playHUD.character.failed.a11y': ("Couldn't read attributes. Tap to try again.", '属性暂时没有读到，轻点重试'),
    },
}

def q(text):
    return json.dumps(text, ensure_ascii=False)


def entry_text(key, en, zh):
    unit = lambda value: (
        '        "%s" : {\n          "stringUnit" : {\n            "state" : "translated",\n'
        '            "value" : %s\n          }\n        }' % ('{lang}', q(value)))
    return ('    %s : {\n      "extractionState" : "manual",\n      "localizations" : {\n%s,\n%s\n      }\n    },\n'
            % (q(key), unit(en).replace('{lang}', 'en'), unit(zh).replace('{lang}', 'zh-Hans')))


def add_localizable():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    added = 0
    for anchor, entries in LOCALIZABLE.items():
        missing = {k: v for k, v in entries.items() if k not in existing}
        if not missing:
            continue
        lines = text.split('\n')
        start = next(i for i, line in enumerate(lines) if line.startswith('    ' + q(anchor) + ' :')
                     or line.startswith('    ' + q(anchor) + ':'))
        end = next(i for i in range(start + 1, len(lines)) if lines[i] in ('    },', '    }'))
        if lines[end] == '    }':
            raise SystemExit('anchor %r is the last entry; pick another anchor' % anchor)
        block = ''.join(entry_text(k, en, zh) for k, (en, zh) in missing.items()).rstrip('\n')
        lines.insert(end + 1, block)
        text = '\n'.join(lines)
        added += len(missing)
    json.loads(text)
    path.write_text(text, encoding='utf-8')
    return added


def main():
    print('%d Localizable roam-pages strings written' % add_localizable())


if __name__ == '__main__':
    main()
