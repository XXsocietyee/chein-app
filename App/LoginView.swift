import CheinApp
import CheinDesign
import CheinRoute
import SwiftUI

struct LoginView: View {
    let intent: RegistrationIntent
    @EnvironmentObject private var session: AppSession
    @ObservedObject private var age = CheinAgeSession.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme
    @State private var username = ""
    @State private var password = ""
    @State private var consentGranted = UsageConsentEnvironment.policy.granted
    /// A sign-in button was tapped before the agreement was on record: the agreement sheet asks first (P33).
    @State private var asksConsent = false
    /// Phone was the button that asked. Agreeing continues into the phone page, the same way the mini-program continues login after the gate.
    @State private var resumePhoneAfterConsent = false
    @FocusState private var focusedField: Field?
    private enum Field { case username, password }

#if DEBUG
    /// Design fixtures only: stub values injected into the real page (no network, no session mutation).
    struct DesignOverride {
        var showsPassword = true; var username = ""; var errorKey: String?; var working = false
        /// The `login-player` fixture has no reviewed composition; this coordinator shows the approved Apple button.
        var authChannels: AuthChannelCoordinator?
    }
    var designOverride: DesignOverride?
#endif
    private var showsPasswordForm: Bool {
#if DEBUG
        if let designOverride { return designOverride.showsPassword }
        return session.canUsePassword
#else
        return false // Release signs in by phone code (or Apple) only.
#endif
    }
    private var shownErrorKey: String? {
#if DEBUG
        if let designOverride { return designOverride.errorKey }
#endif
        return session.errorKey
    }
    private var working: Bool {
#if DEBUG
        if let designOverride { return designOverride.working }
#endif
        return session.isWorking
    }
    /// L1 P-005: one sheet. The phone page and the legal documents push inside this stack instead of stacking sheets.
    @State private var path: [LoginRoute] = []
    /// The phone page is on the stack (kept as a name so the integrated-login diagnostics read the same).
    private var showsOtherSignIn: Bool { path.contains(.phone) }

    var body: some View {
        // The sign-in sheet owns one `AuthChannelModel`: Sign in with Apple on the first screen and the pushed phone
        // page share it, so a push never restarts or cancels a running authorization.
        // The system's age range closes sign-in here the same way as on the sign-in page.
        if age.closed {
            CheinAgeDeclinedPage(onBack: { dismiss() })
                .environment(\.cheinLang, locale.identifier.hasPrefix("zh") ? .zh : .en)
        } else {
            LoginAuthChannelHost(coordinator: channelCoordinator) { model in
                stack(model)
            }
        }
    }

    private var channelCoordinator: AuthChannelCoordinator {
#if DEBUG
        if let fixture = designOverride?.authChannels { return fixture }
#endif
        return session.authChannels
    }

    // Live login is the `require-login` dialog: title 登录后继续, then the default reason. The confirm word stays 登录.
    // Liquid Dark: that title is the page's large left title (`LoginLargeHeader` in `loginForm`), not a list row.

    @ViewBuilder private func appleSignInSection(_ model: AuthChannelModel) -> some View {
        // P27: no disabled Apple button when no sign-in service is behind it (sweep ffeef67c7 login-player).
        // Sweep 3348aa51f: always the enabled system button; without the agreement a tap asks for it first.
        if appleShown(model) {
            appleButton(model)
        }
    }

    /// The Apple issue line (was the Apple section footer); it sits in the page above the pinned buttons.
    @ViewBuilder private func appleIssue(_ model: AuthChannelModel) -> some View {
        if appleShown(model), let key = model.state.issue?.localizationKey, !showsOtherSignIn {
            Label { Text(LocalizedStringKey(key)) } icon: {
                Image(systemName: model.state.issue == .appleIncomplete ? "info.circle" : "exclamationmark.circle.fill")
            }
            .cyText(.bodyCompact)
            .foregroundStyle(model.state.issue == .appleIncomplete ? CYDS.Tone.text2 : CYColor.dangerText)
            .accessibilityIdentifier("auth.channels.error")
        }
    }

    /// Phone entry, split out of `loginForm(_:)` so the form type-checks in time. `prominent` only when phone is the
    /// first method on the screen (P33: one primary action).
    @ViewBuilder private func phoneEntrySection(prominent: Bool) -> some View {
        // Phone in both markets (+86 / +1, default from the market). The US page appears once the deployment
        // verified `.internationalPhone`, otherwise nothing renders.
        if session.supportsPhoneSignIn {
            Button {
                // Same as Apple: the button stays enabled and asks for the agreement first (P33).
                if !consentGranted {
                    resumePhoneAfterConsent = true
                    asksConsent = true
                    return
                }
                openPhone()
            } label: {
                Text("auth.signIn")
                    .frame(maxWidth: .infinity)
            }
            .modifier(LoginOtherChannelsStyle(prominent: prominent && !showsPasswordForm))
            .disabled(working)
            .accessibilityIdentifier("auth.otherChannels")
            .accessibilityHint(Text("auth.channels.phoneTitle"))
        }
    }

    /// China presentation leads with the 登录 button (phone), then Sign in with Apple. Any other storefront leads with
    /// Sign in with Apple, then 登录. The confirm word is 登录, never 微信登录. No WeChat sign-in on this sheet.
    @ViewBuilder private func signInChannelSections(_ model: AuthChannelModel) -> some View {
        if signInLeadsWithPhone {
            phoneEntrySection(prominent: true)
            appleSignInSection(model)
        } else {
            appleSignInSection(model)
            phoneEntrySection(prominent: !appleShown(model))
        }
    }

    /// China presentation only. A nil storefront falls back to the backend market (unconfigured builds).
    private var signInLeadsWithPhone: Bool {
        (RegionalLaunchConfiguration.storefrontMarket ?? session.operationalMarket) == .china
    }

    /// Sign in with Apple is on screen: approved and a sign-in service behind it (same test as `appleSignInSection`).
    private func appleShown(_ model: AuthChannelModel) -> Bool {
        model.coordinator.appleConfigurationVerified && model.coordinator.isConfigured
    }

    /// The sign-in form, split out of `stack(_:)` so each part type-checks in time.
    /// Liquid Dark (std-refs 1688/1694): black canvas with one ambient glow, large left title, capsule fields in the
    /// page, and the sign-in buttons pinned 16 pt above the safe area / keyboard (`cyBottomCTA`).
    private func loginForm(_ model: AuthChannelModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                LoginLargeHeader(title: "auth.login.continueTitle", subtitle: "auth.login.reason")
                if showsPasswordForm {
                    passwordFields
                }
                appleIssue(model)
                if !showsPasswordForm, let key = shownErrorKey {
                    Label { Text(LocalizedStringKey(key)) } icon: { Image(systemName: "exclamationmark.circle.fill") }
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYColor.dangerText).accessibilityIdentifier("auth.error")
                }
                SessionRestorationRetrySection(session: session)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .scrollDismissesKeyboard(.interactively)
        .cyBottomCTA {
            VStack(spacing: CYDS.Space.x3) {
                if showsPasswordForm {
                    passwordSignInButton
                }
                signInChannelSections(model)
            }
        }
        .cyLiquidCanvas()
        .modifier(LoginConsentPrompt(
            isPresented: $asksConsent,
            granted: $consentGranted,
            market: session.operationalMarket,
            onAgreed: resumePendingPhone
        ))
    }

    /// DEBUG password fields (release returns false from `showsPasswordForm`): two capsule fields, error helper under them.
    private var passwordFields: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            CYRevolutField(
                label: appLocalized("auth.username", locale: locale),
                text: $username
            )
            .textContentType(.username)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.next)
            .onSubmit { focusedField = .password }

            LoginRevolutSecureField(
                label: appLocalized("auth.password", locale: locale),
                text: $password,
                hasError: shownErrorKey != nil,
                onSubmit: submit
            )
            .focused($focusedField, equals: .password)
            // Validation sits under the fields (std-refs §3 helper row).
            if let key = shownErrorKey {
                Label { Text(LocalizedStringKey(key)) } icon: { Image(systemName: "exclamationmark.circle") }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityIdentifier("auth.error")
            }
        }
    }

    private var passwordSignInButton: some View {
        Button { submit() } label: {
            Text(working ? "auth.phone.verifying" : "auth.signIn")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.primary, busy: working))
        .disabled(!showsPasswordForm || working || username.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || password.isEmpty)
        .accessibilityIdentifier("auth.signIn")
    }

    @ViewBuilder private func loginDestination(_ route: LoginRoute, model: AuthChannelModel) -> some View {
        switch route {
        case .phone:
            AuthChannelView(embeddedModel: model, sessionSnapshot: session.authChannelSnapshot,
                            domesticPhoneVisible: session.supportsPhoneSignIn, countries: session.phoneSignInCountries,
                            passwordOffered: { await session.passwordSignInOffered() })
                // The message was about the code before it. Signing in empties the field, that is no new entry.
                .onChange(of: model.code) { _, value in if !value.isEmpty { model.codeChanged() } }
#if DEBUG
                .onAppear { recordIntegratedLoginPhase("channels_appear") }
                .onDisappear { recordIntegratedLoginPhase("channels_disappear") }
#endif
        case .legal(let type):
            legalDocument(type)
        }
    
    }

    private static func signedIn<V: Equatable>(_ old: V?, _ new: V?) -> Bool { old == nil && new != nil }
    private static func errorAppeared(_ old: String?, _ new: String?) -> Bool { new != nil }

    private func stack(_ model: AuthChannelModel) -> some View {
        NavigationStack(path: $path) {
            loginForm(model)
#if DEBUG
            .onAppear { if let o = designOverride, username.isEmpty, !o.username.isEmpty { username = o.username; password = "design-stub" } }
#endif
            .navigationDestination(for: LoginRoute.self) { route in loginDestination(route, model: model) }
            .themeDomain(.player)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.confirmationAction) { LanguageSwitcher() }
                ToolbarItem(placement:.cancellationAction) {
                    Button {
                        session.cancelPendingLogin(); model.clear(); password=""; dismiss()
                    } label: {
                        Text("auth.login.notNow")
                    }
                    .accessibilityIdentifier("auth.close")
                }
            }
        }
#if DEBUG
        .onChange(of: showsOtherSignIn) { _, value in recordIntegratedLoginPhase(value ? "presentation_true" : "presentation_false") }
#endif
        .sensoryFeedback(.success, trigger: session.account?.id, condition: Self.signedIn)
        .sensoryFeedback(.warning, trigger: session.errorKey, condition: Self.errorAppeared)
        .interactiveDismissDisabled(session.isWorking)
        .onChange(of:session.account?.id) { _,newID in if newID != nil { password=""; model.clear(); dismiss() } }
        .onDisappear { password=""; model.clear(); session.weChatAuth.cancel() }
    }

    private func appleButton(_ model: AuthChannelModel) -> some View {
        VStack(spacing: 8) {
            AuthChannelAppleButton(model: model, needsConsent: !consentGranted, onConsentNeeded: askConsent)
                .id(colorScheme)
                // A fixed 52 pt capsule: the system button is a UIKit view that otherwise grows to fill the pinned
                // CTA area (sweep r1 12-10: e4-login showed a full-screen white button).
                .frame(height: CYDS.Size.button)
                .clipShape(Capsule())
                .accessibilityIdentifier("auth.channels.appleSignIn")
            if model.state.work == .appleAuthorization || model.state.work == .appleExchange {
                ProgressView("auth.channels.appleWorking")
            }
        }
    }

    private func askConsent() {
        resumePhoneAfterConsent = false
        asksConsent = true
    }

    private func openPhone() {
        guard !path.contains(.phone) else { return }
        session.weChatAuth.cancel()
        password = ""
        path.append(.phone)
#if DEBUG
        recordIntegratedLoginPhase("other_action")
#endif
    }

    private func resumePendingPhone() {
        guard resumePhoneAfterConsent, consentGranted else { return }
        resumePhoneAfterConsent = false
        openPhone()
    }

#if DEBUG
    private func recordIntegratedLoginPhase(_ phase: String) {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("--uitesting-integrated-login-diagnostics"),
              let index = args.firstIndex(of: "--uitesting-integrated-native"),
              args.indices.contains(index + 1), args[index + 1] == "denied",
              ["other_action", "channels_appear", "channels_disappear", "presentation_true", "presentation_false"].contains(phase) else { return }
        print("INTEGRATED_LOGIN_FIXTURE phase=" + phase)
    }
#endif
    /// A legal document pushed inside the sign-in sheet (it used to be a third stacked sheet).
    /// QA-415: the documents follow the player's storefront, as the sessionless sheet below does.
    @ViewBuilder private func legalDocument(_ type: SettingsLegalType) -> some View {
        let market = UserMarketMemory.legalDocumentMarket(deployment: session.operationalMarket)
        if type == .privacyPolicy { PrivacyProtectionView(market: market, legalReader: session.legalReader, signedIn: session.account != nil) }
        else { SettingsLegalDocumentView(type: type, market: market, reader: session.legalReader) }
    }
    private func submit() {
        guard showsPasswordForm, session.canUsePassword, !session.isWorking,
              !username.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty, !password.isEmpty else { return }
        focusedField=nil
        let name=username, credential=password
        Task { await session.login(username:name,password:credential);password="" }
    }
}

/// The agreement sheet a sign-in button opens when the agreement is not on record yet.
/// Agreeing records it. Phone continues into the phone page; Apple waits for another tap.
private struct LoginConsentPrompt: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var granted: Bool
    let market: RegionalMarket?
    var onAgreed: () -> Void = {}

    func body(content: Content) -> some View {
        content.cySheet(isPresented: $isPresented) { sheet }
    }

    private var sheet: some View {
        // Not `cySheet`: it forces a visible grabber, and this sheet cannot be swiped away.
        UsageConsentGateView(market: market, onAgree: agree, onDecline: decline)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.hidden)
            .roleThemedPresentation()
    }

    private func agree() {
        let policy = UsageConsentEnvironment.policy
        try? policy.agree(agreementChecked: true)
        granted = policy.granted
        isPresented = false
        if granted { onAgreed() }
    }

    private func decline() {
        UsageConsentEnvironment.policy.decline()
        granted = false
        isPresented = false
    }
}

/// The screen's one prominent action when no password form is shown; otherwise a secondary button.
private struct LoginOtherChannelsStyle: ViewModifier {
    let prominent: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if prominent {
            content.buttonStyle(.cy(.primary))
        } else {
            content.buttonStyle(.cy(.secondary))
        }
    }
}

/// Where the sign-in sheet's navigation stack can go.
private enum LoginRoute: Hashable {
    case phone
    case legal(SettingsLegalType)
}

/// Owns the sign-in sheet's one `AuthChannelModel` for the sheet's lifetime and redraws on its changes.
@MainActor
private struct LoginAuthChannelHost<Content: View>: View {
    @StateObject private var model: AuthChannelModel
    private let content: @MainActor (AuthChannelModel) -> Content

    init(coordinator: AuthChannelCoordinator, @ViewBuilder content: @escaping @MainActor (AuthChannelModel) -> Content) {
        _model = StateObject(wrappedValue: AuthChannelModel(coordinator: coordinator))
        self.content = content
    }

    var body: some View { content(model) }
}

/// Revolut iOS 26 4-state dark secure input capsule matching `CYRevolutField` for masked password entry.
private struct LoginRevolutSecureField: View {
    let label: String
    @Binding var text: String
    var hasError: Bool = false
    var onSubmit: () -> Void

    @FocusState private var isFocused: Bool
    @State private var clearTick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var showsFloatingLabel: Bool { isFocused || !text.isEmpty }
    private var showsClearButton: Bool { (isFocused || hasError) && !text.isEmpty }
    private var fieldFill: Color {
        if hasError { return CYDS.Tone.fieldError }
        return isFocused ? CYDS.Tone.fieldFocused : CYDS.Tone.card
    }

    var body: some View {
        HStack(spacing: CYDS.Space.x2) {
            VStack(alignment: .leading, spacing: 2) {
                if showsFloatingLabel {
                    Text(verbatim: label)
                        .cyText(.caption)
                        .foregroundStyle(hasError ? CYDS.Tone.danger : CYDS.Tone.text2)
                        .transition(.opacity)
                }
                SecureField(
                    "",
                    text: $text,
                    prompt: Text(verbatim: showsFloatingLabel ? "" : label)
                        .foregroundStyle(CYDS.Tone.text3)
                )
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .textContentType(.password)
                .submitLabel(.go)
                .focused($isFocused)
                .onSubmit(onSubmit)
            }
            if showsClearButton {
                Button {
                    clearTick += 1
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .cyText(.body)
                        .foregroundStyle(hasError ? CYDS.Tone.danger : CYDS.Tone.text3)
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.close"))
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x3)
        .frame(minHeight: 58)
        .background(fieldFill, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .animation(reduceMotion ? nil : CYMotion.snappy, value: isFocused)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: hasError)
        .sensoryFeedback(.selection, trigger: clearTick)
    }
}

/// std-refs §2 large left title: 34 pt bold (existing `cyLargeTitle()`), 15 pt text2 subtitle 4 pt under it.
/// Private until the shared collapsing large-title API (std-api `cyLargeTitle(_:subtitle:)`) lands in App/DesignSystem.
private struct LoginLargeHeader: View {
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

/// Only the host owns account state. Even a sessionless launch supplies a real, disabled form.
@MainActor
struct NativeLoginHost: View {
    let session: AppSession?
    @Environment(\.locale) private var locale
    @State private var document: SettingsLegalType?

    var body: some View {
        Group {
            if let session {
                NativeSessionLogin(session: session, legal: openLegal)
            } else {
                CheinLoginForm(phone: .constant(""), code: .constant(""), sending: false, signingIn: false,
                               sent: false, authenticated: false, error: appLocalized("auth.notConfigured", locale: locale),
                               cooldown: 0, phoneEnabled: false, region: Self.sessionlessRegion, send: {}, submit: {}, apple: nil, legal: openLegal)
            }
        }
        .cySheet(item: $document) { type in
            NavigationStack {
                SettingsLegalDocumentView(type: type, market: UserMarketMemory.legalDocumentMarket(deployment: session?.operationalMarket),
                    reader: session?.legalReader ?? SettingsBundledLegalReader(
                        privacyPolicyApproved: RegionalLaunchConfiguration.composition.reviewed?.legalCatalogApproved == true))
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("action.close") { document = nil }
                        }
                    }
            }
            .cySheet(detents: [.large])
        }
    }

    /// No deployment, so nothing can be sent: China keeps its disabled +86 form, the US shows no phone form.
    private static var sessionlessRegion: CheinLoginPhoneRegion? {
        RegionalLaunchConfiguration.storefrontMarket == .unitedStates ? nil : .mainlandChina
    }

    private func openLegal(_ privacy: Bool) {
        document = privacy ? .privacyPolicy : .userAgreement
    }
}

@MainActor
private struct NativeSessionLogin: View {
    @ObservedObject var session: AppSession
    let legal: (Bool) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme
    @State private var consentGranted = UsageConsentEnvironment.policy.granted
    @State private var asksConsent = false
    @State private var pending: PhoneAction?
    /// The phone country the player picked on this page; nil keeps the market's own.
    @State private var chosenCountry: PhoneCountryCode?
    private enum PhoneAction { case send, submit, password }

    private var country: PhoneCountryCode? {
        guard let chosenCountry, session.phoneSignInCountries.contains(chosenCountry) else { return session.phoneSignInCountry }
        return chosenCountry
    }

    var body: some View {
        if !session.restorationFinished {
            CheinLoginForm(phone: .constant(""), code: .constant(""), sending: false, signingIn: false,
                           sent: false, authenticated: false, error: nil, cooldown: 0, phoneEnabled: false,
                           region: country?.loginRegion, regions: session.phoneSignInCountries.map(\.loginRegion),
                           send: {}, submit: {}, apple: AnyView(ProgressView()), legal: legal)
        } else {
            LoginAuthChannelHost(coordinator: session.authChannels) { model in
                form(model)
            }
        }
    }

    private func form(_ model: AuthChannelModel) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { tick in
            CheinLoginForm(
                phone: Binding(get: { model.phone }, set: { value in
                    guard value != model.phone else { return }
                    model.phone = value
                    model.phoneChanged()
                }),
                code: Binding(get: { model.code }, set: { value in
                    guard value != model.code else { return }
                    model.code = value
                    model.codeChanged()
                }),
                sending: model.state.work == .sendingSMS,
                signingIn: model.state.work == .phoneLogin || model.state.work == .passwordLogin,
                sent: model.state.smsSent,
                unconfirmed: model.state.smsUnconfirmed,
                authenticated: session.account != nil,
                error: issue(model, at: tick.date),
                cooldown: AuthChannelCoordinator.smsCooldownRemaining(until: model.state.nextSMSAllowedAt, now: tick.date),
                phoneEnabled: session.supportsPhoneSignIn && model.canStart,
                region: country?.loginRegion,
                regions: session.phoneSignInCountries.map(\.loginRegion),
                choose: { choose($0, model) },
                password: passwordOption(model, at: tick.date),
                send: { perform(.send, model) },
                submit: { perform(.submit, model) },
                apple: apple(model),
                legal: legal
            )
        }
        .modifier(PhonePasswordLifetime(model: model, offered: { await session.passwordSignInOffered() }))
        .modifier(LoginConsentPrompt(isPresented: $asksConsent, granted: $consentGranted, market: session.operationalMarket) {
            guard let action = pending else { return }
            pending = nil
            perform(action, model)
        })
        .onChange(of: asksConsent) { _, presented in
            if !presented && !consentGranted {
                pending = nil
                model.clear()
            }
        }
        .onChange(of: session.authChannelSnapshot) { _, snapshot in
            if snapshot.accountID != nil, model.state.signedIn {
                UserMarketMemory.recordSignIn(phoneCountry: model.signInCountry)
            }
            pending = nil
            asksConsent = false
            model.clear()
        }
        .onDisappear { pending = nil; model.clear() }
    }

    /// A number belongs to one country, so the field starts empty instead of being cut to the other country's length.
    private func choose(_ regionID: String, _ model: AuthChannelModel) {
        guard let picked = session.phoneSignInCountries.first(where: { $0.loginRegion.id == regionID }), picked != country else { return }
        chosenCountry = picked
        model.leavePasswordForm()
        model.phone = ""
        model.phoneChanged()
    }

    private func perform(_ action: PhoneAction, _ model: AuthChannelModel) {
        guard session.restorationFinished, let country, model.canStart else { return }
        guard UsageConsentEnvironment.policy.granted else {
            pending = action
            asksConsent = true
            return
        }
        model.country = country
        switch action {
        case .send: model.sendCode()
        case .submit: model.signIn()
        case .password: model.signInWithPassword()
        }
    }

    /// nil while the server's flag is off, was not read yet, or the country is not +86.
    private func passwordOption(_ model: AuthChannelModel, at date: Date) -> CheinLoginPassword? {
        guard model.offersPassword(for: country) else { return nil }
        return CheinLoginPassword(isActive: model.usesPassword, text: Binding(get: { model.password }, set: { model.password = $0 }),
                                  locked: model.passwordLockMinutes(at: date) != nil,
                                  toggle: { model.switchPasswordForm() }, submit: { perform(.password, model) })
    }

    private func apple(_ model: AuthChannelModel) -> AnyView? {
        guard model.coordinator.appleConfigurationVerified, model.coordinator.isConfigured else { return nil }
        return AnyView(VStack {
            AuthChannelAppleButton(model: model, needsConsent: !UsageConsentEnvironment.policy.granted) {
                pending = nil
                asksConsent = true
            }
            .id(colorScheme)
            .frame(height: CYDS.Size.button)
            .clipShape(Capsule())
            .accessibilityIdentifier("auth.channels.appleSignIn")
            if model.state.work == .appleAuthorization || model.state.work == .appleExchange {
                ProgressView("auth.channels.appleWorking")
            }
            if let message = appleIssue(model) {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(CYColor.dangerText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("auth.channels.appleIssue")
            }
        })
    }

    /// QA-343: an Apple problem is shown under the Apple button, never on the phone field. Cancelling shows nothing.
    private func appleIssue(_ model: AuthChannelModel) -> String? {
        guard let issue = model.state.issue, model.state.issueIsApple, issue != .appleIncomplete else { return nil }
        return appLocalized(String.LocalizationValue(stringLiteral: issue.localizationKey), locale: locale)
    }

    private func issue(_ model: AuthChannelModel, at date: Date) -> String? {
        guard model.coordinator.isConfigured,
              session.supportsPhoneSignIn || model.coordinator.appleConfigurationVerified else {
            return appLocalized("auth.notConfigured", locale: locale)
        }
        let state = model.state
        if model.showsPasswordForm(for: country) {
            if let minutes = model.passwordLockMinutes(at: date) { return appLocalized("auth.password.lockedMinutes \(minutes)", locale: locale) }
            if state.issue == .passwordLocked { return nil }
        }
        // QA-343: this text sits on the phone field or the code boxes; Apple's own problems go to `appleIssue`.
        var messages: [String] = []
        if let issue = state.issue, !state.issueIsApple { messages.append(issue.localizationKey) }
        if state.requiresAppUpdate && state.issue != .upgradeRequired { messages.append(AuthChannelIssue.upgradeRequired.localizationKey) }
        return messages.isEmpty ? nil : messages.map { appLocalized(String.LocalizationValue(stringLiteral: $0), locale: locale) }.joined(separator: "\n")
    }
}
