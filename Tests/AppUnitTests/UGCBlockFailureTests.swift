import XCTest
@testable import Questify

/// A block or unblock counts as done only after the server confirms it; a refused one keeps the previous state.
@MainActor final class UGCBlockFailureTests: XCTestCase {
    private final class Service: UGCContentSafetyServing, @unchecked Sendable {
        var error: Error?
        func fetchCapabilities(token: String) async throws -> UGCContentSafetyCapabilities {
            UGCContentSafetyCapabilities(policyVersion: UGCReportReasonOption.fallbackPolicyVersion,
                                         reasons: UGCReportReasonOption.fallbackTaxonomy)
        }
        func submitReport(target: UGCSafetyReportTarget, reason: UGCReportReasonOption, details: String,
                          policyVersion: String, token: String) async throws -> String? { nil }
        func blockUser(targetMemberID: Int, token: String) async throws { if let error { throw error } }
        func unblockUser(targetMemberID: Int, token: String) async throws { if let error { throw error } }
        func fetchBlockedMemberIDs(cursor: Int64, token: String) async throws -> [Int] { [] }
        func precheckContent(text: String, scene: String, token: String) async throws -> UGCPrecheckResult {
            UGCPrecheckResult(allowed: true, message: nil)
        }
    }

    private func context(_ service: Service, token: String? = "unit-token") throws -> UGCSafetyContext {
        let suite = "ugc-block-failure-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return UGCSafetyContext(blockedStore: UGCBlockedUsersStore(defaults: defaults), serviceProvider: { service },
                                tokenProvider: { token }, accountIDProvider: { 7 }, realmProvider: { "unit" })
    }

    private func send(unblock: Bool, _ safety: UGCSafetyContext?) async -> UGCBlockFailure? {
        await UGCBlockFailure.send(unblock: unblock, safety: safety, memberID: 42, authorName: "Lin", clubID: nil)
    }

    func testRefusedBlockLeavesThePersonVisibleAndARetryCanSucceed() async throws {
        let service = Service()
        let safety = try context(service)
        service.error = UGCContentSafetyError.serverRejected(nil)
        let refused = await send(unblock: false, safety)
        XCTAssertEqual(refused, UGCBlockFailure(unblock: false, signedOut: false))
        XCTAssertFalse(safety.isBlocked(memberID: 42, authorName: "Lin"))

        service.error = nil
        let retried = await send(unblock: false, safety)
        XCTAssertNil(retried)
        XCTAssertTrue(safety.isBlocked(memberID: 42))
    }

    func testRefusedUnblockKeepsThePersonBlocked() async throws {
        let service = Service()
        let safety = try context(service)
        let blocked = await send(unblock: false, safety)
        XCTAssertNil(blocked)

        service.error = URLError(.notConnectedToInternet)
        let refused = await send(unblock: true, safety)
        XCTAssertEqual(refused, UGCBlockFailure(unblock: true, signedOut: false))
        XCTAssertTrue(safety.isBlocked(memberID: 42))

        service.error = nil
        let retried = await send(unblock: true, safety)
        XCTAssertNil(retried)
        XCTAssertFalse(safety.isBlocked(memberID: 42, authorName: "Lin"))
    }

    func testMissingContextOrTokenAsksToSignIn() async throws {
        let missing = await send(unblock: true, nil)
        XCTAssertEqual(missing, UGCBlockFailure(unblock: true, signedOut: true))
        let safety = try context(Service(), token: nil)
        let signedOut = await send(unblock: false, safety)
        XCTAssertEqual(signedOut, UGCBlockFailure(unblock: false, signedOut: true))
        XCTAssertFalse(safety.isBlocked(memberID: 42))
    }
}
