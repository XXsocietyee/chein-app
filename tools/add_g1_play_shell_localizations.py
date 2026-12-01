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
    # 完成 banner, mode 2 (pages/play/index.wxml .banner)
    'playx.finish.banner.shopDay': ('This round of exploring is complete', '本轮探索已完成'),
    'playx.finish.banner.shopDay.claim': ("See what today brought", '看看这一天的收获'),
    # 首站 sheet-note (pages/play/index.wxml), radius from PlayArrivalPolicy.startRadiusMeters
    'playArrival.start.hint.mp %lld': ('First stop not reached yet: only the start checks your location within %lld m of the starting point, or scan the code to arrive.', '首站尚未到达：仅开局需在起点 %lld 米内核验定位，或扫码到达。'),
    # play-topbar.wxml 案件册
    'journey.casebook.found': ('Found', '发现'),
    'journey.casebook.facts': ('Facts', '事实'),
    'journey.casebook.relations': ('People', '人物'),
    'journey.casebook.costs': ('Costs', '代价'),
    'journey.casebook.log': ('Log', '日志'),
    'journey.casebook.empty': ('Nothing noted yet', '还没有记下什么'),
    'journey.casebook.rel.ally': ('Trusting', '信任'),
    'journey.casebook.rel.neutral': ('Neutral', '中立'),
    'journey.casebook.rel.guarded': ('Guarded', '戒备'),
    'journey.casebook.hp': ('Health', '生命'),
    'journey.casebook.luck': ('Luck', '运气'),
    # play-topbar.wxml 各站奖励 (title key from JourneyNarrativeQuery.backpack)
    'journey.record.backpack': ('Station rewards', '各站奖励'),
    'journey.rewards.claimed': ('Claimed', '已领'),
    'journey.rewards.claimable': ('Ready to claim', '待领取'),
    'journey.rewards.afterDone': ('Claimable after finishing', '完成后可领'),
    'journey.rewards.empty': ('This theme has no station rewards', '这个主题没有站点奖励'),
    # play-location-once.js GUIDE confirmText
    'playArrival.location.settings': ('Go to Settings', '去设置'),
    # index.wxml .chhold (P-08)
    'play.chapterHold.title': ('Waiting for release', '等待放行'),
    # index.wxml gmod (本局线索) station rows
    'playx.player.nodeIndex %lld': ('Stop %lld', '节点 %lld'),
    'playx.player.lockedClue': ("Finish the earlier stops to unlock this role's clue", '完成前置节点后解锁本角色线索'),
    'playx.player.fallbackCompleted': ("Fallback finish · doesn't count toward the leaderboard", '保底完成 · 不计入榜单分'),
    'playx.player.hintLevel %lld': ('See level %lld hint', '查看第 %lld 级提示'),
    'playx.player.revealFallback': ("Reveal the answer · counts as a fallback finish, not on the leaderboard", '揭示答案 · 记为保底完成，不计入榜单分'),
    'playx.player.paused': ('Stop paused', '本站暂停'),
    'playx.player.paused.fallback': ('Stop paused · alternative action on', '本站暂停 · 已启用替代行动'),
    'playx.player.paused.reason %@': ('Reason · %@', '原因 · %@'),
    'playx.player.paused.resume %@': ('Expected back · %@', '预计恢复 · %@'),
    'playx.player.paused.goTo %@': ('Go to %@', '前往 %@'),
    'playx.player.paused.refund': ('For a refund, contact platform support', '如需退款请联系平台客服'),
    # play-overlays.wxml 本局成绩 (scoreScreen)
    'playScore.loading': ('Reading the score…', '正在读取成绩'),
    'playScore.failed': ("The score didn't load", '成绩暂时没有读到'),
    'playScore.final': ('Final place', '最终名次'),
    'playScore.provisional': ('For now', '暂列'),
    'playScore.rank %lld': ('No. %lld', '第 %lld 名'),
    'playScore.score': ('Score', '得分'),
    'playScore.elapsed': ('Time', '用时'),
    'playScore.nodes': ('Stops done', '完成节点'),
    'playScore.breakdown': ('Score breakdown', '得分明细'),
    'playScore.board': ('Ranking', '排行'),
    'playScore.you': ('You', '你'),
    'playScore.companion': ('Companion', '同行者'),
    'playScore.dispute': ('Dispute', '申诉'),
    'playScore.dispute.a11y': ('Dispute the score', '申诉成绩'),
    'playScore.reviewing': ('In review', '审核中'),
    'playScore.photos %lld': ('Photos × %lld', '照片 × %lld'),
    'playScore.dim.TASK': ('Stops reached', '到达节点'),
    'playScore.dim.TASK.count %lld': ('Stops reached × %lld', '到达节点 × %lld'),
    'playScore.dim.PUZZLE': ('Puzzles', '解谜'),
    'playScore.dim.BONUS': ('Bonus', '奖励'),
    'playScore.dim.PENALTY': ('Penalty', '处罚'),
    'playScore.dim.ADJUSTMENT': ('Adjustment', '调整'),
    'playTools.character': ('My character', '我的角色'),
    # index.wxml finsheet
    'playx.finish.photos': ('My trip photos', '我的旅途照片'),
    'playx.finish.journal': ('Look back at the journey notes', '回看旅程手记'),
    # index.wxml .chpick visit state
    'mpd.chapters.visitSub': ('Unlocks when you visit', '到访后解锁'),
    'mpd.chapters.state.visit': ('Unlocks when you visit', '到访后解锁'),
    # components/advanced-game
    'playx.advanced.preparing': ('Preparing the game…', '正在准备玩法…'),
    'playx.advanced.random.title': ('Random cards', '随机卡'),
    'playx.advanced.random.count %lld %lld': ('Turned %1$lld / %2$lld', '已翻开 %1$lld / %2$lld'),
    'playx.advanced.random.draw': ('Turn one over', '翻开一张'),
    'playx.advanced.random.drawing': ('Turning…', '翻开中…'),
    'playx.finish.saveCard': ('Save the finish card', '保存通关卡'),
    # components/fragment
    'playFragment.title %@': ('Story fragment · %@', '故事碎片 · %@'),
    'playFragment.tap': ('Tap to keep it', '轻触收下'),
    'playFragment.visit %lld': ('Visit %lld', '第 %lld 个到访'),
    'playFragment.step %lld': ('My step %lld', '我的第 %lld 步'),
    # index.wxml .sheet-dist
    'playPlace.distance': ('Distance', '距离'),
    'playPlace.walk': ('Min walk', '分钟步行'),
    'playPlace.hours': ('Open', '开放'),
    # index.wxml .rolecard
    'playx.player.roleTonight': ("Tonight's identity", '今晚的身份'),
    'playx.player.role.fallback': ("This is your identity tonight. Watch for your role's clues and move the game forward with your team.", '这是你今晚的身份。留意角色线索，和队友一起推进本局。'),
    'playx.player.role.confirmShort': ('Confirm identity', '确认身份'),
    'playx.reward.couponWithMedal': ('A coupon arrived too · show it in store to redeem', '同时到账一张券 · 到店出示核销'),
    # play-stage.wxml 玩法开始弹窗
    'playKitStart.station %lld': ('Stop %lld', '第%lld站'),
    'playKitStart.arrived': ('arrived', '已到'),
    'playKitStart.start': ('Start', '开始'),
    'playTools.gameModule': ('Clues this round', '本局线索'),
    'playTools.backpackTasks': ('Backpack and tasks', '背包与任务'),
    # index.wxml .pref-consent / .pref-inherit
    'playx.preference.saveTagAsk': ('Save as my theme tag?', '保存为我的主题标签？'),
    'playx.preference.sendTo %@': ('Shared with: %@', '传给：%@'),
    'playx.preference.revocable': ('You can withdraw it any time on the finish page after saving.', '保存后仍可在完局页随时撤回。'),
    'playx.preference.saveTag': ('Save', '确认保存'),
    'playx.preference.confirmedShort': ('Confirmed', '已确认'),
    'playx.preference.correctAsk': ('Result not right? Change the tag level', '结果不准？改一下标签档位'),
    'playx.preference.inheritEyebrow': ('Carried over from the last stop', '已沿用上一站选择'),
    'playx.preference.inheritTitle': ('Use the conditions you confirmed', '沿用你确认过的条件'),
    'playx.preference.reuseGenerate': ('Use them and make this stop\'s suggestion', '沿用，直接生成本站建议'),
    # MP f945f086 submit toast
    'playerSubmission.toast.submitted': ('Task submitted', '任务已提交'),
    'playerSubmission.toast.recorded': ('Evidence recorded', '证据已记录'),
    # MP 898094d2 gp2__ctl-ref
    'playx.remoteFallback.link': ("Site fenced off or can't find it? See the reference photo and carry on", '现场被围挡/找不到？查看实景参考图继续'),
    'playx.remoteFallback.a11y': ("Site fenced off or can't be found: see the reference photo and carry on", '现场被围挡或找不到，查看实景参考图继续'),
    # MP wave2 thumb dock + 线索册 drawer
    'playClue.title': ('Clue book', '线索册'),
    'playClue.collected': ('Clues collected', '已收集线索'),
    'playClue.unnamed': ('Clue', '线索'),
    'playClue.empty': ('No clues yet. They collect here as the story moves on.', '暂无线索，推进剧情后线索会沉淀在这里'),
    'playClue.backpack': ('Backpack', '背包'),
    'playClue.backpack.a11y': ('Open the full backpack', '打开完整背包'),
    'playClue.close.a11y': ('Close the clue book', '收起线索册'),
    'playDock.a11y': ('Play shortcuts', '游玩快捷操作'),
    'playDock.map': ('Map', '地图'),
    'playDock.map.a11y': ('Open the map', '打开地图'),
    'playDock.clues.a11y': ('Open the clue book', '打开线索册'),
    'playDock.hint': ('Hint', '提示'),
    'playDock.hint.a11y': ('Open the hint', '打开提示'),
    'playDock.noHint': ('No hint for this stop yet', '当前关卡暂无提示'),
    # MP wave2 .fd-ritual
    'playRitual.title': ('Thirty seconds of quiet', '三十秒留白仪式'),
    'playRitual.hint %lld': ('Lay the phone face down for %lld seconds and listen to the street right now', '将手机正面朝下静置 %lld 秒，听听此刻的街道'),
    'playRitual.active': ('Face down sensed, counting quietly…', '已感知扣放，正在静默计时…'),
    'playRitual.activeFallback': ('Quiet gazing, hold still a moment…', '静默凝视中，请保持片刻宁静…'),
    'playRitual.done': ('This moment has been gently held; back to the story', '此刻已被轻轻接住，继续回到故事'),
    'playRitual.finished': ('Done', '完成'),
    'playRitual.fallback': ('Gaze quietly for 30 seconds', '静默凝视 30 秒'),
    'playRitual.continue': ('Continue', '继续'),
    'playRitual.continue.a11y': ('Continue the story', '继续故事'),
    'playRitual.skip': ('Not now', '先收起'),
    'playRitual.skip.a11y': ('Skip the ritual', '跳过仪式'),
    'playCorridor.dismiss.a11y': ('Close the walking caption', '关闭走廊字幕'),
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
