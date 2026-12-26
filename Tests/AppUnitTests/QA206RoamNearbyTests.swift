import XCTest
import L01Frame
@testable import Questify

/// QA-206: 漫游 附近活动 shows the same nearby activities as 首页 (the home feed's nearby rail).
@MainActor final class QA206RoamNearbyTests: XCTestCase {
    func testRoamNearbyUsesTheHomeNearbyActivities() throws {
        let a = try JSONDecoder().decode(ActivitySummary.self, from: Data(#"{"id":11,"name":"近处一","addressName":"静安","distance":320}"#.utf8))
        let b = try JSONDecoder().decode(ActivitySummary.self, from: Data(#"{"id":12,"name":"近处二"}"#.utf8))
        let rows = L01FrameLive.roamActivities([.activity(a), .activity(b), .activity(a)])
        XCTAssertEqual(rows.map(\.id), ["11", "12"])
        XCTAssertEqual(rows.first?.place, "静安")
        XCTAssertEqual(rows.first?.distanceMeters, 320)
    }

    /// nearby-1226: around a known area the tab shows that area's open activities; themes and what is over stay out.
    func testActivitiesAroundTheAreaLeaveOutThemesAndWhatIsOver() throws {
        let json = #"""
        {"code":200,"data":{"radius":3000,"items":[
          {"kind":"activity","id":21,"name":"夜行","addressName":"外滩","distance":1100,"productType":1,"startDate":"2099-10-01 19:00:00","endDate":"2099-10-01 22:00:00"},
          {"kind":"topic","id":22,"name":"主题","distance":90},
          {"kind":"activity","id":23,"name":"已结束","startDate":"2020-01-01 10:00:00","endDate":"2020-01-01 12:00:00"},
          {"kind":"activity","id":24,"name":"没有距离"}]}}
        """#
        let rows = L01FrameLive.nearAreaActivities(try RoamEntryNearbyRoute.decode(Data(json.utf8), status: 200))
        XCTAssertEqual(rows.map(\.id), ["21", "24"])
        XCTAssertEqual(rows.first?.place, "外滩")
        XCTAssertEqual(rows.first?.distanceMeters, 1100)
        XCTAssertNil(rows.last?.distanceMeters)
    }

    /// allin-02 (12-26): the bell on 首页 counts only conversations that 通知 lists.
    func testTheBellCountsOnlyConversationsWithARow() throws {
        let known = try JSONDecoder().decode(MessagingConversation.self, from: Data(#"{"conversationId":1,"type":1,"unread":3}"#.utf8))
        let unknown = try JSONDecoder().decode(MessagingConversation.self, from: Data(#"{"conversationId":2,"type":99,"unread":5}"#.utf8))
        XCTAssertEqual(L01FrameLive.unreadTotal([known, unknown]), 3)
    }
}
