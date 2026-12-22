import Foundation
import Testing
@testable import L19Games

enum L19GamesContract {
    static let ids = [
        "monopoly",
        "city-fog",
        "orienteering",
        "orient-world",
        "play-session",
        "play-story",
        "play-chapter",
        "play-nav",
        "theme-picker",
        "theme-editor",
        "xmas-intro",
        "xmas-hunt"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L19Games.pages.map(\.id) == L19GamesContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L19Games.pages.count == L19GamesContract.ids.count)
    for page in L19Games.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func offlineGamesStayLocalAndSampleHuntsNeverClaimRealProgress() throws {
    let hunt = try #require(L19Games.pages.first { $0.id == "xmas-hunt" })
    for page in L19Games.pages {
        for state in page.states {
            let official = page.id == hunt.id && ["book", "flip", "hunting", "xmas-finale"].contains(state)
            #expect(L19Games.entry(for: page.id, state: state, hosted: true) == (official ? "journey-xmas" : nil))
            #expect(L19Games.entry(for: page.id, state: state, hosted: false) == nil)
        }
    }
    #expect(L19Games.entry(for: "journey-xmas", state: "normal", hosted: true) == "journey-xmas")
    #expect(L19Games.entry(for: "orient-world", state: "normal", hosted: true) == nil)
}

@Test func localLookRoundTripsPerThemeAndRejectsInvalidData() throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var look = L19Look(family: "paper", palette: "blue", font: "song", background: "plain", size: 18, reduceMotion: true)
    #expect(look.save(for: "a", in: defaults))
    #expect(L19Look.saved(for: "a", in: defaults) == look)
    #expect(L19Look.saved(for: "b", in: defaults) == nil)
    look.size = 200
    #expect(!look.save(for: "a", in: defaults))
    #expect(L19Look.saved(for: "a", in: defaults)?.size == 18)
}

@Test func hostedEditorUsesTheTranslatedChapterForEveryTheme() {
    for theme in L19Content.themes {
        let text = L19EditorSample.englishExcerpt(theme)
        #expect(!text.isEmpty)
        #expect(text.range(of: #"\p{Han}"#, options: .regularExpression) == nil)
    }
}

/// The gameplay fixture world (Resources/DebugFixtures/gameplay-fixture-1220.json) decodes into the five themes with
/// their own looks, chapters and stations.
@Test func fixtureWorldDecodesEveryThemeInItsOwnLook() throws {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/DebugFixtures/gameplay-fixture-1220.json")
    try L19FixtureWorld.install(json: Data(contentsOf: url))
    defer { L19FixtureWorld.reset() }
    let themes = L19Content.themes
    #expect(themes.map(\.id) == ["9914601", "9913301", "9913601", "9914001", "9914301"])
    #expect(themes.map(\.family) == ["stardust", "paper", "paper", "survival", "cyber"])
    #expect(themes.map(\.palette) == ["default", "yellow", "blue", "blue", "default"])
    #expect(themes.map(\.font) == ["hand", "song", "hand", "kai", "hei"])
    for theme in themes {
        #expect(!theme.chapters.isEmpty)
        #expect(!theme.stops.isEmpty)
        #expect(theme.orderedStops.first?.number == 1)
    }
    #expect(L19FixtureWorld.kits.count == 25)
    #expect(L19FixtureWorld.tickets.count == 3)
}

@Test func launchLookParsesThemeAndExplicitForms() throws {
    #expect(L19LaunchLook.parse("theme3")?.themeIndex == 3)
    #expect(L19LaunchLook.parse("theme3")?.look == nil)
    let explicit = try #require(L19LaunchLook.parse("cyber.red.mono.t2"))
    #expect(explicit.themeIndex == 2)
    #expect(explicit.look?.family == "cyber")
    #expect(explicit.look?.palette == "red")
    #expect(explicit.look?.font == "mono")
    #expect(L19LaunchLook.parse("paper.xmas.hand.t0") == nil)
    #expect(L19LaunchLook.parse("nonsense") == nil)
}
