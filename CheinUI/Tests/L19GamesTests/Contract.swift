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
