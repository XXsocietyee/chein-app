import CheinDesign
import Foundation
import Testing
@testable import L10Teams

// 12-26 cover: the club theme console's customers, story and switches (#1577), rules not yet tested.

@MainActor private final class SwitchReader: L10ThemeConsoleData {
    var reads: [L10ThemeLoad<L10ThemeSettings>]
    var save: L10ThemeSave
    var account: String? = "7|1"
    private(set) var sent: [L10ThemeSettings] = []

    init(reads: [L10ThemeLoad<L10ThemeSettings>], save: L10ThemeSave) {
        self.reads = reads
        self.save = save
    }

    var themeConsoleAvailable: Bool { true }
    var themeConsoleAccount: String? { account }
    var themeConsoleParts: Set<L10ThemePart> { [.settings] }
    func themeConsole(clubID: Int, topicID: Int) async -> L10ThemeConsoleResult { .refused }
    func themeSignupTrend(clubID: Int, topicID: Int) async -> L10ThemeTrendResult { .unavailable }
    func themeSettings(clubID: Int, topicID: Int) async -> L10ThemeLoad<L10ThemeSettings> { reads.removeFirst() }
    func saveThemeSettings(clubID: Int, topicID: Int, settings: L10ThemeSettings) async -> L10ThemeSave {
        sent.append(settings)
        return save
    }
}

private let switchKey = L10PartKey(account: "7|1", clubID: 12, topicID: 57, scope: "settings|", attempt: 0)

/// Nothing sent says nothing and reads nothing; a failure that is not offline has its own line.
@Test func cover1226SaveNotSentAndFailedLines() {
    let before = L10ThemeSettings(pinned: true, memberOnly: false, coopOpen: true, canManage: true)
    let none: L10SaveOutcome = L10ConsoleRules.afterSave(.notSent, before: before)
    #expect(none.shown == before && none.notice == nil && !none.saved && !none.reread)
    let failed: L10SaveOutcome = L10ConsoleRules.afterSave(.failed(offline: false), before: before)
    #expect(failed.notice == CheinCopy(zh: "没能保存，请重试", en: "Couldn’t save. Try again."))
    #expect(L10ConsoleRules.afterSave(.failed(offline: true), before: before).notice?.en == "No connection. Not saved.")
    // A refusal without a sentence uses our own line on both pages.
    #expect(L10ConsoleRules.afterSave(.refused(message: nil), before: before).notice?.zh == "没能保存，请重试")
}

/// A count below zero is left out like a missing one; a single person is said in the singular.
@Test func cover1226CustomerCellsDropNegativeCounts() {
    let cells: [L10ConsoleCell] = L10ConsoleRules.customerCells(L10ThemeCustomers(sold: -1, pending: 1, verified: -5, sessions: []))
    #expect(cells.map(\.id) == ["pending"])
    #expect(cells.first?.spoken == CheinCopy(zh: "待核销 1", en: "1 person to check in"))
    #expect(L10ConsoleRules.customerCells(L10ThemeCustomers(sold: 2, pending: nil, verified: nil, sessions: [])).first?.spoken.en
            == "Signed up: 2 people")
    #expect(L10ConsoleRules.customerCells(L10ThemeCustomers(sold: nil, pending: nil, verified: nil, sessions: [])).isEmpty)
}

/// A long refusal is not shown; node 0 opens no answer; a chapter without a name is numbered from one;
/// the 全部 filter sends no status.
@Test func cover1226RefusalNodeChapterFilter() {
    #expect(L10ConsoleRules.refusal(String(repeating: "长", count: 81), zh: "没能保存", en: "x").zh == "没能保存")
    #expect(L10ConsoleRules.refusal(String(repeating: "长", count: 80), zh: "没能保存", en: "x").zh == String(repeating: "长", count: 80))
    let host = L10ThemeStory(chapters: [], seesAnswers: true)
    #expect(L10ConsoleRules.answerNode(L10StoryPlay(id: 1, title: nil, stopName: nil, method: nil, answerNodeID: 0), story: host) == nil)
    let unnamed = L10StoryChapter(id: 9, name: nil, detail: nil, stops: [], plays: [])
    #expect(L10StoryMap.chapterTitle(unnamed, index: 0) == CheinCopy(zh: "第 1 章", en: "Chapter 1"))
    #expect(L10StoryMap.chapterTitle(L10StoryChapter(id: 9, name: "序章", detail: nil, stops: [], plays: []), index: 4).en == "序章")
    #expect(L10ThemeCustomerFilter.all.rawValue.isEmpty)
    #expect(L10ThemeCustomerFilter.allCases.first == .all)
}

/// An answer that comes back after the account changed is dropped, not shown.
@MainActor @Test func cover1226PartAnswerForAnotherAccountIsDropped() async {
    let model = L10PartModel<L10ThemeCustomers>()
    let key = L10PartKey(account: "a", clubID: 1, topicID: 2, scope: "customers|", attempt: 0)
    let list = L10ThemeCustomers(sold: 3, pending: nil, verified: nil, sessions: [])
    await model.run(key, account: { "b" }) { .loaded(list) }
    #expect(model.load == nil)
    await model.run(key, account: { nil }) { .loaded(list) }
    #expect(model.load == nil)
    await model.run(key, account: { "a" }) { .loaded(list) }
    #expect(model.load == .loaded(list))
}

/// Switches the viewer may not change send nothing; the same value again sends nothing.
@MainActor @Test func cover1226ReadOnlySwitchesSendNothing() async {
    let locked = L10ThemeSettings(pinned: false, memberOnly: false, coopOpen: false, canManage: false)
    let reader = SwitchReader(reads: [.loaded(locked)], save: .saved(locked))
    let model = L10SettingsModel()
    await model.read(switchKey, data: reader)
    await model.set(.pinned, to: true, data: reader)
    #expect(reader.sent.isEmpty)
    #expect(model.shown == locked)
    let open = L10ThemeSettings(pinned: false, memberOnly: false, coopOpen: false, canManage: true)
    let other = SwitchReader(reads: [.loaded(open)], save: .saved(open))
    let second = L10SettingsModel()
    await second.read(switchKey, data: other)
    await second.set(.pinned, to: false, data: other)
    #expect(other.sent.isEmpty)
}

/// A save sends every switch, the changed one new and the rest as read; the shown values are the server's.
@MainActor @Test func cover1226SaveSendsEverySwitch() async {
    let read = L10ThemeSettings(pinned: false, memberOnly: true, coopOpen: true, canManage: true)
    let confirmed = L10ThemeSettings(pinned: true, memberOnly: false, coopOpen: true, canManage: true)
    let reader = SwitchReader(reads: [.loaded(read)], save: .saved(confirmed))
    let model = L10SettingsModel()
    await model.read(switchKey, data: reader)
    await model.set(.pinned, to: true, data: reader)
    #expect(reader.sent == [L10ThemeSettings(pinned: true, memberOnly: true, coopOpen: true, canManage: true)])
    #expect(model.shown == confirmed)
    #expect(model.load == .loaded(confirmed))
    #expect(model.savedTick == 1 && !model.saving)
}

/// A refused save puts the switch back and says the server's sentence.
@MainActor @Test func cover1226RefusedSavePutsTheSwitchBack() async {
    let read = L10ThemeSettings(pinned: false, memberOnly: true, coopOpen: false, canManage: true)
    let reader = SwitchReader(reads: [.loaded(read)], save: .refused(message: "主题已结束"))
    let model = L10SettingsModel()
    await model.read(switchKey, data: reader)
    await model.set(.memberOnly, to: false, data: reader)
    #expect(model.shown == read)
    #expect(model.notice == CheinCopy(zh: "主题已结束", en: "Couldn’t save. Try again."))
    #expect(model.savedTick == 0)
}

/// After an unclear save the switches are read again, and a failed read is shown, not hidden by the old switches.
@MainActor @Test func cover1226UnclearSaveRereadsWithoutKeeping() async {
    let read = L10ThemeSettings(pinned: false, memberOnly: false, coopOpen: false, canManage: true)
    let reader = SwitchReader(reads: [.loaded(read), .failed(offline: true)], save: .unknown)
    let model = L10SettingsModel()
    await model.read(switchKey, data: reader)
    await model.set(.pinned, to: true, data: reader)
    #expect(reader.reads.isEmpty)
    #expect(model.load == .failed(offline: true))
    #expect(!model.refreshFailed)
    #expect(model.notice?.zh == "不确定是否已保存，正在重新读取")
}
