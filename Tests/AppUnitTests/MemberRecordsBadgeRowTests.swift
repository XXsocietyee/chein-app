import Foundation
import XCTest
@testable import Questify

/// mp-mine-b r3 (P44, 20:40 sweep): the 我的 徽章 row is earned badges, then the next locked one with its condition.
@MainActor final class MemberRecordsBadgeRowTests: XCTestCase {
    private func wall(_ identities: String, medals: String? = "[]") throws -> ProfileBadgeWall {
        let decoder = JSONDecoder()
        let rows = try decoder.decode([ProfileIdentityBadge].self, from: Data(identities.utf8))
        let medalRows = try medals.map { try decoder.decode([ProfileMedal].self, from: Data($0.utf8)) }
        return ProfileBadgeWall(identities: rows, medals: medalRows)
    }

    func testEarnedFirstThenNextLockedWithHint() throws {
        let value = try wall(#"[{"badgeCode":"A","badgeName":"Locked One","unlockHint":" Visit five markets ","unlocked":false},{"badgeCode":"B","badgeName":"Lit","unlocked":true},{"badgeCode":"C","badgeName":"Locked Two","unlockHint":"x","unlocked":false}]"#,
                             medals: #"[{"templateId":1,"medalName":"Harbour medal"}]"#)
        let row = MemberRecordsBadge.row(from: value)
        XCTAssertEqual(row.map(\.name), ["Lit", "Harbour medal", "Locked One"])
        XCTAssertEqual(row.map(\.locked), [false, false, true])
        XCTAssertEqual(row.last?.hint, "Visit five markets")
    }

    func testEarnedBadgesAreCappedAndBlankHintIsNil() throws {
        let lit = (0..<10).map { #"{"badgeCode":"L\#($0)","badgeName":"Lit \#($0)","unlocked":true}"# }.joined(separator: ",")
        let value = try wall("[\(lit),{\"badgeCode\":\"Z\",\"badgeName\":\"Next\",\"unlockHint\":\"  \",\"unlocked\":false}]", medals: nil)
        let row = MemberRecordsBadge.row(from: value, limit: 8)
        XCTAssertEqual(row.count, 9)
        XCTAssertEqual(row.last?.name, "Next")
        XCTAssertNil(row.last?.hint)
    }

    func testEmptyWallIsAKnownEmptyRow() throws {
        XCTAssertEqual(MemberRecordsBadge.row(from: try wall("[]")), [])
    }
}
