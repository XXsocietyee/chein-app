import CheinDesign
import CheinRoute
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

/// Phone number and password on the sign-in page. The host passes it only while its server offers the feature and the
/// country is +86; without it the page is unchanged.
public struct L01PasswordOption {
    let isActive: Bool
    let text: Binding<String>
    /// Too many tries: 登录 waits, the code sign-in does not.
    let locked: Bool
    let toggle: () -> Void
    let submit: () -> Void

    public init(isActive: Bool, text: Binding<String>, locked: Bool, toggle: @escaping () -> Void, submit: @escaping () -> Void) {
        self.isActive = isActive
        self.text = text
        self.locked = locked
        self.toggle = toggle
        self.submit = submit
    }
}

enum L01PasswordMetrics {
    /// Least room between the error and the switch, and the height of their line.
    static let lineGap: CGFloat = 12
    static let lineHeight: CGFloat = 24
}

enum L01PasswordCopy {
    static let password = CheinCopy(zh: "密码", en: "Password")
    static let usePassword = CheinCopy(zh: "密码登录", en: "Password sign-in")
    static let useCode = CheinCopy(zh: "验证码登录", en: "Code sign-in")
    static let forgot = CheinCopy(zh: "忘记密码", en: "Forgot password")
    static let forgotHelp = CheinCopy(zh: "通过验证码登录后，可在「设置 · 登录密码」中重新设置。", en: "Sign in with a code, then set a new one in Settings · Password.")
    static let incorrect = CheinCopy(zh: "手机号或密码错误", en: "Incorrect phone number or password")
    static func locked(minutes: Int) -> CheinCopy {
        CheinCopy(zh: "尝试次数过多，请 \(minutes) 分钟后重试", en: "Too many attempts. Try again in \(minutes) minute\(minutes == 1 ? "" : "s").")
    }
}

/// 暂时无法注册 (signed in: 暂时无法使用): back, the reason, and one button (返回, or 重新确认 when the system can be
/// asked again).
struct L01AgeDeclinedContent: View {
    var signedIn = false
    let onBack: () -> Void
    @ObservedObject private var age = CheinAgeSession.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                CheinBackButton { onBack() }
                Spacer()
            }
            .padding(.horizontal, CheinRadius.xs)
            L01Empty(
                title: signedIn ? CheinCopy(zh: "暂时无法使用", en: "Not available") : CheinCopy(zh: "暂时无法注册", en: "You can't sign up yet"),
                detail: L01AgeCopy.closed(CheinAgeGate.current, notShared: age.notShared, askedAgain: age.askedAgain),
                actionTitle: age.checkAgain == nil ? CheinCopy(zh: "返回", en: "Back") : CheinCopy(zh: "重新确认", en: "Check again"),
                action: { if let checkAgain = age.checkAgain { checkAgain() } else { onBack() } }
            )
        }
    }
}

/// The same page outside the frame's session: the app's sign-in sheets, and over any page when a closed feature is tapped.
public struct L01AgeDeclinedPage: View {
    private let signedIn: Bool
    private let onBack: () -> Void

    public init(signedIn: Bool = false, onBack: @escaping () -> Void) {
        self.signedIn = signedIn
        self.onBack = onBack
    }

    public var body: some View {
        ScrollView { L01AgeDeclinedContent(signedIn: signedIn, onBack: onBack) }
            .background { CheinAmbientGround() }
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
        /// The send got no answer: the code step opens, without a word about a sent code.
        let unconfirmed: Bool
        let authenticated: Bool
        let error: String?
        let cooldown: Int
        let phoneEnabled: Bool
        let send: () -> Void
        let submit: () -> Void
        let apple: AnyView?
        let legal: (Bool) -> Void

        var expectsCode: Bool { sent || unconfirmed }
        var locked: Bool { !phoneEnabled || sending || signingIn || authenticated }
    }

    private let state: String
    private let channel: Channel?
    /// nil: no phone form yet, so Sign in with Apple leads.
    private let region: L01PhoneRegion?
    /// Every country the player may choose. With no `region`, the first one is a second button under Apple.
    private let regions: [L01PhoneRegion]
    private let choose: (_ regionID: String) -> Void
    private let hostPassword: L01PasswordOption?
    /// Set while a signed-in person links a number; nil is the sign-in page.
    private let link: L01PhoneLinkUse?

    init(previewState: String) {
        state = previewState
        channel = nil
        region = .mainlandChina
        regions = [.mainlandChina]
        choose = { _ in }
        hostPassword = nil
        link = nil
        // Prototype fixtures for the state path (CheinHost `--state`, #Preview); see L01LoginFixture.
        _previewPhone = State(initialValue: L01LoginFixture.phone(for: previewState))
        _previewCode = State(initialValue: L01LoginFixture.code(for: previewState))
        _codeStep = State(initialValue: L01LoginFixture.isCodeStep(previewState))
        _resendWait = State(initialValue: L01LoginFixture.resendWait(for: previewState))
        _consent = State(initialValue: previewState == "consent")
        _previewUsesPassword = State(initialValue: L01LoginFixture.isPassword(previewState))
        _previewPassword = State(initialValue: L01LoginFixture.password(for: previewState))
    }

    public init(
        phone: Binding<String>, code: Binding<String>, sending: Bool, signingIn: Bool,
        sent: Bool, unconfirmed: Bool = false, authenticated: Bool, error: String?, cooldown: Int, phoneEnabled: Bool = true,
        region: L01PhoneRegion? = .mainlandChina, regions: [L01PhoneRegion] = [],
        choose: @escaping (_ regionID: String) -> Void = { _ in },
        password: L01PasswordOption? = nil,
        send: @escaping () -> Void, submit: @escaping () -> Void,
        apple: AnyView?, legal: @escaping (_ privacy: Bool) -> Void
    ) {
        state = "normal"
        self.region = region
        self.regions = regions
        self.choose = choose
        hostPassword = password
        channel = Channel(
            phone: phone, code: code, sending: sending, signingIn: signingIn, sent: sent, unconfirmed: unconfirmed,
            authenticated: authenticated, error: error, cooldown: cooldown, phoneEnabled: phoneEnabled,
            send: send, submit: submit, apple: apple, legal: legal
        )
        link = nil
    }

    /// Link use (`L01PhoneLinkForm`): mainland numbers only, no Apple button, no agreement line, no help button.
    init(
        link: L01PhoneLinkUse, phone: Binding<String>, code: Binding<String>, sending: Bool, signingIn: Bool, sent: Bool,
        unconfirmed: Bool = false, error: String?, cooldown: Int, send: @escaping () -> Void, submit: @escaping () -> Void
    ) {
        state = "normal"
        region = .mainlandChina
        regions = [.mainlandChina]
        choose = { _ in }
        hostPassword = nil
        channel = Channel(
            phone: phone, code: code, sending: sending, signingIn: signingIn, sent: sent, unconfirmed: unconfirmed,
            authenticated: false, error: error,
            cooldown: cooldown, phoneEnabled: true, send: send, submit: submit, apple: nil, legal: { _ in }
        )
        self.link = link
    }

    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    /// QA-314: pushed on a navigation stack (topic 免费报名 → 登录城瘾) the page has the system back; the form then
    /// draws no ‹ of its own. 我的 → 登录 (the frame's own stack, no system bar) keeps the form's ‹.
    @Environment(\.cheinPushedPage) private var pushed
    @FocusState private var phoneFocus: Bool
    @State private var codeBusy = false
    @State private var loginBusy = false
    @State private var appleBusy = false
    @State private var codeTask: Task<Void, Never>?
    @State private var signInTask: Task<Void, Never>?
    @State private var successes = 0
    /// v1 is adults only (K02; `CheinAgeGate.current.minimumAge`, 18 while teen access is off): asked once per device, when the player first taps a sign-in action
    /// (prototype `login` → `age-gate` after the tap, so the page itself opens clean).
    @AppStorage("questify.ageGate.adult.v1") private var adultConfirmed = false
    @State private var askAge = false
    /// QA-208 / OD #22, #42: a decline is remembered on this device (unknown age is never adult), so the next
    /// sign-in shows 暂时无法注册 again instead of re-asking. The under-18 block stays until the legal text has the bands.
    @AppStorage("questify.ageGate.declined.v1") private var ageDeclined = false
    /// The system's age range in this app start, when there is one, counts before the two stored answers.
    @ObservedObject private var age = CheinAgeSession.shared
    private var ageStep: CheinAgeSession.Step { age.signIn.step(confirmed: adultConfirmed, declined: ageDeclined) }
    private var ageConfirmed: Bool { ageStep == .proceed }
    @State private var pendingAction: L01LoginAction?
    @FocusState private var codeFocus: Bool
    /// The message on the code step when the player went back to the number: it was about the code, not the number.
    @State private var leftCodeError: String?
    /// Step 2 (`login@code`): the 6-box code after the SMS went out.
    @State private var codeStep = false
    @State private var confirmSend = false
    @State private var countrySheet = false
    @State private var helpSheet = false
    /// The standalone form's own input (the host passes its bindings instead).
    @State private var previewPhone = ""
    @State private var previewCode = ""
    @State private var previewPassword = ""
    @State private var previewUsesPassword = false
    /// The number was left once, so its rule may speak (the kit field's own rule, read here for the line it shares with the switch).
    @State private var phoneTouched = false
    @Environment(\.dynamicTypeSize) private var typeSize
    /// `login@consent`: 开始之前 first; 同意并继续 → the phone step.
    @State private var consent = false
    /// Fixture error shown until the player edits the field (prototype clears `.err` on input).
    @State private var errorCleared = false
    /// Seconds on the first 重新发送 countdown; every real send restarts the row at 60.
    @State private var resendWait = 60
    @State private var resendRound = 0

    /// Prototype maps normal → f-empty, submitting → f-loading, error → f-error.
    private var phoneLoading: Bool { state == "submitting" || state == "f-loading" }
    private var codeLoading: Bool { state == "code-loading" }
    private var submitting: Bool { phoneLoading || codeLoading }
    private var failed: Bool { ["error", "f-error", "code-error"].contains(state) && !errorCleared }

    public var body: some View {
        page
            .onChange(of: age.signIn) { _, _ in
                askAge = false
                pendingAction = nil
            }
    }

    @ViewBuilder private var page: some View {
        if ageStep == .blocked && link == nil {
            ageDeclinedView
        } else if consent && channel == nil {
            L01LoginConsent(
                onBack: { session.back() },
                onDocument: { session.open(CheinLink.to($0)) },
                onAgree: { withAnimation(CheinMotion.glass) { consent = false } }
            )
        } else {
            form
                .alert(L01AgeCopy.question(CheinAgeGate.current).text(lang), isPresented: $askAge) {
                    Button(L01AgeCopy.confirm(CheinAgeGate.current).text(lang)) {
                        adultConfirmed = true
                        if let action = pendingAction { run(action) }
                        pendingAction = nil
                    }
                    Button(L01AgeCopy.decline(CheinAgeGate.current).text(lang), role: .cancel) {
                        pendingAction = nil
                        cancelSignIn()
                        ageDeclined = true
                    }
                } message: {
                    Text(L01AgeCopy.audience(CheinAgeGate.current).text(lang))
                }
        }
    }

    private var ageDeclinedView: some View {
        L01Scroll { L01AgeDeclinedContent(onBack: { session.back() }) }
            .background { CheinAmbientGround() }
    }

    // MARK: bindings

    private var phone: Binding<String> { channel?.phone ?? $previewPhone }
    private var code: Binding<String> { channel?.code ?? $previewCode }
    private var locked: Bool { channel?.locked == true }
    private var sending: Bool { channel?.sending ?? codeBusy }
    private var signingIn: Bool { channel?.signingIn ?? (codeLoading || loginBusy) }
    private var cooldown: Int { channel?.cooldown ?? 0 }
    /// The country sheet's rows.
    var choices: [L01PhoneRegion] { regions.isEmpty ? [region].compactMap { $0 } : regions }
    /// The number a player can still sign in with when the page opens on Apple alone (a US-region phone, a +86 account).
    var otherRegion: L01PhoneRegion? { region == nil ? regions.first : nil }
    private var phoneValid: Bool { region?.rule.isValid(phone.wrappedValue) == true }

    private var password: L01PasswordOption? {
        if channel != nil { return hostPassword }
        guard L01LoginFixture.offersPassword(state) else { return nil }
        return L01PasswordOption(isActive: previewUsesPassword, text: $previewPassword, locked: state == "password-locked" && !errorCleared,
                                 toggle: { previewUsesPassword.toggle(); previewPassword = ""; errorCleared = true }, submit: {})
    }
    private var usesPassword: Bool { password?.isActive == true }
    /// The phone step with the password under the number.
    private var asksPassword: Bool { usesPassword && !codeStep }
    private func canSignIn(_ password: L01PasswordOption) -> Bool {
        phoneValid && !password.text.wrappedValue.isEmpty && !password.locked && !locked
    }

    /// Prototype `f-error`: the message under the active field.
    private var errorLine: String? {
        if let error = channel?.error { return !codeStep && error == leftCodeError ? nil : error }
        if channel == nil, usesPassword, !errorCleared {
            switch state {
            case "password-error": return L01PasswordCopy.incorrect.text(lang)
            case "password-locked": return L01PasswordCopy.locked(minutes: 10).text(lang)
            default: return nil
            }
        }
        // Fixture errors stay on the step they belong to (code-error → the code boxes; error / f-error → the phone).
        if failed && channel == nil {
            let codeError = state == "code-error"
            if codeStep && codeError { return CheinCopy(zh: "验证码不对，请重新输入", en: "That code isn't right. Try again.").text(lang) }
            if !codeStep && !codeError { return region?.invalid.text(lang) }
        }
        return nil
    }

    // MARK: page (prototype zzzzz-forms-1219g `login`: 国家或地区 picker + 手机号 capsule → 获取验证码 confirm card →
    // 6-box code step; 通过 Apple 登录 secondary; warm glow at the bottom; help circle top-right)

    private var headerTitle: String {
        if codeStep { return CheinCopy(zh: "输入验证码", en: "Enter the code").text(lang) }
        if link != nil { return L01PhoneLinkCopy.title.text(lang) }
        return CheinCopy(zh: "登录城瘾", en: "Sign in to Chein").text(lang)
    }

    private var headerSubtitle: String? {
        if codeStep {
            let number: String = region?.full(phone.wrappedValue) ?? ""
            // No answer to the send: the number only, not that a code was sent.
            if channel?.unconfirmed == true { return number }
            return CheinCopy(zh: "已发送到 ", en: "Sent to ").text(lang) + number
        }
        if link != nil { return L01PhoneLinkCopy.purpose.text(lang) }
        return CheinCopy(zh: "同步票夹、俱乐部和印章", en: "Sync your ticket wallet, clubs and stamps").text(lang)
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                CheinFormHeader(headerTitle, subtitle: headerSubtitle)
                VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
                    if codeStep { codeFields } else if let region { phoneFields(region) } else { CheinFieldFooter(error: errorLine) }
                }
                .padding(.top, CheinFormMetrics.titleToFirstField)
                // QA-315: at accessibility sizes Apple sign-in and the legal line scroll here; only the main button stays pinned.
                if link == nil {
                    CheinFormDockSlot()
                } else if typeSize.isAccessibilitySize {
                    L01PhoneLinkButtons { dock }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 2)
            .padding(.bottom, CheinSpace.side)
        }
        .scrollDismissesKeyboard(.interactively)
        .modifier(L01FormGround(linking: link != nil, dock: { dock }))
        .safeAreaInset(edge: .top, spacing: 0) { if link == nil, !pushed { topBar } }
        .toolbar {
            // Pushed: the system bar has the back, so ? stands beside it there (pictures 30: it had a row of its own).
            if link == nil, pushed, region != nil {
                ToolbarItem(placement: .primaryAction) {
                    Button { helpSheet = true } label: { Image(systemName: "questionmark") }
                        .tint(CheinColor.textPrimary)
                        .accessibilityLabel(Text(CheinCopy(zh: "帮助", en: "Help").text(lang)))
                }
            }
        }
        .modifier(L01PhoneLinkCancel(link: link, busy: signingIn, codeStep: codeStep, backToNumber: backToNumber))
        .environment(\.openURL, OpenURLAction { url in
            openLegal(privacy: url.host == "privacy")
            return .handled
        })
        .cheinHaptic(.success, trigger: successes)
        .cheinConfirmCard(isPresented: $confirmSend, spec: CheinConfirmSpec(
            title: CheinCopy(zh: "把验证码发到这个号码？", en: "Send the code to this number?").text(lang),
            value: region?.full(phone.wrappedValue) ?? "",
            badge: region?.id,
            legal: region?.smsNote.text(lang) ?? "",
            confirm: CheinCopy(zh: "确认", en: "Confirm").text(lang),
            back: CheinCopy(zh: "返回", en: "Go back").text(lang),
            confirmID: "auth.confirmSend"
        )) { gate(.send) }
        .cheinInfoSheet(
            isPresented: $helpSheet,
            title: asksPassword ? L01PasswordCopy.forgot.text(lang) : codeStep ? CheinCopy(zh: "收不到验证码？", en: "No code?").text(lang)
                            : CheinCopy(zh: "为什么要手机号", en: "Why a phone number").text(lang),
            message: asksPassword ? L01PasswordCopy.forgotHelp.text(lang) : codeStep ? Self.codeHelp(apple: channel == nil || channel?.apple != nil).text(lang)
                              : CheinCopy(zh: "手机号只用于登录和活动当天的联系，不会展示给其他玩家。", en: "Your number is only used to sign in and to reach you on event day. Other players never see it.").text(lang),
            button: CheinCopy(zh: "知道了", en: "Got it").text(lang)
        )
        .sheet(isPresented: $countrySheet) {
            // Only the countries the host's server accepts.
            CheinSearchSheet(
                title: CheinCopy(zh: "国家或地区", en: "Country or region").text(lang),
                options: choices.map { CheinPickerOption(id: $0.id, title: $0.name.text(lang), code: $0.dialCode) },
                selectedID: region?.id,
                searchable: false
            ) { picked in
                countrySheet = false
                choose(picked.id)
            }
        }
        .task {
            leaveCodeStepWithoutNumber() // runs again each time the page comes back on screen
            // `login@f-focused`: the phone capsule focused, system keyboard up.
            guard channel == nil, state == "f-focused" else { return }
            try? await Task.sleep(nanoseconds: 350_000_000)
            phoneFocus = true
        }
        .onChange(of: previewPhone) { _, _ in errorCleared = true }
        .onChange(of: phoneFocus) { _, now in if !now { phoneTouched = true } }
        .onChange(of: previewCode) { _, _ in errorCleared = true }
        .onChange(of: previewPassword) { _, _ in errorCleared = true }
        .onChange(of: phone.wrappedValue) { _, value in
            leaveCodeStepWithoutNumber()
            if let text = region?.typing(value), text != value { phone.wrappedValue = text }
        }
        .onChange(of: channel?.authenticated, initial: true) { _, verified in
            if verified == true { session.finishLogin(authenticated: true) }
        }
        .onChange(of: channel?.expectsCode, initial: true) { old, expected in
            guard expected == true else { return }
            // The host's SMS went out, or may have: always move to the code step (the host page may not be the shell's `login`).
            codeStep = true
            if old != true && channel?.sent == true && session.currentID == "login" { codeSent() }
        }
        .onDisappear { cancelSignIn() }
        .onChange(of: session.currentID) { _, page in
            if page != "login" { cancelSignIn() }
        }
    }

    /// Back circle top-left (the code step goes back to the phone step first), help circle top-right (`fk-help`).
    /// QA-314: one back control — the system back when the page is pushed, the form's ‹ otherwise. On the code step
    /// 更换手机号 still returns to the number.
    static func drawsOwnBack(pushed: Bool) -> Bool { !pushed }

    /// Drawn only without a system bar.
    private var topBar: some View {
        HStack {
            if Self.drawsOwnBack(pushed: pushed) {
                CheinBackButton {
                    if codeStep { codeStep = false } else { session.back() }
                }
            }
            Spacer()
            if region != nil { CheinHelpButton { helpSheet = true } }
        }
        .padding(.horizontal, CheinRadius.xs)
    }

    /// `P.fk.pick` 国家或地区 + `P.fk.field` 手机号 (prefix +86 / +1, helper 仅用于登录和活动通知).
    @ViewBuilder private func phoneFields(_ region: L01PhoneRegion) -> some View {
        if link != nil {
            L01PhoneLinkCountry(region: region)
        } else {
            CheinPickerField(
                CheinCopy(zh: "国家或地区", en: "Country or region").text(lang),
                value: region.name.text(lang),
                code: region.dialCode
            ) { countrySheet = true }
            .disabled(locked)
        }
        // One stack in every mode: the field stays the same view when the server's answer brings the switch.
        VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
            CheinTextField(
                CheinCopy(zh: "手机号", en: "Phone number").text(lang),
                text: phone,
                helper: link == nil && password == nil ? Self.phoneHelper.text(lang) : nil,
                rule: sharesPhoneLine ? nil : region.rule,
                error: sharesPhoneLine ? (phoneLineError(region) == nil ? nil : "") : (codeStep || usesPassword ? nil : errorLine),
                prefix: region.dialCode,
                keyboard: usesPassword ? .phoneUsername : .phone,
                submitLabel: usesPassword ? .next : .send,
                focus: $phoneFocus,
                onSubmit: { if !usesPassword { askSend() } }
            )
            .disabled(locked)
            .accessibilityIdentifier("auth.phone")
            if sharesPhoneLine, let password {
                switchLine(password, helper: Self.phoneHelper.text(lang), error: phoneLineError(region))
            }
        }
        if let password, password.isActive {
            VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
                CheinPasswordField(L01PasswordCopy.password.text(lang), text: password.text, error: errorLine == nil ? nil : "") {
                    if canSignIn(password) { gate(.password) }
                }
                .disabled(locked)
                .accessibilityIdentifier("auth.password")
                switchLine(password, helper: nil, error: errorLine)
            }
        }
    }

    /// Apple is named only where its button is on the page.
    nonisolated static func codeHelp(apple: Bool) -> CheinCopy {
        guard apple else {
            return CheinCopy(zh: "检查短信是否被拦截；60 秒后可以重新发送。", en: "Check blocked messages; you can resend after 60 seconds.")
        }
        return CheinCopy(zh: "检查短信是否被拦截；60 秒后可以重新发送，也可以改用 Apple 登录。", en: "Check blocked messages; you can resend after 60 seconds or use Apple instead.")
    }

    private static let phoneHelper = CheinCopy(zh: "仅用于登录和活动通知", en: "Only for sign-in and event notices")
    /// Code mode with the switch: the number's helper or error stands in one line with it.
    private var sharesPhoneLine: Bool { password != nil && !usesPassword }
    private func phoneLineError(_ region: L01PhoneRegion) -> String? {
        errorLine ?? (phoneTouched ? region.rule.error(for: phone.wrappedValue)?.text(lang) : nil)
    }

    /// proto `zzzzz-login-password-1222`: the line under the last field, its helper or error left and 密码登录 / 验证码登录 right.
    /// A long error wraps in front of the switch. At accessibility sizes the switch gets its own line.
    @ViewBuilder private func switchLine(_ password: L01PasswordOption, helper: String?, error: String?) -> some View {
        if typeSize.isAccessibilitySize {
            CheinFieldFooter(helper: helper, error: error)
            passwordSwitch(password)
                .frame(maxWidth: .infinity, alignment: .trailing)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                CheinFieldFooter(helper: helper, error: error)
                    .padding(.trailing, L01PasswordMetrics.lineGap - CheinFormMetrics.fieldInset)
                Spacer(minLength: 0)
                passwordSwitch(password)
                    .fixedSize()
                    // The 44 pt target reaches over the line without making it taller.
                    .padding(.vertical, (L01PasswordMetrics.lineHeight - CheinHit.minimum) / 2)
            }
        }
    }

    /// `P.fk.otp`: six boxes 3-3, autofill / paste, 没收到？ · 重新发送.
    @ViewBuilder private var codeFields: some View {
        CheinOneTimeCode(code: code, error: errorLine) { _ in gate(.phone) }
            .disabled(locked || signingIn || link?.locked == true)
            .accessibilityIdentifier("auth.code")
        if channel != nil {
            CheinResendRow(hint: CheinCopy(zh: "没收到？", en: "Didn't get it?").text(lang), remaining: cooldown, isSending: sending) { gate(.send) }
                .disabled(link?.locked == true)
                .accessibilityIdentifier("auth.resendCode")
        } else {
            CheinResendRow(hint: CheinCopy(zh: "没收到？", en: "Didn't get it?").text(lang), seconds: resendRound == 0 ? resendWait : 60) { gate(.send) }
                .id(resendRound)
                .accessibilityIdentifier("auth.resendCode")
        }
    }

    /// Another number inside the minute after a text: 获取验证码 stays off and shows how long, as 重新发送 does.
    private var waitsToSend: Bool { (cooldown > 0 && channel?.expectsCode != true) }

    nonisolated static func sendTitle(wait: Int) -> CheinCopy {
        guard wait > 0 else { return CheinCopy(zh: "获取验证码", en: "Get code") }
        let clock = String(format: "%02d:%02d", wait / 60, wait % 60)
        return CheinCopy(zh: "获取验证码 \(clock)", en: "Get code \(clock)")
    }

    @ViewBuilder private var dock: some View {
        if codeStep {
            CheinCapsuleButton((link == nil ? CheinCopy(zh: "登录", en: "Sign in") : L01PhoneLinkCopy.link).text(lang), isLoading: signingIn) { gate(.phone) }
                // Reference login@code-error: 登录 dims while the wrong-code message shows (fixture; live errors clear on edit).
                .disabled(code.wrappedValue.count != 6 || !phoneValid || channel?.phoneEnabled == false || channel?.authenticated == true
                          || (channel == nil && errorLine != nil) || link?.locked == true)
                .accessibilityIdentifier("auth.signIn")
            CheinCapsuleButton(CheinCopy(zh: "更换手机号", en: "Change number").text(lang), kind: .secondary, action: backToNumber)
            .disabled(signingIn)
            .accessibilityIdentifier("auth.changePhone")
        } else {
            if let password, password.isActive {
                CheinCapsuleButton(CheinCopy(zh: "登录", en: "Sign in").text(lang), isLoading: signingIn) { gate(.password) }
                    .disabled(!canSignIn(password))
                    .accessibilityIdentifier("auth.signIn")
            } else if region != nil {
                CheinCapsuleButton(Self.sendTitle(wait: waitsToSend ? cooldown : 0).text(lang), isLoading: sending || (phoneLoading && channel == nil), action: askSend)
                    .disabled(!phoneValid || locked || waitsToSend)
                    .accessibilityIdentifier("auth.sendCode")
            }
            if link == nil { appleButton }
            if let otherRegion {
                CheinCapsuleButton(CheinCopy(
                    zh: "用 \(otherRegion.dialCode) 手机号登录",
                    en: "Sign in with a \(otherRegion.dialCode) number"
                ).text(lang), kind: .secondary) { choose(otherRegion.id) }
                    .disabled(locked)
                    .accessibilityIdentifier("auth.otherPhoneCountry")
            }
            if link == nil {
                CheinLegalLine(CheinCopy(
                    zh: "继续即表示你同意 [用户协议](chein-legal://terms) 和 [隐私政策](chein-legal://privacy)",
                    en: "By continuing you agree to the [Terms of Service](chein-legal://terms) and [Privacy Policy](chein-legal://privacy)"
                ).text(lang))
            }
        }
    }

    /// 通过 Apple 登录 as the dock's secondary (prototype `sec`); the host owns the real Sign in with Apple control.
    @ViewBuilder private var appleButton: some View {
        if let channel, let apple = channel.apple {
            // Until the age question is answered the host control stays inert and a tap asks first.
            apple
                .disabled(!ageConfirmed)
                .overlay {
                    if !ageConfirmed {
                        Button { gate(.hostApple) } label: {
                            Color.clear.contentShape(Capsule(style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "通过 Apple 登录", en: "Sign in with Apple").text(lang)))
                    }
                }
        } else if channel == nil {
            CheinCapsuleButton(CheinCopy(zh: "通过 Apple 登录", en: "Sign in with Apple").text(lang), kind: .secondary, isLoading: appleBusy) { gate(.apple) }
                .accessibilityIdentifier("auth.apple")
        }
    }

    private func passwordSwitch(_ password: L01PasswordOption) -> some View {
        Button {
            phoneFocus = false
            password.toggle()
        } label: {
            Text((password.isActive ? L01PasswordCopy.useCode : L01PasswordCopy.usePassword).text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.trailing, CheinFormMetrics.fieldInset)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .accessibilityIdentifier("auth.passwordSwitch")
    }

    private func backToNumber() {
        leftCodeError = channel?.error
        code.wrappedValue = ""
        codeStep = false
    }

    /// The host drops the number when another page covers the sign-in page (a link or a notification). The code step then
    /// has no number to sign in with or to resend to, so it goes back to the number. The link form closes with its number.
    private func leaveCodeStepWithoutNumber() {
        guard codeStep, link == nil, let channel else { return }
        if Self.codeStepLostNumber(phone: channel.phone.wrappedValue, authenticated: channel.authenticated) { codeStep = false }
    }

    nonisolated static func codeStepLostNumber(phone: String, authenticated: Bool) -> Bool {
        !authenticated && phone.isEmpty
    }

    /// 获取验证码 first confirms the number on the centred card (FORMS-REVOLUT §3 confirm-before-send).
    private func askSend() {
        guard phoneValid, !locked, !sending else { return }
        phoneFocus = false
        // A code is already on its way (cooldown running): back to the code step instead of a second SMS.
        if cooldown > 0 {
            if channel?.expectsCode == true { codeStep = true }
            return
        }
        confirmSend = true
    }

    /// 138 0000 0000
    nonisolated static func grouped(_ raw: String) -> String {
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
        guard ageConfirmed || link != nil else {
            phoneFocus = false
            codeFocus = false
            pendingAction = action
            askAge = true
            return
        }
        run(action)
    }

    private func run(_ action: L01LoginAction) {
        leftCodeError = nil
        switch action {
        case .send:
            guard phoneValid, !locked, cooldown <= 0, !sending else { return }
            sendCode()
        case .phone: signIn(apple: false)
        case .password:
            guard let password, password.isActive, canSignIn(password) else { return }
            if channel == nil { signIn(apple: false) } else { password.submit() }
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
        resendRound += 1
        codeStep = true
        session.toast(CheinCopy(zh: "验证码已发送", en: "Verification code sent"))
        codeFocus = true
    }

    private func sendCode() {
        if let channel {
            guard !channel.locked, channel.cooldown <= 0 else { return }
            channel.send()
            // Same number again (e.g. after 更换手机号 without a change): `expectsCode` stays true, so step on directly.
            if channel.expectsCode { codeStep = true }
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
    case password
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

#Preview("login · f-focused") {
    L01FrameShell(page: "login", state: "f-focused").environment(\.cheinLoginHost, .preview)
}

#Preview("login · code") {
    L01FrameShell(page: "login", state: "code").environment(\.cheinLoginHost, .preview)
}

#Preview("login · code-error") {
    L01FrameShell(page: "login", state: "code-error").environment(\.cheinLoginHost, .preview)
}

#Preview("login · password-offered") {
    L01FrameShell(page: "login", state: "password-offered").environment(\.cheinLoginHost, .preview)
}

#Preview("login · password") {
    L01FrameShell(page: "login", state: "password").environment(\.cheinLoginHost, .preview)
}

#Preview("login · password-error") {
    L01FrameShell(page: "login", state: "password-error").environment(\.cheinLoginHost, .preview)
}

#Preview("login · password-locked") {
    L01FrameShell(page: "login", state: "password-locked").environment(\.cheinLoginHost, .preview)
}

#Preview("login · consent") {
    L01FrameShell(page: "login", state: "consent").environment(\.cheinLoginHost, .preview)
}
