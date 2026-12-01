#!/usr/bin/env python3
"""parity/g1-play-story strings (docs/parity-g1/play-story.md). MP-verbatim zh-Hans. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # subpackageMember/orient-score/index.wxml:42, 89, 108; index.js:269
    'orientScore.disputeDeadline %@': ('Dispute deadline: %@', '争议提交截止时间：%@'),
    'orientScore.refresh': ('Refresh score', '刷新计分'),
    'orientScore.review.reasonInvalid': ('Enter a reason of 1–500 characters', '请填写 1–500 字的理由'),
    # pages/play/play-help.wxml:46, play-help-panel.js:19, :258
    'playHelp.skip': ('Skip and continue the story', '跳过，继续剧情'),
    'playHelp.type.skip': ('Skip and continue the story', '跳过，继续剧情'),
    'playHelp.skip.title': ('Skip this stage', '跳过这一关'),
    'playHelp.skip.consequence': ('This stage scores 0.', '这一关记 0 分'),
    # pages/play/utils/play-topbar.js:113, :130, :135
    'journey.record.casebookFailed': ("The case book didn't load", '案件册暂时没有读到'),
    'journey.record.backpackFailed': ("Rewards didn't load", '奖励暂时没有读到'),
    'journey.record.reward.claimed': ('Claimed', '已领'),
    'journey.record.reward.claimable': ('Ready to claim', '待领取'),
    'journey.record.reward.afterFinish': ('Claimable after finishing', '完成后可领'),
    # pages/play/utils/stage-events.js:14, :48
    'playkit.issue.altMaterial': ('The on-site material was changed', '现场换了材料'),
    'playkit.issue.recorded': ('Recorded', '已记录'),
    # pages/play/utils/play-board-view.js:29 (the play companion board; orient-score keeps 已到结局 / 未到结局)
    'playBoard.reached': ('Reached the ending', '已到达结局'),
    'playBoard.notReached': ('Not at the ending yet', '尚未到达结局'),
    # pages/play/utils/theme-plans.js:24, :29
    'sharedPlan.noneConfirmed': ('No confirmations yet', '尚无确认'),
    'sharedPlan.missingClues %@': ('Still missing clues: %@', '还缺线索：%@'),
    # pages/play/utils/fe-story-gate.js:65, :82, :113, :145
    'playFree.scan.useScan': ('Scan instead', '改用扫码'),
    'playFree.scan.noCode': ('No code was recognised', '没有识别到码'),
    'playFree.scan.unknown': ('Result pending, checking now', '结果待确认，正在核对'),
    'playFree.scan.retry': ("This didn't unlock. You can try again.", '这次没有解锁，可以再试一次'),
    # pages/play/utils/chapter-flip-data.js:51-57 (chapter end card rows; reward is D-82)
    'chapterFlip.stat.time': ('Time', '用时'),
    'chapterFlip.stat.chapterScore': ('Chapter score', '本章得分'),
    'chapterFlip.reward %@': ('Reward: %@', '奖励：%@'),
    'chapterFlip.rewardLabel': ('Reward', '奖励'),
    # pages/play/utils/finish-result.js:29, finish-medals.js:39/44, pages/play/index.js:9962/9976
    'finish.result.chapterDone': ('Chapter complete', '本章完成'),
    'finishMedals.sub.theme': ('Finished · Theme badge', '通关 · 主题徽章'),
    'finishMedals.sub.themeMedal': ('Theme medal', '主题勋章'),
    'finishMedals.sub.allVisited': ('Every place visited', '全部到访'),
    'finishMedals.swipeHint': (', tap or drag to switch', '，点或拖动切换'),
    'medalScreen.shopComplete': ('Store visits complete', '探店完成'),
    # pages/play/index.wxml:1458 finish section header
    'playMilestone.section': ('City exploration', '城市探索'),
    # subpackageMember/utils/orient-score-view.js:50 chooser phases
    'orientScore.choose.phase.prepared': ('Not started', '待开始'),
    'orientScore.choose.phase.running': ('In progress', '进行中'),
    'orientScore.choose.phase.finished': ('Finished', '已完成'),
    'orientScore.choose.phase.abandoned': ('Abandoned', '已放弃'),
    # pages/play/utils/play-help-panel.js:93, :199, :264
    'playHelp.receipt.detailMissing': ('Details to follow', '明细待补'),
    'playHelp.storageUnavailable': ("This device's storage is unavailable, so nothing was sent", '本机存储不可用，暂不提交'),
    # pages/play/index.wxml:556-561, index.js:6093 (lead chapter hold, P-08)
    'chapterHold.title': ('Waiting for release', '等待放行'),
    'chapterHold.detail': ('This chapter has not opened yet. Wait for the captain to release it.', '本章还没开启，等队长放行'),
    'chapterHold.backToMap': ('Back to map', '返回地图'),
    # pages/play/utils/fe-story-visit.js:22, :68-70 (free-exploration visit copy)
    'playFree.story.visitedOn %@': ('Visited %@', '%@到访'),
    'playArrival.rejected.ARRIVE_ACCURACY_LOW': ('Location is not accurate. Try again.', '定位不准，再试一次'),
    'playArrival.rejected.ARRIVE_LOCATION_MISSING': ('No location was received', '没有取到定位'),
    'playArrival.rejected.VISIT_SCAN_REQUIRED': ('This place needs a scan', '这里需要扫码'),
    # theme-backpack.wxml:14 (claim-only run)
    'playx.backpack.claimOnly': ('This run has ended. Only pending rewards can be claimed.', '本局已结束，仅可领取待领奖励'),
    # pages/play/utils/player-game-module.js:246
    'playerTeam.status.fallback_completed': ('Completed with the fallback', '已保底完成'),
    # pages/play/utils/play-accuracy.js:8
    'playx.device.lowAccuracy': ('Location accuracy too low · you can scan instead', '定位精度不足 · 可扫码完成'),
    # pages/play/utils/r5-player-runtime.js:22
    '原结算费用尚未满足': ("Cost not met, awaiting a verdict", '费用不足，待判定'),
    'sharedPlanR5.result.undecided': ('Awaiting a verdict', '待判定'),
    # pages/play/utils/play-menu-share.js:11 share fallback title
    'medalScreen.shareFallback': ('Come to Chein and explore the city', '来城瘾，走一段城市探索'),
    # pages/play/index.wxml:287 + story-kit-card.js (V3-15 extension tasks)
    'storyTasks.title': ('Extension tasks', '延伸任务'),
    'storyTasks.a11y %lld': ('Extension tasks, %lld', '延伸任务，%lld 个'),
    # pages/play/utils/cast-play.js:471, :492
    'cast.voice.offline': ('The network is weak. Try again.', '网络不太好，请再试一次'),
    'cast.voice.playFailed': ("This line can't play right now", '这句暂时放不了'),
    # pages/play/index.wxml:462-468 (two sound switches) + utils/sound-prefs.js
    'playTools.pref.narration': ('Narration', '旁白'),
    # pages/play/utils/fe-story-gate.js:15, :39
    'playFree.visit.purposeTitle': ('Use your location once to confirm you are here', '用一次位置确认你到了这里'),
    'playFree.visit.purposeConfirm': ('Confirm location', '确认位置'),
    # pages/play/utils/finish-medals.js:51-53
    'finishMedals.exclusive': ('Exclusive badge', '专属徽章'),
    'finishMedals.sub.node %lld': ('No. %lld · Station medal', '第 %lld 名 · 节点奖牌'),
    # pages/play/components/fragment/index.wxml:3-5
    'playFree.fragment.step %@': ('Story fragment · %@', '故事碎片 · %@'),
    'playFree.fragment.take': ('Tap to keep', '轻触收下'),
    # pages/play/utils/chapter-flip-data.js:66-70 opening stats
    'chapterFlip.stat.stops': ('Stops', '站'),
    'chapterFlip.stat.distance': ('Distance', '距离'),
    'chapterFlip.stat.eta': ('Estimated', '预计'),
    'chapterFlip.minutes %lld': ('%lld min', '%lld 分'),
    # MP wave2 play-help.wxml:27-36 (hint charge ritual)
    'playHelp.charge.title %@': ('Charge to unlock · %@', '充能解锁提示 · %@'),
    'playHelp.charge.orb %lld': ('Tap the signal orb to charge, now %lld%%', '轻点信号球充能，当前进度 %lld%%'),
    'playHelp.charge.prompt %lld': ('Shake the phone or tap the orb %lld times to charge', '摇一摇手机或轻点光球 %lld 次充能'),
    'playHelp.charge.cancel': ('Cancel', '取消'),
    # pages/play/utils/theme-look.js:50 PALETTES (BLUE slot is pine green since 2026-11-24)
    'mpd.look.palette.blue': ('Green', '绿'),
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
    print(f'{len(S)} parity g1 play-story strings written')


if __name__ == '__main__':
    main()
