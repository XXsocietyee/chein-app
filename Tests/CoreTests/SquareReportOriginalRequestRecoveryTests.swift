import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@MainActor private final class OriginalReportAccess: SquareReportAccess {
    var identity: SquareGovernanceIdentity? = .init(accountID: 81, epoch: 1, namespace: "original-report-tests")
    var token: String? = "synthetic-report-token"
    func freshSubject(_ target: SocialActionTarget) async throws -> SocialActionSnapshot {
        try .init(target: target, post: SquareReportFixtures.post(), comment: nil)
    }
}
@MainActor private final class OriginalReportTransport: SquareReportOfflineTransport {
    let original = SquareReportFixtureTransport()
    var requests: [URLRequest] = []
    var lostPost = true
    var originalRows: [SquareGovernanceJSON] = []
    var onOriginalRead: (() -> Void)?
    var status = 200
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        if request.url?.path.hasSuffix("/reports/mine") == true {
            onOriginalRead?()
            if status == 401 { return (Data(),401) }
            return (try JSONEncoder().encode(SquareGovernanceJSON.object([
                "code": .integer(200),"data": .array(originalRows)])),status)
        }
        let response = try await original.send(request)
        if request.httpMethod == "POST" {
            let envelope = try JSONDecoder().decode(SquareGovernanceJSON.self, from: response.0)
            originalRows = [envelope["data"]]
            if lostPost { throw URLError(.timedOut) }
        }
        return response
    }
}
@MainActor final class SquareReportOriginalRequestRecoveryTests: XCTestCase {
    private func service(_ transport: OriginalReportTransport) throws -> SquareReportService {
        .init(offlineConfiguration: try .init(baseURL: URL(string: "https://example.com/base")!), transport: transport)
    }
    private func prepared(_ model: SquareReportCoordinator, access: OriginalReportAccess) async throws -> SquareReportReview {
        let target = try SquareReportTarget(post: SquareReportFixtures.post())
        let snapshot = try await model.load(target: target, access: access)
        return try model.prepare(snapshot: snapshot, reasonCode: "SPAM", description: "Private synthetic facts", access: access)
    }
    private func lose(_ model: SquareReportCoordinator, review: SquareReportReview, access: OriginalReportAccess) async {
        do { _ = try await model.confirm(review, access: access); XCTFail() }
        catch { XCTAssertEqual(error as? SquareReportFailure,.unknown) }
    }
    func testLostPostReopensFromPersistedExactRequestWithoutSecondPost() async throws {
        let suite = "original-report-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { defaults.removePersistentDomain(forName:suite) }
        let transport = OriginalReportTransport(), access = OriginalReportAccess()
        let model = SquareReportCoordinator(service:try service(transport),journal:.ephemeral(),caseStore:.init(defaults:defaults))
        let review = try await prepared(model,access:access)
        await lose(model,review:review,access:access)
        // New storage/coordinator and new login epoch, same authenticated account/deployment.
        access.identity = .init(accountID:81,epoch:2,namespace:"original-report-tests")
        let identity = try XCTUnwrap(access.identity)
        let cases = SquareReportCaseStore(defaults:defaults)
        let reopened = SquareReportCoordinator(service:try service(transport),journal:.ephemeral(),caseStore:cases)
        XCTAssertTrue(reopened.isLocked(target:review.snapshot.target,identity:identity))
        let result = try await reopened.recover(target:review.snapshot.target,expectedIdentity:identity,access:access)
        XCTAssertEqual(result?.id,9901)
        XCTAssertEqual(try cases.reference(target:review.snapshot.target,identity:identity),9901)
        let get = try XCTUnwrap(transport.requests.last)
        XCTAssertEqual(get.httpMethod,"GET")
        XCTAssertEqual(get.url?.path,"/base/api/community-trust/reports/mine")
        XCTAssertEqual(URLComponents(url:try XCTUnwrap(get.url),resolvingAgainstBaseURL:false)?.queryItems,
                       [URLQueryItem(name:"requestId",value:review.requestID)])
        XCTAssertEqual(transport.requests.filter{$0.httpMethod == "POST"}.count,1)
        XCTAssertTrue(reopened.isLocked(target:review.snapshot.target,identity:identity))
        for value in defaults.dictionaryRepresentation().values {
            if let data = value as? Data { XCTAssertFalse(String(decoding:data,as:UTF8.self).contains(review.description)) }
        }
    }
    func testEmptyOriginalReadDoesNotReleaseLockOrCreateNewRequest() async throws {
        let transport = OriginalReportTransport(), access = OriginalReportAccess(), cases = SquareReportCaseStore.ephemeral()
        let model = SquareReportCoordinator(service:try service(transport),journal:.ephemeral(),caseStore:cases)
        let review = try await prepared(model,access:access);await lose(model,review:review,access:access)
        transport.originalRows=[]
        let result = try await model.recover(target:review.snapshot.target,expectedIdentity:review.snapshot.identity,access:access)
        XCTAssertNil(result);XCTAssertTrue(model.isLocked(target:review.snapshot.target,identity:review.snapshot.identity))
        XCTAssertNil(try cases.reference(target:review.snapshot.target,identity:review.snapshot.identity))
        XCTAssertEqual(transport.requests.filter{$0.httpMethod == "POST"}.count,1)
    }
    func testMismatchedTextDuplicateRowsMissingVersionAndAttachmentsStayUnknown() async throws {
        for field in ["description","reasonCode","policyVersion","targetId","evidenceAssetIds","version","duplicates"] {
            let transport=OriginalReportTransport(),access=OriginalReportAccess(),cases=SquareReportCaseStore.ephemeral()
            let model=SquareReportCoordinator(service:try service(transport),journal:.ephemeral(),caseStore:cases)
            let review=try await prepared(model,access:access);await lose(model,review:review,access:access)
            guard case .object(var row)=try XCTUnwrap(transport.originalRows.first) else { return XCTFail() }
            switch field {
            case "targetId":row[field] = .integer(999)
            case "evidenceAssetIds":row[field] = .array([.integer(1)])
            case "version":row.removeValue(forKey:field)
            case "duplicates":break
            default:row[field] = .string("different")
            }
            transport.originalRows = field == "duplicates" ? [.object(row),.object(row)] : [.object(row)]
            do {_ = try await model.recover(target:review.snapshot.target,expectedIdentity:review.snapshot.identity,access:access);XCTFail(field)}
            catch {XCTAssertEqual(error as? SquareReportFailure,.unknown,field)}
            XCTAssertNil(try cases.reference(target:review.snapshot.target,identity:review.snapshot.identity))
            XCTAssertTrue(model.isLocked(target:review.snapshot.target,identity:review.snapshot.identity))
        }
    }
    func testLegacyUnknownLockNeverInventsOriginalIDOrRequests() async throws {
        let transport=OriginalReportTransport(),access=OriginalReportAccess(),journal=SquareGovernanceJournal.ephemeral()
        let target=try SquareReportTarget(post:SquareReportFixtures.post()),identity=try XCTUnwrap(access.identity)
        XCTAssertTrue(journal.claim(target.lockKey,identity:identity))
        let model=SquareReportCoordinator(service:try service(transport),journal:journal,caseStore:.ephemeral())
        let result=try await model.recover(target:target,expectedIdentity:identity,access:access)
        XCTAssertNil(result);XCTAssertTrue(model.isLocked(target:target,identity:identity));XCTAssertTrue(transport.requests.isEmpty)
    }
    func testAccountChangeDuringOriginalReadCannotPublishOrSaveForeignResult() async throws {
        let transport=OriginalReportTransport(),access=OriginalReportAccess(),cases=SquareReportCaseStore.ephemeral()
        let model=SquareReportCoordinator(service:try service(transport),journal:.ephemeral(),caseStore:cases)
        let review=try await prepared(model,access:access);await lose(model,review:review,access:access)
        transport.onOriginalRead={access.identity = .init(accountID:82,epoch:2,namespace:"original-report-tests")}
        do {_ = try await model.recover(target:review.snapshot.target,expectedIdentity:review.snapshot.identity,access:access);XCTFail()}
        catch {XCTAssertEqual(error as? SquareReportFailure,.signedOut)}
        XCTAssertNil(try cases.reference(target:review.snapshot.target,identity:review.snapshot.identity))
        XCTAssertNil(model.receipt(target:review.snapshot.target,identity:review.snapshot.identity))
    }
    func test401PreservesOriginalIntentForLaterSameAccountRead() async throws {
        let transport=OriginalReportTransport(),access=OriginalReportAccess(),cases=SquareReportCaseStore.ephemeral()
        let model=SquareReportCoordinator(service:try service(transport),journal:.ephemeral(),caseStore:cases)
        let review=try await prepared(model,access:access);await lose(model,review:review,access:access)
        transport.status=401
        do {_ = try await model.recover(target:review.snapshot.target,expectedIdentity:review.snapshot.identity,access:access);XCTFail()}
        catch {XCTAssertEqual(error as? SquareReportFailure,.signedOut)}
        XCTAssertEqual(try cases.original(target:review.snapshot.target,identity:review.snapshot.identity)?.requestID,review.requestID)
        transport.status=200
        let recovered=try await model.recover(target:review.snapshot.target,expectedIdentity:review.snapshot.identity,access:access)
        XCTAssertEqual(recovered?.id,9901);XCTAssertEqual(transport.requests.filter{$0.httpMethod == "POST"}.count,1)
    }
    func testKnownCaseIdentityMismatchCannotReplaceAcknowledgment() async throws {
        let transport=OriginalReportTransport(),access=OriginalReportAccess(),cases=SquareReportCaseStore.ephemeral()
        let model=SquareReportCoordinator(service:try service(transport),journal:.ephemeral(),caseStore:cases)
        let review=try await prepared(model,access:access);await lose(model,review:review,access:access)
        cases.record(9902,target:review.snapshot.target,identity:review.snapshot.identity)
        do {_ = try await model.recover(target:review.snapshot.target,expectedIdentity:review.snapshot.identity,access:access);XCTFail()}
        catch {XCTAssertEqual(error as? SquareReportFailure,.unknown)}
        XCTAssertEqual(try cases.reference(target:review.snapshot.target,identity:review.snapshot.identity),9902)
    }
    func testOriginalReadStillRequiresExistingReadEnablement() async throws {
        let transport=OriginalReportTransport(),access=OriginalReportAccess()
        let model=SquareReportCoordinator(service:try service(transport),journal:.ephemeral(),caseStore:.ephemeral())
        let review=try await prepared(model,access:access),intent=try SquareReportOriginalIntent(review)
        let disabled=SquareReportService(configuration:try .init(baseURL:URL(string:"https://example.com")!),transport:transport)
        let before=transport.requests.count
        do {_ = try await disabled.original(intent,token:"synthetic-report-token",check:{});XCTFail()}
        catch {XCTAssertEqual(error as? SquareReportFailure,.disabled)}
        XCTAssertEqual(transport.requests.count,before)
    }
    func testCorruptOriginalCannotReopenDispatchAndReserveCannotReplaceIt() async throws {
        let suite="corrupt-report-"+UUID().uuidString
        let isolated=try XCTUnwrap(UserDefaults(suiteName:suite));defer{isolated.removePersistentDomain(forName:suite)}
        let cases=SquareReportCaseStore(defaults:isolated),transport=OriginalReportTransport(),access=OriginalReportAccess()
        let model=SquareReportCoordinator(service:try service(transport),journal:.ephemeral(),caseStore:cases)
        let review=try await prepared(model,access:access);try cases.reserveOriginal(review)
        let key=try XCTUnwrap(isolated.dictionaryRepresentation().keys.first{$0.hasSuffix(".original-v1")})
        isolated.set(Data("invalid".utf8),forKey:key)
        XCTAssertTrue(model.isLocked(target:review.snapshot.target,identity:review.snapshot.identity))
        XCTAssertThrowsError(try cases.reserveOriginal(review))
        do {_ = try await model.confirm(review,access:access);XCTFail()}
        catch{XCTAssertEqual(error as? SquareReportFailure,.locked)}
        XCTAssertTrue(transport.requests.allSatisfy{$0.httpMethod == "GET"})
    }
}

/// allin4-report-1226: the report POST is refused in HTTP 200 (code other than 200). The fixture
/// stores the row only when `storesBeforeRefusal` is set; `reports/mine?requestId=` reads the truth.
@MainActor private final class RefusingReportTransport: SquareReportOfflineTransport {
    let fixture = SquareReportFixtureTransport()
    var requests: [URLRequest] = []
    var refuse = true
    var storesBeforeRefusal = false
    var envelope: [String: SquareGovernanceJSON] = ["code": .integer(400), "msg": .string("举报规则版本已更新，请刷新后重试"),
                                                    "errorCode": .string("VALIDATION_FAILED")]
    var mineStatus = 200
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? ""
        if path.hasSuffix("/community/reports"), request.httpMethod == "POST", refuse {
            if storesBeforeRefusal { _ = try await fixture.send(request) }
            return (try JSONEncoder().encode(SquareGovernanceJSON.object(envelope)), 200)
        }
        if path.hasSuffix("/reports/mine"), mineStatus != 200 { return (Data(), mineStatus) }
        return try await fixture.send(request)
    }
    var posts: Int { requests.filter { $0.httpMethod == "POST" }.count }
    var mineReads: Int { requests.filter { $0.url?.path.hasSuffix("/reports/mine") == true }.count }
}
@MainActor final class SquareReportRefusalReleaseTests: XCTestCase {
    private func model(_ transport: RefusingReportTransport, defaults: UserDefaults? = nil) throws -> SquareReportCoordinator {
        let service = SquareReportService(offlineConfiguration: try .init(baseURL: URL(string: "https://example.com/base")!), transport: transport)
        return SquareReportCoordinator(service: service, journal: SquareGovernanceJournal(defaults: defaults), caseStore: SquareReportCaseStore(defaults: defaults))
    }
    private func review(_ model: SquareReportCoordinator, access: OriginalReportAccess) async throws -> SquareReportReview {
        let snapshot = try await model.load(target: try SquareReportTarget(post: SquareReportFixtures.post()), access: access)
        return try model.prepare(snapshot: snapshot, reasonCode: "SPAM", description: "Synthetic facts", access: access)
    }
    func testRefusedReportWithNoStoredRowFreesTargetAcrossRestartAndKeepsSentence() async throws {
        let suite = "refused-report-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let transport = RefusingReportTransport(), access = OriginalReportAccess()
        let first = try model(transport, defaults: defaults)
        let sent = try await review(first, access: access)
        do { _ = try await first.confirm(sent, access: access); XCTFail() }
        catch { XCTAssertEqual(error as? SquareReportFailure, .rejected(400)) }
        let target = sent.snapshot.target, identity = sent.snapshot.identity
        XCTAssertEqual(transport.mineReads, 1)
        XCTAssertFalse(first.isLocked(target: target, identity: identity))
        XCTAssertEqual(first.refusal(target: target, identity: identity), "举报规则版本已更新，请刷新后重试")
        // After a restart the target is still free, and one new tap sends exactly one new request.
        transport.refuse = false
        let restarted = try model(transport, defaults: defaults)
        XCTAssertFalse(restarted.isLocked(target: target, identity: identity))
        let again = try await review(restarted, access: access)
        XCTAssertNotEqual(again.requestID, sent.requestID)
        let receipt = try await restarted.confirm(again, access: access)
        XCTAssertEqual(receipt.id, 9901)
        XCTAssertEqual(transport.posts, 2)
        XCTAssertTrue(restarted.isLocked(target: target, identity: identity))
        XCTAssertNil(restarted.refusal(target: target, identity: identity))
    }
    func testRefusalWhoseRequestWasStoredIsTheReportAndKeepsTheLock() async throws {
        let transport = RefusingReportTransport(), access = OriginalReportAccess()
        transport.storesBeforeRefusal = true
        let reports = try model(transport)
        let sent = try await review(reports, access: access)
        let receipt = try await reports.confirm(sent, access: access)
        XCTAssertEqual(receipt.id, 9901)
        XCTAssertTrue(reports.isLocked(target: sent.snapshot.target, identity: sent.snapshot.identity))
        XCTAssertNil(reports.refusal(target: sent.snapshot.target, identity: sent.snapshot.identity))
        XCTAssertEqual(transport.posts, 1)
    }
    func testInternalErrorAndRetryableRefusalsStayUnknownWithoutARead() async throws {
        let bodies: [[String: SquareGovernanceJSON]] = [
            ["code": .integer(500), "msg": .string("系统繁忙，请稍后重试"), "errorCode": .string("INTERNAL_ERROR")],
            ["code": .integer(500), "msg": .string("服务暂不可用"), "errorCode": .string("UPSTREAM_UNAVAILABLE"), "retryable": .bool(true)],
            ["code": .integer(500), "msg": .string("请稍后再试"), "retryable": .bool(true)]]
        for body in bodies {
            let transport = RefusingReportTransport(), access = OriginalReportAccess()
            transport.envelope = body
            let reports = try model(transport)
            let sent = try await review(reports, access: access)
            do { _ = try await reports.confirm(sent, access: access); XCTFail() }
            catch { XCTAssertEqual(error as? SquareReportFailure, .unknown) }
            XCTAssertEqual(transport.mineReads, 0)
            XCTAssertTrue(reports.isLocked(target: sent.snapshot.target, identity: sent.snapshot.identity))
            XCTAssertNil(reports.refusal(target: sent.snapshot.target, identity: sent.snapshot.identity))
        }
    }
    func testRefusalWithAFailedReadOrChangedAccountStaysLocked() async throws {
        let failed = RefusingReportTransport(), access = OriginalReportAccess()
        failed.mineStatus = 500
        let reports = try model(failed)
        let sent = try await review(reports, access: access)
        do { _ = try await reports.confirm(sent, access: access); XCTFail() }
        catch { XCTAssertEqual(error as? SquareReportFailure, .unknown) }
        XCTAssertTrue(reports.isLocked(target: sent.snapshot.target, identity: sent.snapshot.identity))

        let switched = RefusingReportTransport(), other = OriginalReportAccess()
        switched.fixture.onRequest = { request in
            if request.url?.path.hasSuffix("/reports/mine") == true {
                await MainActor.run { other.identity = .init(accountID: 82, epoch: 2, namespace: "original-report-tests") }
            }
        }
        let second = try model(switched)
        let review2 = try await review(second, access: other)
        do { _ = try await second.confirm(review2, access: other); XCTFail() }
        catch { XCTAssertEqual(error as? SquareReportFailure, .unknown) }
        XCTAssertTrue(second.isLocked(target: review2.snapshot.target, identity: review2.snapshot.identity))
        XCTAssertEqual(switched.posts, 1)
    }
    func testRefusalWithoutAChineseSentenceFreesTargetWithoutASentence() async throws {
        for message in ["java.lang.IllegalStateException: duplicate", "Report rejected", "举报失败 error 42"] {
            let transport = RefusingReportTransport(), access = OriginalReportAccess()
            transport.envelope = ["code": .integer(400), "msg": .string(message), "errorCode": .string("BUSINESS_REJECTED")]
            let reports = try model(transport)
            let sent = try await review(reports, access: access)
            do { _ = try await reports.confirm(sent, access: access); XCTFail() }
            catch { XCTAssertEqual(error as? SquareReportFailure, .rejected(400)) }
            XCTAssertFalse(reports.isLocked(target: sent.snapshot.target, identity: sent.snapshot.identity))
            XCTAssertNil(reports.refusal(target: sent.snapshot.target, identity: sent.snapshot.identity))
        }
    }
}
