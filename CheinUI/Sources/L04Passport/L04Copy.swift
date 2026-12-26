import CheinDesign

/// zh is the prototype source. en follows `proto/i18n.js` where that entry is a full phrase.
/// Fragments that the dictionary translates in the wrong sense ("天" → "Sky") are written as real English.
enum L04Copy {
    static func c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

    static let passport = c("漫游护照", "Roam passport")
    static let history = c("漫游记录", "Roam history")
    static let thisRoam = c("本次漫游", "This roam")
    static let cityStamp = c("今日城市签", "Today's city fortune")
    static let codeTitle = c("核销码", "Redemption code")
    static let monthly = c("月度回顾", "Monthly recap")
    static let goals = c("探索目标", "Exploration goals")
    static let anniversary = c("那年今日", "On this day")
    static let exportTitle = c("导出探索记录", "Export exploration log")
    static let share = c("分享", "Share")
    static let back = c("返回", "Back")
    static let close = c("关闭", "Close")
    static let adjustHeight = c("调整高度", "Adjust height")
    static let retry = c("重试", "Retry")
    static let login = c("登录", "Sign in")
    static let loginToView = c("登录后查看", "Sign in to view")
    static let loginFirst = c("请先登录", "Sign in first")
    static let loginToUse = c("请先登录后使用", "Sign in to use this")
    static let cancel = c("取消", "Cancel")
    static let loading = c("正在读取…", "Loading…")
    static let noMore = c("没有更多了", "No more")
    static let savedPhotos = c("已保存到相册", "Saved to Photos")
    static let savePhotos = c("保存到相册", "Save to Photos")
    static let linkCopied = c("已复制链接", "Link copied")
    static let sentWeChat = c("已发送给微信好友", "Sent to WeChat friend")
    static let sharedMoments = c("已分享到朋友圈", "Shared to Moments")
    static let posterReady = c("海报已生成，长按可保存", "Poster is ready. Press and hold to save.")
    static let wechatFriend = c("微信好友", "WeChat friends")
    static let moments = c("朋友圈", "Moments")
    static let copyLink = c("复制链接", "Copy link")
    static let makePoster = c("生成海报", "Create poster")
    static let saveImage = c("保存图片", "Save image")
    static let brand = c("城瘾", "Chein")

    static let roam = c("漫游", "Roam")
    static let shops = c("探店", "Shop exploring")
    static let activeDays = c("活跃日", "Active days")
    static let km = c("公里", "km")
    static let kmUnit = c("km", "km")
    static let loadingPassport = c("正在读取漫游护照", "Loading roam passport")
    static let passportFailed = c("护照暂时打不开", "Your passport can’t open right now")
    static let networkAgain = c("网络异常，请稍后重试", "Network error. Please try again later.")
    /// Prototype `RJ.signedOut` detail under every 登录后查看 gate.
    static let loginSync = c("登录城瘾，同步你的票夹、俱乐部和城市印记", "Sign in to Chein to sync your ticket wallet, clubs, and city stamps")
    static let ownHistory = c("登录后查看自己的漫游记录", "Sign in to view your roam history")
    static let historyTrips = c("漫游记录", "Roam history")
    static let stampAlbum = c("集邮册", "Stamp album")
    static let setSmallGoal = c("给自己定个小目标", "Set yourself a small goal")
    static let officialEvent = c("官方活动", "Official event")
    static let timedRewards = c("限时任务与奖励", "Timed tasks and rewards")
    static let officialRoute = c("官方路线", "Official route")
    static let discoverShops = c("发现附近店铺", "Discover nearby shops")
    static let whereNow = c("现在能去哪", "Where you can go now")
    static let streakTitle = c("连续漫游 6 天", "6-day roam streak")
    static let streakTomorrow = c("明天再走 500 m 就是 7 天", "Walk 500 m tomorrow to make it 7 days")
    static let level = c("Lv.6", "Lv.6")
    static let expLeft = c("还差 120 EXP", "120 XP to go")
    static let todayLetter = c("今天的信", "Today's letter")
    static let anyRiddle = c("三个谜，解哪个都行", "Three riddles, solve any one first")
    static let riddleSolved = c("这道谜已经解开了", "This puzzle is already solved")
    static let mistLine = c("上海 · 已拨开 38 / 316 格迷雾", "Shanghai · 38 / 316 fog tiles cleared")
    static let regular = c("熟客", "Regular")
    static let passed = c("路过", "Passed")
    static let firstSight = c("初见", "First sight")
    static let notYet = c("未至", "Not visited yet")
    static let huangpu = c("黄浦区", "Huangpu District")
    static let jingan = c("静安区", "Jing'an District")
    static let xuhui = c("徐汇区", "Xuhui District")
    static let hongkou = c("虹口区", "Hongkou District")
    static let riddle1 = c("找一扇比你年纪还大的门，记下它的门牌。", "Find a door older than you and note its house number.")
    static let riddle2 = c("在河边听见三种不同的船笛声。", "Hear three different ship horns by the river.")
    static let riddle3 = c("数一数一条弄堂里晾着几件红衣服。", "Count how many red garments hang in a lane.")
    static let one = c("一", "One")
    static let two = c("二", "Two")
    static let three = c("三", "Three")

    static let journeys4 = c("4 次已完成旅程", "4 journeys completed")
    static let stamps7 = c("7 张本机邮票", "7 stamps on this device")
    static let stampsUnread = c("本机邮票暂不可读", "Stamps on this device can't be read right now")
    static let routes6 = c("6 条路线", "6 routes")
    static func journeysDone(_ n: Int) -> CheinCopy { n == 4 ? journeys4 : c("\(n) 次已完成旅程", "\(n) \(n == 1 ? "journey" : "journeys") completed") }
    static func deviceStamps(_ n: Int?) -> CheinCopy {
        guard let n else { return stampsUnread }
        return n == 7 ? stamps7 : c("\(n) 张本机邮票", "\(n) \(n == 1 ? "stamp" : "stamps") on this device")
    }
    /// 官方活动 card with open events, in the words of the old passport (`playerGap.roamEvents`).
    static func openEvents(_ title: String, _ n: Int) -> CheinCopy {
        n > 1 ? c("可参与：\(title) 等 \(n) 场", "Open: \(title), \(n) events") : c("可参与：\(title)", "Open: \(title)")
    }
    static func routeCount(_ n: Int) -> CheinCopy { n == 6 ? routes6 : c("\(n) 条路线", "\(n) \(n == 1 ? "route" : "routes")") }

    static let readingHistory = c("正在读取漫游记录…", "Loading roam history…")
    /// Native behaviour 7: a pull to refresh whose read failed; the page keeps what it shows.
    static let refreshFailed = c("刷新失败，请重试", "Couldn't refresh. Try again")
    static let historyFailed = c("漫游记录加载失败", "Couldn’t load roam history")
    static let partialBanner = c(
        "部分记录加载失败 · 轻点重试",
        "Couldn't load some records · Tap to retry"
    )
    static let roamingNow = c("正在漫游中", "Roaming now")
    static let collectedAfter = c("结束后收录", "Collected after it ends")
    static let backToMap = c("回到地图", "Back to map")
    static let noHistory = c("还没有漫游记录", "No roams yet")
    static let firstRoam = c("出发第一次漫游", "Start your first roam")
    static let loginHistory = c("登录后查看你的漫游记录", "Sign in to view your roam history")
    static let loginCities = c("登录后查看你点亮的城市", "Sign in to view the cities you’ve lit up")
    static let loadMoreHistory = c("加载更多漫游记录", "Load more roam history")
    static let litAreas = c("已点亮区域", "Lit areas")
    static let fogRemains = c("仍有迷雾", "Fog remains")
    static let timeTaken = c("用时", "Time taken")
    static let exportShort = c("导出", "Export")
    static let roamCount = c("次漫游", "Roams")
    static let shopCount = c("家店", "shops")
    static let duration = c("时长", "Duration")
    static let totalDistance = c("总距离", "Total distance")
    static let arrivals = c("到达", "Arrive")
    static let exploreLevel = c("探索度", "Exploration level")
    static let rewards = c("解锁奖励", "Rewards unlocked")
    static let achievement = c("成就", "Achievements")
    static let noNewReward = c("这次没有解锁新奖励", "No new rewards unlocked this time")
    static let litPlaces = c("点亮地点", "Places lit")
    static let thisRoute = c("本次路线", "This route")
    static let replay = c("回放", "Replay")
    static let replayAgain = c("重新回放", "Replay again")
    static let skip = c("跳过", "Skip")
    static let replayDone = c("路线回放完成", "Route replay complete")
    static let shareCard = c("分享足迹卡", "Share footprint card")
    static let backToThisRoam = c("返回本次漫游", "Back to this roam")
    static let wechatShare = c("微信分享", "Share on WeChat")
    static let cardWhen = c("完成 · 2026年12月11日", "Completed · Dec 11, 2026")
    static let cityFog = c("城瘾 · CityFog", "Chein · City Fog")
    static let placesReached = c("处到达", "places reached")
    static let stronghold = c("据点详情", "Spot details")
    static let directions = c("导航", "Directions")
    static let castHere = c("在这里投一张城市签", "Cast a city fortune here")
    static let appleMaps = c("苹果地图", "Apple Maps")
    static let amap = c("高德地图", "Amap")
    static let tencentMaps = c("腾讯地图", "Tencent Maps")
    static let openedApple = c("打开苹果地图", "Open Apple Maps")
    static let openedAmap = c("打开高德地图", "Open Amap")
    static let openedTencent = c("打开腾讯地图", "Open Tencent Maps")
    static let baseInteract = c("城市据点 · 到店互动", "City spot · In-store play")
    static let officialStop = c("官方据点 · 免费地点挑战", "Official spot · Free challenge")
    static let fortuneSwap = c("今日城市签 · 投一张换一张", "Today's city fortune · Leave one, take one")
    static let readingThis = c("正在读取本次漫游", "Loading this roam")
    static let openingShared = c("正在打开朋友分享的足迹", "Opening footprints shared by a friend")
    static let cannotOpenRoam = c("这次漫游无法打开", "This roam can't be opened")
    static let trailWontOpen = c("这条足迹无法打开", "This footprint can't be opened")
    static let makingCard = c("正在生成足迹卡", "Making the footprint card")
    static let noPath = c("这次没有记录到轨迹", "No path was recorded this time")
    static let sharePrivate = c(
        "当前可见范围为仅自己，朋友点开只能看到漫游首页",
        "Visible only to you. Friends who open it see only the Roam home page."
    )
    static let shareNoLink = c(
        "足迹链接没生成，朋友点开只能看到漫游首页",
        "The footprint link wasn't created. Friends who open it see only the Roam home page."
    )
    static let regeneratingLink = c("正在重新生成足迹链接", "Regenerating the footprint link")
    static let regenerateLink = c("重新生成足迹链接", "Regenerate the footprint link")
    static let saveFailedRetry = c("保存失败，请重试", "Couldn't save. Try again")
    static let retrySaving = c("重试保存", "Retry saving")
    static let retryingSave = c("正在重试保存", "Retrying the save")
    static let cardNotReady = c("足迹卡还没生成，请重试", "The footprint card isn't ready. Try again.")
    static let regenerate = c("重新生成", "Regenerate")
    static let generatingAgain = c("正在重新生成", "Generating again")
    static let needPhotos = c("需要相册权限", "Photos access is needed")
    static let photosRetrySave = c(
        "在设置里允许保存到相册，返回后点“重试保存”。",
        "Allow saving to Photos in Settings, then come back and tap Retry saving."
    )
    static let trailDate = c("2026年12月11日", "Dec 11, 2026")
    static let missingRoam = c("找不到这次漫游", "Can't find this roam")
    static let backToHistory = c("返回漫游历史", "Back to roam history")
    static let footprintHidden = c("这条足迹已不再公开", "This footprint is no longer public")
    static let goRoam = c("去漫游看看", "Go roam")
    static let oldTownWalker = c("老城慢行者", "Old town stroller")
    static let firstRoamBadge = c("第一次漫游", "First roam")
    static let riverside = c("河畔咖啡", "Riverside Coffee")
    static let coffee = c("咖啡", "Coffee")
    static let rockbund = c("外滩源", "Rockbund")
    static let landmark = c("地标", "Landmark")
    static let oldGate = c("老门柱", "Old gatepost")
    static let placeKind = c("地点", "Place")
    static let bundNight = c("外滩夜行", "Bund Night Walk")
    static let filmPlan = c("苏州河胶片计划", "Suzhou Creek Film Project")
    static let oldTown = c("老城慢行", "Old town stroll")
    static let freeRoam = c("自由漫游", "Free roam")
    /// A walk the server named no area for, as the rows of the approved 漫游记录.
    static let cityRoam = c("城市漫游", "City roam")
    static let syncing = c("同步中", "Syncing")
    static let miniLoop = c("外滩源一小圈", "Rockbund mini loop")
    static let wukang = c("武康路慢走", "Wukang Road slow walk")
    static let fucheng = c("芙城公园 · 老门柱", "Fucheng Park · Old gatepost")

    static func following(_ percent: Int) -> CheinCopy {
        switch percent {
        case 5: c("正在沿足迹前进 · 5%", "Following footprints · 5%")
        case 10: c("正在沿足迹前进 · 10%", "Following footprints · 10%")
        case 15: c("正在沿足迹前进 · 15%", "Following footprints · 15%")
        case 20: c("正在沿足迹前进 · 20%", "Following footprints · 20%")
        case 25: c("正在沿足迹前进 · 25%", "Following footprints · 25%")
        case 30: c("正在沿足迹前进 · 30%", "Following footprints · 30%")
        case 35: c("正在沿足迹前进 · 35%", "Following footprints · 35%")
        case 40: c("正在沿足迹前进 · 40%", "Following footprints · 40%")
        case 45: c("正在沿足迹前进 · 45%", "Following footprints · 45%")
        case 50: c("正在沿足迹前进 · 50%", "Following footprints · 50%")
        case 55: c("正在沿足迹前进 · 55%", "Following footprints · 55%")
        case 60: c("正在沿足迹前进 · 60%", "Following footprints · 60%")
        case 65: c("正在沿足迹前进 · 65%", "Following footprints · 65%")
        case 70: c("正在沿足迹前进 · 70%", "Following footprints · 70%")
        case 75: c("正在沿足迹前进 · 75%", "Following footprints · 75%")
        case 80: c("正在沿足迹前进 · 80%", "Following footprints · 80%")
        case 85: c("正在沿足迹前进 · 85%", "Following footprints · 85%")
        case 90: c("正在沿足迹前进 · 90%", "Following footprints · 90%")
        case 95: c("正在沿足迹前进 · 95%", "Following footprints · 95%")
        default: c("正在沿足迹前进 · \(percent)%", "Following footprints · \(percent)%")
        }
    }
    static let stamps2 = c("2 枚邮票", "2 stamps")
    static let stamps1 = c("1 枚邮票", "1 stamp")
    static func stamps(_ n: Int) -> CheinCopy {
        switch n {
        case 1: stamps1
        case 2: stamps2
        default: c("\(n) 枚邮票", n == 1 ? "1 stamp" : "\(n) stamps")
        }
    }
    static let places6 = c("6 处", "6 places")
    static let places5 = c("5 处", "5 places")
    static let places3 = c("3 处", "3 places")
    static let places7 = c("7 处", "7 places")
    static func places(_ n: Int) -> CheinCopy {
        switch n {
        case 3: places3
        case 5: places5
        case 6: places6
        case 7: places7
        default: c("\(n) 处", n == 1 ? "1 place" : "\(n) places")
        }
    }
    static func shopsCount(_ n: Int) -> CheinCopy { c("\(n)", "\(n)") }
    /// 家 is a shop counter. The dictionary maps the lone character 家 to "Home".
    static let shops1 = c("1 家", "1 shop")
    static let shops2 = c("2 家", "2 shops")
    static let shops3 = c("3 家", "3 shops")
    static let shops4 = c("4 家", "4 shops")
    static func shopVisits(_ n: Int) -> CheinCopy {
        switch n {
        case 1: shops1
        case 2: shops2
        case 3: shops3
        case 4: shops4
        default: c("\(n) 家", n == 1 ? "1 shop" : "\(n) shops")
        }
    }
    static let toRiverside = c("导航到河畔咖啡", "Navigate to Riverside Coffee")
    static let toRockbund = c("导航到外滩源", "Navigate to Rockbund")
    static let toOldGate = c("导航到老门柱", "Navigate to Old gatepost")
    static func navigateTo(_ name: CheinCopy) -> CheinCopy {
        switch name.zh {
        case riverside.zh: toRiverside
        case rockbund.zh: toRockbund
        case oldGate.zh: toOldGate
        default: c("导航到\(name.zh)", "Navigate to \(name.en)")
        }
    }

    static let showMerchant = c("出示给商家扫码领券", "Show to the merchant to scan for a coupon")
    static let issuing = c("正在出码…", "Generating code…")
    static let issueFailed = c("出码失败", "Couldn't generate code")
    static let network = c("网络异常，请稍后重试", "Network error. Please try again later.")
    static let refreshNow = c("立即刷新", "Refresh now")
    static let codeRefreshed = c("已刷新核销码", "Redemption code refreshed")
    static let codeWontOpen = c("这个核销码打不开", "This redemption code can't be opened")
    static func refreshIn(_ seconds: Int) -> CheinCopy {
        c("\(seconds)s 后自动刷新", "\(seconds)s until refresh")
    }

    static let leaveLine = c("给下一个来这里的人留一句", "Leave a line for the next person who comes here")
    static let sampleNote = c("巷口那家豆浆七点才开", "The soy milk stand at the alley entrance only opens at seven")
    static let sampleHint = c(
        "比如：巷口那家豆浆七点才开，别去早了",
        "e.g. The soy milk stand at the alley entrance opens at seven, so don't go early"
    )
    static let aim = c("对准你到达的地方 · 1:1", "Aim at where you arrived · 1:1")
    static let needCamera = c("需要相机权限", "Camera permission needed")
    static let cameraSettings = c(
        "在设置里允许城瘾使用相机，才能拍城市签",
        "Allow Chein to use the camera in Settings to snap a city fortune"
    )
    static let turnOnSettings = c("去设置里开启", "Turn on in Settings")
    static let openSettings = c("打开设置？", "Open Settings?")
    static let goSettings = c("去设置", "Go to Settings")
    static let photosSaveAgain = c(
        "在设置里允许保存到相册后再存一次。",
        "Allow saving to Photos in Settings, then save once more."
    )
    static let photoDidntUpload = c("图片上传失败，请返回重试", "Couldn't upload the photo. Go back and try again.")
    static let didntSave = c("保存失败，请返回重试", "Couldn't save. Go back and try again.")
    static let exchangeDropped = c("换的时候断了，回去重试一次", "The exchange dropped. Go back and try once more.")
    static let noImageToSave = c("这张没有图可存", "This one has no image to save")
    static let scratchFirst = c("先刮开 TA 留的那句", "Scratch off what they wrote first")
    static let fullFinder = c("全屏取景", "Full-screen viewfinder")
    static let finderOpened = c("已打开全屏取景", "Full-screen viewfinder is open")
    static let flipped = c("已翻转镜头", "Camera flipped")
    static let retake = c("重拍", "Retake")
    static let droppedIn = c("投进去了", "It's in")
    static let dragHint = c("把它拖进信箱，或点下面", "Drag it into the mailbox, or tap below")
    static let releaseDrop = c("松手，投进去", "Let go to drop it in")
    static let intoBox = c("投进信箱", "Put in the mailbox")
    static let swapping = c("换 TA 那张…", "Swap for theirs…")
    static let noTicket = c("还没有可以换的票", "No tickets available to swap yet")
    static let waitingSwap = c(
        "你留的那句已经投进去了，等下一个人来换。",
        "The line you left has been dropped in; wait for the next person to swap."
    )
    static let takeAndGo = c("收下，出发", "Got it, let's go")
    static let scratchLine = c("刮开 TA 留给你的那句", "Scratch off the line they left for you")
    static let lineForYou = c("留给你的一句", "A line left for you")
    static let poem = c("雨天走后门，屋檐能躲雨", "Use the back door on rainy days; the eaves keep you dry")
    static let scratchHere = c("刮开这里", "Scratch here")
    static let takeHint = c(
        "收下就走 · 你留的那句已经在等下一个人",
        "Take it and go · The line you left is already waiting for the next person"
    )
    static let stampSaved = c("城市签已收进集邮册", "City fortune saved to your stamp album")
    static let departed = c("出发", "Go")
    static let slipNo = c("签号", "Draw number")
    static let slipNumber = c("NO. 0012", "NO. 0012")
    static let signedBy = c("留签人", "Signed by")
    static let someone = c("这一站的某个人", "Someone at this stop")
    static let leftOn = c("留于", "Left on")
    static let leftWhen = c("12.09 18:40", "12.09 18:40")
    static let stampWhen = c("21:12", "21:12")
    static let stampPlace = c("芙城公园 · 老门柱", "Fucheng Park · Old gatepost")
    static let stampNav = c("12.11 · 芙城公园 · 老门柱", "12.11 · Fucheng Park · Old gatepost")
    static let sealTitle = c("到站，盖印", "Arrive and stamp")
    static let citySticker = c("城市贴纸", "City sticker")
    static let thisStop = c("这一站", "This stop")
    static let shootFirst = c("先拍一张这里", "Take a photo of this spot first")
    static let cameraOff = c("相机暂不可用", "The camera isn't available")
    static let stampOff = c("暂未开放", "Not available yet")
    static let swapFailed = c("没换成，请重试", "The swap didn't go through. Try again")
    static let saveFailed = c("保存失败，请重试", "Couldn't save. Try again")
    static let noLineLeft = c("TA 没留话，只留下了这张照片", "They left no line, only this photo")
    static let sealGlyph = c("签", "签")

    static let routesDone = c("次路线完成", "routes completed")
    /// The English word under a figure of one: "1 / route completed".
    static func unit(_ copy: CheinCopy, one: String, _ count: Int?) -> CheinCopy { count == 1 ? c(copy.zh, one) : copy }
    /// 首次地点 as the kind of one record; over a count it is `firstPlace`.
    static let onePlace = c("首次地点", "New place")
    static let firstPlace = c("首次地点", "New places")
    static let fortune = c("城市签", "City fortune")
    static let routeKind = c("路线", "Route")
    static let noneThisKind = c("这一类本月没有记录", "No records in this category this month")
    static let nextPage = c("读取下一页", "Load next page")
    static let readingMonth = c("正在读取当月记录…", "Loading this month's records…")
    static let readFailed = c("加载失败，请重试", "Couldn't load. Please try again.")
    static let recapFootnote = c(
        "仅统计已完成的路线、首次通关的主题、已结算的漫游地点和有效城市签。",
        "Counts finished routes, first theme clears, places from finished roams and valid city fortunes."
    )
    static let lastMonth = c("上个月", "Last month")
    static let nextMonth = c("下个月", "Next month")
    static func weekLabel(_ n: Int) -> CheinCopy { c("第\(n)周", "Week \(n)") }
    static func weekToast(_ n: Int, _ count: Int) -> CheinCopy {
        c("第\(n)周 · \(count) 次", "Week \(n) · \(count) \(count == 1 ? "time" : "times")")
    }
    static func weekly(_ kind: CheinCopy, lang: CheinLang) -> String {
        lang == .en ? "Weekly \(kind.en.lowercased())" : "每周\(kind.zh)"
    }
    static func monthTitle(_ month: Int) -> CheinCopy {
        let en = ["", "", "", "", "", "", "", "", "", "", "October", "November", "December"]
        let name = month >= 1 && month < en.count ? en[month] : "\(month)"
        return c("2026 年 \(month) 月", "\(name) 2026")
    }

    static let myGoals = c("我的目标", "My goals")
    static let inProgress = c("进行中", "In progress")
    static let completed = c("已完成", "Completed")
    static let notStarted = c("未开始", "Not started")
    static let distinctRoutes = c("不同路线数", "Number of distinct routes")
    static let daysExplored = c("探索自然日数", "Days explored")
    static let differentRoutes = c("条不同路线", "different routes")
    static let routeUnit = c("条路线", "routes")
    static let exploreDays = c("个探索日", "exploration days")
    static let timeRange = c("时间段", "Time range")
    static let thisWeek = c("本周", "This week")
    static let thisMonth = c("本月", "This month")
    static let thirtyDays = c("30 天", "30 days")
    static let start = c("开始", "Start")
    static let endExclusive = c("结束（不含）", "End (not included)")
    static let createGoal = c("创建目标", "Create goal")
    static let decideLater = c("先不定", "Decide later")
    static let noGoals = c("还没有探索目标", "No exploration goals yet")
    static let loadMore = c("读取更多", "Load more")
    static let newGoal = c("定一个新目标", "Set a new goal")
    static let collapse = c("收起", "Collapse")
    static let cancelGoalTitle = c("取消此目标？", "Cancel this goal?")
    static let cancelGoalBody = c("取消后不能恢复，已有进度保留", "This can't be undone. Your progress is kept")
    static let cancelGoal = c("取消目标", "Cancel goal")
    static let goalCancelled = c("目标已取消，已有进度保留", "Goal canceled. Progress is kept")
    static let notNow = c("再想想", "Not now")
    static let goalCreated = c("目标已创建", "Goal created")
    static let endAfterStart = c("结束日期要晚于开始日期", "End date must be after the start date")
    static let retryOriginal = c("以原操作重试", "Try again")
    static let retriedOriginal = c("已按原操作重试", "Tried again")
    static let goalUnread = c("目标加载失败", "Couldn’t load the goal")
    static let goalsListUnread = c("加载失败", "Couldn't load")
    static let monthlyUnread = c("加载失败", "Couldn't load")
    static let chooseDate = c("选择日期", "Choose a date")
    static let decrease = c("减少", "Reduce")
    static let increase = c("增加", "Increase")
    static func goalCount(_ n: Int) -> CheinCopy { c("\(n) 个", n == 1 ? "1 goal" : "\(n) goals") }
    static func goalLine(_ progress: Int, _ target: Int, _ unit: CheinCopy, _ lang: CheinLang) -> String {
        "\(progress) / \(target) \(lang == .en ? goalUnitEN(unit, target) : unit.text(lang))"
    }
    /// English goal unit for a target of one: "1 / 1 route", not "1 / 1 routes".
    static func goalUnitEN(_ unit: CheinCopy, _ target: Int) -> String {
        guard target == 1 else { return unit.en }
        if unit.en == routeUnit.en { return "route" }
        if unit.en == differentRoutes.en { return "different route" }
        if unit.en == exploreDays.en { return "exploration day" }
        return unit.en
    }

    static let pickDay = c("换一天", "Pick another day")
    static let viewRoute = c("查看当前路线", "View current route")
    static let noMemory = c("这一天还没有回忆", "No memories on this day yet")
    static let memoryUnread = c("加载失败", "Couldn't load")
    static let completedWord = c("完成", "completed")
    static func yearsAgo(_ years: Int) -> CheinCopy {
        if years == 1 { return c("1 年前", "1 year ago") }
        return c("\(years) 年前", "\(years) years ago")
    }
    static func switched(_ day: String) -> CheinCopy { c("已换到 \(day)", "Switched to \(day)") }

    static let last30 = c("近 30 天", "Last 30 days")
    static let thisYear = c("今年", "This year")
    static let lastYear = c("近一年", "Last 12 months")
    static let prepareExport = c("准备导出", "Prepare export")
    static let startReading = c("开始读取", "Start reading")
    static let chooseRange = c("重新选择范围", "Choose range again")
    static let savePhone = c("保存到手机", "Save to phone")
    static let fileShared = c("文件分享已完成", "File sharing complete")
    static let exportNotReady = c("导出暂时没准备好", "Export isn't ready yet")
    static let sourceChanged = c(
        "来源已变化，已有部分不完整，请重新准备",
        "The source changed and part of this file is incomplete. Prepare again."
    )
    static let exportUnfinished = c("导出未完成，请继续读取所有分块", "Export isn't finished. Keep going until every part is read.")
    static let keepReading = c("继续读取", "Keep reading")
    static let shareFullFile = c("分享完整文件", "Share the full file")
    static let saveFullFile = c("保存完整文件", "Save the full file")
    static let savedOnPhone = c("已保存到手机", "Saved to your phone")
    static let exportJSONL = c("探索记录 · JSONL", "Exploration log · JSONL")
    static let nextChunk = c("正在读取下一块…", "Reading next part…")
    static let noRecordsRange = c("这个范围内没有记录", "No records in this range")
    static let explorationLog = c("探索记录", "Exploration log")
    static let jsonl = c("JSONL", "JSONL")
    static func readCount(_ done: Int, _ total: Int) -> CheinCopy {
        c("已读取 \(done) / \(total) 条", "Read \(done) / \(total) \(total == 1 ? "item" : "items")")
    }
    static func logFile(_ range: CheinCopy, _ lang: CheinLang) -> String {
        lang == .en ? "Exploration log · \(range.en)" : "探索记录 · \(range.zh)"
    }
    static func jsonlCount(_ n: Int) -> CheinCopy { c("\(n) 条 · JSONL", "\(n) \(n == 1 ? "item" : "items") · JSONL") }

    static let dec10 = c("12月10日 周四", "Thu, Dec 10")
    static let dec6 = c("12月6日 周日", "Sun, Dec 6")
    static let nov29 = c("11月29日 周日", "Sun, Nov 29")
    static let nov15 = c("11月15日 周日", "Sun, Nov 15")
    static let oct30 = c("10月30日", "Oct 30")
    static let fullDec10 = c("2026年12月10日", "Dec 10, 2026")
    static let fullDec6 = c("2026年12月6日", "Dec 6, 2026")
    static let fullNov29 = c("2026年11月29日", "Nov 29, 2026")
    static let fullNov15 = c("2026年11月15日", "Nov 15, 2026")
    static let fullOct30 = c("2026年10月30日", "Oct 30, 2026")
    static let monthDec = c("2026年12月", "December 2026")
    static let monthNov = c("2026年11月", "November 2026")
    static let monthOct = c("2026年10月", "October 2026")
    static let cityMap = c("城市地图", "City map")
    /// District names drawn on the record map. English is the dictionary pair.
    static let mapDistricts: [CheinCopy] = [
        c("苏州河", "Suzhou Creek"),
        c("北外滩", "North Bund"),
        c("提篮桥", "Tilanqiao"),
        c("虹口港", "Hongkou Port"),
        c("静安寺", "Jing'an Temple"),
        c("南京西路", "West Nanjing Road"),
        c("人民广场", "People's Square"),
        c("外滩", "The Bund"),
        c("愚园路", "Yuyuan Road"),
        c("江宁路", "Jiangning Road"),
        c("南京东路", "East Nanjing Road"),
        c("陆家嘴", "Lujiazui"),
        c("武康路", "Wukang Rd"),
        c("淮海中路", "Huaihai Middle Road"),
        c("新天地", "Xintiandi"),
        c("豫园", "Yu Garden"),
        c("安福路", "Anfu Road"),
        c("思南路", "Sinan Road"),
        c("田子坊", "Tianzifang"),
        c("十六铺", "Shiliupu"),
        c("衡山路", "Hengshan Road"),
        c("徐家汇", "Xujiahui"),
        c("打浦桥", "Dapuqiao"),
        c("董家渡", "Dongjiadu")
    ]
}

/// owner-1219f R4 passport and record words.
extension L04Copy {
    static let loginPassport = c("登录后查看你的护照", "Sign in to see your passport")
    static let goExplore = c("去走走", "Go explore")
    static let bookKicker = c("上海 · 探索者", "Shanghai · explorer")
    static let cityPassport = c("城市护照", "City passport")
    static func bookCount(_ earned: Int, _ total: Int) -> CheinCopy { c("已盖 \(earned) / \(total) 枚", "\(earned) of \(total) stamped") }
    static func nextSeal(_ name: CheinCopy) -> CheinCopy { c("下一枚 · \(name.zh)", "Next · \(name.en)") }
    static let sealStamped = c("已盖印", "stamped")
    static let sealNext = c("下一枚", "next")
    static let sealNotYet = c("未盖", "not yet")
    static let roamTimes = c("次漫游", "roams")
    static let mine = c("我的", "Mine")
    static func timesCount(_ n: Int) -> CheinCopy { c("\(n) 次", n == 1 ? "1 time" : "\(n) times") }
    static func sheetsCount(_ n: Int) -> CheinCopy { c("\(n) 张", n == 1 ? "1 stamp" : "\(n) stamps") }
    static let mistKicker = c("城市迷雾", "City fog")
    static let mistCells = c("上海 · 38 / 316 格", "Shanghai · 38 / 316 tiles")
    static let districtsTitle = c("街区", "Blocks")
    static let letterPick = c("今天的信 · 三选一", "Today's letter · pick one")
    static let solved = c("已解开", "Solved")
    static let goFind = c("去找找", "Go find it")
    static func setOut(_ date: CheinCopy, _ start: String) -> CheinCopy { c("\(date.zh) · \(start) 出发", "\(date.en) · set out \(start)") }
    static let distanceShort = c("距离", "Distance")
    static let explored = c("探索度", "Explored")
    static let shopsShort = c("探店", "Shops")
    static let arrivedShort = c("到达", "Arrived")
    static let sealsShort = c("印章", "Stamps")
    static let placesLit = c("点亮的地点", "Places lit")
    static let rewardsUnlocked = c("解锁奖励", "Rewards")
    static let noNewPlaces = c("这次没有点亮新地点", "No new places this time")
    static let noNewRewards = c("这次没有解锁新奖励", "No new rewards this time")
    static let litSuffix = c("已点亮", "lit")
    static let medalLine = c("成就 · 一次漫游超过 3 公里", "Achievement · over 3 km in one roam")
    static let linkExpired = c("链接已失效", "This link has expired")
    static let noTrack = c("没有连续轨迹", "No continuous track")
    static let platformOnly = c("仅平台记录", "Platform record only")
}
