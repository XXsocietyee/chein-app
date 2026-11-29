import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/member/*` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `CityMonopolyService` (attributes v2, points only, no money route) through a recording transport.
@MainActor final class K60MemberContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func service(_ t: Recorder) throws -> CityMonopolyService {
        let lease = try XCTUnwrap(CityGameProductionLease(host: "member.test", regionID: "r1"))
        let configuration = try APIConfiguration(baseURL: URL(string: "https://member.test/")!)
        return try CityMonopolyService(configuration: configuration, token: "test-token", lease: lease, transport: t, isCurrent: { true })
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    func testAttributesIsGetWithoutQueryAndDecodesRowsArchetypeAndTitles() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"attrs":[{"key":"explore","level":12,"axp":5400,"need":800,"todayAxp":120,"softCap":600,"nextUnlock":{"code":"explore_15","name":"巷陌行者","level":15}},{"key":"luck","level":50,"axp":99000,"need":null}],"archetype":{"code":"explorer","name":"探索者"},"equippedTitle":{"titleCode":"explore_10","name":"街巷寻踪"},"seasonDelta":{"explore":1.5},"titles":[{"titleCode":"explore_10","name":"街巷寻踪","category":"explore","equipped":true,"obtainedAt":"2026-11-20T08:00:00.000Z"}]}"#)
        let value = try await service(t).memberAttributes()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/member/attributes")
        XCTAssertEqual(queryNames(request), [])
        XCTAssertEqual(value.attrs.count, 2)
        XCTAssertEqual(value.attrs[0].attribute, .explore)
        XCTAssertEqual(value.attrs[0].level, 12)
        XCTAssertEqual(value.attrs[0].axp, 5400)
        XCTAssertEqual(value.attrs[0].need, 800)
        XCTAssertEqual(value.attrs[0].todayAxp, 120)
        XCTAssertEqual(value.attrs[0].softCap, 600)
        XCTAssertEqual(value.attrs[0].nextUnlock?.code, "explore_15")
        XCTAssertEqual(value.attrs[0].nextUnlock?.level, 15)
        XCTAssertNil(value.attrs[1].need)
        XCTAssertEqual(value.archetype?.code, "explorer")
        XCTAssertEqual(value.equippedTitle?.code, "explore_10")
        XCTAssertEqual(value.seasonDelta?["explore"], 1.5)
        XCTAssertEqual(value.titles?.first?.code, "explore_10")
        XCTAssertEqual(value.titles?.first?.equipped, true)
        XCTAssertEqual(value.titles?.first?.category, "explore")
        XCTAssertNotNil(value.titles?.first?.obtainedAt)
    }

    func testLedgerIsGetWithKeyAndCursorAndDecodesEntries() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"items":[{"id":901,"key":"stamina","raw":40,"eff":30,"source":"WALK","sourceId":"run-42","day":"2026-11-28"}],"nextCursor":"c-900"}"#)
        let value = try await service(t).attributeLedger(key: .stamina, cursor: "c-950")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/member/attributes/ledger")
        XCTAssertEqual(queryNames(request), ["key", "cursor"])
        XCTAssertEqual(value.items.count, 1)
        XCTAssertEqual(value.items.first?.id, 901)
        XCTAssertEqual(value.items.first?.key, "stamina")
        XCTAssertEqual(value.items.first?.raw, 40)
        XCTAssertEqual(value.items.first?.eff, 30)
        XCTAssertEqual(value.items.first?.source, "WALK")
        XCTAssertEqual(value.items.first?.sourceId, "run-42")
        XCTAssertEqual(value.items.first?.day, "2026-11-28")
        XCTAssertEqual(value.nextCursor, "c-900")
    }

    func testTitleEquipIsPostWithRequestIDAndTitleCodeAndDecodesEquipped() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"equippedTitle":{"code":"explore_10","name":"街巷寻踪","category":"explore"}}"#)
        let payload = MemberTitleEquipRequest(requestId: UUID().uuidString, titleCode: "explore_10")
        let value = try await service(t).equipTitle(payload)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/member/titles/equip")
        XCTAssertNil(request.url?.query)
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["requestId", "titleCode"])
        XCTAssertEqual(value.equippedTitle?.code, "explore_10")
        XCTAssertEqual(value.equippedTitle?.name, "街巷寻踪")
        XCTAssertEqual(value.equippedTitle?.category, "explore")
    }
}
