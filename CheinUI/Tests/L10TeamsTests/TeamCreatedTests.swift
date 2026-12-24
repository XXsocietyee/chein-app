import Testing
import CheinDesign
@testable import L10Teams

@MainActor @Test func createdLineCarriesSizeAndMode() {
    let invite = L10TeamCreated.detail(size: 4, inviteOnly: true)
    #expect(invite.zh == "4 人队伍 · 仅邀请")
    #expect(invite.en == "4-person team · Invite only")
    let open = L10TeamCreated.detail(size: 3, inviteOnly: false)
    #expect(open.zh == "3 人队伍 · 公开招募")
    #expect(open.en == "3-person team · Open recruitment")
    #expect(L10TeamCreated.detail(size: 2, inviteOnly: false).text(.en) == "2-person team · Open recruitment")
}

@MainActor @Test func createdShowsTheCardOnlyWithACode() {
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

@MainActor @Test func createFormMatchesTheApprovedCopy() {
    #expect(L10TeamCreateFields.sessionSheetTitle.zh == "选择场次")
    #expect(L10TeamCreateFields.sessionSheetTitle.en == "Choose a session")
    #expect(L10TeamCreateFields.toggleDetail.zh == "关闭后，附近持票玩家可申请")
    #expect(L10TeamCreateFields.startedDetail.zh == "场次已开始")
    #expect(L10TeamCreateFields.lockedValue.zh == "已锁定")
    #expect(L10TeamCreateFields.helpTitle.zh == "组队规则")
}

@MainActor @Test func helpTakesTheServerSizes() {
    #expect(L10TeamCreateFields.help(sizes: [2, 3, 4]).zh == "一支队伍 2–4 人；队员各自持票，退款互不影响。")
    #expect(L10TeamCreateFields.help(sizes: [3]).zh == "一支队伍 3 人；队员各自持票，退款互不影响。")
    #expect(L10TeamCreateFields.help(sizes: [2, 3]).en == "A team has 2–3 people. Each member holds their own ticket; one refund doesn't affect the others.")
    #expect(L10TeamCreateFields.help(sizes: []).zh == L10TeamCreateFields.help(sizes: L10TeamLimits.sizes).zh)
}

@MainActor @Test func sessionRowsShowTheStartTimeOnlyWhenSent() {
    #expect(L10TeamCreateFields.sessionOption(id: "1", title: "夜行", start: "12/13 19:30").code == "12/13 19:30")
    #expect(L10TeamCreateFields.sessionOption(id: "1", title: "夜行", start: "").code == nil)
    #expect(L10TeamCreateFields.sessionOption(id: "1", title: "夜行", start: nil).code == nil)
    #expect(L10TeamRegistrationData(id: 1, activityID: 2, title: "夜行", subtitle: "", started: false).start == "")
}

@MainActor @Test func teamShareButtonInvitesWhileRecruiting() {
    #expect(L10TeamShareButton.symbol(recruiting: true) == "plus")
    #expect(L10TeamShareButton.label(recruiting: true).zh == "邀请队友")
    #expect(L10TeamShareButton.symbol(recruiting: false) == "square.and.arrow.up")
    #expect(L10TeamShareButton.label(recruiting: false).zh == "分享")
    let full = L10TeamDetailData(id: 1, title: "队", joinedCount: 4, maxMembers: 4, inviteCode: "AB12", members: [], leader: true, canLeave: true)
    let open = L10TeamDetailData(id: 1, title: "队", joinedCount: 2, maxMembers: 4, inviteCode: "AB12", members: [], leader: true, canLeave: true)
    let unknown = L10TeamDetailData(id: 1, title: "队", joinedCount: nil, maxMembers: nil, inviteCode: "AB12", members: [], leader: true, canLeave: true)
    #expect(TeamDetailLiveView.isFull(full))
    #expect(!TeamDetailLiveView.isFull(open))
    #expect(!TeamDetailLiveView.isFull(unknown))
}
