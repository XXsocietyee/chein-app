import SwiftUI
import UIKit

/// pages/shezhi/about/index. MP order: logo · 城瘾 · 版本 · filing, one menu card (协议 · 隐私保护指引 · 联系我们), then 素材署名. No player-code card.
/// Reads the same bundle facts and CN contact. Missing facts stay an em dash. No address or legal body; the ICP row
/// shows only when `QUESTIFY_ICP_FILING` is set.
/// The generative-AI filing number (`aigcFilingNo`) shows under the version only when the features read supplies it.
@MainActor struct SettingsAboutView: View {
    let market: RegionalMarket?
    let appInformation: SettingsAppInformation
    let legalReader: any SettingsLegalReading
    var copyText: (String) throws -> Void = { LocalPasteboard.copy($0) }
    @Environment(\.cyPalette) private var palette
    @Environment(\.locale) private var locale
    @State private var copyStatus: CopyStatus?
    @State private var toastMessage: LocalizedStringKey?
    /// cloud-1205 onboarding: replays the first-launch flow. Hidden when `FirstLaunchOnboarding.isEnabled` is off.
    @State private var showsOnboardingReplay = false
    private enum CopyStatus { case copied, failed }

    /// The contact facts follow the player's storefront (a US player on the China deployment gets no mainland phone).
    private var model: SettingsAboutPageModel {
        SettingsAboutPageModel(information: appInformation, market: UserMarketMemory.legalDocumentMarket(deployment: market))
    }

    /// Liquid Dark (std-refs §6 / 1706): logo + name on the canvas, then one big dark card per group, rows separated
    /// by spacing (no dividers, no default Form), section notes in 13 pt text2 under their card.
    var body: some View {
        ScrollView {
            // vf 12-11: MP about/index.wxss .about-content — one column, --cy-space-4 between hero, menu and
            // 素材署名, --cy-page-x sides; no cards (the menu and hero sit on --cy-color-bg-page).
            VStack(alignment: .leading, spacing: ProfileSettingsMP.space4) {
                VStack(spacing: CYSpacing.md) {
                    // MP about/index.wxss: `/images/cy_logo_mark.png`, aspectFit, --cy-space-8, --cy-radius-md, no backdrop.
                    MPAsset.BrandLogo.cyLogoMark
                        .resizable()
                        .scaledToFit()
                        .frame(width: CYSpacing.jumbo, height: CYSpacing.jumbo)
                        .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                        .accessibilityHidden(true)
                    appName // MP about.wxml: logo + 城瘾 only, no tagline
                    // pp7: MP about.wxml:12-13 — 「版本 {{version}}」 and the AIGC filing number sit under the name, not in a card.
                    VStack(spacing: CYDS.Space.x1) {
                        versionLine
                        AIGCFilingNumberText()
                            .cyText(.label)
                            .foregroundStyle(CYDS.Tone.text2)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
                // MP .about-app: padding --cy-space-5 --cy-space-4.
                .padding(.vertical, ProfileSettingsMP.space5)
                .padding(.horizontal, ProfileSettingsMP.space4)
                // pp7: MP about.wxml:17-21 — one menu card: 用户服务协议 → 隐私保护指引 → 联系我们.
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    ProfileSettingsMPCellList {
                        ForEach([SettingsLegalType.userAgreement, .privacyPolicy]) { type in
                            NavigationLink {
                                SettingsLegalDocumentView(type: type, market: UserMarketMemory.legalDocumentMarket(deployment: market), reader: legalReader)
                            } label: {
                                // MP about/index.wxml:19 names the second row 隐私保护指引; the pushed document keeps its own title.
                                aboutRowChrome(Label { Text(type == .privacyPolicy ? LocalizedStringKey("settingsNative.about.privacyGuide") : LocalizedStringKey(type.titleKey)) } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconAgreement) } // MP about: icon_agreement on both
                                    .environment(\.settingsTileTint, type == .privacyPolicy ? SettingsTint.accent : SettingsTint.gray), chevron: true)
                            }
                            .accessibilityIdentifier("settingsNative.about.openLegal.\(type.rawValue)")
                        }
                        contactRow
                    }
                    if model.contactPhone != nil {
                        Text("settingsNative.about.contactSource")
                            .cyText(.label)
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, ProfileSettingsMP.cellPadX)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: ProfileSettingsMP.radiusLG, style: .continuous))
                // App-only facts (no MP row): storefront market and the onboarding replay follow the MP menu.
                ProfileSettingsMPCellList {
                    marketRow(UserMarketMemory.legalDocumentMarket(deployment: market))
                    if let icp = appInformation.icpFiling { icpRow(icp) }
                    if FirstLaunchOnboarding.isEnabled {
                        Button { showsOnboardingReplay = true } label: {
                            aboutRowChrome(Label("onboarding.replay", systemImage: "play.circle").environment(\.settingsTileTint, SettingsTint.gray))
                        }
                        .accessibilityIdentifier("settingsNative.about.replayOnboarding")
                    }
                }
                // MP .sz-attribution: margin-top --cy-space-6, padding 0 --cy-space-2, no card.
                VStack(alignment: .leading, spacing: ProfileSettingsMP.space3) {
                    SettingsAttributionsSection(copyText: copyText)
                }
                    .padding(.horizontal, ProfileSettingsMP.space2)
                    .padding(.top, ProfileSettingsMP.space6 - ProfileSettingsMP.space4)
            }
            .labelStyle(ProfileSettingsMPCellLabelStyle())
            .buttonStyle(.plain)
            .tint(CYDS.Tone.text)
            .padding(.horizontal, ProfileSettingsMP.pageX)
            .padding(.bottom, ProfileSettingsMP.space4)
        }
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
        .cyPageTitle("settingsNative.about.title")
        .cyTransparentEdgeNav()
        .themeDomain(.player)
        .onDisappear { copyStatus = nil; toastMessage = nil }
        // Tier 3 (std-common §7): the onboarding replay is a full-screen glass cover; drag down ends the replay.
        .cyFullScreenGlassCover(isPresented: $showsOnboardingReplay) {
            FirstLaunchOnboardingHost(replay: true, onFinish: { _ in showsOnboardingReplay = false })
                .themeDomain(.player)
        }
        .cyToast(message: $toastMessage, tone: copyStatus == .failed ? .warning : .info)
    }

    /// MP about.wxml:12 `版本 {{version}}`; the build rides along. A missing bundle version stays an em dash and drops the identifier.
    @ViewBuilder private var versionLine: some View {
        if appInformation.version != nil {
            Text("pp7.about.versionLine \(model.version.text + " (" + model.build.text + ")")")
                .monospacedDigit()
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityIdentifier("settingsNative.about.version")
        } else {
            Text("pp7.about.versionLine \(SettingsAboutMetadataPhase.unknownText)")
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityLabel(Text("settingsNative.about.metadataMissing"))
        }
    }

    /// MP about.wxml:20 联系我们 (open-type=contact). With a CN service number the row shows it with a copy action;
    /// without one it opens the support contact page (B-AB-03).
    @ViewBuilder private var contactRow: some View {
        if let phone = model.contactPhone {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                HStack(spacing: CYDS.Space.x2) {
                    Label { Text("settingsNative.about.contact") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconHeadset) } // MP about 联系我们 = icon_headset
                    Spacer(minLength: 0)
                    Text(verbatim: phone)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text2)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("settingsNative.about.contactPhone")
                    Button { copy(phone) } label: {
                        Image(systemName: "doc.on.doc")
                            .foregroundStyle(CYDS.Tone.text2)
                            .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("settingsNative.about.copyPhone"))
                    .accessibilityIdentifier("settingsNative.about.copyPhone")
                }
                .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                if let copyStatus {
                    Text(LocalizedStringKey(copyStatus == .copied ? "localCopy.copied" : "localCopy.failed"))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("settingsNative.about.copyPhone." + (copyStatus == .copied ? "copied" : "failed"))
                }
            }
        } else {
            NavigationLink { WithdrawalSupportContactView() } label: {
                aboutRowChrome(Label { Text("settingsNative.about.contact") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconHeadset) }, chevron: true)
            }
            .accessibilityIdentifier("settingsNative.about.contactFallback")
        }
    }

    private var appName: some View {
        // B-AB-04: MP about/index.wxml shows the product name 城瘾 only; the English brand is Chein.
        // Name size is --cy-type-section-title at weight 700.
        Text(verbatim: AppLanguage.interfaceIsChinese(locale) ? "城瘾" : "Chein")
            .cyText(.sectionTitle, weight: .bold)
            .foregroundStyle(.primary)
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("settingsNative.about.appName")
    }

    /// One card row: label leading, optional chevron trailing, 44 pt minimum, whole row tappable (same chrome as Settings).
    private func aboutRowChrome<L: View>(_ label: L, chevron: Bool = false) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            label
            Spacer(minLength: 0)
            if chevron {
                ProfileSettingsMPChevron()
            }
        }
        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// The player's own market, as Settings home shows it (`legalDocumentMarket`), not the deployment's.
    private func marketRow(_ market: RegionalMarket?) -> some View {
        LabeledContent {
            Text(verbatim: SettingsHomePage.marketText(market)).foregroundStyle(.secondary)
        } label: {
            Label("region.market", systemImage: "globe").environment(\.settingsTileTint, SettingsTint.teal)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("region.market"))
        .accessibilityValue(Text(verbatim: SettingsHomePage.marketText(market)))
        .accessibilityIdentifier("settingsNative.about.market")
    }

    private func icpRow(_ number: String) -> some View {
        let title = AppLanguage.interfaceIsChinese(locale) ? "ICP 备案号" : "ICP filing"
        return LabeledContent {
            Text(verbatim: number)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        } label: {
            Label { Text(verbatim: title) } icon: { Image(systemName: "checkmark.seal") }
                .environment(\.settingsTileTint, SettingsTint.gray)
        }
        .frame(minHeight: CYDS.Size.touch)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: number))
        .accessibilityIdentifier("settingsNative.about.icpFiling")
    }

    private func copy(_ phone: String) {
        do {
            try copyText(phone)
            copyStatus = .copied
        } catch {
            copyStatus = .failed
        }
        let key: String.LocalizationValue = copyStatus == .copied ? "localCopy.copied" : "localCopy.failed"
        toastMessage = copyStatus == .copied ? "localCopy.copied" : "localCopy.failed"
        UIAccessibility.post(notification: .announcement, argument: appLocalized(key, locale: locale))
    }
}

#if DEBUG
#Preview("About · player") {
    NavigationStack {
        SettingsAboutView(
            market: .china,
            appInformation: SettingsAppInformation(info: [
                "CFBundleDisplayName": "Chein",
                "CFBundleShortVersionString": "0.1.0",
                "CFBundleVersion": "1"
            ]),
            legalReader: SettingsBundledLegalReader()
        )
    }
    .themeDomain(.player)
}

#Preview("About · merchant") {
    NavigationStack {
        SettingsAboutView(
            market: nil,
            appInformation: SettingsAppInformation(info: [:]),
            legalReader: SettingsBundledLegalReader()
        )
    }
    .themeDomain(.merchant)
}
#endif
