import CheinDesign
import CheinRoute
import Foundation
import SwiftUI
import Testing
@testable import L19Games

// games wave 5, job 1: a play whose ticket ran out still opens the chapters the player reached.

@MainActor
private final class TicketFake: L19GamesData {
    /// The runtime keeps chapters for this play.
    var kept = false
    var asked: [L19FinishPart] = []

    var l19SignedIn: Bool { true }
    var l19AccountKey: String? { "account-a" }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> {
        .loaded(L19PlayRead(scope: scope, title: "", summary: "", mode: .unknown, availability: .ticketRequired,
                            stations: [], doneCount: 0, activityID: nil))
    }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
    func l19FinishPage(scope: L19PlayScope, part: L19FinishPart, toSquare: @escaping @MainActor () -> Void) -> AnyView? {
        asked.append(part)
        return kept ? AnyView(Text(verbatim: "chapters")) : nil
    }
}

@Suite(.serialized) @MainActor
struct L19TicketEndedTests {
    @Test func theTicketCardOffersChaptersOnlyWhenSomeAreKept() async {
        let fake = TicketFake()
        CheinData.reset()
        CheinData.register(L19GamesData.self, fake)
        let params = ["topicId": "7"]
        let model = L19Session(pageID: "play-session", state: "normal", params: params)
        await model.loadLivePlay()
        #expect(model.state == "need-pass")
        let none: AnyView? = L19LivePlayGate.chaptersPage(params: params)
        #expect(none == nil)
        fake.kept = true
        let page: AnyView? = L19LivePlayGate.chaptersPage(params: params)
        #expect(page != nil)
        #expect(fake.asked == [.archive, .archive])
    }

    @Test func withoutAPlayThereIsNoChapterPage() {
        let fake = TicketFake()
        fake.kept = true
        CheinData.reset()
        CheinData.register(L19GamesData.self, fake)
        let page: AnyView? = L19LivePlayGate.chaptersPage(params: [:])
        #expect(page == nil)
        #expect(fake.asked.isEmpty)
    }
}
