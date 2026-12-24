import CheinRoute
import Foundation

// MARK: - club-detail · 管理 → 活动导演台 → 选择场次 (the approved way into `club-director`)
//
// The project card of a game theme shows 活动导演台 for a manager holding 导演台, when the theme has the game module on
// (`api/club/topics` `gameModuleEnabled`) and — in the live app — this build may read the director console
// (`CheinDirector.canRead`). A tap reads the theme's sessions (the old screen's `topicOverview` `activityList`):
// one session opens the page, several open 选择场次 with the real rows, none says 还没有可管理的活动场次, a failed read says
// 场次加载失败 with 重试. The page opens with `clubId`, `topicId` and `activityId`; never a sample id in the live app.

/// One session of a game theme, as the server lists it.
public struct L08DirectorSession: Sendable, Equatable, Identifiable {
    public let id: Int
    public let title: String
    /// 12月26日 19:30 — the server's start, formatted; nil when it sent none.
    public let timeText: String?
    /// The server's own status words for the session (已开始 / 未开始); nil when it sent none.
    public let statusText: String?
    /// 人在场 — only when the server sends it.
    public let onSite: Int?

    public init(id: Int, title: String, timeText: String?, statusText: String?, onSite: Int?) {
        self.id = id
        self.title = title
        self.timeText = timeText
        self.statusText = statusText
        self.onSite = onSite
    }
}

/// The live reads behind the entry (registered by the app; nothing registered = the review host's samples).
@MainActor public protocol L08DirectorEntryData: AnyObject {
    /// The club's themes with the game module on; nil when the read failed or the viewer may not read it.
    func l08GameTopicIDs(clubID: String) async -> Set<String>?
    /// The theme's sessions; `.empty` when it has none, `.failed` when the read failed.
    func l08DirectorSessions(clubID: String, topicID: String) async -> CheinLoad<[L08DirectorSession]>
}

enum L08DirectorEntry {
    /// Whether the project card shows 活动导演台.
    static func shows(director: Bool, game: Bool, live: Bool, canRead: Bool) -> Bool {
        director && game && (!live || canRead)
    }

    enum Next: Equatable {
        case open(Int)
        case pick([L08DirectorSession])
        case none
        case failed
    }

    /// What a tap does with the sessions read.
    static func next(_ load: CheinLoad<[L08DirectorSession]>) -> Next {
        switch load {
        case .loaded(let rows):
            if rows.count == 1, let only = rows.first { return .open(only.id) }
            return rows.isEmpty ? .none : .pick(rows)
        case .empty: return .none
        case .failed, .loading: return .failed
        }
    }

    /// The link of the page: real ids only.
    static func params(clubID: String, topicID: String, activityID: Int) -> [String: String] {
        ["clubId": clubID, "topicId": topicID, "activityId": String(activityID)]
    }

    /// 12月26日 19:30 · 已开始 · 12 人在场 (each part only when the server sent it).
    static func subtitle(_ session: L08DirectorSession) -> (zh: String, en: String)? {
        var zh: [String] = []
        var en: [String] = []
        if let time = session.timeText { zh.append(time); en.append(time) }
        if let status = session.statusText { zh.append(status); en.append(status) }
        if let count = session.onSite { zh.append("\(count) 人在场"); en.append("\(count) on site") }
        guard !zh.isEmpty else { return nil }
        return (zh.joined(separator: " · "), en.joined(separator: " · "))
    }
}
