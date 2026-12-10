import SwiftUI

/// Mini-program pages/privacy (route title 隐私保护): the gate summary, the document links,
/// and this device's agreement state. The settled page's guide link is
/// `查看《隐私保护指引》` (index.wxml). 首页城市自动定位, 附近的人, 漫游定位, 我的待审媒体,
/// and 转动模型 stay on Settings › Privacy and location.
struct PrivacyProtectionView: View {
    let market: RegionalMarket?
    var policy: UsageConsentPolicy = UsageConsentEnvironment.policy
    var legalReader: any SettingsLegalReading = SettingsBundledLegalReader(
        privacyPolicyApproved: RegionalLaunchConfiguration.composition.reviewed?.legalCatalogApproved == true
    )
    @Environment(\.locale) private var locale
    @State private var granted: Bool
    private let signedIn: Bool
    @State private var document: AuthEntryLegalSheet?
    /// mp-settings r3: MP pages/privacy settled state lists 首页城市自动定位 · 附近的人位置分享 · 漫游定位 · 我的待审媒体
    /// under the guide link. Signed-in hosts pass the same controls page Settings › 隐私与定位 opens; nil hides the row.
    var moreSettings: (() -> AnyView)? = nil

    init(market: RegionalMarket?, policy: UsageConsentPolicy = UsageConsentEnvironment.policy,
         legalReader: (any SettingsLegalReading)? = nil, signedIn: Bool = false,
         moreSettings: (() -> AnyView)? = nil) {
        self.market = market
        self.moreSettings = moreSettings
        self.signedIn = signedIn
        self.policy = policy
        let resolvedReader = legalReader ?? SettingsBundledLegalReader(
            privacyPolicyApproved: RegionalLaunchConfiguration.composition.reviewed?.legalCatalogApproved == true
        )
        self.legalReader = resolvedReader
        _granted = State(initialValue: policy.granted)
    }

    private var isPrivacyPolicyBundled: Bool {
        (legalReader as? SettingsBundledLegalReader)?.privacyPolicyApproved == true
    }

    @discardableResult
    mutating func withdrawConsent() -> Bool {
        policy.decline()
        return policy.granted
    }

    var body: some View {
        Form {
            // B-PV-03: the page title is the inline system title; the lead stays as the first line.
            Section { Text("authEntry.gate.lead", tableName: "AuthEntry").font(.body).foregroundStyle(.secondary) }
            Section {
                ForEach(PrivacyGuideSummaryPresentation.defaultItems) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(LocalizedStringKey(item.id + ".title"), tableName: "PrivacyGuideSummary").font(.body)
                        Text(LocalizedStringKey(item.id + ".detail"), tableName: "PrivacyGuideSummary").font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .accessibilityIdentifier("privacy.guide.summaryItems")
            Section {
                // pages/privacy/index.wxml:13 settled link. The settings sheet's
                // 查看《用户隐私保护指引》 is a different row and stays off this page.
                // Pending still opens the agreement; the settled page does not list it.
                Button { document = AuthEntryLegalSheet(type: .privacyPolicy) } label: {
                    Text(verbatim: locale.pick("查看《隐私保护指引》", "View the Privacy Policy"))
                }
                .buttonStyle(.cy(.link, fullWidth: false))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("authEntry.privacy.guide")
                .accessibilityLabel(Text(verbatim: locale.pick("查看《隐私保护指引》", "View the Privacy Policy")))
                if !isPrivacyPolicyBundled {
                    ContentUnavailableView {
                        Label { Text("authEntry.privacy.guideUnavailable", tableName: "AuthEntry") } icon: { Image(systemName: "doc.questionmark") }
                    }
                    .accessibilityIdentifier("privacy.page.guideUnavailable")
                }
                if !granted {
                    Button { document = AuthEntryLegalSheet(type: .userAgreement) } label: { Text("authEntry.gate.openAgreement", tableName: "AuthEntry") }
                        .accessibilityIdentifier("authEntry.privacy.agreement")
                        .accessibilityLabel(Text("authEntry.gate.openAgreement", tableName: "AuthEntry"))
                }
            }
            if granted, signedIn, let moreSettings {
                Section {
                    NavigationLink { moreSettings() } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("privacy.page.moreSettings")
                            Text("privacy.page.moreSettingsDetail").font(.subheadline).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityIdentifier("privacy.page.moreSettings")
                }
            }
            Section {
                LabeledContent {
                    if granted { Label { Text("authEntry.privacy.consentGranted", tableName: "AuthEntry") } icon: { Image(systemName: "checkmark.seal") }.foregroundStyle(CYColor.successText) }
                    else { Label { Text("authEntry.privacy.consentMissing", tableName: "AuthEntry") } icon: { Image(systemName: "exclamationmark.circle") }.foregroundStyle(CYColor.warningText) }
                } label: { Text("authEntry.privacy.consentStatus", tableName: "AuthEntry") }
                    .accessibilityIdentifier("authEntry.privacy.consentStatus")
                    .accessibilityLabel(Text("authEntry.privacy.consentStatus", tableName: "AuthEntry"))
                    .accessibilityValue(Text(LocalizedStringKey(granted ? "authEntry.privacy.consentGranted" : "authEntry.privacy.consentMissing"), tableName: "AuthEntry"))
                Text("authEntry.privacy.manage", tableName: "AuthEntry").font(.footnote).foregroundStyle(.secondary)
                // MP pages/privacy: agreed while signed out -> recorded once back online.
                if granted && !signedIn {
                    Text("usageConsent.offline.signedOut").font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("usageConsent.offline.signedOut")
                }
                if granted {
                    Button(role: .destructive) {
                        policy.decline()
                        granted = policy.granted
                    } label: {
                        Text("compliance.revoke")
                    }
                    .accessibilityIdentifier("authEntry.privacy.withdrawConsent")
                    .accessibilityLabel(Text("compliance.revoke"))
                    .accessibilityValue(Text("authEntry.privacy.consentGranted", tableName: "AuthEntry"))
                    .accessibilityHint(Text("authEntry.privacy.manage", tableName: "AuthEntry"))
                }
            }
            SessionLocationHoldsSection()
            if !granted { UsageConsentSignInRequirement(market: market, policy: policy, granted: $granted) }
        }
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
        .navigationTitle(Text("authEntry.privacy.title", tableName: "AuthEntry")).navigationBarTitleDisplayMode(.inline)
        .cySheet(item: $document) { sheet in Group {
            NavigationStack {
                SettingsLegalDocumentView(type: sheet.type, market: UserMarketMemory.legalDocumentMarket(deployment: market), reader: legalReader)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action.close") { document = nil } } }
            }
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }
}
