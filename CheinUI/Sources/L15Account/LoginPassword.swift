import CheinDesign
import CheinRoute
import SwiftUI

// 设置 → 登录密码 (chengyin docs/api/password-sign-in.md): the row in 设置 and the page that sets the password.
// The app owns the code, the password and the server calls; this lane only draws them.

public struct L15LoginPasswordStatus: Sendable, Equatable {
    public let isSet: Bool
    public init(isSet: Bool) { self.isSet = isSet }
}

/// How the page ended.
public enum L15LoginPasswordResult: Sendable, Equatable {
    case saved
    /// The server does not offer it to this member any more: the row goes.
    case unavailable
    /// The sign-in ended; nothing changed.
    case closed
}

/// Registered by the app (`CheinData.register((any L15LoginPasswordData).self, …)`).
@MainActor public protocol L15LoginPasswordData: AnyObject {
    /// nil hides the row: the server has it off, the member has no bound number, or it cannot be read.
    func loginPasswordStatus() async -> L15LoginPasswordStatus?
    /// `L15LoginPasswordForm` with the live state; nil without a signed-in member.
    func loginPasswordForm(finish: @escaping (L15LoginPasswordResult) -> Void) -> AnyView?
}

@MainActor enum L15LoginPassword {
    static let page = "login-password"
    static var data: (any L15LoginPasswordData)? { CheinData.resolve((any L15LoginPasswordData).self) }

    /// Live: the provider's answer. No provider: only the two sample states of 设置 show the row.
    static func status(state: String) async -> L15LoginPasswordStatus? {
        if let data { return await data.loginPasswordStatus() }
        #if DEBUG
        if CheinData.samplesAllowed, LoginPasswordSample.settingsStates.contains(state) {
            return L15LoginPasswordStatus(isSet: state == "password-set")
        }
        #endif
        return nil
    }
}

public enum LoginPasswordCopy {
    static let title = C("登录密码", "Password")
    static let set = C("已设置", "Set")
    static let notSet = C("未设置", "Not set")
    static let code = C("短信验证码", "SMS verification code")
    static let getCode = C("获取验证码", "Get code")
    static let newPassword = C("新密码", "New password")
    static let helper = C("至少 8 位", "At least 8 characters")
    static let save = C("保存", "Save")
    static let saveNote = C("保存后，其他设备将退出登录", "Saving signs out your other devices")
    static let saved = C("密码已保存，其他设备已退出登录", "Password saved. Other devices signed out.")
    static let unavailable = C("登录密码暂不可用", "Password is unavailable")
    static let codeSent = C("验证码已发送", "Code sent")
    static func resendIn(_ seconds: Int) -> CheinCopy {
        C("\(seconds) 秒后重新获取", seconds == 1 ? "Resend in 1 second" : "Resend in \(seconds) seconds")
    }

    public static let wrongCode = C("验证码错误或已过期", "Incorrect or expired code")
    public static let tooSimple = C("密码至少 8 位，不能过于简单", "Use at least 8 characters and avoid common passwords")
    public static let tooLong = C("密码过长", "Password is too long")
    public static let codeNotSent = C("验证码未发送，请稍后重试", "Code not sent. Try again later.")
    public static let tooSoon = C("操作过于频繁，请稍后重试", "Too many requests. Try again shortly.")
    public static let dailyLimit = C("今日验证码已达上限，请明天重试", "Daily code limit reached. Try again tomorrow.")
    public static let network = C("网络错误，请重试", "Network error. Try again.")
    public static let answerLost = C("网络错误，请重新获取验证码", "Network error. Get a new code.")
    public static let refused = C("操作失败，请稍后重试", "Request failed. Try again later.")
}

/// The page 登录密码.
struct LoginPasswordScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String

    var body: some View {
        AccountScreen {
            AccountNav()
            if let form = L15LoginPassword.data?.loginPasswordForm(finish: finish) {
                form
            } else {
                #if DEBUG
                if CheinData.samplesAllowed, L15LoginPassword.data == nil {
                    LoginPasswordSampleForm(state: state, finish: finish)
                } else {
                    unavailable
                }
                #else
                unavailable
                #endif
            }
        }
    }

    private var unavailable: some View {
        AccountStatus(systemImage: "key", title: LoginPasswordCopy.unavailable)
    }

    private func finish(_ result: L15LoginPasswordResult) {
        hub.back(haptic: false)
        switch result {
        case .saved: hub.say(LoginPasswordCopy.saved)
        case .unavailable: hub.say(LoginPasswordCopy.unavailable, haptic: .warning)
        case .closed: break
        }
    }
}

/// Masked number, code with its send button, new password, 保存. Driven by plain values.
public struct L15LoginPasswordForm: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    private let maskedPhone: String?
    private let code: Binding<String>
    private let password: Binding<String>
    private let codeError: CheinCopy?
    private let passwordError: CheinCopy?
    private let codeSent: Bool
    private let cooldown: Int
    private let sending: Bool
    private let saving: Bool
    private let send: () -> Void
    private let save: () -> Void
    @FocusState private var codeFocus: Bool

    public init(maskedPhone: String?, code: Binding<String>, password: Binding<String>, codeError: CheinCopy?, passwordError: CheinCopy?,
                codeSent: Bool, cooldown: Int, sending: Bool, saving: Bool, send: @escaping () -> Void, save: @escaping () -> Void) {
        self.maskedPhone = maskedPhone
        self.code = code
        self.password = password
        self.codeError = codeError
        self.passwordError = passwordError
        self.codeSent = codeSent
        self.cooldown = cooldown
        self.sending = sending
        self.saving = saving
        self.send = send
        self.save = save
    }

    /// A password the rules refused (too simple, too long) keeps 保存 disabled until it is edited, as in the HTML.
    /// A network or server error does not: 保存 is the retry.
    private var passwordRefused: Bool { passwordError == LoginPasswordCopy.tooSimple || passwordError == LoginPasswordCopy.tooLong }

    /// The HTML's field has `min: 8`: 保存 stays off below that, with 至少 8 位 under the field. Counted as the app's rules count.
    nonisolated static func isLongEnough(_ password: String) -> Bool { password.unicodeScalars.count >= 8 }

    private var canSave: Bool {
        code.wrappedValue.count == 6 && Self.isLongEnough(password.wrappedValue) && !passwordRefused && !saving && !sending
    }

    /// At the accessibility sizes 保存 follows the last field in the page: pinned, it stood over the foot of the password
    /// field and its helper. Below them the dock is pinned as drawn.
    public var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                page
            } else {
                page.cheinFormDock { dock }
            }
        }
        // proto 10-login-password: after 获取验证码 the page toasts 验证码已发送 and puts the cursor in the code field.
        // Only a send the server confirmed: a send that failed on the network has no error under the code field.
        .onChange(of: sending) { was, now in
            guard was, !now, codeSent, codeError == nil else { return }
            hub.say(LoginPasswordCopy.codeSent)
            codeFocus = true
        }
    }

    @ViewBuilder private var dock: some View {
        CheinCapsuleButton(hub.text(LoginPasswordCopy.save), isLoading: saving, action: save)
            .disabled(!canSave && !saving)
            .accessibilityIdentifier("loginPassword.save")
        CheinLegalLine(hub.text(LoginPasswordCopy.saveNote))
    }

    private var page: some View {
        ScrollView {
            VStack(spacing: 0) {
                AccountLargeTitle(title: LoginPasswordCopy.title, subtitle: maskedPhone.map { C(Self.shown($0), Self.shown($0)) },
                                  subtitleSpoken: maskedPhone.map(CheinPhoneLinkText.spoken))
                VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
                    codeRow
                    CheinPasswordField(hub.text(LoginPasswordCopy.newPassword), text: password, isNew: true, helper: hub.text(LoginPasswordCopy.helper),
                                       error: passwordError.map(hub.text), submitLabel: .done) { if canSave { save() } }
                        .disabled(saving)
                        .accessibilityIdentifier("loginPassword.new")
                    if typeSize.isAccessibilitySize {
                        VStack(spacing: CheinFormMetrics.buttonGap) { dock }
                            .frame(maxWidth: .infinity)
                            .padding(.top, CheinFormMetrics.dockTop)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    /// `138****0000` → `+86 138 **** 0000`, as the code step of the sign-in page writes a number; a US number gets +1.
    static func shown(_ masked: String, market: String? = CheinRoutePrice.market()) -> String {
        ParticipantPhone.shown(masked: masked, market: market)
    }

    /// The code field beside 获取验证码; one under the other at accessibility sizes.
    private var codeRow: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinFormMetrics.codeGap))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinFormMetrics.codeGap))
        return layout {
            CheinTextField(hub.text(LoginPasswordCopy.code), text: Binding(
                get: { code.wrappedValue },
                set: { code.wrappedValue = String($0.filter { $0.isASCII && $0.isNumber }.prefix(6)) }
            ), error: codeError.map(hub.text), keyboard: .oneTimeCode, focus: $codeFocus)
                .disabled(saving)
                .accessibilityIdentifier("loginPassword.code")
            Button(action: send) {
                ZStack {
                    Text(sendTitle)
                        .font(.chein(.footnote, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(cooldown > 0 ? palette.textTertiary : palette.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(sending ? 0 : 1)
                    if sending { AccountSpinner(color: palette.textPrimary, size: CheinRadius.s + 2) }
                }
                .padding(.horizontal, CheinFormMetrics.codeGap)
                .frame(minHeight: CheinFormMetrics.fieldHeight)
                .frame(minWidth: Self.sendWidth, maxWidth: typeSize.isAccessibilitySize ? .infinity : Self.sendWidth)
                .background(palette.secondaryButton, in: Capsule(style: .continuous))
                .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(LanePressStyle())
            .disabled(cooldown > 0 || sending || saving)
            .accessibilityLabel(Text(spokenSendTitle))
            .accessibilityIdentifier("loginPassword.sendCode")
        }
    }

    private static let sendWidth: CGFloat = 116

    /// VoiceOver: "45 秒后重新获取" / "Resend in 45 seconds", not "45s".
    private var spokenSendTitle: String {
        guard cooldown > 0 else { return sendTitle }
        return hub.text(LoginPasswordCopy.resendIn(cooldown))
    }

    private var sendTitle: String {
        if cooldown > 0 { return "\(cooldown)s" }
        return hub.text(codeSent ? C("重新获取", "Resend code") : LoginPasswordCopy.getCode)
    }
}

/// Review host states. Release has none.
enum LoginPasswordSample {
    #if DEBUG
    static let settingsStates = ["password-set", "password-unset"]
    static let pageStates = ["filled", "code-error", "too-simple"]
    #else
    static let settingsStates: [String] = []
    static let pageStates: [String] = []
    #endif
}

#if DEBUG
/// The form with a simulated server. `000000` is a wrong code; a password under eight characters is too simple.
struct LoginPasswordSampleForm: View {
    let finish: (L15LoginPasswordResult) -> Void
    @State private var code: String
    @State private var password: String
    @State private var codeError: CheinCopy?
    @State private var passwordError: CheinCopy?
    @State private var sent: Bool
    @State private var busy = false

    init(state: String, finish: @escaping (L15LoginPasswordResult) -> Void) {
        self.finish = finish
        let empty = !LoginPasswordSample.pageStates.contains(state)
        _code = State(initialValue: empty || state == "code-error" ? "" : "482913")
        _password = State(initialValue: empty ? "" : (state == "too-simple" ? "1234" : "sample-text"))
        _codeError = State(initialValue: state == "code-error" ? LoginPasswordCopy.wrongCode : nil)
        _passwordError = State(initialValue: state == "too-simple" ? LoginPasswordCopy.tooSimple : nil)
        _sent = State(initialValue: !empty)
    }

    var body: some View {
        L15LoginPasswordForm(
            maskedPhone: "138****0000",
            code: Binding(get: { code }, set: { code = $0; if !$0.isEmpty { codeError = nil } }),
            password: Binding(get: { password }, set: { password = $0; if !$0.isEmpty { passwordError = nil } }),
            codeError: codeError, passwordError: passwordError, codeSent: sent, cooldown: 0, sending: busy && !sent, saving: busy && sent,
            send: { run { sent = true } },
            save: {
                run {
                    if code == "000000" { code = ""; codeError = LoginPasswordCopy.wrongCode }
                    else if password.count < 8 { passwordError = LoginPasswordCopy.tooSimple }
                    else { finish(.saved) }
                }
            }
        )
    }

    private func run(_ done: @escaping @MainActor () -> Void) {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            busy = false
            done()
        }
    }
}
#endif
