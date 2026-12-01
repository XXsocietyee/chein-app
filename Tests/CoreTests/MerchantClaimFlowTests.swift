import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// G2-wp-money WP-03: MP `pages/merchant/utils/merchant-claim.js` (describe / validate / buildSubmitBody / submitErrorMessage).
final class MerchantClaimFlowTests: XCTestCase {
    private func row(_ id: Int, _ status: String, _ reason: String? = nil) -> MerchantClaimStatusItem {
        MerchantClaimStatusItem(id: id, status: status, auditReason: reason)
    }

    func testDescribePrefersApprovedThenPendingThenLatestRejected() {
        XCTAssertEqual(MerchantClaimFlow.describe([]), .none)
        XCTAssertEqual(MerchantClaimFlow.describe([row(1, "REJECTED"), row(2, "PENDING"), row(3, "APPROVED")]), .approved)
        XCTAssertEqual(MerchantClaimFlow.describe([row(1, "REJECTED"), row(2, "PENDING")]), .pending)
        XCTAssertEqual(MerchantClaimFlow.describe([row(1, "REJECTED", "旧原因"), row(5, "REJECTED", " 证照模糊 ")]), .rejected(reason: "证照模糊"))
        XCTAssertEqual(MerchantClaimFlow.describe([row(4, "REJECTED", "  ")]), .rejected(reason: nil))
        XCTAssertEqual(MerchantClaimFlow.describe([row(4, "UNKNOWN")]), .none)
    }

    func testValidationOrderMatchesTheMiniProgram() {
        var form = MerchantClaimFlow.Form()
        XCTAssertEqual(form.problemKey(), "merchantClaim.error.pickStore")
        form.merchantID = 9
        XCTAssertEqual(form.problemKey(), "merchantClaim.error.contactName")
        form.contactName = String(repeating: "名", count: 65)
        XCTAssertEqual(form.problemKey(), "merchantClaim.error.contactNameLong")
        form.contactName = "张三"
        form.contactPhone = "12345"
        XCTAssertEqual(form.problemKey(), "merchantClaim.error.contactPhone")
        form.contactPhone = "+86 138-0000-0000"
        form.statement = String(repeating: "说", count: 1001)
        XCTAssertEqual(form.problemKey(), "merchantClaim.error.statementLong")
        form.statement = ""
        XCTAssertEqual(form.problemKey(), "merchantClaim.error.proofRequired")
        form.proofURLs = Array(repeating: "https://example.com/p.jpg", count: 11)
        XCTAssertEqual(form.problemKey(), "merchantClaim.error.proofTooMany")
        form.proofURLs = ["https://example.com/" + String(repeating: "a", count: 250)]
        XCTAssertEqual(form.problemKey(), "merchantClaim.error.proofURLLong")
        form.proofURLs = ["https://example.com/p.jpg", " "]
        XCTAssertNil(form.problemKey())
    }

    func testSubmitDTOIsTrimmedAndOnlyBuiltForAValidForm() throws {
        let invalid = MerchantClaimFlow.Form(merchantID: 9)
        XCTAssertNil(invalid.submitDTO(requestID: "mc-1"))
        let form = MerchantClaimFlow.Form(merchantID: 9, contactName: " 张三 ", contactPhone: "13800000000 ", statement: " 店主 ",
                                          proofURLs: ["https://example.com/p.jpg", ""])
        let dto = try XCTUnwrap(form.submitDTO(requestID: "mc-1"))
        XCTAssertEqual(dto.contactName, "张三")
        XCTAssertEqual(dto.contactPhone, "13800000000")
        XCTAssertEqual(dto.statement, "店主")
        XCTAssertEqual(dto.proofObjects, [["proofType": "PHOTO", "assetId": "https://example.com/p.jpg"]])
        XCTAssertNil(form.submitDTO(requestID: ""))
    }

    func testRequestIDShapeFitsTheBackendLimit() {
        let id = MerchantClaimFlow.newRequestID(now: Date(timeIntervalSince1970: 1_764_500_000), random: 123_456_789)
        XCTAssertTrue(id.hasPrefix("mc-"))
        XCTAssertLessThanOrEqual(id.count, 64)
        XCTAssertNotEqual(MerchantClaimFlow.newRequestID(random: 1), MerchantClaimFlow.newRequestID(random: 2))
    }

    func testSubmitFailureCopy() {
        XCTAssertEqual(MerchantClaimFlow.submitFailure(MPGapServerRefusal(code: 409, message: "该门店已有认领在审核")), .sentence("该门店已有认领在审核"))
        XCTAssertEqual(MerchantClaimFlow.submitFailure(MPGapServerRefusal(code: 400, message: nil)), .key("merchantClaim.error.incomplete"))
        XCTAssertEqual(MerchantClaimFlow.submitFailure(MPGapServerRefusal(code: 404, message: " ")), .key("merchantClaim.error.accountMissing"))
        XCTAssertEqual(MerchantClaimFlow.submitFailure(MPGapServerRefusal(code: 500, message: nil)), .key("merchantClaim.error.submitFailed"))
        XCTAssertEqual(MerchantClaimFlow.submitFailure(APIError.unauthorized), .key("merchantClaim.error.signIn"))
        XCTAssertEqual(MerchantClaimFlow.submitFailure(URLError(.notConnectedToInternet)), .key("merchantClaim.error.network"))
    }
}
