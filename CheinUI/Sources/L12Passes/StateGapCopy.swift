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
    static let r2LoadFailed = CheinCopy(zh: "加载失败", en: "Couldn’t load")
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
