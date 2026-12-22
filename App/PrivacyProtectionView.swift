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
    @Environment(\.dismiss) private var dismiss
    @State private var granted: Bool
    /// index.wxml:8 checkbox 我已阅读并同意; unticked on every visit.
    @State private var serviceAgreed = false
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

    /// index.wxml:7-9 + 17-25: the forced decision. 同意并继续 stays disabled until the box is ticked.
    @ViewBuilder private var pendingSections: some View {
        Section { Text("authEntry.gate.lead", tableName: "AuthEntry").font(.body).foregroundStyle(.secondary) }
        Section {
            Toggle(isOn: $serviceAgreed) { Text("pp6.privacy.agreeLead") }
            Button { document = AuthEntryLegalSheet(type: .userAgreement) } label: { Text("pp6.privacy.serviceDoc") }
                .buttonStyle(.cy(.link, fullWidth: false))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(Text("pp6.privacy.serviceDoc.a11y"))
                .accessibilityIdentifier("authEntry.privacy.agreement")
            Button { document = AuthEntryLegalSheet(type: .privacyPolicy) } label: { Text("pp6.privacy.guideDoc") }
                .buttonStyle(.cy(.link, fullWidth: false))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(Text("pp6.privacy.viewGuide.a11y"))
                .accessibilityIdentifier("authEntry.privacy.guide")
            if !isPrivacyPolicyBundled { guideUnavailable }
        }
        Section {
            // 2026-08-06 owner: 不同意 on the left, 同意 on the right.
            HStack(spacing: CYDS.Space.x3) {
                Button(action: declineAndLeave) { Text("authEntry.gate.decline", tableName: "AuthEntry") }
                    .buttonStyle(CYDSButtonStyle(kind: .secondary))
                Button(action: agreeAndLeave) { Text("authEntry.gate.agree", tableName: "AuthEntry") }
                    .buttonStyle(CYDSButtonStyle(kind: .primary))
                    .disabled(!serviceAgreed)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
    }

    /// index.wxml:11-13 + 27-60: the guide link, then 首页城市自动定位 · 附近的人位置分享 · 漫游定位 · 我的待审媒体.
    /// Their controls live on Settings › 隐私与定位 (the same page `moreSettings` opens); signed-out hosts hide the list.
    @ViewBuilder private var settledSections: some View {
        Section {
            Button { document = AuthEntryLegalSheet(type: .privacyPolicy) } label: { Text("pp6.privacy.viewGuide") }
                .buttonStyle(.cy(.link, fullWidth: false))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("authEntry.privacy.guide")
                .accessibilityLabel(Text("pp6.privacy.viewGuide.a11y"))
            if !isPrivacyPolicyBundled { guideUnavailable }
        }
        if signedIn, let moreSettings {
            Section {
                ForEach(PP6PrivacySettledRow.allCases, id: \.self) { row in
                    NavigationLink { moreSettings() } label: {
                        Text(LocalizedStringKey(row.titleKey), tableName: "MemberProfile")
                    }
                }
            }
            .accessibilityIdentifier("privacy.page.moreSettings")
        }
    }

    private var guideUnavailable: some View {
        ContentUnavailableView {
            Label { Text("authEntry.privacy.guideUnavailable", tableName: "AuthEntry") } icon: { Image(systemName: "doc.questionmark") }
        }
        .accessibilityIdentifier("privacy.page.guideUnavailable")
    }

    /// MP agreePrivacy: the choice is kept on this device (recorded once signed in and online), then the page closes.
    private func agreeAndLeave() {
        guard serviceAgreed else { return }
        try? policy.agree(agreementChecked: serviceAgreed)
        granted = policy.granted
        UsageConsentRecording.send()
        if granted { dismiss() }
    }

    /// MP disagreePrivacy: clears the stored choice, then leaves. Browsing stays available.
    private func declineAndLeave() {
        policy.decline(accountID: UsageConsentRecording.accountID)
        UsageConsentRecording.send()
        UsageConsentLocationGate.stopSessions()
        granted = policy.granted
        dismiss()
    }

    @discardableResult
    mutating func withdrawConsent() -> Bool {
        policy.decline()
        return policy.granted
    }

    var body: some View {
        Form {
            // pp6 (pages/privacy/index.wxml): pending = lead, 我已阅读并同意《用户服务协议》《隐私保护指引》, then
            // 暂不同意 · 同意并继续 side by side; settled = 查看《隐私保护指引》, then one grouped list in the source order.
            if granted { settledSections } else { pendingSections }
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
                        policy.decline(accountID: UsageConsentRecording.accountID)
                        UsageConsentRecording.send()
                        UsageConsentLocationGate.stopSessions()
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

/// pages/privacy/index.wxml:29-57 settled rows, in source order.
fileprivate enum PP6PrivacySettledRow: String, CaseIterable {
    case homeCity, presence, roam, media
    var titleKey: String { "member.privacy." + rawValue + ".title" }
}
