import CheinRoute
import Foundation
import Testing
@testable import L08Clubs

// club-detail · 管理 → 活动导演台 → 选择场次: who sees the row, and what a tap does with the sessions read.

private func session(_ id: Int) -> L08DirectorSession {
    L08DirectorSession(id: id, title: "外滩夜色定向赛 · \(id)", timeText: "12月26日 19:30", statusText: nil, onSite: nil)
}

@Test func oneSessionOpensThePage() {
    #expect(L08DirectorEntry.next(.loaded([session(4101)])) == .open(4101))
}

@Test func severalSessionsOpenThePicker() {
    let rows = [session(4101), session(4102), session(4103)]
    #expect(L08DirectorEntry.next(.loaded(rows)) == .pick(rows))
}

@Test func noSessionSaysSo() {
    #expect(L08DirectorEntry.next(.empty) == .none)
    #expect(L08DirectorEntry.next(.loaded([])) == .none)
}

@Test func aFailedReadOffersRetry() {
    #expect(L08DirectorEntry.next(.failed(message: "")) == .failed)
}

// 现场名册与核销: the sessions of all themes in one list, and the link of the chosen one.

@Test func sessionsOfSeveralThemesBecomeOneList() {
    let merged = L08DirectorEntry.merged([.loaded([session(4101), session(4102)]), .empty, .loaded([session(4102), session(4201)])])
    #expect(L08DirectorEntry.next(merged) == .pick([session(4101), session(4102), session(4201)]))
}

@Test func aFailedThemeFailsTheListOnlyWithoutSessions() {
    #expect(L08DirectorEntry.next(L08DirectorEntry.merged([.failed(message: ""), .empty])) == .failed)
    #expect(L08DirectorEntry.next(L08DirectorEntry.merged([.failed(message: ""), .loaded([session(4101)])])) == .open(4101))
    #expect(L08DirectorEntry.next(L08DirectorEntry.merged([.empty, .empty])) == .none)
    #expect(L08DirectorEntry.next(L08DirectorEntry.merged([])) == .none)
}

@Test func theRosterLinkNamesTheSession() {
    #expect(L08DirectorEntry.rosterParams(clubID: "9001", activityID: 4101, rows: [session(4101)])
        == ["clubId": "9001", "activityId": "4101", "when": "12月26日 19:30"])
    #expect(L08DirectorEntry.rosterParams(clubID: "9001", activityID: 4102, rows: []) == ["clubId": "9001", "activityId": "4102"])
}

@Test func theRowFollowsRightGameModuleAndGate() {
    // A manager with 导演台 on a game theme, live, with the gate open.
    #expect(L08DirectorEntry.shows(director: true, game: true, live: true, canRead: true))
    // A member (no 导演台), a theme without the game module, or a build that may not read the console: no row.
    #expect(L08DirectorEntry.shows(director: false, game: true, live: true, canRead: true) == false)
    #expect(L08DirectorEntry.shows(director: true, game: false, live: true, canRead: true) == false)
    #expect(L08DirectorEntry.shows(director: true, game: true, live: true, canRead: false) == false)
    // The review host keeps its sample row.
    #expect(L08DirectorEntry.shows(director: true, game: true, live: false, canRead: false))
}

@Test func thePageOpensWithRealIDsOnly() {
    #expect(L08DirectorEntry.params(clubID: "9001", topicID: "3021", activityID: 4101)
            == ["clubId": "9001", "topicId": "3021", "activityId": "4101"])
}

@Test func theSubtitleHoldsOnlyWhatTheServerSent() {
    #expect(L08DirectorEntry.subtitle(L08DirectorSession(id: 1, title: "t", timeText: nil, statusText: nil, onSite: nil)) == nil)
    let line = L08DirectorEntry.subtitle(L08DirectorSession(id: 1, title: "t", timeText: "12月26日 19:30", statusText: "进行中", onSite: nil))
    #expect(line?.zh == "12月26日 19:30 · 进行中")
}

#if DEBUG
/// `club-detail@live-director-pick` must really open 选择场次: the scripted viewer owns the club (owner holds 导演台)
/// and the scripted game theme is one of the club's live rows. Fails here rather than showing the plain page.
@MainActor @Test func theDirectorPickPictureHasAnOwnerAndAGameTheme() async throws {
    let json = try #require(L08LiveSample.world.data(using: .utf8))
    let doc = try CheinFixtureWorld.document(json: json, role: L08LiveSample.role(for: "club-detail"))
    let clubs = L08ClubsFixtureData(doc)
    guard case .loaded(let club) = await clubs.clubDetail(clubID: L08LiveSample.clubID) else {
        Issue.record("the scripted club does not load")
        return
    }
    let role = L08Role(state: L08LiveMap.roleState(club))
    #expect(role.owner)
    #expect(role.perms.director)
    guard case .loaded(let events) = await clubs.clubEvents(clubID: L08LiveSample.clubID) else {
        Issue.record("the scripted club has no themes")
        return
    }
    #expect(events.contains { $0.id == L08LiveSample.directorTopicID })
    #expect(L08DirectorEntry.shows(director: role.perms.director, game: true, live: true, canRead: true))
}
#endif

// 现场名册与核销 (PR #1078 review): one theme failing keeps the picker with the others' sessions; all failing is the
// failure; the themes are read at the same time, a few at once, in a stable order.

@Test func rosterOneThemeFailingShowsThePicker() {
    let loads: [CheinLoad<[L08DirectorSession]>] = [.failed(message: ""), .loaded([session(4101)])]
    #expect(L08DirectorEntry.partlyFailed(loads))
    // A single session from the others does not open at once: the picker shows it with 部分场次加载失败.
    #expect(L08DirectorEntry.rosterNext(loads) == .pick([session(4101)]))
    let more: [CheinLoad<[L08DirectorSession]>] = [.loaded([session(4101)]), .failed(message: ""), .loaded([session(4201)])]
    #expect(L08DirectorEntry.rosterNext(more) == .pick([session(4101), session(4201)]))
    // Every theme read: a single session opens at once, as before.
    #expect(!L08DirectorEntry.partlyFailed([.loaded([session(4101)]), .empty]))
    #expect(L08DirectorEntry.rosterNext([.loaded([session(4101)]), .empty]) == .open(4101))
}

@Test func rosterAllThemesFailingIsTheFailure() {
    let loads: [CheinLoad<[L08DirectorSession]>] = [.failed(message: ""), .failed(message: "")]
    #expect(!L08DirectorEntry.partlyFailed(loads))
    #expect(L08DirectorEntry.rosterNext(loads) == .failed)
    // A failure next to themes without sessions: still the failure, never 还没有可管理的活动场次.
    #expect(L08DirectorEntry.rosterNext([.empty, .failed(message: "")]) == .failed)
}

@MainActor private final class RosterReads {
    var running = 0
    var most = 0
    var asked: [String] = []

    func read(_ topic: String) async -> CheinLoad<[L08DirectorSession]> {
        asked.append(topic)
        running += 1
        most = max(most, running)
        // The later themes answer first, so the order of the answers is not the order of the reads.
        let wait: Int = 40 - (Int(topic) ?? 0) * 5
        try? await Task.sleep(for: .milliseconds(max(1, wait)))
        running -= 1
        if topic == "3" { return .failed(message: "") }
        return .loaded([L08DirectorSession(id: (Int(topic) ?? 0) * 100, title: topic, timeText: nil, statusText: nil, onSite: nil)])
    }
}

@MainActor @Test func rosterThemesAreReadAtTheSameTimeInAStableOrder() async {
    let reads = RosterReads()
    let topics: [String] = L08DirectorEntry.uniqueTopics(["1", "2", "3", "2", "4", "5", "6", ""])
    #expect(topics == ["1", "2", "3", "4", "5", "6"])
    let loads: [CheinLoad<[L08DirectorSession]>] = await L08DirectorEntry.readAll(topics, limit: 3) { (topic: String) in
        await reads.read(topic)
    }
    #expect(reads.asked.count == 6)
    #expect(reads.most > 1)
    #expect(reads.most <= 3)
    // In the themes' order, whatever answered first.
    let merged: CheinLoad<[L08DirectorSession]> = L08DirectorEntry.merged(loads)
    if case .loaded(let rows) = merged {
        #expect(rows.map(\.id) == [100, 200, 400, 500, 600])
    } else {
        Issue.record("expected sessions")
    }
    #expect(L08DirectorEntry.partlyFailed(loads))
    let none: [CheinLoad<[L08DirectorSession]>] = await L08DirectorEntry.readAll([], limit: 3) { (_: String) in .empty }
    #expect(none.isEmpty)
}
