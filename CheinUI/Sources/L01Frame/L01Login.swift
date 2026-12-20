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
    /// v1 is adults only (K02): asked once per device before any sign-in channel.
    @AppStorage("questify.ageGate.adult.v1") private var adultConfirmed = false
    @State private var askAge = false
    @State private var ageDeclined = false
    /// Prototype `login` (forms-1219g): phone → centred confirm card → one-time code.
    @State private var step: L01LoginStep = .phone
    @State private var stepSeeded = false
    @State private var confirming = false
    @State private var helpShown = false
    @State private var pickingCountry = false
    @State private var country = L01LoginCountry.all[0]

    private var submitting: Bool { state == "submitting" || state == "code-loading" }
    private var failed: Bool { state == "error" || state == "code-error" }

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

    // MARK: bindings

    private var phone: Binding<String> { channel?.phone ?? $session.loginPhone }
    private var code: Binding<String> { channel?.code ?? $session.loginCode }
    private var locked: Bool { channel?.locked == true }
    private var sending: Bool { channel?.sending ?? codeBusy }
    private var signingIn: Bool { channel?.signingIn ?? (submitting || loginBusy) }
    private var cooldown: Int { channel?.cooldown ?? 0 }
    private var phoneValid: Bool { CheinFieldRule.mobile.isValid(phone.wrappedValue) }
    private var help: (title: CheinCopy, body: CheinCopy) {
        step == .code
            ? (CheinCopy(zh: "收不到验证码？", en: "No code yet?"),
               CheinCopy(zh: "检查短信是否被拦截；60 秒后可以重新发送，也可以改用 Apple 登录。", en: "Check whether the SMS was filtered. You can resend after 60 seconds or sign in with Apple instead."))
            : (CheinCopy(zh: "为什么要手机号", en: "Why a phone number"),
               CheinCopy(zh: "手机号只用于登录和活动当天的联系，不会展示给其他玩家。", en: "Your number is only used to sign in and to reach you on event day. Other players never see it."))
    }

    private var phoneError: String? {
        guard step == .phone else { return nil }
        if let error = channel?.error { return error }
        if failed && channel == nil { return CheinCopy(zh: "请输入 11 位手机号", en: "Enter an 11-digit mobile number").text(lang) }
        return nil
    }

    private var codeError: String? {
        guard step == .code else { return nil }
        if let error = channel?.error { return error }
        if failed && channel == nil { return CheinCopy(zh: "验证码不对，请重新输入", en: "That code is wrong. Try again.").text(lang) }
        return nil
    }

    // MARK: pages

    private var form: some View {
        Group {
            switch step {
            case .phone: phonePage
            case .code: codePage
            }
        }
        .transition(.opacity)
        .animation(CheinMotion.push, value: step)
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .cheinConfirmCard(isPresented: $confirming, spec: confirmSpec) { sendCode() }
        .cheinInfoSheet(isPresented: $helpShown, title: help.title.text(lang), message: help.body.text(lang), button: CheinCopy(zh: "知道了", en: "Got it").text(lang))
        .sheet(isPresented: $pickingCountry) {
            CheinSearchSheet(
                title: CheinCopy(zh: "国家或地区", en: "Country or region").text(lang),
                options: (channel == nil ? L01LoginCountry.all : [L01LoginCountry.all[0]]).map { CheinPickerOption(id: $0.code, title: $0.name.text(lang), code: $0.code) },
                selectedID: country.code
            ) { picked in
                if let match = L01LoginCountry.all.first(where: { $0.code == picked.id }) { country = match }
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            openLegal(privacy: url.host == "privacy")
            return .handled
        })
        .cheinHaptic(.success, trigger: successes)
        .onAppear {
            if !stepSeeded {
                stepSeeded = true
                if state.hasPrefix("code") { step = .code }
            }
            if (failed || submitting || state.hasPrefix("code")) && session.loginPhone.isEmpty {
                session.loginPhone = failed && !state.hasPrefix("code") ? "138 0000 00" : "138 0000 0000"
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

    private var topBar: some View {
        HStack {
            CheinBackButton {
                if step == .code {
                    step = .phone
                } else {
                    session.back()
                }
            }
            Spacer()
            CheinHelpButton { helpShown = true }
        }
        .padding(.horizontal, CheinRadius.xs)
    }

    private var phonePage: some View {
        CheinFormPage(
            CheinCopy(zh: "登录城瘾", en: "Sign in to Chein").text(lang),
            subtitle: CheinCopy(zh: "同步票夹、俱乐部和印章", en: "Sync your wallet, clubs and stamps").text(lang),
            glow: true
        ) {
            CheinPickerField(
                CheinCopy(zh: "国家或地区", en: "Country or region").text(lang),
                value: country.name.text(lang),
                code: country.code
            ) { pickingCountry = true }
            .disabled(locked)
            CheinTextField(
                CheinCopy(zh: "手机号", en: "Phone number").text(lang),
                text: phone,
                helper: CheinCopy(zh: "仅用于登录和活动通知", en: "Only for sign-in and event notices").text(lang),
                rule: .mobile,
                error: phoneError,
                prefix: country.code,
                keyboard: .phone,
                submitLabel: .send,
                focus: $phoneFocus,
                onSubmit: requestCode
            )
            .disabled(locked)
            .accessibilityIdentifier("auth.phone")
        } dock: {
            CheinCapsuleButton(sendTitle.text(lang), isLoading: sending, haptic: .light) { requestCode() }
                .disabled(!phoneValid || locked || cooldown > 0)
                .accessibilityIdentifier("auth.sendCode")
            if let channel {
                channel.apple
            } else {
                CheinCapsuleButton(
                    CheinCopy(zh: "通过 Apple 登录", en: "Sign in with Apple").text(lang),
                    kind: .secondary,
                    isLoading: appleBusy,
                    systemImage: "apple.logo"
                ) { signIn(apple: true) }
            }
            CheinLegalLine(CheinCopy(
                zh: "继续即表示你同意 [用户协议](chein-legal://terms) 和 [隐私政策](chein-legal://privacy)",
                en: "By continuing you agree to the [User Agreement](chein-legal://terms) and [Privacy Policy](chein-legal://privacy)"
            ).text(lang))
        }
    }

    private var codePage: some View {
        CheinFormPage(
            CheinCopy(zh: "输入验证码", en: "Enter the code").text(lang),
            subtitle: CheinCopy(zh: "已发送到 \(country.code) \(Self.grouped(phone.wrappedValue))", en: "Sent to \(country.code) \(Self.grouped(phone.wrappedValue))").text(lang),
            glow: true
        ) {
            CheinOneTimeCode(code: code, error: codeError) { _ in signIn(apple: false) }
                .disabled(locked)
                .accessibilityIdentifier("auth.code")
            if channel == nil {
                CheinResendRow(hint: CheinCopy(zh: "没收到？", en: "Didn't get it?").text(lang), seconds: 57) { sendCode() }
            } else {
                CheinResendRow(hint: CheinCopy(zh: "没收到？", en: "Didn't get it?").text(lang), remaining: cooldown, isSending: sending) { sendCode() }
            }
        } dock: {
            CheinCapsuleButton(CheinCopy(zh: "登录", en: "Sign in").text(lang), isLoading: signingIn) { signIn(apple: false) }
                .disabled(code.wrappedValue.count != 6 || channel?.phoneEnabled == false || channel?.authenticated == true)
                .accessibilityIdentifier("auth.signIn")
            CheinCapsuleButton(CheinCopy(zh: "更换手机号", en: "Change number").text(lang), kind: .secondary, haptic: .light) {
                code.wrappedValue = ""
                step = .phone
            }
        }
    }

    private var confirmSpec: CheinConfirmSpec {
        CheinConfirmSpec(
            title: CheinCopy(zh: "把验证码发到这个号码？", en: "Send the code to this number?").text(lang),
            value: "\(country.code) \(Self.grouped(phone.wrappedValue))",
            badge: country.badge,
            legal: CheinCopy(zh: "我们会发送一条短信验证码，可能产生运营商短信费用。", en: "We'll text you a code. Your carrier may charge for the SMS.").text(lang),
            confirm: CheinCopy(zh: "确认", en: "Confirm").text(lang),
            back: CheinCopy(zh: "返回", en: "Go back").text(lang),
            confirmID: "auth.confirmSend"
        )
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

    private func requestCode() {
        guard phoneValid, !locked, cooldown <= 0, !sending else { return }
        phoneFocus = false
        confirming = true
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
        step = .code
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

fileprivate enum L01LoginStep: Hashable {
    case phone
    case code
}

/// Prototype COUNTRY list. The live channel signs in mainland numbers only, so it offers just the first row.
fileprivate struct L01LoginCountry: Hashable {
    let name: CheinCopy
    let code: String
    let badge: String

    static let all: [L01LoginCountry] = [
        L01LoginCountry(name: CheinCopy(zh: "中国大陆", en: "Mainland China"), code: "+86", badge: "CN"),
        L01LoginCountry(name: CheinCopy(zh: "中国香港", en: "Hong Kong"), code: "+852", badge: "HK"),
        L01LoginCountry(name: CheinCopy(zh: "中国澳门", en: "Macao"), code: "+853", badge: "MO"),
        L01LoginCountry(name: CheinCopy(zh: "中国台湾", en: "Taiwan"), code: "+886", badge: "TW"),
        L01LoginCountry(name: CheinCopy(zh: "新加坡", en: "Singapore"), code: "+65", badge: "SG"),
        L01LoginCountry(name: CheinCopy(zh: "日本", en: "Japan"), code: "+81", badge: "JP"),
        L01LoginCountry(name: CheinCopy(zh: "美国", en: "United States"), code: "+1", badge: "US"),
        L01LoginCountry(name: CheinCopy(zh: "英国", en: "United Kingdom"), code: "+44", badge: "GB"),
    ]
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

#Preview("login · code") {
    L01FrameShell(page: "login", state: "code").environment(\.cheinLoginHost, .preview)
}
