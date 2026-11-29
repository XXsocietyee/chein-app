import XCTest
@testable import Questify

/// mp-club r3 pass 68: MP club detail `composeLeaderboard` (P-18) pads every loaded member onto the board at 0.
@MainActor final class ClubInlineLeaderboardZeroFillTests: XCTestCase {
    private func scored(_ id: Int, _ name: String) -> ClubGovernanceValue {
        .object(["memberId": .integer(id), "nickname": .string(name), "score": .decimal(7),
                 "clearCount": .integer(1), "mileage": .decimal(2), "durationMin": .integer(30)])
    }
    private typealias Fill = ClubInlineLeaderboardModel.FillMember

    func testMembersWithoutScoreFollowTheBoardAtZero() {
        let fill = [Fill(memberID: 704, nickname: "A", avatar: nil), Fill(memberID: 705, nickname: "B", avatar: nil)]
        let rows = ClubInlineLeaderboardModel.fold([scored(704, "A")], myMemberID: 705, fill: fill)
        XCTAssertEqual(rows.map(\.memberID), [704, 705])
        XCTAssertEqual(rows.map(\.rank), [1, 2])
        XCTAssertFalse(rows[0].zeroFill)
        XCTAssertTrue(rows[1].zeroFill)
        XCTAssertTrue(rows[1].isMe)
        XCTAssertEqual(rows[1].score, 0)
    }

    func testEmptyBoardWithMembersListsEveryMember() {
        let fill = (1...3).map { Fill(memberID: $0, nickname: "M\($0)", avatar: nil) }
        let rows = ClubInlineLeaderboardModel.fold([], myMemberID: nil, fill: fill)
        XCTAssertEqual(rows.count, 3)
        XCTAssertTrue(rows.allSatisfy(\.zeroFill))
    }

    func testPaddedBoardStillFoldsAfterSixRows() {
        let fill = (1...10).map { Fill(memberID: $0, nickname: "M\($0)", avatar: nil) }
        let rows = ClubInlineLeaderboardModel.fold([scored(1, "M1")], myMemberID: nil, fill: fill)
        XCTAssertEqual(rows.compactMap(\.hiddenCount), [4])
        XCTAssertEqual(rows.filter { $0.hiddenCount == nil }.map(\.rank), [1, 2, 3, 8, 9, 10])
    }
}
