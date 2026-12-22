import Foundation

public enum LoginPasswordWork: Equatable { case sendingCode, saving }

/// The line under the field it belongs to.
public enum LoginPasswordIssue: Equatable {
    case wrongCode, tooSimple, tooLong, codeNotSent, codeTooSoon, dailyLimit, network, refused, storage
}

/// How the page ends.
public enum LoginPasswordOutcome: Equatable {
    case saved
    /// The server no longer offers it to this member: hide the row.
    case unavailable
    /// The sign-in is over; the app's own expiry notice takes over.
    case signedOut
}

public struct LoginPasswordState: Equatable {
    public fileprivate(set) var work: LoginPasswordWork?
    public fileprivate(set) var issue: LoginPasswordIssue?
    public fileprivate(set) var outcome: LoginPasswordOutcome?
    public fileprivate(set) var codeSent = false
    public fileprivate(set) var nextCodeAllowedAt: Date?
    public var isWorking: Bool { work != nil }
}

/// Settings → password: the code to the member's own number, then the new password. One instance per app session, so closing
/// and opening the page again cannot skip the 60-second wait. The password is only passed through; no property holds it.
@MainActor
public final class LoginPasswordFlow {
    public private(set) var state = LoginPasswordState()
    public var onStateChange: (() -> Void)?
    public static let resendSeconds: TimeInterval = 60

    private let service: (any LoginPasswordServing)?
    private let session: () -> AuthChannelSessionSnapshot
    private let token: () -> String?
    private let account: () -> Account?
    /// Saves a replaced token the way sign-in does. False when the session changed meanwhile; throws when it cannot be stored.
    private let commit: (LoginResult, AuthChannelSessionSnapshot) throws -> Bool
    private let onSignInExpired: (String) -> Void
    private let now: () -> Date
    /// Replaced when the page closes; an answer for an older value belongs to a closed page.
    private var page = UUID()
    /// The set request is out and its answer may replace the token, so an unrelated 401 must wait for it.
    public private(set) var holdsCredential = false

    public init(service: (any LoginPasswordServing)?, session: @escaping () -> AuthChannelSessionSnapshot,
                token: @escaping () -> String?, account: @escaping () -> Account?,
                commit: @escaping (LoginResult, AuthChannelSessionSnapshot) throws -> Bool,
                onSignInExpired: @escaping (String) -> Void = { _ in }, now: @escaping () -> Date = Date.init) {
        self.service = service; self.session = session; self.token = token; self.account = account
        self.commit = commit; self.onSignInExpired = onSignInExpired; self.now = now
    }

    public var isAvailable: Bool { service != nil }

    /// nil when it cannot be read, the member is signed out or the session changed meanwhile.
    public func status() async -> LoginPasswordStatus? {
        let snapshot = session()
        guard let service, let token = token(), snapshot.accountID != nil else { return nil }
        let reply = await service.status(token: token)
        guard session() == snapshot else { return nil }
        if case .failure(.signInExpired) = reply { onSignInExpired(token) }
        return try? reply.get()
    }

    public func open() { reset() }
    public func close() { reset() }
    private func reset() {
        page = UUID()
        var next = LoginPasswordState()
        next.nextCodeAllowedAt = state.nextCodeAllowedAt
        state = next
        onStateChange?()
    }

    public func edited() {
        guard !state.isWorking, state.issue != nil else { return }
        state.issue = nil
        onStateChange?()
    }
    public func resendRemaining(at date: Date) -> Int {
        AuthChannelCoordinator.smsCooldownRemaining(until: state.nextCodeAllowedAt, now: date)
    }

    public func sendCode() async {
        guard let service, !state.isWorking, !holdsCredential, state.outcome == nil else { return }
        guard resendRemaining(at: now()) == 0 else { return end(.codeTooSoon) }
        guard let token = token(), session().accountID != nil else { return end(outcome: .signedOut) }
        let opened = page
        state.work = .sendingCode; state.issue = nil; state.codeSent = false
        // Before the request: a lost answer does not prove that no SMS went out.
        state.nextCodeAllowedAt = now().addingTimeInterval(Self.resendSeconds)
        onStateChange?()
        let failure = await service.sendCode(token: token)
        if failure == .signInExpired { onSignInExpired(token) }
        // Nothing left the device, so the person can try again at once.
        if failure == .unreachable { state.nextCodeAllowedAt = nil }
        guard opened == page else { return }
        if let failure { return fail(failure) }
        state.work = nil; state.codeSent = true
        onStateChange?()
    }

    public func save(code: String, password: String) async {
        guard let service, !state.isWorking, !holdsCredential, state.outcome == nil else { return }
        guard (try? AuthChannelInput.code(code)) != nil else { return end(.wrongCode) }
        if let problem = LoginPasswordRules.problem(password) { return end(problem == .tooLong ? .tooLong : .tooSimple) }
        let snapshot = session()
        guard let token = token(), let member = account(), snapshot.accountID == member.id, !snapshot.isBusy else { return end(outcome: .signedOut) }
        let opened = page
        state.work = .saving; state.issue = nil
        onStateChange?()
        holdsCredential = true
        let reply = await service.save(code: code, password: password, token: token)
        holdsCredential = false
        switch reply {
        case .success(let replaced):
            // A replaced token is saved even when the page is gone: the old one is dead.
            let kept: Result<Bool, Error> = Result {
                guard let replaced else { return session() == snapshot }
                return try commit(LoginResult(token: replaced, account: member), snapshot)
            }
            guard opened == page else { return }
            switch kept {
            case .success(true): end(outcome: .saved)
            case .success(false): end(outcome: .signedOut)
            case .failure: end(.storage)
            }
        case .failure(let failure):
            if failure == .signInExpired { onSignInExpired(token) }
            guard opened == page else { return }
            fail(failure)
        }
    }

    private func fail(_ failure: LoginPasswordFailure) {
        switch failure {
        case .wrongCode: end(.wrongCode)
        case .invalidPassword: end(.tooSimple)
        case .phoneRequired, .disabled: end(outcome: .unavailable)
        case .signInExpired: end(outcome: .signedOut)
        case .codeNotSent: end(.codeNotSent)
        case .codeTooSoon: end(.codeTooSoon)
        case .dailyLimit: end(.dailyLimit)
        case .unreachable, .network: end(.network)
        case .refused: end(.refused)
        }
    }
    private func end(_ issue: LoginPasswordIssue? = nil, outcome: LoginPasswordOutcome? = nil) {
        state.work = nil; state.issue = issue; state.outcome = outcome
        onStateChange?()
    }
}
