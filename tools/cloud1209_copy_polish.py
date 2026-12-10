#!/usr/bin/env python3
"""cloud-1209 copy-polish lane: rewrite engineering-note copy into plain, warm player language.

Sweeps player-visible values in Resources/*.xcstrings for jargon (provider, admission, grant,
transport, endpoint, payload, configured, server returned, gate, lease …) and replaces the en
and/or zh-Hans value with plain wording that keeps the meaning and every placeholder. It also
shortens a few English tab (≤ 10 chars) and button (≤ 18 chars) labels that would truncate.

Merchant-only, creator-payout, debug fixture ("synthetic"/"fixture") and diagnostics keys are
deliberately left alone, as are values that tests or Core tables pin verbatim.

Edits are made in each catalog's own text layout: only the `"value"` string inside the right
key/language block is replaced, so the rest of the file is byte-for-byte unchanged. Idempotent.
Run with --check to list pending changes without writing.

The same old -> new swap is mirrored into the localization sources that rebuild or pin these
values (Resources/*.fragment.json, docs/**/ *localizations*.json, docs/release/ui-strings-*.json,
tools/build_*.py, tools/add_*.py), so a later builder run or contract check keeps the new copy.
"""
import glob
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
RES = ROOT / 'Resources'

# file -> {key: (en or None, zh-Hans or None)}. None keeps that language as it is.
EDITS = {
    'Localizable.xcstrings': {
        # Channels / payments
        'channelRedeem.note': ("Channel redemption isn't open yet. Check back soon.", '渠道兑换暂未开放，稍后再来看看。'),
        'activity.hostCancel.cancelledNotice': ('Full refund sent. WeChat will let you know when it arrives.', None),
        'orderLifecycle.explanation.refundAccepted': ("Refund accepted. You'll get a payment notice when it arrives.", '退款已受理，到账后会收到支付通知。'),
        'orderLifecycle.issue.notConfigured': ("Orders aren't available right now.", '订单暂时无法查看。'),
        'club.refund.error.ineligible': ("This order can't be refunded by the host right now.", '这笔订单目前不能由主理人退款。'),
        'club.gov.providerGate': ("Group codes can't be issued, refreshed or redeemed here yet.", '团码的发放、刷新和核销暂未开放。'),
        'coopflow.circle.benefitRules': ('Who offers it, how long it lasts, how to redeem', '权益来源、有效期与核销规则'),
        # Official events & rewards
        'activityR3.official.detail.collective.tipAbsent': ('No team reward for this event', '本活动没有集体奖励'),
        'official.collectiveRewardAbsent': ('No team coupon for this event.', '本活动没有集体券。'),
        'official.collectiveRewardConfigured': ('This event has a team coupon. It goes out once the city goal is met.', '本活动设有集体券，全城目标达成后发放。'),
        'official.detailParity.collective.tipAbsent': ('No team reward for this event; city progress is just for fun', '本活动没有集体奖励，全城进度仅供参考'),
        'official.detailParity.rewardFootnote.issue': ('Yours once you finish the event tasks', '完成活动任务后发放'),
        'official.noRewards': ('No rewards for this event', '本活动暂无奖励'),
        'official.organizer.schedule.body': ('Once it passes the publish check, players can see it and it runs on the schedule you set.', None),
        'official.reward.badge': ('Limited badge', '限定徽章'),
        'official.reward.collective': ('Team reward', '集体奖励'),
        'official.reward.coupon': ('Exclusive coupon', '专属券'),
        'official.reward.experience': ('Experience points', '成长值'),
        'official.rewards': ('Rewards', '活动奖励'),
        'exploreCompletion.coupon': ('Completion coupon', '完成奖励券'),
        'exploreCompletion.readOnly': (None, '这里只展示你的记录。查看不会领取奖励、核销权益、关注他人或加入俱乐部。'),
        'rewards.pledge.hold': ('Stop giving out', '暂停发放'),
        'rewards.expiryHint': ("Validity and conditions are set when you get the reward. Expired rewards aren't extended or restocked.", '有效期与条件以领取时为准，过期后不会延期或补发。'),
        'cloud06.actionBudget.boundary': ("Just records the roll. It doesn't move you or give a reward.", None),
        'cloud06.actionBudget.unconfigured': (None, '这套规则没有行动额度'),
        'orientScore.settledCorrection': ("Score fixes after the round only change the shown score; rewards stay as they were.", '结算后的分数更正只改变显示分数，本局奖励不会追加或扣回。'),
        'advancedBoard.scope': (None, '本站已完成场次的排名，与旅程总榜分开计算。'),
        # Play
        'club.story.answer.none': ("This question doesn't have an answer yet", '这道题还没有设置答案'),
        'playhost.photo.notice': ("Check this photo before uploading. Uploading alone doesn't finish the task or earn rewards.", None),
        'playkitLegacy.window.authority': ("Whether this window is open is decided online, not by your phone's clock. These are the set times.", '是否开放以线上时间为准，不看手机时间。这里显示的是设定的时间。'),
        'playkitSpatial.error.permissionDenied': ('Camera access is off. Use a picture instead.', '相机权限未开启，请改用图片'),
        'playkitSpatial.purposeDetail': ("Point at a real surface or the target picture to place the artwork in your camera view. Nothing from the camera is saved or uploaded, and this doesn't count as arriving or as a result.", '对准真实平面或目标图片，作品就会出现在相机画面中。相机画面不会保存或上传，识别也不算作到达或结果判定。'),
        'templateLegacyQuiz.hint': ('Show hint', '查看提示'),
        'templateReaction.rounds': ('Rounds', '轮数'),
        'templateAuthor.rewardPreview': ('Completion feedback is set.', '已设置完成反馈。'),
        'media.poster.unsupported': (None, '这个地点暂不支持扫描海报核验'),
        'parityB.alt.scanMissing': (None, '还没有可用的扫码码，请先设置扫码'),
        'mpPublish.bingo.configured %lld': (None, '已设置 %lld/9 格'),
        'projectEdit.completion.tooManyNodes': ("The number of stops needed to finish can't be more than the stops on the route.", '需要完成的站数不能超过路线上的站点总数。'),
        'projectPending.state.ready': (None, '地点已设置 · 待归入章节'),
        '未配置': (None, '未设置'),
        '当前草稿尚未配置套组，可从新增套组开始。': (None, '当前草稿还没有套组，从新增套组开始吧。'),
        '最多可配置64组。': ('Up to 64 sets.', '最多可设置 64 组。'),
        'creator.compare.unlimited': ('No limit. If you set one, use 1–10 tries.', '不设上限；如需设置，请填 1–10 次。'),
        'creatorRoot.sortAttempts': (None, '0 或留空表示不限。设置次数时请填 1–10，也会启用自适应放宽次数。'),
        'creatorRoot.rehearsalLimit': ("This uses sample data only. It doesn't change health, give a role, start a real game or create player records.", None),
        'creatorContent.notConfigured': ("This isn't available yet", '暂未开放'),
        'ownerDraft.signIn.detail': ('Sign in to view the activity and topic drafts you saved.', '登录后即可查看你保存的活动和主题草稿。'),
        'No attempt limit or challenge deadline is configured. Failures retain the original unlimited retries.': ("No attempt limit or deadline. You can retry as many times as you like.", '没有尝试次数上限或截止时间，失败后可以无限次重试。'),
        # Roam / map / location
        'roam.area.searchDisclosure': ('Once you pick an area, map searches send its center point to our map service.', '选择区域后，地图搜索会把区域中心点发送给地图服务。'),
        'searchMap.manualDisclosure': ("Pick a search center, then search. Only that point is sent to our map service for this search. Your device location isn't read or saved.", '先选择搜索中心再搜索。本次只会把该中心点发送给地图服务，不会读取或保存你的设备位置。'),
        'roam.locationSettings.notGranted': ('Not allowed', '未允许'),
        'walking.error.coordinateUnsupported': ("This location format doesn't work with the map yet.", '这种坐标格式暂时无法在地图上使用。'),
        'walking.error.permissionRequired': ('Location access is off. Turn it on to continue.', '定位权限未开启，开启后即可继续。'),
        'privateHome.map.issue.providerUnverified': ("Picking on the map isn't available for your home spot yet. Enter the coordinates (WGS84) by hand instead.", '家园位置暂不支持在地图上选点，请手动输入坐标（WGS84）。'),
        'nativePlatform.steps.purpose': ("Reads the steps this iPhone has counted since the start of the day. You can check the number before sending it. Your first reading sets the starting point and doesn't earn a reward.", '读取这台 iPhone 当天累计的步数，发送前可以先查看。第一次读取用作起点，不发放奖励。'),
        'nativeNav.badge.notice': ("Paste the /badge link and its details. This only shows the badge; it doesn't give it to you.", None),
        # Club / square / tickets
        'club.gov.field.gameConfiguredCount': ('Games set up', '已设置玩法数'),
        'club.inviteFeedback.serverTime': ('Recorded at', '记录时间'),
        'club.occurrences.dateUnparsed': (None, '原始日期，时区尚未确认。'),
        'club.roster.serverWindow': ('Correction window', '可更正时段'),
        'square.gov.commentRoles': ("Post authors can approve pending comments. Only the person who wrote a comment can delete it. Being a moderator doesn't add these actions.", '帖文作者可以通过待审评论；评论只能由作者本人删除。管理员身份不会额外获得这些操作。'),
        'square.gov.liveDisabled': ("This action isn't available yet.", '此操作暂未开放。'),
        'ticketSeat.verified': ("This seat was already scanned. Don't give its perks again.", None),
        'ticketTeam.readOnly': ("Team info only. Viewing it doesn't join a team, let you in or change your ticket.", '仅查看队伍信息，不会加入队伍、改变入场资格或票据。'),
        'nearby.review.enabled': ('Checked and ready to submit.', '已核对，可以提交。'),
        'im.full.uploadConsent': (None, '要上传这张图片吗？发送前还会再确认一次。'),
        'npcData.policy': (None, '聊天保留多久'),
        'shopNPCQuestionReuse.voiceSource': (None, '由你的语音转写'),
        'readConfiguration.deploymentMissing': ("Home can't load on this version of the app yet.", '当前版本暂时无法加载首页内容。'),
        'registration.waitlist.eligibility.NO_SERIES': (None, '本活动没有候补。'),
        # Tabs (≤ 10 chars in English)
        'mp.vb.tab.accruals': ('Earnings', None),
        'mp.vb.tab.submissions': ('Submitted', None),
        'u10.template.tab.capabilities': ('Features', '功能'),
        # Buttons (≤ 18 chars in English)
        'official.detailParity.cta.themeSync': ('Syncs after topic', None),
        'official.detailParity.cta.roamLight': ('Light up the city', '去点亮城市'),
        'official.detailParity.cta.roamArrival': ('Roam · Check in', None),
        'official.detailParity.cta.explore': ('Explore · Do tasks', None),
        'official.detailParity.cta.unsupportedTasks': ("Can't verify yet", None),
        'official.detailParity.cta.waitTasks': ('Tasks coming soon', None),
        'official.detailParity.cta.signedWaiting': ('Signed up · Soon', None),
        'topicXcx.cta.ticketWallet': ('Open ticket wallet', None),
        'topicXcx.cta.locked.7': ('In review · Soon', None),
        'playkit.album.cta.review': ('View review', '查看审核'),
        'playkit.album.cta.resubmit': ('Submit again', None),
        'playkit.album.cta.retryUpload': ('Upload again', None),
        'playkit.album.cta.reselect': ('Pick another', None),
        'roam.stamp.exchange.button': ('Swap a stamp', None),
        'myProject.cta.activity': ('Publish an event', None),
    },
    'NativeChannel.xcstrings': {
        'channel.invitation.codeOnly': ("Just enter the invite code. A code alone doesn't make you a member or open the channel.", '只需输入邀请码。邀请码本身不会让你成为成员或打开频道。'),
        'channel.invitation.unconfigured': ("Invite codes aren't open yet. Nothing was sent.", '邀请码加入暂未开放，未发送请求。'),
    },
    'NativeChannelAppealDetails.xcstrings': {
        'attachmentsNotOpened': ("Attachments don't open here.", '附件不在这里打开。'),
    },
    'BundleCommerce.xcstrings': {
        'payResult.processing.message': ('Confirming your payment. This usually takes a few seconds.', '正在确认付款，通常只需几秒。'),
    },
    'CityGame.xcstrings': {
        'homeReturn.failure.permissionDenied': ('Location access is off. Allow "While Using" in Settings to check in by hand.', '定位权限未开启。请在设置中选择“使用期间”，再手动打卡。'),
    },
    'NativeHomeReturn.xcstrings': {
        'homeReturn.failure.permissionDenied': ('Location access is off. Allow "While Using" in Settings to check in by hand.', '定位权限未开启。请在设置中选择“使用期间”，再手动打卡。'),
    },
    'ClubCalendarSessions.xcstrings': {
        'sessions.public': ("Published sessions anyone can see. Viewing them doesn't give you management access.", '所有人都能看到的已发布场次。查看不代表拥有管理权限。'),
    },
    'ClubPublicTopics.xcstrings': {
        'publicTopics.scope': ("Activities you can see. Viewing them doesn't make you a member or sign you up.", '你能看到的活动。查看不会让你成为成员或报名场次。'),
    },
    'ClubSeriesOriginalResult.xcstrings': {
        'seriesOriginal.unavailable': (None, '暂时无法核对创建结果，或你没有查看权限。'),
    },
    'NearbyMapDiscovery.xcstrings': {
        'nearby.map.eventsUnavailable': ("Activities and topics can't show on the map right now.", '地图上暂时无法显示活动和主题。'),
        'nearby.map.poisUnavailable': ("Places and shops can't show on the map right now.", '地图上暂时无法显示地点和商家。'),
    },
    'PlayStoreDay.xcstrings': {
        'playStoreDay.notice.consentDeclined': ("You didn't allow it, so the redemption code wasn't opened", '你没有同意，核销码未打开'),
        'playStoreDay.cta.verifyBusy': ('Confirming…', '确认中…'),
    },
    'ProjectCategoryPicker.xcstrings': {
        'projectCategoryPicker.empty': ('No categories for this type yet. Your current choice is kept.', None),
    },
    'ProjectNodeTemplateSelection.xcstrings': {
        'projectNodeTemplate.scope': ("Choose one of your saved gameplay drafts. We'll check it again when you confirm. This only changes the gameplay for this stop and doesn't publish anything.", '选择你已保存的玩法草稿，确认时会再核对一次。这只会更改本站的玩法，不会发布任何内容。'),
    },
    'ProjectNodeArrival.xcstrings': {
        'projectNodeArrival.summary.unset': (None, '未设置'),
    },
    'ProjectCloudDraftReceipt.xcstrings': {
        'status.notConfigured': (None, '送审暂未开放'),
    },
    'UsageConsentEvidence.xcstrings': {
        'usageEvidence.historical': ("An earlier record. Newer records may replace it; it isn't your current choice.", '较早的记录，可能已被新记录替代，不代表你当前的选择。'),
        'usageEvidence.unavailable': (None, '登录后可查看你的同意记录。查看不会同意或撤回任何内容。'),
        'usageEvidence.error.unavailable': (None, '同意记录暂时无法查看，没有更改任何内容。'),
    },
    'CityNeutralTask.xcstrings': {
        'cityNeutral.noTasks': (None, '本轮还没有问答题。点位任务仍需要你到现场完成。'),
    },
    'CityPlayerRules.xcstrings': {
        'cityRules.disclosure.NOT_CONFIGURED': (None, '这一版本没有设置这项规则，不按默认值处理。'),
        'cityRules.eligibility.NOT_CONFIGURED': (None, '这个棋盘还没有公布参与规则。'),
    },
    'MemberScoreAppealList.xcstrings': {
        'score.error.disabled': (None, '页面已过期，请返回后重新打开。'),
    },
    'ProfileParticipantRecovery.xcstrings': {
        'participant.recovery.retention': (None, '确认参与人后才会保存。离开本页会清空这些信息；列表里有相似的名字并不代表已保存。'),
    },
    'SupportTicketRead.xcstrings': {
        'boundary': (None, '在这里查看你的工单、回复和历史记录。这里不能修改工单或打开附件。'),
    },
    'PersonalLocationShare.xcstrings': {
        'personalLocationShare.unconfigured': ("Location sharing isn't available yet. Your location won't be collected or sent.", '位置共享暂未开放，不会采集或发送你的位置。'),
        'personalLocationShare.precisionNotice': ("Both modes upload your latest location. In approximate mode, the other person sees only a rough area. Your exact point is kept for a short time, only for as long as the share lasts. Your phone's reading may not be accurate to the meter.", '两种模式都会上传你的最新位置。粗略模式下，对方只能看到大致区域。你的精确位置只会在共享期间短暂保存。手机定位不一定能精确到米。'),
        'personalLocationShare.disclosure.summary': ("Allowing location in iOS isn't the same as agreeing to share. Your latest location is uploaded; approximate mode changes only what the other person sees, and your exact point is kept for a short time. Works only while the app is open. What someone has already seen can't be taken back.", '在系统中允许定位不等于同意共享。你的最新位置会上传；粗略模式只改变对方看到的精度，精确位置会短暂保存。仅在应用打开时共享，对方已经看到的信息无法收回。'),
        'personalLocationShare.disclosure.precision': ('I agree to upload my latest location and show it at the precision I chose', '同意上传我的最新位置，并按我选择的精度展示'),
        'personalLocationShare.eligibilityNotice': (None, '我们会再次确认你能否与此人共享。公开主页或单向关注不代表对方同意。'),
        'personalLocationShare.coarse': (None, '大致区域'),
        'personalLocationShare.firstPermission': (None, '如果还没允许定位，确认后系统会询问你'),
        'personalLocationShare.grants': (None, '进行中的共享'),
        'personalLocationShare.stopGrant': (None, '停止此共享'),
        'personalLocationShare.emptyLocations': (None, '暂无可显示的位置。断网、切到后台或共享结束时，位置会立即隐藏。'),
        'personalLocationShare.exactObservation': (None, '此成员共享的精确位置'),
        'personalLocationShare.snapshot': (None, '最后一次的位置，可能不是实时的'),
        'personalLocationShare.state.active': (None, '共享中'),
        'personalLocationShare.state.stopPending': (None, '本机已停止，等待确认'),
        'personalLocationShare.state.stopped': (None, '共享已结束'),
        'personalLocationShare.grantExpires': (None, '共享结束：%@'),
        'personalLocationShare.grant.active': (None, '进行中'),
        'personalLocationShare.emptyGrants': (None, '没有进行中的共享。'),
        'personalLocationShare.status.01': (None, '位置共享还没有准备好。'),
        'personalLocationShare.status.03': (None, '位置共享暂时不可用。'),
        'personalLocationShare.status.06': (None, '共享选项已就绪，但应用的位置共享还没开启，暂时无法开始。'),
        'personalLocationShare.status.07': (None, '当前登录暂时无法查看位置共享。'),
        'personalLocationShare.status.08': (None, '共享状态已更新。应用重启后不会自动恢复共享。'),
        'personalLocationShare.status.10': (None, '正在确认共享…'),
        'personalLocationShare.status.12': (None, '还有一个共享在进行，但这台设备没有在发送位置。请先停止它，再开始新的共享。'),
        'personalLocationShare.status.13': (None, '本机已停止，但暂时没能保存或确认停止。新的共享已暂停。'),
        'personalLocationShare.status.14': (None, '本机已停止，等待确认。请用同一账号恢复联网后重试。'),
        'personalLocationShare.status.16': (None, '本机已停止，等待确认。'),
        'personalLocationShare.status.17': (None, '共享已结束。对方已经看到的信息无法收回。'),
        'personalLocationShare.status.18': (None, '没有找到这次请求，但这不代表已经停止。点“停止”确保它结束。'),
        'personalLocationShare.status.19': (None, '共享已同意，正在获取你的当前位置，还没有共享出去。'),
        'personalLocationShare.status.20': (None, '你的位置已共享。只在应用打开时更新，离线后会停止。'),
        'personalLocationShare.status.21': (None, '本机已停止，但没能保存停止记录。等待确认中，新的共享已暂停。'),
        'personalLocationShare.status.22': (None, '本机已停止共享，收到的位置已清除。未确认的停止会保留。回来后请重新确认，旧的共享不会自动恢复。'),
        'personalLocationShare.status.23': (None, '你现在不能与此人共享。共享已停止，收到的位置已清除。'),
        'personalLocationShare.status.24': (None, '当前规则不允许共享。共享已停止，收到的位置已清除。'),
        'personalLocationShare.status.25': (None, '位置共享暂未开放，没有进行查询。'),
        'personalLocationShare.status.26': (None, '位置共享暂未开放，你的位置没有被共享。'),
        'personalLocationShare.status.29': (None, '只使用你已经允许的定位权限；关闭的权限会保持关闭。首次允许请在确认时选择。共享已停止。'),
        'personalLocationShare.status.31': (None, '当前版本的应用暂不能共享你的位置，共享已暂停。'),
        'personalLocationShare.status.33': (None, '位置共享暂时不可用。'),
        'personalLocationShare.journal.unavailable': (None, '没能核对你之前的共享请求，可能还有未完成的。核对完成前新的共享会暂停，请重试。'),
        'personalLocationShare.journal.stopUnpersisted': (None, '本机已停止，但还没能保存停止记录，新的共享仍暂停。请再停止一次。'),
        'personalLocationShare.requestsFooter': (None, '如果不确定某个请求是否结束，它会保留在这里。进行中的共享和收到的位置不能证明它已结束。'),
        'personalLocationShare.currentFooter': (None, '上次查看时进行中的共享。刷新列表不会解除因请求未核对或停止未保存而导致的暂停。'),
        'personalLocationShare.status.revokePending': (None, '仍在等待停止确认，请重试。'),
        'personalLocationShare.status.stoppedPending': (None, '本机已停止，等待确认，可以重试。'),
        'personalLocationShare.status.authorizationRejected': (None, '共享被拒绝（%@）。共享已停止，收到的位置已清除。请重新登录后再查看共享。'),
        'personalLocationShare.unavailable.description': (None, '需要登录，并且你所在的地区支持位置共享。逐项确认前不会共享任何内容，也不会请求定位权限。'),
    },
    'WorkshopCommerce.xcstrings': {
        'workshopCommerce.error.cancelUnknown': ("Cancellation isn't confirmed yet. Open the original order to check.", '取消尚未确认，请打开原订单查看。'),
        'workshopCommerce.state.PAID': ('Paid', '已付款'),
        'workshopCommerce.state.ACQUIRED_FREE': ('Free license', '免费获得'),
    },
    'WorkshopPaidInstall.xcstrings': {
        'workshopPaidInstall.notConfigured': ("Installing isn't available yet. Nothing was submitted.", '暂时无法安装，没有提交安装请求。'),
    },
    'WorkshopPaidInstalledText.xcstrings': {
        'workshopPaidInstalledText.notConfigured': ("This text can't be opened yet.", '这段正文暂时无法打开。'),
    },
    'ActivityTemplateSelection.xcstrings': {
        'status.unavailable': ("Templates aren't available for this account yet.", '此账号暂时无法查看模板。'),
    },
}

LANGS = ('en', 'zh-Hans')
PLACEHOLDER = re.compile(r'%(\d+\$)?(@|lld|ld|d|f|\.\d+f|s)')


def key_block(text, key):
    """Return (start, end) of the key's object in the catalog text, in either layout."""
    enc = json.dumps(key, ensure_ascii=False)
    m = re.search(r'^    ' + re.escape(enc) + r' ?:', text, re.M)
    if not m:
        return None
    nxt = re.compile(r'^    "', re.M).search(text, m.end())
    end = nxt.start() if nxt else len(text)
    return m.start(), end


def replace_value(text, key, lang, old, new):
    span = key_block(text, key)
    if span is None:
        raise SystemExit(f'missing key block: {key}')
    start, end = span
    block = text[start:end]
    lm = re.search(r'^        ' + re.escape(json.dumps(lang)) + r' ?: \{', block, re.M)
    if not lm:
        raise SystemExit(f'missing {lang} block: {key}')
    vm = re.compile(r'"value" ?: (' + re.escape(json.dumps(old, ensure_ascii=False)) + ')').search(block, lm.end())
    if not vm:
        raise SystemExit(f'value text not found: {key} [{lang}]')
    block = block[:vm.start(1)] + json.dumps(new, ensure_ascii=False) + block[vm.end(1):]
    return text[:start] + block + text[end:]


MIRROR_GLOBS = (
    'Resources/*.fragment.json',
    'docs/**/*localizations*.json',
    'docs/**/*.fragment.json',
    'docs/release/ui-strings-*.json',
    'docs/port/strings/*.json',
    'docs/localization/*.json',
    'tools/build_*.py',
    'tools/add_*.py',
)


def mirror_files():
    seen = set()
    for pattern in MIRROR_GLOBS:
        for name in glob.glob(str(ROOT / pattern), recursive=True):
            if name not in seen and not name.endswith('cloud1209_copy_polish.py'):
                seen.add(name)
                yield pathlib.Path(name)


def literal_forms(path, old, new):
    """(old, new) spellings of a value as it appears between quotes in this kind of file."""
    forms = [(json.dumps(old, ensure_ascii=False)[1:-1], json.dumps(new, ensure_ascii=False)[1:-1]),
             (json.dumps(old)[1:-1], json.dumps(new)[1:-1])]
    if path.suffix == '.py':
        forms.append((old.replace('\\', '\\\\'), new.replace('\\', '\\\\')))
    seen, out = set(), []
    for pair in forms:
        if pair[0] and pair[0] not in seen:
            seen.add(pair[0])
            out.append(pair)
    return out


def mirror(swaps):
    """Swap old -> new in mirror sources, keeping each file's escaping and quoting.

    Only quoted values are touched, never a quoted string followed by ':' (a JSON key or dict key).
    """
    touched = []
    for path in mirror_files():
        text = path.read_text(encoding='utf-8')
        out = text
        for key, old, new, siblings in swaps:
            if len(old) < 8 and key.split('.', 1)[-1] not in out:
                continue
            for form_old, form_new in literal_forms(path, old, new):
                pattern = re.compile(r'(\\?["\'])' + re.escape(form_old) + r'(\1)(?!\s*:)')

                def repl(m, form_new=form_new, key=key, siblings=siblings):
                    if siblings:
                        # Another key keeps this same text: only swap where our key is the nearest one before it.
                        before = m.string[:m.start()]
                        mine = before.rfind(key)
                        if mine < 0 or any(before.rfind(k) > mine for k in siblings):
                            return m.group(0)
                    quote = m.group(1)[-1]
                    body = form_new
                    if path.suffix == '.py' and m.group(1) == quote:
                        # Plain Python literal: escape only the delimiter that the new text adds.
                        body = re.sub(r'(?<!\\)' + re.escape(quote), '\\' + quote, body)
                    return m.group(1) + body + m.group(2)

                out = pattern.sub(repl, out)
        if out != text:
            if path.suffix == '.json':
                json.loads(out)
            else:
                compile(out, str(path), 'exec')
            path.write_text(out, encoding='utf-8')
            touched.append(path.relative_to(ROOT))
    return touched


def main():
    check = '--check' in sys.argv
    changed = 0
    swaps = []
    for name, entries in EDITS.items():
        path = RES / name
        text = path.read_text(encoding='utf-8')
        data = json.loads(text)
        for key, pair in entries.items():
            if key not in data['strings']:
                raise SystemExit(f'{name}: unknown key {key}')
            locs = data['strings'][key].get('localizations', {})
            for lang, new in zip(LANGS, pair):
                if new is None:
                    continue
                unit = locs.get(lang, {}).get('stringUnit')
                if unit is None:
                    raise SystemExit(f'{name}: {key} has no {lang} stringUnit')
                old = unit['value']
                if old == new:
                    continue
                if sorted(PLACEHOLDER.findall(old)) != sorted(PLACEHOLDER.findall(new)):
                    raise SystemExit(f'{name}: placeholder mismatch for {key} [{lang}]')
                changed += 1
                siblings = [k for k, v in data['strings'].items() if k != key and
                            v.get('localizations', {}).get(lang, {}).get('stringUnit', {}).get('value') == old and
                            entries.get(k, (None, None))[LANGS.index(lang)] in (None, old)]
                swaps.append((key, old, new, siblings))
                if check:
                    print(f'{name}\t{key}\t{lang}\t{old}\t→\t{new}')
                    continue
                text = replace_value(text, key, lang, old, new)
        if not check:
            json.loads(text)
            path.write_text(text, encoding='utf-8')
    print(f'{"pending" if check else "updated"} {changed} value(s)')
    if not check and swaps:
        for path in mirror(swaps):
            print(f'mirrored into {path}')


if __name__ == '__main__':
    main()
