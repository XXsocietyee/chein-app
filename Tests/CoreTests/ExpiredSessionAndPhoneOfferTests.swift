import Foundation
import XCTest
@testable import QuestifyCore

final class ExpiredPageHoldTests: XCTestCase {
    func testPageKeepsItsRevisionThroughExpiryAndTheSameAccountsSignIn() {
        var hold = ExpiredPageHold()
        XCTAssertEqual(hold.pageRevision(current: 4), 4); XCTAssertFalse(hold.isHeld)
        hold.sessionExpired(accountID: 7, current: 4)
        // Guest, then login attempts, then the new session: the epoch moves, the page does not.
        for epoch in [5, 6, 7] as [UInt64] { XCTAssertEqual(hold.pageRevision(current: epoch), 4) }
        hold.signedIn(accountID: 7)
        XCTAssertEqual(hold.pageRevision(current: 8), 4)
        hold.sessionExpired(accountID: 7, current: 8)
        XCTAssertEqual(hold.pageRevision(current: 9), 4, "a second expiry keeps the page that is still open")
    }

    func testAnotherAccountOrADeliberateSignOutRebuildsThePage() {
        var hold = ExpiredPageHold()
        hold.sessionExpired(accountID: 7, current: 4)
        hold.signedIn(accountID: 8)
        XCTAssertFalse(hold.isHeld); XCTAssertEqual(hold.pageRevision(current: 6), 6)
        hold.sessionExpired(accountID: 8, current: 6)
        XCTAssertEqual(hold.pageRevision(current: 7), 6)
        hold.release()
        XCTAssertEqual(hold.pageRevision(current: 8), 8)
        hold.sessionExpired(accountID: nil, current: 8)
        XCTAssertFalse(hold.isHeld, "a guest has no session to expire")
    }
}

/// 401 is the only answer that ends a session; a refusal (403) or a server failure is not.
final class SessionEndingStatusTests: XCTestCase {
    func testRegistrationPay() {
        func outcome(_ status: Int) -> RegistrationPayOutcome { RegistrationPayService.decode(Data("{}".utf8), status: status, registrationID: 1) }
        XCTAssertEqual(outcome(401), .unauthorized)
        for status in [403, 500, 502, 503, 504] { XCTAssertNotEqual(outcome(status), .unauthorized, "\(status)") }
    }

    func testPayoutReceiver() {
        func issue(_ status: Int) -> PayoutReceiverIssue? {
            do { _ = try PayoutReceiverService.payload(Data("{}".utf8), status: status); return nil } catch { return error as? PayoutReceiverIssue }
        }
        XCTAssertEqual(issue(401), .unauthorized)
        XCTAssertEqual(issue(403), .rejected(code: nil, message: nil))
        for status in [500, 503] { XCTAssertEqual(issue(status), .network) }
    }
}

final class PhoneSignInOfferTests: XCTestCase {
    private func offer(_ storefront: RegionalMarket?, _ deployment: RegionalMarket?, intl: Bool) -> PhoneCountryCode? {
        PhoneSignInOffer.country(storefront: storefront, deployment: deployment, internationalPhone: intl)
    }

    func testUnitedStatesOffersPlusOneOnlyWithTheCapability() {
        // The shipped US storefront runs on the China deployment.
        for deployment in [RegionalMarket.china, .unitedStates, nil] {
            XCTAssertNil(offer(.unitedStates, deployment, intl: false), "never a +86 form")
            XCTAssertEqual(offer(.unitedStates, deployment, intl: true), .unitedStates)
        }
        XCTAssertNil(offer(nil, .unitedStates, intl: false))
    }

    func testChinaKeepsPlus86() {
        for intl in [false, true] {
            XCTAssertEqual(offer(.china, .china, intl: intl), .china)
            XCTAssertEqual(offer(nil, .china, intl: intl), .china)
        }
        XCTAssertNil(offer(.china, .unitedStates, intl: false))
        XCTAssertNil(offer(nil, nil, intl: false))
    }
}
