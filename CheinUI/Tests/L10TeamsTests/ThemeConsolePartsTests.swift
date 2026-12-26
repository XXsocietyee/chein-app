import Testing
import CheinDesign
@testable import L10Teams

private func console(owner: Bool) -> L10ThemeConsole {
    L10ThemeConsole(topicID: 57, name: "Theme", numbers: L10ThemeNumbers(stops: nil, waitingCheckin: nil, checkedByMe: nil),
                    sessions: [], owner: owner)
}

private let everything: Set<L10ThemePart> = [.customers, .story, .settings, .edit]

/// Customers and story for every manager; pin, members only and editing for the owner only.
@Test func ownerOnlyPartsStayWithTheOwner() {
    #expect(L10ConsoleRules.parts(console(owner: true), offered: everything) == [.customers, .story, .settings, .edit])
    #expect(L10ConsoleRules.parts(console(owner: false), offered: everything) == [.customers, .story])
}

/// A part the reader cannot answer (no China host, a route not admitted) is hidden, not shown dead.
@Test func partsNotOfferedAreHidden() {
    #expect(L10ConsoleRules.parts(console(owner: true), offered: []).isEmpty)
    #expect(L10ConsoleRules.parts(console(owner: true), offered: [.story]) == [.story])
}

/// A refusal shows the server's sentence on the Chinese page and our own line in English; a bare code never.
@Test func refusalCopy() {
    let sentence: CheinCopy = L10ConsoleRules.refusal("仅主理人可修改", zh: "没能保存", en: "Couldn’t save.")
    #expect(sentence.zh == "仅主理人可修改")
    #expect(sentence.en == "Couldn’t save.")
    #expect(L10ConsoleRules.refusal("40301", zh: "没能保存", en: "Couldn’t save.").zh == "没能保存")
    #expect(L10ConsoleRules.refusal("  ", zh: "没能保存", en: "Couldn’t save.").zh == "没能保存")
    #expect(L10ConsoleRules.refusal(nil, zh: "没能保存", en: "Couldn’t save.").zh == "没能保存")
}

/// A switch shows the server's own values after a save; it goes back on a refusal or failure; an unclear outcome reads again.
@Test func switchSaveOutcomes() {
    let before: L10ThemeSettings = L10ThemeSettings(pinned: false, memberOnly: true, coopOpen: false, canManage: true)
    let confirmed: L10ThemeSettings = L10ThemeSettings(pinned: true, memberOnly: true, coopOpen: false, canManage: true)
    let saved: L10SaveOutcome = L10ConsoleRules.afterSave(.saved(confirmed), before: before)
    #expect(saved.shown == confirmed && saved.saved && saved.notice == nil && !saved.reread)
    let refused: L10SaveOutcome = L10ConsoleRules.afterSave(.refused(message: "主题已结束"), before: before)
    #expect(refused.shown == before && !refused.saved && refused.notice?.zh == "主题已结束")
    let offline: L10SaveOutcome = L10ConsoleRules.afterSave(.failed(offline: true), before: before)
    #expect(offline.shown == before && !offline.saved && offline.notice != nil)
    let unclear: L10SaveOutcome = L10ConsoleRules.afterSave(.unknown, before: before)
    #expect(unclear.shown == before && !unclear.saved && unclear.reread && unclear.notice != nil)
}

/// Turning one switch keeps the others as read.
@Test func oneSwitchChangesOneValue() {
    let read: L10ThemeSettings = L10ThemeSettings(pinned: false, memberOnly: true, coopOpen: true, canManage: true)
    let next: L10ThemeSettings = L10ThemeSwitch.pinned.applied(true, to: read)
    #expect(next.pinned && next.memberOnly && next.coopOpen)
    #expect(!L10ThemeSwitch.memberOnly.applied(false, to: read).memberOnly)
}

/// Customer counts the server left out are left out, never 0.
@Test func missingCustomerCountsAreLeftOut() {
    let list: L10ThemeCustomers = L10ThemeCustomers(sold: 4, pending: nil, verified: 0, sessions: [])
    let cells: [L10ConsoleCell] = L10ConsoleRules.customerCells(list)
    #expect(cells.map(\.id) == ["sold", "verified"])
    #expect(cells.map(\.value) == [4, 0])
    #expect(cells.first?.spoken.en == "Signed up: 4 people")
}

/// An answer opens only for a viewer the server grants answers to, on an answerable play.
@Test func answersOnlyForHosts() {
    let play: L10StoryPlay = L10StoryPlay(id: 1, title: "Ticket", stopName: nil, method: nil, answerNodeID: 9)
    let closed: L10StoryPlay = L10StoryPlay(id: 2, title: "Photo", stopName: nil, method: nil, answerNodeID: nil)
    let host: L10ThemeStory = L10ThemeStory(chapters: [], seesAnswers: true)
    let player: L10ThemeStory = L10ThemeStory(chapters: [], seesAnswers: false)
    #expect(L10ConsoleRules.answerNode(play, story: host) == 9)
    #expect(L10ConsoleRules.answerNode(play, story: player) == nil)
    #expect(L10ConsoleRules.answerNode(closed, story: host) == nil)
}

/// An answer for another account, club, theme, filter or node is a different read.
@Test func partReadsKeepTheirOwnScope() {
    let shown: L10PartKey = L10PartKey(account: "7|1", clubID: 12, topicID: 57, scope: "customers|", attempt: 0)
    #expect(shown.sameRead(L10PartKey(account: "7|1", clubID: 12, topicID: 57, scope: "customers|", attempt: 3)))
    #expect(!shown.sameRead(L10PartKey(account: "8|1", clubID: 12, topicID: 57, scope: "customers|", attempt: 0)))
    #expect(!shown.sameRead(L10PartKey(account: "7|1", clubID: 12, topicID: 58, scope: "customers|", attempt: 0)))
    #expect(!shown.sameRead(L10PartKey(account: "7|1", clubID: 12, topicID: 57, scope: "customers|pending", attempt: 0)))
    #expect(!shown.sameRead(nil))
}

/// A stop's address opens the system map; a stop without an address offers none.
@Test func stopAddressOpensTheMap() {
    let stop: L10StoryStop = L10StoryStop(id: 1, seq: 1, name: "Pier", address: "Zhongshan Road 1", hours: nil, walkMinutes: nil,
                                          latitude: 31.24, longitude: 121.49)
    let url: String = L10StoryMap.url(stop)?.absoluteString ?? ""
    #expect(url.hasPrefix("https://maps.apple.com/"))
    #expect(url.contains("ll=31.24,121.49"))
    let none: L10StoryStop = L10StoryStop(id: 2, seq: 2, name: "Pier", address: "—", hours: nil, walkMinutes: nil,
                                          latitude: nil, longitude: nil)
    #expect(L10StoryMap.url(none) == nil)
}

@MainActor @Test func aFailedPullKeepsWhatIsShown() async {
    let model = L10PartModel<L10ThemeCustomers>()
    let key = L10PartKey(account: "a", clubID: 1, topicID: 2, scope: "customers|all", attempt: 0)
    let list = L10ThemeCustomers(sold: 3, pending: 1, verified: 2, sessions: [])
    await model.run(key, account: { "a" }) { .loaded(list) }
    await model.run(key, account: { "a" }) { .failed(offline: true) }
    #expect(model.load == .loaded(list))
    #expect(model.refreshFailed)
    await model.run(key, account: { "a" }) { .loaded(list) }
    #expect(!model.refreshFailed)
    // Another filter starts empty, so its failure is the page's own.
    let other = L10PartKey(account: "a", clubID: 1, topicID: 2, scope: "customers|pending", attempt: 0)
    await model.run(other, account: { "a" }) { .failed(offline: false) }
    #expect(model.load == .failed(offline: false))
    #expect(!model.refreshFailed)
}
