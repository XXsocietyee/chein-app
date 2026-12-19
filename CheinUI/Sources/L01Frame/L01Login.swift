import CheinDesign
import SwiftUI

struct L01UnavailableLogin: View {
    @EnvironmentObject private var session: L01Session

    var body: some View {
        VStack {
            CheinBackButton { session.back() }
            L01Text(CheinCopy(zh: "暂时无法登录", en: "Sign-in is unavailable"))
        }
    }
}

/// The app owns credentials and consent. Only the standalone prototype simulates responses.
public struct L01SignInForm: View {
    private struct Channel {
        let phone: Binding<String>
        let code: Binding<String>
        let sending: Bool
        let signingIn: Bool
        let sent: Bool
        let authenticated: Bool
        let error: String?
        let cooldown: Int
        let phoneEnabled: Bool
        let send: () -> Void
        let submit: () -> Void
        let apple: AnyView?
        let legal: (Bool) -> Void

        var locked: Bool { !phoneEnabled || sending || signingIn || authenticated }
    }

    private let state: String
    private let channel: Channel?

    init(previewState: String) {
        state = previewState
        channel = nil
    }

    public init(
        phone: Binding<String>, code: Binding<String>, sending: Bool, signingIn: Bool,
        sent: Bool, authenticated: Bool, error: String?, cooldown: Int, phoneEnabled: Bool = true,
        send: @escaping () -> Void, submit: @escaping () -> Void,
        apple: AnyView?, legal: @escaping (_ privacy: Bool) -> Void
    ) {
        state = "normal"
        channel = Channel(
            phone: phone, code: code, sending: sending, signingIn: signingIn, sent: sent,
            authenticated: authenticated, error: error, cooldown: cooldown, phoneEnabled: phoneEnabled,
            send: send, submit: submit, apple: apple, legal: legal
        )
    }

    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @FocusState private var focus: L01LoginFocus?
    @State private var codeBusy = false
    @State private var loginBusy = false
    @State private var appleBusy = false
    @State private var codeTask: Task<Void, Never>?
    @State private var signInTask: Task<Void, Never>?
    @State private var successes = 0
    /// v1 is adults only (K02): asked once per device before any sign-in channel.
    @AppStorage("questify.ageGate.adult.v1") private var adultConfirmed = false
    @State private var askAge = false
    @State private var ageDeclined = false

    private var submitting: Bool { state == "submitting" }
    private var failed: Bool { state == "error" }

    public var body: some View {
        if ageDeclined {
            ageDeclinedView
        } else {
            form
                .allowsHitTesting(adultConfirmed)
                .task {
                    guard !adultConfirmed, (try? await Task.sleep(for: .seconds(L01Time.pushSettle))) != nil else { return }
                    askAge = !adultConfirmed
                }
                .alert(CheinCopy(zh: "你已年满 18 周岁吗？", en: "Are you 18 or older?").text(lang), isPresented: $askAge) {
                    Button(CheinCopy(zh: "已满 18 周岁", en: "I'm 18 or older").text(lang)) { adultConfirmed = true }
                    Button(CheinCopy(zh: "未满 18 周岁", en: "I'm under 18").text(lang), role: .cancel) {
                        cancelSignIn()
                        ageDeclined = true
                    }
                } message: {
                    Text(CheinCopy(zh: "城瘾目前只面向 18 周岁及以上的用户。", en: "Chein is currently for people 18 and older.").text(lang))
                }
        }
    }

    private var ageDeclinedView: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    CheinBackButton { session.back() }
                    Spacer()
                }
                .padding(.horizontal, CheinRadius.xs)
                L01Empty(
                    title: CheinCopy(zh: "暂时无法注册", en: "You can't sign up yet"),
                    detail: CheinCopy(zh: "城瘾目前只面向 18 周岁及以上的用户。", en: "Chein is currently for people 18 and older."),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    action: { session.back() }
                )
            }
        }
        .background { CheinAmbientGround() }
    }

    private var form: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    CheinBackButton { session.back() }
                    Spacer()
                }
                .padding(.horizontal, CheinRadius.xs)
                L01Text(CheinCopy(zh: "登录城瘾", en: "Sign in to Chein"))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs)
                    .accessibilityAddTraits(.isHeader)
                // `.subtitle`: 15 px, ink2.
                L01Text(CheinCopy(zh: "同步你的票夹、俱乐部和城市印记", en: "Sync your wallet, clubs, and city stamps"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s)
                    .padding(.bottom, CheinSpace.titleToContent)
                phoneField.disabled(channel?.locked == true)
                codeField.disabled(channel?.locked == true)
                if let error = channel?.error {
                    Text(error)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.destructive)
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityIdentifier("auth.error")
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .scrollDismissesKeyboard(.interactively)
        // `.dock`: the legal line, then 登录 and Apple, pinned at the bottom (rides above the keyboard).
        .safeAreaInset(edge: .bottom, spacing: 0) {
            actions
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinRadius.s)
        }
        .background { CheinAmbientGround() }
        .cheinHaptic(.success, trigger: successes)
        .onAppear {
            if (failed || submitting) && session.loginPhone.isEmpty {
                session.loginPhone = "138 0000 0000"
            }
        }
        .onChange(of: channel?.authenticated, initial: true) { _, verified in
            if verified == true { session.finishLogin(authenticated: true) }
        }
        .onChange(of: channel?.sent) { _, sent in
            if sent == true && session.currentID == "login" { codeSent() }
        }
        .onDisappear { cancelSignIn() }
        .onChange(of: session.currentID) { _, page in
            if page != "login" { cancelSignIn() }
        }
    }

    private func cancelSignIn() {
        codeTask?.cancel()
        codeTask = nil
        codeBusy = false
        signInTask?.cancel()
        signInTask = nil
        loginBusy = false
        appleBusy = false
    }

    // MARK: fields

    private var phoneField: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L01LoginField(
                label: CheinCopy(zh: "手机号", en: "Phone number"),
                placeholder: CheinCopy(zh: "请输入手机号", en: "Enter a phone number"),
                text: channel?.phone ?? $session.loginPhone,
                error: failed,
                kind: .phone
            )
            .focused($focus, equals: .phone)
            .submitLabel(.next)
            .onSubmit { focus = .code }
            L01Text(failed
                ? CheinCopy(zh: "验证码错误，请重新获取", en: "Wrong verification code. Request a new one")
                : CheinCopy(zh: "我们会发送 6 位验证码", en: "We'll send a 6-digit code"))
                .font(.chein(.caption))
                .foregroundStyle(failed ? CheinColor.destructive : CheinColor.textSecondary)
                .padding(.horizontal, CheinRadius.xs)
                .accessibilityAddTraits(failed ? .isStaticText : [])
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
    }

    private var codeField: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            L01LoginField(
                label: CheinCopy(zh: "验证码", en: "Verification code"),
                placeholder: CheinCopy(zh: "6 位验证码", en: "6-digit code"),
                text: channel?.code ?? $session.loginCode,
                error: false,
                kind: .code
            )
            .focused($focus, equals: .code)
            .submitLabel(.go)
            .onSubmit { signIn(apple: false) }
            L01LoginPill(
                title: codeTitle,
                primary: false,
                compact: true,
                busy: channel?.sending ?? codeBusy,
                identifier: "auth.sendCode"
            ) { sendCode() }
            .disabled((channel?.cooldown ?? 0) > 0)
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
    }

    // MARK: actions

    private var actions: some View {
        VStack(spacing: CheinRadius.s) {
            legal
            L01LoginPill(
                title: CheinCopy(zh: "登录", en: "Sign in"),
                primary: true,
                compact: false,
                busy: channel?.signingIn ?? (submitting || loginBusy),
                busyLabel: CheinCopy(zh: "正在登录", en: "Signing in"),
                identifier: "auth.signIn"
            ) { signIn(apple: false) }
            .disabled(channel?.locked == true)
            if let channel {
                channel.apple
            } else {
                L01LoginPill(
                    title: CheinCopy(zh: "通过 Apple 登录", en: "Sign in with Apple"),
                    symbol: "apple.logo",
                    primary: false,
                    compact: false,
                    busy: appleBusy
                ) { signIn(apple: true) }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var legal: some View {
        let head = Text(CheinCopy(zh: "登录即表示同意", en: "By logging in, you agree to").text(lang))
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textTertiary)
        let links = HStack(spacing: CheinRadius.xs / 2) {
            legalLink(CheinCopy(zh: "用户协议", en: "User Agreement"))
            Text(lang == .en ? "and" : "和")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
            legalLink(CheinCopy(zh: "隐私政策", en: "Privacy policy"), privacy: true)
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: CheinRadius.xs / 2) {
                head
                links
            }
            VStack(spacing: 0) {
                head.multilineTextAlignment(.center)
                links
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func legalLink(_ title: CheinCopy, privacy: Bool = false) -> some View {
        Button {
            if let channel { channel.legal(privacy) }
            else { session.open(CheinLink.to("legal")) }
        } label: {
            Text(title.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .underline()
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle(scale: 0.94))
    }

    private var codeTitle: CheinCopy {
        if let seconds = channel?.cooldown, seconds > 0 {
            return CheinCopy(zh: "\(seconds) 秒后重发", en: "Resend in \(seconds)s")
        }
        return CheinCopy(zh: "获取验证码", en: "Get verification code")
    }

    private func codeSent() {
        successes += 1
        session.toast(CheinCopy(zh: "验证码已发送", en: "Verification code sent"))
        focus = .code
    }

    private func sendCode() {
        if let channel {
            guard !channel.locked, channel.cooldown <= 0 else { return }
            channel.send()
            return
        }
        guard !codeBusy else { return }
        codeBusy = true
        codeTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: L01LoginTiming.busy)
            guard !Task.isCancelled else { return }
            codeTask = nil
            codeBusy = false
            if session.currentID == "login" { codeSent() }
        }
    }

    /// Prototype: 0.9 s busy, success haptic, then 我的 — or, when an earlier page sent the player here,
    /// back to that page with "已登录，继续「…」" (zz-discover.js).
    private func signIn(apple: Bool) {
        if let channel {
            guard !apple, !channel.locked else { return }
            focus = nil
            channel.submit()
            return
        }
        guard !submitting, !loginBusy, !appleBusy else { return }
        focus = nil
        if apple { appleBusy = true } else { loginBusy = true }
        signInTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: L01LoginTiming.busy)
            guard !Task.isCancelled else { return }
            signInTask = nil
            loginBusy = false
            appleBusy = false
            guard session.currentID == "login" else { return }
            successes += 1
            session.finishLogin(authenticated: true)
        }
    }

}

fileprivate enum L01LoginTiming {
    /// `data-busy` in proto.js: 900 ms.
    static let busy: UInt64 = 900_000_000
}

fileprivate enum L01LoginFocus: Hashable {
    case phone
    case code
}

/// The prototype's `.field`: label floats inside the 62 pt box at the top-left, 22 pt continuous radius,
/// red-tinted fill when `.err`.
fileprivate struct L01LoginField: View {
    enum Kind { case phone, code }
    let label: CheinCopy
    let placeholder: CheinCopy
    @Binding var text: String
    let error: Bool
    let kind: Kind
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.text(lang))
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.textTertiary)
            field
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .tint(CheinColor.textPrimary)
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.xs + 2)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .background(error ? CheinColor.destructive.opacity(0.2) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .animation(CheinMotion.glass, value: error)
    }

    @ViewBuilder
    private var field: some View {
        rawField
            .accessibilityLabel(Text(label.text(lang)))
            .accessibilityIdentifier(kind == .phone ? "auth.phone" : "auth.code")
    }

    @ViewBuilder
    private var rawField: some View {
        switch kind {
        case .phone:
            #if os(iOS)
            TextField(placeholder.text(lang), text: $text)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
            #else
            TextField(placeholder.text(lang), text: $text)
            #endif
        case .code:
            #if os(iOS)
            TextField(placeholder.text(lang), text: $text)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
            #else
            TextField(placeholder.text(lang), text: $text)
            #endif
        }
    }
}

/// White (primary) or grey (secondary) pill that swaps its label for the prototype's spinner while busy.
fileprivate struct L01LoginPill: View {
    let title: CheinCopy
    var symbol: String? = nil
    let primary: Bool
    let compact: Bool
    let busy: Bool
    var busyLabel: CheinCopy? = nil
    var identifier: String? = nil
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                HStack(spacing: CheinRadius.xs) {
                    if let symbol {
                        Image(systemName: symbol)
                            .font(.chein(.body, weight: .semibold))
                    }
                    Text(title.text(lang))
                        .font(.chein(compact ? .footnote : .body, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, compact ? CheinSpace.side : CheinSpace.side + 6)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? CheinHit.minimum : CheinSpace.cta)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .contentShape(Capsule())
            .animation(CheinMotion.glass, value: busy)
        }
        .buttonStyle(L01PressStyle(scale: 0.96))
        .allowsHitTesting(!busy)
        .cheinHaptic(compact ? .light : .medium, trigger: taps)
        .accessibilityLabel(Text((busy ? (busyLabel ?? title) : title).text(lang)))
        .modifier(L01OptionalIdentifier(id: identifier))
        .accessibilityAddTraits(busy ? .updatesFrequently : [])
    }
}

#Preview("login") {
    L01FrameShell(page: "login", state: "normal").environment(\.cheinLoginHost, .preview)
}

#Preview("login · error") {
    L01FrameShell(page: "login", state: "error").environment(\.cheinLoginHost, .preview)
}

#Preview("login · submitting") {
    L01FrameShell(page: "login", state: "submitting").environment(\.cheinLoginHost, .preview)
}
