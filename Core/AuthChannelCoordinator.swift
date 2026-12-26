import Foundation

/// A non-secret snapshot. Epoch must advance for bootstrap/login/logout/expiration,
/// including same-account relogin. isBusy describes other session-changing operations.
public struct AuthChannelSessionSnapshot: Equatable {
    public let epoch: UInt64
    public let accountID: Int?
    public let isBusy: Bool
    public init(epoch: UInt64, accountID: Int?, isBusy: Bool = false) {
        self.epoch = epoch; self.accountID = accountID; self.isBusy = isBusy
    }
}

public enum AuthChannelWork: Equatable { case sendingSMS, phoneLogin, passwordLogin, appleAuthorization, appleExchange }
public enum AuthChannelIssue: Equatable {
    case invalidPhone, invalidCode, rateLimited, notConfigured, sessionUnavailable
    /// The server refused the code (wrong or expired), distinct from a malformed local entry.
    case codeRejected
    case smsDailyLimit, smsRegionUnavailable
    /// The server refused to send the code (its SMS service failed). The number is not at fault (QA-436).
    case smsNotSent
    /// Phone number and password. `passwordLocked`: the wait is `state.passwordLockedUntil`.
    case passwordIncorrect, passwordLocked, passwordUnavailable, accountFrozen, accountDeleted
    case invalidResponse, rejected, unauthorized, network, smsOutcomeUnknown, storage, upgradeRequired
    case appleNotConfigured, appleMissingCredential, appleIncomplete, appleFailed
    /// Comes from Sign in with Apple, so it says nothing about the phone number or the code (QA-343).
    public var isApple: Bool {
        switch self {
        case .appleNotConfigured, .appleMissingCredential, .appleIncomplete, .appleFailed: return true
        default: return false
        }
    }
    public var localizationKey: String {
        switch self {
        case .invalidPhone: return "auth.channels.invalidPhone"
        case .invalidCode: return "auth.channels.invalidCode"
        case .codeRejected: return "auth.channels.codeRejected"
        case .rateLimited: return "auth.channels.rateLimited"
        case .smsDailyLimit: return "auth.channels.smsDailyLimit"
        case .smsRegionUnavailable: return "auth.channels.smsRegionUnavailable"
        case .smsNotSent: return "auth.channels.smsNotSent"
        case .passwordIncorrect: return "auth.password.incorrect"
        case .passwordLocked: return "auth.password.locked"
        case .passwordUnavailable: return "auth.password.unavailable"
        case .accountFrozen: return "auth.password.accountFrozen"
        case .accountDeleted: return "auth.password.accountDeleted"
        case .notConfigured: return "auth.notConfigured"
        case .sessionUnavailable: return "auth.channels.sessionUnavailable"
        case .invalidResponse: return "auth.invalidResponse"
        case .rejected: return "auth.channels.rejected"
        case .unauthorized: return "auth.loginRejected"
        case .upgradeRequired: return "auth.channels.upgradeRequired"
        case .network: return "auth.networkError"
        case .smsOutcomeUnknown: return "auth.channels.smsOutcomeUnknown"
        case .storage: return "auth.storageError"
        case .appleNotConfigured: return "auth.channels.appleNotConfigured"
        case .appleMissingCredential: return "auth.channels.appleMissingCredential"
        case .appleIncomplete: return "auth.channels.appleIncomplete"
        case .appleFailed: return "auth.channels.appleFailed"
        }
    }
}

public struct AuthChannelState: Equatable {
    public fileprivate(set) var work: AuthChannelWork?
    public fileprivate(set) var issue: AuthChannelIssue? { didSet { issueFollowsApple = false } }
    /// `issue` ended a Sign in with Apple. Every new issue clears it.
    fileprivate var issueFollowsApple = false
    /// The issue belongs under the Apple button, not on the phone number or the code (QA-343).
    public var issueIsApple: Bool { issue != nil && (issueFollowsApple || issue?.isApple == true) }
    /// Presentation only: never changes session authority or SMS outcome/cooldown.
    public fileprivate(set) var requiresAppUpdate = false
    public fileprivate(set) var smsSent = false
    /// The send ended without an answer: a code may be on its way, so the page takes one and never says it was sent.
    public fileprivate(set) var smsUnconfirmed = false
    public fileprivate(set) var signedIn = false
    /// Non-secret cooldown timestamp. No automatic resend is triggered when it expires.
    public fileprivate(set) var nextSMSAllowedAt: Date?
    /// `PASSWORD_LOCKED` for the number in the form. The code sign-in stays open.
    public fileprivate(set) var passwordLockedUntil: Date?
    /// The server answered `PASSWORD_SIGN_IN_DISABLED`: the page goes back to the code and hides the choice.
    public fileprivate(set) var passwordDisabled = false
    public var isWorking: Bool { work != nil }
}

/// Opaque operation identity, not an Apple credential. Rejects late or duplicate callbacks.
public struct AuthChannelAppleAttempt: Equatable {
    fileprivate let id: UUID
    fileprivate let snapshot: AuthChannelSessionSnapshot
}

/// Captured synchronously at the phone button, before its asynchronous task is queued.
/// This is only an operation fence, not a credential, capability or server authorization.
public struct AuthChannelQueuedIntent: Equatable {
    fileprivate let generation: UUID
    fileprivate let snapshot: AuthChannelSessionSnapshot
    fileprivate let work: AuthChannelWork
}

/// A form lifetime, independent of the session epoch and the per-operation generation.
/// Replaced forms cannot cancel or start work on behalf of the current presentation.
public struct AuthChannelPresentation: Equatable {
    fileprivate let id: UUID
}

/// The owner keeps one coordinator across sheet openings so dismissal cannot bypass its
/// conservative 60-second SMS cooldown. Only the host session writes Keychain/account.
@MainActor
public final class AuthChannelCoordinator {
    public private(set) var state = AuthChannelState()
    public var onStateChange: (() -> Void)?
    public let appleConfigurationVerified: Bool
    public var isConfigured: Bool { service != nil }
    private let service: (any AuthChannelServing)?
    private let currentSession: () -> AuthChannelSessionSnapshot
    private let commitLogin: (LoginResult, AuthChannelSessionSnapshot) throws -> Bool
    private let now: () -> Date
    private var generation = UUID()
    private var presentation: AuthChannelPresentation?
    private var appleAttempt: AuthChannelAppleAttempt?
    /// The rawNonce fetched for `appleAttempt` (its SHA-256 is in `request.nonce`). Dropped with the attempt.
    private var appleRawNonce: String?
    /// Outlives a closed form, like the SMS wait. In memory only.
    private var passwordLock: (phone: String, until: Date)?

    public init(service: (any AuthChannelServing)?, appleConfigurationVerified: Bool = false,
                appleSignInApproved: Bool? = nil,
                currentSession: @escaping () -> AuthChannelSessionSnapshot,
                commitLogin: @escaping (LoginResult, AuthChannelSessionSnapshot) throws -> Bool,
                now: @escaping () -> Date = Date.init) {
        self.service = service; self.appleConfigurationVerified = appleSignInApproved ?? appleConfigurationVerified
        self.currentSession = currentSession; self.commitLogin = commitLogin; self.now = now
    }
    /// Claim only when a new form model is constructed, not on each view body update.
    /// A replacement retires old work, but never resets the coordinator-wide SMS cooldown.
    public func beginPresentation() -> AuthChannelPresentation {
        let value = AuthChannelPresentation(id: UUID())
        presentation = value
        cancel()
        return value
    }
    public func ownsPresentation(_ value: AuthChannelPresentation) -> Bool {
        presentation == value
    }
    /// Repeated cleanup from an old sheet must not cancel a newer form's queued/in-flight work.
    /// Keep the current lease so clear-and-reenter on the same model stays supported.
    public func cancel(presentation value: AuthChannelPresentation) {
        guard ownsPresentation(value) else { return }
        cancel()
    }
    public var canStart: Bool {
        let snapshot = currentSession()
        return isConfigured && !state.isWorking && !state.signedIn && snapshot.accountID == nil && !snapshot.isBusy
    }
    /// Capture the original session/cancellation generation before yielding to a Task.
    /// A close, logout, replacement login or another consumed intent retires this intent.
    public func captureIntent(for work: AuthChannelWork) -> AuthChannelQueuedIntent? {
        guard work == .sendingSMS || work == .phoneLogin || work == .passwordLogin, canStart, !Task.isCancelled else { return nil }
        return AuthChannelQueuedIntent(generation: generation, snapshot: currentSession(), work: work)
    }
    private func consume(_ intent: AuthChannelQueuedIntent, for work: AuthChannelWork) -> Bool {
        guard intent.work == work, !Task.isCancelled, canStart,
              isCurrent(intent.generation, intent.snapshot) else { return false }
        // One-shot even when validation subsequently rejects the supplied input.
        generation = UUID()
        return true
    }
    public func sendSMSCode(phone: String, intent: AuthChannelQueuedIntent) async {
        guard consume(intent, for: .sendingSMS) else { return }
        await sendSMSCode(phone: phone)
    }
    public func loginWithPhone(phone: String, code: String, intent: AuthChannelQueuedIntent) async {
        guard consume(intent, for: .phoneLogin) else { return }
        await loginWithPhone(phone: phone, code: code)
    }
    public func loginWithPassword(phone: String, password: String, intent: AuthChannelQueuedIntent) async {
        guard consume(intent, for: .passwordLogin) else { return }
        await loginWithPassword(phone: phone, password: password)
    }
    public var smsCooldownRemaining: Int { Self.smsCooldownRemaining(until: state.nextSMSAllowedAt, now: now()) }
    /// Whole seconds left before a resend, from a caller-supplied clock (a view's TimelineView tick).
    public nonisolated static func smsCooldownRemaining(until date: Date?, now: Date) -> Int {
        guard let date else { return 0 }
        let left = date.timeIntervalSince(now)
        guard left.isFinite, left > 0 else { return 0 }
        return Int(ceil(left))
    }
    private func publish() { onStateChange?() }
    private func reject(_ issue: AuthChannelIssue) { state.issue = issue; publish() }
    private func begin(_ work: AuthChannelWork) -> (UUID, AuthChannelSessionSnapshot)? {
        guard !state.isWorking else { return nil }
        guard !Task.isCancelled else { return nil }
        guard service != nil else { reject(.notConfigured); return nil }
        let snapshot = currentSession()
        guard snapshot.accountID == nil, !snapshot.isBusy, !state.signedIn else {
            reject(.sessionUnavailable); return nil
        }
        generation = UUID(); state.work = work; state.issue = nil; state.requiresAppUpdate = false; publish()
        return (generation, snapshot)
    }
    private func isCurrent(_ id: UUID, _ snapshot: AuthChannelSessionSnapshot) -> Bool {
        generation == id && currentSession() == snapshot
    }
    private func finish(_ id: UUID) {
        guard generation == id else { return }
        state.work = nil; appleAttempt = nil; appleRawNonce = nil; publish()
    }
    private func issue(for error: Error, sms: Bool = false) -> AuthChannelIssue? {
        if error is CancellationError || (error as? URLError)?.code == .cancelled {
            return sms ? .smsOutcomeUnknown : nil
        }
        if let error = error as? AuthChannelError {
            switch error {
            case .invalidPhone: return .invalidPhone
            case .invalidCode: return .invalidCode
            case .codeRejected: return .codeRejected
            case .invalidAppleCredential: return .appleMissingCredential
            case .rateLimited: return .rateLimited
            case .smsDailyLimit: return .smsDailyLimit
            case .smsRegionUnavailable: return .smsRegionUnavailable
            case .passwordIncorrect: return .passwordIncorrect
            case .passwordLocked: return .passwordLocked
            case .passwordSignInDisabled, .passwordSignInUnavailable: return .passwordUnavailable
            case .accountFrozen: return .accountFrozen
            case .accountDeleted: return .accountDeleted
            }
        }
        if let error = error as? APIError {
            switch error {
            case .notConfigured, .invalidConfiguration: return .notConfigured
            case .unauthorized: return .unauthorized
            case .malformedResponse: return sms ? .smsOutcomeUnknown : .invalidResponse
            case .businessCode: return sms ? .smsNotSent : .rejected
            case .httpStatus(426):
                state.requiresAppUpdate = true
                return sms ? .smsOutcomeUnknown : .upgradeRequired
            case .httpStatus: return sms ? .smsOutcomeUnknown : .network
            case .invalidRequest: return .invalidResponse
            }
        }
        return sms ? .smsOutcomeUnknown : .network
    }
    /// Exactly one request; cooldown starts BEFORE dispatch because a lost response does
    /// not prove the SMS was not sent. Only a request that never left the phone gives it back. It also covers all numbers, not a per-number cache.
    public func sendSMSCode(phone: String) async {
        guard !state.isWorking else { return }
        let normalized: String
        do { normalized = try AuthChannelInput.phone(phone) }
        catch { reject(.invalidPhone); return }
        guard smsCooldownRemaining == 0 else { reject(.rateLimited); return }
        guard let (id, snapshot) = begin(.sendingSMS), let service else { return }
        // A later refusal does not take back an earlier text to the same number that got no answer.
        let earlierUnconfirmed = state.smsUnconfirmed
        state.smsSent = false
        state.smsUnconfirmed = false
        state.nextSMSAllowedAt = now().addingTimeInterval(60)
        publish()
        defer { finish(id) }
        do {
            try await service.sendSMSCode(phone: normalized)
            guard isCurrent(id, snapshot) else { return }
            if Task.isCancelled { state.issue = .smsOutcomeUnknown; state.smsUnconfirmed = true; return }
            state.smsSent = true
        } catch {
            guard isCurrent(id, snapshot) else { return }
            if OfflineIdempotentWriteQueue.isPreSendUnreachable(error) {
                // The request never left the phone: nothing was sent, so the next tap need not wait.
                state.issue = .network; state.smsUnconfirmed = earlierUnconfirmed; state.nextSMSAllowedAt = nil
                return
            }
            state.issue = issue(for: error, sms: true)
            // 426: the server refused this app version, so no code comes.
            state.smsUnconfirmed = earlierUnconfirmed || (state.issue == .smsOutcomeUnknown && !state.requiresAppUpdate)
        }
    }
    public func loginWithPhone(phone: String, code: String) async {
        guard !state.isWorking else { return }
        let normalizedPhone: String, normalizedCode: String
        do {
            normalizedPhone = try AuthChannelInput.phone(phone)
            normalizedCode = try AuthChannelInput.code(code)
        } catch { reject(issue(for: error) ?? .invalidCode); return }
        guard let (id, snapshot) = begin(.phoneLogin), let service else { return }
        defer { finish(id) }
        do {
            let result = try await service.loginWithPhone(phone: normalizedPhone, code: normalizedCode)
            try await validateAndCommit(result, id: id, snapshot: snapshot, service: service)
        } catch {
            guard isCurrent(id, snapshot) else { return }
            state.issue = issue(for: error)
        }
    }
    /// The code sign-in's path with a password: same gate, same account check, same commit. One request, no retry.
    public func loginWithPassword(phone: String, password: String) async {
        guard !state.isWorking else { return }
        guard let number = try? AccountPhoneLinkService.mainlandPhone(phone) else { reject(.invalidPhone); return }
        // The server answers a malformed password with the same "incorrect", so it need not be sent.
        guard LoginPasswordRules.canSend(password) else { reject(.passwordIncorrect); return }
        if let lock = passwordLock, lock.phone == number, lock.until > now() {
            state.passwordLockedUntil = lock.until
            reject(.passwordLocked); return
        }
        guard let (id, snapshot) = begin(.passwordLogin), let service else { return }
        state.passwordLockedUntil = nil
        defer { finish(id) }
        do {
            let result = try await service.loginWithPassword(phone: number, password: password)
            try await validateAndCommit(result, id: id, snapshot: snapshot, service: service)
            if state.signedIn { passwordLock = nil }
        } catch {
            // The lock is the server's whether or not this form is still open.
            if case .passwordLocked(let seconds)? = error as? AuthChannelError {
                passwordLock = (number, now().addingTimeInterval(TimeInterval(seconds)))
            }
            guard isCurrent(id, snapshot) else { return }
            state.issue = issue(for: error)
            if state.issue == .passwordLocked { state.passwordLockedUntil = passwordLock?.until }
            if error as? AuthChannelError == .passwordSignInDisabled { state.passwordDisabled = true }
        }
    }
    /// Whole minutes left, rounded up; 0 when the wait is over.
    public nonisolated static func passwordLockMinutes(until date: Date?, now: Date) -> Int {
        let seconds = smsCooldownRemaining(until: date, now: now)
        return seconds / 60 + (seconds % 60 > 0 ? 1 : 0)
    }
    /// Called synchronously BEFORE launching the native Apple sheet, only on a user tap.
    public func beginAppleAuthorization() -> AuthChannelAppleAttempt? {
        guard !state.isWorking else { return nil }
        guard appleConfigurationVerified else { reject(.appleNotConfigured); return nil }
        guard let (id, snapshot) = begin(.appleAuthorization) else { return nil }
        let attempt = AuthChannelAppleAttempt(id: id, snapshot: snapshot)
        appleAttempt = attempt
        return attempt
    }
    /// Fetches the backend rawNonce for this attempt before the native sheet opens. nil (old backend, refused route,
    /// network) means the sheet opens without a nonce; the backend's shadow mode still accepts that sign-in.
    public func prepareAppleNonce(_ attempt: AuthChannelAppleAttempt) async -> String? {
        guard appleAttempt == attempt, state.work == .appleAuthorization, let service else { return nil }
        let raw = await service.appleLoginNonce()
        guard appleAttempt == attempt, state.work == .appleAuthorization, isCurrent(attempt.id, attempt.snapshot) else { return nil }
        appleRawNonce = raw
        return raw
    }
    /// UI scheduling must not replace a newer phone task with an old/duplicate callback.
    public func canCompleteAppleAuthorization(_ attempt: AuthChannelAppleAttempt) -> Bool {
        appleAttempt == attempt && state.work == .appleAuthorization && service != nil
            && isCurrent(attempt.id, attempt.snapshot)
    }
    public func completeAppleAuthorization(_ attempt: AuthChannelAppleAttempt, identityToken: String,
                                           givenName: String? = nil, familyName: String? = nil,
                                           authorizationCode: String? = nil) async {
        guard appleAttempt == attempt, state.work == .appleAuthorization, let service else { return }
        let rawNonce = appleRawNonce
        appleRawNonce = nil // one-time, like the server key
        defer { finish(attempt.id) }
        guard isCurrent(attempt.id, attempt.snapshot) else { return }
        state.work = .appleExchange; publish()
        do {
            try Task.checkCancellation()
            let result = try await service.loginWithApple(identityToken: identityToken, givenName: givenName, familyName: familyName,
                                                          rawNonce: rawNonce, authorizationCode: authorizationCode)
            try await validateAndCommit(result, id: attempt.id, snapshot: attempt.snapshot, service: service)
        } catch {
            guard isCurrent(attempt.id, attempt.snapshot) else { return }
            // "Check your details" is about a form; this person filled in none.
            let found = issue(for: error)
            state.issue = found == .rejected ? .appleFailed : found
            state.issueFollowsApple = true
        }
    }
    public func failAppleAuthorization(_ attempt: AuthChannelAppleAttempt, issue: AuthChannelIssue) {
        guard appleAttempt == attempt else { return }
        appleRawNonce = nil
        if isCurrent(attempt.id, attempt.snapshot) { state.issue = issue }
        finish(attempt.id)
    }
    private func validateAndCommit(_ result: LoginResult, id: UUID,
                                   snapshot: AuthChannelSessionSnapshot,
                                   service: any AuthChannelServing) async throws {
        try Task.checkCancellation()
        guard isCurrent(id, snapshot) else { return }
        guard AuthRequestBuilder.isValidToken(result.token), result.account.id > 0 else { throw APIError.malformedResponse }
        // Reuse the established userInfo contract before giving the host a credential.
        let fallbackRole = ["player", "club", "merchant"].contains(result.account.role) ? result.account.role : nil
        let account = try await service.currentAccount(token: result.token, loginFallbackRole: fallbackRole)
        try Task.checkCancellation()
        guard isCurrent(id, snapshot) else { return }
        guard account.id == result.account.id, account.id > 0 else { throw APIError.malformedResponse }
        do {
            // This synchronous main-actor callback MUST atomically check expected identity,
            // write Keychain, advance the host epoch and publish the new session.
            state.signedIn = try commitLogin(LoginResult(token: result.token, account: account), snapshot)
            if !state.signedIn { state.issue = .sessionUnavailable }
        } catch { state.issue = .storage }
    }
    /// Call on dismissal, navigation, external sign-in/logout, and before a new form.
    /// Pending transport may have reached the server; invalidation only prevents commit.
    public func cancel() {
        generation = UUID(); appleAttempt = nil; appleRawNonce = nil
        state.work = nil; state.issue = nil; state.requiresAppUpdate = false; state.smsSent = false; state.signedIn = false
        state.smsUnconfirmed = false
        state.passwordLockedUntil = nil; state.passwordDisabled = false
        publish()
    }
    public func resetPhoneFeedback() {
        guard !state.isWorking else { return }
        state.smsSent = false; state.smsUnconfirmed = false; state.issue = nil; state.requiresAppUpdate = false
        state.passwordLockedUntil = nil; publish()
    }
    /// The person edits the password or switches between code and password: only the message goes, a sent code stays usable.
    public func clearIssue() {
        guard !state.isWorking, state.issue != nil || state.requiresAppUpdate else { return }
        state.issue = nil; state.requiresAppUpdate = false; publish()
    }
}
