import XCTest
@testable import QuestifyCore

/// parity/g1-template: MP topic-story renders the public `api/topic/info-to-user` reply for any viewer.
final class ClubStoryGuestPresentationTests: XCTestCase {
    func testGuestBodyBuildsDisplayOnlyChapters() throws {
        let body = Data(#"{"code":200,"data":{"id":91,"name":"老城","chaptersList":[{"id":151,"name":"序","nodes":[{"id":141,"name":"码头","cmsMemberTemplate":{"id":142,"title":"灯谜","validationMethod":1}}]}]}}"#.utf8)
        let story = try ClubStoryPresentation(guestTopicBody: body, topicID: 91)
        XCTAssertTrue(story.isGuest)
        XCTAssertNil(story.clubID)
        let play = try XCTUnwrap(story.chapters.first?.gameplay.first)
        XCTAssertEqual(play.title, "灯谜")
        XCTAssertNil(play.memberTemplateID, "a guest has no template / answer action")
        XCTAssertThrowsError(try ClubStoryPresentation(guestTopicBody: body, topicID: 92))
        XCTAssertThrowsError(try ClubStoryPresentation(guestTopicBody: Data(#"{"code":500,"msg":"x"}"#.utf8), topicID: 91))
    }
}
