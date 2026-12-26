import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L18Publish

// 12-26 cover: publish-topic theme settings — clear rule, look, team, the saved page's edits, 到访方式 (#1580).

private let coverStored = L18TopicStoredTheme(clearRule: .everyStop,
                                              look: L18TopicLook(style: "SURVIVAL", palette: "BLUE", weather: "STORM", times: ["DAWN", "NIGHT"]),
                                              team: L18TopicTeam(mode: 1, maximum: 3), merchantPool: true, clubLead: nil)

/// 至少完成 asks for at least one stop; 全部完成 carries no count.
@Test func cover1226ClearRuleCounts() {
    #expect(L18TopicClearRule(all: false, count: 0).count == 1)
    #expect(L18TopicClearRule(all: false, count: -4).count == 1)
    #expect(L18TopicClearRule(all: false, count: 3).count == 3)
    #expect(L18TopicClearRule(all: true, count: 5).count == 0)
    #expect(L18TopicThemeRules.countRange(totalStops: 0) == 1...1)
    #expect(L18TopicThemeRules.countRange(totalStops: 6) == 1...6)
    #expect(L18TopicThemeRules.firstCount(totalStops: 6) == 5)
    #expect(L18TopicThemeRules.firstCount(totalStops: 1) == 1)
}

/// A stored value the page cannot show hides its control even when the author set one; else the author's choice wins.
@Test func cover1226UnshownStoredValueHidesTheControl() {
    let edits = L18TopicThemeEdits(clearRule: L18TopicClearRule(all: false, count: 2), look: L18TopicLookEdits(style: "PAPER"),
                                   team: L18TopicTeam(mode: 2, maximum: 4))
    #expect(L18TopicThemeRules.clearRule(edits, stored: .unknown) == nil)
    #expect(L18TopicThemeRules.team(edits, stored: .unknown) == nil)
    #expect(L18TopicThemeRules.look(edits, stored: .unknown, chapterIDs: ["c1"]) == nil)
    #expect(L18TopicThemeRules.clearRule(edits, stored: coverStored) == L18TopicClearRule(all: false, count: 2))
    #expect(L18TopicThemeRules.clearRule(nil, stored: coverStored) == .everyStop)
    #expect(L18TopicThemeRules.team(nil, stored: coverStored) == L18TopicTeam(mode: 1, maximum: 3))
    #expect(L18TopicThemeRules.team(edits, stored: coverStored) == L18TopicTeam(mode: 2, maximum: 4))
}

/// Leaving 末世 drops its weather and times; a palette the author did not touch stays as stored.
@Test func cover1226LeavingSurvivalDropsWeatherAndTimes() {
    let look = L18TopicThemeRules.look(L18TopicThemeEdits(look: L18TopicLookEdits(style: "PAPER")), stored: coverStored, chapterIDs: ["c1", "c2"])
    #expect(look == L18TopicLook(style: "PAPER", palette: "BLUE", weather: nil, times: nil))
}

/// Stored 末世: the stored weather unless the author set one; stored times by chapter position, the author's by id,
/// a chapter beyond the stored list has none.
@Test func cover1226StoredSurvivalKeepsItsValues() {
    let edits = L18TopicThemeEdits(look: L18TopicLookEdits(times: ["c2": "NOON"]))
    let look = L18TopicThemeRules.look(edits, stored: coverStored, chapterIDs: ["c1", "c2", "c3"])
    #expect(look?.weather == "STORM")
    #expect(look?.times == ["DAWN", "NOON", ""])
    let rained = L18TopicThemeRules.look(L18TopicThemeEdits(look: L18TopicLookEdits(weather: "SAND")), stored: coverStored, chapterIDs: [])
    #expect(rained?.weather == "SAND")
    #expect(rained?.times == [])
}

/// A newly chosen 末世 starts from its own first weather, as the send does; stored times that cannot be shown stay hidden.
@Test func cover1226NewSurvivalStartsFromRain() {
    let stored = L18TopicStoredTheme(clearRule: nil, look: L18TopicLook(style: "PAPER", palette: "", weather: nil, times: nil))
    let look = L18TopicThemeRules.look(L18TopicThemeEdits(look: L18TopicLookEdits(style: "SURVIVAL")), stored: stored, chapterIDs: ["c1"])
    #expect(look?.weather == L18TopicLook.firstWeather)
    #expect(look?.weather == "RAIN")
    #expect(look?.times == nil)
    // Stored 末世 whose weather the page cannot show: no weather control, whatever the author set.
    let odd = L18TopicStoredTheme(clearRule: nil, look: L18TopicLook(style: "SURVIVAL", palette: "", weather: nil, times: nil))
    #expect(L18TopicThemeRules.look(L18TopicThemeEdits(look: L18TopicLookEdits(weather: "SAND")), stored: odd, chapterIDs: [])?.weather == nil)
}

/// The theme values travel inside the saved page; a page without any, or data that is not a page, changes nothing;
/// a stored route seeded into the form starts with no edits.
@Test func cover1226ThemeEditsTravelWithThePage() {
    var form = TopicEditorScreen.Draft()
    let edits = L18TopicThemeEdits(clearRule: L18TopicClearRule(all: false, count: 2), team: L18TopicTeam(mode: 1, maximum: 2),
                                   merchantPool: true, clubLead: false)
    form.theme = edits
    #expect(L18TopicPage.themeEdits(L18TopicForm.archive(form)) == edits)
    #expect(L18TopicPage.themeEdits(L18TopicForm.archive(TopicEditorScreen.Draft())) == L18TopicThemeEdits())
    #expect(L18TopicPage.themeEdits(nil) == L18TopicThemeEdits())
    #expect(L18TopicPage.themeEdits(Data("not a page".utf8)) == L18TopicThemeEdits())
    let draft = L18TopicDraft(name: "钟楼线", about: "", categoryIDs: [], coverURL: "", freeExplore: true, start: "", end: "",
                              recruitDeadline: "", chapters: [], tickets: [])
    #expect(L18TopicForm.seeded(draft, base: form).theme == nil)
}

/// Only a stored stop key `s<id>` with a real id is sent; the last row for a stop wins.
@Test func cover1226VisitStopIDs() {
    #expect(L18TopicVisits.serverID("s12") == 12)
    #expect(L18TopicVisits.serverID("s0") == nil)
    #expect(L18TopicVisits.serverID("s-3") == nil)
    #expect(L18TopicVisits.serverID("12") == nil)
    #expect(L18TopicVisits.serverID("stop-1") == nil)
    let rows = [L18StopVisit(stopID: 4, method: .gps, radius: 300, hasPlace: true),
                L18StopVisit(stopID: 4, method: .scan, radius: nil, hasPlace: true),
                L18StopVisit(stopID: 5, method: .online, radius: nil, hasPlace: false)]
    let map = L18TopicVisits.byStop(rows)
    #expect(map.count == 2)
    #expect(map[4]?.method == .scan)
}
