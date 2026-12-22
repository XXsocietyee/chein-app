#if DEBUG
import XCTest
@testable import Questify

final class StudioCrewPhraseTests: XCTestCase {
    private typealias Phrase = StudioCrewPhrase
    private typealias Route = StudioCrewPhraseRoute
    private let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let crew = StudioCrewState.Binding(teamId: 8, conversationId: 16, leader: false, expiresAt: 1_800_000_060_000)
    private let approved = Phrase(id: UUID().uuidString.lowercased(), text: "请等我。", status: .approved)
    private var builtin: [Phrase] {
        Phrase.builtins.map { Phrase(id: $0, text: "我们先对照两条线索。", status: .builtin) }
    }

    func testRequestCarriesOnlyReviewedIDAndOriginalCrewOnExplicitRetry() throws {
        let id = UUID()
        let delivery = try XCTUnwrap(Route.Delivery(crew: crew, phrase: approved, requestId: id, now: now))
        XCTAssertEqual(delivery.teamId, crew.teamId)
        XCTAssertEqual(delivery.conversationId, crew.conversationId)
        XCTAssertEqual(delivery.phraseId, approved.id)
        XCTAssertEqual(delivery.requestId, id)
        XCTAssertNil(Route.Delivery(crew: crew, phrase: approved, requestId: id, now: crew.expiry))
        let cases: [(Route, String, Set<String>)] = [
            (.list, "phrases", []),
            (.suggest(.init(text: approved.text, requestId: id)), "suggest", ["text", "requestId"]),
            (.send(delivery), "send", ["teamId", "conversationId", "phraseId", "requestId"])
        ]
        for (route, path, keys) in cases {
            var request = try route.request(baseURL: base, token: "unit")
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
            XCTAssertEqual(request.url?.lastPathComponent, path)
            XCTAssertEqual(request.httpMethod, keys.isEmpty ? "GET" : "POST")
            XCTAssertNil(request.url?.query)
            XCTAssertFalse(request.httpShouldHandleCookies)
            XCTAssertThrowsError(try route.request(baseURL: base, token: ""))
            XCTAssertEqual(request.httpBody, try route.request(baseURL: base, token: "unit").httpBody)
            if let body = request.httpBody {
                let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
                XCTAssertEqual(Set(fields.keys), keys)
                request.httpBody = Data(body.dropLast()) + Data(#","senderId":8}"#.utf8)
            } else {
                request.url = request.url?.appending(queryItems: [.init(name: "memberId", value: "8")])
            }
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
            request = try route.request(baseURL: base, token: "unit")
            request.setValue("extra", forHTTPHeaderField: "X-Actor")
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
        }
    }

    func testNoSendingPendingRejectedOrReplacedTextAndNoUnknownStatuses() throws {
        let list = Phrase.Catalog(items: builtin + [approved])
        XCTAssertTrue(list.confirms(approved))
        XCTAssertTrue(list.confirms(try XCTUnwrap(builtin.first)))
        XCTAssertFalse(list.confirms(Phrase(id: approved.id, text: "已被替换", status: .approved)))
        for status in [Phrase.Status.pending, .rejected] {
            let item = Phrase(id: approved.id, text: approved.text, status: status)
            XCTAssertFalse(Phrase.Catalog(items: builtin + [item]).confirms(approved))
            XCTAssertNil(Route.Delivery(crew: crew, phrase: item, requestId: UUID(), now: now))
        }
        XCTAssertFalse(Phrase.Catalog(items: builtin + [approved, approved]).valid)
        XCTAssertFalse(Phrase(id: "my-turn", text: "冒名", status: .approved).valid)
        XCTAssertFalse(Phrase(id: approved.id, text: "冒名", status: .builtin).valid)
        XCTAssertFalse(Phrase(id: "unknown", text: "冒名", status: .builtin).valid)
        XCTAssertThrowsError(try JSONDecoder().decode(Phrase.self, from:
            Data(#"{"id":"my-turn","text":"确认","status":"UNKNOWN"}"#.utf8)))
        let personal = (0..<13).map { _ in Phrase(id: UUID().uuidString.lowercased(), text: "同意", status: .approved) }
        let rejected = (0..<7).map { _ in Phrase(id: UUID().uuidString.lowercased(), text: "不同意", status: .rejected) }
        XCTAssertTrue(Phrase.Catalog(items: builtin + Array(personal.dropLast()) + Array(rejected.dropLast())).valid)
        XCTAssertFalse(Phrase.Catalog(items: builtin + personal).valid)
        XCTAssertFalse(Phrase.Catalog(items: builtin + rejected).valid)
    }

    func testOnlyCanonicalShortSingleLineSuggestions() {
        XCTAssertEqual(Phrase.normalized("  先看 A1，再去 B2！ "), "先看 A1，再去 B2！")
        XCTAssertNotNil(Phrase.normalized(String(repeating: "城", count: 40)))
        for bad in ["", " ", "42.3", "!?！", "行\n行", "甲\u{0000}乙", "emoji🌙", "https://example.invalid",
                    "请看 example.invalid", "号码 1234-567", "加 微信", String(repeating: "城", count: 41)] {
            XCTAssertNil(Phrase.normalized(bad))
            XCTAssertThrowsError(try Route.suggest(.init(text: bad, requestId: UUID())).request(baseURL: base, token: "unit"))
        }
    }

    func testAcknowledgementRequiresVisibleExactOwnTextInTheSameIMConversation() throws {
        let ack = Phrase.Receipt(messageId: 7)
        func page(sender: Int = 5, text: String = "请等我。", status: Int = 0, type: Int = 1,
                  blocked: Bool = false, count: Int = 1) throws -> MessagingPage {
            let row: [String: Any] = ["id": 7, "conversationId": 16, "senderId": sender,
                                      "content": text, "msgType": type, "status": status]
            let data = try JSONSerialization.data(withJSONObject: [
                "list": Array(repeating: row, count: count), "hasMore": false, "blocked": blocked
            ] as [String: Any])
            return try JSONDecoder().decode(MessagingPage.self, from: data)
        }
        XCTAssertTrue(ack.appears(in: try page(), conversation: 16, viewer: 5, phrase: approved))
        XCTAssertFalse(ack.appears(in: try page(), conversation: 17, viewer: 5, phrase: approved))
        for wrong in try [page(sender: 9), page(text: "替换"), page(type: 3), page(status: 1),
                          page(blocked: true), page(count: 0), page(count: 2)] {
            XCTAssertFalse(ack.appears(in: wrong, conversation: 16, viewer: 5, phrase: approved))
        }
    }
}
#endif
