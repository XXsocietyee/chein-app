import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B contract pins for the CITY original-command receipt reader (`CityOriginalReceiptReader`):
/// `GET api/city-game/{domain}/request/{requestId}` for `team-participation`, `action-budget` and `acquisition`.
/// Read only; nothing here writes, spends points or opens a switch.
@MainActor private final class K60CityReceiptWire: HTTPTransport {
    var requests: [URLRequest] = []
    var answer: (URLRequest) throws -> (Data, Int) = { _ in (Data(), 200) }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return try answer(request)
    }
}

@MainActor final class K60CityOriginalReceiptContractTests: XCTestCase {
    private func session() throws -> CityOriginalReceiptSession {
        try CityOriginalReceiptSession(market: .china, baseURL: URL(string: "https://city.example.test/")!,
            namespace: "k60-city-receipt", accountID: 11, epoch: 4, token: "k60-dummy-token")
    }

    private func envelope(code: Int, errorCode: String?, requestID: String, status: String) throws -> Data {
        var root: [String: Any] = ["code": code, "data": ["requestId": requestID, "requestStatus": status,
            "contract": "CITY_TEAM_PARTICIPATION_V1"]]
        if let errorCode { root["errorCode"] = errorCode }
        return try JSONSerialization.data(withJSONObject: root)
    }

    private func reader(_ wire: K60CityReceiptWire, _ session: CityOriginalReceiptSession,
                        _ grant: CityOriginalReceiptReadGrant) throws -> CityOriginalReceiptReader {
        let api = try APIConfiguration(baseURL: session.baseURL)
        return CityOriginalReceiptReader(configuration: api, transport: wire, currentSession: { session }, grant: { grant })
    }

    func testEachDomainReceiptIsBareGetOnDomainRequestPathAndCompleteIsObserved() async throws {
        let expected: [CityOriginalReceiptDomain: String] = [
            .participation: "/api/city-game/team-participation/request/k60-req-0001",
            .actionBudget: "/api/city-game/action-budget/request/k60-req-0001",
            .acquisition: "/api/city-game/acquisition/request/k60-req-0001"]
        for domain in CityOriginalReceiptDomain.allCases {
            let current = try session(); let wire = K60CityReceiptWire()
            let reference = try CityOriginalReceiptReference(session: current, domain: domain, requestID: "k60-req-0001")
            let grant = CityOriginalReceiptReadGrant(reference: reference)
            wire.answer = { request in
                XCTAssertEqual(request.httpMethod, "GET")
                XCTAssertEqual(request.url?.path, expected[domain])
                XCTAssertNil(request.url?.query); XCTAssertNil(request.httpBody)
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-dummy-token")
                XCTAssertFalse(request.httpShouldHandleCookies)
                return (try self.envelope(code: 200, errorCode: nil, requestID: "k60-req-0001", status: "COMPLETE"), 200)
            }
            let observation = try await reader(wire, current, grant).read(reference)
            XCTAssertEqual(observation.domain, domain); XCTAssertEqual(observation.requestID, "k60-req-0001")
            XCTAssertEqual(observation.state, .complete(httpStatus: 200, businessCode: 200))
            XCTAssertEqual(wire.requests.count, 1, domain.rawValue)
        }
    }

    func testBusinessRejectionIsCompleteAndOutcomeUnknownStaysUnknown() async throws {
        let current = try session(); let wire = K60CityReceiptWire()
        let reference = try CityOriginalReceiptReference(session: current, domain: .actionBudget, requestID: "k60-req-0002")
        let grant = CityOriginalReceiptReadGrant(reference: reference)
        wire.answer = { _ in (try self.envelope(code: 409, errorCode: "CITY_BUDGET_VERSION", requestID: "k60-req-0002", status: "COMPLETE"), 409) }
        let rejected = try await reader(wire, current, grant).read(reference)
        XCTAssertEqual(rejected.state, .complete(httpStatus: 409, businessCode: 409))
        wire.answer = { _ in (try self.envelope(code: 202, errorCode: "OUTCOME_UNKNOWN", requestID: "k60-req-0002", status: "UNKNOWN"), 202) }
        let unknown = try await reader(wire, current, grant).read(reference)
        XCTAssertEqual(unknown.state, .unknown)
    }

    func testMissingReceiptIsUnavailableAndAnotherRequestIDIsUnverified() async throws {
        let current = try session(); let wire = K60CityReceiptWire()
        let reference = try CityOriginalReceiptReference(session: current, domain: .acquisition, requestID: "k60-req-0003")
        let grant = CityOriginalReceiptReadGrant(reference: reference)
        wire.answer = { _ in (Data(), 404) }
        do { _ = try await reader(wire, current, grant).read(reference); XCTFail("404 never proves the command did not run") }
        catch { XCTAssertEqual(error as? CityOriginalReceiptReadFailure, .unavailable(status: 404)) }
        wire.answer = { _ in (try self.envelope(code: 200, errorCode: nil, requestID: "k60-req-9999", status: "COMPLETE"), 200) }
        do { _ = try await reader(wire, current, grant).read(reference); XCTFail("Another request id is not this receipt") }
        catch { XCTAssertEqual(error as? CityOriginalReceiptReadFailure, .unverified) }
    }

    func testRevokedGrantOrPathCharactersSendNothing() async throws {
        let current = try session(); let wire = K60CityReceiptWire()
        XCTAssertThrowsError(try CityOriginalReceiptReference(session: current, domain: .participation, requestID: "a/b"))
        XCTAssertThrowsError(try CityOriginalReceiptReference(session: current, domain: .participation, requestID: "-lead"))
        let reference = try CityOriginalReceiptReference(session: current, domain: .participation, requestID: "k60-req-0004")
        let grant = CityOriginalReceiptReadGrant(reference: reference); grant.revoke()
        do { _ = try await reader(wire, current, grant).read(reference); XCTFail("Revoked grant must not read") }
        catch { XCTAssertEqual(error as? CityOriginalReceiptReadFailure, .disabled) }
        XCTAssertTrue(wire.requests.isEmpty)
    }
}
