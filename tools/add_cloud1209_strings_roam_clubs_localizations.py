#!/usr/bin/env python3
"""cloud-1209 lane strings-roam-clubs: zh-Hans + en for the roam / city / club / square / badge-wall strings.

Idempotent. New keys are inserted as text in Xcode's own catalog layout (`"key" : value`) just before the end of
`strings`, so existing entries stay byte-identical. An existing key gets its en / zh-Hans values replaced in place
(the file is then re-serialized only if such a replacement was needed). An English value given as a pair is an Xcode
plural variation (`one` / `other`); Chinese stays a single stringUnit.

Usage: python3 -B tools/add_cloud1209_strings_roam_clubs_localizations.py
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en or (en_one, en_other), zh-Hans)
S = {
    'roam.history.merged.chip': ('Merged history', '合并历史'),
    'roam.history.nearbyTeamsMap.chip': ('Nearby teams map', '附近队伍地图'),
    'roam.history.fallbackTitle': ('City roam', '城市漫游'),
    'roam.history.pin.team': ('Roam squad', '漫游小队'),
    'roam.history.pin.leader': ('Chein leader', '城瘾领队'),
    'roam.citynodeCode.open': ('Show stop redeem code', '出示据点核销码'),
    'roam.citynodeCode.fallbackStore': ('Roam stop', '漫游据点'),
    'roam.citynodeCode.title': ('Redeem code', '据点核销码'),
    'roam.citynodeCode.missing.title': ("This code won't open", '这个核销码打不开'),
    'roam.citynodeCode.missing.body': ('The link is missing its stop. Go back to the stop page and open it again.', '链接缺少据点参数，请回据点页重新进入'),
    'roam.citynodeCode.validity %lld': ('Valid · refreshes in %llds', '有效 · %llds 后自动刷新'),
    'roam.citynodeCode.hint': ('Show it to the merchant to scan and get your coupon', '出示给商家扫码，即可领取优惠券'),
    'roam.citynodeCode.qr.a11y': ('Stop redeem QR code', '据点核销二维码'),
    'roam.citynodeCode.qrFailed': ("The QR code didn't generate. Try again.", '核销码二维码没能生成，请重试'),
    'roam.citynodeCode.digits.label': ('Redeem code', '核销凭证码'),
    'roam.citynodeCode.copied': ('Code copied', '已复制核销码'),
    'roam.citynodeCode.copy': ('Copy code', '复制核销码'),
    'roam.citynodeCode.refresh': ('Refresh code now', '立即刷新核销码'),
    'roam.live.dock.ghost.on': ('Hidden', '已隐身'),
    'roam.live.dock.ghost': ('Hide', '隐身'),
    'roam.live.dock.tracking': ('Tracking', '追踪中'),
    'roam.live.dock.leading': ('Leading', '领航中'),
    'roam.live.dock.track': ('Track', '追踪'),
    'roam.live.dock.team': ('Team', '队伍'),
    'roam.live.dock.team.count %lld': ('Team · %lld', '队伍 · %lld'),
    'roam.live.dock.camera': ('Photo', '拍照'),
    'roam.live.rail.teamList.a11y': ('Nearby teammates', '附近队友列表'),
    'roam.live.rail.recenter.a11y': ('Back to my location', '回到当前位置'),
    'roam.live.runner.initialFallback': ('?', '友'),
    'roam.live.runner.online': ('Online', '在线'),
    'roam.live.tracking.distance %@ %@': ('Tracking · %1$@ · %2$@', '正在追踪 · %1$@ · %2$@'),
    'roam.live.tracking %@': ('Tracking · %@', '正在追踪 · %@'),
    'roam.live.tracking.a11y %@': ('%@. Tap to return to yourself.', '%@，轻点回到自己'),
    'roam.nearbyTeam.hostFallback': ('Captain', '队长'),
    'roam.nearbyTeam.join': ('Join team', '加入队伍'),
    'roam.nearbyTeam.view': ('View team', '查看队伍'),
    'roam.nearbyTeam.titleFallback': ('Nearby squad', '附近小队'),
    'roam.nearbyTeam.spotFallback': ('Nearby meetup spot', '附近集合点'),
    'roam.nearbyTeam.joined %lld %lld': ('%1$lld/%2$lld joined', '%1$lld/%2$lld 人'),
    'roam.hangout.spotsLeft %lld': (('%lld spot left', '%lld spots left'), '余 %lld 位'),
    'roam.hangout.full': ('Full', '已满员'),
    'roam.passport.replayIntro': ('Opening', '开场动画'),
    'roam.passport.subtitle': ('Chein roam passport', '城瘾漫游护照'),
    'roam.passport.zoneProgress': ('Zone stamp progress', '区域印章进度'),
    'roam.opening.cityFallback': ('City roam', '城市漫游'),
    'roam.opening.subtitle': ('Part the fog and record every step', '拨开迷雾，记录你的每一步'),
    'roam.opening.enter': ('Start roaming', '进入漫游'),
    'roam.opening.tapHint': ('Tap anywhere to enter', '轻点任意处进入'),
    'roam.hangout.taxonomy.all': ('All', '全部'),
    'roam.hangout.taxonomy.cafe': ('Coffee & tea', '咖啡茶饮'),
    'roam.hangout.taxonomy.bar': ('Bars', '小酒馆'),
    'roam.hangout.taxonomy.venue': ('Shows & exhibits', '展演空间'),
    'roam.hangout.taxonomy.bookstore': ('Bookshops', '书店买手'),
    'roam.hangout.taxonomy.nightwalk': ('Night walks', '城市夜游'),
    'roam.hangout.taxonomy.all.subtitle': ('Every city hangout nearby', '附近全部城市聚会'),
    'roam.hangout.taxonomy.cafe.subtitle': ('Pour-overs · specials · slow afternoon chats', '手冲 · 特调 · 午后漫谈'),
    'roam.hangout.taxonomy.bar.subtitle': ('Craft beer · jazz · late-night talks', '精酿 · 爵士 · 微醺夜话'),
    'roam.hangout.taxonomy.venue.subtitle': ('Exhibits · gigs · theatre friends', '看展 · 演出 · 剧场同好'),
    'roam.hangout.taxonomy.bookstore.subtitle': ('Indie bookshops · finds · city strolls', '独立书店 · 选物 · 城市漫步'),
    'roam.hangout.taxonomy.nightwalk.subtitle': ('Riverside walks · street photos · city lights', '滨江夜行 · 街头摄影 · 城市光影'),
    'roam.hangout.hostedBy %@': ('Hosted by %@', '%@ 发起'),
    'roam.hangout.inCount %lld %lld': ('%1$lld/%2$lld in', '%1$lld/%2$lld 人在局'),
    'roam.hangout.joined.cancel': ('Joined · Cancel', '已加入 · 取消报名'),
    'roam.hangout.join': ("I'm in", '报名入局'),
    'roam.hangout.sample.cafe.title': ('Pour-overs, bead art and film chat on Anfu Road', '安福路手冲拼豆与胶片闲聊'),
    'roam.hangout.sample.cafe.spot': ('Yongkang Road · indie café', '永康路 · 独立咖啡馆'),
    'roam.hangout.sample.cafe.time': ('Today 3:30 PM', '今天 15:30'),
    'roam.hangout.sample.bar.title': ('Vinyl jazz and a shared table', '黑胶爵士微醺拼桌局'),
    'roam.hangout.sample.bar.spot': ('Julu Road · hidden bar', '巨鹿路 · 隐秘小酒馆'),
    'roam.hangout.sample.bar.time': ('Tonight 8:30 PM', '今晚 20:30'),
    'roam.hangout.sample.venue.title': ('Photo show walk-through and after-talk', '当代影像展同行导览与映后谈'),
    'roam.hangout.sample.venue.spot': ('West Bund · arts space', '西岸 · 艺术展演空间'),
    'roam.hangout.sample.venue.time': ('Tomorrow 2:00 PM', '明天 14:00'),
    'roam.hangout.sample.bookstore.title': ('Blind-pick book swap at an indie bookshop', '独立书店盲选一本书交换计划'),
    'roam.hangout.sample.bookstore.spot': ('Yuyuan Road · bookshop collective', '愚园路 · 书店买手集合店'),
    'roam.hangout.sample.bookstore.time': ('Sat 4:00 PM', '周六 16:00'),
    'roam.hangout.sample.nightwalk.title': ('Suzhou Creek night walk and neon street shots', '苏州河沿岸城市夜游与霓虹扫街'),
    'roam.hangout.sample.nightwalk.spot': ('North Bund · riverside trail start', '北外滩 · 河畔步道起点'),
    'roam.hangout.sample.nightwalk.time': ('Tonight 9:00 PM', '今晚 21:00'),
    'roam.hangout.sample.name.linyu': ('Lin Yu', '林屿'),
    'roam.hangout.sample.name.ali': ('A Li', '阿梨'),
    'roam.hangout.sample.name.chenmo': ('Chen Mo', '陈默'),
    'roam.hangout.sample.name.zhouxiao': ('Zhou Xiao', '周骁'),
    'roam.hangout.sample.name.subai': ('Su Bai', '苏白'),
    'roam.hangout.sample.name.lunian': ('Lu Nian', '陆念'),
    'roam.hangout.sample.name.jiahe': ('Jia He', '嘉禾'),
    'roam.hangout.sample.name.shenqing': ('Shen Qing', '沈清'),
    'roam.hangout.sample.name.yanxi': ('Yan Xi', '言蹊'),
    'roam.hangout.sample.name.xiazhi': ('Xia Zhi', '夏至'),
    'roam.hangout.sample.name.nanfeng': ('Nan Feng', '南风'),
    'roam.hangout.sample.name.qinghe': ('Qing He', '清和'),
    'roam.hangout.sample.name.gucheng': ('Gu Cheng', '顾城'),
    'roam.hangout.sample.name.beichen': ('Bei Chen', '北辰'),
    'roam.hangout.sample.name.zhiqiu': ('Zhi Qiu', '知秋'),
    'club.ai.adopted.banner': ('AI plan adopted (copied to clipboard)', '已采用 AI 策划方案（已复制到剪贴板）'),
    'club.ai.adopted.clear': ('Clear', '清除'),
    'club.ai.adopted.createClub': ('Create a club', '前往创建俱乐部'),
    'club.ai.preset.jinganNight.label': ("Jing'an by night", '静安夜游'),
    'club.ai.preset.jinganNight.prompt': ("Jing'an, couples, evening city walk, 90 min", '静安 情侣 夜间 Citywalk 90分钟'),
    'club.ai.preset.jinganNight.style': ('Laid-back film vibes', '胶片松弛感'),
    'club.ai.preset.bundFamily.label': ('Bund with kids', '外滩亲子'),
    'club.ai.preset.bundFamily.prompt': ('The Bund, family, half day, city check-ins', '外滩 亲子 半天 城市打卡'),
    'club.ai.preset.bundFamily.style': ('Light science exploring', '轻探索科普'),
    'club.ai.preset.suzhouPhoto.label': ('Suzhou Creek photo walk', '苏州河摄影'),
    'club.ai.preset.suzhouPhoto.prompt': ('Suzhou Creek, photography, walk, 2 hours', '苏州河 摄影 徒步 2小时'),
    'club.ai.preset.suzhouPhoto.style': ('Architecture and light', '建筑光影'),
    'club.ai.preset.retroCafe.label': ('Retro café meetup', '复古咖啡局'),
    'club.ai.preset.retroCafe.prompt': ('Former French Concession, indie cafés, easy socializing', '法租界 独立咖啡馆 轻社交'),
    'club.ai.preset.retroCafe.style': ('Slow conversations', '慢节奏对话'),
    'club.ai.disclaimer': ("AI-assisted and for reference only. It won't create a channel or event for you.", '内容由 AI 辅助生成，仅供参考，不会自动创建频道或活动。'),
    'club.ai.adopted.toast': ('AI channel plan adopted', '已采用 AI 频道方案'),
    'club.ai.header.title': ('Plan a channel and event with AI', 'AI 策划频道与活动'),
    'club.ai.header.body': ('Pick a vibe or write your idea to get a channel identity, badge copy and a welcome note on the spot.', '选一个氛围或写下你的想法，实时生成频道身份、徽章文案与开场欢迎语。'),
    'club.ai.input.label': ('Channel / event idea', '频道 / 活动想法'),
    'club.ai.generate': ('Generate plan', '生成方案'),
    'club.ai.regenerate': ('Try another', '换一版'),
    'club.ai.preview.welcome': ('Channel welcome', '频道欢迎语'),
    'club.ai.preview.storyline': ('Event storyline', '活动故事线'),
    'club.ai.preview.nodes %lld': ('Suggested route stops · %lld', '推荐路线节点 · %lld'),
    'club.ai.preview.promo': ('Promo copy', '宣传文案'),
    'club.ai.preview.copied': ('Copied', '已复制'),
    'club.ai.preview.copy': ('Copy', '复制'),
    'club.ai.plan.styleFallback': ('Light city exploring', '城市轻探索'),
    'club.ai.plan.suffix.roam': ('· Roam cut', '· 漫游版'),
    'club.ai.plan.suffix.spark': ('· Spark cut', '· 灵感局'),
    'club.ai.plan.subtitle %@ %lld': ('%1$@ · about %2$lld min · squad-ready', '%1$@ · 约 %2$lld 分钟 · 小队可成行'),
    'club.ai.plan.duration %lld': ('About %lld min', '约 %lld 分钟'),
    'club.ai.plan.tag.checkin': ('Interactive check-ins', '互动打卡'),
    'club.ai.plan.welcome %@': ("Welcome to the channel! Pack light: tonight we turn %@ into a city story that's ours alone.", '欢迎加入频道！带上轻便装备，今晚一起把%@走成一条只属于我们的城市故事线。'),
    'club.ai.plan.storyline': ('Kick off with an icebreaker at the meetup spot, then three street-corner observations and light challenges along the way, all at an easy pace.', '从集合破冰出发，沿途穿插 3 个街角观察与轻量互动点位，在轻松节奏里完成整场城市探索。'),
    'club.ai.plan.node.start': ('Meetup · icebreaker and first clue at a corner café', '集合点 · 街角咖啡馆破冰领线索'),
    'club.ai.plan.node.middle': ('Midway · hidden signs and light-and-shadow photos', '中段点位 · 隐藏招牌与光影合拍'),
    'club.ai.plan.node.finish': ('Finish · recap, sharing and badge stamps', '终点站 · 复盘分享与徽章盖章'),
    'club.ai.plan.promo %@ %lld %@': ('%1$@: companions wanted! A %2$lld-min %3$@ outing, played on foot with your squad. Tap into the channel to save a seat.', '【%1$@】招募同伴！约 %2$lld 分钟%3$@体验，小队边走边玩，点进频道占座。'),
    'club.ai.promo.copied.title': ('Promo copy copied', '已复制宣传文案'),
    'club.ai.promo.copied.subtitle': ('Paste it into the channel or your socials', '可直接粘贴到频道或社交平台'),
    'square.talent.title': ('Top creators', '达人榜'),
    'square.talent.category.all': ('All', '全部'),
    'square.talent.category.orienteering': ('City orienteering', '城市定向'),
    'square.talent.category.freeExplore': ('Free exploration', '自由探索'),
    'square.talent.category.mystery': ('Story puzzles', '剧情解谜'),
    'square.talent.category.roam': ('Roam stamps', '漫游集章'),
    'square.talent.hero.title': ('City route creators', '城市路线创作者榜单'),
    'square.talent.hero.body': ('Meet the club hosts weaving city orienteering, free exploration and real-world puzzles', '发掘正在编织城市定向、自由探索与实景解谜的俱乐部主理人'),
    'square.talent.metric.routes': ('Routes', '路线'),
    'square.talent.metric.plays': ('Plays', '游玩人次'),
    'square.talent.viewProfile': ('View profile', '查看主页'),
    'square.talent.following': ('Following', '已关注'),
    'square.talent.follow': ('Follow', '关注'),
    'square.talent.featuredRoute': ('Featured route', '代表路线'),
    'square.talent.playedCount %lld': (('Played %lld time', 'Played %lld times'), '%lld 人次玩过'),
    'square.talent.host.following': ('Following this host', '已关注主理人'),
    'square.talent.host.follow': ('Follow host', '关注主理人'),
    'mapCore.locationShare.missing.count %lld': ('%lld to confirm', '%lld 项待确认'),
    'mapCore.locationShare.missing.label': ('Disclosures to confirm', '待确认告知项'),
    'mapCore.locationShare.start': ('Start precise sharing', '开始精准共享'),
    'mapCore.locationShare.stop': ('Stop sharing now', '立即停止共享'),
    'objects.badge.showroom.open': ('3D showcase', '3D 展台'),
    'objects.badge.identity.fallbackName': ('Identity badge', '身份徽章'),
    'objects.badge.identity.lit': ('Identity badge lit', '已点亮身份章'),
    'objects.badge.identity.unlit': ('Identity badge not lit yet', '待点亮身份章'),
    'objects.badge.identity.story': ('Light up this identity badge by exploring and connecting across the city.', '在城市探索与连接中点亮这枚身份徽章。'),
    'objects.badge.medal.city': ('City medal', '城市纪念章'),
    'objects.badge.medal.achievement': ('Achievement badge', '成就徽章'),
    'objects.badge.medal.story': ('A medal of your own for exploring city stops.', '完成城市据点探索后获得的专属纪念章。'),
    'objects.badge.default.title': ('Chein explorer', '城瘾探索者'),
    'objects.badge.default.story.first': ('Head out to explore city stops and topic routes and light up your first 3D metal badge.', '出发探索城市据点与主题路线，点亮你的第一枚立体金属勋章。'),
    'objects.badge.default.story': ('Explore city stops and topic routes to light up your own metal badge.', '探索城市据点与主题路线，点亮属于你的金属勋章。'),
    'objects.badge.ring.a11y %lld %lld': ('Badges unlocked: %1$lld of %2$lld', '已点亮 %1$lld 枚，共 %2$lld 枚'),
    'objects.badge.rarity.common': ('Common', 'COMMON · 普通'),
    'objects.badge.rarity.rare': ('Rare', 'RARE · 稀有'),
    'objects.badge.rarity.epic': ('Epic', 'EPIC · 史诗'),
    'objects.badge.rarity.legendary': ('Legendary', 'LEGENDARY · 传说'),
    'objects.badge.rarity.mythic': ('Mythic', 'MYTHIC · 神话'),
    'objects.badge.showroom.title': ('3D badge showcase', '3D 勋章展台'),
    'objects.badge.showroom.hint.a11y': ('Drag to rotate the 3D badge. Double-tap to reset the view.', '拖动旋转 3D 勋章，双击重置视角'),
    'objects.badge.back.mark': ('Chein · Collector stamp', '城瘾 · 典藏印记'),
    'objects.badge.back.collected': ('Collected', '已收录'),
    'objects.badge.back.locked': ('Not unlocked yet', '尚未解锁'),
    'objects.badge.showroom.reset': ('Reset view', '重置视角'),
    'objects.badge.showroom.hint.reduced': ('Reduced motion is on · drag to rotate by hand', '已减少动态效果 · 拖动可手动旋转视角'),
    'objects.badge.showroom.hint': ('Drag any way to rotate the 3D badge · double-tap to reset', '拖动任意角度旋转 3D 勋章 · 双击重置视角'),
    'city.deed.rentPerVisit.a11y %lld': (('%lld point per visit', '%lld points per visit'), '每次到访 %lld 积分'),
    'city.territory.upgradeTo %@': ('Upgrade to %@', '升到 %@'),
    'npcChat.records.cleared.none': ('No chat records to clear', '没有需要清除的对话'),
    'npcChat.records.cleared %lld': (('Cleared %lld chat record', 'Cleared %lld chat records'), '已清除 %lld 条对话'),
    'square.talent.level.l5': ('L5 Area planner', 'L5 区域策划方'),
    'square.talent.level.l4': ('L4 City operator', 'L4 城市运营者'),
    'square.talent.level.l3': ('L3 Seasoned host', 'L3 成熟主理人'),
    'square.talent.tag.nightOrienteering': ('Night orienteering', '夜行定向'),
    'square.talent.tag.mystery': ('Story puzzles', '剧情解谜'),
    'square.talent.tag.oldBuildings': ('Old buildings', '老建筑'),
    'square.talent.tag.freeExplore': ('Free exploration', '自由探索'),
    'square.talent.tag.indieCoffee': ('Indie coffee', '独立咖啡'),
    'square.talent.tag.roamStamps': ('Roam stamps', '漫游集章'),
    'square.talent.tag.history': ('History digs', '历史考据'),
    'square.talent.tag.duo': ('Duo co-op', '双人合作'),
    'square.talent.tag.bikeStroll': ('Bike & stroll', '骑行散步'),
    'square.talent.tag.bookshops': ('Indie bookshops', '小众书店'),
    'square.talent.tag.orienteering': ('City orienteering', '城市定向'),
    'square.talent.tag.techLandmarks': ('Tech landmarks', '科技地标'),
    'square.talent.tag.teamRace': ('Team races', '团队竞速'),
    'square.talent.tag.arcades': ('Arcade streets', '骑楼老街'),
    'square.talent.tag.food': ('Food check-ins', '美食打卡'),
    'square.talent.city.shanghai': ('Shanghai', '上海'),
    'square.talent.city.chengdu': ('Chengdu', '成都'),
    'square.talent.city.beijing': ('Beijing', '北京'),
    'square.talent.city.hangzhou': ('Hangzhou', '杭州'),
    'square.talent.city.shenzhen': ('Shenzhen', '深圳'),
    'square.talent.city.guangzhou': ('Guangzhou', '广州'),
    'square.talent.linshen.name': ('Lin Shen · City Night Walker', '林深·城市夜行者'),
    'square.talent.linshen.club': ('Neon Coordinates Club', '霓虹坐标俱乐部'),
    'square.talent.linshen.bio': ("Night-time, on-site puzzle routes through Shanghai's plane-tree district and the Bund. 18 city orienteering scripts so far.", '专注上海梧桐区与外滩夜间实景解谜路线，累计策划 18 条城市定向剧本。'),
    'square.talent.linshen.route': ('“The Bund Midnight Telegraph Office”', '《外滩午夜电报局》'),
    'square.talent.ajyu.name': ("A Ju's Roam Notes", '阿橘漫游记'),
    'square.talent.ajyu.club': ('Alley Coffee Explorers', '巷子咖啡探索社'),
    'square.talent.ajyu.bio': ("Walks Chengdu's Yulin and Wangping Street on foot, stringing indie cafés and street flavors into roam cards you can start any time.", '用脚步丈量成都玉林与望平街，把独立咖啡馆与街头风味串成随时可出发的漫游卡。'),
    'square.talent.ajyu.route': ('“Yulin Pour-Over Tasting Guide”', '《玉林手冲寻味图鉴》'),
    'square.talent.chenyu.name': ('Chen Yu · The Archive', '陈屿·档案室'),
    'square.talent.chenyu.club': ('Hutong Mystery Society', '胡同谜案社'),
    'square.talent.chenyu.bio': ('Blends hutong history with city orienteering. Every route is walked and checked on site five times.', '擅长将胡同历史与城市定向结合，每条路线都经过 5 轮实地步行校对。'),
    'square.talent.chenyu.route': ('“The Drum Tower Bell Heist”', '《鼓楼钟声失窃案》'),
    'square.talent.suhe.name': ('Su He Stamp Club', '苏禾集章局'),
    'square.talent.suhe.club': ('West Lake Strollers', '西湖漫步联盟'),
    'square.talent.suhe.bio': ("Weekly hidden check-in spots along Hangzhou's Grand Canal and West Lake. Light up the City Fog as you walk.", '每周更新杭州运河与西湖隐秘打卡点，带你边走边点亮城市迷雾。'),
    'square.talent.suhe.route': ('“Canal Bookshop Stamp Roam”', '《运河书店印记漫游》'),
    'square.talent.luming.name': ('Lu Ming · Orienteering Lab', '陆鸣·定向实验室'),
    'square.talent.luming.club': ('Bay Area Geek Orienteers', '湾区极客定向团'),
    'square.talent.luming.bio': ("Turns Shenzhen's tech park and coastline into an orienteering course. Great for teams of 4–8 chasing the leaderboard.", '把深圳科技园与海岸线变成城市定向赛场，适合 4-8 人组队冲榜。'),
    'square.talent.luming.route': ('“Shenzhen Bay Anomaly Trace”', '《深湾异常坐标追踪》'),
    'square.talent.bailu.name': ("Bai Lu's Cycling Notes", '白露骑行笔记'),
    'square.talent.bailu.club': ('Pearl River Finds Society', '珠江风物探索会'),
    'square.talent.bailu.bio': ('An easy, unhurried free-exploration route to the everyday life of Dongshankou and Yongqingfang.', '用一条轻松不赶路的自由探索路线，带你读懂东山口与永庆坊的烟火气。'),
    'square.talent.bailu.route': ('“Dongshankou Arcade Half-Day Roam”', '《东山口骑楼半日漫游》'),
    'club.tab.applyHost': ('Become a host', '申请成为主理人'),
    'club.community.imageReviewPending': ("Sent for review. Try this image again once it's approved.", '图片已提交审核，通过后请重试此图片'),
    'club.community.imageReviewRejected': ("This image didn't pass review. Pick another one.", '图片未通过审核，请换一张'),
    'club.community.imageLimitReached': ('You can add up to 9 images', '最多添加 9 张图片'),
    'club.community.invalidImage': ("This image can't be used. Pick another one.", '这张图片无法使用，请换一张'),
    'club.community.imageUploadUnconfiguredLocalDraft': ("Image saved to this draft. Uploads aren't available right now.", '图片已保存在草稿中，暂时无法上传'),
    'club.community.imageUploadCancelled': ('Upload cancelled', '已取消上传'),
    'club.groupCode.saved': ('Saved to Photos', '已保存到相册'),
    'club.groupCode.saveFailed': ("Couldn't save. Allow Chein to add photos in Settings, then try again.", '保存失败，请在设置中允许城瘾添加照片后重试'),
    'club.groupCode.share': ('Share', '分享'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def english(en):
    if isinstance(en, tuple):
        return {'variations': {'plural': {'one': unit(en[0]), 'other': unit(en[1])}}}
    return unit(en)


def entry(en, zh):
    return {'extractionState': 'manual', 'localizations': {'en': english(en), 'zh-Hans': unit(zh)}}


def xcode_text(key, value):
    """One catalog entry in Xcode's layout (two-space indent, ` : ` separators), indented as a member of `strings`."""
    body = json.dumps({key: value}, ensure_ascii=False, indent=2, separators=(',', ' : '))
    inner = body[body.index('\n') + 1:body.rindex('\n')]  # drop the wrapping braces
    return '\n'.join('  ' + line for line in inner.split('\n'))


def main():
    text = CATALOG.read_text(encoding='utf-8')
    catalog = json.loads(text)
    strings = catalog['strings']
    changed = [k for k, (en, zh) in S.items() if k in strings and strings[k] != entry(en, zh)]
    if changed:
        for key in changed:
            en, zh = S[key]
            strings[key].setdefault('localizations', {})
            strings[key]['localizations']['en'] = english(en)
            strings[key]['localizations']['zh-Hans'] = unit(zh)
        text = json.dumps(catalog, ensure_ascii=False, indent=2, separators=(',', ' : ')) + '\n'
    added = [k for k in S if k not in strings]
    if added:
        end = text.rindex('\n  },\n  "version"')
        block = ',\n'.join(xcode_text(k, entry(*S[k])) for k in added)
        text = text[:end] + ',\n' + block + text[end:]
    if changed or added:
        json.loads(text)  # still valid JSON
        CATALOG.write_text(text, encoding='utf-8')
    print(f'{len(added)} added, {len(changed)} updated, {len(S) - len(added) - len(changed)} unchanged (strings-roam-clubs)')


if __name__ == '__main__':
    main()
