#!/usr/bin/env python3
"""parity/g1-play-shell strings (docs/parity-g1/play-shell.md); MP copy verbatim. Idempotent: re-running rewrites the same values."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # 游玩工具 本局读数 (pages/play/index.wxml): one line
    'playTools.stats.line %lld %lld %lld': ('Chapters %1$lld · Done %2$lld · Games left %3$lld', '章节 %1$lld · 已完成 %2$lld · 还有游戏 %3$lld'),
    # 游玩工具 last rows: 背景音乐 / 旁白 / 动态效果 (已减少 / 正常播放)
    'playTools.pref.voice': ('Narration', '旁白'),
    'playTools.pref.motion': ('Motion effects', '动态效果'),
    'playTools.pref.motion.reduced': ('Reduced', '已减少'),
    'playTools.pref.motion.normal': ('Playing normally', '正常播放'),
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
    print(f'{len(S)} G1 play-shell strings written')


if __name__ == '__main__':
    main()
