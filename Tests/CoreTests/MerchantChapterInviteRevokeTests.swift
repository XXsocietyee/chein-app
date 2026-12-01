import XCTest
@testable import QuestifyCore

/// G2-wp-money WP-03: `POST /api/merchant/chapter-application/invite/revoke {applicationId, scope}`
/// (MP merchantinfo.js:1676-1690). Off by default: the China production capability keeps this merchant write closed.
@MainActor final class MerchantChapterInviteRevokeTests: XCTestCase {
    private struct DeadTransport: HTTPTransport {
        func send(_ request: URLRequest) async throws -> (Data, Int) { throw APIError.notConfigured }
    }

    func testRequestCarriesApplicationIdAndOptionalMerchantScope() throws {
        let own = try MerchantContentCommand.revokeInvitation(applicationID: 41, scope: nil).request()
        XCTAssertEqual(own.path, "api/merchant/chapter-application/invite/revoke")
        XCTAssertEqual(own.body, .json(["applicationId": .integer(41)]))
        let store = try MerchantContentCommand.revokeInvitation(applicationID: 41, scope: "MERCHANT").request()
        XCTAssertEqual(store.body, .json(["applicationId": .integer(41), "scope": .string("MERCHANT")]))
        XCTAssertThrowsError(try MerchantContentCommand.revokeInvitation(applicationID: 0, scope: nil).request())
        XCTAssertThrowsError(try MerchantContentCommand.revokeInvitation(applicationID: 41, scope: "SELF").request())
        XCTAssertEqual(MerchantContentCommand.revokeInvitation(applicationID: 41, scope: nil).scopeKey, "application:41")
        XCTAssertEqual(MerchantContentCommand.revokeInvitation(applicationID: 41, scope: nil).key, "revokeInvitation")
    }

    func testRevokeIsNotPermittedUntilTheOwnerApprovesIt() throws {
        let session = try MerchantContentSession(accountID: 5, epoch: 1, storageScope: "cn", token: "token")
        let closedByDefault = MerchantContentService(configuration: nil, transport: DeadTransport(), currentSession: { session },
                                                     journal: MerchantContentMemoryPendingStorage())
        XCTAssertFalse(closedByDefault.permits(.revokeInvitation(applicationID: 41, scope: nil)))
        XCTAssertTrue(closedByDefault.permits(.withdraw(applicationID: 41)), "other chapter writes keep their defaults")
        XCTAssertFalse(MerchantContentWriteApproval().chapterInviteRevoke)
        XCTAssertFalse(MerchantContentWriteApproval.closed.chapterInviteRevoke)
    }

    func testCommandRoundTripsThroughThePendingJournalEncoding() throws {
        let command = MerchantContentCommand.revokeInvitation(applicationID: 41, scope: "MERCHANT")
        let data = try JSONEncoder().encode(command)
        XCTAssertEqual(try JSONDecoder().decode(MerchantContentCommand.self, from: data), command)
    }
}
