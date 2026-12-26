import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for `api/object-card/list` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `ObjectCardService` through a recording transport. MP page `subpackageP3/pages/object-cards/index`.
/// The rename write is pinned in `K60PlayerGapContractTests`.
@MainActor final class K60ObjectCardContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func service(_ t: Recorder) throws -> ObjectCardService {
        ObjectCardService(configuration: try APIConfiguration(baseURL: URL(string: "https://cards.test/")!), transport: t)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func formFields(_ request: URLRequest) -> [String: String] {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        var result: [String: String] = [:]
        for pair in text.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            guard let key = parts.first else { continue }
            result[key] = parts.count > 1 ? (parts[1].removingPercentEncoding ?? parts[1]) : ""
        }
        return result
    }

    func testListIsPostFormWithPageCategoryAndDecodesCards() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"list":[{"id":88,"title":"我的旧相机","sourceUrl":"https://img.test/src88.jpg","cutoutUrl":"https://img.test/cut88.png","caption":"十年前在西湖边买的","category":"电子产品","place":"杭州·西湖","cardStyle":"plain","genStatus":"DONE","frames":["https://img.test/f1.png","https://img.test/f2.png"],"cutoutBox":[0.1,0.2,0.5,0.6]},{"id":"89","title":"帆布包","genStatus":"GENERATING","frames":[]}],"total":57}"#)
        let value = try await service(t).list(category: .electronics, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/object-card/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        let fields = formFields(request)
        XCTAssertEqual(Set(fields.keys), ["pageNum", "pageSize", "category"])
        XCTAssertEqual(fields["pageSize"], "40")
        XCTAssertEqual(fields["category"], "电子产品")
        XCTAssertEqual(fields["pageNum"], "1")
        _ = try await service(t).list(category: .electronics, page: 2, token: "test-token")
        let next = formFields(try XCTUnwrap(t.requests.last))
        XCTAssertEqual(next["pageNum"], "2"); XCTAssertEqual(next["pageSize"], "40"); XCTAssertEqual(next["category"], "电子产品")
        XCTAssertEqual(value.total, 57)
        XCTAssertTrue(value.isTruncated)
        XCTAssertEqual(value.cards.count, 2)
        let card = value.cards[0]
        XCTAssertEqual(card.id, "88")
        XCTAssertEqual(card.title, "我的旧相机")
        XCTAssertEqual(card.sourceURL, "https://img.test/src88.jpg")
        XCTAssertEqual(card.cutoutURL, "https://img.test/cut88.png")
        XCTAssertEqual(card.caption, "十年前在西湖边买的")
        XCTAssertEqual(card.category, "电子产品")
        XCTAssertEqual(card.place, "杭州·西湖")
        XCTAssertEqual(card.cardStyle, "plain")
        XCTAssertEqual(card.generationStatus, "DONE")
        XCTAssertEqual(card.frames.count, 2)
        XCTAssertEqual(card.cutoutBox, [0.1, 0.2, 0.5, 0.6])
        XCTAssertEqual(value.cards[1].id, "89")
        XCTAssertEqual(value.cards[1].cardStyle, "foil")
        XCTAssertTrue(value.cards[1].generating)
    }

    func testListWithheldTotalIsNotAnEmptyAlbum() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"list":[{"id":1,"title":"杯子"}],"total":null}"#)
        do {
            _ = try await service(t).list(category: .all, token: "test-token")
            XCTFail("a withheld total must not read as a known count")
        } catch let error as ObjectCardTotalUnknown {
            XCTAssertEqual(error.cards.count, 1)
        }
        let fields = formFields(try XCTUnwrap(t.requests.first))
        XCTAssertEqual(fields["category"], "")
    }
}
