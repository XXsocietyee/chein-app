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
    private let embedded: Bool

    init(coordinator: AuthChannelCoordinator, sessionSnapshot: AuthChannelSessionSnapshot,
         domesticPhoneVisible:Bool=true, legalReleaseContentVerified: Bool = false,
         onOpenAgreement: (() -> Void)? = nil, onOpenPrivacy: (() -> Void)? = nil) {
        _model = StateObject(wrappedValue: AuthChannelModel(coordinator: coordinator))
        self.sessionSnapshot = sessionSnapshot
        self.domesticPhoneVisible=domesticPhoneVisible
        self.legalReleaseContentVerified = legalReleaseContentVerified
        self.onOpenAgreement = onOpenAgreement; self.onOpenPrivacy = onOpenPrivacy
        embedded = false
    }

    /// Pushed inside the sign-in sheet's navigation stack; the sheet owns `model` and clears it when it closes.
    init(embeddedModel: AuthChannelModel, sessionSnapshot: AuthChannelSessionSnapshot, domesticPhoneVisible: Bool = true) {
        _model = StateObject(wrappedValue: embeddedModel)
        self.sessionSnapshot = sessionSnapshot
        self.domesticPhoneVisible = domesticPhoneVisible
        legalReleaseContentVerified = false
        onOpenAgreement = nil; onOpenPrivacy = nil
        embedded = true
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
            phone: $model.phone, code: $model.code, country: $model.country,
            phoneEnabled: domesticPhoneVisible, locked: model.state.isWorking,
            smsSent: model.state.smsSent,
            issueKey: model.state.issue?.localizationKey,
            issueIsSoft: model.state.issue == .appleIncomplete,
            requiresAppUpdate: model.state.requiresAppUpdate && model.state.issue != .upgradeRequired,
            cooldown: model.coordinator.smsCooldownRemaining, cooldownUntil: model.state.nextSMSAllowedAt,
            isSending: model.state.work == .sendingSMS, isSigningIn: model.state.work == .phoneLogin,
            canStart: model.canStart, hasSentBefore: model.state.nextSMSAllowedAt != nil,
            notConfigured: !model.coordinator.isConfigured, showsApple: !embedded && model.coordinator.appleConfigurationVerified,
            signedIn: model.state.signedIn,
            onSend: { model.sendCode() }, onSignIn: { model.signIn() },
            onAgreement: onOpenAgreement, onPrivacy: onOpenPrivacy,
            showsLegalFootnote: !embedded
        ) {
            VStack(spacing: 8) {
                AuthChannelAppleButton(model: model)
                    .id(colorScheme)
                    .frame(minHeight: 50)
                    .accessibilityIdentifier("auth.channels.appleSignIn")
                if model.state.work == .appleAuthorization || model.state.work == .appleExchange {
                    ProgressView("auth.channels.appleWorking")
                }
            }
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

/// The phone sign-in page, driven only by plain values so DEBUG design fixtures can mount the real
/// layout with stub state (idle, code sent, wrong code, signing in) without a live coordinator.
/// Pattern sources: Hinge and Lugg phone step (country chip + one field), BeReal code boxes, Cal AI legal footnote.
struct PhoneSignInForm<AppleContent: View>: View {
    @Binding var phone: String
    @Binding var code: String
    /// i18n r1: country code chip (+86 / +1). Fixtures keep the China default.
    var country: Binding<PhoneCountryCode> = .constant(.china)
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
    @ViewBuilder var apple: () -> AppleContent
    @Environment(\.locale) private var locale
    @FocusState private var focus: Field?
    @State private var shakes = 0
    private enum Field { case phone, code }

    /// Liquid Dark (std-refs 1694/1709, Revolut "Check your messages"): black canvas with one ambient glow, large left
    /// title + subtitle, country chip + capsule phone field, 3-dash-3 code cells, status under the fields, and the one
    /// white sign-in capsule pinned above the safe area / keyboard. The legal note sits right above that button.
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                PhoneLargeHeader(title: "auth.channels.phoneTitle", subtitle: "auth.phone.subtitle")
                if phoneEnabled {
                    VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                        HStack(alignment: .top, spacing: CYDS.Space.x2) {
                            countryMenu
                            phoneInput
                        }
                        sendButton
                        if !(smsSent || !code.isEmpty || issueKey != nil) { status }
                    }
                    if smsSent || !code.isEmpty || issueKey != nil {
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            Text("auth.phone.codeHint")
                                .cyText(.label)
                                .foregroundStyle(CYDS.Tone.text2)
                            codeField
                            status
                        }
                    }
                    if showsApple {
                        VStack(alignment: .center, spacing: CYDS.Space.x3) {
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
            .cyText(.bodyCompact)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .scrollDismissesKeyboard(.interactively)
        .cyBottomCTA {
            VStack(spacing: CYDS.Space.x3) {
                if showsLegalFootnote { legalFootnote }
                if phoneEnabled { primary }
            }
        }
        .cyLiquidCanvas()
        .cyTransparentEdgeNav()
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
                ForEach(PhoneCountryCode.allCases) { option in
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
            .padding(.horizontal, CYDS.Space.x3)
            .frame(minHeight: 58)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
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
        .textContentType(.telephoneNumber)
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
                Group {
                    if remaining > 0 { Text("auth.phone.resendIn \(remaining)").monospacedDigit() }
                    else { Text(hasSentBefore ? "auth.channels.resendCode" : "auth.channels.sendCode") }
                }
                .frame(maxWidth: .infinity)
            }
            // std-refs §5: secondary capsule; the spinner replaces the label while the code is being sent (1689).
            .buttonStyle(.cy(.secondary, busy: isSending))
            .disabled(!canSend(cooldown: remaining))
            .accessibilityIdentifier("auth.channels.sendCode")
        }
    }

    private var hasError: Bool { issueKey != nil && !issueIsSoft }

    private var codeField: some View {
        CYCodeField(code: $code, length: 6)
            .focused($focus, equals: .code)
            .disabled(locked)
            .accessibilityIdentifier("auth.channels.code")
    }

    @ViewBuilder private var status: some View {
        if let issueKey {
            Label { Text(LocalizedStringKey(issueKey)) } icon: { Image(systemName: issueIsSoft ? "info.circle" : "exclamationmark.circle.fill") }
                .foregroundStyle(issueIsSoft ? Color.secondary : CYColor.dangerText)
                .accessibilityIdentifier("auth.channels.error")
            if requiresAppUpdate {
                Text("auth.channels.upgradeRequired").foregroundStyle(CYColor.dangerText)
                    .accessibilityIdentifier("auth.channels.upgradeRequired")
            }
        } else if smsSent {
            Label("auth.channels.smsSent", systemImage: "checkmark.circle.fill")
        }
    }

    private var primary: some View {
        Button { focus = nil; onSignIn() } label: {
            Text(isSigningIn ? "auth.phone.verifying" : "auth.signIn")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.primary, busy: isSigningIn))
        .disabled(!canStart || !validPhone || !validCode || isSigningIn)
        .accessibilityIdentifier("auth.channels.phoneSignIn")
    }

    private var legalFootnote: some View {
        // std-refs §5: the legal line above the pinned CTA, 13 pt text2 centred, links in `Tone.link`.
        VStack(spacing: 4) {
            Text("auth.channels.legalConsent")
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
            HStack(spacing: 16) {
                Button("auth.channels.userAgreement") { focus = nil; onAgreement?() }.disabled(onAgreement == nil)
                Button("auth.channels.privacyPolicy") { focus = nil; onPrivacy?() }.disabled(onPrivacy == nil)
            }
            .buttonStyle(.plain)
            .cyText(.label)
            .foregroundStyle(CYDS.Tone.link)
            .frame(minHeight: 44)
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

/// std-refs §2 large left title: 34 pt bold (existing `cyLargeTitle()`), 15 pt text2 subtitle 4 pt under it.
/// Private until the shared collapsing large-title API (std-api `cyLargeTitle(_:subtitle:)`) lands in App/DesignSystem.
private struct PhoneLargeHeader: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(title)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .cyLargeTitle()
            Text(subtitle)
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
