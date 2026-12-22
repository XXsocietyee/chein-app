import XCTest
@testable import QuestifyCore

final class O8DirectMessageAudienceTests: XCTestCase {
    func testDefaultIsClubMembersLikeThePrototype() {
        XCTAssertEqual(DirectMessageAudience.default, .clubMembers)
        XCTAssertEqual(DirectMessageAudience.allCases.map(\.rawValue), [0, 1, 2, 3])
    }

    func testWhoMayStartANewConversation() {
        let stranger = DirectMessageAudience.Relation()
        let followed = DirectMessageAudience.Relation(recipientFollowsSender: true)
        let clubmate = DirectMessageAudience.Relation(sharesClub: true)
        XCTAssertTrue(DirectMessageAudience.everyone.permitsNewConversation(stranger))
        XCTAssertFalse(DirectMessageAudience.following.permitsNewConversation(stranger))
        XCTAssertFalse(DirectMessageAudience.following.permitsNewConversation(clubmate))
        XCTAssertTrue(DirectMessageAudience.following.permitsNewConversation(followed))
        XCTAssertFalse(DirectMessageAudience.clubMembers.permitsNewConversation(stranger))
        XCTAssertTrue(DirectMessageAudience.clubMembers.permitsNewConversation(clubmate))
        XCTAssertTrue(DirectMessageAudience.clubMembers.permitsNewConversation(followed))
        XCTAssertFalse(DirectMessageAudience.nobody.permitsNewConversation(followed))
    }

    func testBlockAlwaysWins() {
        let blocked = DirectMessageAudience.Relation(recipientFollowsSender: true, sharesClub: true, blocked: true)
        for audience in DirectMessageAudience.allCases {
            XCTAssertFalse(audience.permitsNewConversation(blocked))
        }
    }

    func testExistingConversationStillUsesTheSendGate() {
        let gate = DirectMessageSendGate()
        XCTAssertEqual(gate.decide(.init(hasExistingSession: true)), .allowed)
        XCTAssertEqual(gate.decide(.init(hasExistingSession: false)), .refused(.noSession))
        XCTAssertEqual(gate.decide(.init(hasExistingSession: true, blocked: true)), .refused(.blocked))
    }
}
