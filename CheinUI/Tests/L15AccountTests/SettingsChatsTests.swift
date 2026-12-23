import CheinDesign
import Testing
@testable import L15Account

// 设置 › AI 对话记录: who has the row, and what the live sheet may say.

@MainActor private final class ChatsFake: L15SettingsChatSource {
    var read: L15SettingsChatRead
    var clear: L15SettingsChatClear = .cleared
    var copies = false
    var reads = 0

    init(_ read: L15SettingsChatRead) { self.read = read }

    func chatRecords() async -> L15SettingsChatRead { reads += 1; return read }
    func chatCopy() -> Bool { copies }
    func chatClear() async -> L15SettingsChatClear { clear }
}

private let chatRecord = L15SettingsChatRecord(id: "7", ask: "几点关门？", reply: "十点", time: "2026-12-01 20:00:00")

@MainActor @Test func chatRowIsForSignedInAccountsOnly() {
    #expect(L15SettingsChatModel.showsRow(phase: "normal", signedIn: true))
    #expect(L15SettingsChatModel.showsRow(phase: "club", signedIn: true))
    #expect(L15SettingsChatModel.showsRow(phase: "offline", signedIn: true))
    // Before the first read answers, the phase is still "normal"; a guest has no row then either.
    #expect(!L15SettingsChatModel.showsRow(phase: "normal", signedIn: false))
    #expect(!L15SettingsChatModel.showsRow(phase: "signed-out", signedIn: false))
}

@MainActor @Test func liveChatsNeverShowTheSampleRows() async {
    let fake = ChatsFake(.loaded([], retentionDays: 90))
    let model = L15SettingsChatModel(source: fake, samplesAllowed: true)
    #expect(model.phase == .loading)
    await model.load()
    #expect(model.phase == .empty)
    fake.read = .failed
    await model.load()
    #expect(model.phase == .failed)
    fake.read = .loaded([chatRecord], retentionDays: 30)
    await model.load()
    #expect(model.phase == .list([chatRecord]))
    #expect(model.retentionDays == 30)
    #expect(L15SettingsChatModel(source: nil, samplesAllowed: false).phase == .empty)
    #expect(L15SettingsChatModel(source: nil, samplesAllowed: true).phase == .sample)
}

@MainActor @Test func aFailedDeleteIsNotShownAsDone() async {
    let fake = ChatsFake(.loaded([chatRecord], retentionDays: nil))
    fake.clear = .failed(zh: "未确认", en: "Not confirmed")
    let model = L15SettingsChatModel(source: fake, samplesAllowed: false)
    await model.load()
    let problem: CheinCopy? = await model.clear()
    #expect(problem == CheinCopy(zh: "未确认", en: "Not confirmed"))
    // Read again, so the sheet shows what is left.
    #expect(fake.reads == 2)
    #expect(model.phase == .list([chatRecord]))
    fake.clear = .cleared
    let done: CheinCopy? = await model.clear()
    #expect(done == nil)
    #expect(model.phase == .empty)
}

@MainActor @Test func copyReportsOnlyWhatWasCopied() {
    let fake = ChatsFake(.failed)
    let model = L15SettingsChatModel(source: fake, samplesAllowed: false)
    #expect(!model.copy())
    fake.copies = true
    #expect(model.copy())
}
