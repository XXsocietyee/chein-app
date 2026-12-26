import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L17Topics

// 12-26 cover: 开局前准备 of a live theme (#1593) and the review record, appeal and save words of 我的项目 (#1579).

@MainActor private final class CoverPrep: L17TopicPrepData {
    var read: L17PrepRead = .hidden
    var answer: L17PrepAnswer = .go
    private(set) var checks: [Int] = []
    func l17Prep(topicID: Int) async -> L17PrepRead { read }
    func l17PrepCheck(topicID: Int) async -> L17PrepAnswer {
        checks.append(topicID)
        return answer
    }
}

/// A closed theme with hours says them with 当前未开放; without hours it says only that; English has its own order.
@Test func cover1226ClosedHoursLines() {
    let night = L17LivePrep(items: ["带手电"], window: .night, closed: true)
    #expect(L17PrepRules.hoursLine(night) == CheinCopy(zh: "夜间 20:00–06:00 · 当前未开放", en: "Night 20:00–06:00 · not open now"))
    #expect(L17PrepRules.rowLine(night, ticked: [0]) == CheinCopy(zh: "夜间 20:00–06:00 开放", en: "Open: Night 20:00–06:00"))
    let shut = L17LivePrep(items: [], window: nil, closed: true)
    #expect(L17PrepRules.rowLine(shut, ticked: []) == CheinCopy(zh: "当前未开放", en: "Not open now"))
    #expect(L17PrepRules.hoursLine(L17LivePrep(items: [], window: .day, closed: false))?.en == "Daytime 06:00–20:00")
    // Ticks of indices that are not items do not count.
    let two = L17LivePrep(items: ["a", "b"], window: nil, closed: false)
    #expect(!L17PrepRules.ready(two, ticked: [1, 5]))
    #expect(L17PrepRules.rowLine(two, ticked: [1, 5]).en == "1 still unchecked")
}

/// New items from the author on the same theme clear the ticks.
@MainActor @Test func cover1226ChangedItemsClearTheTicks() async {
    let store = L17PrepLive()
    let provider = CoverPrep()
    provider.read = .loaded(L17LivePrep(items: ["a", "b"], window: nil, closed: false))
    await store.load(topicID: 7, account: "x", provider: provider, current: { "x" })
    store.toggle(0)
    store.toggle(1)
    provider.read = .loaded(L17LivePrep(items: ["a", "c"], window: nil, closed: false))
    await store.load(topicID: 7, account: "x", provider: provider, current: { "x" })
    #expect(store.ticked.isEmpty)
    #expect(store.prep?.items == ["a", "c"])
    store.toggle(1)
    store.toggle(1)
    #expect(store.ticked.isEmpty)
}

/// The author removed everything: the row goes; no provider: no row and nothing asked.
@MainActor @Test func cover1226HiddenAnswerRemovesTheRow() async {
    let store = L17PrepLive()
    let provider = CoverPrep()
    provider.read = .loaded(L17LivePrep(items: ["a"], window: nil, closed: false))
    await store.load(topicID: 7, account: "x", provider: provider, current: { "x" })
    provider.read = .hidden
    await store.load(topicID: 7, account: "x", provider: provider, current: { "x" })
    #expect(store.phase == .hidden)
    #expect(store.prep == nil)
    let bare = L17PrepLive()
    await bare.load(topicID: 7, account: "x", provider: nil, current: { "x" })
    #expect(bare.phase == .hidden)
}

/// The start check is asked only for the theme on screen; leaving clears everything.
@MainActor @Test func cover1226CheckOnlyForTheThemeOnScreen() async {
    let store = L17PrepLive()
    let provider = CoverPrep()
    provider.read = .loaded(L17LivePrep(items: ["a"], window: nil, closed: false))
    provider.answer = .refused
    await store.load(topicID: 7, account: "x", provider: provider, current: { "x" })
    #expect(await store.check(topicID: 8, provider: provider) == .retry(message: nil))
    #expect(provider.checks.isEmpty)
    #expect(!store.refused)
    #expect(await store.check(topicID: 7, provider: provider) == .refused)
    #expect(provider.checks == [7])
    store.toggle(0)
    store.clear()
    #expect(store.topicID == nil && store.ticked.isEmpty && !store.refused && store.phase == .hidden)
    #expect(await store.check(topicID: 7, provider: provider) == .retry(message: nil))
    #expect(provider.checks == [7])
}

/// Each step and round of the record has its own words; a report round says so.
@MainActor @Test func cover1226RecordRowWords() {
    let report = L17LiveAuditRow(id: "2-1", action: "REVERT", round: "REPORT", detail: "")
    #expect(L17ProjReviewWords.title(report) == CheinCopy(zh: "举报复核 · 撤回审核", en: "Report review · Review withdrawn"))
    #expect(L17ProjReviewWords.title(L17LiveAuditRow(id: "0-2", action: "CANCEL", round: "SUBMIT", detail: "")).en == "Review canceled")
    #expect(L17ProjReviewWords.title(L17LiveAuditRow(id: "0-3", action: "SUBMIT", round: "SUBMIT", detail: "")).zh == "提交审核")
    #expect(L17ProjReviewWords.tone(L17LiveAuditRow(id: "0-4", action: nil, round: "SUBMIT", detail: "")) == CheinColor.destructive)
    #expect(L17ProjReviewWords.tone(report) == CheinColor.textPrimary)
    #expect(L17ProjReviewWords.appealState("WITHDRAWN") == CheinCopy(zh: "已撤回", en: "Withdrawn"))
    #expect(L17ProjReviewWords.appealState("ACCEPTED")?.en == "Accepted")
    #expect(L17ProjReviewWords.appealState("rejected") == nil)
}

private func coverAudit(pending: Bool = false, note: L17LiveAppealNote?) -> L17LiveAudit {
    L17LiveAudit(rows: [], appealState: nil, canAppeal: false, canAddImages: false, imageSlots: 0, attachments: 0,
                 pending: pending, uploading: false, note: note)
}

/// The line under the record for every step; only failures are drawn as errors.
@MainActor @Test func cover1226AppealNotes() {
    #expect(L17ProjReviewWords.note(coverAudit(note: .confirmed)) == CheinCopy(zh: "申诉已提交", en: "Appeal submitted"))
    #expect(L17ProjReviewWords.note(coverAudit(pending: true, note: .confirmed))?.zh == "申诉结果待确认")
    #expect(L17ProjReviewWords.note(coverAudit(note: .storageFailed))?.zh == "申诉没能保存在本机")
    #expect(L17ProjReviewWords.note(coverAudit(note: .imageFailed(message: nil))) == CheinCopy(zh: "图片没能添加", en: "Couldn't add the picture"))
    #expect(L17ProjReviewWords.note(coverAudit(note: .imageFailed(message: "图片过大")))?.zh == "图片过大")
    #expect(L17ProjReviewWords.isError(.imageFailed(message: nil)) && L17ProjReviewWords.isError(.storageFailed))
    #expect(!L17ProjReviewWords.isError(.unconfirmed) && !L17ProjReviewWords.isError(nil))
}

/// A save refusal in English is shown on the English page only; an error text never; not available has its own line.
@MainActor @Test func cover1226SaveWordsByLanguage() {
    let done: CheinCopy = L17Copy("已提交广场", "Submitted to the plaza")
    let english: CheinCopy = L17ProjSaveWords.copy(.refused(message: "Template limit reached"), done: done)
    #expect(english == CheinCopy(zh: "操作失败，请重试", en: "Template limit reached"))
    #expect(L17ProjSaveWords.copy(.refused(message: "Internal error happened"), done: done).en == "Couldn't finish. Please try again")
    #expect(L17ProjSaveWords.copy(.refused(message: "TEMPLATE_LIMIT"), done: done).en == "Couldn't finish. Please try again")
    #expect(L17ProjSaveWords.copy(.unavailable, done: done).zh == "这个操作暂不支持，请稍后再试")
    #expect(L17ProjSaveWords.copy(.unconfirmed, done: done) != done)
}
