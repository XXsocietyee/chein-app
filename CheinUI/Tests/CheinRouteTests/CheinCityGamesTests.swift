import Testing
@testable import CheinRoute

@Test func cityGamesOpenOnlyForTheExactBuildValue() {
    #expect(CheinCityGames.isOn("YES"))
    for value in ["NO", "", "yes", "1", "$(QUESTIFY_CITY_GAMES_PREVIEW)"] {
        #expect(!CheinCityGames.isOn(value))
    }
    #expect(!CheinCityGames.isOn(nil))
    #expect(!CheinCityGames.isOn(true))
}

@Test func cityGamesStayOffWithoutTheBuildSetting() {
    // The test bundle carries no QuestifyCityGamesPreview, like any build that forgets the setting.
    #expect(!CheinCityGames.previewBuild)
}
