import Testing
import CheinDesign
@testable import L08Clubs

// U3 (12-22): club-transfer picks nobody in advance; 转让 stays disabled until someone is.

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

// U3 (12-22): club-ai-plan offers 存草稿 only where it does something, and says once that the plans are AI-made.

@Test func aiPlanOffersNoDraftInALiveBuild() {
    #expect(ClubAIPlanPage.offersDraft(live: true) == false)
    #expect(ClubAIPlanPage.offersDraft(live: false) == true)
}

@Test func aiPlanNoteSaysCheckIt() {
    #expect(ClubAIPlanPage.aiNote.zh == "AI 生成，请核对")
}
