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
    # playkit-reaction/index.js:53-156, index.wxml:6
    'playkit.reaction.unit': ('ms', '毫秒'),
    'playkit.reaction.sub.idle': ('Tap to start', '点一下开始'),
    'playkit.reaction.sub.interrupted': ('Interrupted. Tap to restart', '刚才中断了，点一下重来'),
    'playkit.reaction.big.wait': ('Wait', '等'),
    'playkit.reaction.sub.wait': ('Tap when it turns green — tapping early is a false start', '变绿再点 —— 早点了算抢跑'),
    'playkit.reaction.big.go': ('Tap!', '点！'),
    'playkit.reaction.big.early': ('False start', '抢跑'),
    'playkit.reaction.sub.early': ('Only tap once it is green. Tap to restart', '绿了才能点。点一下重来'),
    'playkit.reaction.sub.tooFast': ('Too fast for a human hand. Tap to restart', '这个快得不像人手。点一下重来'),
    'playkit.reaction.sub.next %lld %lld': ('%1$lld/%2$lld rounds · tap for the next round', '%1$lld/%2$lld 轮 · 点一下进入下一轮'),
    'playkit.reaction.a11y.wait': ('Wait for the colour change, then tap at once', '等待变色，变色后立刻点'),
    'playkit.reaction.a11y.go': ('Tap now', '现在点'),
    # playkit-stopwatch/index.wxml:15-18, 53; index.js:34-39, 164
    'playkit.stopwatch.targetLabel': ('Target', '目标'),
    'playkit.stopwatch.toleranceLabel': ('Tolerance', '误差'),
    'playkit.stopwatch.pill %@ %@': ('Target %1$@ s · allowed ±%2$@ s', '目标 %1$@ 秒 · 允许差 ±%2$@ 秒'),
    'playkit.stopwatch.exact': ('Spot on', '正好命中'),
    'playkit.stopwatch.early %@': ('%@ s early', '早 %@ 秒'),
    'playkit.stopwatch.late %@': ('%@ s late', '晚 %@ 秒'),
    'playkit.stopwatch.tier.fine': ('Excellent', '优秀'),
    'playkit.stopwatch.tier.ok': ('On target', '达标'),
    # playkit-typein/index.wxml:37-53
    'playkit.type.input': ('Type here', '在这里打'),
    'playkit.type.wrongAgain': ('Not quite. Type it again', '没打对，再打一次'),
    'playkit.type.exact': ('Word for word', '一字不差'),
    'playkit.type.finishSubmit': ('Done, submit', '打完提交'),
    # playkit-quiethold/index.js:107,248, index.wxml:284; playkit-shout/index.js:15,93
    'playkit.sensor.micDenied': ('Allow the microphone to start', '需要授权麦克风才能开始'),
    'playkit.quiet.readFailed': ('Could not read the sound. Try again or leave', '声音读取失败，请重试或退出'),
    'playkit.quiet.win %@': ('Stayed quiet for %@ s', '安静地撑过了 %@ 秒'),
    'playkit.shout.readFailed': ('Sound reading was cut off. Try again or leave', '声音读取中断，可重试或退出'),
    'playkit.shout.kicker': ('Shout it out', '喊出来'),
    # playkit-qa/index.js:57-59, 255, 606; index.wxml:144
    'playkit.qa.head.ok': ('Correct', '答对了'),
    'playkit.qa.head.no': ('Think again', '再想想'),
    'playkit.qa.head.shot': ('Photo taken', '拍好了'),
    'playkit.qa.multiRetry': ('Not yet. You can choose again.', '还不对，可以再选一次。'),
    'playkit.qa.tryAgain': ('Try again', '再试一次'),
    # playkit-scan/ar-gate.js:29-30, index.wxml:101-106
    'playkitSpatial.findPlane': ('Move the phone slowly over the floor', '对着地面慢慢移动手机'),
    'playkitSpatial.tapPlane': ('Tap the screen to place it here', '点一下屏幕，把它放在这儿'),
    'playkitSpatial.findMarker': ('Point at this picture', '对准这张图'),
    'playkitSpatial.fallback': ("Can't see it? Use the overlay", '看不到？改成叠图'),
    'playkitSpatial.fallback.a11y': ("Can't see it, switch to the camera overlay", '看不到，改成镜头叠图'),
    'playkitSpatial.markerImage': ('The picture to find', '要找的那张图'),
    # playkit-scan/index.wxml:67
    'playkit.scan.aim': ("Point at this stop's code", '对准这一站的码'),
    # playkit-quiethold/index.wxml:292, playkit-shout/index.wxml:258 button states
    'playkit.sensor.preparing': ('Getting ready', '准备中'),
    'playkit.quiet.running': ('Stay quiet', '安静中'),
    'playkit.shout.running': ('Shout!', '喊！'),
    # play-countin/index.wxml:3 aria-label
    'playkit.countIn.a11y %lld': ('Starting in %lld seconds', '%lld 秒后开始'),
    # playkit-typein/index.wxml:6-37 (R5 hint and the terminal skin)
    'playkit.type.r5Deadline': ('Finish typing before the timed challenge ends', '在限时挑战结束前完成输入'),
    'playkit.type.terminal.memory': ('Memory check ............ ok', '内存检测 ............ ok'),
    'playkit.type.terminal.sense': ('Sensor interface ............ ok', '感官接口 ............ ok'),
    'playkit.type.terminal.langOk': ('Language module ............ ok', '语言模块 ............ ok'),
    'playkit.type.terminal.langWait': ('Language module ............ waiting for input', '语言模块 ............ 等待输入'),
    'playkit.type.terminal.prompt %@': ('> Type: %@', '> 请输入：%@'),
    'playkit.type.terminal.booting': ('Input complete · starting up', '输入完成 · 正在启动'),
    'playkit.type.terminal.confirming': ('Confirming…', '正在确认…'),
    'playkit.type.terminal.mistyped': ('Typo — backspace to fix', '输入有误，可退格修改'),
    'playkit.type.terminal.retype': ('Type it again', '重新输入'),
    'playkit.type.terminal.firstKey': ('Press the first letter to start the clock', '按下第一个字母开始计时'),
    'playkit.type.terminal.inputA11y': ('Type the line above', '照着上面那行打一遍'),
    # playkit-random/index.wxml:30-52
    'playkit.random.next': ('Another card', '换一张'),
    'playkit.random.pick': ('This one', '就这张'),
    'playkit.random.backToDeck': ('Back to the deck', '回到牌堆'),
    'playkit.random.backToDeck.a11y': ('Close the details', '收起详情'),
    # playkit-qa/index.wxml:64-97 evidence table
    'playkit.qa.rules': ('Rules', '规则'),
    'playkit.qa.rule %@ %@': ('Rule %1$@: %2$@', '规则 %1$@：%2$@'),
    'playkit.qa.rule.hot %@ %@': ("Rule %1$@: %2$@, not met", '规则 %1$@：%2$@，没对上'),
    'playkit.qa.restoreAll': ('Restore all', '全部恢复'),
    'playkit.qa.pickRow %@': ('Pick this row: %@', '选这一行：%@'),
    'playkit.qa.strike': ('Tap to strike out', '点一下划掉'),
    'playkit.qa.unstrike': ('Struck out, tap to restore', '已划掉，点一下恢复'),
    'playkit.qa.struck': ('Struck out', '已划掉'),
    'playkit.qa.cellEmpty': ('empty', '空'),
    # playkit-walk/index.js:65,95,116
    'playkit.walk.win %@': ('Walked %@ steps', '走到了 %@ 步'),
    'playkit.walk.syncing': ('Syncing…', '同步中…'),
    'nativePlatform.steps.read': ('Sync steps', '同步步数'),
    # playkit-scan/index.wxml:80-83
    'playkit.scan.cameraFailed': ("The camera didn't open.", '相机没开成。'),
    'playkit.scan.goSettings': ('Go to Settings', '去设置'),
    'playkitCamera.failedFallback': ("The camera didn't open. See the picture instead.", '相机没开成。先看图片吧。'),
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
