import Foundation
import SwiftUI
import Testing
import CheinRoute
@testable import L19Games

// r17 L15 (owner 12-22): a player who opens a route from the normal entry lands on the live play-session page; the
// app's 队伍 button (teammates' read-only progress) is mounted there through `L19GamesData.l19TeamEntry`.

@MainActor
private final class TeamPlay: L19GamesData {
    let team: Bool
    var asked: [L19PlayScope] = []
    init(team: Bool) { self.team = team }

    var l19SignedIn: Bool { true }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> {
        .loaded(L19PlayRead(scope: scope, title: "t", summary: "", mode: .story, availability: .active, stations: [],
                            doneCount: 0, activityID: scope.id))
    }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .pending(nil) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .pending(nil) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .pending(nil) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
    func l19TeamEntry(scope: L19PlayScope) -> AnyView? {
        asked.append(scope)
        return team ? AnyView(Text(verbatim: "队伍")) : nil
    }
}

@Suite(.serialized) @MainActor
struct L19TeamEntryTests {
    private func open(_ fake: TeamPlay) async -> L19Session {
        CheinData.reset()
        CheinData.register(L19GamesData.self, fake)
        let model = L19Session(pageID: "play-session", state: "normal", params: ["activityId": "7"])
        await model.loadLivePlay()
        return model
    }

    @Test func theLivePlayPageMountsTheTeamEntryForItsRun() async {
        let fake = TeamPlay(team: true)
        let model = await open(fake)
        #expect(model.livePlay != nil)
        #expect(model.liveTeamEntry() != nil)
        #expect(fake.asked.last == .activity(7))
    }

    @Test func noTeamEntryOutsideATeamRunOrBeforeThePlayLoads() async {
        #expect(await open(TeamPlay(team: false)).liveTeamEntry() == nil)
        CheinData.reset()
        CheinData.register(L19GamesData.self, TeamPlay(team: true))
        #expect(L19Session(pageID: "play-session", state: "normal", params: ["activityId": "7"]).liveTeamEntry() == nil)
    }
}
