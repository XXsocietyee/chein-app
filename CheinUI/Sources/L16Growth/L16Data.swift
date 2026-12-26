import CheinDesign

struct L16Badge: Identifiable {
    var id: String { key ?? name.zh }
    let name: CheinCopy
    let glyph: String
    let tone: L16Tone
    let earned: CheinCopy?
    let rarity: CheinCopy
    let about: CheinCopy
    let condition: CheinCopy
    /// Live: the badge's own picture from the server (nil: the glyph seal).
    var iconURL: String? = nil
    /// A live badge's own id: two badges can carry one name, and a grid drops the second of two equal ids.
    var key: String? = nil
    /// The enamel pin of a badge the server sends no picture for (CheinAssets).
    var pin: String? = nil
    var locked: Bool { earned == nil }
}

struct L16BadgeGroup: Identifiable {
    var id: String { title.zh }
    let title: CheinCopy
    let items: [L16Badge]
}

struct L16Report: Identifiable {
    let id: String
    let target: CheinCopy
    let reason: CheinCopy
    let stage: CheinCopy
    let tone: L16Tone
    let hint: CheinCopy
    let created: String
    let eta: CheinCopy?
    let decided: Bool
    let appealable: Bool
    let decision: CheinCopy?
    let desc: CheinCopy?
    /// The list's short form (`report-list`: date only, 12月12日 前出结论); nil leaves the part away.
    var due: CheinCopy? = nil

    /// 帖文举报 · 骚扰或人身攻击; the target alone when the server's reason has no words here.
    func heading(_ lang: CheinLang) -> String {
        [target.text(lang), reason.text(lang)].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

struct L16AppealItem: Identifiable {
    let id: String
    let title: CheinCopy
    let sub: CheinCopy
    let decided: Bool
    let result: CheinCopy?
    let session: String
}

struct L16InvitePerson: Identifiable {
    /// QA-150: live rows are keyed by the invitee's member id. name + time collides for every invitee without a
    /// nickname or join time (城瘾玩家 · 时间待同步), and duplicate ForEach ids blanked / hung the list.
    var id: String { key ?? (name.zh + when.zh) }
    let name: CheinCopy
    let mark: String
    /// 00-base.js `M.invites[].items[].a`, relative to `assets/`.
    let avatar: String
    let when: CheinCopy
    let status: CheinCopy
    let reward: CheinCopy
    let muted: Bool
    var key: String? = nil
    /// Live: the invitee's picture from the server (nil: the letter circle of the name).
    var avatarURL: String? = nil
    /// Live: the server has not settled this reward yet (shown as 奖励发放中).
    var syncing: Bool = false
}

struct L16InviteMonth: Identifiable {
    var id: String { label.zh }
    let label: CheinCopy
    let reward: CheinCopy
    let people: [L16InvitePerson]
}

struct L16BoardRow: Identifiable {
    var id: String { name.zh + String(points) }
    let name: CheinCopy
    let mark: String
    let tone: L16Tone
    let points: Int
    /// Live: the member id the server sent (nil: the row opens nothing).
    var memberID: String? = nil
    /// Live: the player's picture from the server (nil: the letter circle of the name).
    var avatarURL: String? = nil
    /// Live: the place the server gave (two equal scores share one); nil: the place in the list.
    var rank: Int? = nil
    /// Live: this row is the signed-in player.
    var mine = false
}

enum L16Library {
    static let rare = CheinCopy(zh: "稀有", en: "Rare")
    static let common = CheinCopy(zh: "普通", en: "Common")
    static let epic = CheinCopy(zh: "史诗", en: "Epic")
    static let limited = CheinCopy(zh: "限定", en: "Limited")

    static let badges: [L16BadgeGroup] = [
        L16BadgeGroup(title: CheinCopy(zh: "城市探索", en: "City exploration"), items: [
            L16Badge(name: CheinCopy(zh: "开始在场", en: "Start Being Here"), glyph: "场", tone: .warning, earned: CheinCopy(zh: "2026.08.18", en: "2026.08.18"), rarity: common, about: CheinCopy(zh: "第一次在城市里完成打卡。", en: "Checked in for the first time in the city."), condition: CheinCopy(zh: "完成任意一次打卡", en: "Complete any check-in")),
            L16Badge(name: CheinCopy(zh: "初探", en: "First look"), glyph: "初", tone: .success, earned: CheinCopy(zh: "2026.08.18", en: "2026.08.18"), rarity: common, about: CheinCopy(zh: "完成第一个城市主题。", en: "Complete your first city theme."), condition: CheinCopy(zh: "完成 1 个主题", en: "Complete 1 theme")),
            L16Badge(name: CheinCopy(zh: "夜行者", en: "Night walker"), glyph: "夜", tone: .accent, earned: CheinCopy(zh: "2026.11.02", en: "2026.11.02"), rarity: rare, about: CheinCopy(zh: "在 20:00 后完成一条完整路线。", en: "Complete a full route after 20:00."), condition: CheinCopy(zh: "夜间完成 1 条路线", en: "Complete 1 route at night")),
            L16Badge(name: CheinCopy(zh: "十街区", en: "Ten blocks"), glyph: "十", tone: .warning, earned: nil, rarity: rare, about: CheinCopy(zh: "点亮同一座城市的 10 个街区。", en: "Light up 10 blocks in the same city."), condition: CheinCopy(zh: "再点亮 3 个街区", en: "Light up 3 more blocks")),
        ]),
        L16BadgeGroup(title: CheinCopy(zh: "社交与俱乐部", en: "Social and clubs"), items: [
            L16Badge(name: CheinCopy(zh: "同行", en: "Companions"), glyph: "同", tone: .seal, earned: CheinCopy(zh: "2026.09.10", en: "2026.09.10"), rarity: common, about: CheinCopy(zh: "和朋友一起完成一次组队。", en: "Team up with a friend once."), condition: CheinCopy(zh: "完成 1 次组队", en: "Complete 1 team-up")),
            L16Badge(name: CheinCopy(zh: "主理人", en: "Host"), glyph: "主", tone: .warning, earned: nil, rarity: epic, about: CheinCopy(zh: "创建俱乐部并完成第一场活动。", en: "Create a club and finish your first event."), condition: CheinCopy(zh: "成为俱乐部主理人", en: "Become a club host")),
        ]),
        L16BadgeGroup(title: CheinCopy(zh: "节日限定", en: "Holiday limited"), items: [
            L16Badge(name: CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol"), glyph: "圣", tone: .seal, earned: nil, rarity: limited, about: CheinCopy(zh: "在 12 月完成圣诞颂歌城市夜游。", en: "Complete the Christmas Carol city night walk in December."), condition: CheinCopy(zh: "12月31日前完成圣诞颂歌", en: "Complete Christmas Carol by Dec 31")),
        ]),
    ]

    static var allBadges: [L16Badge] { badges.flatMap(\.items) }

    static func badge(named zh: String?) -> L16Badge {
        if let zh, let found = allBadges.first(where: { $0.name.zh == zh }) { return found }
        return allBadges[2]
    }

    static let reports: [L16Report] = [
        L16Report(id: "r9", target: CheinCopy(zh: "帖文举报", en: "Post report"), reason: CheinCopy(zh: "欺诈或虚假信息", en: "Fraud or false information"), stage: CheinCopy(zh: "已处理", en: "Handled"), tone: .success, hint: CheinCopy(zh: "平台已给出处理结论", en: "The platform has made a decision"), created: "2026-12-02 21:14", eta: nil, decided: true, appealable: true, decision: CheinCopy(zh: "经核实，该帖文含有误导性付款信息，已删除并对发布者限制发帖 7 天。", en: "After verification, this post contained misleading payment information; it has been deleted and the poster is restricted from posting for 7 days."), desc: CheinCopy(zh: "帖子里让大家私下转账报名，说是官方活动。", en: "The post asks everyone to transfer money privately to sign up, claiming it's an official event.")),
        L16Report(id: "r8", target: CheinCopy(zh: "用户举报", en: "User report"), reason: CheinCopy(zh: "骚扰或人身攻击", en: "Harassment or personal attacks"), stage: CheinCopy(zh: "调查中", en: "Under investigation"), tone: .warning, hint: CheinCopy(zh: "平台正在调查相关事实", en: "The platform is investigating the facts"), created: "2026-12-08 10:02", eta: CheinCopy(zh: "12月12日 18:00 前给出结论", en: "Decision due Dec 12, 18:00"), decided: false, appealable: false, decision: nil, desc: CheinCopy(zh: "在频道里反复私信辱骂。", en: "Repeatedly sending abusive private messages in a channel."), due: L16ReportDate.due("2026-12-12 18:00")),
        L16Report(id: "r7", target: CheinCopy(zh: "活动举报", en: "Event report"), reason: CheinCopy(zh: "危害人身安全", en: "Endangers personal safety"), stage: CheinCopy(zh: "已受理", en: "Accepted"), tone: .accent, hint: CheinCopy(zh: "平台已受理，等待调查", en: "Platform accepted; awaiting investigation"), created: "2026-12-10 08:40", eta: CheinCopy(zh: "12月13日 12:00 前给出结论", en: "Decision due Dec 13, 12:00"), decided: false, appealable: false, decision: nil, desc: CheinCopy(zh: "路线经过施工路段，没有任何提示。", en: "The route passes a construction zone with no warning."), due: L16ReportDate.due("2026-12-13 12:00")),
        L16Report(id: "r6", target: CheinCopy(zh: "俱乐部举报", en: "Club report"), reason: CheinCopy(zh: "其他", en: "Other"), stage: CheinCopy(zh: "已关闭", en: "Closed"), tone: .secondary, hint: CheinCopy(zh: "本次举报已关闭", en: "This report is closed"), created: "2026-11-21 16:30", eta: nil, decided: true, appealable: false, decision: CheinCopy(zh: "举报内容与平台规则无关，已关闭。", en: "The report doesn't involve platform rules, so it was closed."), desc: CheinCopy(zh: "俱乐部名称与我的俱乐部重名。", en: "The club name matches one of my clubs.")),
    ]

    static let moreReports: [L16Report] = [
        L16Report(id: "r5", target: CheinCopy(zh: "评论举报", en: "Comment report"), reason: CheinCopy(zh: "色情低俗", en: "Pornographic or vulgar"), stage: CheinCopy(zh: "已处理", en: "Handled"), tone: .success, hint: CheinCopy(zh: "平台已给出处理结论", en: "The platform has made a decision"), created: "2026-11-03 22:10", eta: nil, decided: true, appealable: false, decision: CheinCopy(zh: "评论已删除。", en: "The comment was removed."), desc: nil),
    ]

    static func report(id: String?) -> L16Report {
        let all = reports + moreReports
        if let id, let found = all.first(where: { $0.id == id }) { return found }
        return reports[0]
    }

    static let appeals: [L16AppealItem] = [
        L16AppealItem(id: "p1", title: CheinCopy(zh: "计分申诉 · 第 3 个节点", en: "Score appeal · Stop 3"), sub: CheinCopy(zh: "外滩夜行 · 12月6日", en: "Bund Night Walk · Dec 6"), decided: false, result: nil, session: "s1"),
        L16AppealItem(id: "p2", title: CheinCopy(zh: "成绩争议", en: "Score dispute"), sub: CheinCopy(zh: "街头寻味猎人 · 11月30日", en: "Street food hunter · Nov 30"), decided: true, result: CheinCopy(zh: "已采纳", en: "Upheld"), session: "s2"),
        L16AppealItem(id: "p3", title: CheinCopy(zh: "计分申诉 · 第 1 个节点", en: "Score appeal · Stop 1"), sub: CheinCopy(zh: "苏州河胶片计划 · 11月18日", en: "Suzhou Creek Film Project · Nov 18"), decided: true, result: CheinCopy(zh: "未采纳", en: "Not upheld"), session: "s3"),
    ]

    static let invites: [L16InviteMonth] = [
        L16InviteMonth(label: CheinCopy(zh: "2026年12月", en: "December 2026"), reward: CheinCopy(zh: "+240 积分", en: "+240 pts"), people: [
            L16InvitePerson(name: CheinCopy(zh: "阿柚", en: "A-You"), mark: "柚", avatar: "member/memoji-1.webp", when: CheinCopy(zh: "12月9日 20:14", en: "Dec 9, 20:14"), status: CheinCopy(zh: "首购奖励已到账", en: "First-purchase reward paid"), reward: CheinCopy(zh: "+120", en: "+120"), muted: false),
            L16InvitePerson(name: CheinCopy(zh: "老周", en: "Lao Zhou"), mark: "周", avatar: "member/memoji-2.webp", when: CheinCopy(zh: "12月3日 11:02", en: "Dec 3, 11:02"), status: CheinCopy(zh: "首购奖励已到账", en: "First-purchase reward paid"), reward: CheinCopy(zh: "+120", en: "+120"), muted: false),
        ]),
        L16InviteMonth(label: CheinCopy(zh: "2026年11月", en: "November 2026"), reward: CheinCopy(zh: "+120 积分", en: "+120 pts"), people: [
            L16InvitePerson(name: CheinCopy(zh: "一颗橙", en: "An orange"), mark: "橙", avatar: "member/memoji-3.webp", when: CheinCopy(zh: "11月27日 09:40", en: "Nov 27, 09:40"), status: CheinCopy(zh: "首购奖励已到账", en: "First-purchase reward paid"), reward: CheinCopy(zh: "+120", en: "+120"), muted: false),
            L16InvitePerson(name: CheinCopy(zh: "城瘾玩家5823", en: "Chein player 5823"), mark: "城", avatar: "member/avatar-default.webp", when: CheinCopy(zh: "11月20日 18:31", en: "Nov 20, 18:31"), status: CheinCopy(zh: "已注册，待首次购买", en: "Registered, awaiting first purchase"), reward: CheinCopy(zh: "待首购", en: "Awaiting first purchase"), muted: true),
        ]),
    ]

    static let moreInvites = L16InviteMonth(label: CheinCopy(zh: "2026年10月", en: "October 2026"), reward: CheinCopy(zh: "+0 积分", en: "+0 pts"), people: [
        L16InvitePerson(name: CheinCopy(zh: "小林", en: "Xiao Lin"), mark: "林", avatar: "member/avatar-default.webp", when: CheinCopy(zh: "时间待同步", en: "Time not synced"), status: CheinCopy(zh: "已注册，待首次购买", en: "Registered, awaiting first purchase"), reward: CheinCopy(zh: "待首购", en: "Awaiting first purchase"), muted: true),
    ])

    static let weekBoard: [L16BoardRow] = [
        L16BoardRow(name: CheinCopy(zh: "城市漫游者", en: "City roamer"), mark: "城", tone: .accent, points: 1280),
        L16BoardRow(name: CheinCopy(zh: "街巷观察员", en: "Street observer"), mark: "街", tone: .success, points: 1160),
        L16BoardRow(name: CheinCopy(zh: "黄昏骑行者", en: "Dusk cyclist"), mark: "黄", tone: .warning, points: 980),
        L16BoardRow(name: CheinCopy(zh: "河岸记录者", en: "Riverbank recorder"), mark: "河", tone: .seal, points: 860),
        L16BoardRow(name: CheinCopy(zh: "夜行地图册", en: "Night Walk atlas"), mark: "夜", tone: .destructive, points: 720),
        L16BoardRow(name: CheinCopy(zh: "一颗橙", en: "An orange"), mark: "橙", tone: .warning, points: 690),
        L16BoardRow(name: CheinCopy(zh: "阿柚", en: "A-You"), mark: "柚", tone: .accent, points: 610),
    ]

    static let totalBoard: [L16BoardRow] = [
        L16BoardRow(name: CheinCopy(zh: "夜行地图册", en: "Night Walk atlas"), mark: "夜", tone: .destructive, points: 12840),
        L16BoardRow(name: CheinCopy(zh: "城市漫游者", en: "City roamer"), mark: "城", tone: .accent, points: 11200),
        L16BoardRow(name: CheinCopy(zh: "阿柚", en: "A-You"), mark: "柚", tone: .seal, points: 9930),
        L16BoardRow(name: CheinCopy(zh: "街巷观察员", en: "Street observer"), mark: "街", tone: .success, points: 9020),
        L16BoardRow(name: CheinCopy(zh: "黄昏骑行者", en: "Dusk cyclist"), mark: "黄", tone: .warning, points: 8110),
        L16BoardRow(name: CheinCopy(zh: "河岸记录者", en: "Riverbank recorder"), mark: "河", tone: .accent, points: 7600),
    ]

    static let weekMe = (rank: 8, points: 540)
    static let totalMe = (rank: 2, points: 11200)

    private static let emergency = CheinCopy(zh: "如遇紧急危险，请先拨打当地报警电话，中国内地是 110。", en: "In an emergency, call the local number first: 110 in mainland China, 911 in the US.")
    private static let none = CheinCopy(zh: "", en: "")

    /// The server's reasons in its order (`CommunityReportPolicy`), as the mini-program offers them. A live report uses
    /// these: `CheinReportReason.matching` gives each one its own code, so a danger is answered as one.
    static let serverReasons: [(CheinCopy, CheinCopy, CheinCopy?)] = [
        (CheinCopy(zh: "现实人身危险或违法行为", en: "Danger to a person or illegal acts"), none, emergency),
        (CheinCopy(zh: "未成年人安全", en: "Safety of a minor"), none, emergency),
        (CheinCopy(zh: "自伤或自杀风险", en: "Risk of self-harm or suicide"), none, emergency),
        (CheinCopy(zh: "色情低俗内容", en: "Pornographic or vulgar content"), none, nil),
        (CheinCopy(zh: "人身攻击或骚扰", en: "Personal attacks or harassment"), none, nil),
        (CheinCopy(zh: "仇恨或歧视", en: "Hate or discrimination"), none, nil),
        (CheinCopy(zh: "诈骗", en: "Fraud"), none, nil),
        (CheinCopy(zh: "冒充他人", en: "Impersonation"), none, nil),
        (CheinCopy(zh: "虚假信息", en: "False information"), none, nil),
        (CheinCopy(zh: "垃圾广告或站外导流", en: "Spam or links to other platforms"), none, nil),
        (CheinCopy(zh: "隐私泄露", en: "Privacy leak"), none, nil),
        (CheinCopy(zh: "知识产权或内容盗用", en: "Copyright or stolen content"), none, nil),
        (CheinCopy(zh: "其他", en: "Other"), none, nil),
    ]

    static let reportReasons: [(CheinCopy, CheinCopy, CheinCopy?)] = [
        (CheinCopy(zh: "违法违规", en: "Illegal or non-compliant"), CheinCopy(zh: "涉及违法犯罪、违禁品等", en: "Involves illegal activity, prohibited items, etc."), nil),
        (CheinCopy(zh: "色情低俗", en: "Pornographic or vulgar"), CheinCopy(zh: "", en: ""), nil),
        (CheinCopy(zh: "欺诈或虚假信息", en: "Fraud or false information"), CheinCopy(zh: "虚假活动、诱导付款、冒充官方", en: "Fake events, payment scams, posing as official"), nil),
        (CheinCopy(zh: "骚扰或人身攻击", en: "Harassment or personal attacks"), CheinCopy(zh: "辱骂、威胁、恶意骚扰", en: "Abuse, threats, malicious harassment"), nil),
        (CheinCopy(zh: "侵犯权益", en: "Rights infringement"), CheinCopy(zh: "侵犯肖像、隐私、著作权", en: "Violates likeness, privacy or copyright"), nil),
        (CheinCopy(zh: "危害人身安全", en: "Endangers personal safety"), CheinCopy(zh: "线下活动存在安全隐患", en: "Offline event poses a safety risk"), emergency),
        (CheinCopy(zh: "其他", en: "Other"), CheinCopy(zh: "", en: ""), nil),
    ]
}
