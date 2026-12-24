import CheinRoute
import Foundation
import L08Clubs

/// Live club-detail · 管理 → 活动导演台 → 选择场次 (`L08DirectorEntryData`). The same reads the old screen used:
/// `.topics` (`gameModuleEnabled`, as `ClubManagedProjectRow`) and the theme's `.topicOverview` `activityList`
/// (`ClubDetailR8MountModel.topicSessionsResult`). Reads only; the page gets value types.
@MainActor final class L08DirectorEntryLive: L08DirectorEntryData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    func l08GameTopicIDs(clubID raw: String) async -> Set<String>? {
        guard let clubID = Int(raw), clubID > 0, let governance = session?.clubManagementContext.governance else { return nil }
        guard let topics = try? await governance.access.read(.topics, scope: .init(clubID: clubID), options: [:]) else { return nil }
        return Set(Self.gameTopicIDs(topics.value).map(String.init))
    }

    func l08DirectorSessions(clubID rawClub: String, topicID rawTopic: String) async -> CheinLoad<[L08DirectorSession]> {
        guard let clubID = Int(rawClub), let topicID = Int(rawTopic), clubID > 0, topicID > 0,
              let governance = session?.clubManagementContext.governance else {
            return .failed(message: "")
        }
        let locale = Locale.autoupdatingCurrent
        switch await ClubDetailR8MountModel.topicSessionsResult(topicID: topicID, clubID: clubID, locale: locale, access: governance.access) {
        case .success(let rows):
            let sessions = Self.sessions(rows)
            return sessions.isEmpty ? .empty : .loaded(sessions)
        case .failure:
            return .failed(message: "")
        }
    }

    /// `/api/club/topics` rows with the game module on.
    static func gameTopicIDs(_ value: ClubGovernanceValue) -> Set<Int> {
        Set((value.array ?? []).compactMap { (row: ClubGovernanceValue) -> Int? in
            guard let id = row["id"].int, id > 0,
                  row["gameModuleEnabled"].bool == true || row["gameModuleEnabled"].int == 1 else { return nil }
            return id
        })
    }

    /// The old screen's session rows; the server sends no status words or on-site count in this list.
    static func sessions(_ rows: [ClubManagedDirectorSession]) -> [L08DirectorSession] {
        rows.map { (row: ClubManagedDirectorSession) -> L08DirectorSession in
            L08DirectorSession(id: row.id, title: row.title, timeText: row.timeLabel, statusText: nil, onSite: nil)
        }
    }
}
