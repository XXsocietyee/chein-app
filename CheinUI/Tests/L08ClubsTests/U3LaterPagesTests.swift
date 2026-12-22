import Testing
import CheinDesign
@testable import L08Clubs

// U3 (12-22): club-transfer picks nobody in advance, and the confirmation says withdrawing works until they accept.

@Test func transferStartsWithNobodyChosen() {
    #expect(ClubTransferPage.preselected(state: "normal") == nil)
    #expect(ClubTransferPage.preselected(state: "failed") == nil)
    #expect(ClubTransferPage.canTransfer(selected: nil) == false)
    #expect(ClubTransferPage.canTransfer(selected: 1) == true)
}

@Test func transferStatesPastThePickCarryAPerson() {
    #expect(ClubTransferPage.preselected(state: "confirm") != nil)
    #expect(ClubTransferPage.preselected(state: "pending") != nil)
}

@Test func transferConfirmationNamesClubPersonAndWithdrawRule() {
    let copy = ClubTransferPage.confirmCopy(
        club: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"),
        person: CheinCopy(zh: "阿柚", en: "Ayou")
    )
    #expect(copy.title.zh.contains("外滩夜行俱乐部"))
    #expect(copy.title.zh.contains("阿柚"))
    #expect(copy.message.zh.contains("收入与结算账户"))
    #expect(copy.message.zh.contains("对方确认前可以撤回，确认后不能撤回"))
    #expect(copy.message.en.contains("You can withdraw it until they accept. After that it can't be undone."))
}

// U3 (12-22): club-ai-plan offers 存草稿 only where it does something, and says once that the plans are AI-made.

@Test func aiPlanOffersNoDraftInALiveBuild() {
    #expect(ClubAIPlanPage.offersDraft(live: true) == false)
    #expect(ClubAIPlanPage.offersDraft(live: false) == true)
}

@Test func aiPlanNoteSaysCheckIt() {
    #expect(ClubAIPlanPage.aiNote.zh == "AI 生成，请核对")
}
