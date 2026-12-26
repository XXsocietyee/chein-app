import CheinDesign
import CheinRoute
import SwiftUI

/// The "link" use of `L01SignInForm`: a signed-in person proves a number (storyboard 1222, frames 7 and 8).
struct L01PhoneLinkUse {
    /// The profile shows the form as a sheet with 取消 leading. The checkout pushes it, so the system Back is there.
    let inSheet: Bool
    /// Too many tries: 绑定 and 重新发送 are off.
    let locked: Bool
    let cancel: () -> Void
}

/// The one question over the form (frames 10 and 11). It shows the masked number and nothing else about the other account.
public enum L01PhoneLinkAsk: Equatable, Sendable {
    case join(maskedPhone: String)
    /// Paying, with a support case open: 继续支付, 联系客服, 取消.
    case payOrContact
    /// From the profile, with a support case open: 联系客服, 取消.
    case contact
    /// No support case: neutral text, 联系客服, 取消.
    case contactOnly
}

public enum L01PhoneLinkCopy {
    static let title = CheinCopy(zh: "绑定手机号", en: "Link your phone")
    static let purpose = CheinCopy(zh: "用于支付和找回账号", en: "For payment and account recovery")
    static let link = CheinCopy(zh: "绑定", en: "Link")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let join = CheinCopy(zh: "合并账号", en: "Merge accounts")
    static let pay = CheinCopy(zh: "继续支付", en: "Continue to pay")
    static let contact = CheinCopy(zh: "联系客服", en: "Contact support")

    public static let wrongCode = CheinCopy(zh: "验证码错误或已过期", en: "The code is wrong or has expired")
    public static let tooManyTries = CheinCopy(zh: "尝试次数过多，请 5 分钟后重试", en: "Too many attempts. Try again in 5 minutes.")
    public static let dailyLimit = CheinCopy(zh: "今日验证码已达上限，请明天重试", en: "Daily code limit reached. Try again tomorrow.")
    public static let network = CheinCopy(zh: "网络错误，请重试", en: "Network error. Try again.")
    public static let invalidPhone = CheinCopy(zh: "请输入 11 位手机号", en: "Enter an 11-digit mobile number")
    public static let tooSoon = CheinCopy(zh: "操作过于频繁，请稍后重试", en: "Too many requests. Try again shortly.")
    public static let codeNotSent = CheinCopy(zh: "验证码发送失败，请稍后重试", en: "Couldn't send the code. Try again later.")
    public static let busy = CheinCopy(zh: "账号正在处理，请稍后重新验证", en: "Your account is busy. Verify again in a moment.")
    public static let refused = CheinCopy(zh: "操作失败，请稍后重试", en: "Request failed. Try again later.")
    public static let storage = CheinCopy(zh: "无法保存登录，请重新登录", en: "Your sign-in couldn't be saved. Sign in again.")

    static func title(_ ask: L01PhoneLinkAsk) -> CheinCopy {
        if case .join = ask { return CheinCopy(zh: "合并到一个账号？", en: "Merge into one account?") }
        return CheinCopy(zh: "该号码需由客服处理", en: "This number needs help from support")
    }

    static func message(_ ask: L01PhoneLinkAsk) -> CheinCopy {
        switch ask {
        case .join(let masked):
            CheinCopy(
                zh: "\(masked) 已有一个城瘾账号。两个账号会合并成一个：有内容的账号保留，空账号停用。",
                en: "\(masked) already has an account. The two become one: the account with content is kept, the empty one is closed."
            )
        case .payOrContact:
            CheinCopy(zh: "先付款，合并交给客服，两边都会保留。", en: "Pay now; support will merge the accounts. Both are kept.")
        case .contact:
            CheinCopy(zh: "合并交给客服，两边都会保留。", en: "Support will merge the accounts. Both are kept.")
        case .contactOnly:
            CheinCopy(zh: "请联系客服处理，现在还没有任何改动。", en: "Please contact support. Nothing has changed yet.")
        }
    }

    /// The masked number inside the message, spoken in two groups instead of as asterisks.
    static func spokenMessage(_ ask: L01PhoneLinkAsk, _ lang: CheinLang) -> String {
        let text = message(ask).text(lang)
        guard case .join(let masked) = ask else { return text }
        return text.replacingOccurrences(of: masked, with: CheinPhoneLinkText.spoken(masked))
    }
}

/// The link form for a host that owns the number, the code and the server calls (the app, or the review sample).
/// It has its own frame session: the pages that open it are not inside the frame shell.
public struct L01PhoneLinkForm: View {
    private let phone: Binding<String>
    private let code: Binding<String>
    private let sending: Bool
    private let linking: Bool
    private let sent: Bool
    private let unconfirmed: Bool
    private let locked: Bool
    private let error: String?
    private let cooldown: Int
    private let inSheet: Bool
    private let ask: L01PhoneLinkAsk?
    private let send: () -> Void
    private let submit: () -> Void
    private let answer: (Answer) -> Void
    @StateObject private var session = L01PhoneLinkForm.frameSession()
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinSheetDepth) private var depth

    public enum Answer: Sendable { case join, pay, contact, cancel }

    public init(
        phone: Binding<String>, code: Binding<String>, sending: Bool, linking: Bool, sent: Bool, unconfirmed: Bool = false, locked: Bool,
        error: String?, cooldown: Int, inSheet: Bool, ask: L01PhoneLinkAsk?,
        send: @escaping () -> Void, submit: @escaping () -> Void, answer: @escaping (Answer) -> Void
    ) {
        self.phone = phone
        self.code = code
        self.sending = sending
        self.linking = linking
        self.sent = sent
        self.unconfirmed = unconfirmed
        self.locked = locked
        self.error = error
        self.cooldown = cooldown
        self.inSheet = inSheet
        self.ask = ask
        self.send = send
        self.submit = submit
        self.answer = answer
    }

    /// `login` on top, so the form moves on and focuses as it does on the sign-in page.
    private static func frameSession() -> L01Session {
        let session = L01Session()
        session.rootID = "login"
        return session
    }

    public var body: some View {
        L01SignInForm(
            link: L01PhoneLinkUse(inSheet: inSheet, locked: locked, cancel: { answer(.cancel) }),
            phone: phone, code: code, sending: sending, signingIn: linking, sent: sent,
            unconfirmed: unconfirmed, error: error, cooldown: cooldown, send: send, submit: submit
        )
        .environmentObject(session)
        // The profile's sheet and the checkout's sheet: the fields take the kit's fill for a sheet.
        .environment(\.cheinSheetDepth, max(1, depth))
        .alert(
            ask.map { L01PhoneLinkCopy.title($0).text(lang) } ?? "",
            // The answer decides when it closes, so a button can never be mistaken for a cancel.
            isPresented: Binding(get: { ask != nil }, set: { _ in }),
            presenting: ask
        ) { ask in
            buttons(ask)
        } message: { ask in
            Text(L01PhoneLinkCopy.message(ask).text(lang))
                .accessibilityLabel(L01PhoneLinkCopy.spokenMessage(ask, lang))
        }
        .interactiveDismissDisabled(linking)
    }

    @ViewBuilder private func buttons(_ ask: L01PhoneLinkAsk) -> some View {
        switch ask {
        case .join:
            Button(L01PhoneLinkCopy.join.text(lang)) { answer(.join) }
        case .payOrContact:
            Button(L01PhoneLinkCopy.pay.text(lang)) { answer(.pay) }
            Button(L01PhoneLinkCopy.contact.text(lang)) { answer(.contact) }
        case .contact, .contactOnly:
            Button(L01PhoneLinkCopy.contact.text(lang)) { answer(.contact) }
        }
        Button(L01PhoneLinkCopy.cancel.text(lang), role: .cancel) { answer(.cancel) }
    }
}

/// The ground and the buttons of the form. Sign-in: the glow and the kit's dock. Linking a phone: the flat sheet
/// (proto `.lk`: #1C1C1E, no glow), and the buttons fade into that ground, not into the page's black.
struct L01FormGround<Dock: View>: ViewModifier {
    let linking: Bool
    @ViewBuilder let dock: () -> Dock
    @Environment(\.dynamicTypeSize) private var typeSize

    @ViewBuilder func body(content: Content) -> some View {
        if linking {
            content
                .background { CheinPresentationSurface().ignoresSafeArea() }
                .safeAreaInset(edge: .bottom, spacing: 0) { pinned }
        } else {
            content
                .background { CheinFlowGlow() }
                .cheinFormDock(dock)
        }
    }

    /// At the accessibility sizes the buttons follow the last field in the page (`L01PhoneLinkButtons`).
    @ViewBuilder private var pinned: some View {
        if !typeSize.isAccessibilitySize {
            VStack(spacing: CheinFormMetrics.buttonGap) { dock() }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinFormMetrics.dockTop)
                .padding(.bottom, CheinFormMetrics.dockBottom)
                .cheinBottomFade(overlapping: CheinFormMetrics.dockTop, ground: CheinColor.surface)
        }
    }
}

/// The link form's buttons inside the page, at the accessibility sizes.
struct L01PhoneLinkButtons<Dock: View>: View {
    @ViewBuilder let dock: () -> Dock

    var body: some View {
        VStack(spacing: CheinFormMetrics.buttonGap) { dock() }
            .frame(maxWidth: .infinity)
            .padding(.top, CheinFormMetrics.dockTop)
    }
}

/// 国家或地区 as plain information: only mainland numbers can be linked, and a picker would be a sheet on a sheet.
struct L01PhoneLinkCountry: View {
    let region: L01PhoneRegion
    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinSheetDepth) private var depth
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinFormMetrics.buttonGap) {
            VStack(alignment: .leading, spacing: 2) {
                Text(CheinCopy(zh: "国家或地区", en: "Country or region").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(palette.textSecondary)
                Text(region.name.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(palette.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(region.dialCode)
                .font(.chein(.subhead))
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.horizontal, CheinFormMetrics.fieldInset)
        .padding(.vertical, CheinFormMetrics.codeGap)
        .frame(minHeight: CheinFormMetrics.fieldHeight)
        .background(palette.fieldRest(inSheet: depth > 0), in: Capsule(style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// 取消 leading while the form is a sheet. On the code step it goes back one step, to the number.
struct L01PhoneLinkCancel: ViewModifier {
    let link: L01PhoneLinkUse?
    let busy: Bool
    let codeStep: Bool
    let backToNumber: () -> Void
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        if let link, link.inSheet {
            content.toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L01PhoneLinkCopy.cancel.text(lang), role: .cancel) {
                        if codeStep { backToNumber() } else { link.cancel() }
                    }
                    .disabled(busy)
                    .accessibilityIdentifier("auth.link.cancel")
                }
            }
        } else {
            content
        }
    }
}

#if DEBUG
/// The form with a simulated server, for the review host. `000000` is a wrong code; any other six digits pass.
struct L01PhoneLinkSampleForm: View {
    let state: String
    let checkout: Bool
    let finish: (CheinPhoneLinkResult) -> Void
    @State private var phone: String
    @State private var code: String
    @State private var sent: Bool
    @State private var busy = false
    @State private var error: CheinCopy?
    @State private var ask: L01PhoneLinkAsk?
    @Environment(\.cheinLang) private var lang

    private static let number = "13800008001"

    init(state: String, checkout: Bool, finish: @escaping (CheinPhoneLinkResult) -> Void) {
        self.state = state
        self.checkout = checkout
        self.finish = finish
        let start = Self.start(state, checkout: checkout)
        _phone = State(initialValue: state == "link-phone" || !CheinPhoneLinkSample.formStates.contains(state) ? "" : Self.number)
        _code = State(initialValue: start.code)
        _sent = State(initialValue: start.sent)
        _error = State(initialValue: start.error)
        _ask = State(initialValue: start.ask)
    }

    static func start(_ state: String, checkout: Bool) -> (sent: Bool, code: String, error: CheinCopy?, ask: L01PhoneLinkAsk?) {
        switch state {
        case "link-phone-daily": (false, "", L01PhoneLinkCopy.dailyLimit, nil)
        case "link-code": (true, "48", nil, nil)
        case "link-code-wrong": (true, "", L01PhoneLinkCopy.wrongCode, nil)
        case "link-code-locked": (true, "", L01PhoneLinkCopy.tooManyTries, nil)
        case "link-code-daily": (true, "", L01PhoneLinkCopy.dailyLimit, nil)
        case "link-code-offline": (true, "482913", L01PhoneLinkCopy.network, nil)
        case "link-join", "link-join-empty": (true, "", nil, .join(maskedPhone: CheinPhoneLinkSample.maskedPhone))
        case "link-both": (true, "", nil, checkout ? .payOrContact : .contact)
        case "link-frozen": (true, "", nil, .contactOnly)
        default: (false, "", nil, nil)
        }
    }

    var body: some View {
        L01PhoneLinkForm(
            phone: Binding(get: { phone }, set: { phone = $0; sent = false; error = nil }),
            code: Binding(get: { code }, set: { code = $0; if !locked { error = nil } }),
            sending: busy && !sent, linking: busy && sent, sent: sent, locked: locked, error: error?.text(lang),
            cooldown: state == "link-code" ? 56 : 0, inSheet: !checkout, ask: ask,
            send: { run { sent = true } },
            submit: { run(check) },
            answer: { value in
                ask = nil
                switch value {
                case .join: finish(.linked(maskedPhone: CheinPhoneLinkSample.maskedPhone, memberChanged: state != "link-join-empty"))
                case .pay: finish(.payWith(maskedPhone: CheinPhoneLinkSample.maskedPhone))
                case .contact: finish(.contactSupport(reviewOpen: state == "link-both"))
                case .cancel: finish(.closed)
                }
            }
        )
    }

    private var locked: Bool { state == "link-code-locked" }

    private func check() {
        if code == "000000" {
            code = ""
            error = L01PhoneLinkCopy.wrongCode
        } else {
            finish(.linked(maskedPhone: CheinPhoneLinkSample.maskedPhone, memberChanged: false))
        }
    }

    private func run(_ done: @escaping @MainActor () -> Void) {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            busy = false
            done()
        }
    }
}

public enum L01PhoneLinkSampleHost {
    /// `CheinApp.install` hands this to `CheinPhoneLinkSample.form`.
    @MainActor public static func form(_ state: String, _ checkout: Bool, _ finish: @escaping (CheinPhoneLinkResult) -> Void) -> AnyView {
        AnyView(L01PhoneLinkSampleForm(state: state, checkout: checkout, finish: finish))
    }
}

#Preview("link · number") {
    L01PhoneLinkSampleForm(state: "link-phone-filled", checkout: false) { _ in }
}

#Preview("link · code") {
    L01PhoneLinkSampleForm(state: "link-code", checkout: false) { _ in }
}
#endif
