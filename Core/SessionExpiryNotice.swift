import Foundation

/// Mini-program request-client: a 401 (HTTP, body code 401 or legacy code 2) triggers one
/// silent wx.login relogin, otherwise the toast 登录已过期，请重新进入. A native app has no
/// silent credential, so the equivalent is a single notice offering sign-in or guest browsing.
public enum SessionExpiryNotice {
    public static let expiredKey = "auth.expired"

    /// Present only on the transition from a signed-in account to signed-out because of expiry.
    /// A deliberate sign-out or a cold launch without a session never shows it.
    public static func shouldPresent(previousAccountID: Int?, currentAccountID: Int?, errorKey: String?) -> Bool {
        previousAccountID != nil && currentAccountID == nil && errorKey == expiredKey
    }

    /// Mini-program safe-user-message maps these backend texts to the expiry message.
    public static func isExpiryMessage(_ message: String?) -> Bool {
        guard let message else { return false }
        return message.contains("认证失败") || message.contains("无法访问系统资源") || message == "请先登录"
            || message.contains("登录状态已失效")
    }

    /// Body codes treated as an expired session: 401 and the legacy 2.
    public static func isExpiryCode(httpStatus: Int?, bodyCode: Int?) -> Bool {
        httpStatus == 401 || bodyCode == 401 || bodyCode == 2
    }
}

/// Which build of an open session page stays on screen. A page is normally rebuilt with every session change, so nothing
/// of one account reaches the next. An expired session is the one exception: the page (and what was typed in it) stays
/// while the person signs in again or goes on as a guest. Signing in with another account, or signing out on purpose,
/// rebuilds it.
public struct ExpiredPageHold: Equatable, Sendable {
    private var revision: UInt64?
    private var accountID: Int?
    public init() {}

    public var isHeld: Bool { revision != nil }
    /// The held page's revision, else the live session revision.
    public func pageRevision(current: UInt64) -> UInt64 { revision ?? current }

    /// `current` is the revision the page was built with, before the expiry advances it.
    public mutating func sessionExpired(accountID: Int?, current: UInt64) {
        guard let accountID else { return }
        // The same account expired again on a page that is still held: keep that page.
        if revision != nil, self.accountID == accountID { return }
        revision = current; self.accountID = accountID
    }
    public mutating func signedIn(accountID: Int) {
        if self.accountID != accountID { release() }
    }
    public mutating func release() { revision = nil; accountID = nil }
}

/// Live, non-secret presentation context. It never authorizes a login or a backend call.
public struct SessionExpiryNoticeContext: Equatable {
    public let session: AuthChannelSessionSnapshot
    public let errorKey: String?
    public init(session: AuthChannelSessionSnapshot, errorKey: String?) {
        self.session = session; self.errorKey = errorKey
    }
}

public struct SessionExpiryPrompt: Identifiable, Equatable {
    public let id = UUID()
    fileprivate let context: SessionExpiryNoticeContext
}

/// A notice belongs to the expired guest epoch. Once the user chooses sign-in, the
/// existing LoginView owns that journey and may advance guest epochs while it works.
public struct SessionExpiryPresentationState {
    private var previous: SessionExpiryNoticeContext?
    public private(set) var prompt: SessionExpiryPrompt?
    public private(set) var signIn: SessionExpiryPrompt?
    public var active: SessionExpiryPrompt? { prompt ?? signIn }
    public init() {}

    /// True only for a newly observed signed-in -> expired guest transition. Cold
    /// launch, deliberate sign-out and repeated observation retain the original policy.
    @discardableResult public mutating func observe(_ current: SessionExpiryNoticeContext) -> Bool {
        let prior = previous
        previous = current
        if let prompt, prompt.context != current { self.prompt = nil }
        if current.session.accountID != nil { signIn = nil }
        guard SessionExpiryNotice.shouldPresent(previousAccountID: prior?.session.accountID,
            currentAccountID: current.session.accountID, errorKey: current.errorKey),
            !current.session.isBusy else { return false }
        prompt = SessionExpiryPrompt(context: current); signIn = nil
        return true
    }

    /// Recheck live host state at the button, even if SwiftUI has not delivered its
    /// onChange yet. An old alert action cannot open login over a replacement account.
    @discardableResult public mutating func beginSignIn(_ value: SessionExpiryPrompt,
                                                       current: SessionExpiryNoticeContext) -> Bool {
        guard prompt == value, value.context == current,
              current.session.accountID == nil, !current.session.isBusy,
              current.errorKey == SessionExpiryNotice.expiredKey else { return false }
        prompt = nil; signIn = value
        return true
    }
    public mutating func dismissPrompt(_ value: SessionExpiryPrompt) {
        guard prompt == value else { return }
        prompt = nil
    }
    public mutating func dismissSignIn(_ value: SessionExpiryPrompt) {
        guard signIn == value else { return }
        signIn = nil
    }
}

/// QA-273: a response that says the credential it carried is no longer valid. HTTP 401, or the backend's
/// authentication entry point (body `code` 401 / legacy 2 with its 认证失败 / 请先登录 / 登录状态已失效 text).
/// A bare body code 401 is not enough: some gates (merchant / club `access/me`) answer 401 for "not a member".
public enum SessionExpirySignal {
    public static func indicatesExpiredCredential(status: Int, data: Data) -> Bool {
        if status == 401 { return true }
        guard (200..<300).contains(status), !data.isEmpty, data.count <= 64 * 1024,
              let object = try? JSONSerialization.jsonObject(with: data, options: []),
              let root = object as? [String: Any] else { return false }
        let code = bodyCode(root["code"])
        guard code == 401 || code == 2 else { return false }
        let message = (root["msg"] as? String) ?? (root["message"] as? String)
        return SessionExpiryNotice.isExpiryMessage(message)
    }

    static func bodyCode(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let text = value as? String { return Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return nil
    }
}
