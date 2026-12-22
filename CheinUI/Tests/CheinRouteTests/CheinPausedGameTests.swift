import Testing
@testable import CheinRoute

// G3: the paused game the lists read, and the question before another game ends it.

@Test func switchingGamesAsksInBothLanguages() {
    let prompt = CheinGamePause.switchPrompt(opening: "monopoly", paused: "city-fog")
    #expect(prompt?.zh == "打开「城市大富翁」会结束暂停中的「城市迷雾」。")
    #expect(prompt?.en == "Opening City Monopoly ends your paused City Mist game.")
    #expect(CheinGamePause.open.zh == "打开" && CheinGamePause.open.en == "Open")
    #expect(CheinGamePause.cancel.zh == "取消" && CheinGamePause.cancel.en == "Cancel")
    #expect(CheinGamePause.continueLabel.zh == "继续" && CheinGamePause.continueLabel.en == "Continue")
}

@Test func nothingToAskWhenNothingEnds() {
    #expect(CheinGamePause.switchPrompt(opening: "monopoly", paused: nil) == nil)
    #expect(CheinGamePause.switchPrompt(opening: "monopoly", paused: "monopoly") == nil)
    #expect(CheinGamePause.switchPrompt(opening: "play-session", paused: "monopoly") == nil)
    #expect(CheinGamePause.switchPrompt(opening: "monopoly", paused: "unknown") == nil)
}

@Test func everyCityGameHasATitle() {
    for page in CheinCityGames.pages + ["orient-world"] {
        #expect(CheinGamePause.title(of: page) != nil, "\(page)")
    }
    #expect(CheinGamePause.title(of: "play-session") == nil)
}

@Test func onlyThePausedRowSaysContinue() {
    #expect(CheinGamePause.continues("city-fog", paused: "city-fog"))
    #expect(!CheinGamePause.continues("monopoly", paused: "city-fog"))
    #expect(!CheinGamePause.continues("monopoly", paused: nil))
    // Both orienteering pages are the same game: it continues, and nothing is asked.
    #expect(CheinGamePause.continues("orient-world", paused: "orienteering"))
    #expect(CheinGamePause.switchPrompt(opening: "orienteering", paused: "orient-world") == nil)
}

@MainActor
@Test func publishingIsMemoryOnlyAndStartsEmpty() {
    let paused = CheinPausedGame()
    #expect(paused.pageID == nil)
    paused.publish("orienteering")
    #expect(paused.pageID == "orienteering")
    paused.publish(nil)
    #expect(paused.pageID == nil)
}

@MainActor
@Test func refreshAndEndReachTheKeeper() {
    let paused = CheinPausedGame()
    var refreshed = 0
    var ended = 0
    paused.attach(refresh: { refreshed += 1 }, end: { ended += 1 })
    paused.refresh()
    paused.end()
    #expect(refreshed == 1)
    #expect(ended == 1)
}
