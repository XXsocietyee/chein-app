import Testing
@testable import L10Teams

// U3 (12-22): 队伍已创建 offers inviting first when the server returned a code, otherwise only 查看队伍.

@Test func createdStateWithCodeInvitesFirst() {
    let actions = L10TeamCreated.actions(code: "7K3Q9M")
    #expect(actions == [.invite, .viewTeam])
}

@Test func createdStateWithoutCodeOnlyViewsTheTeam() {
    #expect(L10TeamCreated.actions(code: nil) == [.viewTeam])
    #expect(L10TeamCreated.actions(code: "") == [.viewTeam])
    #expect(L10TeamCreated.actions(code: "  ") == [.viewTeam])
}

@Test func inviteTextCarriesTheRealCode() {
    let text = L10TeamCreated.inviteText(code: "7K3Q9M")
    #expect(text.zh.contains("7K3Q9M"))
    #expect(text.en.contains("7K3Q9M"))
}

@Test func createdDetailNamesSizeAndMode() {
    #expect(L10TeamCreated.detail(size: 4, inviteOnly: true).zh == "4 人队伍 · 仅邀请")
    #expect(L10TeamCreated.detail(size: 3, inviteOnly: false).en == "3-person team · Open recruitment")
}
