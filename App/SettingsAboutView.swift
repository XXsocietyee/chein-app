import SwiftUI
import UIKit

/// pages/shezhi/about/index. Settings archetype: hero, fact cards, one copy action. No player-code card.
/// Reads the same bundle facts and CN contact. Missing facts stay an em dash. No ICP, address, or legal body.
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

    private var model: SettingsAboutPageModel { SettingsAboutPageModel(information: appInformation, market: market) }

    var body: some View {
        Form {
            Section {
                VStack(spacing: CYSpacing.md) {
                    // MP about/index.wxss: `/images/cy_logo_mark.png`, aspectFit, --cy-space-8, --cy-radius-md, no backdrop.
                    MPAsset.BrandLogo.cyLogoMark
                        .resizable()
                        .scaledToFit()
                        .frame(width: CYSpacing.jumbo, height: CYSpacing.jumbo)
                        .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                        .accessibilityHidden(true)
                    appName // MP about.wxml: logo + 城瘾 only, no tagline
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            Section {
                SettingsFactRow(title: "settingsNative.about.version", value: appInformation.version == nil ? nil : model.version.text + " (" + model.build.text + ")",
                                identifier: "settingsNative.about.version", systemImage: "number")
                marketRow
                if FirstLaunchOnboarding.isEnabled {
                    Button { showsOnboardingReplay = true } label: {
                        Label("onboarding.replay", systemImage: "play.circle").environment(\.settingsTileTint, SettingsTint.gray)
                    }
                    .accessibilityIdentifier("settingsNative.about.replayOnboarding")
                }
            } header: { Text("settingsNative.about.appSection") } footer: { AIGCFilingNumberText() }
            .labelStyle(SettingsTileLabelStyle())
            .listRowBackground(CYDS.Tone.card)
            Section {
                ForEach([SettingsLegalType.userAgreement, .privacyPolicy]) { type in
                    NavigationLink {
                        SettingsLegalDocumentView(type: type, market: UserMarketMemory.legalDocumentMarket(deployment: market), reader: legalReader)
                    } label: {
                        // MP about/index.wxml:19 names the second row 隐私保护指引; the pushed document keeps its own title.
                        Label { Text(type == .privacyPolicy ? LocalizedStringKey("settingsNative.about.privacyGuide") : LocalizedStringKey(type.titleKey)) } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconAgreement) } // MP about: icon_agreement on both
                            .environment(\.settingsTileTint, type == .privacyPolicy ? SettingsTint.blue : SettingsTint.gray)
                    }
                    .accessibilityIdentifier("settingsNative.about.openLegal.\(type.rawValue)")
                }
            } header: { Text("settingsNative.about.linksSection") }
            .labelStyle(SettingsTileLabelStyle())
            .listRowBackground(CYDS.Tone.card)
            if let phone = model.contactPhone {
                // B-AB-05: the MP about page has no footer bar; copying the number is the contact row's own action.
                Section {
                    HStack {
                        AccountPublishMPGlyph(MPAsset.FeatureIcon.iconHeadset) // MP about 联系我们 = icon_headset
                            .foregroundStyle(CYDS.Tone.text2)
                        Text(verbatim: phone)
                            .monospacedDigit()
                            .foregroundStyle(CYDS.Tone.text)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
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
                    if let copyStatus {
                        Text(LocalizedStringKey(copyStatus == .copied ? "localCopy.copied" : "localCopy.failed"))
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("settingsNative.about.copyPhone." + (copyStatus == .copied ? "copied" : "failed"))
                    }
                } header: { Text("settingsNative.about.contact") } footer: { Text("settingsNative.about.contactSource") }
                .listRowBackground(CYDS.Tone.card)
            } else {
                // B-AB-03: the MP always offers 联系我们; without a phone the support contact page is the way in.
                Section {
                    NavigationLink { WithdrawalSupportContactView() } label: {
                        Label { Text("settingsNative.about.contact") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconHeadset) }
                    }
                    .accessibilityIdentifier("settingsNative.about.contactFallback")
                }
                .labelStyle(SettingsTileLabelStyle())
                .listRowBackground(CYDS.Tone.card)
            }
            SettingsAttributionsSection(copyText: copyText)
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .cyPageTitle("settingsNative.about.title")
        .cyTransparentEdgeNav()
        .themeDomain(.player)
        .onDisappear { copyStatus = nil; toastMessage = nil }
        .cyFullScreenCover(isPresented: $showsOnboardingReplay) {
            FirstLaunchOnboardingHost(replay: true, onFinish: { _ in showsOnboardingReplay = false })
                .themeDomain(.player)
        }
        .cyToast(message: $toastMessage, tone: copyStatus == .failed ? .warning : .info)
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

    private var marketRow: some View {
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

/// Version and build. The value text keeps the existing identifier only when the bundle provided one.
private struct SettingsFactRow: View {
    let title: LocalizedStringKey
    let value: String?
    let identifier: String
    let systemImage: String
    @Environment(\.cyPalette) private var palette
    private var shown: String { value ?? "—" }

    var body: some View {
        LabeledContent {
            labeledValue
        } label: {
            Label(title, systemImage: systemImage).environment(\.settingsTileTint, SettingsTint.blue)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var labeledValue: some View {
        let text = Text(verbatim: shown)
            .monospacedDigit()
            .foregroundStyle(.secondary)
        if let value {
            text
                .accessibilityLabel(Text(title))
                .accessibilityValue(Text(verbatim: value))
                .accessibilityIdentifier(identifier)
        } else {
            text.accessibilityLabel(Text("settingsNative.about.metadataMissing"))
        }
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
