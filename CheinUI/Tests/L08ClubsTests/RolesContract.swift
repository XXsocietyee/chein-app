import Testing
@testable import L08Clubs

// N2: role × state from `proto/pages/clubs-a/detail.js` (ctxOf / ADMIN_PRESETS / OWNER_STAGE).

@Test func clubDetailListsEveryRoleState() {
    let states = L08Clubs.pages.first { $0.id == "club-detail" }?.states ?? []
    for state in ["member-nopost"] + L08Role.adminStates + L08Role.ownerStates {
        #expect(states.contains(state))
    }
}

@Test func scopedAdminsHoldOnlyTheirPreset() {
    #expect(L08Role(state: "admin-scan").perms == L08Perms(scan: true))
    #expect(L08Role(state: "admin-code").perms == L08Perms(code: true, checkin: true))
    #expect(L08Role(state: "admin-events").perms == L08Perms(events: true))
    #expect(L08Role(state: "admin-activities").perms.publish)
    #expect(L08Role(state: "admin").perms.director)
    #expect(L08Role(state: "admin").perms.finance == false)
    #expect(L08Role(state: "admin").perms.publish == false)
    for state in L08Role.adminStates {
        #expect(L08Role(state: state).kind == "admin")
        #expect(L08Role(state: state).stage == .admin)
    }
}

@Test func ownerStagesFollowTheStateName() {
    #expect(L08Role(state: "owner").stage == .invite)
    #expect(L08Role(state: "manage-empty").stage == .publish)
    #expect(L08Role(state: "owner-sale-review").stage == .saleReview)
    #expect(L08Role(state: "owner-run").stage == .run)
    #expect(L08Role(state: "owner-run").stage?.session == false)
    #expect(L08Role(state: "owner-review").stage?.primary == false)
    for state in L08Role.ownerStates {
        #expect(L08Role(state: state).owner)
        #expect(L08Role(state: state).perms == .owner)
    }
}

@Test func membersWithoutPostingKeepComments() {
    let role = L08Role(state: "member-nopost")
    #expect(role.joined)
    #expect(role.canPost == false)
    #expect(L08Role(state: "admin-removed").manage == false)
    #expect(L08Role(state: "admin-removed").stage == nil)
}
