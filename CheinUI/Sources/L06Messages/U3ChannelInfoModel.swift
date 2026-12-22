import SwiftUI
import CheinDesign
import CheinRoute

// u3 · channel-info (频道信息) with 管理 for admins, 12-22.
// Spec: handoff/u3/channel-info.md + channel-info.html (proto/u3-spec-1222); prototype
// proto/pages/zzzzzz-u3/channel-info.js (proto/u3-channel-info-1222). Replaces ChannelInfoView (ChannelAdmin.swift),
// which stays in place until the catalog switches to U3ChannelInfoView.

// MARK: - Capabilities

/// One switch per feature that is decided for v1 but has no backend endpoint yet (README rule 6). Where samples are not
/// allowed every switch is off and its control is hidden, never faked. Endpoints that exist today: conversations (name, muted),
/// mute / notify-pref (静音), report (举报).
struct U3ChannelInfoCapabilities: Equatable {
    /// 置顶 — needs a pin endpoint.
    var pin: Bool
    /// 搜索 — needs message search.
    var search: Bool
    /// 慢速模式 — needs slow mode.
    var slowMode: Bool
    /// Member cluster, 成员 list and the member menu — needs a group roster (with last-spoke time) and remove / set admin.
    var roster: Bool
    /// 照片 — needs a group media list.
    var photos: Bool
    /// 公告 — needs a group notice read / write.
    var notice: Bool
    /// 退出群聊 / 解散群聊 — needs leave and dissolve.
    var leave: Bool
    /// 管理 page rows: 只有管理员能发言, 加入需要同意, 加入申请, 名称, 管理员.
    var manage: Bool
    /// 只在 @ 我时 — needs notify-pref with a mention-only level (plain mute exists).
    var mentionOnly: Bool

    static let none = U3ChannelInfoCapabilities(pin: false, search: false, slowMode: false, roster: false, photos: false,
                                                notice: false, leave: false, manage: false, mentionOnly: false)
    static let all = U3ChannelInfoCapabilities(pin: true, search: true, slowMode: true, roster: true, photos: true,
                                               notice: true, leave: true, manage: true, mentionOnly: true)

    static var current: U3ChannelInfoCapabilities {
        // Samples are for previews and CheinHost: a signed-in build never says 已改名 or 已解散 when nothing happened.
        CheinData.samplesAllowed ? .all : .none
    }
}

// MARK: - Values

enum U3ChannelInfoRole: Equatable {
    case member, admin, owner
}

enum U3ChannelInfoNotify: String, CaseIterable, Identifiable {
    case all, mention, off

    var id: String { rawValue }

    var title: CheinCopy {
        switch self {
        case .all: CheinCopy(zh: "全部", en: "All")
        case .mention: CheinCopy(zh: "只在 @ 我时", en: "Only when @mentioned")
        case .off: CheinCopy(zh: "关闭", en: "Off")
        }
    }

    /// The tile under the picture: 静音 until something is muted.
    var tile: CheinCopy {
        switch self {
        case .all: CheinCopy(zh: "静音", en: "Mute")
        case .mention: CheinCopy(zh: "只在 @ 我时", en: "@ only")
        case .off: CheinCopy(zh: "已静音", en: "Muted")
        }
    }

    var symbol: String { self == .mention ? "bell" : "bell.slash" }

    var outcome: CheinCopy {
        switch self {
        case .all: CheinCopy(zh: "全部消息都会通知你", en: "You'll be notified of every message")
        case .mention: CheinCopy(zh: "只在有人 @ 你时通知", en: "Notified only when someone @mentions you")
        case .off: CheinCopy(zh: "已静音", en: "Muted")
        }
    }
}

enum U3ChannelInfoSlow {
    static let stops: [CheinCopy] = [
        CheinCopy(zh: "关", en: "Off"),
        CheinCopy(zh: "10 秒", en: "10 s"),
        CheinCopy(zh: "30 秒", en: "30 s"),
        CheinCopy(zh: "1 分", en: "1 min"),
        CheinCopy(zh: "5 分", en: "5 min")
    ]

    /// The sentence above the slider.
    static func line(_ stop: Int) -> CheinCopy {
        guard stop > 0, stop < stops.count else { return CheinCopy(zh: "大家可以随时发", en: "Everyone can post any time") }
        let s = stops[stop]
        return CheinCopy(zh: "每人每 \(s.zh)发一条", en: "One message per person every \(s.en)")
    }
}

struct U3ChannelInfoPerson: Identifiable, Hashable {
    let id: String
    let name: CheinCopy
    /// Bundled picture path (CheinPicture); nil draws a grey circle with a white letter.
    let picture: String?
    let letter: String
}

/// One line of 搜索 results.
struct U3ChannelInfoHit: Identifiable {
    enum Kind: Int, CaseIterable { case all, image, location, route }
    let id: String
    let person: String
    let kind: Kind
    let text: CheinCopy
    var picture: String?
}

// MARK: - Store

/// The group shown by channel-info and edited by 管理. One object, shared by both pages, so Back lands on current data.
@MainActor
final class U3ChannelInfoStore: ObservableObject {
    @Published var roomID = "c1"
    @Published var name = CheinCopy(zh: "", en: "")
    /// Set when this is a team's own chat. Leaving the chat is not leaving the team, so the page offers neither 退出群聊
    /// nor 管理 for it; both live on team-detail.
    @Published var teamID: String?
    @Published var clubID: String?
    @Published var clubName: CheinCopy?
    @Published var hubPicture: String?
    @Published var hubLetter = ""
    /// Most recent talker first; the cluster shows the first ten.
    @Published var people: [U3ChannelInfoPerson] = []
    @Published var count = 0
    @Published var notice: CheinCopy?
    @Published var photos: [String] = []
    @Published var photoCount = 0
    @Published var notify: U3ChannelInfoNotify = .all
    @Published var pinned = false
    @Published var slow = 0
    @Published var adminOnly = false
    @Published var approve = false
    @Published var requests = 0
    @Published var ownerID = ""
    @Published var admins: [String] = []
    @Published var hits: [U3ChannelInfoHit] = []
    private(set) var loaded = false

    func person(_ id: String) -> U3ChannelInfoPerson? { people.first { $0.id == id } }

    func role(for state: String) -> U3ChannelInfoRole {
        if teamID != nil { return .member }
        switch state {
        case "owner": return .owner
        case "admin": return .admin
        default:
            if ownerID == L06People.me { return .owner }
            return admins.contains(L06People.me) ? .admin : .member
        }
    }

    func tag(_ id: String) -> CheinCopy? {
        if id == ownerID {
            return teamID == nil ? CheinCopy(zh: "群主", en: "Owner") : CheinCopy(zh: "队长", en: "Captain")
        }
        if admins.contains(id) { return CheinCopy(zh: "管理员", en: "Admin") }
        return nil
    }

    func remove(_ id: String) {
        people.removeAll { $0.id == id }
        admins.removeAll { $0 == id }
        count = max(1, count - 1)
    }

    func setAdmin(_ id: String, _ on: Bool) {
        if on {
            if !admins.contains(id) { admins.append(id) }
        } else {
            admins.removeAll { $0 == id }
        }
    }

    /// Fills the store once. The drawn sample (DEBUG / previews / CheinHost) for the Bund group; otherwise the module's
    /// existing room model (`L06ChatBox.room`, `L06People`). Release builds reach this page only through the catalog,
    /// which keeps it unavailable until a live source exists.
    func load(roomID: String, small: Bool, team: Bool = false) {
        guard !loaded else { return }
        loaded = true
        self.roomID = roomID
        #if DEBUG
        if CheinData.samplesAllowed, roomID == "c1" {
            U3ChannelInfoSample.fill(self, small: small || team)
            if team { U3ChannelInfoSample.makeTeam(self) }
            return
        }
        #endif
        let room = L06ChatBox.room(roomID)
        name = room.name
        clubID = room.club
        clubName = room.club.flatMap { L06Lists.club($0)?.title }
        hubPicture = nil
        hubLetter = L06People.letter(roomID)
        people = room.members.map { id in
            U3ChannelInfoPerson(id: id, name: L06People.name(id), picture: L06People.picture(id), letter: L06People.letter(id))
        }
        count = people.count
        notice = room.notice
        adminOnly = room.readonly
        let owner = room.owner ? L06People.me : (room.members.first { $0 != L06People.me } ?? L06People.me)
        ownerID = owner
        admins = [owner]
    }
}

// MARK: - Sample (DEBUG only)

#if DEBUG
enum U3ChannelInfoSample {
    static let people: [U3ChannelInfoPerson] = {
        let rows: [(String, String, String, String?)] = [
            ("u3-lin", "林野", "Lin Ye", "member/memoji-1.webp"),
            ("u3-zhou", "老周", "Lao Zhou", "member/memoji-3.webp"),
            ("u3-you", "阿柚", "Ayou", "member/memoji-2.webp"),
            ("u3-man", "小满", "Xiao Man", "member/avatar-default.webp"),
            ("u3-bei", "北北", "Beibei", nil),
            ("u3-xu", "许诺", "Xu Nuo", nil),
            ("u3-mo", "墨墨", "Momo", nil),
            ("u3-chen", "陈一", "Chen Yi", nil),
            ("u3-xia", "夏夏", "Xiaxia", nil),
            ("u3-fang", "方圆", "Fang Yuan", nil),
            ("me", "探索者", "Explorer", "avatar.jpg"),
            ("u3-an", "安安", "An'an", nil),
            ("u3-bai", "白鹭", "Bai Lu", nil),
            ("u3-cheng", "程程", "Chengcheng", nil),
            ("u3-dong", "冬青", "Dong Qing", nil),
            ("u3-er", "二木", "Er Mu", nil),
            ("u3-gao", "高远", "Gao Yuan", nil),
            ("u3-he", "何夕", "He Xi", nil),
            ("u3-jiang", "江南", "Jiang Nan", nil),
            ("u3-ke", "可乐", "Kele", nil),
            ("u3-lu", "鹿鸣", "Lu Ming", nil),
            ("u3-mi", "米粒", "Mili", nil),
            ("u3-nan", "南风", "Nan Feng", nil)
        ]
        return rows.map { U3ChannelInfoPerson(id: $0.0, name: CheinCopy(zh: $0.1, en: $0.2), picture: $0.3, letter: String($0.1.prefix(1))) }
    }()

    /// p12 · p8 · p13 · p20 in the drawing. p8 (cover-9914401) is not bundled in CheinAssets; cover-9914301 stands in.
    static let photos = ["fe-night.jpg", "gameplay/cover-9914301.jpg", "shanghai-slice.jpg", "gameplay/xm-sh.jpg",
                         "gameplay/cover-9913601.jpg", "midlife-day.jpg", "treasure-hunter.jpg", "club_apply_hero.jpg"]

    @MainActor static func makeTeam(_ store: U3ChannelInfoStore) {
        store.teamID = "1"
        store.clubID = nil
        store.clubName = nil
        store.notice = nil
        store.name = CheinCopy(zh: "外滩夜行 2 队", en: "Bund Night Walk Team 2")
        store.admins = ["u3-zhou"]
    }

    @MainActor static func fill(_ store: U3ChannelInfoStore, small: Bool) {
        store.name = CheinCopy(zh: "外滩夜行", en: "Bund Night Walk")
        store.clubID = "c1"
        store.clubName = CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club")
        store.hubPicture = "club_apply_hero.jpg"
        store.hubLetter = "外"
        if small {
            store.people = people.filter { ["u3-zhou", "u3-lin", "me"].contains($0.id) }
            store.count = 3
            store.photoCount = 6
        } else {
            store.people = people
            store.count = 23
            store.photoCount = 48
        }
        store.photos = photos
        store.notice = CheinCopy(zh: "19:30 老码头集合，穿好走的鞋。下雨改到周日。", en: "Meet at Old Dock at 19:30. Wear walking shoes. If it rains, we move to Sunday.")
        store.ownerID = "u3-zhou"
        store.admins = ["u3-zhou", "u3-lin"]
        store.slow = 2
        store.approve = true
        store.requests = 2
        store.hits = [
            U3ChannelInfoHit(id: "h1", person: "u3-zhou", kind: .all, text: CheinCopy(zh: "19:30 老码头集合，穿好走的鞋。", en: "Meet at Old Dock at 19:30. Wear walking shoes.")),
            U3ChannelInfoHit(id: "h2", person: "u3-you", kind: .image, text: CheinCopy(zh: "[图片]", en: "[Photo]"), picture: "fe-night.jpg"),
            U3ChannelInfoHit(id: "h3", person: "u3-zhou", kind: .location, text: CheinCopy(zh: "[位置] 老码头 · 中山南路 505 号", en: "[Location] Old Dock · 505 Zhongshan S. Rd")),
            U3ChannelInfoHit(id: "h4", person: "u3-lin", kind: .route, text: CheinCopy(zh: "[路线] 外滩夜行 · 6 站", en: "[Route] Bund Night Walk · 6 stops")),
            U3ChannelInfoHit(id: "h5", person: "u3-lin", kind: .all, text: CheinCopy(zh: "下雨的话改到周日，大家看群公告。", en: "If it rains we move to Sunday — check the notice.")),
            U3ChannelInfoHit(id: "h6", person: "u3-man", kind: .image, text: CheinCopy(zh: "[图片]", en: "[Photo]"), picture: "shanghai-slice.jpg")
        ]
    }
}
#endif

// MARK: - Metrics

enum U3ChannelInfoMetric {
    /// The drawing's cluster board: 320 pt wide, 262 pt tall, hub centre at (160, 132).
    static let boardWidth: CGFloat = 320
    static let boardHeight: CGFloat = 262
    static let hubCentre = CGPoint(x: 160, y: 132)
    static let hub: CGFloat = 124
    static let hubRing: CGFloat = 5
    /// Horizontal spread of the slots on a phone wider than the board (402 pt → 1.16, as in the prototype).
    static let maxSpread: CGFloat = 1.16
    static let tile: CGFloat = 62
    static let tileRadius: CGFloat = 16
    static let cardGap: CGFloat = 14
    static let photo: CGFloat = 84
    static let photoRadius: CGFloat = 10
    static let photoGap: CGFloat = 4
    static let rowFace: CGFloat = 40
    static let adminFace: CGFloat = 34
    static let axFace: CGFloat = 56
    static let drift: CGFloat = 6
}
