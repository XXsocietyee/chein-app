#!/usr/bin/env python3
"""parity/g8-play station strings (station card, arrival, task page p03, reward drop). MP-verbatim zh-Hans. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # pages/play/index.wxml:1145 cover tag (sortId >= 100)
    'nativeR2.city.punch.tag.extension': ('Extension', '延伸'),
    # pages/play/index.wxml:1143 cover-photos
    'nativeR2.city.punch.photos %lld': ('%lld photos · Tap to view', '%lld 图 · 点击查看'),
    # pages/play/index.js:6572 metaLine fallback
    'nativeR2.city.punch.here': ('Here', '此处'),
    # pages/play/index.wxml:1162 sheet-dist labels
    'nativeR2.city.punch.walk': ('min walk', '分钟步行'),
    'nativeR2.city.punch.open': ('Open', '开放'),
    # pages/play/index.wxml:1173 post-row
    'nativeR2.city.arrival.points %lld': ('+%lld pts', '+%lld 分'),
    # pages/play/index.js:6585 continueText
    'nativeR2.city.punch.footprint': ('View your city footprint card', '查看城市足迹卡'),
    # pages/play/index.wxml:1187 开始任务
    'nativeR2.city.punch.task': ('Start task', '开始任务'),
    # pages/play/index.wxml:1199 first-stop note
    'nativeR2.city.punch.startFooter': (
        'First stop not reached: only the start checks your location within 300 m, or scan to arrive.',
        '首站尚未到达：仅开局需在起点 300 米内核验定位，或扫码到达。'),
    # pages/play/index.wxml:1205 (station without coordinates)
    'playArrival.start': ('Start', '开始'),
    # pages/play/index.js:2906 `_lockedTip`
    'nativeR2.city.punch.lockedAfter %@': ('Finish “%@” to unlock this', '先完成「%@」才会解锁'),
    'nativeR2.city.punch.lockedUnknown': ('The way ahead is unknown · finish the earlier stage first', '前路未知 · 先完成前置关卡'),
    # pages/play/index.js:8018 rewardDrop.text
    'playBadge.unlocked %@': ('Badge unlocked: %@', '解锁徽章：%@'),
    # pages/play/index.wxml:1120 rdrop__next
    'playBadge.continue': ('Continue', '继续'),
    # pages/play/index.wxml:1124 banner b1 (no space)
    'playx.finish.banner.lit %lld': ('Places lit up: %lld', '%lld处旧址已点亮'),
    # pages/play/index.wxml:1261 线索册 pill
    'playx.task.clues': ('Clue book', '线索册'),
    # pages/play/index.wxml:1290 answer input placeholder
    'playx.answer.placeholder.find': ('Enter the characters you found', '把你找到的字填在这里'),
    # pages/play/index.js:5293 default feedback (used at :7627)
    'playx.answer.wrongDefault': ("The answer doesn't fit yet. Look around again…", '答案还没咬合，再看看四周……'),
    # pages/play/index.wxml:1394; index.js:7154-7156 hintLabel
    'playx.hints.requestCount %lld %lld': ('See hint (%lld/%lld)', '看提示（%lld/%lld）'),
    'playx.hints.requestCost %lld': ('See hint (%lld points)', '看提示（%lld积分）'),
    # pages/play/index.wxml:1395
    'playx.hints.revealGiveUp': ("Can't solve it? Reveal the answer", '实在解不出，揭示答案'),
    # pages/play/index.wxml:1404 photo CTA after a photo is taken
    'playx.device.retake': ('Retake', '重新拍摄'),
    # pages/play/index.js:8042
    'playx.medal.soldOut': ('This stop\'s rank medals are all claimed. Your completion is saved.', '这个节点的名次奖牌已经发完，完成记录已保存'),
}

# Keys that also live in a catalog fragment checked by a focused tool (tools/check_play_reward_badges.py).
FRAGMENTS = {
    'Resources/PlayRewardBadgeLocalizations.fragment.json': ['playBadge.unlocked %@', 'playBadge.continue'],
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def write(path, keys):
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog['strings']
    for key in keys:
        en, zh = S[key]
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
        else:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def main():
    write(ROOT / 'Resources/Localizable.xcstrings', list(S))
    for fragment, keys in FRAGMENTS.items():
        write(ROOT / fragment, keys)
    print(f'{len(S)} parity g8 play-station strings written')


if __name__ == '__main__':
    main()
