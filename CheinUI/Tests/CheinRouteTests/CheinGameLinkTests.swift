import Foundation
import Testing
@testable import CheinRoute

// G8 (docs/games/GAME-HOST-1222.md): exactly three game links, nothing else.

private func page(_ text: String) -> String? {
    guard let url = URL(string: text) else { return nil }
    return CheinGameLink.page(for: url)
}

@Test func theThreeGameLinksOpenTheirPages() {
    #expect(page("chein://mp/games/monopoly") == "monopoly")
    #expect(page("chein://mp/games/mist") == "city-fog")
    #expect(page("chein://mp/games/orienteering") == "orienteering")
    // Scheme and host are not case-sensitive, as in the app's chein:// intake.
    #expect(page("CHEIN://MP/games/monopoly") == "monopoly")
}

@Test func theLinksNameExactlyTheCityGames() {
    #expect(CheinGameLink.pages.count == 3)
    #expect(Set(CheinGameLink.pages.values) == Set(CheinCityGames.pages))
}

@Test func otherNamesAreRefused() {
    for text in [
        "chein://mp/games/city-fog",
        "chein://mp/games/orient-world",
        "chein://mp/games/play-session",
        "chein://mp/games/xmas-hunt",
        "chein://mp/games/Monopoly",
        "chein://mp/games/",
        "chein://mp/games",
        "chein://mp/game/monopoly",
        "chein://mp/Games/monopoly",
        "chein://mp/monopoly",
        "chein://games/monopoly",
        "chein://page/monopoly",
        "chein://mp/games/%6Donopoly",
        "chein://mp/games/monopoly%2Fx"
    ] {
        #expect(page(text) == nil, "\(text)")
    }
}

@Test func extraSegmentsQueriesAndFragmentsAreRefused() {
    for text in [
        "chein://mp/games/monopoly/",
        "chein://mp/games/monopoly/x",
        "chein://mp//games/monopoly",
        "chein://mp/games//monopoly",
        "chein://mp/x/games/monopoly",
        "chein://mp/games/monopoly?",
        "chein://mp/games/monopoly?theme=1",
        "chein://mp/games/monopoly?activityId=7",
        "chein://mp/games/monopoly#top",
        "chein://mp/games/monopoly#",
        "chein://user@mp/games/monopoly",
        "chein://user:pw@mp/games/monopoly",
        "chein://mp:80/games/monopoly"
    ] {
        #expect(page(text) == nil, "\(text)")
    }
}

@Test func otherSchemesAreRefused() {
    // The app rewrites `chengyin://` to `chein://` before asking (CheinDeepLink.canonicalURL).
    for text in ["chengyin://mp/games/monopoly", "https://mp/games/monopoly", "wx1234://mp/games/monopoly", "chein:mp/games/monopoly"] {
        #expect(page(text) == nil, "\(text)")
    }
}

@Test func overlongLinksAreRefused() {
    let long = "chein://mp/games/monopoly" + String(repeating: "/", count: 600)
    #expect(page(long) == nil)
}

@Test func theRequestCarriesThePageAndNoParams() throws {
    let url = try #require(URL(string: "chein://mp/games/mist"))
    let request = try #require(CheinGameLink.request(for: url, previewBuild: true))
    #expect(request.page == "city-fog")
    #expect(request.params.isEmpty)
    let themed = try #require(URL(string: "chein://mp/games/mist?theme=3"))
    #expect(CheinGameLink.request(for: themed, previewBuild: true) == nil)
}

@Test func anAppStoreBuildRefusesTheLink() throws {
    for text in ["chein://mp/games/monopoly", "chein://mp/games/mist", "chein://mp/games/orienteering"] {
        let url = try #require(URL(string: text))
        #expect(CheinGameLink.request(for: url, previewBuild: false) == nil, "\(text)")
        // The test bundle carries no QuestifyCityGamesPreview, like an App Store build.
        #expect(CheinGameLink.request(for: url) == nil, "\(text)")
    }
}
