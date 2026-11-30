import XCTest
#if canImport(QuestifyApp)
@testable import QuestifyApp
#if canImport(QuestifyCore)
import QuestifyCore
#elseif canImport(Core)
import Core
#endif
#else
@testable import Questify
#endif

/// MP `clearStorageForLogout`: pinned-notice read marks are per account and do not survive logout.
@MainActor final class ClubPinnedNoticeReadsLogoutTests: XCTestCase {
    func testClearAllRemovesOnlyNoticeReadMarks() throws {
        let suite = "club-notice-reads-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(["11", "12"], forKey: "cy_club_notice_read_7")
        defaults.set(["13"], forKey: "cy_club_notice_read_8")
        defaults.set(true, forKey: "unrelated.device.flag")
        ClubPinnedNoticeReads.clearAll(in: defaults)
        XCTAssertNil(defaults.stringArray(forKey: "cy_club_notice_read_7"))
        XCTAssertNil(defaults.stringArray(forKey: "cy_club_notice_read_8"))
        XCTAssertTrue(defaults.bool(forKey: "unrelated.device.flag"))
    }
}
