import SwiftUI

/// Phone sign-in. Standalone it is its own sheet with a close button. L1 P-005: `LoginView` pushes the embedded
/// variant inside its one sheet and shares its `AuthChannelModel`, so Sign in with Apple (on the first screen) and
/// the phone form are one presentation; the embedded page shows no second Apple button and no second legal note.
/// Missing legal release content is visible, never a hidden code switch that disables all phone functionality.
/// No live endpoint is provided here.
@MainActor
struct AuthChannelView: View {
    @StateObject private var model: AuthChannelModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    private let sessionSnapshot: AuthChannelSessionSnapshot
    private let onOpenAgreement: (() -> Void)?
    private let onOpenPrivacy: (() -> Void)?
    private let legalReleaseContentVerified: Bool
    private let domesticPhoneVisible:Bool
    /// The dial codes the country chip lists. The sign-in sheet passes the ones its server accepts.
    private let countries: [PhoneCountryCode]
    private let embedded: Bool
    /// The server's `passwordSignIn` flag, read when the page opens.
    private let passwordOffered: @MainActor () async -> Bool

    init(coordinator: AuthChannelCoordinator, sessionSnapshot: AuthChannelSessionSnapshot,
         domesticPhoneVisible:Bool=true, legalReleaseContentVerified: Bool = false,
         onOpenAgreement: (() -> Void)? = nil, onOpenPrivacy: (() -> Void)? = nil) {
        _model = StateObject(wrappedValue: AuthChannelModel(coordinator: coordinator))
        self.sessionSnapshot = sessionSnapshot
        self.domesticPhoneVisible=domesticPhoneVisible
        countries = PhoneCountryCode.allCases
        self.legalReleaseContentVerified = legalReleaseContentVerified
        self.onOpenAgreement = onOpenAgreement; self.onOpenPrivacy = onOpenPrivacy
        embedded = false
        passwordOffered = { false }
    }

    /// Pushed inside the sign-in sheet's navigation stack; the sheet owns `model` and clears it when it closes.
    init(embeddedModel: AuthChannelModel, sessionSnapshot: AuthChannelSessionSnapshot, domesticPhoneVisible: Bool = true,
         countries: [PhoneCountryCode] = PhoneCountryCode.allCases,
         passwordOffered: @escaping @MainActor () async -> Bool = { false }) {
        _model = StateObject(wrappedValue: embeddedModel)
        self.sessionSnapshot = sessionSnapshot
        self.domesticPhoneVisible = domesticPhoneVisible
        self.countries = countries
        legalReleaseContentVerified = false
        onOpenAgreement = nil; onOpenPrivacy = nil
        embedded = true
        self.passwordOffered = passwordOffered
    }

    var body: some View {
        if embedded {
            form
        } else {
            NavigationStack {
                form
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("action.close") { model.clear(); dismiss() }
                        }
                    }
                    .onDisappear { model.clear() }
            }
            .cyDomainScreen(.player)
        }
    }

    private var form: some View {
        PhoneSignInForm(
            phone: $model.phone, code: $model.code, country: $model.country, countries: countries,
            phoneEnabled: domesticPhoneVisible, locked: model.state.isWorking,
            smsSent: model.state.smsSent,
            issueKey: model.state.issue?.localizationKey,
            issueIsSoft: model.state.issue == .appleIncomplete,
            requiresAppUpdate: model.state.requiresAppUpdate && model.state.issue != .upgradeRequired,
            cooldown: model.coordinator.smsCooldownRemaining, cooldownUntil: model.state.nextSMSAllowedAt,
            isSending: model.state.work == .sendingSMS, isSigningIn: model.state.work == .phoneLogin || model.state.work == .passwordLogin,
            canStart: model.canStart, hasSentBefore: model.state.nextSMSAllowedAt != nil,
            notConfigured: !model.coordinator.isConfigured, showsApple: !embedded && model.coordinator.appleConfigurationVerified,
            signedIn: model.state.signedIn,
            onSend: { model.sendCode() }, onSignIn: { model.signIn() },
            onAgreement: onOpenAgreement, onPrivacy: onOpenPrivacy,
            showsLegalFootnote: !embedded,
            password: passwordOption
        ) {
            VStack(spacing: 8) {
                AuthChannelAppleButton(model: model)
                    .id(colorScheme)
                    .frame(height: CYDS.Size.button).clipShape(Capsule())
                    .accessibilityIdentifier("auth.channels.appleSignIn")
                if model.state.work == .appleAuthorization || model.state.work == .appleExchange {
                    ProgressView("auth.channels.appleWorking")
                }
            }
        }
        .modifier(PhonePasswordLifetime(model: model, offered: passwordOffered))
        .onDisappear { model.leavePage() }
        .onAppear {
            // The model starts on the market's own dial code; without it, on the first one that can be used.
            if !countries.contains(model.country), let first = countries.first { model.country = first }
        }
        .onChange(of: model.phone) { _, _ in model.phoneChanged() }
        .onChange(of: model.state.signedIn) { _, signedIn in
            guard signedIn else { return }
            // One-app: the sign-in phone country code decides the user market when the account has no region.
            UserMarketMemory.recordSignIn(phoneCountry: model.signInCountry)
            model.clear()
            if !embedded { dismiss() }
        }
        .onChange(of: sessionSnapshot) { _, _ in
            model.clear()
            if !embedded { dismiss() }
        }
    }
}

extension AuthChannelView {
    /// nil while the flag is off, was not read yet, or the country is not +86.
    private var passwordOption: PhonePasswordOption? {
        guard model.offersPassword(for: model.country) else { return nil }
        return PhonePasswordOption(isActive: model.usesPassword, text: $model.password,
                                   lockedMinutes: { model.passwordLockMinutes(at: $0) },
                                   onSwitch: { model.switchPasswordForm() }, onSignIn: { model.signInWithPassword() })
    }
}

/// The phone sign-in page, driven only by plain values so DEBUG design fixtures can mount the real
/// layout with stub state (idle, code sent, wrong code, signing in) without a live coordinator.
/// Pattern sources: Hinge and Lugg phone step (country chip + one field), BeReal code boxes, Cal AI legal footnote.
struct PhoneSignInForm<AppleContent: View>: View {
    @Binding var phone: String
    @Binding var code: String
    /// i18n r1: country code chip (+86 / +1). Fixtures keep the China default.
    var country: Binding<PhoneCountryCode> = .constant(.china)
    var countries: [PhoneCountryCode] = PhoneCountryCode.allCases
    var phoneEnabled = true
    var locked = false
    var smsSent = false
    var issueKey: String? = nil
    var issueIsSoft = false
    var requiresAppUpdate = false
    var cooldown = 0
    /// Live countdown source: the stored `cooldown` is a snapshot that does not change between parent redraws.
    var cooldownUntil: Date? = nil
    var isSending = false
    var isSigningIn = false
    var canStart = true
    var hasSentBefore = false
    var notConfigured = false
    var showsApple = false
    var signedIn = false
    var onSend: () -> Void = {}
    var onSignIn: () -> Void = {}
    var onAgreement: (() -> Void)? = nil
    var onPrivacy: (() -> Void)? = nil
    /// False when the page is pushed inside the sign-in sheet, whose first screen already carries the legal note.
    var showsLegalFootnote = true
    var password: PhonePasswordOption? = nil
    @ViewBuilder var apple: () -> AppleContent
    @Environment(\.locale) private var locale
    @FocusState private var focus: Field?
    @State private var shakes = 0
    private enum Field { case phone, code, password }
    private var usesPassword: Bool { password?.isActive == true }

    /// Liquid Dark (12-10, refs 1694 / 1709 + Revolut "Check your messages"): a large left-aligned title that collapses
    /// into the bar on scroll, the country capsule beside the phone pill field, the code cells, and the white primary
    /// pinned 16 pt above the keyboard with the legal line over it. No grouped Form.
    var body: some View {
        CYLargeTitleScroll(title: Text("auth.channels.phoneTitle"), subtitle: phoneEnabled && !usesPassword ? Text("auth.phone.subtitle") : nil) {
            if phoneEnabled {
                VStack(alignment: .leading, spacing: CYDS.Liquid.fieldGap) {
                    HStack(alignment: .top, spacing: CYDS.Space.x2) {
                        countryMenu
                        phoneInput
                    }
                    if let password, password.isActive { passwordFields(password) } else { sendButton }
                    if let password { passwordSwitch(password) }
                    if !usesPassword, !(smsSent || !code.isEmpty || issueKey != nil) { status }
                }
                if !usesPassword, smsSent || !code.isEmpty || issueKey != nil {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        Text("auth.phone.codeHint")
                            .cyText(.label)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                        codeField
                        status
                    }
                }
                if showsApple {
                    VStack(spacing: CYDS.Space.x3) {
                        Text("auth.phone.or")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                        apple()
                    }
                    .frame(maxWidth: .infinity)
                }
            } else if issueKey != nil {
                // Owner 11-28 04:30: no regional "not available" notice; a gated phone channel renders nothing (P27).
                status
            }
            if notConfigured {
                Label("auth.notConfigured", systemImage: "info.circle")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        .cyLiquidCanvas()
        .cyBottomCTA {
            VStack(spacing: CYDS.Space.x3) {
                if showsLegalFootnote { legalFootnote }
                if phoneEnabled { primary }
            }
        }
        .navigationTitle(Text("auth.channels.phoneTitle"))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: code) { _, value in
            let digits = String(value.filter { $0.isASCII && $0.isNumber }.prefix(6))
            if value != digits { code = digits }
        }
        .onChange(of: phone) { _, value in
            // US launch r1: the US groups as `(555) 123-4567` while typing; China keeps bare digits.
            let text = country.wrappedValue.fieldText(value)
            if value != text { phone = text }
        }
        .onChange(of: country.wrappedValue) { _, picked in
            let text = picked.fieldText(phone)
            if phone != text { phone = text }
        }
        .onChange(of: smsSent) { _, sent in if sent { focus = .code } }
        .onChange(of: issueKey) { _, key in if key != nil, !issueIsSoft { shakes += 1 } }
        .onChange(of: code) { _, value in if value.count == 6, validPhone, canStart, !isSigningIn { focus = nil; onSignIn() } }
        .sensoryFeedback(.success, trigger: signedIn, condition: CYHapticTransition.isOn)
        .sensoryFeedback(.error, trigger: shakes)
    }

    /// i18n r1: +86 / +1 picker in the country chip's place. The chip shows only the dial code so the
    /// field keeps its width in both languages; the menu rows carry the country names.
    private var countryMenu: some View {
        Menu {
            Picker(selection: country) {
                ForEach(countries) { option in
                    (Text(LocalizedStringKey(option.nameKey)) + Text(verbatim: " " + option.dialCode)).tag(option)
                }
            } label: {
                Text("auth.phone.countryCode")
            }
        } label: {
            HStack(spacing: CYDS.Space.x1) {
                Text(verbatim: country.wrappedValue.dialCode)
                    .cyText(.body, weight: .medium, monospacedDigit: true)
                Image(systemName: "chevron.up.chevron.down").imageScale(.small).accessibilityHidden(true)
            }
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, CYDS.Liquid.margin)
            .frame(minHeight: CYDS.Liquid.fieldHeight)
            .background(CYDS.Liquid.field, in: Capsule())
            .fixedSize()
        }
        .disabled(locked)
        .accessibilityLabel(Text("auth.phone.countryCode"))
        .accessibilityValue(Text(LocalizedStringKey(country.wrappedValue.nameKey)) + Text(verbatim: " " + country.wrappedValue.dialCode))
        .accessibilityIdentifier("auth.phone.countryCode")
    }

    private var phoneLabel: String {
        appLocalized(country.wrappedValue == .china ? "auth.channels.phone" : "auth.channels.phone.us", locale: locale)
    }

    private var phoneInput: some View {
        CYRevolutField(
            label: phoneLabel,
            text: $phone,
            keyboard: .phonePad
        )
        .monospacedDigit()
        .textContentType(usesPassword ? .username : .telephoneNumber)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .submitLabel(.next)
        .focused($focus, equals: .phone)
        .disabled(locked)
        .accessibilityIdentifier("auth.channels.phone")
    }

    private var sendButton: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = cooldownUntil == nil ? cooldown
                : AuthChannelCoordinator.smsCooldownRemaining(until: cooldownUntil, now: context.date)
            Button { focus = nil; onSend() } label: {
                if remaining > 0 { Text("auth.phone.resendIn \(remaining)").monospacedDigit() }
                else { Text(hasSentBefore ? "auth.channels.resendCode" : "auth.channels.sendCode") }
            }
            // The secondary capsule shows its own spinner while the code is being sent (1689).
            .buttonStyle(.cyLiquid(.secondary, isLoading: isSending))
            .disabled(!canSend(cooldown: remaining))
            .accessibilityIdentifier("auth.channels.sendCode")
        }
    }

    @ViewBuilder private func passwordFields(_ password: PhonePasswordOption) -> some View {
        PhonePasswordField(label: "auth.password", text: password.text, hasError: hasError, onSubmit: { signIn(password) })
            .focused($focus, equals: .password)
            .disabled(locked)
            .accessibilityIdentifier("auth.channels.password")
        if password.lockedMinutes(Date()) != nil {
            // The minutes count down while the page is open; the line goes when the wait is over.
            TimelineView(.periodic(from: .now, by: 1)) { context in
                if let minutes = password.lockedMinutes(context.date) {
                    Label("auth.password.lockedMinutes \(minutes)", systemImage: "exclamationmark.circle")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Liquid.errorInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("auth.channels.error")
                }
            }
        } else if issueKey != nil, issueKey != AuthChannelIssue.passwordLocked.localizationKey {
            status
        }
    }

    private func passwordSwitch(_ password: PhonePasswordOption) -> some View {
        Button { focus = nil; password.onSwitch() } label: {
            Text(password.isActive ? "auth.password.useCode" : "auth.password.usePassword")
                .cyText(.bodyCompact, weight: .medium)
                .foregroundStyle(CYDS.Liquid.inlineLink)
                .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .accessibilityIdentifier("auth.channels.passwordSwitch")
    }

    private func signIn(_ password: PhonePasswordOption) {
        guard canSignIn(password, at: Date()) else { return }
        focus = nil
        password.onSignIn()
    }
    private func canSignIn(_ password: PhonePasswordOption, at date: Date) -> Bool {
        canStart && validPhone && !password.text.wrappedValue.isEmpty && !isSigningIn && password.lockedMinutes(date) == nil
    }

    private var hasError: Bool { issueKey != nil && !issueIsSoft }

    private var codeField: some View {
        CYRevolutOTPField(code: $code, length: 6)
            .focused($focus, equals: .code)
            .disabled(locked)
            .accessibilityIdentifier("auth.channels.code")
    }

    @ViewBuilder private var status: some View {
        if let issueKey {
            Label { Text(LocalizedStringKey(issueKey)) } icon: { Image(systemName: issueIsSoft ? "info.circle" : "exclamationmark.circle") }
                .cyText(.meta)
                .foregroundStyle(issueIsSoft ? CYDS.Tone.text2 : CYDS.Liquid.errorInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("auth.channels.error")
            if requiresAppUpdate {
                Text("auth.channels.upgradeRequired")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Liquid.errorInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("auth.channels.upgradeRequired")
            }
        } else if smsSent {
            Label("auth.channels.smsSent", systemImage: "checkmark.circle")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
        }
    }

    @ViewBuilder private var primary: some View {
        if let password, password.isActive {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Button { signIn(password) } label: {
                    Text(isSigningIn ? "auth.phone.verifying" : "auth.signIn")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cyLiquid(.primary, isLoading: isSigningIn))
                .disabled(!canSignIn(password, at: context.date))
                .accessibilityIdentifier("auth.channels.phoneSignIn")
            }
        } else {
            codePrimary
        }
    }

    private var codePrimary: some View {
        Button { focus = nil; onSignIn() } label: {
            Text(isSigningIn ? "auth.phone.verifying" : "auth.signIn")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.cyLiquid(.primary, isLoading: isSigningIn))
        .disabled(!canStart || !validPhone || !validCode || isSigningIn)
        .accessibilityIdentifier("auth.channels.phoneSignIn")
    }

    private var legalFootnote: some View {
        VStack(spacing: 0) {
            Text("auth.channels.legalConsent")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: CYDS.Space.x4) {
                Button("auth.channels.userAgreement") { focus = nil; onAgreement?() }.disabled(onAgreement == nil)
                Button("auth.channels.privacyPolicy") { focus = nil; onPrivacy?() }.disabled(onPrivacy == nil)
            }
            .buttonStyle(.plain)
            .cyText(.meta)
            .foregroundStyle(CYDS.Liquid.inlineLink)
            .frame(minHeight: CYDS.Size.touch)
        }
        .frame(maxWidth: .infinity)
    }

    private var validPhone: Bool {
        guard let wire = country.wrappedValue.wireValue(country.wrappedValue.sanitize(phone)) else { return false }
        return (try? AuthChannelInput.phone(wire)) != nil
    }
    private var validCode: Bool { (try? AuthChannelInput.code(code)) != nil }
    private func canSend(cooldown: Int) -> Bool { canStart && cooldown <= 0 && validPhone && !isSending && !locked }
}

extension PhoneSignInForm where AppleContent == EmptyView {
    init(phone: Binding<String>, code: Binding<String>) {
        self.init(phone: phone, code: code, apple: { EmptyView() })
    }
}
