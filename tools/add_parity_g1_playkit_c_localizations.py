#!/usr/bin/env python3
"""parity/g1-playkit-c strings (docs/parity-g1/playkit-c.md; MP chengyinhub-xcx/pages/playkit/components). Idempotent: re-running rewrites the same values."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # playkit-sort/index.wxml:15 aria-label tail
    # playkit-silentorder/body.wxml:16 aria-label
    'playkit.silent.giveUpA11y': ('Give up and speak — ends this silent order', '认输说话，结束本次沉默点单'),
    # scratch/index.wxml:13-16 aria labels
    'playkit.scratch.peek': ('Scratch to see', '擦开看看'),
    'playkit.scratch.peekLabel %@': ('Scratch to see: %@', '擦开看看：%@'),
    'playkit.scratch.revealDirectLabel %@': ('Reveal directly: %@', '直接揭示：%@'),
    # playkit-slowtask/body.wxml:25 cy-scratch label
    'playkit.slow.scratchLabel': ("Today's progress", '今日进度'),
    # playkit-timewindow/index.js:27 default title
    'playkit.window.title': ('Not open yet', '还没到开播时间'),
    'playkit.sort.tapHint': ('Tap to pick, then tap another row to swap', '点一下选中，再点另一条对调'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in S.items():
        if key in strings and 'localizations' in strings[key]:
            # Existing key: replace the values only, keep the entry's other fields (and fragment mirrors) as they were.
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
        else:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(S)} G1 playkit-c strings written')


if __name__ == '__main__':
    main()
