import Foundation

public enum LoginPasswordWork: Equatable { case sendingCode, saving }

/// The line under the field it belongs to.
public enum LoginPasswordIssue: Equatable {
    case wrongCode, tooSimple, tooLong, codeNotSent, codeTooSoon, dailyLimit, network, refused
    /// The answer to a save never came and the password is not known to be saved. The code may be used up.
    case answerLost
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
    private let onSignInExpired: (String) -> Void
    private let now: () -> Date
    /// Replaced when the page closes; an answer for an older value belongs to a closed page.
    private var page = UUID()
    /// The last status, with the sign-in it was read for: another member's is never used.
    private var known: (status: LoginPasswordStatus, session: AuthChannelSessionSnapshot)?
    /// What the Settings row already read for this sign-in.
    public var knownStatus: LoginPasswordStatus? { known.flatMap { $0.session == session() ? $0.status : nil } }

    public init(service: (any LoginPasswordServing)?, session: @escaping () -> AuthChannelSessionSnapshot,
                token: @escaping () -> String?,
                onSignInExpired: @escaping (String) -> Void = { _ in }, now: @escaping () -> Date = Date.init) {
        self.service = service; self.session = session; self.token = token
        self.onSignInExpired = onSignInExpired; self.now = now
    }

    public var isAvailable: Bool { service != nil }

    /// nil when it cannot be read, the member is signed out or the session changed meanwhile.
    public func status() async -> LoginPasswordStatus? {
        let snapshot = session()
        guard let service, let token = token(), snapshot.accountID != nil else { return nil }
        let reply = await service.status(token: token)
        guard session() == snapshot else { return nil }
        if case .failure(.signInExpired) = reply { onSignInExpired(token) }
        let status = try? reply.get()
        if let status { known = (status, snapshot) }
        return status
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
        guard let service, !state.isWorking, state.outcome == nil else { return }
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
        guard let service, !state.isWorking, state.outcome == nil else { return }
        guard (try? AuthChannelInput.code(code)) != nil else { return end(.wrongCode) }
        if let problem = LoginPasswordRules.problem(password) { return end(problem == .tooLong ? .tooLong : .tooSimple) }
        let snapshot = session()
        guard let token = token(), snapshot.accountID != nil, !snapshot.isBusy else { return end(outcome: .signedOut) }
        let opened = page
        state.work = .saving; state.issue = nil
        onStateChange?()
        let failure = await service.save(code: code, password: password, token: token)
        if failure == .signInExpired { onSignInExpired(token) }
        guard opened == page else { return }
        if failure == .network {
            // The save may have worked and used the code, so it is not sent again: the server is asked once.
            let before = knownStatus?.isSet
            let read = await status()
            guard opened == page else { return }
            guard session() == snapshot else { return end(outcome: .signedOut) }
            return before == false && read?.isSet == true ? end(outcome: .saved) : end(.answerLost)
        }
        if let failure { return fail(failure) }
        if let old = knownStatus {
            known = (LoginPasswordStatus(enabled: old.enabled, available: old.available, isSet: true, phoneMasked: old.phoneMasked), snapshot)
        }
        // This session keeps its token. An answer for another session is not this member's.
        end(outcome: session() == snapshot ? .saved : .signedOut)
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
