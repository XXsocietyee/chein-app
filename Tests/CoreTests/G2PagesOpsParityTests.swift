#if canImport(QuestifyCore)
import XCTest
@testable import QuestifyCore

/// G2 pages-ops: MP-verbatim validation for operator pages (docs/parity-g2/pages-ops.md).
final class G2PagesOpsParityTests: XCTestCase {
    /// MP pages/club/utils/club-badge.js:59-61.
    func testClubBadgeCreateValidationUsesMiniProgramCopy() {
        var draft = ClubBadgeCreateDraft()
        XCTAssertEqual(draft.validation, "请填写勋章名")
        draft.name = String(repeating: "勋", count: 121)
        XCTAssertEqual(draft.validation, "勋章名最多 120 个字")
        draft.name = "城市探索者"
        draft.description = String(repeating: "说", count: 256)
        XCTAssertEqual(draft.validation, "说明最多 255 个字")
        draft.description = "完成全部章节"
        XCTAssertNil(draft.validation)
    }

    /// MP pages/club/apply/index.js:43,240: experience starts unchosen; step 2 needs a choice.
    func testHostApplyExperienceMustBeChosen() {
        let form = ClubGovernanceFormDraft(operation: .hostApply, scope: ClubGovernanceScope())
        XCTAssertEqual(form.text["experience"], "")
        XCTAssertFalse(ClubHostApplyPort.canAdvance(step: 2, text: form.text))
        XCTAssertTrue(ClubHostApplyPort.canAdvance(step: 2, text: ["experience": "1-5场"]))
    }
}
#endif
