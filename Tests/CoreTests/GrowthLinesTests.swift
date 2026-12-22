import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// r17-L24 (c8 growth): pass saving line, social proof, home value line, gift resend. Same rules as the mini program
/// (`tests/unit/r17-l24-growth.test.js`).
final class GrowthLinesTests: XCTestCase {
    private func pass(id: String = "9", name: String = "杭州通票", topics: [String] = ["1", "2", "3"],
                      cash: Double? = 59, total: Double? = nil, save: Double? = nil) -> PlatformPassProduct {
        PlatformPassProduct(id: id, name: name, kind: "", city: "", validity: "", seats: "", price: "",
                            coverCount: topics.count, topics: [], topicIDs: topics, giftOnly: false, isExtraSeat: false,
                            cashPrice: cash, pointsPrice: nil, productKind: 3, validityKind: nil, validDays: nil,
                            standaloneTotal: total, savingAmount: save)
    }

    func testPassAnchorReadsOnlyServerSaving() {
        XCTAssertNil(GrowthLines.passAnchor(products: [pass()], topicID: "1"))
        let anchor = GrowthLines.passAnchor(products: [pass(total: 87, save: 28)], topicID: "1")
        XCTAssertEqual(anchor?.productID, "9")
        XCTAssertEqual(anchor?.text, "含在「杭州通票」中 · 单买 3 条 ¥87，通票 ¥59（省 ¥28）")
        XCTAssertNil(GrowthLines.passAnchor(products: [pass(total: 87, save: 28)], topicID: "4"))
        XCTAssertNil(GrowthLines.passAnchor(products: [pass(total: 58, save: 0)], topicID: "1"))
        let best = GrowthLines.passAnchor(products: [pass(total: 87, save: 10), pass(id: "10", name: "大通票", total: 87, save: 30)], topicID: "2")
        XCTAssertEqual(best?.productID, "10")
        XCTAssertEqual(pass(total: 87, save: 28).savingLine, "单买 ¥87 · 省 ¥28")
        XCTAssertEqual(pass().savingLine, "")
    }

    func testProofLineThresholds() {
        XCTAssertEqual(GrowthLines.proofLine(averageRating: 4.8, commentCount: 2, signupCount: nil), "")
        XCTAssertEqual(GrowthLines.proofLine(averageRating: 4.75, commentCount: 23, signupCount: nil), "★4.8 · 23 条评价")
        XCTAssertEqual(GrowthLines.proofLine(averageRating: 4.8, commentCount: 23, signupCount: 312), "★4.8 · 23 条评价 · 312 人玩过")
        XCTAssertEqual(GrowthLines.proofLine(averageRating: nil, commentCount: nil, signupCount: 5), "")
    }

    func testHomeValueLineUsesLowestPositivePrice() {
        XCTAssertEqual(GrowthLines.homeValueLine(prices: []), "城市剧情定向 · 边走边解谜")
        XCTAssertEqual(GrowthLines.homeValueLine(prices: [0, nil]), "城市剧情定向 · 边走边解谜")
        XCTAssertEqual(GrowthLines.homeValueLine(prices: [39, 29, 0, nil]), "城市剧情定向 · 边走边解谜 · ¥29 起")
        XCTAssertFalse(GrowthLines.homeShareTitle.contains("奖"))
    }

    func testDecodesSavingAndResendableGifts() async throws {
        let wire = Wire()
        wire.bodies["/api/marketing/product/list"] = envelope(#"""
        [{"productId":9,"productName":"杭州通票","productKind":3,"cashPrice":59,"standaloneTotal":87,"savingAmount":28,"items":[{"topicId":1},{"topicId":2},{"topicId":3}]}]
        """#)
        wire.bodies["/api/marketing/product/gifts/bought"] = envelope(#"""
        [{"giftId":3,"status":0,"claimExpiresAt":"2099-12-01 00:00:00"},{"giftId":5,"status":0,"claimExpiresAt":"2000-01-01 00:00:00"},{"giftId":6,"status":1}]
        """#)
        wire.bodies["/api/marketing/product/gifts/received"] = envelope(#"[{"giftId":4,"status":0}]"#)
        wire.bodies["/api/marketing/product/gifts/3/resend"] = envelope(#"{"giftId":3,"claimToken":"gt1.abc.0.sig"}"#)
        let reader = try PlatformPass(configuration: APIConfiguration(baseURL: URL(string: "https://fixture.example.test")!), transport: wire)

        let products = try await reader.productList(token: "session-token")
        XCTAssertEqual(products.first?.savingAmount, 28)
        XCTAssertEqual(products.first?.standaloneTotal, 87)

        let gifts = try await reader.gifts(token: "session-token")
        XCTAssertEqual(gifts.bought.map(\.resendable), [true, false, false])
        XCTAssertEqual(gifts.bought.first?.giftID, "3")
        XCTAssertEqual(gifts.received.map(\.resendable), [false])

        let claim = try await reader.resendGift(giftID: "3", token: "session-token")
        XCTAssertEqual(claim, "gt1.abc.0.sig")
        XCTAssertEqual(wire.requests.last?.httpMethod, "POST")
        XCTAssertEqual(wire.requests.last?.url?.path, "/api/marketing/product/gifts/3/resend")
        do {
            _ = try await reader.resendGift(giftID: "03", token: "session-token")
            XCTFail("non-canonical id must be refused before any request")
        } catch {}
    }

    private func envelope(_ data: String) -> Data {
        Data(#"{"code":200,"msg":"ok","data":\#(data)}"#.utf8)
    }

    private final class Wire: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var bodies: [String: Data] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (bodies[request.url?.path ?? ""] ?? Data("{}".utf8), 200)
        }
    }
}
