import SwiftUI
import UIKit

/// Insert these sections inside the existing SettingsView Form. No language picker, new root
/// NavigationStack, regional override, credentials, or session service is created here.
@MainActor struct SettingsSupportSections: View {
    let market: RegionalMarket?
    let complianceCoordinator: AccountComplianceCoordinator?
    private(set) var showsNPCChatDataEntry: Bool
    func hidingNPCChatDataEntry() -> Self { var copy = self; copy.showsNPCChatDataEntry = false; return copy }
    private(set) var showsMarketingEntry = true
    /// r11 B-SZ-10: SettingsView places 营销消息与优惠券 itself (MP shezhi.wxml:21-22).
    func hidingMarketingEntry() -> Self { var copy = self; copy.showsMarketingEntry = false; return copy }
    private(set) var followsMPShezhiOrder = false
    /// mp-settings r3: MP pages/shezhi/shezhi.wxml:31-35 shows 用户服务协议 → 账号注销 → 关于 only. 隐私保护指引 lives in
    /// 隐私与定位 and 关于; 漫游定位 lives inside 隐私与定位 (privacy-sheet); 注销须知 lives inside 账号注销.
    func followingMPShezhiOrder() -> Self { var copy = self; copy.followsMPShezhiOrder = true; return copy }
    private var legalTypes: [SettingsLegalType] { followsMPShezhiOrder ? [.userAgreement] : SettingsLegalType.allCases }
    /// Agreement and privacy follow the storefront. Compliance (including account deletion) keeps `market`,
    /// the deployment, so the deletion notice stays the versioned source document.
    private var legalDocumentMarket: RegionalMarket? { UserMarketMemory.legalDocumentMarket(deployment: market) }
    let soundStore: any SettingsSoundStoring
    let legalReader: any SettingsLegalReading
    let appInformation: SettingsAppInformation
    let copyText: (String) throws -> Void
    init(market: RegionalMarket?, complianceCoordinator: AccountComplianceCoordinator? = nil, soundStore: (any SettingsSoundStoring)? = nil,
         legalReader: (any SettingsLegalReading)? = nil,
         appInformation: SettingsAppInformation = .current(),
         copyText: @escaping (String) throws -> Void = { LocalPasteboard.copy($0) },
         showsNPCChatDataEntry: Bool = true) {
        self.showsNPCChatDataEntry = showsNPCChatDataEntry
        self.complianceCoordinator = complianceCoordinator
        self.market = market; self.soundStore = soundStore ?? SettingsLocalSoundStore()
        self.legalReader = legalReader ?? SettingsBundledLegalReader()
        self.appInformation = appInformation; self.copyText = copyText
    }
    var body: some View {
        Section("settingsNative.legal.title") {
            ForEach(legalTypes) { type in
                NavigationLink {
                    SettingsLegalDocumentView(type: type, market: UserMarketMemory.legalDocumentMarket(deployment: market), reader: legalReader)
                } label: {
                    // MP shezhi 用户服务协议 = icon_lc_scroll-text; the other legal rows use about's icon_agreement.
                    Label { Text(LocalizedStringKey(type.titleKey)) } icon: {
                        AccountPublishMPGlyph(type == .userAgreement ? MPAsset.FeatureIcon.iconLcScrollText : MPAsset.FeatureIcon.iconAgreement)
                    }
                }
                .accessibilityIdentifier("settingsNative.openLegal.\(type.rawValue)")
            }
        }
        .listRowBackground(CYDS.Tone.card)
        if let complianceCoordinator {
            AccountComplianceSettingsSection(makeCoordinator: { complianceCoordinator }, market: market, legalReader: legalReader, showsNPCChatDataEntry: showsNPCChatDataEntry,
                showsMarketingEntry: showsMarketingEntry, showsRoamEntry: !followsMPShezhiOrder)
        } else {
        Section("settingsNative.privacy.title") {
            ForEach(SettingsUnavailableFeature.allCases) { feature in
                NavigationLink {
                    SettingsUnavailableFeatureView(feature: feature, market: market, legalReader: legalReader)
                } label: { Label(LocalizedStringKey(feature.titleKey), systemImage: "lock.shield") }
                .accessibilityIdentifier("settingsNative.openBlocked.\(feature.rawValue)")
            }
        }
        .listRowBackground(CYDS.Tone.card)
        }
        // r11 B-SZ-10: MP shezhi.wxml:31-35 用户服务协议 → 账号注销 → 关于; app-only rows (sound) come after 关于.
        Section {
            NavigationLink {
                // About paints the raw aigcFilingNo. AI tools keep the labeled filing line.
                SettingsAboutView(market: market, appInformation: appInformation, legalReader: legalReader, copyText: copyText)
                    .environment(\.aigcFilingOmitsGeneratedPrefix, true)
            } label: {
                // MP shezhi.wxml:35: the row reads 关于 only (no description line).
                Label { Text("settingsNative.about.title") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconLcInfo) }
            }
            .accessibilityIdentifier("settingsNative.openAbout")
        }
        .listRowBackground(CYDS.Tone.card)
        .environment(\.settingsTileTint, SettingsTint.blue)
        Section {
            NavigationLink {
                SettingsSoundPreferencesView(store: soundStore)
            } label: { Label("settingsNative.sound.title", systemImage: "speaker.wave.2.fill") }
            .accessibilityIdentifier("settingsNative.openSound")
        }
        .listRowBackground(CYDS.Tone.card)
        .environment(\.settingsTileTint, SettingsTint.pink)
    }
}

@MainActor private final class SettingsSoundViewModel: ObservableObject {
    @Published private(set) var state = SettingsSoundState()
    private let coordinator: SettingsSoundCoordinator
    init(store: any SettingsSoundStoring) {
        coordinator = SettingsSoundCoordinator(store: store)
        coordinator.onChange = { [weak self] in self?.state = $0 }
    }
    func load() async { await coordinator.load() }
    func set(_ key: SettingsSoundKey, to value: Bool) async { await coordinator.set(key, to: value) }
}
@MainActor struct SettingsSoundPreferencesView: View {
    @StateObject private var model: SettingsSoundViewModel
    init(store: any SettingsSoundStoring) { _model = StateObject(wrappedValue: SettingsSoundViewModel(store: store)) }
    var body: some View {
        Form {
            if let preferences = model.state.preferences {
                Section {
                    soundToggle(.sound, preferences: preferences)
                    soundToggle(.haptics, preferences: preferences)
                }
                .listRowBackground(CYDS.Tone.card)
                Section("settingsNative.sound.ambient") {
                    ForEach([SettingsSoundKey.airplane, .ocean, .raindrop, .forest]) { key in
                        soundToggle(key, preferences: preferences)
                    }
                }
                .listRowBackground(CYDS.Tone.card)
            } else if model.state.isBusy {
                Section {
                    CYSkeleton(variant: .row, label: "settingsNative.loading")
                        .accessibilityIdentifier("settingsNative.sound.loading")
                }
                .listRowBackground(CYDS.Tone.card)
            }
            if let key = model.state.messageKey {
                if model.state.preferences == nil {
                    // mp-states r3 (MP cy-error · 重试): nothing loaded, so the failure is the page state.
                    ContentUnavailableView {
                        Label {
                            Text(LocalizedStringKey(key)).accessibilityIdentifier("settingsNative.sound.error")
                        } icon: { Image(systemName: "exclamationmark.triangle") }
                    } actions: { CYStateActions {
                        Button("settingsNative.retry") { Task { await model.load() } }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .disabled(model.state.isBusy)
                            .accessibilityIdentifier("settingsNative.sound.retry")
                    } }
                    .listRowBackground(Color.clear)
                } else {
                    Section {
                        Text(LocalizedStringKey(key)).foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("settingsNative.sound.error")
                    }
                    .listRowBackground(CYDS.Tone.card)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .cyPageTitle("settingsNative.sound.title")
        .cyTransparentEdgeNav()
        .themeDomain(.player)
        .task { await model.load() }
    }
    private func soundToggle(_ key: SettingsSoundKey, preferences: SettingsSoundPreferences) -> some View {
        HStack {
            Text(LocalizedStringKey(key.titleKey)).fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true) // The native switch supplies this spoken label.
            Spacer(minLength: 16)
            // Keep the native switch's accessibility/hit frame on the control itself.
            // A Form Toggle can otherwise expose the entire label row as a Switch.
            Toggle(LocalizedStringKey(key.titleKey), isOn: Binding(
                get: { model.state.preferences?[key] ?? preferences[key] },
                set: { value in Task { await model.set(key, to: value) } }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .tint(nil)
            .fixedSize()
            .disabled(model.state.isBusy)
            .accessibilityLabel(Text(LocalizedStringKey(key.titleKey)))
            .accessibilityIdentifier("settingsNative.sound.\(key.rawValue)")
        }
        .frame(minHeight: 44)
    }
}

@MainActor struct SettingsUnavailableFeatureView: View {
    let feature: SettingsUnavailableFeature
    let market: RegionalMarket?
    let legalReader: any SettingsLegalReading
    var body: some View {
        Form {
            Section {
                Label("settingsNative.blocked.unavailable", systemImage: "info.circle")
                    .foregroundStyle(CYDS.Tone.text)
                Text(LocalizedStringKey(feature.messageKey)).foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("settingsNative.blocked.message")
            }
            .listRowBackground(CYDS.Tone.card)
            Section {
                let type: SettingsLegalType = feature == .accountDeletion ? .cancellationNotice : .privacyPolicy
                NavigationLink {
                    SettingsLegalDocumentView(type: type, market: UserMarketMemory.legalDocumentMarket(deployment: market), reader: legalReader)
                } label: { Text(LocalizedStringKey(type.titleKey)).foregroundStyle(CYDS.Tone.text) }
                .accessibilityIdentifier("settingsNative.blocked.openDocument")
            }
            .listRowBackground(CYDS.Tone.card)
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .navigationTitle(Text(LocalizedStringKey(feature.titleKey)))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .themeDomain(.player)
    }
}

@MainActor struct SettingsAttributionsSection: View {
    let copyText: (String) throws -> Void
    var body: some View {
        Section("settingsNative.attribution.title") {
            ForEach(SettingsSourceAttribution.all) { attribution in
                VStack(alignment: .leading, spacing: 8) {
                    // Keep the row anchor on this leaf. A container identifier can
                    // overwrite the independent copy button and feedback identifiers.
                    Text(verbatim: attribution.title).font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("settingsNative.attribution.\(attribution.id)")
                    Text(verbatim: attribution.detail).font(.subheadline)
                    if attribution.offersCopy {
                        Text(verbatim: attribution.sourceURL).font(.subheadline).foregroundStyle(.secondary)
                            .textSelection(.enabled)
                        NativeCopyTextButton(text: attribution.sourceURL,
                            title: LocalizedStringKey(attribution.copyTitleKey),
                            identifier: "settingsNative.attribution.copy.\(attribution.id)", copyText: copyText)
                    } else if let plainLine = attribution.plainLine {
                        Text(verbatim: plainLine).font(.subheadline)
                    }
                }
            }
            let longCang = SettingsPlainCreditLine.longCang
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: longCang.title).font(.subheadline.weight(.semibold))
                    .accessibilityIdentifier("settingsNative.attribution.longcang")
                Text(verbatim: longCang.detail).font(.subheadline)
            }
        }
        .listRowBackground(CYDS.Tone.card)
    }
}

/// iOS Settings style row icon: a 30pt continuous rounded-square tile, filled with the group tint
/// (`settingsTileTint`, a system colour) and a white glyph, exactly as the Settings app draws its rows.
/// mp-mine r3: the tile scales with the `.body` glyph so the glyph never spills out of it at AX sizes.
struct SettingsTileLabelStyle: LabelStyle {
    @Environment(\.settingsTileTint) private var tint
    @ScaledMetric(relativeTo: .body) private var tileSide: CGFloat = 30
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .center, spacing: 12) {
            configuration.icon
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: tileSide, height: tileSide)
                .background(tint, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                .accessibilityHidden(true)
            configuration.title
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
