import Foundation
import XCTest
#if canImport(QuestifyCore)
import QuestifyCore
#endif
@testable import Questify

/// 我的项目 writes (`CloudB3SessionBridge.installMyProjectMutator`): the HTTP writer answers only while signed in, a lost
/// answer is never a success, and 取消活动 (a refund) stays closed outside China. Dummy tokens and hosts only.
@MainActor final class MyProjectWriterInstallTests: XCTestCase {
    private final class Lost: HTTPTransport {
        var requests: [URLRequest] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            throw URLError(.networkConnectionLost)
        }
    }

    private struct Marker: MyProjectMutating {
        func perform(_ request: MyProjectMutationRequest) async -> MyProjectMutationOutcome { .done }
    }

    func testWriterIsInstalledWhileSignedInAndRemovedWhenSignedOut() {
        let signedIn: MyProjectMutating = MyProjectMutatorInstall.mutator(signedIn: true) { Marker() }
        XCTAssertTrue(signedIn is Marker)
        let signedOut: MyProjectMutating = MyProjectMutatorInstall.mutator(signedIn: false) { Marker() }
        XCTAssertTrue(signedOut is GatedMyProjectMutator)
    }

    func testUnlistWithALostAnswerIsNotASuccess() async throws {
        let transport = Lost()
        let config = try APIConfiguration(baseURL: URL(string: "https://writer.example.test/")!)
        let mutator = MyProjectHTTPMutator(configuration: { config }, transport: transport, tokenProvider: { "writer-test-token" })
        let request: MyProjectMutationRequest = MyProjectMutationBuilder.request(
            for: .toggleOnline(biz: .topic, id: 12, currentlyOnline: true), scope: "")
        let outcome: MyProjectMutationOutcome = await mutator.perform(request)
        XCTAssertEqual(transport.requests.count, 1)
        guard case .failed = outcome else { return XCTFail("a lost answer must not read as done: \(outcome)") }
        // 下架 sends the status the author saw, so the server can refuse a stale toggle.
        XCTAssertEqual(request.path, "/api/topic/update_user_status")
        XCTAssertEqual(request.body["expectedUserStatus"], .int(1))
    }

    func testCancelActivityIsClosedForTheUnitedStates() {
        let host: String = ReviewedAreaSwitch.productionAPIHost
        XCTAssertFalse(MyProjectMutatorInstall.allowsCancelActivity(market: .unitedStates, apiHost: host))
        XCTAssertFalse(MyProjectMutatorInstall.allowsCancelActivity(market: nil, apiHost: host))
        XCTAssertFalse(MyProjectMutatorInstall.cancelOpen(nil))
    }
}
