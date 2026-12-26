import CheinRoute
import Testing
@testable import L15Account

// ui-1 all-in 11 (12-26): 隐私保护 › 我的待审媒体 › 查询状态 answers only for a row the server sent now.

private func row(_ id: String, _ status: L15SettingsMediaStatus = .reviewing) -> L15SettingsMedia {
    L15SettingsMedia(id: id, kind: .image, date: "", status: status, reason: nil)
}

@MainActor @Test func aRowOnALaterPageIsFoundThere() async {
    var asked: [String?] = []
    let fresh = await PrivacyScreen.freshMedia("1", shown: 4) { cursor in
        asked.append(cursor)
        if cursor == nil { return .loaded(L15SettingsMediaPage(items: [row("4"), row("3")], nextCursor: "3")) }
        return .loaded(L15SettingsMediaPage(items: [row("2"), row("1", .approved)], nextCursor: nil))
    }
    #expect(fresh?.status == .approved)
    #expect(asked == [nil, "3"])
}

@MainActor @Test func aFailedReadOrAMissingRowIsNoAnswer() async {
    let failed = await PrivacyScreen.freshMedia("1", shown: 2) { _ in .failed(message: "") }
    #expect(failed == nil)
    let gone = await PrivacyScreen.freshMedia("9", shown: 1) { _ in
        .loaded(L15SettingsMediaPage(items: [row("4")], nextCursor: nil))
    }
    #expect(gone == nil)
}
