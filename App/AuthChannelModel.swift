import SwiftUI

/// Form-only memory. No defaults, analytics or Keychain access; the host owns session
/// persistence via AuthChannelCoordinator.commitLogin. Retain the coordinator in host.
@MainActor
final class AuthChannelModel: ObservableObject {
    @Published private(set) var state: AuthChannelState
    @Published private(set) var isScheduled = false
    @Published var phone = ""
    @Published var code = ""
    /// i18n r1: +86 / +1. China sends the bare 11 digits as before; the US sends E.164.
    /// US launch r1: defaults from the device region (`Locale.current.region`), else the storefront market.
    @Published var country: PhoneCountryCode = .launchDefault {
        didSet { if country != .china { leavePasswordForm() } }
    }
    /// Phone number and password: in memory only, until the answer, the page closes or the app goes to the background.
    @Published var password = ""
    @Published private(set) var usesPassword = false
    /// The server's `passwordSignIn` flag; off until it was read.
    @Published private(set) var passwordOffered = false
    /// One-app: the country of the last phone sign-in attempt (nil after an Apple attempt). The view hands it to
    /// `UserMarketMemory` once the sign-in succeeds; this model itself never writes defaults.
    private(set) var signInCountry: PhoneCountryCode?
    let coordinator: AuthChannelCoordinator
    private let presentation: AuthChannelPresentation
    private var task: Task<Void, Never>?
    private var taskIdentity: UUID?

    init(coordinator: AuthChannelCoordinator) {
        self.coordinator = coordinator
        presentation = coordinator.beginPresentation()
        state = coordinator.state
        coordinator.onStateChange = { [weak self] in
            guard let self, self.coordinator.ownsPresentation(self.presentation) else { return }
            self.state = self.coordinator.state
            if self.state.passwordDisabled, self.passwordOffered { self.passwordOffered = false; self.leavePasswordForm() }
        }
    }
    /// Mainland numbers only, and only while the server offers it.
    func offersPassword(for country: PhoneCountryCode?) -> Bool { passwordOffered && country == .china }
    func showsPasswordForm(for country: PhoneCountryCode?) -> Bool { usesPassword && offersPassword(for: country) }
    func loadPasswordOffer(_ read: @MainActor () async -> Bool) async {
        let offered = await read()
        guard !Task.isCancelled else { return }
        passwordOffered = offered
        if !offered { leavePasswordForm() }
    }
    /// The number stays, and a code that was already sent stays usable.
    func switchPasswordForm() {
        guard passwordOffered, !isScheduled, !state.isWorking else { return }
        if usesPassword { leavePasswordForm() } else { usesPassword = true; code = "" }
        if coordinator.ownsPresentation(presentation) { coordinator.clearIssue() }
    }
    func leavePasswordForm() {
        wipePassword()
        if usesPassword { usesPassword = false }
    }
    /// The embedded page is popped while its sheet stays: the number is the sheet's, the password goes.
    func leavePage() { leavePasswordForm() }
    func wipePassword() { if !password.isEmpty { password = "" } }
    func passwordChanged() {
        guard !password.isEmpty, coordinator.ownsPresentation(presentation) else { return }
        coordinator.clearIssue()
    }
    /// Minutes until the server takes a password for this number again, rounded up; nil when it does now.
    func passwordLockMinutes(at date: Date) -> Int? {
        let minutes = AuthChannelCoordinator.passwordLockMinutes(until: state.passwordLockedUntil, now: date)
        return minutes > 0 ? minutes : nil
    }
    func signInWithPassword() {
        guard canStart, usesPassword, passwordOffered, let intent = coordinator.captureIntent(for: .passwordLogin) else { return }
        let phoneValue = country.wireValue(country.sanitize(phone)) ?? phone, passwordValue = password
        signInCountry = country
        schedule { [weak self, coordinator] in
            await coordinator.loginWithPassword(phone: phoneValue, password: passwordValue, intent: intent)
            self?.wipePassword()
        }
    }
    var canStart: Bool { coordinator.ownsPresentation(presentation) && !isScheduled && coordinator.canStart }
    func sendCode() {
        guard canStart, let intent = coordinator.captureIntent(for: .sendingSMS) else { return }
        let value = country.wireValue(country.sanitize(phone)) ?? phone
        schedule { [coordinator] in
            await coordinator.sendSMSCode(phone: value, intent: intent)
        }
    }
    func signIn() {
        guard canStart, let intent = coordinator.captureIntent(for: .phoneLogin) else { return }
        let phoneValue = country.wireValue(country.sanitize(phone)) ?? phone, codeValue = code
        code = ""
        signInCountry = country
        schedule { [coordinator] in
            await coordinator.loginWithPhone(phone: phoneValue, code: codeValue, intent: intent)
        }
    }
    func exchangeApple(_ attempt: AuthChannelAppleAttempt, identityToken: String, givenName: String? = nil, familyName: String? = nil,
                       authorizationCode: String? = nil) {
        guard coordinator.ownsPresentation(presentation), coordinator.canCompleteAppleAuthorization(attempt) else { return }
        signInCountry = nil
        // Native Apple authorization already captures its session/generation synchronously.
        schedule { [coordinator] in
            await coordinator.completeAppleAuthorization(attempt, identityToken: identityToken, givenName: givenName, familyName: familyName,
                                                         authorizationCode: authorizationCode)
        }
    }
    private func schedule(_ operation: @escaping @MainActor () async -> Void) {
        task?.cancel()
        let identity = UUID()
        taskIdentity = identity
        isScheduled = true
        task = Task { [weak self] in
            guard let self, self.taskIdentity == identity else { return }
            defer {
                // An old completion must not clear the replacement form's queued work.
                if self.taskIdentity == identity {
                    self.task = nil; self.taskIdentity = nil; self.isScheduled = false
                }
            }
            guard self.coordinator.ownsPresentation(self.presentation), !Task.isCancelled else { return }
            await operation()
        }
    }
    func clear() {
        taskIdentity = nil
        task?.cancel(); task = nil; isScheduled = false
        coordinator.cancel(presentation: presentation); code = ""; phone = ""
        leavePasswordForm()
    }
    /// The player types or removes a digit: the message was about the code before it. A code on its way stays usable.
    func codeChanged() {
        guard coordinator.ownsPresentation(presentation) else { return }
        coordinator.clearIssue()
    }
    func phoneChanged() {
        code = ""
        guard coordinator.ownsPresentation(presentation) else { return }
        coordinator.resetPhoneFeedback()
    }
}
