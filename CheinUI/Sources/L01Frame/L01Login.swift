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
    @FocusState private var phoneFocus: Bool
    @State private var codeBusy = false
    @State private var loginBusy = false
    @State private var appleBusy = false
    @State private var codeTask: Task<Void, Never>?
    @State private var signInTask: Task<Void, Never>?
    @State private var successes = 0
    /// v1 is adults only (K02): asked once per device, when the player first taps a sign-in action
    /// (prototype `login` → `age-gate` after the tap, so the page itself opens clean).
    @AppStorage("questify.ageGate.adult.v1") private var adultConfirmed = false
    @State private var askAge = false
    @State private var ageDeclined = false
    @State private var pendingAction: L01LoginAction?
    @FocusState private var codeFocus: Bool

    private var submitting: Bool { state == "submitting" }
    private var failed: Bool { state == "error" }

    public var body: some View {
        if ageDeclined {
            ageDeclinedView
        } else {
            form
                .alert(CheinCopy(zh: "你已年满 18 周岁吗？", en: "Are you 18 or older?").text(lang), isPresented: $askAge) {
                    Button(CheinCopy(zh: "已满 18 周岁", en: "I'm 18 or older").text(lang)) {
                        adultConfirmed = true
                        if let action = pendingAction { run(action) }
                        pendingAction = nil
                    }
                    Button(CheinCopy(zh: "未满 18 周岁", en: "I'm under 18").text(lang), role: .cancel) {
                        pendingAction = nil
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

    // MARK: bindings

    private var phone: Binding<String> { channel?.phone ?? $session.loginPhone }
    private var code: Binding<String> { channel?.code ?? $session.loginCode }
    private var locked: Bool { channel?.locked == true }
    private var sending: Bool { channel?.sending ?? codeBusy }
    private var signingIn: Bool { channel?.signingIn ?? (submitting || loginBusy) }
    private var cooldown: Int { channel?.cooldown ?? 0 }
    private var phoneValid: Bool { CheinFieldRule.mobile.isValid(phone.wrappedValue) }

    /// Prototype `.a1-foot-err` under the group.
    private var errorLine: String? {
        if let error = channel?.error { return error }
        if failed && channel == nil { return CheinCopy(zh: "验证码错误，请重新获取", en: "Wrong code. Get a new one.").text(lang) }
        return nil
    }

    // MARK: page (prototype zzz-a1-roots-1219f `login`: one inset group, Apple first, phone second)

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                CheinFormHeader(
                    CheinCopy(zh: "登录城瘾", en: "Sign in to Chein").text(lang),
                    subtitle: CheinCopy(zh: "同步票夹、俱乐部和印章", en: "Sync your wallet, clubs and stamps").text(lang)
                )
                group
                    .padding(.top, CheinFormMetrics.titleToFirstField)
                if let errorLine {
                    Text(errorLine)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.destructive)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs)
                        .accessibilityIdentifier("auth.error")
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 2)
            .padding(.bottom, CheinSpace.side)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { CheinColor.ground.ignoresSafeArea() }
        .cheinFormDock { dock }
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .environment(\.openURL, OpenURLAction { url in
            openLegal(privacy: url.host == "privacy")
            return .handled
        })
        .cheinHaptic(.success, trigger: successes)
        .onAppear {
            if (failed || submitting) && session.loginPhone.isEmpty { session.loginPhone = "138 0000 0000" }
            if (failed || submitting) && session.loginCode.isEmpty { session.loginCode = "482913" }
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

    private var topBar: some View {
        HStack {
            CheinBackButton { session.back() }
            Spacer()
        }
        .padding(.horizontal, CheinRadius.xs)
    }

    /// `.a1-form`: 手机号 / 验证码 in one card, 56 pt rows, 64 pt leading labels, hairline inset 16 pt.
    private var group: some View {
        VStack(spacing: 0) {
            groupRow(CheinCopy(zh: "手机号", en: "Phone")) {
                TextField(
                    "",
                    text: phone,
                    prompt: Text("138 0000 0000").foregroundStyle(CheinColor.placeholder)
                )
                #if os(iOS)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
                #endif
                .submitLabel(.next)
                .focused($phoneFocus)
                .onSubmit { codeFocus = true }
                .accessibilityLabel(Text(CheinCopy(zh: "手机号", en: "Phone number").text(lang)))
                .accessibilityIdentifier("auth.phone")
            }
            Rectangle()
                .fill(CheinColor.separator)
                .frame(height: 0.5)
                .padding(.leading, CheinSpace.side)
            groupRow(CheinCopy(zh: "验证码", en: "Code")) {
                TextField(
                    "",
                    text: code,
                    prompt: Text(CheinCopy(zh: "6 位数字", en: "6 digits").text(lang)).foregroundStyle(CheinColor.placeholder)
                )
                #if os(iOS)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                #endif
                .submitLabel(.go)
                .focused($codeFocus)
                .onSubmit { gate(.phone) }
                .onChange(of: code.wrappedValue) { _, value in
                    let digits = String(value.filter(\.isNumber).prefix(6))
                    if digits != value { code.wrappedValue = digits }
                }
                .accessibilityLabel(Text(CheinCopy(zh: "验证码", en: "Verification code").text(lang)))
                .accessibilityIdentifier("auth.code")
                sendChip
            }
        }
        .disabled(locked)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func groupRow<Field: View>(_ label: CheinCopy, @ViewBuilder field: () -> Field) -> some View {
        HStack(spacing: CheinRadius.s) {
            Text(label.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: 64, alignment: .leading)
                .accessibilityHidden(true)
            HStack(spacing: CheinRadius.xs) { field() }
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .tint(CheinColor.accent)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinFormMetrics.rowHeight)
    }

    /// `.btn.secondary.small` 获取验证码 inside the code row.
    private var sendChip: some View {
        Button { gate(.send) } label: {
            ZStack {
                Text(sendTitle.text(lang))
                    .opacity(sending ? 0 : 1)
                if sending {
                    ProgressView().tint(CheinColor.textPrimary).accessibilityHidden(true)
                }
            }
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(phoneValid && cooldown <= 0 ? CheinColor.textPrimary : CheinColor.textTertiary)
            .lineLimit(1)
            .padding(.horizontal, CheinRadius.s)
            .frame(minHeight: 32)
            .background(CheinColor.strong, in: Capsule(style: .continuous))
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(CheinPressStyle(.pill))
        .disabled(!phoneValid || locked || cooldown > 0 || sending)
        .fixedSize()
        .accessibilityIdentifier("auth.sendCode")
    }

    @ViewBuilder private var dock: some View {
        if let channel, let apple = channel.apple {
            // The host owns Sign in with Apple; until the age question is answered it stays inert and a tap asks first.
            apple
                .disabled(!adultConfirmed)
                .overlay {
                    if !adultConfirmed {
                        Button { gate(.hostApple) } label: {
                            Color.clear.contentShape(Capsule(style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "通过 Apple 登录", en: "Sign in with Apple").text(lang)))
                    }
                }
        } else if channel == nil {
            Button { gate(.apple) } label: {
                ZStack {
                    HStack(spacing: CheinRadius.xs) {
                        Image(systemName: "apple.logo")
                        Text(CheinCopy(zh: "通过 Apple 登录", en: "Sign in with Apple").text(lang))
                    }
                    .opacity(appleBusy ? 0 : 1)
                    if appleBusy { ProgressView().tint(CheinColor.primaryText).accessibilityHidden(true) }
                }
                .font(.chein(.body, weight: .semibold))
                // Sign in with Apple is white on dark (Apple HIG; prototype `.a1-apple{background:#fff;color:#000}`).
                .foregroundStyle(Color.black)
                .frame(maxWidth: .infinity, minHeight: CheinFormMetrics.buttonHeight)
                .background(Color.white, in: Capsule(style: .continuous))
                .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(CheinPressStyle(.card))
            .accessibilityIdentifier("auth.apple")
        }
        CheinCapsuleButton(CheinCopy(zh: "登录", en: "Sign in").text(lang), kind: .secondary, isLoading: signingIn) { gate(.phone) }
            .disabled(code.wrappedValue.count != 6 || !phoneValid || channel?.phoneEnabled == false || channel?.authenticated == true)
            .accessibilityIdentifier("auth.signIn")
        legal
    }

    /// `.a1-login .legal`: 13 pt ink2, the two documents as accent links.
    private var legal: some View {
        let markdown = CheinCopy(
            zh: "登录即表示同意 [用户协议](chein-legal://terms) 和 [隐私政策](chein-legal://privacy)",
            en: "By signing in you agree to the [User Agreement](chein-legal://terms) and [Privacy Policy](chein-legal://privacy)"
        ).text(lang)
        return Text((try? AttributedString(markdown: markdown)) ?? AttributedString(markdown))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .tint(CheinColor.accent)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
    }

    private var sendTitle: CheinCopy {
        if cooldown > 0 {
            return CheinCopy(zh: "\(cooldown) 秒后可重新获取", en: "Resend in \(cooldown)s")
        }
        return CheinCopy(zh: "获取验证码", en: "Get code")
    }

    /// 138 0000 0000
    static func grouped(_ raw: String) -> String {
        let digits = raw.filter(\.isNumber)
        guard digits.count > 3 else { return digits }
        var out = ""
        for (index, char) in digits.enumerated() {
            if index == 3 || index == 7 { out.append(" ") }
            out.append(char)
        }
        return out
    }

    private func openLegal(privacy: Bool) {
        if let channel { channel.legal(privacy) }
        else { session.open(CheinLink.to("legal")) }
    }

    /// Every sign-in action passes the one-time age question first (K02).
    private func gate(_ action: L01LoginAction) {
        guard adultConfirmed else {
            phoneFocus = false
            codeFocus = false
            pendingAction = action
            askAge = true
            return
        }
        run(action)
    }

    private func run(_ action: L01LoginAction) {
        switch action {
        case .send:
            guard phoneValid, !locked, cooldown <= 0, !sending else { return }
            sendCode()
        case .phone: signIn(apple: false)
        case .apple: signIn(apple: true)
        // The host's own button is enabled now; the player taps it again.
        case .hostApple: break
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

    private func codeSent() {
        successes += 1
        session.toast(CheinCopy(zh: "验证码已发送", en: "Verification code sent"))
        codeFocus = true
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
            channel.submit()
            return
        }
        guard !submitting, !loginBusy, !appleBusy else { return }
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

fileprivate enum L01LoginAction: Hashable {
    case send
    case phone
    case apple
    case hostApple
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
