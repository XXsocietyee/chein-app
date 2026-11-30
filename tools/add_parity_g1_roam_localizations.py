#!/usr/bin/env python3
"""parity/g1-roam strings (docs/parity-g1/roam.md). MP chengyinhub-xcx copy verbatim. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    # G1R-ROUTES-1: MP official-routes / official-route cy-error title="线路加载失败" (no sub line)
    'officialRoute.list.error': ("Couldn't load routes", '线路加载失败'),
    'officialRoute.detail.error': ("Couldn't load routes", '线路加载失败'),
    # G1R-TEAMS-1: MP my-teams guest gate cy-empty title="登录后查看"
    'nearby.mine.signInTitle': ('Sign in to view', '登录后查看'),
    # G1R-TEAMS-2: MP my-teams loadOpen openError
    'nearby.w208.recruit.failedTitle': ("Couldn't load nearby teams", '附近的队伍获取失败'),
    # G1R-TEAMS-3: MP my-teams _render application sub lines
    'nearby.mine.leaderSub %@': ('Leader %@', '队长 %@'),
    'nearby.mine.leaderSub.player': ('Leader Player', '队长 玩家'),
    'nearby.mine.rejectedSub': ("You can't apply to this team again", '不能再申请这支队伍'),
    # G1R-SESSION-1: MP session share card brand line `ss-card-brand` / canvas fillText
    # (own key: the plain 城瘾 brand stays on badge/stamp cards, which the MP does not mark CityFog)
    'roamSub.w208.share.brand.session': ('Chein · CityFog', '城瘾 · CityFog'),
    # G1R-SESSION-2: MP session share.error copy
    'roam.share.renderFailed.session': ("Couldn't make the footprint card. Try again.", '足迹卡生成失败，请重试'),
    'roam.share.photoPermissionDenied': ('No Photos access. Allow it, then retry saving.', '没有相册权限，允许后再重试保存'),
    # G1R-STAMP-1: MP citystamp onSave toasts
    'roamSub.g1.stamp.saved': ('Saved to Photos', '已存进相册'),
    'roamSub.g1.stamp.saveFailed': ("Couldn't save to Photos. Try again.", '存进相册失败，请重试'),
    'roamSub.g1.stamp.downloadFailed': ("The ticket picture didn't download. Try again.", '票图没下下来，请重试'),
    # G1R-ROAM-1: MP roam pcard / settle grid labels 用时 · 地盘; settle 勋章（枚） with full-width parentheses
    'roam.live.stat.time': ('Time', '用时'),
    'roam.live.stat.turf': ('Territory', '地盘'),
    'u10.roamFinish.medals': ('Medals', '勋章（枚）'),
    # G1R-ROAM-2: MP pages/roam event arrival verification result + `_arrivalReason`
    'roamG1.arrival.accepted': ('Verified. It counts toward this event.', '验证成功，已计入本场活动'),
    'roamG1.arrival.reason.NOT_SIGNED': ("Your registration isn't valid, so this can't count toward the event.", '当前报名资格无效，不能计入活动'),
    'roamG1.arrival.reason.ACTIVITY_NOT_LIVE': ("The event isn't running, so arrival can't be verified.", '活动不在进行中，不能验证到达。'),
    'roamG1.arrival.reason.LOCATION_INVALID': ('Location data is invalid. Try again once the map location settles.', '定位数据无效，请在地图定位稳定后重试。'),
    'roamG1.arrival.reason.LOCATION_ACCURACY_TOO_LOW': ('Location accuracy is too low. Move somewhere open, wait for it to settle, then try again.', '定位精度不足，请到开阔处等待定位稳定后重试。'),
    'roamG1.arrival.reason.DISTANCE_TOO_FAR': ("You're still some distance from the event target. Get closer, then verify.", '距离活动目标仍有一段距离，靠近后再验证。'),
    'roamG1.arrival.reason.MOVE_TOO_FAST': ('Your location changed unusually fast, so this check was blocked.', '位置变化异常快，本次验证已被风控拦截。'),
    'roamG1.arrival.reason.ROAM_CONTEXT_REQUIRED': ('No roam session yet. Start roaming, then verify.', '缺少本次漫游会话，先开始漫游再验证。'),
    'roamG1.arrival.reason.SESSION_NOT_OWNED': ("This roam session doesn't belong to the current account.", '本次漫游会话不属于当前账号。'),
    'roamG1.arrival.reason.SESSION_NOT_ACTIVE': ('This roam has ended. Start a new roam, then verify.', '本次漫游已结束，重新开始漫游后再验证。'),
    'roamG1.arrival.reason.ARRIVAL_TOO_FREQUENT': ('Too many checks. Wait a moment where you are, then try again.', '验证太频繁了，请在原地稍等片刻再试。'),
    'roamG1.arrival.reason.MISSION_ALREADY_COMPLETED': ('This task is already done. No need to verify again.', '该任务已经完成过了，无需重复验证。'),
    'roamG1.arrival.reason.ROAM_POI_ADAPTER_DISABLED': ('Roam arrival checks are paused. Try again later.', '漫游到达验证当前已暂停，请稍后再试。'),
    'roamG1.arrival.reason.POI_UNAVAILABLE': ("The event's referenced place is unavailable. We've told the operators.", '活动引用点当前不可用，已反馈给运营。'),
    'roamG1.arrival.reason.EVENT_POINT_ADAPTER_DISABLED': ("The event's own points haven't passed the safety check yet, so no reward is counted.", '活动自有点验证尚未完成安全核验，暂不计奖。'),
    'roamG1.arrival.reason.EVENT_POINT_CONFIG_INVALID': ("The event's own point setup is incomplete, so it can't be verified yet.", '活动自有点配置不完整，暂不能验证。'),
    'roamG1.arrival.reason.unknown': ("This arrival isn't confirmed yet. Try again later.", '这次到达还没有确认成功，请稍后重试。'),
    # G1R-NEAR-1: MP utils/danger-actions.js `team.reject` title / confirmText
    'nearby.g1.reject.title %@': ('Reject “%@”’s application?', '拒绝「%@」的申请？'),
    'nearby.g1.reject.title.anonymous': ("Reject this player's application?", '拒绝「这位玩家」的申请？'),
    'nearby.g1.reject.confirm': ('Reject application', '拒绝申请'),
    # G1R-CODE-1: MP citynode-code missing state = cy-empty kind="missing-param" default title + 返回
    'roamSub.w208.voucher.missing': ('This link has expired', '链接已失效'),
    # G1R-ROAM-3: MP pages/roam startVisit / _sendCheckin / _discoverRoamPoi copy
    'roam.g1.checkin.far %lld': ('%lld m to go before you can check in', '还差 %lld 米才能打卡'),
    'roam.g1.checkin.gap %lld': ('%lld m to go. Walk closer, then check in.', '还差 %lld 米，走近后再打卡'),
    'roam.g1.checkin.net': ("The check-in didn't send: no network. This stop isn't recorded yet. Walk closer and try again once you're back online.", '打卡没送出去，网络不通。这一站还没记上，恢复网络后走近再试。'),
    'roam.g1.checkin.noSession': ("This roam hasn't started recording yet. Walk a little on the map first, then come back to check in.", '这次漫游还没正式开始记录。先在地图上走一小段，再回来打卡。'),
    'roam.g1.checkin.unknown': ("The service responded unexpectedly, so the check-in result isn't confirmed. Reopen later to check, and don't submit again yet.", '服务响应异常，打卡结果待确认。请稍后重新进入查看，暂请勿重复提交。'),
    'roam.g1.checkin.failed': ("This check-in isn't confirmed yet. Walk a little closer and try again.", '这次打卡还没有确认成功，走近一点再试。'),
    'roam.g1.discover.net': ("The confirmation didn't send. You can retry once the network is back.", '确认没有送出去，网络恢复后可以重试。'),
    'roam.g1.discover.noSession': ('Move a little first to start this roam record, then confirm the place.', '先移动一小段，建立本次漫游记录后再确认地点。'),
    'roam.g1.discover.unknown': ("The service responded unexpectedly, so the result isn't confirmed. Reopen later to check, and don't submit again yet.", '服务响应异常，确认结果待确认。请稍后重新进入查看，暂请勿重复提交。'),
    'roam.g1.discover.near': ('Get closer to confirm the place.', '靠近后可确认地点'),
    'roam.g1.discover.failed': ("Can't confirm this arrival right now. Stay where you are and try again.", '暂时无法确认这次到点，可以保持当前位置后重试。'),
    # G1R-ROAM-4: MP clear-cache half sheet title (ph1) and settle recovery cy-error sub / retry
    'roamTools.clearCache.confirmTitle': ('Clear local cache', '清空本机缓存'),
    'roam.live.recoveryHint': ("The result wasn't saved. Try again.", '结果未保存，请重试'),
    'roam.live.recover': ('Confirm roam result', '确认漫游结果'),
    # G1R-TEAMS-4: MP my-teams `.mt-seg`
    'nearby.g1.segment.mine': ('Mine', '我的'),
    'nearby.g1.segment.openPlain': ('Recruiting nearby', '附近招募'),
    'nearby.g1.segment.open %lld': ('Recruiting nearby · %lld', '附近招募 · %lld'),
    # G1R-HIST-1: MP scene-roam-history localWarning line and paging row
    'roam.historyLocal.unreadable': ("Local supplementary records can't be read right now.", '本机补充记录暂时无法读取'),
    'roamSub.g1.history.loadMore': ('Load more roam history', '加载更多漫游记录'),
    # G1R-ROAM-5: MP pages/roam `.roam-opening`
    'roam.g1.opening.title': ("Head out and discover", '出发，去发现'),
    'roam.g1.opening.sub': ('Your roam has started', '漫游已开始'),
    'roam.g1.opening.ready': ('Entering nearby', '正在进入附近'),
    'roam.g1.opening.a11y': ('Entering free roam', '正在进入自由漫游'),
    # G1R-ROAM-6: MP pages/roam askConsent modal (title / content / confirmText)
    'roam.live.consentCard.title': ('Turn on live location', '开启实时定位'),
    'roam.live.consentCard.body': ('Used for live location, check-ins and your route. It keeps recording while the screen is locked and stops when you finish the roam.', '用于实时定位、打卡和轨迹记录，锁屏后仍会记录，结束漫游即停止。'),
    'roam.g1.consent.accept': ('Agree and turn on', '同意并开启'),
    # G1R-ROAM-7: MP pages/roam location denied (toast + 需要定位权限 modal)
    'roam.g1.location.denied': ("Location isn't allowed, so live roaming can't start", '未授权定位，无法开启实时漫游'),
    'roam.g1.location.deniedHint': ('Allow location in Settings, then come back and turn it on.', '在设置里允许使用位置后，再回来开启定位。'),
    'roam.g1.location.settings': ('Go to Settings', '去设置'),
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
    print(f'{len(S)} parity-g1 roam strings written')


if __name__ == '__main__':
    main()
