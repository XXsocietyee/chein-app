import Foundation
import L18Publish
import XCTest
@testable import Questify

/// 应用 / 复制为新模板 in the native editor (`l18AdoptTemplate`): the server copies the template into a draft of this
/// account, the draft opens in the editor visit and the next save updates it; an unknown answer keeps the journaled
/// request id and the next open asks for its result; a refusal and a signed-out account open nothing. Memory-only.
@MainActor final class L18TemplateAdoptionTests: XCTestCase {
    /// The adoption routes, answered per path. `@REQUEST@` is the request id the adoption sent.
    private final class Router: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: String] = [:]
        /// Paths that get no answer (the transport fails).
        var silent: Set<String> = []
        var sentRequestID: String?

        func path(_ request: URLRequest) -> String {
            (request.url?.path ?? "").replacingOccurrences(of: "/native/", with: "")
        }

        func count(_ path: String) -> Int { requests.filter { self.path($0) == path }.count }

        func query(_ request: URLRequest, _ name: String) -> String? {
            guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
            return parts.queryItems?.first { $0.name == name }?.value
        }

        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let route: String = self.path(request)
            if route == TemplateAdoptionService.adoptPath, let body = request.httpBody,
               let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
                sentRequestID = object["requestId"] as? String
            }
            if silent.contains(route) { throw URLError(.networkConnectionLost) }
            var text = replies[route] ?? #"{"code":200,"msg":"ok","data":null}"#
            if let sentRequestID { text = text.replacingOccurrences(of: "@REQUEST@", with: sentRequestID) }
            return (Data(text.utf8), 200)
        }
    }

    /// Memory-only template write: records every save of the visit.
    private final class Wire {
        var writes: [L18TemplateWrite] = []
        func send(_ write: L18TemplateWrite) async -> L18TemplateWrite.Answer {
            writes.append(write)
            return .saved(write.body["id"]?.integer ?? 900)
        }
    }

    private let version = String(repeating: "7", count: 32) + String(repeating: "e", count: 32)
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "L18TemplateAdoptionTests-" + UUID().uuidString)
    }

    private func client(_ router: Router) -> PlayerCapabilityClient {
        PlayerCapabilityClient(baseURL: URL(string: "https://template.test/native")!, token: "test-token", transport: router)
    }

    private func saver(_ wire: Wire, owner: String? = "member-36") -> L18TemplateSaver {
        L18TemplateSaver(owner: { owner }, send: { await wire.send($0) })
    }

    private func source(_ router: Router, id: Int = 17) {
        router.replies[TemplateAdoptionService.sourcePath] =
            #"{"code":200,"data":{"originalTemplateId":"\#(id)","sourceVersion":"\#(version)","title":"西湖夜游"}}"#
    }

    private func completed(_ router: Router, path: String = TemplateAdoptionService.adoptPath, id: Int = 17, draft: Int = 501) {
        router.replies[path] =
            #"{"code":200,"data":{"requestId":"@REQUEST@","sourceVersion":"\#(version)","originalTemplateId":"\#(id)","status":"COMPLETED","draftId":"\#(draft)"}}"#
    }

    private func detail(_ router: Router, draft: Int = 501) {
        router.replies[TemplateAdoptionService.detailPath] =
            #"{"code":200,"data":{"id":\#(draft),"title":"西湖夜游","description":"沿湖读碑","draftStatus":0,"advancedConfigJson":""}}"#
    }

    func testAdoptionOpensTheDraftAndTheNextSaveUpdatesIt() async {
        let router = Router(), wire = Wire(), saver = saver(wire), visit = UUID()
        source(router); completed(router); detail(router)
        let adopter = L18TemplateAdopter(defaults: defaults)
        let result = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver, visit: visit)
        guard case .loaded(let form, let id) = result else { return XCTFail("\(result)") }
        XCTAssertEqual(id, 501)
        XCTAssertEqual(form.title, "西湖夜游")
        XCTAssertEqual(router.count(TemplateAdoptionService.adoptPath), 1)
        // Finished: the journal is cleared.
        XCTAssertNil(try adopter.journal(owner: 36, sourceID: 17).load())

        var changed = form
        changed.title = "西湖夜游 · 我的版本"
        let saved = await saver.save(changed, as: .draft, visit: visit)
        guard case .saved(let savedID, _, _, _, _, let status) = saved else { return XCTFail("\(saved)") }
        XCTAssertEqual(savedID, 501)
        XCTAssertEqual(status, .draft)
        XCTAssertEqual(wire.writes.count, 1)
        XCTAssertEqual(wire.writes[0].path, "api/template/draft")
        XCTAssertEqual(wire.writes[0].body["id"], .number(501))

        // Opening the same template again after a finished adoption is a new adoption with a new request id.
        let first: String? = router.sentRequestID
        router.sentRequestID = nil
        completed(router, draft: 502); detail(router, draft: 502)
        let again = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver, visit: UUID())
        guard case .loaded(_, let secondID) = again else { return XCTFail("\(again)") }
        XCTAssertEqual(secondID, 502)
        XCTAssertEqual(router.count(TemplateAdoptionService.adoptPath), 2)
        XCTAssertNotEqual(router.sentRequestID, first)
    }

    func testAnUnknownAnswerKeepsTheRequestIDAndTheNextOpenAsksForTheResult() async throws {
        let router = Router(), wire = Wire(), saver = saver(wire)
        source(router); detail(router)
        router.silent = [TemplateAdoptionService.adoptPath]
        let adopter = L18TemplateAdopter(defaults: defaults)
        let first = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver, visit: UUID())
        XCTAssertEqual(first, .pending)
        let kept = try XCTUnwrap(try adopter.journal(owner: 36, sourceID: 17).load())
        XCTAssertEqual(kept.requestId, router.sentRequestID)

        // Opened again: the receipt of the same request first, no new adoption.
        router.silent = []
        completed(router, path: TemplateAdoptionService.receiptPath)
        let visit = UUID()
        let second = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver, visit: visit)
        guard case .loaded(_, let id) = second else { return XCTFail("\(second)") }
        XCTAssertEqual(id, 501)
        XCTAssertEqual(router.count(TemplateAdoptionService.adoptPath), 1)
        XCTAssertEqual(router.count(TemplateAdoptionService.sourcePath), 1)
        let receipt = try XCTUnwrap(router.requests.first { router.path($0) == TemplateAdoptionService.receiptPath })
        XCTAssertEqual(router.query(receipt, "requestId"), kept.requestId)
        XCTAssertNil(try adopter.journal(owner: 36, sourceID: 17).load())
        let saved = await saver.save(L18TemplateDraft(title: "西湖夜游"), as: .draft, visit: visit)
        guard case .saved(let savedID, _, _, _, _, _) = saved else { return XCTFail("\(saved)") }
        XCTAssertEqual(savedID, 501)
    }

    func testARefusalOpensNothingAndClearsTheJournal() async throws {
        for (reason, expected) in [("ADOPTION_CAPABILITY_LOCKED", L18TemplateAdoptResult.refused),
                                   ("SOURCE_VERSION_CONFLICT", L18TemplateAdoptResult.invalid)] {
            let router = Router(), wire = Wire()
            source(router)
            router.replies[TemplateAdoptionService.adoptPath] =
                #"{"code":200,"data":{"requestId":"@REQUEST@","sourceVersion":"\#(version)","originalTemplateId":"17","status":"REJECTED","reason":"\#(reason)"}}"#
            let adopter = L18TemplateAdopter(defaults: defaults)
            let result = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver(wire), visit: UUID())
            XCTAssertEqual(result, expected, reason)
            XCTAssertNil(try adopter.journal(owner: 36, sourceID: 17).load(), reason)
            XCTAssertEqual(router.count(TemplateAdoptionService.detailPath), 0, reason)
        }
        // A refusal of the write itself (the server's own words are never shown).
        let router = Router(), wire = Wire()
        source(router)
        router.replies[TemplateAdoptionService.adoptPath] = #"{"code":403,"msg":"forbidden","data":null}"#
        let adopter = L18TemplateAdopter(defaults: defaults)
        let result = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver(wire), visit: UUID())
        XCTAssertEqual(result, .refused)
        XCTAssertEqual(L18TemplateAdopter.refusal("forbidden"), .refused)
    }

    func testNothingStartedIsAFailureThatIsSafeToRetry() async throws {
        let router = Router(), wire = Wire()
        router.silent = [TemplateAdoptionService.sourcePath]
        let adopter = L18TemplateAdopter(defaults: defaults)
        let result = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver(wire), visit: UUID())
        XCTAssertEqual(result, .failed)
        XCTAssertNil(try adopter.journal(owner: 36, sourceID: 17).load())
        XCTAssertEqual(router.count(TemplateAdoptionService.adoptPath), 0)
    }

    func testSignedOutAdoptsNothing() async {
        let router = Router(), wire = Wire()
        source(router); completed(router); detail(router)
        let adopter = L18TemplateAdopter(defaults: defaults)
        let none = await adopter.adopt(sourceID: 17, owner: 0, client: client(router), saver: saver(wire), visit: UUID())
        XCTAssertEqual(none, .signedOut)
        XCTAssertTrue(router.requests.isEmpty)
        // Signed out while the copy was made: the draft is not primed into the visit.
        let late = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver(wire, owner: nil), visit: UUID())
        XCTAssertEqual(late, .signedOut)
        let invalid = await adopter.adopt(sourceID: 0, owner: 36, client: client(router), saver: saver(wire), visit: UUID())
        XCTAssertEqual(invalid, .invalid)
    }

    /// 复制为新模板 of one of my own templates goes the same way: its server id is the source of a new draft.
    func testAnOwnTemplateIsCopiedIntoANewDraft() async {
        let router = Router(), wire = Wire(), saver = saver(wire), visit = UUID()
        source(router, id: 12); completed(router, id: 12, draft: 640); detail(router, draft: 640)
        let adopter = L18TemplateAdopter(defaults: defaults)
        let result = await adopter.adopt(sourceID: 12, owner: 36, client: client(router), saver: saver, visit: visit)
        guard case .loaded(let form, let id) = result else { return XCTFail("\(result)") }
        XCTAssertEqual(id, 640)
        let sourceRead = router.requests.first { router.path($0) == TemplateAdoptionService.sourcePath }
        XCTAssertEqual(sourceRead.flatMap { router.query($0, "originalTemplateId") }, "12")
        _ = await saver.save(form, as: .draft, visit: visit)
        XCTAssertEqual(wire.writes.last?.body["id"], .number(640))
    }
}
