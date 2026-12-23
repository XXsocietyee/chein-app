import Testing
import CheinDesign
@testable import L10Teams

@Test func createdLineCarriesSizeAndMode() {
    let invite = L10TeamCreated.detail(size: 4, inviteOnly: true)
    #expect(invite.zh == "4 人队伍 · 仅邀请")
    #expect(invite.en == "4-person team · Invite only")
    let open = L10TeamCreated.detail(size: 3, inviteOnly: false)
    #expect(open.zh == "3 人队伍 · 公开招募")
    #expect(open.en == "3-person team · Open recruitment")
    #expect(L10TeamCreated.detail(size: 2, inviteOnly: false).text(.en) == "2-person team · Open recruitment")
}

@Test func createdShowsTheCardOnlyWithACode() {
    #expect(L10TeamCreated.shownCode("TEAM-7K3Q-9M") == "TEAM-7K3Q-9M")
    #expect(L10TeamCreated.shownCode(" AB12 ") == "AB12")
    #expect(L10TeamCreated.shownCode(nil) == nil)
    #expect(L10TeamCreated.shownCode("") == nil)
    #expect(L10TeamCreated.shownCode("  ") == nil)
}

@Test func teamShareTextIsTheSameForBothPages() {
    let named = L10TeamShare.text(title: "老码头夜行队", code: "TEAM-7K3Q-9M")
    #expect(named.zh == "加入我的队伍「老码头夜行队」，加入码 TEAM-7K3Q-9M")
    #expect(named.en == "Join my team 老码头夜行队 — code TEAM-7K3Q-9M")
    let untitled = L10TeamShare.text(title: " ", code: "AB12")
    #expect(untitled.zh == "加入我的队伍，加入码 AB12")
    #expect(untitled.en == "Join my team — code AB12")
}

@Test func createResultKeepsItsTitle() {
    #expect(L10TeamCreateResult.created(teamID: 31, inviteCode: nil) == .created(teamID: 31, inviteCode: nil, title: ""))
    #expect(L10TeamCreateResult.created(teamID: 31, inviteCode: "AB12", title: "队") != .created(teamID: 31, inviteCode: "AB12"))
}

@Test func createdPictureStateIsDeclared() {
    let page = L10Teams.pages.first { $0.id == "team-create" }
    #expect(page?.states.contains("success") == true)
}
