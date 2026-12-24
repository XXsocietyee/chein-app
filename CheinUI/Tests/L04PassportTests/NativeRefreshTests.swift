import Foundation
import Testing
@testable import L04Passport

/// Source guard, native behaviour 7: every passport page whose list or numbers come from the server keeps a pull to
/// refresh, and says 加载失败 once when that read fails.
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
    #expect(L04Copy.refreshFailed.zh == "加载失败")
}
