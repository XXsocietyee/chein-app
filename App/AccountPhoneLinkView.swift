import CheinDesign
import CheinRoute
import L01Frame
import SwiftUI

/// The link form's input and the state of `AccountPhoneLinkFlow`. The number and the code live only here, in memory.
@MainActor
final class PhoneLinkFormModel: ObservableObject {
    @Published private(set) var state = AccountPhoneLinkState()
    @Published private(set) var phone = ""
    @Published private(set) var code = ""
    private let flow: AccountPhoneLinkFlow
    private var isOpen = false
    /// Called once per opened form, after the form's own state is cleared.
    var onOutcome: ((AccountPhoneLinkOutcome) -> Void)?

    init(flow: AccountPhoneLinkFlow) { self.flow = flow }

    func open(from start: AccountPhoneLinkStart) {
        guard !isOpen else { return }
        isOpen = true
        phone = ""; code = ""
        flow.onStateChange = { [weak self] in self?.sync() }
        flow.open(from: start)
    }

    /// 取消, Back or a swipe. Safe to call twice.
    func close() {
        guard isOpen else { return }
        isOpen = false
        phone = ""; code = ""
        flow.close()
    }

    private func sync() {
        let next = flow.state
        if next.codeSpent, !state.codeSpent { code = "" }
        state = next
        guard isOpen, let outcome = next.outcome else { return }
        close()
        onOutcome?(outcome)
    }

    func setPhone(_ value: String) {
        guard value != phone else { return }
        phone = value
        flow.phoneChanged(value)
    }

    func setCode(_ value: String) {
        guard value != code else { return }
        code = value
        if !value.isEmpty { flow.codeChanged() }
    }

    func send() { Task { await flow.sendCode(phone: phone) } }
    /// Not tied to the view: once the request is out, its answer has to be handled even if the form is closed.
    func link() { Task { await flow.link(phone: phone, code: code) } }
    func join() { Task { await flow.join() } }
    func continueToPay() { flow.continueToPay() }
    func contactSupport() { flow.contactSupport() }
    func cooldown(at date: Date) -> Int { flow.resendRemaining(at: date) }
    func isLocked(at date: Date) -> Bool { flow.isLocked(at: date) }

    var ask: L01PhoneLinkAsk? {
        switch state.question {
        case .join(let masked)?: .join(maskedPhone: masked)
        case .support(.payOrContact)?: .payOrContact
        case .support(.contact)?: .contact
        case .support(.contactOnly)?: .contactOnly
        case nil: nil
        }
    }

    func error(at date: Date) -> CheinCopy? {
        switch state.issue {
        case nil: nil
        case .invalidPhone?: L01PhoneLinkCopy.invalidPhone
        case .wrongCode?: L01PhoneLinkCopy.wrongCode
        case .tooManyTries?: isLocked(at: date) ? L01PhoneLinkCopy.tooManyTries : nil
        case .dailyLimit?: L01PhoneLinkCopy.dailyLimit
        case .codeTooSoon?: L01PhoneLinkCopy.tooSoon
        case .codeNotSent?: L01PhoneLinkCopy.codeNotSent
        case .network?: L01PhoneLinkCopy.network
        case .busy?: L01PhoneLinkCopy.busy
        case .refused?: L01PhoneLinkCopy.refused
        case .storage?: L01PhoneLinkCopy.storage
        }
    }
}

/// The sign-in form in its link use, driven by the live flow. The host closes it: `cancel` for 取消, `onOutcome` for the rest.
struct PhoneLinkFormView: View {
    @ObservedObject var model: PhoneLinkFormModel
    let inSheet: Bool
    let cancel: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tick in
            L01PhoneLinkForm(
                phone: Binding(get: { model.phone }, set: { model.setPhone($0) }),
                code: Binding(get: { model.code }, set: { model.setCode($0) }),
                sending: model.state.work == .sendingCode,
                linking: model.state.work == .linking || model.state.work == .joining,
                sent: model.state.codeSent,
                unconfirmed: model.state.codeUnconfirmed,
                locked: model.isLocked(at: tick.date),
                error: model.error(at: tick.date)?.text(lang),
                cooldown: model.cooldown(at: tick.date),
                inSheet: inSheet,
                ask: model.ask,
                send: { model.send() },
                submit: { model.link() },
                answer: { value in
                    switch value {
                    case .join: model.join()
                    case .pay: model.continueToPay()
                    case .contact: model.contactSupport()
                    case .cancel: cancel()
                    }
                }
            )
        }
    }
}

/// From the profile: a sheet with 取消 leading (storyboard frame 7).
struct ProfilePhoneLinkSheet: View {
    @StateObject private var model: PhoneLinkFormModel
    private let finish: (CheinPhoneLinkResult) -> Void

    init(flow: AccountPhoneLinkFlow, finish: @escaping (CheinPhoneLinkResult) -> Void) {
        _model = StateObject(wrappedValue: PhoneLinkFormModel(flow: flow))
        self.finish = finish
    }

    var body: some View {
        NavigationStack {
            PhoneLinkFormView(model: model, inSheet: true) {
                model.close()
                finish(.closed)
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            model.onOutcome = { finish(CheinPhoneLinkResult($0)) }
            model.open(from: .profile)
        }
        .onDisappear { model.close() }
    }
}

extension CheinPhoneLinkResult {
    /// What a page may know about the ending: the masked number, never the full one.
    init(_ outcome: AccountPhoneLinkOutcome) {
        switch outcome {
        case .linked(let masked, let changed): self = .linked(maskedPhone: masked, memberChanged: changed)
        case .payWith(let phone): self = .payWith(maskedPhone: AccountPhoneMask.text(phone) ?? "")
        case .contactSupport(let reviewOpen): self = .contactSupport(reviewOpen: reviewOpen)
        case .expired: self = .expired
        case .signInAgain(let masked): self = .signInAgain(maskedPhone: masked)
        case .disabled: self = .unavailable
        case .signedOut: self = .closed
        }
    }
}
