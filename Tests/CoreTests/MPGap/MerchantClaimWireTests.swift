import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// G2-wp-money WP-03: merchant claim bodies match ApiMerchantClaimController and MP merchant-claim-sheet.
final class MerchantClaimWireTests: XCTestCase {
    private final class Wire: HTTPTransport {
        var requests: [URLRequest] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (Data(#"{"code":200,"data":[]}"#.utf8), 200)
        }
    }
    private let configuration = try! APIConfiguration(baseURL: URL(string: "https://example.com")!)
    private let token = "valid-token-123456"

    private func body(_ request: URLRequest?) -> [String: Any]? {
        request?.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
    }

    func testSearchSendsNameLikeTheMiniProgram() async throws {
        let wire = Wire()
        let _: [MerchantClaimSearchCandidate] = try await MerchantRound4Client(configuration: configuration, transport: wire)
            .searchMerchantsForClaim(keyword: "书店", token: token)
        XCTAssertEqual(body(wire.requests.first) as? [String: String], ["name": "书店"])
    }

    func testSubmitSendsProofObjects() async throws {
        let wire = Wire()
        let dto = MerchantClaimSubmitDTO(merchantId: 9, requestId: "claim-0001", contactName: "张三", contactPhone: "13800000000",
                                         statement: "", proofs: ["https://example.com/a.jpg", " ", "https://example.com/b.jpg"])
        try await MerchantRound4Client(configuration: configuration, transport: wire).submitClaim(dto, token: token)
        let sent = try XCTUnwrap(body(wire.requests.first))
        XCTAssertEqual(sent["proofs"] as? [[String: String]], [
            ["proofType": "PHOTO", "assetId": "https://example.com/a.jpg"],
            ["proofType": "PHOTO", "assetId": "https://example.com/b.jpg"]
        ])
        XCTAssertEqual(sent["merchantId"] as? Int, 9)
    }

    func testSubmitWithoutProofSendsNothing() async {
        let wire = Wire()
        let dto = MerchantClaimSubmitDTO(merchantId: 9, requestId: "claim-0001", contactName: "张三", contactPhone: "13800000000", statement: "")
        do {
            try await MerchantRound4Client(configuration: configuration, transport: wire).submitClaim(dto, token: token)
            XCTFail("a claim needs at least one proof")
        } catch {}
        XCTAssertTrue(wire.requests.isEmpty)
    }
}
