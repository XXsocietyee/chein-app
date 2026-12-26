import Foundation

/// Where the person started. It decides the support answer: only a checkout may offer 继续支付.
public enum AccountPhoneLinkStart: Equatable { case profile, checkout }

public enum AccountPhoneLinkWork: Equatable { case sendingCode, linking, joining }

/// The line under the field (storyboard section 2).
public enum AccountPhoneLinkIssue: Equatable {
    case invalidPhone, wrongCode, tooManyTries, dailyLimit, codeTooSoon, codeNotSent, network, busy, refused, storage
}

/// The one alert over the form.
public enum AccountPhoneLinkQuestion: Equatable {
    /// 合并到一个账号？ Only the masked number is known here.
    case join(maskedPhone: String)
    case support(AccountPhoneLinkSupport)
}

/// 这个号码需要客服处理. It never says which case it is.
public enum AccountPhoneLinkSupport: Equatable {
    /// A support case exists and the person is paying: 继续支付, 联系客服, 取消.
    case payOrContact
    /// A support case exists, from the profile: 联系客服, 取消.
    case contact
    /// No support case, so the server would refuse the order: neutral text, 联系客服, 取消.
    case contactOnly
}

/// How the form ends. The screen that opened it decides what to do next.
public enum AccountPhoneLinkOutcome: Equatable {
    case linked(maskedPhone: String, memberChanged: Bool)
    /// This checkout may send the verified number with its order. Kept in memory by the checkout only.
    case payWith(phone: String)
    /// `reviewOpen`: a support case exists, so the profile row reads 合并处理中.
    case contactSupport(reviewOpen: Bool)
    /// 确认已过期，请重新验证手机号
    case expired
    /// The answer to the join was lost: sign in again with this number.
    case signInAgain(maskedPhone: String)
    /// The server has the feature off: hide the entry.
    case disabled
    /// The sign-in is over; the app's own expiry notice takes over.
    case signedOut
}

public struct AccountPhoneLinkState: Equatable {
    public fileprivate(set) var work: AccountPhoneLinkWork?
    public fileprivate(set) var issue: AccountPhoneLinkIssue?
    public fileprivate(set) var question: AccountPhoneLinkQuestion?
    public fileprivate(set) var outcome: AccountPhoneLinkOutcome?
    public fileprivate(set) var codeSent = false
    /// The send ended without an answer: a code may be on its way, so the form takes one and never says it was sent.
    public fileprivate(set) var codeUnconfirmed = false
    public fileprivate(set) var nextCodeAllowedAt: Date?
    /// 绑定 and 重新发送 are off until then.
    public fileprivate(set) var lockedUntil: Date?
    /// The code in the form was used up or refused; the form clears it.
    public fileprivate(set) var codeSpent = false
    public var isWorking: Bool { work != nil }
}

/// The link form's logic (storyboard frames 7 to 11). One instance per signed-in app session, so closing and opening the
/// form again cannot skip the 60-second wait or the five-minute lock.
///
/// Cancelling never undoes a request that is already with the server: `LINKED` and `JOINED` end the old sign-in, so their
/// new token is saved even when the form is gone. Every other late answer is dropped.
@MainActor
public final class AccountPhoneLinkFlow {
    public private(set) var state = AccountPhoneLinkState()
    public var onStateChange: (() -> Void)?
    public private(set) var start: AccountPhoneLinkStart = .profile
    /// `ACCOUNT_LINK_DISABLED` was seen: the entry stays hidden for this app session.
    public private(set) var disabledByServer = false

    public static let resendSeconds: TimeInterval = 60
    public static let triesBeforeLock = 5
    public static let lockSeconds: TimeInterval = 5 * 60

    private let service: (any AccountPhoneLinkServing)?
    private let session: () -> AuthChannelSessionSnapshot
    private let token: () -> String?
    /// Saves the new sign-in the way sign-in does. False when the session changed meanwhile; throws when it cannot be stored.
    private let commit: (LoginResult, AuthChannelSessionSnapshot) throws -> Bool
    private let onSignInExpired: (String) -> Void
    private let now: () -> Date

    /// Replaced when the form closes; an answer for an older value belongs to a closed form.
    private var form = UUID()
    private var ticket: AccountPhoneLinkTicket?
    /// The number that was just proven, in memory only while the form is open.
    private var provenPhone: String?
    private var tries: (phone: String, count: Int) = ("", 0)
    private var lock: (phone: String, until: Date)?

    public init(service: (any AccountPhoneLinkServing)?, session: @escaping () -> AuthChannelSessionSnapshot,
                token: @escaping () -> String?, commit: @escaping (LoginResult, AuthChannelSessionSnapshot) throws -> Bool,
                onSignInExpired: @escaping (String) -> Void = { _ in }, now: @escaping () -> Date = Date.init) {
        self.service = service; self.session = session; self.token = token
        self.commit = commit; self.onSignInExpired = onSignInExpired; self.now = now
    }

    public var isAvailable: Bool { service != nil && !disabledByServer }
    /// A link or a join is with the server, so the current token may die at any moment. The app must not read a 401 to an
    /// unrelated request as "signed out" until the answer is here.
    public var holdsCredential: Bool { inFlight }
    private var inFlight = false

    // MARK: form lifetime

    public func open(from start: AccountPhoneLinkStart) {
        self.start = start
        reset()
    }

    /// 取消, Back or a swipe: nothing is changed.
    public func close() { reset() }

    private func reset() {
        form = UUID()
        ticket = nil
        provenPhone = nil
        var next = AccountPhoneLinkState()
        next.nextCodeAllowedAt = state.nextCodeAllowedAt
        state = next
        publish()
    }

    /// The person edits the number.
    public func phoneChanged(_ phone: String) {
        guard !state.isWorking else { return }
        state.issue = nil
        state.codeSent = false
        state.codeUnconfirmed = false
        state.codeSpent = false
        applyLock(for: phone)
        publish()
    }

    /// The person edits the code.
    public func codeChanged() {
        guard !state.isWorking, state.issue != nil || state.codeSpent else { return }
        state.codeSpent = false
        if state.issue != .tooManyTries { state.issue = nil }
        publish()
    }

    // MARK: waits

    public func resendRemaining(at date: Date) -> Int {
        AuthChannelCoordinator.smsCooldownRemaining(until: state.nextCodeAllowedAt, now: date)
    }
    public func isLocked(at date: Date) -> Bool { state.lockedUntil.map { $0 > date } ?? false }

    private func applyLock(for phone: String) {
        if let lock, lock.phone == phone, lock.until > now() {
            state.lockedUntil = lock.until
            state.issue = .tooManyTries
        } else {
            state.lockedUntil = nil
            if state.issue == .tooManyTries { state.issue = nil }
        }
    }

    // MARK: frame 7: send the code

    public func sendCode(phone raw: String) async {
        guard let service, !state.isWorking, !inFlight, state.question == nil, state.outcome == nil else { return }
        guard let phone = try? AccountPhoneLinkService.mainlandPhone(raw) else { return show(.invalidPhone) }
        applyLock(for: phone)
        guard state.lockedUntil == nil else { return publish() }
        guard resendRemaining(at: now()) == 0 else { return show(.codeTooSoon) }
        let opened = form
        state.work = .sendingCode
        state.issue = nil
        state.codeSpent = false
        // A later refusal does not take back an earlier text to the same number that got no answer.
        let earlierUnconfirmed = state.codeUnconfirmed
        state.codeSent = false
        state.codeUnconfirmed = false
        // Before the request: a lost answer does not prove that no SMS went out.
        state.nextCodeAllowedAt = now().addingTimeInterval(Self.resendSeconds)
        publish()
        do {
            try await service.sendCode(phone: phone)
            guard opened == form else { return }
            state.work = nil
            state.codeSent = true
        } catch {
            guard opened == form else { return }
            state.work = nil
            state.issue = Self.sendIssue(error)
            // The device never got through, so nothing was sent and the person can try again at once.
            if OfflineIdempotentWriteQueue.isPreSendUnreachable(error) { state.nextCodeAllowedAt = nil }
            state.codeUnconfirmed = earlierUnconfirmed || Self.mayHaveSent(error)
        }
        publish()
    }

    /// No answer, or one that cannot be read. 426: the server refused this app version, so no code comes.
    private static func mayHaveSent(_ error: Error) -> Bool {
        if error is AuthChannelError || OfflineIdempotentWriteQueue.isPreSendUnreachable(error) { return false }
        switch error as? APIError {
        case nil, .malformedResponse?: return true
        case .httpStatus(let status)?: return status != 426
        default: return false
        }
    }

    private static func sendIssue(_ error: Error) -> AccountPhoneLinkIssue {
        switch error as? AuthChannelError {
        case .smsDailyLimit: return .dailyLimit
        case .rateLimited: return .codeTooSoon
        case .invalidPhone, .smsRegionUnavailable: return .invalidPhone
        default: break
        }
        if case .businessCode? = error as? APIError { return .codeNotSent }
        return .network
    }

    // MARK: frame 8: prove the number

    public func link(phone raw: String, code: String) async {
        guard let service, !state.isWorking, !inFlight, state.question == nil, state.outcome == nil else { return }
        guard let phone = try? AccountPhoneLinkService.mainlandPhone(raw) else { return show(.invalidPhone) }
        applyLock(for: phone)
        guard state.lockedUntil == nil else { return publish() }
        guard (try? AuthChannelInput.code(code)) != nil else { return show(.wrongCode) }
        let snapshot = session()
        guard let token = token(), snapshot.accountID != nil, !snapshot.isBusy else { return finish(.signedOut) }
        let opened = form
        state.work = .linking
        state.issue = nil
        state.codeSpent = false
        publish()
        inFlight = true
        let reply = await service.link(phone: phone, code: code, token: token)
        await take(reply, phone: phone, token: token, snapshot: snapshot, opened: opened, service: service)
    }

    // MARK: frame 10: the answer to 合并到一个账号？

    public func join() async {
        guard let service, case .join? = state.question, let ticket, let phone = provenPhone, !state.isWorking, !inFlight else { return }
        self.ticket = nil
        state.question = nil
        let snapshot = session()
        guard let token = token(), snapshot.accountID != nil, !snapshot.isBusy else { return finish(.signedOut) }
        let opened = form
        state.work = .joining
        publish()
        inFlight = true
        let reply = await service.confirm(ticket, token: token)
        await take(reply, phone: phone, token: token, snapshot: snapshot, opened: opened, service: service)
    }

    // MARK: frame 11: the answers to 这个号码需要客服处理

    public func continueToPay() {
        guard case .support(.payOrContact)? = state.question, let phone = provenPhone else { return }
        state.question = nil
        finish(.payWith(phone: phone))
    }

    public func contactSupport() {
        guard case .support(let support)? = state.question else { return }
        state.question = nil
        finish(.contactSupport(reviewOpen: support != .contactOnly))
    }

    // MARK: answers

    private func take(_ reply: AccountPhoneLinkReply, phone: String, token: String, snapshot: AuthChannelSessionSnapshot,
                      opened: UUID, service: any AccountPhoneLinkServing) async {
        switch reply {
        case .linked(let result), .joined(let result):
            // The points and level come from the account read; without it the reply is enough to stay signed in.
            let account = await service.account(for: result) ?? result.account
            let saved: Result<Bool, Error> = Result { try commit(LoginResult(token: result.token, account: account), snapshot) }
            inFlight = false
            clearTries(phone)
            guard opened == form else { return }
            state.work = nil
            switch saved {
            case .success(true):
                finish(.linked(maskedPhone: Self.mask(phone), memberChanged: result.account.id != snapshot.accountID))
            case .success(false): finish(.signedOut)
            case .failure: state.codeSpent = true; show(.storage)
            }
        case .failed(.signInExpired):
            inFlight = false
            onSignInExpired(token)
            guard opened == form else { return }
            state.work = nil
            finish(.signedOut)
        case .alreadyLinked:
            inFlight = false
            clearTries(phone)
            guard opened == form else { return }
            state.work = nil
            finish(.linked(maskedPhone: Self.mask(phone), memberChanged: false))
        case .confirmNeeded(let ticket):
            inFlight = false
            clearTries(phone)
            guard opened == form else { return }
            state.work = nil
            state.codeSpent = true
            provenPhone = phone
            self.ticket = ticket
            state.question = .join(maskedPhone: Self.mask(phone))
            publish()
        case .supportNeeded(let reviewOpen):
            inFlight = false
            clearTries(phone)
            guard opened == form else { return }
            state.work = nil
            state.codeSpent = true
            provenPhone = reviewOpen ? phone : nil
            state.question = .support(!reviewOpen ? .contactOnly : (start == .checkout ? .payOrContact : .contact))
            publish()
        case .failed(let failure):
            inFlight = false
            if failure == .wrongCode { countWrongCode(phone) }
            if failure == .disabled { disabledByServer = true }
            guard opened == form else { return }
            let joining = state.work == .joining
            state.work = nil
            fail(failure, phone: phone, joining: joining)
        }
    }

    private func fail(_ failure: AccountPhoneLinkFailure, phone: String, joining: Bool) {
        switch failure {
        case .wrongCode:
            applyLock(for: phone)
            if state.lockedUntil == nil { state.issue = .wrongCode }
            state.codeSpent = true
            publish()
        case .invalidPhone: show(.invalidPhone)
        case .ticketExpired: finish(.expired)
        case .replyLost: finish(.signInAgain(maskedPhone: Self.mask(phone)))
        case .disabled: finish(.disabled)
        case .signInExpired: finish(.signedOut)
        case .network:
            // While joining, the ticket is gone with this attempt, so the used code is of no more use either.
            state.codeSpent = joining
            show(.network)
        case .busy: state.codeSpent = true; show(.busy)
        case .rateLimited: show(.codeTooSoon)
        case .refused: state.codeSpent = joining; show(.refused)
        }
    }

    private func countWrongCode(_ phone: String) {
        tries = (phone, tries.phone == phone ? tries.count + 1 : 1)
        guard tries.count >= Self.triesBeforeLock else { return }
        lock = (phone, now().addingTimeInterval(Self.lockSeconds))
        tries = ("", 0)
    }

    private func clearTries(_ phone: String) {
        if tries.phone == phone { tries = ("", 0) }
        if lock?.phone == phone { lock = nil }
    }

    private static func mask(_ phone: String) -> String { AccountPhoneMask.text(phone) ?? "" }
    private func show(_ issue: AccountPhoneLinkIssue) { state.issue = issue; publish() }
    private func finish(_ outcome: AccountPhoneLinkOutcome) {
        ticket = nil
        provenPhone = nil
        state.outcome = outcome
        publish()
    }
    private func publish() { onStateChange?() }
}
