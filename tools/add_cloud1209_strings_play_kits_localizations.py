#!/usr/bin/env python3
"""Adds the cloud-1209 strings-play kits strings to Resources/Localizable.xcstrings. Idempotent."""
import json
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from cloud1209_catalog_merge import CATALOG, merge

S = {
    # App/NativeR2/Games/NativeGameHUD.swift (en gets plural variations below)
    'nativeGames.hud.attempts %lld': ('%lld attempts', '已尝试 %lld 次'),

    # App/PlayKitNewGameForms.swift
    'playkit.sticker.defaultTitle': ('My City Stickers', '我的城市贴纸'),
    'playkit.bingo.defaultTitle': ('City Bingo', '城市九宫格'),
    'playkit.bingo.defaultLineReward': ('Complete a line to check in and unlock', '连成一线即可打卡解锁'),
    'playkit.bingo.cellDefault %lld': ('Square %lld', '格 %lld'),
    'playkit.silent.defaultOrder': ('One iced Americano, please · light ice', '请给我一杯冰美式 · 少冰'),
    'playkit.silent.defaultDetail': ('Not a word the whole time: hold this high-contrast card up to the staff and order with gestures',
                                     '全程不出声，把这张高对比卡片举给店员看并配合手势点单'),
    'playkit.blind.defaultEyebrow': ('Blind taster · Tasting challenge', '闭眼味觉师 · 盲品挑战'),
    'playkit.blind.defaultTitle': ('Trust your first sip: tick the flavors you taste', '凭第一口直觉，勾选你尝到的风味'),
    'playkit.blind.defaultMystery': ('Ethiopia · washed, white florals and citrus', '埃塞俄比亚 · 水洗白花与柑橘调'),
    'playkit.music.defaultStation': ('Rainy Night Street-Corner Radio', '雨夜街角电台'),
    'playkit.music.defaultArtist': ('The owner’s secret playlist', '店主私藏歌单'),
    'playkit.music.defaultLyric': ('Put on your headphones and hear this melody through by the window', '戴上耳机，在窗边听完这一段旋律'),
    'playkit.dice.d20Kicker': ('Skill check roll', '检定投掷'),
    'playkit.dice.targetDC %lld': ('Target check DC %lld', '目标检定 DC %lld'),
    'playkit.woodfish.defaultCaption': ('Tonight’s worries: one knock, one fewer', '今晚的烦恼，敲一下少一个'),
    'playkit.woodfish.defaultFloatingText': ('Merit +1', '功德 +1'),
    'playkit.woodfish.ambientNote': ('Just for atmosphere · doesn’t affect clearing', '剧情氛围件 · 不判定通关'),
    'playkit.woodfish.progressLabel': ('Merit progress', '功德进度'),
    'playkit.woodfish.knockA11y %lld': ('Knock the wooden fish. Merit so far: %lld', '敲一下木鱼，当前功德 %lld'),
    'playkit.coin.headsMark': ('C', '城'),

    # App/PlayKitSensorChallengeView.swift
    'playkit.v11.ballShake.title': ('Shake · Inspiration Ball', '摇一摇 · 灵感签球'),
    'playkit.v11.ballShake.subtitle': ('Tap or shake the ball to reveal this stop’s clue', '轻点或摇动签球，揭晓这一站的线索'),
    'playkit.v11.ballShake.fortune1': ('Walk 50 steps east and watch for the sign at the corner', '向东走 50 步，留意拐角的招牌'),
    'playkit.v11.ballShake.fortune2': ('Follow the nearest smell of coffee to find a hidden number', '在最近的咖啡香气里找到隐藏数字'),
    'playkit.v11.ballShake.fortune3': ('Look up and snap the sky and the eaves', '拍一张抬头可见的天空与屋檐'),
    'playkit.v11.ballShake.fortune4': ('Swap one word of the day with a companion', '向同行伙伴交换一个今日关键词'),
    'playkit.v11.ballShake.fortune5': ('Listen to the street for ten seconds and note the clearest sound', '听十秒环境声，记下最清晰的一种'),
    'playkit.v11.ballShake.fortune6': ('Find something nearby with a curved line', '寻找身边带有圆弧线条的物件'),
    'playkit.v11.ballShake.fallbackFortune': ('Keep going, the clue is just ahead', '继续前行，线索就在前方'),
    'playkit.v11.ballShake.drawn': ('Drawn!', '已出签'),
    'playkit.v11.ballShake.orbA11y': ('Shake the ball', '摇动签球'),
    'playkit.v11.ballShake.revealedA11y': ('Clue revealed', '已揭晓线索'),
    'playkit.v11.ballShake.fortuneLabel': ('This round’s inspiration', '本轮灵感签'),
    'playkit.v11.ballShake.shake': ('Give it a shake', '轻摇签球'),
    'playkit.v11.ballShake.keepShaking %lld %lld': ('Keep shaking (%1$lld/%2$lld)', '继续摇动 (%1$lld/%2$lld)'),
    'playkit.v11.quietHold.title': ('Shh · Quiet charge-up', '别出声 · 静默蓄力'),
    'playkit.v11.quietHold.subtitle': ('Hold the center ring and stay quiet until the countdown hits zero', '按住中央圆环并保持安静，直到倒计时归零'),
    'playkit.v11.quietHold.done %lld': ('A full %lld seconds without a peep', '整整 %lld 秒，一声没出'),
    'playkit.v11.quietHold.holding': ('Staying quiet…', '安静中…'),
    'playkit.v11.quietHold.start': ('Hold to start', '长按开始'),
    'playkit.v11.quietHold.doneA11y': ('Quiet challenge complete', '静默挑战已完成'),
    'playkit.v11.quietHold.ringA11y': ('Hold the ring and stay quiet', '长按圆环保持安静'),
    'playkit.v11.quietHold.keepHolding': ('Keep holding, don’t let go', '保持按住，不要松手'),
    'playkit.v11.quietHold.holdHint': ('Hold the ring above to start the timer', '按住上方圆环开始计时'),
    'playkit.v11.quietHold.released': ('You let go. Hold again and stay quiet', '中途松手了，请重新长按保持安静'),
    'playkit.v11.reaction.idle %lld': ('Tap the screen to start round %lld', '轻点屏幕开始第 %lld 轮'),
    'playkit.v11.reaction.tapNow': ('Tap the screen now!', '立刻点击屏幕！'),
    'playkit.v11.reaction.nice': ('Nice · tap for the next round', '不错 · 点一下进入下一轮'),
    'playkit.v11.reaction.best': ('Your fastest of the three rounds', '三轮里最快的一次'),
    'playkit.v11.reaction.fullScreen': ('The whole screen is the tap zone', '整屏均为判定区'),
    'playkit.v11.reaction.round %lld': ('Round %lld', '第 %lld 轮'),
}

PLURALS = {
    'nativeGames.hud.attempts %lld': ('%lld attempt', '%lld attempts'),
    'playkit.v11.quietHold.done %lld': ('A full %lld second without a peep', 'A full %lld seconds without a peep'),
}


def plural_en(one, other):
    return {'variations': {'plural': {
        'one': {'stringUnit': {'state': 'translated', 'value': one}},
        'other': {'stringUnit': {'state': 'translated', 'value': other}},
    }}}


if __name__ == '__main__':
    merge(S, 'cloud-1209 strings-play kits')
    catalog = json.loads(CATALOG.read_text(encoding='utf-8'))
    for key, (one, other) in PLURALS.items():
        catalog['strings'][key]['localizations']['en'] = plural_en(one, other)
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, separators=(',', ' : ')) + '\n', encoding='utf-8')
