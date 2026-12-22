import Foundation
import Testing
@testable import QuestifyCore

/// T2 (wave-1224): auth/session expiry detection and the one-shot expiry notice.
@Suite("T2 session expiry")
struct T2SessionExpiryTests {
    @Test("HTTP 401, body 401 and the legacy body code 2 are expiry; nothing else is")
    func expiryCodes() {
        #expect(SessionExpiryNotice.isExpiryCode(httpStatus: 401, bodyCode: nil))
        #expect(SessionExpiryNotice.isExpiryCode(httpStatus: 200, bodyCode: 401))
        #expect(SessionExpiryNotice.isExpiryCode(httpStatus: nil, bodyCode: 2))
        for status in [200, 400, 403, 404, 500, 502] as [Int?] + [nil] {
            for code in [200, 0, 1, 3, 403, 500] as [Int?] + [nil] {
                #expect(!SessionExpiryNotice.isExpiryCode(httpStatus: status, bodyCode: code), "\(String(describing: status)) \(String(describing: code))")
            }
        }
    }

    @Test("Backend expiry messages map to the expiry notice", arguments: [
        "认证失败，无法访问系统资源", "请先登录", "登录状态已失效，请重新登录", "无法访问系统资源",
    ])
    func expiryMessages(_ message: String) {
        #expect(SessionExpiryNotice.isExpiryMessage(message))
    }

    @Test("Other messages, near misses and nil are not expiry")
    func nonExpiryMessages() {
        for message in [nil, "", "请先登录。", "网络异常", "登录成功", "Unauthorized"] as [String?] {
            #expect(!SessionExpiryNotice.isExpiryMessage(message))
        }
    }

    @Test("Present only on signed-in → signed-out with the expiry key")
    func shouldPresent() {
        #expect(SessionExpiryNotice.shouldPresent(previousAccountID: 7, currentAccountID: nil, errorKey: "auth.expired"))
        #expect(!SessionExpiryNotice.shouldPresent(previousAccountID: nil, currentAccountID: nil, errorKey: "auth.expired"))
        #expect(!SessionExpiryNotice.shouldPresent(previousAccountID: 7, currentAccountID: nil, errorKey: nil))
        #expect(!SessionExpiryNotice.shouldPresent(previousAccountID: 7, currentAccountID: 8, errorKey: "auth.expired"))
        #expect(!SessionExpiryNotice.shouldPresent(previousAccountID: 7, currentAccountID: nil, errorKey: "auth.signedOut"))
    }

    static func context(_ account: Int?, epoch: UInt64 = 1, busy: Bool = false, key: String? = SessionExpiryNotice.expiredKey) -> SessionExpiryNoticeContext {
        .init(session: .init(epoch: epoch, accountID: account, isBusy: busy), errorKey: key)
    }

    @Test("Cold launch and deliberate sign-out never prompt")
    func coldLaunchAndSignOut() {
        var state = SessionExpiryPresentationState()
        do { let ok = state.observe(Self.context(nil)); #expect(!ok) }
        #expect(state.active == nil)
        var signedOut = SessionExpiryPresentationState()
        do { let ok = signedOut.observe(Self.context(5, key: nil)); #expect(!ok) }
        do { let ok = signedOut.observe(Self.context(nil, epoch: 2, key: nil)); #expect(!ok) }
        #expect(signedOut.active == nil)
    }

    @Test("Expiry prompts once; repeated observation does not re-prompt")
    func promptsOnce() throws {
        var state = SessionExpiryPresentationState()
        state.observe(Self.context(5))
        let expired = Self.context(nil, epoch: 2)
        do { let ok = state.observe(expired); #expect(ok) }
        let prompt = try #require(state.prompt)
        do { let ok = state.observe(expired); #expect(!ok) }
        #expect(state.prompt == prompt)
    }

    @Test("A busy host defers the prompt")
    func busyHostDoesNotPrompt() {
        var state = SessionExpiryPresentationState()
        state.observe(Self.context(5))
        do { let ok = state.observe(Self.context(nil, epoch: 2, busy: true)); #expect(!ok) }
        #expect(state.prompt == nil)
    }

    @Test("Sign-in from the prompt rechecks live state; a stale prompt cannot open login")
    func beginSignIn() throws {
        var state = SessionExpiryPresentationState()
        state.observe(Self.context(5))
        let expired = Self.context(nil, epoch: 2)
        state.observe(expired)
        let prompt = try #require(state.prompt)
        do { let ok = state.beginSignIn(prompt, current: Self.context(nil, epoch: 3)); #expect(!ok) }
        do { let ok = state.beginSignIn(prompt, current: Self.context(nil, epoch: 2, busy: true)); #expect(!ok) }
        do { let ok = state.beginSignIn(prompt, current: expired); #expect(ok) }
        #expect(state.prompt == nil)
        #expect(state.signIn == prompt)
        #expect(state.active == prompt)
        // Signing in clears the sign-in journey.
        state.observe(Self.context(9, epoch: 4, key: nil))
        #expect(state.active == nil)
    }

    @Test("A changed context drops an outdated prompt; dismiss only matches the same prompt")
    func dismiss() throws {
        var state = SessionExpiryPresentationState()
        state.observe(Self.context(5))
        state.observe(Self.context(nil, epoch: 2))
        let prompt = try #require(state.prompt)
        state.observe(Self.context(nil, epoch: 3))
        #expect(state.prompt == nil)

        var other = SessionExpiryPresentationState()
        other.observe(Self.context(5))
        other.observe(Self.context(nil, epoch: 2))
        let current = try #require(other.prompt)
        other.dismissPrompt(prompt)
        #expect(other.prompt == current)
        other.dismissPrompt(current)
        #expect(other.prompt == nil)
    }
}
