import XCTest
@testable import QuestifyCore

/// Backend wave2 898094d2 (ApiMedalController): topic-finish medals carry a string medalId and no templateId / badgeCode.
final class ProfileMedalTopicFinishTests: XCTestCase {
    func testTopicFinishMedalKeepsItsMedalIDAndToleratesNumericTime() throws {
        let raw = #"[{"medalId":"topic:12","topicId":12,"medalName":"预制人生","medalImg":"/m.png","style":"enamel","getTime":1764000000000,"kind":"topic_finish","condition":""}]"#
        let rows = try JSONDecoder().decode([ProfileMedal].self, from: Data(raw.utf8))
        XCTAssertEqual(rows.first?.medalID, "topic:12")
        XCTAssertNil(rows.first?.getTime)
        XCTAssertNil(rows.first?.templateID)
        XCTAssertFalse(rows.first?.isAchievement ?? true)
    }
}
