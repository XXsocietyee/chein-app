import Testing
import SwiftUI
import CheinDesign
@testable import L10Teams

private func settings(canManage: Bool, epoch: String?) -> L10ThemeSettings {
    L10ThemeSettings(pinned: false, memberOnly: false, coopOpen: false, canManage: canManage, endEpoch: epoch)
}

/// 结束主题 is offered only to someone the topic-setting read lets manage the theme, with its epoch.
@Test func endRowOnlyForManagers() {
    let target: L10ThemeEndTarget? = L10ThemeEndRules.target(clubID: 9, topicID: 57, name: " Night Walk ",
                                                            settings: settings(canManage: true, epoch: "3"), offered: true)
    #expect(target == L10ThemeEndTarget(clubID: 9, topicID: 57, name: "Night Walk", epoch: "3"))
    #expect(L10ThemeEndRules.target(clubID: 9, topicID: 57, name: "T", settings: settings(canManage: false, epoch: "3"),
                                    offered: true) == nil)
    #expect(L10ThemeEndRules.target(clubID: 9, topicID: 57, name: "T", settings: nil, offered: true) == nil)
}

/// No page in this build, no club or no theme: no row.
@Test func endRowHiddenWithoutPageOrIDs() {
    let managing: L10ThemeSettings = settings(canManage: true, epoch: "0")
    #expect(L10ThemeEndRules.target(clubID: 9, topicID: 57, name: "T", settings: managing, offered: false) == nil)
    #expect(L10ThemeEndRules.target(clubID: 0, topicID: 57, name: "T", settings: managing, offered: true) == nil)
    #expect(L10ThemeEndRules.target(clubID: 9, topicID: 0, name: "T", settings: managing, offered: true) == nil)
}

/// The epoch is passed on only as the server's whole number; anything else keeps the row away.
@Test func epochMustBeAWholeNumber() {
    #expect(L10ThemeEndRules.epoch("0") == "0")
    #expect(L10ThemeEndRules.epoch("120") == "120")
    #expect(L10ThemeEndRules.epoch("999999999999999999") == "999999999999999999")
    #expect(L10ThemeEndRules.epoch("1234567890123456789") == nil)
    #expect(L10ThemeEndRules.epoch("012") == nil)
    #expect(L10ThemeEndRules.epoch("-1") == nil)
    #expect(L10ThemeEndRules.epoch("1.5") == nil)
    #expect(L10ThemeEndRules.epoch("") == nil)
    #expect(L10ThemeEndRules.epoch(nil) == nil)
    #expect(L10ThemeEndRules.epoch("١٢") == nil)
}

/// Changing a switch keeps the epoch the read gave, so the row stays usable after a save.
@Test func switchChangeKeepsEpoch() {
    let before: L10ThemeSettings = settings(canManage: true, epoch: "7")
    #expect(L10ThemeSwitch.pinned.applied(true, to: before).endEpoch == "7")
    #expect(L10ThemeSettings(pinned: true, memberOnly: false, coopOpen: false, canManage: true).endEpoch == nil)
}

/// Each theme and epoch is its own sheet.
@Test func targetIdentity() {
    let first: L10ThemeEndTarget = L10ThemeEndTarget(clubID: 9, topicID: 57, name: "T", epoch: "3")
    let next: L10ThemeEndTarget = L10ThemeEndTarget(clubID: 9, topicID: 57, name: "T", epoch: "4")
    #expect(first.id != next.id)
}

@Test func endRowTitle() {
    #expect(L10ThemeEndRules.title.zh == "结束主题")
    #expect(L10ThemeEndRules.title.en == "End theme")
}

@MainActor private final class PlainReader: L10ThemeConsoleData {
    var themeConsoleAvailable: Bool { true }
    var themeConsoleAccount: String? { "1|1" }
    func themeConsole(clubID: Int, topicID: Int) async -> L10ThemeConsoleResult { .refused }
    func themeSignupTrend(clubID: Int, topicID: Int) async -> L10ThemeTrendResult { .unavailable }
}

/// A reader that has no end-theme page offers none.
@MainActor @Test func readerWithoutPageOffersNothing() {
    let reader: PlainReader = PlainReader()
    #expect(!reader.themeEndOffered)
    #expect(reader.themeEndPage(L10ThemeEndTarget(clubID: 9, topicID: 57, name: "T", epoch: "3")) == nil)
}
