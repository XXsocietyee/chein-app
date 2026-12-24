import Foundation
import Testing
@testable import L04Passport

/// Source guard, native behaviour 7: every passport page whose list or numbers come from the server keeps a pull to
/// refresh, and says 刷新失败，请重试 once when that read fails.
@Test func passportServerPagesKeepPullToRefresh() throws {
    let here = URL(fileURLWithPath: #filePath)
    let sources = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/L04Passport")
    let pages: [(file: String, page: String, next: String?)] = [
        ("PassportPage.swift", "struct PassportPage", nil),
        ("HistoryPage.swift", "struct HistoryPage", nil),
        ("ToolsPages.swift", "struct MonthlyPage", "struct GoalsPage"),
        ("ToolsPages.swift", "struct GoalsPage", "struct AnniversaryPage"),
        ("ToolsPages.swift", "struct AnniversaryPage", "struct ExportPage")
    ]
    for (file, page, next) in pages {
        let text = try String(contentsOf: sources.appendingPathComponent(file), encoding: .utf8)
        let start = try #require(text.range(of: page), "\(page) is not in \(file)")
        var body = text[start.lowerBound...]
        if let next, let end = body.range(of: next) { body = body[..<end.lowerBound] }
        #expect(body.contains(".refreshable"), "\(page) has no pull to refresh")
        #expect(body.contains("L04Copy.refreshFailed"), "\(page) does not say a failed pull")
    }
    #expect(L04Copy.refreshFailed.zh == "刷新失败，请重试")
    #expect(L04Copy.refreshFailed.en == "Couldn't refresh. Try again.")
}

/// Source guard, check 7: on 探索目标 and 那年今日 the pull sits on the page's own scroll view, before the layers that
/// hold the date sheet, so its wheels never start a refresh.
@Test func datePagesRefreshOnTheirOwnScrollView() throws {
    let here = URL(fileURLWithPath: #filePath)
    let file = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/L04Passport/ToolsPages.swift")
    let text = try String(contentsOf: file, encoding: .utf8)
    for (page, next) in [("struct GoalsPage", "struct AnniversaryPage"), ("struct AnniversaryPage", "struct ExportPage")] {
        let start = try #require(text.range(of: page))
        let end = try #require(text.range(of: next, range: start.upperBound..<text.endIndex))
        let body = text[start.upperBound..<end.lowerBound]
        let pull = try #require(body.range(of: ".refreshable"))
        let fill = try #require(body.range(of: ".l04Fill(CheinColor.ground)"))
        #expect(pull.lowerBound < fill.lowerBound, "\(page): the pull is not on the page's own scroll view")
    }
}
