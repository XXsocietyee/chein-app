import Security
import SwiftUI

/// Explicit read-only recovery on the existing login form, never a new login/SMS route.
@MainActor struct SessionRestorationRetrySection: View {
    @ObservedObject var session: AppSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var attempt: SessionRestorationRetryAttempt?
    @State private var task: Task<Void, Never>?

    var body: some View {
        Group {
            if session.sessionRestorationRetry.isAvailable || session.sessionRestorationRetry.pending != nil {
                Section {
                    Button {
                        guard let next = session.prepareSessionRestorationRetry() else { return }
                        attempt = next
                        task = Task { await session.retrySessionRestoration(next) }
                    } label: {
                        HStack {
                            Text("auth.restore.retry", tableName: "SessionRestorationRetry")
                            Spacer()
                            if session.sessionRestorationRetry.pending != nil { ProgressView() }
                        }
                    }
                    .disabled(!session.canRetrySessionRestoration)
                    .accessibilityIdentifier("auth.restore.retry")
                    Text("auth.restore.explanation", tableName: "SessionRestorationRetry")
                        .cyText(.bodyCompact).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .onDisappear { cancel() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { cancel() } }
    }
    private func cancel() {
        task?.cancel(); task = nil
        if let attempt { session.cancelSessionRestorationRetry(attempt) }
        attempt = nil
    }
}

/// Re-reading a scoped Keychain item does not alter its access controls or prompt
/// for new authority. Malformed/missing credentials and configuration stay closed.
enum SessionRestorationRetryPolicy {
    /// QA-205: only a locked device (errSecInteractionNotAllowed) means "a kept login is unreachable for now".
    /// Any other Keychain status at launch (e.g. -34018 on an unsigned simulator build with an empty keychain)
    /// proves no readable session, so the launch stays a quiet guest: no restore alert, no storage error.
    static func isUnreadableKeychainAtLaunch(_ error: Error) -> Bool {
        guard case .status(let status)? = error as? KeychainTokenStore.StoreError else { return false }
        return status != errSecInteractionNotAllowed
    }
    /// No answer (offline, timeout), a server failure (5xx) or a "not now" (408, 409, 429; QA-599) says nothing about the
    /// session: the saved account stays signed in and is read again later. Only a 401 ends it.
    static func keepsSignedIn(_ error: Error) -> Bool {
        if error is URLError { return true }
        guard let api = error as? APIError else { return false }
        switch api {
        case .httpStatus(let status): return (500..<600).contains(status) || notNow.contains(status)
        case .businessCode(let status): return notNow.contains(status)
        default: return false
        }
    }
    private static let notNow: Set<Int> = [408, 409, 429]
    static func permits(_ error: Error) -> Bool {
        if error is CancellationError || error is URLError { return true }
        if let storage = error as? KeychainTokenStore.StoreError {
            if case .status(let status) = storage { return status == errSecInteractionNotAllowed }
            return false
        }
        // QA-082: any other server answer (e.g. 409 machine_cooldown) is a connection problem, not a sign-out.
        // Only 401 ends the saved session; 403 and 426 (upgrade required) stay final without clearing it.
        if let api = error as? APIError {
            switch api {
            case .httpStatus(let status), .businessCode(let status): return ![401, 403, 426].contains(status)
            default: return false
            }
        }
        return false
    }
}

/// QA-082: a saved sign-in that could not be restored for a non-auth reason keeps the credential and says so on every
/// tab, with a retry, instead of quietly looking signed out.
struct SessionRestorationRetryAlert: ViewModifier {
    @ObservedObject var session: AppSession
    @State private var presented = false

    func body(content: Content) -> some View {
        content
            .onChange(of: session.canRetrySessionRestoration) { _, retryable in presented = retryable }
            .alert(Text("auth.restore.connectionTitle", tableName: "SessionRestorationRetry"), isPresented: $presented) {
                Button {
                    guard let attempt = session.prepareSessionRestorationRetry() else { return }
                    Task { await session.retrySessionRestoration(attempt) }
                } label: {
                    Text("auth.restore.connectionRetry", tableName: "SessionRestorationRetry")
                }
                Button(role: .cancel) {} label: {
                    Text("auth.restore.later", tableName: "SessionRestorationRetry")
                }
            } message: {
                Text("auth.restore.connectionMessage", tableName: "SessionRestorationRetry")
            }
    }
}

extension AppSession {
    /// QA-174: the committed account's id + nickname, so a cold start without a connection stays signed in.
    var cachedSessionAccount: CachedSessionAccountStore? { storageScope.map { .init(defaults: sessionDefaults, namespace: $0.service) } }
    /// Whose copies this phone still holds. An expired or refused sign-in keeps them (unsent work) for the same person, also
    /// over a restart; `forgetMember` clears them when somebody else signs in. An id only, never a credential.
    var lastMemberID: Int? {
        get { storageScope.flatMap { sessionDefaults.object(forKey: $0.service + ".lastMember") as? Int } }
        set {
            guard let storageScope else { return }
            sessionDefaults.set(newValue, forKey: storageScope.service + ".lastMember")
        }
    }
    /// QA-174: restored from the saved credential + cached account while offline; the profile is read again in the foreground.
    var accountRestoredOffline: Bool { cachedSessionAccount?.restoredOffline ?? false }
}

/// QA-517: the own name and photo come from the profile read (`POST api/user/info`), once for each sign-in or restore and
/// after each saved profile. `AppSession.applyOwnFace` is the one place that puts them into the account.
extension AppSession {
    /// A failed read changes nothing: the known name stays and nobody is signed out by it. `NativeSessionRoot` asks again when
    /// the app comes back to the front.
    func loadOwnFace() async {
        guard let account, account.id > 0, let token, AuthRequestBuilder.isValidToken(token),
              let api = regionalConfiguration?.apiConfiguration,
              let request = try? AccountPublishMPContract.userInfoRequest(baseURL: api.baseURL, memberID: String(account.id), token: token)
        else { return }
        let attempt = beginOwnFaceRead()
        guard let (data, status) = try? await runtimeHTTPTransport.send(request), !Task.isCancelled,
              let face = AccountFace.read(status: status, body: data, accountID: account.id) else { return }
        applyOwnFace(face, attempt: attempt, credential: token)
    }
}
