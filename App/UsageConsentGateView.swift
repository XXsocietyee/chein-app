import SwiftUI

/// UserDefaults holds only the agreed or refused document versions and pending request IDs, never tokens.
final class UserDefaultsUsageConsentStorage: UsageConsentStorage, @unchecked Sendable {
    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    func data(forKey key: String) -> Data? { defaults.data(forKey: key) }
    func set(_ value: Data?, forKey key: String) { defaults.set(value, forKey: key) }
}

enum UsageConsentEnvironment {
    /// DEBUG launches that carry any argument (every UI test does) start with consent treated as
    /// given in memory, so existing entry flows stay unchanged; `--uitesting-usage-consent-pending`
    /// exercises the real gate with isolated storage. The XCTest-hosted app (AppUnit target) also
    /// starts granted, so a launch sheet never covers test-owned windows. Plain launches and Release use UserDefaults.
    static var policy: UsageConsentPolicy {
#if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--uitesting-usage-consent-pending") { return UsageConsentPolicy(storage: UsageConsentFixtureStorage.pending) }
        let xctestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        if args.count > 1 || xctestHost { return UsageConsentPolicy(storage: UsageConsentFixtureStorage.granted) }
#endif
        return UsageConsentPolicy(storage: UserDefaultsUsageConsentStorage())
    }
}

#if DEBUG
/// Per-process memory only, so UI tests never read or write the real stored choice.
enum UsageConsentFixtureStorage {
    static let pending = MemoryUsageConsentStorage()
    static let granted: MemoryUsageConsentStorage = {
        let storage = MemoryUsageConsentStorage(); try? UsageConsentPolicy(storage: storage).agree(agreementChecked: true); return storage
    }()
}

final class MemoryUsageConsentStorage: UsageConsentStorage {
    private var values: [String: Data] = [:]
    func data(forKey key: String) -> Data? { values[key] }
    func set(_ value: Data?, forKey key: String) { values[key] = value }
}
#endif

/// Mini-program `components/cy/privacy-gate`: the in-page half sheet. It cannot be swiped away, and it has no close control.
/// Continuing agrees to both documents. There is no checkbox; the home gate also names city and roam location.
struct UsageConsentGateView: View {
    let market: RegionalMarket?
    /// Home first open passes this (pages/index `cy-privacy-gate location`). Other hosts, including 我的 login, do not.
    var includesLocation = false
    let onAgree: () -> Void
    let onDecline: () -> Void
    var legalReader: any SettingsLegalReading = SettingsBundledLegalReader(
        privacyPolicyApproved: RegionalLaunchConfiguration.composition.reviewed?.legalCatalogApproved == true
    )
    @Environment(\.locale) private var locale
    @State private var agreeTaps = 0
    @State private var document: AuthEntryLegalSheet?

    var body: some View {
        // The sheet carries its own in-page title, so it has no navigation stack and no bar to hide.
        // QA-209: scrolls only when the content is taller than the sheet (AX sizes), so both buttons stay reachable.
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                header
                bullets
                terms
                agreeButton
                declineButton
            }
            .padding(CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CYDS.Tone.bg)
        .themeDomain(.player)
        .cySheet(item: $document) { sheet in
            NavigationStack {
                SettingsLegalDocumentView(type: sheet.type, market: UserMarketMemory.legalDocumentMarket(deployment: market), reader: legalReader)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button { document = nil } label: {
                                Image(systemName: "xmark").accessibilityLabel(Text("action.close"))
                            }
                            .accessibilityIdentifier("usageConsent.legal.close")
                        }
                    }
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .interactiveDismissDisabled()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Image(systemName: "lock.fill")
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
                .background(CYDS.Tone.card, in: Circle())
                .accessibilityHidden(true)
            Text("authEntry.gate.title", tableName: "AuthEntry")
                .cyText(.pageTitle)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("authEntry.gate.title")
        }
    }

    private var bullets: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            bullet(locale.pick(
                "仅在你使用对应功能时收集必要信息",
                "We only collect what a feature needs, when you use it."
            ), id: "authEntry.gate.collect")
            if includesLocation {
                bullet(locale.pick(
                    "位置用于首页城市、附近内容、到点打卡、现场玩法和漫游记录；只有你开启共享，其他玩家才能看到",
                    "Location is used for your home city, nearby results, check-ins, on-site play and roam records. Other players see it only if you turn on sharing."
                ), id: "authEntry.gate.location")
            }
            bullet(locale.pick(
                "可随时在「设置 · 隐私与定位」中撤回授权",
                "You can withdraw this any time in Settings · Privacy and location."
            ), id: "authEntry.gate.withdraw")
        }
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    private func bullet(_ text: String, id: String) -> some View {
        HStack(alignment: .top, spacing: CYDS.Space.x2) {
            Circle()
                .fill(CYDS.Tone.text2)
                .frame(width: CYDS.Space.x2, height: CYDS.Space.x2)
                .padding(.top, CYDS.Space.x2)
                .accessibilityHidden(true)
            Text(verbatim: text)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(id)
        }
    }

    /// `继续即表示同意` then the two document titles, in that order.
    private var terms: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CYDS.Space.x1) { continueMeans; agreementLink; privacyLink }
            VStack(alignment: .leading, spacing: CYDS.Space.x1) { continueMeans; agreementLink; privacyLink }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var continueMeans: some View {
        Text("authEntry.gate.continueMeans", tableName: "AuthEntry")
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text2)
            .accessibilityIdentifier("authEntry.gate.continueMeans")
    }

    private var agreementLink: some View {
        Button { document = AuthEntryLegalSheet(type: .userAgreement) } label: {
            Text(verbatim: locale.pick("《用户服务协议》", "Terms of Service"))
                .cyText(.caption)
        }
        .buttonStyle(.plain)
        .foregroundStyle(CYDS.Tone.link)
        .accessibilityLabel(Text("authEntry.gate.openAgreement", tableName: "AuthEntry"))
        .accessibilityIdentifier("authEntry.gate.agreement")
    }

    private var privacyLink: some View {
        Button { document = AuthEntryLegalSheet(type: .privacyPolicy) } label: {
            Text(verbatim: locale.pick("《隐私保护指引》", "Privacy Policy"))
                .cyText(.caption)
        }
        .buttonStyle(.plain)
        .foregroundStyle(CYDS.Tone.link)
        .accessibilityLabel(Text("authEntry.gate.openPrivacyGuide", tableName: "AuthEntry"))
        .accessibilityIdentifier("authEntry.gate.privacyGuide")
    }

    /// Native agree control on the mini-program: enabled immediately, one tap agrees to both documents.
    private var agreeButton: some View {
        Button {
            agreeTaps += 1
            onAgree()
        } label: {
            Text("authEntry.gate.agree", tableName: "AuthEntry")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.primary))
        .sensoryFeedback(.success, trigger: agreeTaps)
        .accessibilityIdentifier("authEntry.gate.agree")
        .accessibilityHint(Text("authEntry.gate.continueMeans", tableName: "AuthEntry"))
    }

    /// Text action under the confirm button, not a second equal button beside it.
    private var declineButton: some View {
        Button(action: onDecline) {
            Text("authEntry.gate.decline", tableName: "AuthEntry")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.text))
        .accessibilityIdentifier("authEntry.gate.decline")
    }
}

/// Local wrapper so this file never claims a global Identifiable conformance for a Core type.
struct AuthEntryLegalSheet: Identifiable { let type: SettingsLegalType; var id: String { type.rawValue } }

/// Shown at launch to a signed-out user who has neither agreed to nor refused the current versions.
/// The refusal is stored by `UsageConsentPolicy`, so later launches do not ask again.
/// Declining keeps guest browsing (mini-program: no wx.login, public lists still load).
private struct UsageConsentLaunchGate: ViewModifier {
    let signedIn: Bool
    let market: RegionalMarket?
    var presentation: RootPresentationCoordinator? = nil
    let onDecline: () -> Void
    @State private var presented = false
    private let policy = UsageConsentEnvironment.policy

    func body(content: Content) -> some View {
        content
            // The "agreed while signed out" line lives on the privacy page (MP pages/privacy), not app-wide:
            // app-wide it covered the welcome screen's Browse-as-guest button (11-27).
            .onAppear { presented = UsageConsentGateDecision.showAtLaunch(granted: policy.granted, signedIn: signedIn, refused: policy.refused); presentation?.consentActive = presented }
            .onChange(of: presented) { _, value in presentation?.consentActive = value }
            .cySheet(isPresented: $presented) { Group {
                UsageConsentGateView(market: market, includesLocation: true, onAgree: {
                    try? policy.agree(agreementChecked: true); presented = false
                }, onDecline: {
                    policy.decline(); presented = false; onDecline()
                })
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
            }
    }
}

extension View {
    func usageConsentLaunchGate(signedIn: Bool, market: RegionalMarket?, presentation: RootPresentationCoordinator? = nil, onDecline: @escaping () -> Void) -> some View {
        modifier(UsageConsentLaunchGate(signedIn: signedIn, market: market, presentation: presentation, onDecline: onDecline))
    }
}

/// Sign-in surfaces require the current agreement first; reopening the gate is always explicit.
struct UsageConsentSignInRequirement: View {
    let market: RegionalMarket?
    var policy: UsageConsentPolicy = UsageConsentEnvironment.policy
    @Binding var granted: Bool
    @State private var presented = false

    var body: some View {
        Section {
            Text("authEntry.gate.requiredForSignIn", tableName: "AuthEntry")
                .accessibilityIdentifier("authEntry.gate.requiredForSignIn")
            Button { presented = true } label: { Text("authEntry.gate.review", tableName: "AuthEntry") }
                .accessibilityIdentifier("authEntry.gate.review")
                .accessibilityLabel(Text("authEntry.gate.review", tableName: "AuthEntry"))
                .accessibilityValue(Text("authEntry.gate.requiredForSignIn", tableName: "AuthEntry"))
                .accessibilityHint(Text("authEntry.gate.lead", tableName: "AuthEntry"))
        }
        .cySheet(isPresented: $presented) { Group {
            UsageConsentGateView(market: market, onAgree: {
                try? policy.agree(agreementChecked: true); granted = policy.granted; presented = false
            }, onDecline: { policy.decline(); granted = false; presented = false })
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.hidden)
        }
    }
}
