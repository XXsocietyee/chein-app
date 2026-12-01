#!/usr/bin/env python3
"""parity/g8-play story_finish strings (G8 story-finish comparison). MP-verbatim zh-Hans. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans) — Resources/Localizable.xcstrings
S = {
    # pages/play/index.wxml:291 audio block button
    'chapterStory.playAudio': ('Play this audio', '播放这段音频'),
    # pages/play/index.wxml:283 album caption 「{title 或 相册} · N 张 · 点开看」
    'chapterStory.album.caption %@ %lld': ('%1$@ · %2$lld photos · Tap to view', '%1$@ · %2$lld 张 · 点开看'),
    'chapterStory.album.untitled': ('Album', '相册'),
    # pages/play/index.wxml:1512 finish section header
    'nativeR2.city.finish.medals': ('Achievements', '成就'),
    # pages/play/index.wxml:1643 (the arrow is an icon, not part of the text)
    'playx.finishRoute.action': ('See prices and tickets', '查看票价并购票'),
    # pages/play/index.wxml:1493, 1553, 1599, 1615 finish sections
    'playx.finish.gameEnding': ('Ending of this run', '本局结局'),
    'playx.finish.branchPath': ('The way you went', '你走过的路'),
    'playx.finish.photos': ('My trip photos', '我的旅途照片'),
    'playx.finish.replayJournal': ('Look back at the journey notes', '回看旅程手记'),
    # pages/play/components/chapter-flip/index.wxml:45 finale button (index.wxml:1653 bind:save)
    'chapterFlip.finale.saveCard': ('Save the completion card', '保存通关卡'),
    # pages/play/index.wxml:601, 607 初始状态 (statsIntro)
    'chapterStory.startState.title': ('Starting state', '初始状态'),
    'chapterStory.startState.go': ('Take these and begin this life', '带着这些，开始这一生'),
    # pages/play/index.wxml:1668 final letter button
    'playFree.ending.saveCard': ('Save footprint card', '保存足迹卡'),
    # pages/play/index.js:10465-10469 medal page stats and new-record card
    'medalScreen.stat.walkKm': ('Walk · km', '步行 · 公里'),
    'medalScreen.stat.visited': ('Visited · places', '去过 · 家'),
    'medalScreen.record.label': ('Puzzle score · Personal best', '解谜分 · 个人最好'),
    'medalScreen.record.more %lld': ('%lld more than your previous best', '比上次最好多 %lld 分'),
}

# key: (en, zh-Hans) — Resources/PlayFullStory.xcstrings
T = {
    # pages/play/index.wxml:325 thought kicker
    'chapterStory.thought.kicker': ('A thought came to you', '得到一个念头'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def write(path, entries):
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key, (en, zh) in entries.items():
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
        else:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def main():
    write(ROOT / 'Resources/Localizable.xcstrings', S)
    write(ROOT / 'Resources/PlayFullStory.xcstrings', T)
    print(f'{len(S) + len(T)} parity g8 play story-finish strings written')


if __name__ == '__main__':
    main()
