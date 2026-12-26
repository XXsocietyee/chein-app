import Foundation
import Testing
@testable import L08Clubs

// club-detail: a join / application / leave whose answer was lost is decided by a club read (L08WriteCheck), and the
// viewer's role state comes from the server's flags (L08LiveMap.roleState).

private func club(joined: Bool = false, joinStatus: Int? = nil, joinPolicy: Int = 0, owner: Bool = false,
                  admin: Bool = false) -> L08LiveClub {
    L08LiveClub(id: "12", name: "外滩夜行", type: "", city: "", leader: "", intro: "", welcome: "", logoURL: "",
                coverURL: "", members: 3, joinPolicy: joinPolicy, owner: owner, admin: admin, joined: joined,
                joinStatus: joinStatus, pendingRequests: nil)
}

@Test func lostJoinCountsOnlyWhenTheReadShowsAMember() {
    #expect(L08WriteCheck.landed(.join, fresh: club(joined: true)))
    #expect(!L08WriteCheck.landed(.join, fresh: club(joined: false)))
}

@Test func lostApplicationCountsOnlyWhilePending() {
    #expect(L08WriteCheck.landed(.apply, fresh: club(joinStatus: 0, joinPolicy: 1)))
    #expect(!L08WriteCheck.landed(.apply, fresh: club(joinStatus: nil, joinPolicy: 1)))
    #expect(!L08WriteCheck.landed(.apply, fresh: club(joinStatus: 2, joinPolicy: 1)))
    #expect(!L08WriteCheck.landed(.apply, fresh: club(joined: true, joinStatus: 0, joinPolicy: 1)))
}

@Test func lostLeaveCountsOnlyWhenTheReadShowsAGuest() {
    #expect(L08WriteCheck.landed(.leave, fresh: club(joined: false)))
    #expect(!L08WriteCheck.landed(.leave, fresh: club(joined: true)))
}

@Test func roleStateFollowsTheServerFlags() {
    #expect(L08LiveMap.roleState(club(joined: true, owner: true)) == "owner")
    #expect(L08LiveMap.roleState(club(joined: true, admin: true)) == "admin")
    #expect(L08LiveMap.roleState(club(joined: true)) == "normal")
    #expect(L08LiveMap.roleState(club(joinStatus: 0, joinPolicy: 1)) == "pending")
    #expect(L08LiveMap.roleState(club(joinStatus: 2, joinPolicy: 1)) == "rejected")
    #expect(L08LiveMap.roleState(club(joinPolicy: 1)) == "guest-review")
    #expect(L08LiveMap.roleState(club()) == "guest")
}
