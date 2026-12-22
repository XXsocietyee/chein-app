import Foundation
import SwiftUI
import Testing
import CheinDesign
import CheinRoute
@testable import L19Games

// G9 (docs/games/GAME-HOST-1222.md): the "This game is in Chinese" notice, and G8's link reaching the game page's own gate.

private let cityPages = ["monopoly", "city-fog", "orienteering", "orient-world"]

@Test func englishPlayersAreAskedOncePerGame() {
    for page in cityPages {
        #expect(L19LanguageNotice.asks(pageID: page, state: "normal", lang: .en, seen: { _ in false }), "\(page)")
        #expect(!L19LanguageNotice.asks(pageID: page, state: "normal", lang: .en, seen: { _ in true }), "\(page)")
    }
}

@Test func chinesePlayersAreNeverAsked() {
    for page in cityPages {
        #expect(!L19LanguageNotice.asks(pageID: page, state: "normal", lang: .zh, seen: { _ in false }), "\(page)")
    }
}

@Test func playSessionAndOtherPagesAreNeverAsked() {
    for page in ["play-session", "play-nav", "theme-picker", "theme-editor", "xmas-intro", "xmas-hunt", "unknown"] {
        #expect(!L19LanguageNotice.asks(pageID: page, state: "normal", lang: .en, seen: { _ in false }), "\(page)")
        #expect(L19LanguageNotice.game(pageID: page) == nil, "\(page)")
    }
}

@Test func reviewNavStatesAreNeverAsked() {
    for page in cityPages {
        for state in ["nav", "navigating", "nav-arrive", "nav-reroute", "nav-weak", "nav-gps", "nav-paused"] {
            #expect(L19NavPhase.of(pageID: page, state: state) != nil)
            #expect(!L19LanguageNotice.asks(pageID: page, state: state, lang: .en, seen: { _ in false }), "\(page) \(state)")
        }
    }
}

@Test func bothOrienteeringPagesShareOneAnswer() {
    #expect(L19LanguageNotice.game(pageID: "orienteering") == "orienteering")
    #expect(L19LanguageNotice.game(pageID: "orient-world") == "orienteering")
    #expect(L19LanguageNotice.game(pageID: "monopoly") == "monopoly")
    #expect(L19LanguageNotice.game(pageID: "city-fog") == "city-fog")
    let answered: (String) -> Bool = { $0 == "orienteering" }
    #expect(!L19LanguageNotice.asks(pageID: "orient-world", state: "normal", lang: .en, seen: answered))
    #expect(L19LanguageNotice.asks(pageID: "monopoly", state: "normal", lang: .en, seen: answered))
}

@Test func theStoreRemembersEachGameApart() throws {
    let suite = "L19LanguageNoticeTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = L19LanguageNoticeStore(defaults: defaults)
    #expect(!store.seen("monopoly"))
    store.remember("monopoly")
    #expect(store.seen("monopoly"))
    #expect(!store.seen("city-fog"))
    #expect(!store.seen("orienteering"))
    // A second store on the same defaults (the next launch) reads the same answer.
    #expect(L19LanguageNoticeStore(defaults: defaults).seen("monopoly"))
    #expect(!L19LanguageNotice.asks(pageID: "monopoly", state: "normal", lang: .en, seen: store.seen))
    #expect(L19LanguageNotice.asks(pageID: "city-fog", state: "normal", lang: .en, seen: store.seen))
}

@Test func theStoreKeyHoldsOnlyTheGameName() {
    #expect(L19LanguageNoticeStore.key("monopoly") == "local.game.languageNotice.monopoly")
}

@Test func theNoticeHasChineseAndEnglish() {
    let copy = [L19Copy.languageNoticeTitle, L19Copy.languageNoticeMessage, L19Copy.languageNoticePlay, L19Copy.languageNoticeNotNow]
    for line in copy {
        #expect(!line.zh.isEmpty)
        #expect(!line.en.isEmpty)
        #expect(line.zh != line.en)
    }
    #expect(L19Copy.languageNoticeTitle.en == "This game is in Chinese")
    #expect(L19Copy.languageNoticeMessage.en == "The game itself has no English version yet.")
    #expect(L19Copy.languageNoticePlay.en == "Play")
    #expect(L19Copy.languageNoticeNotNow.en == "Not now")
}

// MARK: - G8: a link opens the page; the page's own gate decides

@MainActor
private final class SignedInPlayer: L19GamesData {
    var l19SignedIn: Bool { true }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .empty }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
    func l19RetryPending(scope: L19PlayScope) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19SaveAndExit(scope: L19PlayScope) async -> Bool { false }
    func l19SkipClosed(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
}

@Suite(.serialized) @MainActor
struct L19GameLinkGateTests {
    private func linked(_ text: String) throws -> L19Session {
        let url = try #require(URL(string: text))
        let request = try #require(CheinGameLink.request(for: url))
        return L19Session(pageID: request.page, state: "normal", params: request.params)
    }

    @Test func aLinkOpensTheGamePageItselfNeverAPlay() throws {
        for (text, page) in [("chein://mp/games/monopoly", "monopoly"), ("chein://mp/games/mist", "city-fog"),
                             ("chein://mp/games/orienteering", "orienteering")] {
            let model = try linked(text)
            #expect(model.pageID == page)
            #expect(model.routeParams.isEmpty)
            #expect(!model.themePreview)
        }
    }

    /// An App Store build (no `QuestifyCityGamesPreview`, as in this test bundle) with a live session: the linked page
    /// is not allowed, so L19Root shows `CheinUnavailable`, the same as opening the page any other way.
    @Test func anAppStoreBuildKeepsTheGameClosed() throws {
        CheinData.reset()
        CheinData.register(L19GamesData.self, SignedInPlayer())
        defer { CheinData.reset() }
        #expect(!CheinCityGames.previewBuild)
        #expect(!L19FixtureWorld.active)
        for text in ["chein://mp/games/monopoly", "chein://mp/games/mist", "chein://mp/games/orienteering"] {
            let model = try linked(text)
            #expect(!model.localGameAllowed, "\(text)")
            #expect(!model.cityGameAllowed, "\(text)")
        }
    }

    /// The link adds nothing to the gate: the linked page answers exactly as the same page opened from 关于.
    @Test func theLinkedPageAnswersLikeThePageOpenedDirectly() throws {
        for text in ["chein://mp/games/monopoly", "chein://mp/games/mist", "chein://mp/games/orienteering"] {
            let model = try linked(text)
            let direct = L19Session(pageID: model.pageID, state: "normal")
            #expect(model.cityGameAllowed == direct.cityGameAllowed, "\(text)")
            #expect(model.localGameAllowed == direct.localGameAllowed, "\(text)")
        }
    }
}
