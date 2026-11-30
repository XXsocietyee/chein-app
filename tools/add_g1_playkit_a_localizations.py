#!/usr/bin/env python3
"""G1-playkit-a parity strings (docs/parity-g1/playkit-a.md). zh values are the mini-program's verbatim copy.

Idempotent. Writes Resources/Localizable.xcstrings (the catalog that ships) and mirrors any key that already
exists in a Resources/*.fragment.json so a later regeneration cannot bring the old copy back.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # playkit-coinflip
    'playkit.coin.waiting': ('Flipping…', '翻着…'),
    'playkit.coin.again': ('Shake again', '再摇一次'),
    'playkit.coin.tapHint': ('Shake the phone or tap the screen to flip', '摇一摇手机，或点屏幕抛一次'),
    # playkit-blindtaste (+ utils/playkit-steps.js fallback aria-label)
    'playkit.blind.stepsA11y': ('Steps: 1 get the samples, 2 taste with eyes closed, 3 answer', '玩法步骤：1 领小样,2 闭眼尝,3 作答'),
    'playkit.blind.xp %lld': ('+%lld XP for a correct answer', '答对 +%lld XP'),
    'playkit.blind.holdClose': ('Hold to close your eyes', '按住，闭上眼'),
    'playkit.blind.holdClose.a11y': ('Hold to close your eyes, let go after tasting', '按住闭眼，尝完松手'),
    'playkit.blind.releaseOpen': ('Done tasting. Let go to open your eyes', '尝好了，松手睁眼'),
    # playkit-ballshake
    'playkit.ball.kicker %lld': ('Hit the edges %lld times', '撞够 %lld 次'),
    'playkit.ball.limitSeconds %lld': ('Fill it within %lld seconds', '%lld 秒内撞满'),
    'playkit.ball.unit': ('hits', '次'),
    'playkit.ball.win': ('Goal reached', '撞满了'),
    'playkit.ball.notice.interrupted': ('This run was interrupted. Starting again recalibrates.', '本次已中断，重新开始会重新校准。'),
    'playkit.ball.notice.readLost': ('Motion reading stopped. Starting again recalibrates.', '动作读取已中断，重新开始会重新校准。'),
    'playkit.ball.notice.unavailable': ("Can't read the phone's motion right now. Starting again recalibrates.", '当前无法读取手机动作，重新开始会重新校准。'),
    'playkit.ball.teamUnit': ('hits (team)', '次（本队）'),
    'playkit.ball.sharedLine %lld': ('This run: %lld hits · counts toward your team once submitted', '本次撞击 %lld · 提交后计入全队进度'),
    'playkit.ball.limitUsed': ('No attempts left', '挑战次数已用完'),
    'playkit.ball.submitHits': ('Submit these hits', '提交本次撞击'),
    'playkit.ball.retryFree': ('Retry free', '免费重试'),
    'playkit.ball.challengeDone': ('Challenge complete', '挑战已完成'),
    # playkit-compass
    'playkit.compass.begin': ('Start', '开始'),
    'playkit.compass.turnRight': ('Turn right', '往右转'),
    'playkit.compass.turnLeft': ('Turn left', '往左转'),
    'playkit.compass.noData': ("This device hasn't reported a direction yet. Try again or leave.", '这台设备还没报出方向，再试一次或先退出'),
    'playkit.compass.win %@': ('Aligned and held for %@ sec', '对准了，保持了 %@ 秒'),
    'playkit.compass.sent': ('This direction has been sent', '这次的方向交上去了'),
    # playkit-accusation
    'playkit.accusation.pending': ('Confirming the result', '结果确认中'),
    # components/playkit terminal-result
    'playkit.terminal.expired': ('This round timed out', '本次玩法已超时'),
    'playkit.terminal.failed': ("This round wasn't passed", '本次玩法未通过'),
    'playkit.terminal.score %lld': ('Score %lld', '得分 %lld'),
    'playkit.terminal.units %lld': ('%lld completed', '已完成 %lld 项'),
    'playkit.terminal.rechallenge': ('Challenge again', '再次挑战'),
    'playkit.terminal.rechallengeLeader': ('Captain: challenge again', '队长再次挑战'),
    'playkit.terminal.restart': ('Restart this round', '重新开始本次玩法'),
    'playkit.terminal.restartLeader': ('Captain: restart this round', '队长重新开始本次玩法'),
    'playkit.terminal.close': ('Close', '关闭'),
    # play-stage: the nav title names the station, never 关
    'nativeGames.stationTitle %lld %@': ('Stop %1$lld · %2$@', '第%1$lld站 · %2$@'),
    # play-countin aria-label
    'playkit.countIn %lld': ('Starting in %lld seconds', '%lld 秒后开始'),
    # play-stage 限时条
    'playkit.limit.label': ('Time limit', '限时'),
    'playkit.limit.secondsLeft %lld': ('%lld seconds left', '还剩 %lld 秒'),
    # playkit-album upload states
    'playkit.album.status.reviewPending': ('Photo under review', '照片审核中'),
    'playkit.album.status.rejected': ("The photo didn't pass review", '照片未通过审核'),
    'playkit.album.status.retry': ("Network or service error. The photo isn't submitted yet; you can upload the same one again", '网络或服务暂时异常，照片还没提交；可以重试上传同一张'),
    'playkit.album.status.reselect': ("This photo couldn't upload. Choose another photo", '这张照片没能上传，请重新选择照片'),
    'playkit.album.cta.review': ('View / retry review', '查看/重试审核'),
    'playkit.album.cta.retryUpload': ('Upload this photo again', '重试上传这张照片'),
    'playkit.album.cta.resubmit': ('Submit the photo again', '重新提交照片'),
    'playkit.album.cta.reselect': ('Choose another photo', '重新选择照片'),
    'playkit.album.source.camera': ('Take a photo', '拍照'),
    'playkit.album.source.library': ('Choose from Photos', '从相册选择'),
    # cy/spin-card
    'playCard.spinLabel %@': ('3D collectible card %@', '立体藏品卡 %@'),
    'playCard.thisCard': ('This card', '这张卡'),
    'playCard.photoUnreadable': ("The photo couldn't be read", '照片没读出来'),
    'playCard.dragHint': ('Drag to turn it around', '拖动转一圈'),
    # utils/media-denied.js
    'playkit.media.denied.title': ('Turn on Camera and Photos', '打开相机和相册'),
    'playkit.media.goSettings': ('Go to Settings', '去设置'),
    # playkit-barter (以物换物)
    'playkit.kind.barter': ('Barter', '以物换物'),
    'playkit.barter.bag': ('Bag', '背包'),
    'playkit.barter.lost %@': ('%@ is no longer in your bag', '%@就不在背包里了'),
    'playkit.barter.undo': ('Undo last step', '撤回上一步'),
    'playkit.barter.submit': ('Trade like this', '就这样换'),
    'playkit.barter.notYet %@': ("You haven't traded for %@ yet", '还没换到%@'),
    'playkit.barter.met': ('Met', '已达成'),
    'playkit.barter.notMet': ('Not met', '未达成'),
    'playkit.barter.goalState %@ %@': ('%1$@: %2$@', '%1$@：%2$@'),
    'playkit.barter.offer %@ %@ %@': ('%1$@: trade %2$@ for %3$@', '%1$@：用%2$@换%3$@'),
    'playkit.barter.offerStep %@ %@ %@ %lld': ('%1$@: trade %2$@ for %3$@, step %4$lld', '%1$@：用%2$@换%3$@，第%4$lld步'),
    # playkit-mixer (调音台)
    'playkit.kind.mixer': ('Mixer', '调音台'),
    'playkit.mixer.muted': ('Muted', '静音'),
    'playkit.mixer.mutedSuffix': (', muted', '，静音'),
    'playkit.mixer.submit': ("That's the track", '就是这一轨'),
    'playkit.mixer.before': ('Before', '复原前'),
    'playkit.mixer.after': ('After', '复原后'),
    'playkit.mixer.compare': ('Before and after', '复原前 / 复原后'),
    # album-glass
    'playkit.album.carousel': ('Album. Swipe or tap either side to switch photos.', '相册，左右滑动或轻点两侧切换'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def write(path, strings_only_existing):
    catalog = json.loads(path.read_text(encoding='utf-8'))
    strings = catalog.get('strings')
    if not isinstance(strings, dict):
        return 0
    changed = 0
    for key, (en, zh) in S.items():
        if key in strings and 'localizations' in strings[key]:
            strings[key]['localizations']['en'] = unit(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
            changed += 1
        elif not strings_only_existing:
            strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
            changed += 1
    if changed:
        path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    return changed


def main():
    total = write(ROOT / 'Resources/Localizable.xcstrings', False)
    for fragment in sorted((ROOT / 'Resources').glob('*.fragment.json')):
        write(fragment, True)
    print(f'{total} G1-playkit-a strings written')


if __name__ == '__main__':
    main()
