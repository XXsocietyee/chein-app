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
    /// vf 12-11: `.privacy-lead` (body, text-body, loose leading) → `.privacy-check` one caption row (checkbox +
    /// 我已阅读并同意 + two underlined 《》 doc links) → `.privacy-actions` (gap 20rpx, margin-top space-4).
    @ViewBuilder private var pendingSections: some View {
        Text("authEntry.gate.lead", tableName: "AuthEntry")
            .cyText(.body)
            .foregroundStyle(CYDS.Tone.text2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        // MP checkbox-group: a WeChat checkbox (scale .8) on one caption line; the two 《》 open the documents.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CYDS.Space.x1) { agreeCheck; serviceDocLink; guideDocLink }
            VStack(alignment: .leading, spacing: 0) {
                agreeCheck
                HStack(spacing: CYDS.Space.x1) { serviceDocLink; guideDocLink }
            }
        }
        .cyText(.caption)
        .foregroundStyle(CYDS.Tone.text2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, CYDS.Space.x3 - CYDS.Space.x4)
        if !isPrivacyPolicyBundled { guideUnavailable }
        // 2026-08-06 owner: 不同意 on the left, 同意 on the right (gap --cy-space-2-5 = 10 pt).
        HStack(spacing: mpPairGap) {
            Button(action: declineAndLeave) { Text("authEntry.gate.decline", tableName: "AuthEntry") }
                .buttonStyle(CYDSButtonStyle(kind: .secondary))
            Button(action: agreeAndLeave) { Text("authEntry.gate.agree", tableName: "AuthEntry") }
                .buttonStyle(CYDSButtonStyle(kind: .primary))
                .disabled(!serviceAgreed)
        }
    }

    /// MP `<checkbox value="service">` + 我已阅读并同意: a tappable square, read as a toggle by VoiceOver.
    private var agreeCheck: some View {
        Button { serviceAgreed.toggle() } label: {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: serviceAgreed ? "checkmark.square.fill" : "square")
                    .font(.body.weight(.medium))
                    .foregroundStyle(serviceAgreed ? CYDS.Tone.text : CYDS.Tone.text2)
                    .accessibilityHidden(true)
                Text("pp6.privacy.agreeLead")
            }
            .frame(minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(serviceAgreed ? Text("fixr9.ap.consent.checked") : Text("fixr9.ap.consent.unchecked"))
    }

    /// `.privacy-doc`: title colour + underline (MP has no link hue on this page).
    private var serviceDocLink: some View {
        Button { document = AuthEntryLegalSheet(type: .userAgreement) } label: {
            Text("pp6.privacy.serviceDoc").underline().foregroundStyle(CYDS.Tone.text)
                .frame(minHeight: CYDS.Size.touch).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("pp6.privacy.serviceDoc.a11y"))
        .accessibilityIdentifier("authEntry.privacy.agreement")
    }

    private var guideDocLink: some View {
        Button { document = AuthEntryLegalSheet(type: .privacyPolicy) } label: {
            Text("pp6.privacy.guideDoc").underline().foregroundStyle(CYDS.Tone.text)
                .frame(minHeight: CYDS.Size.touch).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("pp6.privacy.viewGuide.a11y"))
        .accessibilityIdentifier("authEntry.privacy.guide")
    }

    /// index.wxml:11-13 + 27-60: the guide link, then 首页城市自动定位 · 附近的人位置分享 · 漫游定位 · 我的待审媒体.
    /// Their controls live on Settings › 隐私与定位 (the same page `moreSettings` opens); signed-out hosts hide the list.
    /// vf 12-11: `.privacy-link` (title colour, body, underline) then `.privacy-list` — one card (radius-lg 16,
    /// padding 0 space-4, comp-card-bg) of 112rpx rows split by 1rpx border-subtle lines.
    @ViewBuilder private var settledSections: some View {
        Button { document = AuthEntryLegalSheet(type: .privacyPolicy) } label: {
            Text("pp6.privacy.viewGuide")
                .cyText(.bodyCompact)
                .underline()
                .foregroundStyle(CYDS.Tone.text)
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("authEntry.privacy.guide")
        .accessibilityLabel(Text("pp6.privacy.viewGuide.a11y"))
        if !isPrivacyPolicyBundled { guideUnavailable }
        if signedIn, let moreSettings {
            VStack(spacing: 0) {
                ForEach(Array(PP6PrivacySettledRow.allCases.enumerated()), id: \.element) { index, row in
                    if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                    NavigationLink { moreSettings() } label: {
                        HStack(spacing: CYDS.Space.x3) {
                            Text(LocalizedStringKey(row.titleKey), tableName: "MemberProfile")
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: mpRowMinHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CYListRowButtonStyle())
                }
            }
            .padding(.horizontal, CYDS.Space.x4)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("privacy.page.moreSettings")
        }
    }

    /// MP `--cy-space-2-5` (20rpx) between the two decision buttons.
    private var mpPairGap: CGFloat { 10 }
    /// MP `.privacy-row` min-height 112rpx.
    private var mpRowMinHeight: CGFloat { 56 }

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
        if granted { dismiss() }
    }

    /// MP disagreePrivacy: clears the stored choice, then leaves. Browsing stays available.
    private func declineAndLeave() {
        policy.decline()
        granted = policy.granted
        dismiss()
    }

    @discardableResult
    mutating func withdrawConsent() -> Bool {
        policy.decline()
        return policy.granted
    }

    var body: some View {
        ScrollView {
            // pp6 (pages/privacy/index.wxml): pending = lead, 我已阅读并同意《用户服务协议》《隐私保护指引》, then
            // 暂不同意 · 同意并继续 side by side; settled = 查看《隐私保护指引》, then one grouped list in the source order.
            // vf 12-11: flat --cy-color-bg-page, content at --cy-page-x, MP blocks stacked with their own margins.
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if granted { settledSections } else { pendingSections }
                // Native-only below the MP blocks: the guide summary and this device's consent record.
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    ForEach(PrivacyGuideSummaryPresentation.defaultItems) { item in
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text(LocalizedStringKey(item.id + ".title"), tableName: "PrivacyGuideSummary")
                                .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text)
                            Text(LocalizedStringKey(item.id + ".detail"), tableName: "PrivacyGuideSummary")
                                .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(CYDS.Space.x4)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("privacy.guide.summaryItems")
                consentCard
                SessionLocationHoldsSection()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x6)
        }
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

    /// This device's agreement state + 撤回 (native-only), drawn as one MP card (radius-lg, space-4 padding).
    private var consentCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            LabeledContent {
                if granted { Label { Text("authEntry.privacy.consentGranted", tableName: "AuthEntry") } icon: { Image(systemName: "checkmark.seal") }.foregroundStyle(CYColor.successText) }
                else { Label { Text("authEntry.privacy.consentMissing", tableName: "AuthEntry") } icon: { Image(systemName: "exclamationmark.circle") }.foregroundStyle(CYColor.warningText) }
            } label: { Text("authEntry.privacy.consentStatus", tableName: "AuthEntry").foregroundStyle(CYDS.Tone.text) }
                .cyText(.bodyCompact)
                .accessibilityIdentifier("authEntry.privacy.consentStatus")
                .accessibilityLabel(Text("authEntry.privacy.consentStatus", tableName: "AuthEntry"))
                .accessibilityValue(Text(LocalizedStringKey(granted ? "authEntry.privacy.consentGranted" : "authEntry.privacy.consentMissing"), tableName: "AuthEntry"))
            Text("authEntry.privacy.manage", tableName: "AuthEntry").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
            // MP pages/privacy: agreed while signed out -> recorded once back online.
            if granted && !signedIn {
                Text("usageConsent.offline.signedOut").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("usageConsent.offline.signedOut")
            }
            if granted {
                // MP 撤回 is a `cy-btn variant="secondary" size="sm"` (the grey small capsule).
                CYTextPill("compliance.revoke") {
                    policy.decline()
                    granted = policy.granted
                }
                .accessibilityIdentifier("authEntry.privacy.withdrawConsent")
                .accessibilityLabel(Text("compliance.revoke"))
                .accessibilityValue(Text("authEntry.privacy.consentGranted", tableName: "AuthEntry"))
                .accessibilityHint(Text("authEntry.privacy.manage", tableName: "AuthEntry"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }
}

/// pages/privacy/index.wxml:29-57 settled rows, in source order.
fileprivate enum PP6PrivacySettledRow: String, CaseIterable {
    case homeCity, presence, roam, media
    var titleKey: String { "member.privacy." + rawValue + ".title" }
}
