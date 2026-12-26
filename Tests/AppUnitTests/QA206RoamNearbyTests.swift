import XCTest
import CheinRoute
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

    /// allin9-01: with no event near, the band shows public themes, which open a theme and claim no distance.
    func testThemesFillTheBandWhenNothingIsNear() throws {
        let topic = try JSONDecoder().decode(TopicSummary.self, from: Data(#"{"id":31,"name":"老城寻宝","productType":2}"#.utf8))
        let activity = try JSONDecoder().decode(ActivitySummary.self, from: Data(#"{"id":32,"name":"夜行"}"#.utf8))
        let rows = L01FrameLive.themeCards([.topic(topic), .activity(activity)])
        XCTAssertEqual(rows.map(\.id), ["31"])
        XCTAssertEqual(rows.first?.isTopic, true)
        XCTAssertNil(rows.first?.distanceMeters)
    }

    /// allin-02 (12-26): the bell on 首页 counts only conversations that 通知 lists.
    func testTheBellCountsOnlyConversationsWithARow() throws {
        let known = try JSONDecoder().decode(MessagingConversation.self, from: Data(#"{"conversationId":1,"type":1,"unread":3}"#.utf8))
        let unknown = try JSONDecoder().decode(MessagingConversation.self, from: Data(#"{"conversationId":2,"type":99,"unread":5}"#.utf8))
        XCTAssertEqual(L01FrameLive.unreadTotal([known, unknown]), 3)
    }
}

/// u3 all-in 7 (feed, rebuilt from #1430): the club lane of 帖文 and the answers of a club post write.
@MainActor final class U3FeedClubLaneTests: XCTestCase {
    private func json(_ text: String) -> Data { Data(text.utf8) }

    func testClubFeedPageReadsPostsAndRepostsAndTheirPlaces() throws {
        let body = #"{"code":200,"data":{"hasMore":true,"rows":[{"id":41,"clubId":7,"isPinned":0,"authorMemberId":9,"content":"夜跑","nickname":"阿城","createTime":"2026-12-20 10:00:00","clubName":"夜行社","likeCount":2,"isLiked":1,"sportTopicId":55,"sportName":"老城寻宝","avatar":"https://img.example/a.jpg"},{"id":88,"itemType":"repost","repostId":88,"reposterMemberId":3,"reposterNick":"小北","repostTime":"2026-12-21 09:00:00","post":{"id":40,"clubId":7,"content":"旧帖","createTime":"2026-12-01 10:00:00"}}]}}"#
        let page = try XCTUnwrap(L01FrameLive.clubFeedPage(json(body), status: 200, viewer: 9))
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.entries.map(\.paging), [41, 88])
        let rows: [L01FeedRow] = page.entries.compactMap(\.row)
        XCTAssertEqual(rows.map(\.id), ["club-41", "club-r88"])
        XCTAssertEqual(rows[0].clubID, 7)
        XCTAssertEqual(rows[0].topicID, 55)
        XCTAssertTrue(rows[0].post.mine)
        XCTAssertTrue(rows[0].post.liked)
        XCTAssertEqual(rows[0].post.avatarURL, "https://img.example/a.jpg")
        // A repost entry is merged by the time it was reposted.
        XCTAssertEqual(page.entries[1].time, "2026-12-21 09:00:00")
        XCTAssertNil(L01FrameLive.clubFeedPage(json(#"{"code":500,"msg":"系统繁忙"}"#), status: 200, viewer: 9))
        XCTAssertNil(L01FrameLive.clubFeedPage(json("<html>"), status: 502, viewer: 9))
    }

    func testClubWriteAnswersKeepTheFourResults() {
        XCTAssertEqual(L01FrameLive.clubWriteAnswer(json(#"{"code":200,"data":{"liked":true}}"#), status: 200).0, .done)
        XCTAssertEqual(L01FrameLive.clubWriteAnswer(json(#"{"code":500,"msg":"这个俱乐部只对成员开放"}"#), status: 200).0,
                       .failed(message: "这个俱乐部只对成员开放"))
        XCTAssertEqual(L01FrameLive.clubWriteAnswer(json(#"{"code":401,"msg":"请先登录"}"#), status: 200).0, .signedOut)
        XCTAssertEqual(L01FrameLive.clubWriteAnswer(json("busy"), status: 503).0, .unconfirmed)
        XCTAssertEqual(L01FrameLive.clubWriteAnswer(json("<html>"), status: 200).0, .unconfirmed)
        XCTAssertEqual(L01FrameLive.clubWriteAnswer(json(#"{"data":{}}"#), status: 200).0, .unconfirmed)
    }
}

