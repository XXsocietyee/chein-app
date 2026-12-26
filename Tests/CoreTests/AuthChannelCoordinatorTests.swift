import Foundation
import XCTest
@testable import QuestifyCore

/// In-memory, deterministic continuations. These fixtures never send SMS or contact
/// Apple/backend services, and deliberately ignore Task cancellation to test stale work.
@MainActor
private final class ControlledAuthChannelService: AuthChannelServing {
    enum Kind { case sms, phone, apple, current }
    var calls: [Kind] = []
    var sms: [CheckedContinuation<Void, Error>] = []
    var logins: [CheckedContinuation<LoginResult, Error>] = []
    var accounts: [CheckedContinuation<Account, Error>] = []
    var waiters: [(Int, CheckedContinuation<Void, Never>)] = []
    func sendSMSCode(phone: String) async throws {
        try await withCheckedThrowingContinuation { sms.append($0); calls.append(.sms); notify() }
    }
    func loginWithPhone(phone: String, code: String) async throws -> LoginResult {
        try await withCheckedThrowingContinuation { logins.append($0); calls.append(.phone); notify() }
    }
    func loginWithApple(identityToken: String) async throws -> LoginResult {
        try await withCheckedThrowingContinuation { logins.append($0); calls.append(.apple); notify() }
    }
    func currentAccount(token: String) async throws -> Account {
        try await withCheckedThrowingContinuation { accounts.append($0); calls.append(.current); notify() }
    }
    func waitForCalls(_ count: Int) async {
        if calls.count >= count { return }
        await withCheckedContinuation { waiters.append((count, $0)) }
    }
    private func notify() {
        let ready = waiters.filter { calls.count >= $0.0 }
        waiters.removeAll { calls.count >= $0.0 }
        ready.forEach { $0.1.resume() }
    }
}

@MainActor
private final class AuthChannelHost {
    var snapshot = AuthChannelSessionSnapshot(epoch: 1, accountID: nil)
    var commits: [LoginResult] = []
    var shouldFailStorage = false
    var rejectCommit = false
    var now = Date(timeIntervalSince1970: 1_000)
    func coordinator(_ service: (any AuthChannelServing)?, apple: Bool = false) -> AuthChannelCoordinator {
        AuthChannelCoordinator(service: service, appleConfigurationVerified: apple, currentSession: { self.snapshot }, commitLogin: { result, expected in
            guard self.snapshot == expected, !self.rejectCommit else { return false }
            if self.shouldFailStorage { throw CocoaError(.fileWriteUnknown) }
            self.commits.append(result)
            self.snapshot = AuthChannelSessionSnapshot(epoch: self.snapshot.epoch + 1, accountID: result.account.id)
            return true
        }, now: { self.now })
    }
}

@MainActor
final class AuthChannelCoordinatorTests: XCTestCase {
    private func account(_ id: Int = 7, nickname: String = "Verified") throws -> Account {
        try JSONDecoder().decode(Account.self, from: Data("{\"id\":\(id),\"nickname\":\"\(nickname)\"}".utf8))
    }
    private func login(_ id: Int = 7) throws -> LoginResult {
        LoginResult(token: "synthetic-token", account: try account(id, nickname: "Login"))
    }
    func testPhoneReadbackAndAtomicHostCommit() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
        let task = Task { await coordinator.loginWithPhone(phone: "10000000000", code: "123456") }
        await service.waitForCalls(1)
        XCTAssertEqual(coordinator.state.work, .phoneLogin)
        service.logins.removeFirst().resume(returning: try login())
        await service.waitForCalls(2)
        XCTAssertTrue(host.commits.isEmpty)
        service.accounts.removeFirst().resume(returning: try account())
        await task.value
        XCTAssertEqual(host.commits.count, 1)
        XCTAssertEqual(host.commits.first?.account.nickname, "Verified")
        XCTAssertTrue(coordinator.state.signedIn); XCTAssertFalse(coordinator.state.isWorking)
    }
    func testDuplicateLoginAndSMSDuringLoginAreIgnored() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service, apple: true)
        let task = Task { await coordinator.loginWithPhone(phone: "10000000000", code: "123456") }
        await service.waitForCalls(1)
        await coordinator.loginWithPhone(phone: "10000000000", code: "123456")
        await coordinator.sendSMSCode(phone: "10000000000")
        XCTAssertNil(coordinator.beginAppleAuthorization())
        XCTAssertEqual(service.calls.count, 1)
        coordinator.cancel()
        service.logins.removeFirst().resume(returning: try login())
        await task.value
        XCTAssertTrue(host.commits.isEmpty); XCTAssertEqual(service.calls.count, 1)
    }
    func testCancellationThenReentryRejectsOldResponse() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
        let old = Task { await coordinator.loginWithPhone(phone: "10000000000", code: "123456") }
        await service.waitForCalls(1)
        coordinator.cancel()
        let newer = Task { await coordinator.loginWithPhone(phone: "10000000000", code: "654321") }
        await service.waitForCalls(2)
        service.logins.removeFirst().resume(throwing: APIError.unauthorized)
        await old.value
        XCTAssertEqual(coordinator.state.work, .phoneLogin); XCTAssertNil(coordinator.state.issue)
        service.logins.removeFirst().resume(returning: try login())
        await service.waitForCalls(3)
        service.accounts.removeFirst().resume(returning: try account())
        await newer.value
        XCTAssertEqual(host.commits.count, 1)
    }
    func testSessionChangesDuringReadbackPreventCommitAndStaleErrors() async throws {
        for error in [false, true] {
            let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
            let task = Task { await coordinator.loginWithPhone(phone: "10000000000", code: "123456") }
            await service.waitForCalls(1)
            service.logins.removeFirst().resume(returning: try login())
            await service.waitForCalls(2)
            host.snapshot = AuthChannelSessionSnapshot(epoch: 3, accountID: 99)
            if error { service.accounts.removeFirst().resume(throwing: APIError.unauthorized) }
            else { service.accounts.removeFirst().resume(returning: try account()) }
            await task.value
            XCTAssertTrue(host.commits.isEmpty); XCTAssertNil(coordinator.state.issue)
            XCTAssertFalse(coordinator.state.isWorking); XCTAssertEqual(host.snapshot.accountID, 99)
        }
    }
    func testMismatchedCurrentAccountCannotCommit() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
        let task = Task { await coordinator.loginWithPhone(phone: "10000000000", code: "123456") }
        await service.waitForCalls(1)
        service.logins.removeFirst().resume(returning: try login())
        await service.waitForCalls(2)
        service.accounts.removeFirst().resume(returning: try account(8))
        await task.value
        XCTAssertTrue(host.commits.isEmpty); XCTAssertEqual(coordinator.state.issue, .invalidResponse)
    }
    func testCancelledTaskCannotCommitEvenIfTransportCompletes() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
        let task = Task { await coordinator.loginWithPhone(phone: "10000000000", code: "123456") }
        await service.waitForCalls(1)
        task.cancel()
        service.logins.removeFirst().resume(returning: try login())
        await task.value
        XCTAssertTrue(host.commits.isEmpty); XCTAssertEqual(service.calls.count, 1)
        XCTAssertFalse(coordinator.state.isWorking); XCTAssertNil(coordinator.state.issue)
    }
    func testStorageAndCommitRejectionDoNotReportSignedIn() async throws {
        for storageFailure in [true, false] {
            let service = ControlledAuthChannelService(), host = AuthChannelHost()
            host.shouldFailStorage = storageFailure; host.rejectCommit = !storageFailure
            let coordinator = host.coordinator(service)
            let task = Task { await coordinator.loginWithPhone(phone: "10000000000", code: "123456") }
            await service.waitForCalls(1)
            service.logins.removeFirst().resume(returning: try login())
            await service.waitForCalls(2)
            service.accounts.removeFirst().resume(returning: try account())
            await task.value
            XCTAssertFalse(coordinator.state.signedIn); XCTAssertTrue(host.commits.isEmpty)
            XCTAssertEqual(coordinator.state.issue, storageFailure ? .storage : .sessionUnavailable)
        }
    }
    func testSMSDuplicateTapCooldownDismissalAndExplicitResend() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
        let first = Task { await coordinator.sendSMSCode(phone: "10000000000") }
        await service.waitForCalls(1)
        await coordinator.sendSMSCode(phone: "10000000000")
        XCTAssertEqual(service.calls.count, 1); XCTAssertEqual(coordinator.smsCooldownRemaining, 60)
        service.sms.removeFirst().resume()
        await first.value
        XCTAssertTrue(coordinator.state.smsSent)
        coordinator.cancel()
        await coordinator.sendSMSCode(phone: "10000000001")
        XCTAssertEqual(service.calls.count, 1); XCTAssertEqual(coordinator.state.issue, .rateLimited)
        host.now = host.now.addingTimeInterval(60)
        XCTAssertEqual(coordinator.smsCooldownRemaining, 0); XCTAssertEqual(service.calls.count, 1)
        let resend = Task { await coordinator.sendSMSCode(phone: "10000000000") }
        await service.waitForCalls(2)
        service.sms.removeFirst().resume()
        await resend.value
        XCTAssertTrue(coordinator.state.smsSent)
    }
    func testSMSUncertainResponseDoesNotAutoRetryOrClaimSent() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
        let task = Task { await coordinator.sendSMSCode(phone: "10000000000") }
        await service.waitForCalls(1)
        service.sms.removeFirst().resume(throwing: URLError(.timedOut))
        await task.value
        XCTAssertEqual(coordinator.state.issue, .smsOutcomeUnknown); XCTAssertFalse(coordinator.state.smsSent)
        XCTAssertEqual(coordinator.smsCooldownRemaining, 60); XCTAssertEqual(service.calls.count, 1)
    }
    /// The code can arrive although the answer was lost: the page takes it, and only the player's tap sends another.
    func testLostSendAnswerOpensTheCodeStepWithoutASecondText() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
        let first = Task { await coordinator.sendSMSCode(phone: "10000000000") }
        await service.waitForCalls(1)
        service.sms.removeFirst().resume(throwing: URLError(.timedOut))
        await first.value
        XCTAssertTrue(coordinator.state.smsUnconfirmed); XCTAssertFalse(coordinator.state.smsSent)
        coordinator.clearIssue()
        XCTAssertTrue(coordinator.state.smsUnconfirmed); XCTAssertEqual(service.calls.count, 1)
        // A refused second text does not take the first one back.
        host.now = host.now.addingTimeInterval(60)
        let second = Task { await coordinator.sendSMSCode(phone: "10000000000") }
        await service.waitForCalls(2)
        service.sms.removeFirst().resume(throwing: APIError.businessCode(500))
        await second.value
        XCTAssertEqual(coordinator.state.issue, .smsNotSent); XCTAssertTrue(coordinator.state.smsUnconfirmed)
        // Another number starts clean.
        coordinator.resetPhoneFeedback()
        XCTAssertFalse(coordinator.state.smsUnconfirmed)
    }
    func testRefusedSendDoesNotOpenTheCodeStep() async throws {
        for error in [APIError.businessCode(500), APIError.httpStatus(426)] {
            let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
            let task = Task { await coordinator.sendSMSCode(phone: "10000000000") }
            await service.waitForCalls(1)
            service.sms.removeFirst().resume(throwing: error)
            await task.value
            XCTAssertFalse(coordinator.state.smsUnconfirmed); XCTAssertFalse(coordinator.state.smsSent)
        }
    }
    /// Offline: nothing went out, so there is no wait. A lost answer keeps it.
    func testOfflineSendCostsNoWait() async throws {
        for code in [URLError.Code.notConnectedToInternet, .cannotConnectToHost, .networkConnectionLost, .timedOut] {
            let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
            let task = Task { await coordinator.sendSMSCode(phone: "10000000000") }
            await service.waitForCalls(1)
            service.sms.removeFirst().resume(throwing: URLError(code))
            await task.value
            let offline = code == .notConnectedToInternet || code == .cannotConnectToHost
            XCTAssertEqual(coordinator.state.issue, offline ? .network : .smsOutcomeUnknown)
            XCTAssertEqual(coordinator.state.smsUnconfirmed, !offline)
            XCTAssertEqual(coordinator.smsCooldownRemaining, offline ? 0 : 60)
            XCTAssertFalse(coordinator.state.isWorking); XCTAssertEqual(service.calls.count, 1)
        }
    }
    /// QA-436: the server's SMS service refused. The page says the code was not sent and never blames the number.
    func testRefusedSMSSaysTheCodeWasNotSent() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
        let task = Task { await coordinator.sendSMSCode(phone: "10000000000") }
        await service.waitForCalls(1)
        service.sms.removeFirst().resume(throwing: APIError.businessCode(500))
        await task.value
        XCTAssertEqual(coordinator.state.issue, .smsNotSent); XCTAssertFalse(coordinator.state.smsSent)
        XCTAssertEqual(AuthChannelIssue.smsNotSent.localizationKey, "auth.channels.smsNotSent")
        XCTAssertFalse(coordinator.state.issueIsApple); XCTAssertEqual(service.calls.count, 1)
    }
    /// What the server refuses after Sign in with Apple stays under the Apple button, with its reason when there is one.
    func testRefusedAppleExchangeStaysWithApple() async throws {
        let cases: [(Error, AuthChannelIssue)] = [(APIError.businessCode(500), .appleFailed), (AuthChannelError.accountFrozen, .accountFrozen),
                                                  (URLError(.notConnectedToInternet), .network)]
        for (error, expected) in cases {
            let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service, apple: true)
            let attempt = try XCTUnwrap(coordinator.beginAppleAuthorization())
            let task = Task { await coordinator.completeAppleAuthorization(attempt, identityToken: "synthetic.apple.token") }
            await service.waitForCalls(1)
            service.logins.removeFirst().resume(throwing: error)
            await task.value
            XCTAssertEqual(coordinator.state.issue, expected); XCTAssertTrue(coordinator.state.issueIsApple)
            // The next problem is the phone form's own.
            await coordinator.sendSMSCode(phone: "invalid")
            XCTAssertEqual(coordinator.state.issue, .invalidPhone); XCTAssertFalse(coordinator.state.issueIsApple)
        }
    }
    func testCancelledSMSCompletionCannotShowSuccess() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
        let task = Task { await coordinator.sendSMSCode(phone: "10000000000") }
        await service.waitForCalls(1)
        task.cancel()
        service.sms.removeFirst().resume()
        await task.value
        XCTAssertFalse(coordinator.state.smsSent); XCTAssertEqual(coordinator.state.issue, .smsOutcomeUnknown)
        XCTAssertEqual(coordinator.smsCooldownRemaining, 60)
    }
    func testInvalidInputAndUnavailableSessionNeverDispatch() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
        await coordinator.sendSMSCode(phone: "invalid")
        XCTAssertEqual(coordinator.state.issue, .invalidPhone)
        await coordinator.loginWithPhone(phone: "10000000000", code: "")
        XCTAssertEqual(coordinator.state.issue, .invalidCode)
        for snapshot in [AuthChannelSessionSnapshot(epoch: 2, accountID: 7), AuthChannelSessionSnapshot(epoch: 3, accountID: nil, isBusy: true)] {
            host.snapshot = snapshot
            await coordinator.loginWithPhone(phone: "10000000000", code: "123456")
            XCTAssertEqual(coordinator.state.issue, .sessionUnavailable)
        }
        XCTAssertTrue(service.calls.isEmpty)
        let missing = host.coordinator(nil)
        await missing.sendSMSCode(phone: "10000000000")
        XCTAssertEqual(missing.state.issue, .notConfigured)
    }
    func testAppleDefaultsDisabledAndCancellationIsNeutral() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost()
        let disabled = host.coordinator(service)
        XCTAssertNil(disabled.beginAppleAuthorization()); XCTAssertEqual(disabled.state.issue, .appleNotConfigured)
        let enabled = host.coordinator(service, apple: true)
        let attempt = try XCTUnwrap(enabled.beginAppleAuthorization())
        XCTAssertNil(enabled.beginAppleAuthorization())
        enabled.failAppleAuthorization(attempt, issue: .appleIncomplete)
        XCTAssertEqual(enabled.state.issue, .appleIncomplete); XCTAssertFalse(enabled.state.isWorking)
        XCTAssertTrue(service.calls.isEmpty)
    }
    /// QA-343: the sign-in page keeps these off the phone field and the code boxes.
    func testOnlyAppleIssuesAreMarkedAsApple() {
        let apple: [AuthChannelIssue] = [.appleNotConfigured, .appleMissingCredential, .appleIncomplete, .appleFailed]
        for issue in apple { XCTAssertTrue(issue.isApple) }
        let others: [AuthChannelIssue] = [.invalidPhone, .invalidCode, .codeRejected, .rateLimited, .notConfigured, .rejected,
                                          .unauthorized, .network, .smsOutcomeUnknown, .storage, .upgradeRequired]
        for issue in others { XCTAssertFalse(issue.isApple) }
    }
    func testAppleExchangeReadbackAndDuplicateCompletion() async throws {
        let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service, apple: true)
        let attempt = try XCTUnwrap(coordinator.beginAppleAuthorization())
        let task = Task { await coordinator.completeAppleAuthorization(attempt, identityToken: "synthetic.apple.token") }
        await service.waitForCalls(1)
        await coordinator.completeAppleAuthorization(attempt, identityToken: "synthetic.apple.token")
        XCTAssertEqual(service.calls.count, 1)
        service.logins.removeFirst().resume(returning: try login())
        await service.waitForCalls(2)
        service.accounts.removeFirst().resume(returning: try account())
        await task.value
        XCTAssertTrue(coordinator.state.signedIn); XCTAssertEqual(host.commits.count, 1)
    }
    func testLateAppleCallbackAfterDismissalOrSessionChangeNeverExchanges() async throws {
        for dismiss in [true, false] {
            let service = ControlledAuthChannelService(), host = AuthChannelHost(), coordinator = host.coordinator(service, apple: true)
            let attempt = try XCTUnwrap(coordinator.beginAppleAuthorization())
            if dismiss { coordinator.cancel() }
            else { host.snapshot = AuthChannelSessionSnapshot(epoch: 3, accountID: 7) }
            await coordinator.completeAppleAuthorization(attempt, identityToken: "synthetic.apple.token")
            XCTAssertTrue(service.calls.isEmpty); XCTAssertFalse(coordinator.state.isWorking)
        }
    }
}

final class AuthChannelSMSCooldownClockTests: XCTestCase {
    /// The send button's TimelineView passes each tick's date; the countdown must move with it.
    func testCooldownCountsDownFromSuppliedClock() {
        let start = Date(timeIntervalSince1970: 1_000), until = start.addingTimeInterval(60)
        XCTAssertEqual(AuthChannelCoordinator.smsCooldownRemaining(until: until, now: start), 60)
        XCTAssertEqual(AuthChannelCoordinator.smsCooldownRemaining(until: until, now: start.addingTimeInterval(0.5)), 60)
        XCTAssertEqual(AuthChannelCoordinator.smsCooldownRemaining(until: until, now: start.addingTimeInterval(1)), 59)
        XCTAssertEqual(AuthChannelCoordinator.smsCooldownRemaining(until: until, now: start.addingTimeInterval(59.9)), 1)
        XCTAssertEqual(AuthChannelCoordinator.smsCooldownRemaining(until: until, now: until), 0)
        XCTAssertEqual(AuthChannelCoordinator.smsCooldownRemaining(until: until, now: until.addingTimeInterval(30)), 0)
        XCTAssertEqual(AuthChannelCoordinator.smsCooldownRemaining(until: nil, now: start), 0)
    }
}

/// Every step of the phone and the Apple sign-in has a way on and a way back, and only a tap sends a text.
@MainActor private final class SignInPathService: AuthChannelServing {
    var sendError: Error?, loginError: Error?, accountError: Error?
    private(set) var texts = 0, logins = 0, apples = 0
    private func result() throws -> LoginResult {
        if let loginError { throw loginError }
        return LoginResult(token: "synthetic-token", account: Account(id: 7, nickname: "", avatar: "", role: "player", userType: 1, xp: 0, level: 1))
    }
    func sendSMSCode(phone: String) async throws { texts += 1; if let sendError { throw sendError } }
    func loginWithPhone(phone: String, code: String) async throws -> LoginResult { logins += 1; return try result() }
    func loginWithApple(identityToken: String) async throws -> LoginResult { apples += 1; return try result() }
    func currentAccount(token: String) async throws -> Account {
        if let accountError { throw accountError }
        return Account(id: 7, nickname: "", avatar: "", role: "player", userType: 1, xp: 0, level: 1)
    }
}
@MainActor final class SignInPathTests: XCTestCase {
    private let phone = "10000000000"

    func testEveryAnswerToASendHasAWayOnAndBack() async {
        let answers: [Error?] = [nil, URLError(.timedOut), URLError(.notConnectedToInternet), APIError.businessCode(500), APIError.httpStatus(502),
                                 APIError.httpStatus(426), AuthChannelError.rateLimited, AuthChannelError.smsDailyLimit, AuthChannelError.smsRegionUnavailable]
        for answer in answers {
            let service = SignInPathService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
            service.sendError = answer
            await coordinator.sendSMSCode(phone: phone)
            let label = "\(String(describing: answer))"
            XCTAssertTrue(coordinator.canStart, label); XCTAssertEqual(service.texts, 1, label)
            XCTAssertNotEqual(coordinator.state.issue == nil, answer != nil, label)
            // On: the code step, or another text at once or after the wait. Never a text by itself.
            let takesCode = coordinator.state.smsSent || coordinator.state.smsUnconfirmed
            host.now = host.now.addingTimeInterval(60)
            XCTAssertEqual(coordinator.smsCooldownRemaining, 0, label); XCTAssertEqual(service.texts, 1, label)
            if takesCode {
                await coordinator.loginWithPhone(phone: phone, code: "123456")
                XCTAssertTrue(coordinator.state.signedIn, label)
            } else {
                // Back: 更换手机号 leaves no message and no code step behind.
                coordinator.resetPhoneFeedback()
                XCTAssertNil(coordinator.state.issue, label); XCTAssertFalse(coordinator.state.requiresAppUpdate, label)
                service.sendError = nil
                await coordinator.sendSMSCode(phone: phone)
                XCTAssertTrue(coordinator.state.smsSent, label); XCTAssertEqual(service.texts, 2, label)
            }
        }
    }
    func testEveryAnswerToACodeHasAWayOnAndBack() async {
        let answers: [Error] = [AuthChannelError.codeRejected, AuthChannelError.rateLimited, AuthChannelError.accountFrozen, AuthChannelError.accountDeleted,
                                APIError.unauthorized, APIError.businessCode(500), APIError.httpStatus(502), APIError.malformedResponse, URLError(.timedOut)]
        for answer in answers {
            for readFails in [false, true] {
                let service = SignInPathService(), host = AuthChannelHost(), coordinator = host.coordinator(service)
                await coordinator.sendSMSCode(phone: phone)
                if readFails { service.accountError = answer } else { service.loginError = answer }
                await coordinator.loginWithPhone(phone: phone, code: "123456")
                let label = "\(answer) \(readFails)"
                XCTAssertNotNil(coordinator.state.issue, label); XCTAssertTrue(coordinator.canStart, label); XCTAssertTrue(host.commits.isEmpty, label)
                // On: a new entry clears the message, the code step stays, the next code signs in.
                coordinator.clearIssue()
                XCTAssertNil(coordinator.state.issue, label); XCTAssertTrue(coordinator.state.smsSent, label)
                service.loginError = nil; service.accountError = nil
                await coordinator.loginWithPhone(phone: phone, code: "654321")
                XCTAssertTrue(coordinator.state.signedIn, label); XCTAssertEqual(service.texts, 1, label)
                // Back: leaving the page ends the step.
                coordinator.cancel()
                XCTAssertFalse(coordinator.state.smsSent, label); XCTAssertFalse(coordinator.state.isWorking, label)
            }
        }
    }
    func testEveryEndOfAppleSignInHasAWayOnAndBack() async throws {
        let sheet: [AuthChannelIssue] = [.appleIncomplete, .appleFailed, .appleMissingCredential]
        let answers: [Error] = [APIError.businessCode(500), APIError.httpStatus(502), AuthChannelError.accountFrozen, URLError(.notConnectedToInternet), CancellationError()]
        for step in 0..<(sheet.count + answers.count) {
            let service = SignInPathService(), host = AuthChannelHost(), coordinator = host.coordinator(service, apple: true)
            let attempt = try XCTUnwrap(coordinator.beginAppleAuthorization())
            if step < sheet.count {
                coordinator.failAppleAuthorization(attempt, issue: sheet[step])
            } else {
                service.loginError = answers[step - sheet.count]
                await coordinator.completeAppleAuthorization(attempt, identityToken: "synthetic.apple.token")
            }
            XCTAssertTrue(coordinator.canStart, "\(step)"); XCTAssertFalse(coordinator.state.signedIn, "\(step)")
            // Back: the phone form works and does not show Apple's message.
            await coordinator.sendSMSCode(phone: phone)
            XCTAssertTrue(coordinator.state.smsSent, "\(step)"); XCTAssertFalse(coordinator.state.issueIsApple, "\(step)")
            // On: Apple again.
            service.loginError = nil
            let next = try XCTUnwrap(coordinator.beginAppleAuthorization())
            await coordinator.completeAppleAuthorization(next, identityToken: "synthetic.apple.token")
            XCTAssertTrue(coordinator.state.signedIn, "\(step)")
        }
    }
}
