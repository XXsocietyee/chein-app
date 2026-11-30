import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// G2-api-ops: operator-side request contracts pinned to the mini-program and backend.
private final class G2OpsRecordingTransport: HTTPTransport {
    var requests: [URLRequest] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (Data(#"{"code":200,"data":{}}"#.utf8), 200)
    }
}

final class ParityG2ApiOpsTests: XCTestCase {
    private func queryItems(_ request: URLRequest) -> [String: String] {
        let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    /// MP `pages/topic/pricing/index.js:333,354` sends `scope` so merchant staff resolve to the store owner.
    func testTopicPricingReadsForwardMerchantScope() async {
        let transport = G2OpsRecordingTransport()
        let service = PlayerContentGapService(baseURL: URL(string: "https://example.com")!, token: { "valid-token-123" }, transport: transport)
        _ = await service.fetchTopicPricingSaleStatus(topicID: 7, scope: "merchant")
        _ = await service.fetchTopicPricingSettlementPending(topicID: 7, scope: "MERCHANT")
        _ = await service.fetchTopicPricingSaleStatus(topicID: 7)
        _ = await service.fetchTopicPricingSettlementPending(topicID: 7, scope: "  ")
        XCTAssertEqual(transport.requests.map { $0.url?.path }, [
            "/api/topic/pricing/sale-status", "/api/topic/pricing/settlement-pending",
            "/api/topic/pricing/sale-status", "/api/topic/pricing/settlement-pending"
        ])
        XCTAssertEqual(queryItems(transport.requests[0]), ["topicId": "7", "scope": "MERCHANT"])
        XCTAssertEqual(queryItems(transport.requests[1]), ["topicId": "7", "scope": "MERCHANT"])
        XCTAssertEqual(queryItems(transport.requests[2]), ["topicId": "7"])
        XCTAssertEqual(queryItems(transport.requests[3]), ["topicId": "7"])
        XCTAssertTrue(transport.requests.allSatisfy { $0.httpMethod == "GET" })
    }
}
