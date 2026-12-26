import CheinDesign
import CheinRoute
import L15Account
import SwiftUI

/// Settings → password: the page's input and the state of `LoginPasswordFlow`. The code and the password live only here, in
/// memory, until the save, the page's end or the background.
@MainActor
final class LoginPasswordPageModel: ObservableObject {
    @Published private(set) var state = LoginPasswordState()
    @Published private(set) var code = ""
    @Published private(set) var password = ""
    @Published private(set) var maskedPhone: String?
    private let flow: LoginPasswordFlow
    private var isOpen = false
    /// What was asked last, so a network or server error stands under the field it belongs to.
    private var sentCodeLast = false
    /// Called once per opened page.
    var onOutcome: ((LoginPasswordOutcome) -> Void)?

    init(flow: LoginPasswordFlow) { self.flow = flow }

    func open() {
        guard !isOpen else { return }
        isOpen = true
        flow.onStateChange = { [weak self] in self?.sync() }
        flow.open()
        maskedPhone = flow.knownStatus?.phoneMasked
    }
    /// The number to show. The page itself works without it.
    func loadPhone() async {
        guard let read = await flow.status(), isOpen else { return }
        maskedPhone = read.phoneMasked
    }
    /// Back or a swipe. Safe to call twice.
    func close() {
        wipe()
        guard isOpen else { return }
        isOpen = false
        flow.close()
        flow.onStateChange = nil
    }
    func wipe() {
        if !password.isEmpty { password = "" }
        if !code.isEmpty { code = "" }
    }
    func wipePassword() { if !password.isEmpty { password = "" } }

    private func sync() {
        state = flow.state
        // A used or refused code is of no more use, and a refused password has to be typed again.
        if state.issue == .wrongCode || state.issue == .answerLost { code = "" }
        if state.issue == .tooSimple || state.issue == .tooLong { wipePassword() }
        guard isOpen, let outcome = state.outcome else { return }
        wipe()
        onOutcome?(outcome)
    }

    func setCode(_ value: String) {
        guard value != code else { return }
        code = value
        if !value.isEmpty { flow.edited() }
    }
    func setPassword(_ value: String) {
        guard value != password else { return }
        password = value
        if !value.isEmpty { flow.edited() }
    }
    func send() {
        guard !state.isWorking else { return }
        sentCodeLast = true
        Task { await flow.sendCode() }
    }
    /// Not tied to the view: once the request is out, its answer has to be handled even if the page is closed.
    func save() {
        guard !state.isWorking else { return }
        sentCodeLast = false
        let sentCode = self.code, sentPassword = self.password
        Task { await flow.save(code: sentCode, password: sentPassword) }
    }
    func cooldown(at date: Date) -> Int { flow.resendRemaining(at: date) }

    var codeError: CheinCopy? {
        switch state.issue {
        case .wrongCode?: LoginPasswordCopy.wrongCode
        case .codeNotSent?: LoginPasswordCopy.codeNotSent
        case .codeTooSoon?: LoginPasswordCopy.tooSoon
        case .dailyLimit?: LoginPasswordCopy.dailyLimit
        case .answerLost?: LoginPasswordCopy.answerLost
        case .network? where sentCodeLast: LoginPasswordCopy.network
        case .refused? where sentCodeLast: LoginPasswordCopy.refused
        default: nil
        }
    }
    var passwordError: CheinCopy? {
        switch state.issue {
        case .tooSimple?: LoginPasswordCopy.tooSimple
        case .tooLong?: LoginPasswordCopy.tooLong
        case .network? where !sentCodeLast: LoginPasswordCopy.network
        case .refused? where !sentCodeLast: LoginPasswordCopy.refused
        default: nil
        }
    }
}

struct LoginPasswordLivePage: View {
    @StateObject private var model: LoginPasswordPageModel
    private let finish: (L15LoginPasswordResult) -> Void
    @Environment(\.scenePhase) private var phase

    init(flow: LoginPasswordFlow, finish: @escaping (L15LoginPasswordResult) -> Void) {
        _model = StateObject(wrappedValue: LoginPasswordPageModel(flow: flow))
        self.finish = finish
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tick in
            L15LoginPasswordForm(
                maskedPhone: model.maskedPhone,
                code: Binding(get: { model.code }, set: { model.setCode($0) }),
                password: Binding(get: { model.password }, set: { model.setPassword($0) }),
                codeError: model.codeError, passwordError: model.passwordError,
                codeSent: model.state.codeSent, cooldown: model.cooldown(at: tick.date),
                sending: model.state.work == .sendingCode, saving: model.state.work == .saving,
                send: { model.send() }, save: { model.save() }
            )
        }
        .onAppear {
            model.onOutcome = { finish(L15LoginPasswordResult($0)) }
            model.open()
        }
        .task { await model.loadPhone() }
        .onDisappear { model.close() }
        .onChange(of: phase) { _, now in if now == .background { model.wipePassword() } }
    }
}

extension L15LoginPasswordResult {
    init(_ outcome: LoginPasswordOutcome) {
        switch outcome {
        case .saved: self = .saved
        case .unavailable: self = .unavailable
        case .signedOut: self = .closed
        }
    }
}

@MainActor final class L15LoginPasswordLive: L15LoginPasswordData {
    private weak var session: AppSession?
    init(session: AppSession) { self.session = session }

    func loginPasswordStatus() async -> L15LoginPasswordStatus? {
        guard let status = await session?.loginPasswordStatus() else { return nil }
        return L15LoginPasswordStatus(isSet: status.isSet)
    }
    func loginPasswordForm(finish: @escaping (L15LoginPasswordResult) -> Void) -> AnyView? {
        guard let session, session.account != nil, session.loginPasswordFlow.isAvailable else { return nil }
        return AnyView(LoginPasswordLivePage(flow: session.loginPasswordFlow, finish: finish))
    }

    static func register(_ session: AppSession) {
        CheinData.register((any L15LoginPasswordData).self, L15LoginPasswordLive(session: session))
    }
}
