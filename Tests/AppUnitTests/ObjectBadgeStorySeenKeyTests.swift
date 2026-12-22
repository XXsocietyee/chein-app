import XCTest
@testable import Questify

/// r17 #8 (ported from the lane's ObjectBadgeWallLayoutTests case, a file this line removed).
@MainActor final class ObjectBadgeStorySeenKeyTests: XCTestCase {
    /// r17 #8: two topics may grant the same story code; each badge keeps its own "seen" key. Other medals keep theirs.
    func testStoryBadgeSeenKeyIsPerTopic() throws {
        func medal(_ json: String) throws -> ProfileBadgeSelection {
            .medal(try JSONDecoder().decode(ProfileMedal.self, from: Data(json.utf8)))
        }
        let a = try medal(#"{"badgeCode":"STORY_key","kind":"achievement","source":"story","topicId":11}"#)
        let b = try medal(#"{"badgeCode":"STORY_key","kind":"achievement","source":"story","topicId":12}"#)
        XCTAssertEqual(ObjectBadgeAlbumItem.seenKey(a), "medal.STORY_key@11")
        XCTAssertNotEqual(ObjectBadgeAlbumItem.seenKey(a), ObjectBadgeAlbumItem.seenKey(b))
        let achievement = try medal(#"{"badgeCode":"walker","kind":"achievement","topicId":11}"#)
        XCTAssertEqual(ObjectBadgeAlbumItem.seenKey(achievement), "medal.walker")
        let city = try medal(#"{"templateId":101,"kind":"city","topicId":11}"#)
        XCTAssertEqual(ObjectBadgeAlbumItem.seenKey(city), "medal.101")
    }
}
