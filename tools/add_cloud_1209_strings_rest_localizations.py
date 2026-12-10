#!/usr/bin/env python3
"""cloud-1209 strings-rest: zh-Hans + en for the home / activity / search / profile / settings / session
strings that were still hard-coded Chinese. Appends new keys at the end of Resources/Localizable.xcstrings
in Xcode's own layout (existing text is never rewritten), so parallel catalog PRs merge cleanly.
A key that already exists is left alone. Idempotent.

Usage: python3 tools/add_cloud_1209_strings_rest_localizations.py [--check]
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh)  — or key: ({'one': en1, 'other': enN}, zh) for an English plural.
S = {
    # 常用参与人 (AccountView)
    'participants.title': ('Saved participants', '常用参与人'),
    'participants.add': ('Add participant details', '新增参与人信息'),
    'participants.delete.title': ('Delete this participant?', '删除参与人信息？'),
    'participants.delete.message': ("This can't be undone. Delete anyway?", '删除后将无法恢复，请确认是否继续。'),
    'participants.delete.confirm': ('Delete', '确认删除'),
    'participants.saved.headline': ('Participant information saved', '参与人信息已保存'),
    'participants.saved.subtitle': ('Pick them right away when you sign up', '报名活动时可直接选用'),
    'participants.empty.title': ('No participants yet', '还没有参与人信息'),
    'participants.empty.message': ('Sign-ups need a contact. Add one here and pick it when you sign up.', '报名活动需要填写联系人；新增后可在报名时直接选用'),
    'participants.default.badge': ('Default', '默认'),
    'participants.default.set': ('Set as default', '设为默认'),
    'participants.action.edit': ('Edit', '编辑'),
    'participants.action.delete': ('Delete', '删除'),
    'participants.idLast4 %@': ('ID ending ****%@', '证件后四位 ****%@'),
    'participants.emergency %@': ('Emergency contact: %@', '紧急联系人：%@'),
    'participants.purpose': ('For sign-up contact and on-site check', '用于报名联系和到场核验'),
    'participants.edit.notice': ("Used for registration contact and arrival verification. These details aren't displayed publicly or used for delivery.", '用于报名联系和到场核验，不会公开展示，也不用于配送。'),
    'participants.edit.name.label': ('Name *', '姓名 *'),
    'participants.edit.name.placeholder': ("Participant's name", '输入参与人姓名'),
    'participants.edit.phone.label': ('Phone *', '手机号 *'),
    'participants.edit.phone.placeholder': ('Contact phone number', '输入联系手机号'),
    'participants.edit.phone.helper': ('Only for sign-up notices and on-site check', '仅用于报名通知与到场核验'),
    'participants.edit.idLast4.label': ('Last 4 of ID (optional)', '证件后四位（选填）'),
    'participants.edit.idLast4.placeholder': ('For events that check real names, e.g. 1234', '用于实名活动核验，如 1234'),
    'participants.edit.emergency.label': ('Emergency contact (optional)', '紧急联系人（选填）'),
    'participants.edit.emergency.placeholder': ('Name and phone, just in case', '姓名及电话，便于突发联系'),
    'participants.edit.default': ('Make default participant', '设为默认参与人'),
    'participants.edit.titleNew': ('New participant', '新增参与人'),
    'participants.edit.titleEdit': ('Edit participant', '编辑参与人'),
    'participants.edit.save': ('Save participant information', '保存参与人信息'),
    'participants.edit.nameRequired': ("Please enter the participant's name", '请填写参与人姓名'),
    'participants.edit.phoneInvalid': ('Please enter a valid phone number', '请填写正确的手机号'),

    # 主办取消 (ActivityHostCancelView)
    'activity.hostCancel.countUnknownMessage': ("The paid player count is unknown, so refunds can't be confirmed yet.", '已付款人数未知，暂不能确认退款。'),
    'activity.hostCancel.refundAll %lld': (
        {'one': "%lld paid player gets a full refund. This can't be undone, and the event is unlisted.",
         'other': "%lld paid players get a full refund. This can't be undone, and the event is unlisted."},
        '将给 %lld 位已付款玩家全额退款，不可撤销。活动同时下架。'),

    # 全局搜索 (GlobalSearchView)
    'globalSearch.map.compact': ('Map', '地图'),
    'globalSearch.map.explore': ('Find games on the map', '地图找局'),
    'globalSearch.mapKind.topic': ('Topic', '主题'),
    'globalSearch.mapKind.activity': ('Event', '活动'),
    'globalSearch.mapKind.club': ('Club', '俱乐部'),
    'globalSearch.mapKind.merchant': ('Shop', '商家'),

    # 首页 (HomeFeedView)
    'homeFeed.themeDeck.trigger': ('Topic showcase', '主题展台'),
    'homeFeed.featured.editorialClub': ('Chein Editors', '城瘾编辑部'),
    'homeFeed.continue.a11y': ('Continue where you left off', '继续上次游玩'),
    'homeFeed.continue.badge %@': ('Continue · %@', '继续上次游玩 · %@'),
    'homeFeed.continue.action': ('Continue', '继续'),

    # 主题展台 (HomeFeedView, CYThemeEntryDeckView)
    'themeDeck.headline': ('Explore city topics', '探索城市主题'),
    'themeDeck.subheadline': ("Pick tonight's city story", '选一场今晚的城市剧本'),
    'themeDeck.enter': ('Enter topic', '进入主题'),
    'themeDeck.back': ('Back to showcase', '返回展台'),
    'themeDeck.fallback.summary': ('Step into real streets with your companions and start tonight’s immersive city story.', '走进真实街区与同伴协作，开启今晚的沉浸式城市剧本探索。'),
    'themeDeck.fallback.category': ('City topic', '城市主题'),
    'themeDeck.curated.nightArchive.title': ('Night Archive', '暗夜档案馆'),
    'themeDeck.curated.nightArchive.category': ('Urban mystery', '都市悬疑'),
    'themeDeck.curated.nightArchive.summary': ('Follow neon street corners and old envelope clues to piece together the lost final chapter in the city night.', '循着街角霓虹与旧信封线索，在城市夜色中拼出失落的最后章节。'),
    'themeDeck.curated.nightArchive.meta': ('Immersive exploration · 2 hours', '沉浸探索 · 2 小时'),
    'themeDeck.curated.harborSignal.title': ('Harbor Echo', '港口回声'),
    'themeDeck.curated.harborSignal.category': ('On-site mystery', '实景推理'),
    'themeDeck.curated.harborSignal.summary': ('The dock fog hasn’t lifted. Three anonymous radio calls guide you and your companions through the old town.', '码头雾气未散，三段匿名无线电指引你与同伴穿越老城街区。'),
    'themeDeck.curated.harborSignal.meta': ('Team play · 90 min', '团队协作 · 90 分钟'),
    'themeDeck.curated.alleyChronicle.title': ('Old Lane Light', '旧巷拾光'),
    'themeDeck.curated.alleyChronicle.category': ('City roam', '城市漫游'),
    'themeDeck.curated.alleyChronicle.summary': ('Slow down through old streets and indie bookshops, collecting street stories and stamps that belong to tonight.', '放慢脚步走进老街与独立书店，收集只属于今晚的街头故事与印章。'),
    'themeDeck.curated.alleyChronicle.meta': ('Free roam · start anytime', '自由漫游 · 随时出发'),

    # 首页城市 (HomeSearchTabParityViews / SessionHomeFeedView) — city names double as display keys.
    '全国': ('Nationwide', '全国'),
    '选择城市': ('Select city', '选择城市'),
    '广州': ('Guangzhou', '广州'),
    '深圳': ('Shenzhen', '深圳'),
    '杭州': ('Hangzhou', '杭州'),
    '成都': ('Chengdu', '成都'),
    '武汉': ('Wuhan', '武汉'),
    '西安': ("Xi'an", '西安'),
    '南京': ('Nanjing', '南京'),
    '苏州': ('Suzhou', '苏州'),
    '天津': ('Tianjin', '天津'),
    '长沙': ('Changsha', '长沙'),
    '郑州': ('Zhengzhou', '郑州'),
    '青岛': ('Qingdao', '青岛'),
    '厦门': ('Xiamen', '厦门'),
    '昆明': ('Kunming', '昆明'),
    '沈阳': ('Shenyang', '沈阳'),
    '济南': ('Jinan', '济南'),
    '合肥': ('Hefei', '合肥'),

    # 主题路线地图 (TopicRouteMapAndTeamsSection)
    'topicRoute.map.straightLineBadge': ('Straight-line preview · road route coming', '直连预览 · 道路路线待生成'),

    # 个人资料 (ProfileEditView)
    'profile.edit.citySignature': ('Introduction', '城市签名'),

    # 离线 (SessionOfflineRetrySupport)
    'offline.reconnected.title': ('Back online', '网络已重新连接'),
    'offline.reconnected.syncing %lld': (
        {'one': 'Syncing %lld offline record', 'other': 'Syncing %lld offline records'},
        '正在同步 %lld 条离线记录'),
    'offline.reconnected.live': ('Live data is back', '已恢复实时数据连接'),
    'offline.recovery.headline': ('No internet connection', '暂无网络连接'),
    'offline.recovery.stillOffline': ('Still offline. Check your network settings and try again.', '仍处于离线状态，请检查网络设置后重试'),
    'offline.recovery.flashlight': ('Drag your finger to move the flashlight. Check your network and try again.', '手指拖动可移动手电筒光束，请检查网络后重试'),
    'offline.recovery.cachedTicket': ('Offline ticket wallet copy', '离线票夹缓存'),

    # 设置搜索关键词 (SettingsView) — matched in addition to the English words.
    'settings.search.words.sound': ('sound haptics vibration audio', '声音 触感 震动'),
    'settings.search.words.agreement': ('terms user agreement legal', '协议 条款'),
    'settings.search.words.privacy': ('privacy policy data', '隐私 政策'),
    'settings.search.words.about': ('about version build', '关于 版本'),
    'settings.search.words.marketing': ('marketing consent promotions coupons', '营销 偏好 授权'),
    'settings.search.words.roam': ('roam location consent tracking', '漫游 定位 授权'),
    'settings.search.words.close': ('close delete deregister account', '注销 删除 账号'),
    'settings.search.words.language': ('language english chinese', '语言 中文'),

    # 投诉与建议 (SettingsView)
    'feedback.title': ('Complaints & feedback', '投诉与建议'),
    'feedback.category.activityExperience': ('Event experience', '活动体验'),
    'feedback.category.merchantFulfillment': ('Shop service', '商家履约'),
    'feedback.category.orderTicketing': ('Orders & tickets', '订单票务'),
    'feedback.category.contentReport': ('Report content', '内容举报'),
    'feedback.category.featureSuggestion': ('Feature idea', '功能建议'),
    'feedback.description.tooLong': ('Please keep the details under 500 characters', '详细描述请控制在 500 字以内'),
    'feedback.description.tooShort': ('Please describe it in at least 5 characters', '请填写至少 5 字的详细描述'),
    'feedback.submit': ('Send feedback', '提交反馈'),
    'feedback.received': ('Got your feedback', '已收到你的反馈'),
    'feedback.reference %@': ('Reference %@', '受理编号 %@'),
    'feedback.intro': ('We read every piece of feedback and follow up within 1–3 business days.', '平台会认真核查每一条反馈，并在 1–3 个工作日内介入处理。'),
    'feedback.category.header': ('Feedback type', '反馈类型'),
    'feedback.description.label': ('Details *', '详细描述 *'),
    'feedback.description.placeholder': ('Tell us what happened or what you would like (at least 5 characters)…', '请详细描述遇到的问题或建议（至少 5 字）…'),
    'feedback.description.helper': ('5 to 500 characters', '至少 5 字，最多 500 字'),
    'feedback.contact.label': ('Contact (optional)', '联系方式（选填）'),
    'feedback.contact.placeholder': ('Phone or WeChat ID so support can reach you', '手机号或微信号，便于客服联系'),
    'feedback.contact.helper': ('Helps support follow up with you', '便于客服跟进处理结果'),
    'feedback.accepted': ('Received', '已受理'),
    'feedback.received.detail': ("We've logged your feedback and will get back to you within 1–3 business days by your contact or an in-app message.", '平台已登记你的反馈，将在 1–3 个工作日内通过预留联系方式或站内消息与你沟通。'),
    'feedback.reference.label': ('Reference', '受理编号'),
    'feedback.backToSettings': ('Back to Settings', '返回设置'),
    'feedback.sendAnother': ('Send more feedback', '继续提交其他反馈'),

    # 城瘾玩法指南 (ActivityBrowserView)
    'playGuide.entry': ('Play guide', '玩法指南'),
    'playGuide.category.coreModes': ('Core modes', '核心玩法'),
    'playGuide.category.docs': ('Play docs', '玩法文档'),
    'playGuide.readTime %@ %lld': ('%1$@ · %2$lld min read', '%1$@ · 约 %2$lld 分钟阅读'),
    'playGuide.tipHeader': ('Before you go', '出发小贴士'),
    'playGuide.paceLabel': ('Your pace', '出发节奏'),
    'playGuide.bubbles.title': ('Four ways to play in a minute', '一分钟看懂四种玩法'),
    'playGuide.bubbles.hint': ('Tap to expand', '轻点展开'),
    'playGuide.faq.title': ('FAQ', '常见问题'),
    'playGuide.faq.hint': ('Read before you go', '行前必看'),
    'playGuide.hero.title': ('Four ways to play, start anytime', '四种玩法，即开即玩'),
    'playGuide.hero.subtitle': ('No rules to learn first. Pick a way to set out and the city tells the rest.', '不用先学规则。挑一种出发方式，城市自己会讲下去。'),
    'playGuide.docs.title': ('Play docs', '玩法文档'),
    'playGuide.docs.subtitle': ('Rules and play details', '规则与玩法细节'),
    'playGuide.menu.more': ('More', '更多操作'),
    'playGuide.menu.bookmark': ('Save this guide', '收藏这份指南'),
    'playGuide.menu.unbookmark': ('Remove from saved', '取消收藏指南'),
    'playGuide.menu.reset': ('Reset reading history', '重置阅读记录'),
    'playGuide.reset.title': ('Reset reading history?', '重置阅读记录？'),
    'playGuide.reset.subtitle': ("This clears the saved mark on this guide on this device. Your topic progress isn't affected.", '将清除这篇玩法指南的本地收藏标记，不影响已购买的主题进度。'),
    'playGuide.reset.cancel': ('Keep reading', '再看看'),
    'playGuide.reset.confirm': ('Reset', '确认重置'),
    'playGuide.pace.casual.title': ('Easy stroll · 1–2 hours', '轻松慢走 · 1–2 小时'),
    'playGuide.pace.casual.subtitle': ('Great for a first try, stop whenever', '适合初次体验，随走随停'),
    'playGuide.pace.story.title': ('Deep story · 2–3 hours', '沉浸剧情 · 2–3 小时'),
    'playGuide.pace.story.subtitle': ('Audio clues and chapter puzzles', '含音频线索与章节推理'),
    'playGuide.pace.team.title': ('Team up · about 3 hours', '多人组队 · 约 3 小时'),
    'playGuide.pace.team.subtitle': ('Unlock together with a partner or friends', '双人或好友协作解锁'),
    'playGuide.faq.solo.q': ('Can I play solo? Do I need a team first?', '一个人可以玩吗？需要提前组队吗？'),
    'playGuide.faq.solo.a': ('Head out on your own anytime. Self-guided topics and check-in exploration both start with just you, no headcount needed and no fixed start time.', '随时可以独自出发。自游主题与探索打卡模式均支持 1 人即开即玩，不需要凑齐人数，也不受固定开场时间限制。'),
    'playGuide.faq.pause.q': ('Can I pause and pick it up another day?', '中途有事可以暂停，改天继续吗？'),
    'playGuide.faq.pause.a': ('Yes. Your chapter progress, unlocked clues and check-ins save to your account. Come back to the stop and carry right on.', '支持。你的章节进度、已解锁线索与打卡记录会自动保存在当前账号下，下次回到对应点位即可无缝接着玩。'),
    'playGuide.faq.location.q': ('Do I have to be there to unlock the next stop?', '必须到达现场才能解锁下一站吗？'),
    'playGuide.faq.location.a': ('Most stops unlock by location or a scan near the real street, which keeps it immersive. Some topics let you preview chapter 1 at home or start remotely.', '大部分站点需在真实街区附近触发定位或扫码核销，确保沉浸感；部分主题的第一章支持在家预览或远程开篇。'),
    'playGuide.faq.refund.q': ('Booked the wrong session or can no longer go?', '买错场次或临时去不了怎么办？'),
    'playGuide.faq.refund.a': ('Check the refund and change rules for unused passes and tickets in your ticket wallet. For weather or other special cases, contact the host club to reschedule.', '未核销的自游通行证与活动票据可在票夹中查看退改规则；若遇天气等特殊情况，也可联系主办俱乐部协调改期。'),

    'playGuide.orienteering.tag': ('Team · in order', '组队 · 按顺序'),
    'playGuide.orienteering.title': ('City orienteering', '城市定向'),
    'playGuide.orienteering.subtitle': ('Check in stop by stop and set off together at start time. Great for groups and routes with story or a race feel.', '按顺序打卡通关，到点了大家一起出发。适合约人、适合有剧情与竞速节奏的路线。'),
    'playGuide.orienteering.s1.heading': ('Forming a team before you go', '出发前如何组队'),
    'playGuide.orienteering.s1.body': ('After signing up for a session, create or join a team. When the countdown ends, the whole team unlocks the first task location at once, and everyone’s check-ins sync live.', '报名场次后可创建或加入小队。开赛倒计时结束时，全队同步解锁第一个任务坐标，队内成员的打卡进度会实时同步。'),
    'playGuide.orienteering.s2.heading': ('Stop by stop', '按站点顺序推进'),
    'playGuide.orienteering.s2.body': ('Each time you reach a real spot in the city, your location and on-site clues unlock the next stop. At a fork, check teammates’ positions and route hints so no one falls behind.', '每抵达一个真实城市点位，系统通过定位与现场线索验证解锁下一站。遇到岔路时可查看队友位置与路线提示，不必担心掉队。'),
    'playGuide.orienteering.s3.heading': ('Finish results and badges', '完赛结算与勋章'),
    'playGuide.orienteering.s3.body': ('Check in at the finish to get your team time, rank and a digital badge, and share your route to the Square in one tap.', '完成终点打卡后立即生成队伍耗时、排名与专属电子勋章，支持一键生成完赛轨迹分享到广场。'),
    'playGuide.orienteering.tip': ('Wear comfy walking shoes and meet your team near the start 15 minutes early to calibrate location.', '建议穿着舒适步行鞋，提前 15 分钟在起点附近完成小队集结与定位校准。'),

    'playGuide.freeExplore.tag': ('Anytime · on your own', '随时 · 自己走'),
    'playGuide.freeExplore.title': ('Free exploration', '自由探索'),
    'playGuide.freeExplore.subtitle': ('Every stop is open, start wherever you like. Grab a pass and play anytime, no waiting for a group.', '点位全开，想从哪个开始都行。买张通行证随时开玩，不用等人凑齐。'),
    'playGuide.freeExplore.s1.heading': ('No set order, plan your way', '无固定顺序，随心规划'),
    'playGuide.freeExplore.s1.body': ('All stops on a free exploration route open on the map at once. Start at the nearest café, bookshop or corner landmark, walk half today and finish at the weekend.', '自由探索路线的全部点位在地图上同时开放。你可以就近从咖啡馆、书店或街角地标开始，今天走一半、周末再接着走完。'),
    'playGuide.freeExplore.s2.heading': ('Passes work right away', '通行证即买即用'),
    'playGuide.freeExplore.s2.body': ('Once you claim or buy a free exploration pass, pick up where you left off from your ticket wallet anytime while it’s valid. Travel light on your own, or bring friends to wander and take photos.', '领取或购买自由探索通行证后，在有效期内随时从票夹继续上次进度。支持单人轻装出行，也欢迎拉上朋友边逛边拍。'),
    'playGuide.freeExplore.tip': ('Tap “Continue exploring” on the event page or in your ticket wallet to resume the stops you haven’t checked in yet.', '在活动页或票夹中点击「继续探索」，可随时恢复未打卡的剩余点位。'),

    'playGuide.mystery.tag': ('On-site · branching story', '实景 · 分支叙事'),
    'playGuide.mystery.title': ('Story mystery', '剧情解谜'),
    'playGuide.mystery.subtitle': ('The whole block becomes an immersive stage. Building details, on-site clues and your choices drive the ending.', '把整座街区变成沉浸式舞台，结合建筑细节、现场线索与分支选择推动故事结局。'),
    'playGuide.mystery.s1.heading': ('Read the clues around you', '读懂环境里的线索'),
    'playGuide.mystery.s1.body': ('Answers hide in real door numbers, inscriptions, sculptures and shop signs. Look closely, combine the evidence you hold, then enter a code or trigger an interaction to move the chapter on.', '谜题答案藏在真实街道的门牌、铭文、雕塑与店招里。仔细观察现场并结合手头证据，输入密码或触发互动机关即可推进章节。'),
    'playGuide.mystery.s2.heading': ('Multiple endings and built-in hints', '多结局与内置提示'),
    'playGuide.mystery.s2.body': ('Choices at key moments shape where the story goes. Stuck for over 3 minutes? Open tiered hints anytime for a nudge without spoilers.', '关键节点的选择会影响后续剧情走向。如果卡关超过 3 分钟，可随时打开分级提示，在不剧透的前提下获得方向指引。'),
    'playGuide.mystery.tip': ('Playing a story route at night or in the rain? Stick to well-lit areas. Bluetooth earbuds make the audio more immersive.', '夜间或雨天游玩剧情路线时，优先留意安全照明区域，蓝牙耳机可获得更好的语音沉浸感。'),

    'playGuide.roam.tag': ('No finish · stroll and stamp', '无终点 · 散步集章'),
    'playGuide.roam.title': ('Roam and stamp', '漫游集章'),
    'playGuide.roam.subtitle': ('Lift the City Fog as you walk, with no tasks and no finish line. A stroll on the way or a quick neighborhood stamp all counts.', '边走边点亮城市迷雾，没有任务也没有终点。顺路散个步、顺手盖枚街区印章都算数。'),
    'playGuide.roam.s1.heading': ('Walk to lift the fog', '走过即点亮迷雾'),
    'playGuide.roam.s1.body': ('Turn on roam and your walking trail clears the fog on the map, adding up the area you explored and cities you crossed into your own city heat map.', '开启漫游模式后，你的步行轨迹会自动擦除地图迷雾，累计探索面积与跨城足迹，生成专属城市热力图。'),
    'playGuide.roam.s2.heading': ('Collect neighborhood stamps', '收集街区限定印章'),
    'playGuide.roam.s2.body': ('Pass a partner indie shop or city landmark and get close to collect a digital stamp. Complete a series to unlock a limited title and a 3D badge.', '路过合作独立店铺或城市地标时，靠近即可触发电子集章。集齐同系列印章可解锁限定称号与 3D 徽章。'),
    'playGuide.roam.tip': ('With background location on, walks are tracked even when your phone is locked. End the roam to see what you lit up.', '开启后台定位权限后锁屏散步同样记录轨迹，结束漫游即可查看本次点亮战报。'),

    'playGuide.starter.tag': ('Start here', '新手必看'),
    'playGuide.starter.title': ('First time with Chein: a 3-minute pre-departure checklist', '第一次参加城瘾：出发前 3 分钟清单'),
    'playGuide.starter.subtitle': ('Battery, location permission, team meetup and on-site check-in, all in one read.', '电量、定位权限、小队集结与现场签到一文看懂。'),
    'playGuide.starter.s1.heading': ('Check location and notification permissions', '确认定位与通知权限'),
    'playGuide.starter.s1.body': ('Before starting a route, allow “While Using the App” location with Precise Location on, so check-in stops recognize you in seconds.', '进入路线前请允许「使用 App 期间定位」与精确位置，确保抵达街区打卡点时能秒级识别。'),
    'playGuide.starter.s2.heading': ('Find your check-in code and route brief in the ticket wallet', '查看票夹核销码与路线简报'),
    'playGuide.starter.s2.body': ('After you sign up, your digital pass lands in the “Tickets” tab. Before the start, preview the meeting point, estimated walking distance and supply tips.', '报名成功后，电子通行证会自动收纳在底部「票夹」中。开赛前可先预览集合点、预计步行里程与补给建议。'),
    'playGuide.starter.tip': ('If the signal is weak on site, the app caches unlocked chapters and syncs your check-ins when you’re back online.', '若现场信号较弱，App 会自动缓存已解锁章节内容，恢复网络后同步打卡记录。'),

    'playGuide.teamRules.tag': ('Rules', '规则说明'),
    'playGuide.teamRules.title': ('Team timing, time penalties and leaderboard rules', '小队计时、补时与排行榜判定规则'),
    'playGuide.teamRules.subtitle': ('How city orienteering scores are calculated and how ties are ranked.', '了解城市定向冲榜成绩如何计算，以及同分时的排序方式。'),
    'playGuide.teamRules.s1.heading': ('One start signal, clock stops at the finish', '统一发令与终点停表'),
    'playGuide.teamRules.s1.body': ('The clock starts when the captain checks in at the start, and stops when all required stops are done and the finish is checked in.', '城市定向以队长触发起点签到为计时开始，全部必达点位完成并在终点核销时停止计时。'),
    'playGuide.teamRules.s2.heading': ('Fair play and hint penalties', '公平竞赛与提示扣时'),
    'playGuide.teamRules.s2.body': ('Some race topics add a fixed time penalty when you use the final-answer hint. The rule card at the start of the route has the details.', '部分竞速主题在使用终极答案提示时会附带固定加时，具体以路线开篇规则卡为准。'),
    'playGuide.teamRules.tip': ('Follow traffic rules on the route. Never climb fences or enter closed areas.', '路线途中请严格遵守交通规则，禁止翻越围栏或进入未开放区域。'),
}


def esc(value):
    return json.dumps(value, ensure_ascii=False)


def unit(value, indent):
    pad = ' ' * indent
    return (f'{{\n{pad}  "stringUnit" : {{\n{pad}    "state" : "translated",\n'
            f'{pad}    "value" : {esc(value)}\n{pad}  }}\n{pad}}}')


def entry(en, zh):
    if isinstance(en, dict):
        en_text = ('{\n          "variations" : {\n            "plural" : {\n'
                   f'              "one" : {unit(en["one"], 14)},\n'
                   f'              "other" : {unit(en["other"], 14)}\n'
                   '            }\n          }\n        }')
    else:
        en_text = unit(en, 8)
    return ('{\n      "extractionState" : "manual",\n      "localizations" : {\n'
            f'        "en" : {en_text},\n        "zh-Hans" : {unit(zh, 8)}\n      }}\n    }}')


def main(argv):
    text = CATALOG.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    missing = {k: v for k, v in S.items() if k not in existing}
    if '--check' in argv:
        print(f'{len(missing)} strings-rest key(s) missing')
        return 1 if missing else 0
    if not missing:
        print('strings-rest: all keys present')
        return 0
    tail = text.rstrip()
    # The file ends with the closing of "strings" and then other top-level members (e.g. "version").
    marker = '\n  },\n  "version"'
    at = text.rfind(marker)
    if at == -1:
        raise SystemExit('unexpected catalog layout')
    block = ''.join(f',\n    {esc(k)} : {entry(en, zh)}' for k, (en, zh) in missing.items())
    text = text[:at] + block + text[at:]
    json.loads(text)
    CATALOG.write_text(text, encoding='utf-8')
    print(f'{len(missing)} strings-rest strings written')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
