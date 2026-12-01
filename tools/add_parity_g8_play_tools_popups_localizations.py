#!/usr/bin/env python3
"""parity/g8-play tools_popups strings (play tools sheet, Wave2 dock / clue drawer / ritual, play pop-ups). MP-verbatim zh-Hans. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # pages/play/index.js:5008 (load error mask)
    'playx.error.mp': ('Failed to load. Please try again.', '加载失败，请重试'),
    # pages/play/index.wxml:412 游玩工具 本局线索
    'playx.player.entry': ('Run clues', '本局线索'),
    # pages/play/index.wxml:414 证据卡 {N} 张
    'playTools.evidence.count %lld': ('%lld cards', '%lld 张'),
    # pages/play/index.wxml:430 本局读数
    'playTools.stats.line %lld %lld %lld': ('Chapters %1$lld · Done %2$lld · Games left %3$lld', '章节 %1$lld · 已完成 %2$lld · 还有游戏 %3$lld'),
    # pages/play/index.wxml:533-537 动态效果
    'playTools.pref.motion': ('Motion', '动态效果'),
    'playTools.pref.motion.reduced': ('Reduced', '已减少'),
    'playTools.pref.motion.normal': ('Normal', '正常播放'),
    # pages/play/index.wxml:416 背包与任务 status line
    'playTools.bag.pending': ('Items waiting to be claimed', '有待领取物品'),
    # pages/play/index.js:3816, :3825 同行者榜 errors
    'playx.board.network': ("The network is weak, so the board didn't load", '网络不太好，榜单没拉到'),
    'playx.board.incomplete': ("The board came back incomplete. Read this round's board again.", '榜单结果不完整，请重新读取本局榜单'),
    # pages/play/theme-backpack.wxml:20, :31, :32 zero-HP block
    'playx.backpack.zero.challengeCount': ('Full challenges', '完整挑战次数'),
    'playx.backpack.zero.steps': ('Recovery steps', '恢复步数'),
    'playx.backpack.zero.refresh': ('Refresh / wait for sync', '刷新 / 等待同步'),
    'playx.backpack.zero.result': ("View this run's result", '查看本局结果'),
    # pages/play/theme-backpack.wxml:49 任务 tab empty
    'playx.backpack.noTasks': ('No tasks available right now', '当前没有可用任务'),
    # pages/play/theme-backpack.wxml:80-85 奖励预览
    'playx.backpack.preview.title': ('Reward preview', '奖励预览'),
    'playx.backpack.preview.purpose': ('Every reward of this action. You can give up part of the new rewards for yourself or your team.', '本次动作的全部奖励；可明确放弃本人或本队的部分新奖励。'),
    'playx.backpack.preview.load': ('Load after claiming', '领取后的装载'),
    'playx.backpack.preview.confirm': ('Confirm load', '确认装载'),
    'playx.backpack.preview.confirm.a11y': ('Confirm the reward load and finish the action', '确认奖励装载并完成动作'),
    # pages/play/theme-backpack.wxml:88-90 领取待领奖励
    'playx.backpack.claim.title': ('Claim pending rewards', '领取待领奖励'),
    'playx.backpack.claim.ended': ('This run has ended. You can only claim pending rewards or discard items.', '本局已结束，只能补领待领奖励或丢弃物品。'),
    'playx.backpack.claim.discardSection': ('Choose held items to discard', '选择丢弃持有物品'),
    'playx.backpack.claim.recheck': ('Capacity and locked items are checked again when you claim; a failed claim never discards what you hold.', '领取时会再次确认容量与锁定物品；领取失败不会丢弃已有物品。'),
    'playx.backpack.claim.confirm': ('Confirm claim', '确认领取'),
    # pages/play/index.wxml:2067-2077 Wave2 dock; index.js:4064
    'play.dock.label': ('Quick play actions', '游玩快捷操作'),
    'play.dock.map': ('Map', '地图'),
    'play.dock.clues': ('Clue book', '线索册'),
    'play.dock.clues.a11y': ('Opens the clue book', '打开线索册'),
    'play.dock.hint': ('Hint', '提示'),
    'play.dock.noHint': ('No hint for this stage', '当前关卡暂无提示'),
    # pages/play/index.wxml:2079-2107 Wave2 clue drawer
    'play.clues.title': ('Clue book', '线索册'),
    'play.clues.close': ('Close the clue book', '收起线索册'),
    'play.clues.collected': ('Collected clues', '已收集线索'),
    'play.clues.empty': ('No clues yet. Clues gather here as the story moves on.', '暂无线索，推进剧情后线索会沉淀在这里'),
    # pages/play/index.wxml:2112-2126, index.js:4160-4161 Wave2 face-down ritual
    'play.ritual.title': ('Thirty seconds of stillness', '三十秒留白仪式'),
    'play.ritual.prompt %lld': ('Lay the phone face down for %lld seconds and listen to the street', '将手机正面朝下静置 %lld 秒，听听此刻的街道'),
    'play.ritual.sensed': ('Face down sensed. Counting in silence…', '已感知扣放，正在静默计时…'),
    'play.ritual.fallbackActive': ('Gazing in silence. Keep still for a moment…', '静默凝视中，请保持片刻宁静…'),
    'play.ritual.done': ('This moment has been held. Back to the story.', '此刻已被轻轻接住，继续回到故事'),
    'play.ritual.complete': ('Done', '完成'),
    'play.ritual.fallback': ('Gaze in silence for 30 seconds', '静默凝视 30 秒'),
    'play.ritual.continue': ('Continue', '继续'),
    'play.ritual.skip': ('Put it away for now', '先收起'),
    # pages/play/index.wxml:1809-1841, index.js:2939 role card
    'play.roleCard.tag': ("Tonight's role", '今晚的身份'),
    'play.roleCard.fallback': ('This is your role tonight. Watch for role clues and move the run forward with your team.', '这是你今晚的身份。留意角色线索，和队友一起推进本局。'),
    'play.roleCard.accept': ('Take the role and go', '接下身份，出发'),
    'play.roleCard.confirm': ('Confirm role', '确认身份'),
    'play.roleCard.confirming': ('Confirming…', '正在确认…'),
    'play.roleCard.checkResult': ('Check the result', '确认结果'),
    'play.roleCard.retryExact': ('Retry the same action', '重试原操作'),
    'play.roleCard.notReady': ('Your role for this run is still being prepared. Try again later.', '本局身份还在准备中，稍后再试'),
    # pages/play/theme-backpack.wxml:64-65 item detail
    'playx.backpack.item.claimOnly': ('This run has ended. Items can no longer be used or discarded on their own; when claiming you can choose held items to discard.', '本局已结束，物品不能再使用或单独丢弃；补领时可选择丢弃持有物品'),
    'playx.backpack.item.slots': ('Slots', '占格'),
    'playx.backpack.item.slotsValue %lld': ('%lld slots / item', '%lld 格 / 件'),
    'playx.backpack.item.effect': ('Effect', '效果'),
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
    print(f'{len(S)} parity g8 play tools_popups strings written')


if __name__ == '__main__':
    main()
