#!/usr/bin/env python3
"""parity/g8-kits sensor group strings (docs/parity-g8/kits-parts/sensor.md; MP chengyinhub-xcx/pages/playkit on
feature/wave2-integrated-1130: compass, walk, ballshake, shout, quiethold, reaction, stopwatch, countdown, timewindow,
slowtask). Idempotent. Run under the lock: flock /tmp/g8kits.lock python3 tools/add_parity_g8_kits_sensor_localizations.py"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # playkit-reaction/index.js:160 stage.win('最快 ' + best + ' 毫秒') — verdict line from the server `bestMs`
    'playkit.verdict.reactionBest %lld': ('Fastest %lld ms', '最快 %lld 毫秒'),
    # playkit-compass/index.wxml:44 cp__drift-t
    'playkit.compass.drift.skip': ('Unsteady magnetic field? You can skip this stop', '磁场不稳定？可跳过此站'),
    'playkit.compass.drift.retry': ('Unsteady magnetic field? Try again later or leave', '磁场不稳定？可稍后重试或退出'),
    # playkit-compass/index.wxml:45-47 cp__drift-btn
    'playkit.compass.drift.skipButton': ('Skip this stop', '跳过此站'),
    # playkit-compass/index.wxml:64 aria-label of 开始
    'playkit.compass.beginA11y': ('Start compass pointing', '开始罗盘指向'),
    # playkit-quiethold/index.wxml:21, playkit-shout/index.wxml:23, playkit-ballshake/index.wxml:38 aria-labels
    'playkit.quiet.beginA11y': ('Start the quiet challenge', '开始安静挑战'),
    'playkit.shout.beginA11y': ('Start the shout', '开始喊一嗓子'),
    'playkit.ball.beginA11y': ('Start the ball game', '开始弹球'),
    # playkit-ballshake/index.wxml:39 running
    'playkit.ball.running': ('Hit!', '撞！'),
    # playkit-compass/index.wxml:50 aria-label of 已对准
    'playkit.compass.doneA11y': ('Already aligned', '已经对准过'),
    # playkit-ballshake/index.wxml:39 awaitingResult
    'playkit.ball.confirming': ('Confirming…', '正在确认…'),
    # playkit-stopwatch/index.js:18 CAP_HID (the whole stage stops the clock)
    'playkit.stopwatch.capHidden': ('Go by feel — tap the screen to stop', '凭感觉，点屏幕停'),
    # playkit-stopwatch/index.wxml:34 aria-label of the stage
    'playkit.stopwatch.tapStop': ('Tap anywhere on the screen to stop', '点屏幕任意处停'),
    # playkit-countdown/index.wxml:23 aria-label
    'playkit.countdown.startA11y': ('Start the countdown', '开始倒计时'),
    'playkit.countdown.runningA11y': ('Countdown in progress', '倒计时进行中'),
    # playkit-view.js:1047 timeWindow title default
    'playkit.window.titleDefault': ('Not open yet', '还没到开放时间'),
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
    print(f'{len(S)} G8 sensor kit strings written')


if __name__ == '__main__':
    main()
