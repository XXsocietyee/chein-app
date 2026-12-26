import CheinRoute
import Testing
@testable import L01Frame

/// allin-02 (12-26): 俱乐部 says 暂无活动 only for clubs whose events the server answered for (a guest's directory has none).
@MainActor @Suite struct ClubEventsLineTests {
    @Test func unknownEventsAreNotNoEvents() {
        #expect(ClubsPage.eventsLine(groups: -1) == nil)
        #expect(ClubsPage.eventsLine(groups: 0)?.zh == "暂无活动")
        #expect(ClubsPage.eventsLine(groups: 2)?.zh == "2 个近期活动")
        #expect(ClubsPage.memberLine(groups: -1).zh == "会员")
        #expect(ClubsPage.memberLine(groups: 0).zh == "会员 · 暂无活动")
        #expect(ClubsPage.memberLine(groups: 1).en == "Member · 1 upcoming")
    }

    @Test func aFailedPageIsSeenAsFailed() {
        #expect(L01PullKeep.isFailed(CheinLoad<Int>.failed(message: "")))
        #expect(!L01PullKeep.isFailed(CheinLoad<Int>.empty))
        #expect(!L01PullKeep.isFailed(CheinLoad<Int>?.none))
    }
}
