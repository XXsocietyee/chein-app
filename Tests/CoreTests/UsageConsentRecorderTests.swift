import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class RecorderStorage: UsageConsentStorage {
    var values: [String: Data] = [:]
    var refusesWrites = false
    func data(forKey key: String) -> Data? { values[key] }
    func set(_ value: Data?, forKey key: String) { if !refusesWrites { values[key] = value } }
}

@MainActor private final class RecorderFixture {
    let storage = RecorderStorage()
    var ids = 0
    var session: ComplianceSession? = RecorderFixture.account(7)
    var sent: [UsageConsentRecordRequest] = []
    /// The saved request IDs at the moment of each send.
    var savedAtSend: [Bool] = []
    var answer: (UsageConsentRecordRequest) async throws -> UsageConsentEcho = { RecorderFixture.echo($0) }

    static func account(_ id: Int, epoch: UInt64 = 1) -> ComplianceSession {
        ComplianceSession(accountID: id, epoch: epoch, market: "CN", namespace: "test")
    }
    static func echo(_ record: UsageConsentRecordRequest, version: String? = nil) -> UsageConsentEcho {
        UsageConsentEcho(requestID: record.requestID, docType: record.document.rawValue, scene: "app_launch",
                         eventType: record.eventType, docVersion: version ?? record.document.currentVersion)
    }
    var policy: UsageConsentPolicy {
        UsageConsentPolicy(storage: storage, makeRequestID: { [unowned self] in self.ids += 1; return "id-\(self.ids)" })
    }
    lazy var recorder = makeRecorder()
    /// A new app start: only what is stored survives.
    func relaunch() { recorder = makeRecorder() }
    private func makeRecorder() -> UsageConsentRecorder { UsageConsentRecorder(policy: { [unowned self] in self.policy }, current: { [unowned self] in self.session },
                                             sender: { [unowned self] record, session in
        XCTAssertEqual(record.accountID, session.accountID)
        self.sent.append(record)
        let saved = self.storage.values[UsageConsentPolicy.pendingKey(accountID: record.accountID)]
            .map { String(decoding: $0, as: UTF8.self) } ?? ""
        self.savedAtSend.append(saved.contains("\"\(record.requestID)\""))
        return try await self.answer(record)
    }) }
    func occasion() async { await recorder.send()?.value }
    var log: [String] { sent.map { "\($0.eventType) \($0.document.rawValue) \($0.requestID)" } }
}

@MainActor final class UsageConsentRecorderTests: XCTestCase {
    func testFirstSignInSendsOneAgreePerDocumentOnce() async throws {
        let f = RecorderFixture(); f.session = nil
        try f.policy.agree(agreementChecked: true)
        await f.occasion()
        XCTAssertTrue(f.sent.isEmpty, "a guest sends nothing")
        f.session = RecorderFixture.account(7)
        await f.occasion()
        XCTAssertEqual(f.log, ["AGREE privacy_policy id-1", "AGREE user_service_agreement id-2"])
        XCTAssertEqual(f.savedAtSend, [true, true])
        XCTAssertTrue(f.policy.pendingRecords(accountID: 7).isEmpty)
        await f.occasion()
        XCTAssertEqual(f.sent.count, 2)
    }

    func testGuestAndMissingAgreementSendNothing() async {
        let f = RecorderFixture()
        await f.occasion()
        XCTAssertTrue(f.sent.isEmpty, "signed in without an agreement")
        f.session = nil
        XCTAssertNil(f.recorder.send())
        XCTAssertNil(f.storage.values[UsageConsentPolicy.pendingKey(accountID: 0)])
    }

    func testLostAnswerIsRepeatedWithTheSameIDOncePerOccasion() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        f.answer = { _ in throw URLError(.timedOut) }
        await f.occasion()
        XCTAssertEqual(f.sent.map(\.requestID), ["id-1", "id-2"], "each record once, no loop")
        f.answer = { RecorderFixture.echo($0) }
        await f.occasion()
        XCTAssertEqual(f.sent.map(\.requestID), ["id-1", "id-2", "id-1", "id-2"])
        XCTAssertTrue(f.policy.pendingRecords(accountID: 7).isEmpty)
    }

    func testOtherVersionInTheAnswerWaitsForTheNextStartWithANewID() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        f.answer = { RecorderFixture.echo($0, version: $0.document == .privacyPolicy ? "v9.9" : nil) }
        await f.occasion()
        XCTAssertEqual(f.sent.count, 2)
        XCTAssertTrue(f.policy.granted); XCTAssertFalse(f.policy.refused)
        XCTAssertEqual(f.policy.pendingRecords(accountID: 7).map(\.requestID), ["id-3"], "the other document is confirmed")
        f.answer = { RecorderFixture.echo($0) }
        await f.occasion(); await f.occasion()
        XCTAssertEqual(f.sent.map(\.requestID), ["id-1", "id-2"], "not again before the next app start")
        f.relaunch()
        await f.occasion()
        XCTAssertEqual(f.sent.map(\.requestID), ["id-1", "id-2", "id-3"])
        XCTAssertEqual(f.savedAtSend, [true, true, true])
        XCTAssertTrue(f.policy.pendingRecords(accountID: 7).isEmpty)
    }

    func testAServerThatKeepsAnotherVersionGetsOneRecordPerStart() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        f.answer = { RecorderFixture.echo($0, version: "v9.9") }
        for _ in 1...3 { await f.occasion(); await f.occasion(); f.relaunch() }
        XCTAssertEqual(f.sent.count, 6)
        XCTAssertEqual(Set(f.sent.map(\.requestID)).count, 6)
        XCTAssertTrue(f.policy.granted)
    }

    func testAWithdrawalIsSentWhileTheAgreementWaits() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        f.answer = { RecorderFixture.echo($0, version: "v9.9") }
        await f.occasion()
        f.policy.decline(accountID: 7)
        await f.occasion(); await f.occasion()
        XCTAssertEqual(f.sent.map(\.eventType), ["AGREE", "AGREE", "REVOKE", "REVOKE"])
        f.relaunch(); f.answer = { RecorderFixture.echo($0) }
        await f.occasion()
        XCTAssertEqual(f.sent.map(\.eventType), ["AGREE", "AGREE", "REVOKE", "REVOKE", "REVOKE", "REVOKE"])
        XCTAssertEqual(Set(f.sent.map(\.requestID)).count, 6)
        XCTAssertTrue(f.policy.pendingRecords(accountID: 7).isEmpty)
    }

    func testARefusalKeepsTheID() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        f.answer = { _ in throw ComplianceFailure.rejected("DOC_VERSION_UNKNOWN") }
        await f.occasion(); await f.occasion()
        XCTAssertEqual(f.sent.map(\.requestID), ["id-1", "id-2", "id-1", "id-2"])
    }

    func testAnotherAccountDoesNotWait() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        f.answer = { RecorderFixture.echo($0, version: "v9.9") }
        await f.occasion()
        f.session = RecorderFixture.account(8, epoch: 2); f.answer = { RecorderFixture.echo($0) }
        await f.occasion()
        XCTAssertEqual(f.sent.suffix(2).map(\.accountID), [8, 8])
        XCTAssertTrue(f.policy.pendingRecords(accountID: 8).isEmpty)
    }

    func testInexactAnswersDoNotConfirm() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        let wrong: [(UsageConsentRecordRequest) -> UsageConsentEcho] = [
            { .init(requestID: "other", docType: $0.document.rawValue, scene: "app_launch", eventType: "AGREE", docVersion: $0.docVersion) },
            { .init(requestID: $0.requestID, docType: "refund_rules", scene: "app_launch", eventType: "AGREE", docVersion: $0.docVersion) },
            { .init(requestID: $0.requestID, docType: $0.document.rawValue, scene: "roam_location", eventType: "AGREE", docVersion: $0.docVersion) },
            { .init(requestID: $0.requestID, docType: $0.document.rawValue, scene: "app_launch", eventType: "REVOKE", docVersion: $0.docVersion) },
            { .init(requestID: $0.requestID, docType: $0.document.rawValue, scene: "app_launch", eventType: "AGREE", docVersion: nil) }
        ]
        for make in wrong {
            f.answer = { make($0) }
            await f.occasion()
            XCTAssertEqual(f.policy.pendingRecords(accountID: 7).map(\.requestID), ["id-1", "id-2"])
        }
    }

    func testAccountChangeDuringTheCallIgnoresTheAnswer() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        var second: Task<Void, Never>?
        f.answer = { [unowned f] record in
            if record.accountID == 7 {
                f.session = RecorderFixture.account(8, epoch: 2)
                second = f.recorder.send()
            }
            return RecorderFixture.echo(record)
        }
        await f.occasion()
        await second?.value
        XCTAssertEqual(f.sent.filter { $0.accountID == 7 }.map(\.requestID), ["id-1"], "the old pass stops")
        XCTAssertEqual(f.sent.filter { $0.accountID == 8 }.map(\.requestID), ["id-3", "id-4"], "the new account has its own records")
        XCTAssertTrue(f.policy.pendingRecords(accountID: 8).isEmpty)
        XCTAssertEqual(f.policy.pendingRecords(accountID: 7).map(\.requestID), ["id-1", "id-2"])
    }

    func testTwoCallsAtTheSameTimeSendOnce() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        f.answer = { record in await Task.yield(); return RecorderFixture.echo(record) }
        let first = f.recorder.send(), second = f.recorder.send()
        await first?.value; await second?.value
        XCTAssertEqual(f.sent.count, 2)
    }

    func testWithdrawThenAgreeAgainUsesNewIDsInOrder() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        await f.occasion()
        f.policy.decline(accountID: 7)
        XCTAssertEqual(f.policy.pendingRecords(accountID: 7).map(\.event), [.revoke, .revoke], "saved before the first attempt")
        f.answer = { _ in throw URLError(.timedOut) }
        await f.occasion()
        try f.policy.agree(agreementChecked: true)
        f.answer = { RecorderFixture.echo($0) }
        await f.occasion()
        XCTAssertEqual(f.log, ["AGREE privacy_policy id-1", "AGREE user_service_agreement id-2",
                               "REVOKE privacy_policy id-3", "REVOKE user_service_agreement id-4",
                               "REVOKE privacy_policy id-3", "AGREE privacy_policy id-5",
                               "REVOKE user_service_agreement id-4", "AGREE user_service_agreement id-6"])
        XCTAssertTrue(f.policy.pendingRecords(accountID: 7).isEmpty)
    }

    func testWithdrawDropsOwedAgreeAndRepeatedTogglesKeepOneRevoke() throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        _ = f.policy.pendingRecords(accountID: 7)
        f.policy.decline(accountID: 7)
        let owed = f.policy.pendingRecords(accountID: 7)
        XCTAssertEqual(owed.map(\.event), [.revoke, .revoke])
        f.policy.decline(accountID: 7)
        try f.policy.agree(agreementChecked: true); _ = f.policy.pendingRecords(accountID: 7)
        f.policy.decline(accountID: 7)
        XCTAssertEqual(f.policy.pendingRecords(accountID: 7), owed)
    }

    func testWithdrawDuringTheCallSendsRevokeInTheSamePass() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        f.answer = { [unowned f] record in
            if f.sent.count == 1 { f.policy.decline(accountID: 7); f.recorder.send() }
            return RecorderFixture.echo(record)
        }
        await f.occasion()
        XCTAssertEqual(f.sent.map(\.eventType), ["AGREE", "REVOKE", "REVOKE"])
        XCTAssertTrue(f.policy.pendingRecords(accountID: 7).isEmpty)
        XCTAssertTrue(f.policy.refused)
    }

    func testSignedOutWithdrawalOnlyConcernsAccountsWithARecord() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        await f.occasion()
        f.session = nil; f.sent = []
        f.policy.decline()
        await f.occasion()
        XCTAssertTrue(f.sent.isEmpty)
        try f.policy.agree(agreementChecked: true)
        f.session = RecorderFixture.account(8)
        await f.occasion()
        XCTAssertEqual(f.sent.map(\.eventType), ["AGREE", "AGREE"], "account 8 never had a record")
        f.session = RecorderFixture.account(7, epoch: 3); f.sent = []
        await f.occasion()
        XCTAssertEqual(f.sent.map(\.eventType), ["REVOKE", "AGREE", "REVOKE", "AGREE"])
        await f.occasion()
        XCTAssertEqual(f.sent.count, 4)
    }

    func testOneAccountsWithdrawalDoesNotRevokeAnother() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        await f.occasion()
        f.session = RecorderFixture.account(8, epoch: 2); await f.occasion()
        f.policy.decline(accountID: 8); await f.occasion()
        try f.policy.agree(agreementChecked: true)
        f.sent = []; f.session = RecorderFixture.account(7, epoch: 3)
        await f.occasion()
        XCTAssertTrue(f.sent.isEmpty)
    }

    func testRecordOfAnEarlierVersionIsReplaced() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        await f.occasion()
        let key = UsageConsentPolicy.pendingKey(accountID: 7)
        var ledger = try JSONDecoder().decode([String: String].self, from: XCTUnwrap(f.storage.values[key]))
        ledger["version.privacy_policy"] = "v2.0"
        f.storage.values[key] = try JSONEncoder().encode(ledger)
        XCTAssertEqual(f.policy.pendingRecords(accountID: 7).map(\.requestID), ["id-3"])
        XCTAssertEqual(f.policy.pendingRecords(accountID: 7).map(\.document), [.privacyPolicy])
    }

    func testNothingIsSentWhenTheIDCannotBeSaved() async throws {
        let f = RecorderFixture(); try f.policy.agree(agreementChecked: true)
        f.storage.refusesWrites = true
        await f.occasion()
        XCTAssertTrue(f.sent.isEmpty)
    }
}

private final class ConsentWireFake: HTTPTransport {
    var requests: [URLRequest] = []
    var latest: [String: Any]?
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let body = try fields(request)
        if request.url?.path == "/api/compliance/consents" {
            latest = ["requestId": body["requestId"] ?? "", "docType": body["docType"] ?? "", "scene": body["scene"] ?? "",
                      "eventType": body["eventType"] ?? "", "docVersion": body["docVersion"] ?? "server"]
        }
        let answer: [String: Any] = latest.map { ["code": 200, "data": $0] } ?? ["code": 200]
        return (try JSONSerialization.data(withJSONObject: answer), 200)
    }
    func fields(_ request: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    }
}

@MainActor final class ConsentVersionFieldTests: XCTestCase {
    private let session = RecorderFixture.account(7)
    private func service(_ wire: ConsentWireFake, enabled: Bool = true) throws -> AccountComplianceService {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("journal.json")
        return AccountComplianceService(configuration: try APIConfiguration(baseURL: URL(string: "https://fixture.example")!),
            transport: wire, journal: ComplianceFileJournal(url: url), current: { self.session }, token: { "synthetic-test-token" },
            readsEnabled: enabled, writesEnabled: enabled, legalApproved: { _, _ in true }, authoritativeMerchantID: { 41 })
    }

    func testAppLaunchRecordBodyAndConfirmation() async throws {
        let wire = ConsentWireFake(), service = try service(wire), f = RecorderFixture()
        try f.policy.agree(agreementChecked: true)
        let recorder = UsageConsentRecorder(policy: { f.policy }, current: { self.session },
                                            sender: { try await service.recordUsageConsent($0, session: $1) })
        await recorder.send()?.value
        XCTAssertEqual(wire.requests.map { $0.url?.path }, ["/api/compliance/consents", "/api/compliance/consents"])
        XCTAssertEqual(try wire.fields(wire.requests[0]) as? [String: String],
                       ["docType": "privacy_policy", "scene": "app_launch", "eventType": "AGREE", "requestId": "id-1", "docVersion": "v2.1"])
        XCTAssertEqual(try wire.fields(wire.requests[1]) as? [String: String],
                       ["docType": "user_service_agreement", "scene": "app_launch", "eventType": "AGREE", "requestId": "id-2", "docVersion": "v2.2"])
        XCTAssertTrue(f.policy.pendingRecords(accountID: 7).isEmpty)
    }

    func testDisabledServiceSendsNothing() async throws {
        let wire = ConsentWireFake(), service = try service(wire, enabled: false), f = RecorderFixture()
        try f.policy.agree(agreementChecked: true)
        let record = try XCTUnwrap(f.policy.pendingRecords(accountID: 7).first)
        do { _ = try await service.recordUsageConsent(record, session: session); XCTFail() }
        catch { XCTAssertEqual(error as? ComplianceFailure, .unavailable) }
        XCTAssertTrue(wire.requests.isEmpty)
    }

    func testHomeCityAndRoamCarryTheVersionInBothCalls() async throws {
        for subject in [ComplianceSubject.homeCityLocation, .roamLocation] {
            for event in [ComplianceEvent.agree, .revoke] {
                let wire = ConsentWireFake()
                _ = try await service(wire).consent(subject, event: event, requestID: "r-1", session: session)
                XCTAssertTrue(wire.requests.contains { $0.url?.path == "/api/compliance/consents/latest" })
                XCTAssertTrue(wire.requests.contains { $0.url?.path == "/api/compliance/consents" })
                for request in wire.requests { XCTAssertEqual(try wire.fields(request)["docVersion"] as? String, "v2.1") }
            }
        }
    }

    func testOtherDocumentsCarryNoVersion() async throws {
        for subject in [ComplianceSubject.signup, .merchantOnsite(authoritativeMerchantID: 41), .cancellation] {
            XCTAssertNil(try subject.fields()["docVersion"])
        }
        let wire = ConsentWireFake()
        wire.latest = ["docType": "activity_host_data_sharing", "scene": "activity_signup", "eventType": "AGREE"]
        let service = try service(wire)
        _ = try await service.latest(.signup, session: session)
        _ = try await service.consent(.signup, event: .agree, requestID: "r-2", session: session)
        XCTAssertEqual(wire.requests.count, 3)
        for request in wire.requests { XCTAssertNil(try wire.fields(request)["docVersion"]) }
    }
}
