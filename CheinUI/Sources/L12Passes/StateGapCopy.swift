import CheinDesign

/// Copy for the account-area state gaps (handoff/CLOUD-DATA.md, State-gap lanes).
extension L12Copy {
    static let orderSignedOutTitle = CheinCopy(zh: "登录后查看订单", en: "Sign in to view this order")
    static let orderSignedOutDetail = CheinCopy(zh: "登录购买通行证的账号，查看订单和退款进度", en: "Sign in with the account that bought the pass to see the order and refund progress")
    static let recordSignedOutTitle = CheinCopy(zh: "登录后查看参与详情", en: "Sign in to view this participation")
    static let recordSignedOutDetail = CheinCopy(zh: "登录报名的账号，查看核销码、队伍和成绩", en: "Sign in with the account you signed up with to see your check-in code, team and results")
}

/// Copy for the R2 state kit (proto ticketing-a/00-r2-1219f.js `R2.error` / `R2.signedOut` and the page renderers in
/// zzz-r2-1219f.js): shared titles, the one network line, and each page's own error / empty title.
extension L12Copy {
    // An error says what failed (…加载失败), then 检查网络后重试, then 重试 (ui-3 look-wallet brief, 12-24).
    static let r2MarketFailed = CheinCopy(zh: "通行证加载失败", en: "Couldn’t load passes")
    static let r2PassFailed = CheinCopy(zh: "通票加载失败", en: "Couldn’t load this pass")
    static let r2OrderFailed = CheinCopy(zh: "订单加载失败", en: "Couldn’t load this order")
    static let r2MembershipFailed = CheinCopy(zh: "会员信息加载失败", en: "Couldn’t load membership")
    static let r2CheckNetwork = CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again")
    static let r2TryAgain = CheinCopy(zh: "重试", en: "Try again")
    static let r2SignInTitle = CheinCopy(zh: "登录后查看", en: "Sign in to continue")
    static let r2SignIn = CheinCopy(zh: "登录", en: "Sign in")
    static let r2EmptyGifts = CheinCopy(zh: "还没有礼品记录", en: "No gifts yet")
    static let r2LibraryFailed = CheinCopy(zh: "主题库暂未加载", en: "Library didn’t load")
    static let r2EmptyKind = CheinCopy(zh: "这一类还没有主题", en: "Nothing here yet")
    static let r2HistoryFailed = CheinCopy(zh: "参与记录没能打开", en: "Couldn’t load your events")
    static let r2EmptyRecords = CheinCopy(zh: "暂无参与记录", en: "Nothing here yet")
    static let r2EmptyRecordFilter = CheinCopy(zh: "这一类暂无记录", en: "Nothing in this filter")
    static let r2BrowseEvents = CheinCopy(zh: "看看活动", en: "Browse events")
    static let r2DetailFailed = CheinCopy(zh: "参与详情没能打开", en: "Couldn’t open this event")
    static let r2DetailTitle = CheinCopy(zh: "参与详情", en: "Event")
}

/// Copy for the participation sample records and the states added 12-21 (proto ticketing-a/participation.js
/// `records`, zzz-r2-1219f.js `participation-list` / `participation-detail`).
extension L12Copy {
    static let xmasName = CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol")
    static let peakName = CheinCopy(zh: "南京路上的四座高峰", en: "Four Peaks of Nanjing Road")
    static let arkName = CheinCopy(zh: "海上方舟", en: "Ark on the Sea")
    static let jakcAddress = CheinCopy(zh: "JAKC 静安嘉里中心店北二门（静安区南京西路1515号）", en: "JAKC Jing’an Kerry Centre, North Gate 2 (1515 West Nanjing Rd, Jing’an)")
    static let nanjingAddress = CheinCopy(zh: "上海市黄浦区南京东路—南京西路", en: "East to West Nanjing Rd, Huangpu, Shanghai")
    static let tilanqiaoAddress = CheinCopy(zh: "上海市虹口区提篮桥", en: "Tilanqiao, Hongkou, Shanghai")
    static let jan3 = CheinCopy(zh: "01.03", en: "01.03")
    static let noDate = CheinCopy(zh: "", en: "")
    static let refreshingRecords = CheinCopy(zh: "正在更新参与记录", en: "Updating")
    static let route = CheinCopy(zh: "路线", en: "Route")
    static let routeStart = CheinCopy(zh: "起点", en: "Start")
    static let routeFinish = CheinCopy(zh: "终点", en: "Finish")
    static let xmasStops: [CheinCopy] = [
        CheinCopy(zh: "静安嘉里中心北二门", en: "JAKC North Gate 2"),
        CheinCopy(zh: "Assemble", en: "Assemble"),
        CheinCopy(zh: "静安寺久光步行街", en: "Jing’an Temple Jiuguang Walk"),
        CheinCopy(zh: "愚园路", en: "Yuyuan Road"),
        CheinCopy(zh: "CP 静安东门", en: "CP Jing’an East Gate")
    ]
    static let xmasGift = CheinCopy(zh: "集齐 5 棵圣诞树兑换千元礼品", en: "Find all 5 trees for a ¥1,000 gift")
    static let xmasGiftSub = CheinCopy(zh: "不透露具体位置", en: "Locations are secret")
    static let upcoming = CheinCopy(zh: "未开始", en: "Upcoming")
}
