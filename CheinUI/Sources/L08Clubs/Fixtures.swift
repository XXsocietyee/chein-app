import CheinDesign

struct L08Role {
    let state: String

    /// `detail.js` `ctxOf`: manage-* and owner-* are the owner; admin-* are scoped admins; admin-removed is a
    /// former admin who is now a member; member-nopost is a member with 允许成员发帖 off.
    var kind: String {
        switch state {
        case "owner", "manage-loading", "manage-empty", "manage-error", "manage-offline": return "owner"
        case "admin": return "admin"
        case "guest", "guest-review", "rejected": return "guest"
        case "pending": return "pending"
        case "normal", "posts-empty", "posts-error", "events-empty", "offline", "admin-removed", "member-nopost": return "member"
        default:
            if state.hasPrefix("owner-") { return "owner" }
            if state.hasPrefix("admin-") { return "admin" }
            return "member"
        }
    }

    var joined: Bool { kind == "owner" || kind == "admin" || kind == "member" }
    var manage: Bool { kind == "owner" || kind == "admin" }
    var owner: Bool { kind == "owner" }
    /// Club detail's ⋯: members, and signed-in non-members (举报 only). A signed-out guest has none (owner, 12-23).
    func showsMore(signedIn: Bool) -> Bool { !owner && (joined || signedIn) }
    var reviewClub: Bool { ["guest-review", "pending", "rejected"].contains(state) }
    /// `memberPostAllowed` off hides the composer for ordinary members; owner and admins still post.
    var postAllowed: Bool { state != "member-nopost" }
    var canPost: Bool { joined && (postAllowed || manage) }

    /// Owner stage machine (`OWNER_STAGE`); admins always get the `admin` card. Nil for non-managers.
    var stage: L08OwnerStage? {
        if kind == "admin" { return .admin }
        guard kind == "owner" else { return nil }
        switch state {
        case "owner", "manage-offline": return .invite
        case "manage-loading": return .loading
        case "manage-error": return .error
        case "manage-empty", "owner-publish": return .publish
        default: return L08OwnerStage(rawValue: String(state.dropFirst("owner-".count))) ?? .invite
        }
    }

    /// Mini-program permission gates: the owner holds all; scoped admins hold their preset.
    var perms: L08Perms {
        switch kind {
        case "owner": return .owner
        case "admin": return L08Perms.admin(state)
        default: return .empty
        }
    }

    var defaultTab: Int {
        if joined || kind == "pending" { return manage ? 3 : 0 }
        return 2
    }

    /// Role states added by the club-roles HTML (N2), for the catalogue and previews.
    static let adminStates: [String] = ["admin-scan", "admin-code", "admin-checkin", "admin-activities", "admin-events", "admin-roles"]
    static let ownerStates: [String] = [
        "owner-publish", "owner-review", "owner-sale-review", "owner-run", "owner-pending", "owner-accepted",
        "owner-recruit", "owner-price", "owner-contract", "owner-coop", "owner-execution", "owner-loading", "owner-error"
    ]
}

/// `ADMIN_PRESETS` / `OWNER_PERMS` in `detail.js` (scan / 团码 / 核销 / 活动 / 场次 / 角色 …).
struct L08Perms: Equatable {
    var scan = false
    var code = false
    var checkin = false
    var activities = false
    var events = false
    var roles = false
    var director = false
    var publish = false
    var finance = false
    var customers = false
    var govern = false
    var merchants = false
    var members = false

    static let empty = L08Perms()
    static let owner = L08Perms(
        scan: true, code: true, checkin: true, activities: true, events: true, roles: true, director: true,
        publish: true, finance: true, customers: true, govern: true, merchants: true, members: true
    )

    static func admin(_ state: String) -> L08Perms {
        switch state {
        case "admin-scan": return L08Perms(scan: true)
        case "admin-code", "admin-checkin": return L08Perms(code: true, checkin: true)
        case "admin-activities": return L08Perms(scan: true, activities: true, events: true, publish: true)
        case "admin-events": return L08Perms(events: true)
        case "admin-roles": return L08Perms(roles: true, members: true)
        default:
            return L08Perms(scan: true, code: true, checkin: true, events: true, director: true, customers: true, govern: true)
        }
    }
}

/// `OWNER_STAGE` in `detail.js` (copy verbatim from the mini-program's OWNER_STAGE_COPY). `review` and
/// `sale-review` have no button; `run`'s primary is already 开一场, so it has no second one.
enum L08OwnerStage: String {
    case publish, invite, pending, accepted, execution, coop, review, run, recruit, price, contract, loading, error, admin
    case saleReview = "sale-review"

    var label: CheinCopy {
        switch self {
        case .publish: CheinCopy(zh: "发布主题", en: "Publish theme")
        case .invite: CheinCopy(zh: "邀请商家", en: "Invite merchants")
        case .pending: CheinCopy(zh: "查看邀请进度", en: "See invite progress")
        case .accepted: CheinCopy(zh: "管理项目", en: "Manage project")
        case .execution: CheinCopy(zh: "活动运营", en: "Event operations")
        case .coop: CheinCopy(zh: "查看合作邀约", en: "See partnership invites")
        case .review: CheinCopy(zh: "主题审核中", en: "Theme in review")
        case .run: CheinCopy(zh: "开一场", en: "Host one")
        case .recruit: CheinCopy(zh: "去招商", en: "Recruit merchants")
        case .price: CheinCopy(zh: "确认终价", en: "Confirm final price")
        case .saleReview: CheinCopy(zh: "开售审核中", en: "Sale in review")
        case .contract: CheinCopy(zh: "发邀约", en: "Send invite")
        case .loading: CheinCopy(zh: "读取管理进度…", en: "Reading progress…")
        case .error: CheinCopy(zh: "重试管理进度", en: "Retry progress")
        case .admin: CheinCopy(zh: "带好眼下这一场", en: "Get ready for this round")
        }
    }

    var hint: CheinCopy? {
        switch self {
        case .publish: return CheinCopy(zh: "先发布一个俱乐部项目", en: "Publish a club project first")
        case .invite: return CheinCopy(zh: "选择一个项目，开始对接商家", en: "Pick a project to start connecting with merchants")
        case .pending: return CheinCopy(zh: "邀请已发出，等待商家回应", en: "Invite sent, waiting for the merchant")
        case .accepted: return CheinCopy(zh: "商家已接受，进入项目主办视图", en: "The merchant accepted. Open the host view.")
        case .execution: return CheinCopy(zh: "已承接项目，可查看全部项目的场次运营", en: "A project is booked. You can run sessions for every project.")
        case .coop: return CheinCopy(zh: "有 1 条合作邀约待确认", en: "1 partnership invite waiting")
        case .recruit, .price: return CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive")
        case .contract: return CheinCopy(zh: "外白渡桥 还没有合作单，不能开售", en: "Waibaidu Bridge has no partnership order yet, so it cannot go on sale")
        case .loading: return CheinCopy(zh: "正在确认项目与邀请状态", en: "Checking projects and invites")
        case .error: return CheinCopy(zh: "暂时无法确认当前阶段", en: "Can't tell the current stage right now")
        case .admin: return CheinCopy(zh: "管理员：成员与现场执行", en: "Admin: members and on-site operations")
        case .review, .run, .saleReview: return nil
        }
    }

    var primary: Bool { !(self == .review || self == .saleReview || self == .loading || self == .admin) }
    /// The side 开一场 (`ownerCanOpenSession`).
    var session: Bool { [.invite, .pending, .accepted, .execution, .coop, .recruit, .price, .contract].contains(self) }
    /// The one-line `cy-timeline` summary: index of the reached step, nil when the stage has none.
    var lead: Int? {
        switch self {
        case .invite: return 1
        case .pending: return 2
        case .accepted: return 3
        default: return nil
        }
    }
}

struct L08Club {
    let id: String
    let name: CheinCopy
    let type: CheinCopy
    let city: CheinCopy
    let members: Int
    let joinPolicy: Int
    let leader: CheinCopy
    let intro: CheinCopy
    let welcome: CheinCopy
    let topics: Int
    let pending: Int
    let mine: Bool
    let owner: Bool
    /// Prototype fixture pictures (`assets/…` without the prefix); empty = the prototype's grey fill.
    var cover: String = ""
    var logo: String = ""

    var policy: CheinCopy {
        joinPolicy == 1
            ? CheinCopy(zh: "需审核加入", en: "Join with approval")
            : CheinCopy(zh: "公开加入", en: "Open to all")
    }
}

struct L08Person: Identifiable {
    let id: String
    let name: CheinCopy
    let role: String
    let level: Int
    let joined: CheinCopy
    var avatar: String = "avatar.jpg"
    /// Live: the server's join month ("yyyy-MM") for 本月新加入; nil for samples and unknown dates.
    var joinedMonth: String? = nil
    var symbol: String { "person.crop.circle.fill" }
}

struct L08Comment: Identifiable {
    let id: String
    var author: CheinCopy
    var text: CheinCopy
    var mine: Bool
}

struct L08Post: Identifiable {
    let id: String
    var author: CheinCopy
    var when: CheinCopy
    var mine: Bool
    var text: CheinCopy
    var bodyOverride: String?
    var likes: Int
    var liked: Bool
    var comments: [L08Comment]
    var notice: Bool
    var edited: Bool
    var pinned: Bool
    var symbol: String
    let showsImage: Bool
    var avatar: String = "avatar.jpg"
    var picture: String = ""
    /// Live author member id (nil for sample posts).
    var authorID: Int? = nil
    /// Live repost and follow facts for the post actions (nil for sample posts, which keep their local toggles).
    var acts: L08PostActFacts? = nil

    func body(_ lang: CheinLang) -> String { bodyOverride ?? text.text(lang) }

    var reposts: Int { max(0, likes / 5) }
    var shares: Int { max(0, likes / 8) }
}

struct L08Event: Identifiable {
    let id: String
    let name: CheinCopy
    let address: CheinCopy
    let category: CheinCopy
    let tag: CheinCopy
    let signup: String
    let stations: String
    let km: String
    let live: Bool
    let completion: String
    var picture: String = ""
    /// A game topic (`e.game`): the 管理 tab shows 活动导演台 on it for managers holding `director`.
    var game: Bool = false

    var signupCount: String { signup.split(separator: "/").first.map(String.init) ?? signup }
    var whenLabel: CheinCopy {
        let head = tag.zh.split(separator: "·").first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? tag.zh
        let headEn = tag.en.split(separator: "·").first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? tag.en
        return CheinCopy(zh: head, en: headEn)
    }
}

struct L08BoardRow: Identifiable {
    let id: String
    let rank: Int
    let name: CheinCopy
    let detail: CheinCopy
    let points: String
    let me: Bool
    let gap: Bool
    let hidden: Int
    var avatar: String = ""
}

enum L08Data {
    static let bund = L08Club(
        id: "c1",
        name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"),
        type: CheinCopy(zh: "兴趣社群", en: "Interest group"),
        city: CheinCopy(zh: "上海", en: "Shanghai"),
        members: 26,
        joinPolicy: 0,
        leader: CheinCopy(zh: "阿柚", en: "Ayou"),
        intro: CheinCopy(
            zh: "每周五晚在外滩、北外滩和老码头之间走一条夜行路线：解谜、拍照、在江边吃一碗面。新人跟着走一次就熟了。",
            en: "Every Friday night, walk a night route between the Bund, the North Bund, and Old Dock: solve puzzles, take photos, and eat a bowl of noodles by the river. Newcomers get the hang of it after one walk."
        ),
        welcome: CheinCopy(
            zh: "欢迎！周五 19:30 老码头集合，第一次来记得带充电宝。",
            en: "Welcome! Meet Friday 19:30 at Old Dock. First timers, bring a power bank."
        ),
        topics: 3,
        pending: 2,
        mine: true,
        owner: true,
        cover: "club_apply_hero.jpg",
        logo: "fe-night.jpg"
    )

    static let creek = L08Club(
        id: "c2",
        name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"),
        type: CheinCopy(zh: "兴趣社群", en: "Interest group"),
        city: CheinCopy(zh: "上海", en: "Shanghai"),
        members: 58,
        joinPolicy: 1,
        leader: CheinCopy(zh: "老周", en: "Lao Zhou"),
        intro: CheinCopy(
            zh: "沿苏州河拍胶片，每月一条新路线。入会需要审核，说一句你想拍什么就行。",
            en: "Shoot film along Suzhou Creek, with a new route every month. Joining needs approval. Just say what you want to shoot."
        ),
        welcome: CheinCopy(zh: "", en: ""),
        topics: 1,
        pending: 0,
        mine: true,
        owner: false,
        cover: "shanghai-slice.jpg",
        logo: "city-camera.jpg"
    )

    static let taste = L08Club(
        id: "c3",
        name: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"),
        type: CheinCopy(zh: "旅行组织", en: "Travel organizer"),
        city: CheinCopy(zh: "上海", en: "Shanghai"),
        members: 12,
        joinPolicy: 1,
        leader: CheinCopy(zh: "小满", en: "Xiao Man"),
        intro: CheinCopy(zh: "暂无简介", en: "No bio yet"),
        welcome: CheinCopy(zh: "", en: ""),
        topics: 0,
        pending: 0,
        mine: false,
        owner: false
    )

    static let wukang = L08Club(
        id: "c4",
        name: CheinCopy(zh: "武康路城市相机", en: "Wukang Road city camera"),
        type: CheinCopy(zh: "内容创作团队", en: "Content creation team"),
        city: CheinCopy(zh: "上海", en: "Shanghai"),
        members: 31,
        joinPolicy: 0,
        leader: CheinCopy(zh: "Kiki", en: "Kiki"),
        intro: CheinCopy(
            zh: "用一卷胶片记住一座城。每周六下午武康路出发。",
            en: "Remember a city with a roll of film. Leaves Wukang Road every Saturday afternoon."
        ),
        welcome: CheinCopy(zh: "", en: ""),
        topics: 2,
        pending: 0,
        mine: false,
        owner: false,
        cover: "city-camera.jpg",
        logo: "city-camera.jpg"
    )

    static func club(id: String?, state: String) -> L08Club? {
        guard let id else { return L08Role(state: state).reviewClub ? creek : bund }
        return [bund, creek, taste, wukang].first { $0.id == id }
    }

    static let people: [L08Person] = [
        L08Person(id: "m1", name: CheinCopy(zh: "阿柚", en: "Ayou"), role: "owner", level: 6, joined: CheinCopy(zh: "创建俱乐部", en: "Create club"), avatar: "avatar.jpg"),
        L08Person(id: "m2", name: CheinCopy(zh: "老周", en: "Lao Zhou"), role: "admin", level: 4, joined: CheinCopy(zh: "加入 2026-03-02", en: "Joined 2026-03-02"), avatar: "city-camera.jpg"),
        L08Person(id: "m3", name: CheinCopy(zh: "小满", en: "Xiao Man"), role: "member", level: 3, joined: CheinCopy(zh: "加入 2026-05-18", en: "Joined 2026-05-18"), avatar: "flavor-tour.jpg"),
        L08Person(id: "m4", name: CheinCopy(zh: "Kiki", en: "Kiki"), role: "member", level: 2, joined: CheinCopy(zh: "加入 2026-08-09", en: "Joined 2026-08-09"), avatar: "treasure-hunter.jpg"),
        L08Person(id: "m5", name: CheinCopy(zh: "夜猫子", en: "Night owl"), role: "member", level: 1, joined: CheinCopy(zh: "加入 2026-11-30", en: "Joined 2026-11-30"), avatar: "fe-night.jpg"),
        L08Person(id: "m6", name: CheinCopy(zh: "城瘾玩家", en: "Chein player"), role: "member", level: 0, joined: CheinCopy(zh: "加入 2026-12-08", en: "Joined 2026-12-08"), avatar: "clubs-a/d_profile.jpg")
    ]

    static func posts() -> [L08Post] {
        [
            L08Post(
                id: "p1",
                author: CheinCopy(zh: "阿柚", en: "Ayou"),
                when: CheinCopy(zh: "2 小时前", en: "2 hr ago"),
                mine: false,
                text: CheinCopy(
                    zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。下周五换北外滩线，想来的在活动里报名。",
                    en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock. Next Friday we switch to the North Bund route. Sign up in the event if you want to join."
                ),
                bodyOverride: nil,
                likes: 23,
                liked: false,
                comments: [
                    L08Comment(id: "c1", author: CheinCopy(zh: "小满", en: "Xiao Man"), text: CheinCopy(zh: "第三个线索我找了二十分钟", en: "I spent twenty minutes finding the third clue"), mine: false),
                    L08Comment(id: "c2", author: CheinCopy(zh: "Kiki", en: "Kiki"), text: CheinCopy(zh: "下周一定来", en: "Definitely coming next week"), mine: false)
                ],
                notice: false,
                edited: true,
                pinned: false,
                symbol: "moon.stars",
                showsImage: true,
                avatar: "avatar.jpg",
                picture: "fe-night.jpg"
            ),
            L08Post(
                id: "p2",
                author: CheinCopy(zh: "探索者", en: "Explorer"),
                when: CheinCopy(zh: "昨天", en: "Yesterday"),
                mine: true,
                text: CheinCopy(
                    zh: "第一次跟团，节奏刚刚好，江边那碗葱油拌面记住了。",
                    en: "My first group trip; the pace was just right, and I’ll remember that scallion oil noodle bowl by the river."
                ),
                bodyOverride: nil,
                likes: 8,
                liked: false,
                comments: [],
                notice: false,
                edited: false,
                pinned: false,
                symbol: "fork.knife",
                showsImage: true,
                avatar: "avatar.jpg",
                picture: "flavor-tour.jpg"
            ),
            L08Post(
                id: "p3",
                author: CheinCopy(zh: "老周", en: "Lao Zhou"),
                when: CheinCopy(zh: "3 天前", en: "3 d ago"),
                mine: false,
                text: CheinCopy(
                    zh: "【公告】12月起集合点改到老码头东门，迟到超过 15 分钟请在群里说一声。",
                    en: "[Notice] Starting in December, we meet at the Old Dock east gate. Running more than 15 min late? Let the group know."
                ),
                bodyOverride: nil,
                likes: 15,
                liked: false,
                comments: [L08Comment(id: "c3", author: CheinCopy(zh: "阿柚", en: "Ayou"), text: CheinCopy(zh: "收到", en: "Received"), mine: false)],
                notice: true,
                edited: false,
                pinned: true,
                symbol: "megaphone",
                showsImage: false,
                avatar: "city-camera.jpg",
                picture: ""
            )
        ]
    }

    static let events: [L08Event] = [
        L08Event(
            id: "a1",
            name: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"),
            address: CheinCopy(zh: "老码头", en: "Old Dock"),
            category: CheinCopy(zh: "城市定向", en: "City Orienteering"),
            tag: CheinCopy(zh: "12月12日 19:30 · 未开始", en: "Dec 12, 19:30 · Not started"),
            signup: "6/20",
            stations: "5",
            km: "3.2km",
            live: false,
            completion: "6 / 8 · 75%",
            picture: "fe-night.jpg"
        ),
        L08Event(
            id: "a3",
            name: CheinCopy(zh: "寻宝猎人 · 豫园篇", en: "Treasure Hunter · Yu Garden edition"),
            address: CheinCopy(zh: "豫园", en: "Yu Garden"),
            category: CheinCopy(zh: "解谜路线", en: "Puzzle route"),
            tag: CheinCopy(zh: "今天 14:00 · 已开始", en: "Today 14:00 · Started"),
            signup: "12/16",
            stations: "7",
            km: "",
            live: true,
            completion: "12 / 16 · 75%",
            picture: "treasure-hunter.jpg",
            game: true
        )
    ]

    static let board: [L08BoardRow] = [
        L08BoardRow(id: "b1", rank: 1, name: CheinCopy(zh: "阿柚", en: "Ayou"), detail: CheinCopy(zh: "6 场 · 18.4km · 用时 5h12m", en: "6 events · 18.4km · Time taken 5h12m"), points: "920", me: false, gap: false, hidden: 0, avatar: "avatar.jpg"),
        L08BoardRow(id: "b2", rank: 2, name: CheinCopy(zh: "Kiki", en: "Kiki"), detail: CheinCopy(zh: "5 场 · 15.0km · 用时 4h40m", en: "5 events · 15.0km · Time taken 4h40m"), points: "810", me: false, gap: false, hidden: 0, avatar: "treasure-hunter.jpg"),
        L08BoardRow(id: "b3", rank: 3, name: CheinCopy(zh: "老周", en: "Lao Zhou"), detail: CheinCopy(zh: "4 场 · 12.2km · 用时 3h55m", en: "4 events · 12.2km · Time taken 3h55m"), points: "760", me: false, gap: false, hidden: 0, avatar: "city-camera.jpg"),
        L08BoardRow(id: "gap", rank: 0, name: CheinCopy(zh: "", en: ""), detail: CheinCopy(zh: "⋯ 中间 9 人", en: "⋯ 9 people in between"), points: "", me: false, gap: true, hidden: 9),
        L08BoardRow(id: "me", rank: 13, name: CheinCopy(zh: "你", en: "You"), detail: CheinCopy(zh: "1 场 · 3.2km · 用时 1h05m", en: "1 event · 3.2km · Time taken 1h05m"), points: "120", me: true, gap: false, hidden: 0, avatar: "avatar.jpg")
    ]

    static let sortKeys: [CheinCopy] = [
        CheinCopy(zh: "综合", en: "General"),
        CheinCopy(zh: "里程", en: "Distance"),
        CheinCopy(zh: "完成用时", en: "Time taken")
    ]

    static let directions: [CheinCopy] = [
        CheinCopy(zh: "轻社交", en: "Light social"),
        CheinCopy(zh: "深度社交", en: "Deeper connections"),
        CheinCopy(zh: "RPG体验", en: "RPG"),
        CheinCopy(zh: "城市定向", en: "City Orienteering"),
        CheinCopy(zh: "解谜路线", en: "Puzzle route"),
        CheinCopy(zh: "沉浸式剧情", en: "Immersive story"),
        CheinCopy(zh: "运动路线", en: "Sports route"),
        CheinCopy(zh: "艺术体验", en: "Art experience"),
        CheinCopy(zh: "美食体验", en: "Food experience"),
        CheinCopy(zh: "主题聚会", en: "Theme meetup")
    ]

    static let clubTypes: [CheinCopy] = [
        CheinCopy(zh: "校园社团", en: "Campus clubs"),
        CheinCopy(zh: "旅行组织", en: "Travel organizer"),
        CheinCopy(zh: "兴趣社群", en: "Interest group"),
        CheinCopy(zh: "商业活动组织方", en: "Commercial event organizer"),
        CheinCopy(zh: "内容创作团队", en: "Content creation team"),
        CheinCopy(zh: "其他", en: "Other")
    ]

    static let cities: [CheinCopy] = [
        CheinCopy(zh: "上海", en: "Shanghai"),
        CheinCopy(zh: "北京", en: "Beijing"),
        CheinCopy(zh: "杭州", en: "Hangzhou"),
        CheinCopy(zh: "苏州", en: "Suzhou"),
        CheinCopy(zh: "成都", en: "Chengdu")
    ]

    static let takenNames = ["外滩夜行俱乐部", "苏州河摄影社", "Bund Night Walk Club", "Suzhou Creek Photo Club"]
}

enum L08Strings {
    static let offline = CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time")
    static let signInDetail = CheinCopy(zh: "登录城瘾，同步你的票夹、俱乐部和城市印记", en: "Sign in to Chein to sync your ticket wallet, clubs, and city stamps")
    static let back = CheinCopy(zh: "返回", en: "Back")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let reload = CheinCopy(zh: "重新加载", en: "Reload")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let share = CheinCopy(zh: "分享", en: "Share")
    static let settings = CheinCopy(zh: "设置", en: "Settings")
    static let savedPhotos = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
    static let notSavedPhotos = CheinCopy(zh: "没有保存：请在设置里允许城瘾添加照片", en: "Not saved. Allow Chein to add photos in Settings")
    static let copied = CheinCopy(zh: "已复制链接", en: "Link copied")
    static let deleted = CheinCopy(zh: "已删除", en: "Deleted")
    static let removed = CheinCopy(zh: "已移除", en: "Removed")
    static let reported = CheinCopy(zh: "已举报", en: "Reported")
    static let host = CheinCopy(zh: "主理人", en: "Host")
    static let admin = CheinCopy(zh: "管理员", en: "Admin")
    static let posts = CheinCopy(zh: "帖文", en: "Posts")
    static let events = CheinCopy(zh: "活动", en: "Events")
    static let overview = CheinCopy(zh: "概览", en: "Overview")
    static let manage = CheinCopy(zh: "管理", en: "Manage")
}
