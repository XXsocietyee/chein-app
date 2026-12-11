import SwiftUI

@MainActor private final class SettingsLegalViewModel: ObservableObject {
    @Published private(set) var state: SettingsLegalState = .idle
    private let coordinator: SettingsLegalCoordinator
    init(reader: any SettingsLegalReading) {
        coordinator = SettingsLegalCoordinator(reader: reader)
        coordinator.onChange = { [weak self] in self?.state = $0 }
    }
    func load(type: SettingsLegalType, market: RegionalMarket?) async { await coordinator.load(type: type, market: market) }
    func invalidate() { coordinator.invalidate() }
}

/// Read-only source document. Opening, scrolling, or dismissing never accepts an agreement.
@MainActor struct SettingsLegalDocumentView: View {
    let type: SettingsLegalType
    let market: RegionalMarket?
    @StateObject private var model: SettingsLegalViewModel
    @Environment(\.locale) private var locale
    init(type: SettingsLegalType, market: RegionalMarket?, reader: any SettingsLegalReading) {
        self.type = type; self.market = market
        _model = StateObject(wrappedValue: SettingsLegalViewModel(reader: reader))
    }
    private var loadID: String { type.rawValue + ":" + (market?.rawValue ?? "missing") }
    var body: some View {
        // pp1 (pages/agreement/index.wxml): cy-page-title = the document title (the Liquid large title that collapses
        // into the bar), then one flat borderless card: intro, sections, and the 版本 · 生效日期 footer.
        CYLargeTitleScroll(title: Text(LocalizedStringKey(type.titleKey))) {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                // pages/agreement: phases, version, and date come from `SettingsLegalAgreementPage` (blank is an em dash).
                let page = SettingsLegalAgreementPage.facts(for: model.state)
                switch model.state {
                case .idle, .loading:
                    CYSkeleton(variant: .detail, label: "mpd.common.loading")
                        .accessibilityIdentifier("settingsNative.legal.loading")
                case .failed:
                    CYLiquidEmptyState(systemImage: "exclamationmark.triangle", title: "settingsNative.legal.loadFailed",
                                       actionTitle: "settingsNative.retry", showsOr: false,
                                       titleIdentifier: "settingsNative.legal.error",
                                       actionIdentifier: SettingsLegalAgreementPage.retryAccessibilityIdentifier) {
                        Task { await model.load(type: type, market: market) }
                    }
                case .loaded(.missing(let reason)):
                    CYLiquidEmptyState(systemImage: "doc.questionmark", title: "settingsNative.legal.missingTitle",
                                       message: LocalizedStringKey(reason.messageKey),
                                       titleIdentifier: "settingsNative.legal.missing")
                case .loaded(.sourceDocument):
                    if case .ready(let document) = page.phase {
                        readyBody(document, page: page)
                    } else {
                        // An all-blank shell is unknown, not a document with blank fields.
                        CYLiquidEmptyState(systemImage: "questionmark.circle", title: "settingsNative.legal.unknownTitle",
                                           actionTitle: "settingsNative.retry", showsOr: false,
                                           titleIdentifier: "settingsNative.legal.unknown",
                                           actionIdentifier: SettingsLegalAgreementPage.retryAccessibilityIdentifier) {
                            Task { await model.load(type: type, market: market) }
                        }
                    }
                }
            }
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
            // vf 12-11 `.agr-page`: padding-bottom --cy-space-7 (40 pt) = the scroll's 24 pt group gap + 16.
            .padding(.bottom, CYDS.Space.x4)
        }
        .cyLiquidCanvas()
        .navigationTitle(Text(LocalizedStringKey(type.titleKey)))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: loadID) { await model.load(type: type, market: market) }
        .onDisappear { model.invalidate() }
    }

    @ViewBuilder private func readyBody(_ document: SettingsLegalDocument, page: SettingsLegalAgreementPage.Facts) -> some View {
        // pages/agreement/index.wxml: cy-page-title is the only title. The card starts at the intro
        // (the in-card title was removed). The Chinese-only note is for other UI languages.
        if locale.language.languageCode != .chinese {
            Label("settingsNative.legal.sourceNotice", systemImage: "info.circle").font(.footnote).foregroundStyle(.secondary)
                .accessibilityIdentifier("settingsNative.legal.sourceNotice")
        }
        // B-AG-01: the inline bar carries the document title; version and date live in one footer.
        if !document.intro.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text(verbatim: document.intro)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        ForEach(Array(document.sections.enumerated()), id: \.offset) { index, section in
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                // B-AG-03: MP heading is the card-title step, not the section title.
                Text(verbatim: section.heading)
                    .cyText(.cardTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(SettingsLegalLine.lines(in: section.body).enumerated()), id: \.offset) { _, line in
                    VStack(alignment: .leading, spacing: 2) {
                        if let marker = line.marker { Text(verbatim: marker).fixedSize(horizontal: false, vertical: true) }
                        Text(verbatim: line.text).frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                    .textSelection(.enabled)
                    .accessibilityElement(children: .combine)
                }
            }
            .accessibilityIdentifier(SettingsLegalAgreementPage.sectionAccessibilityIdentifier(index: index))
        }
        // Source footer (B-AG-01): 「版本 x · 生效日期：y」 on one line, wrapping to two at large text sizes.
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x1) {
                    legalVersion(page)
                    Text(verbatim: "·").accessibilityHidden(true)
                    legalEffectiveDate(page)
                }
                VStack(alignment: .leading, spacing: 2) {
                    legalVersion(page)
                    legalEffectiveDate(page)
                }
            }
            .font(.footnote).foregroundStyle(.secondary).padding(.top, 16) // legal metadata keeps secondary (not tertiary) contrast
            Text("settingsNative.legal.noAcceptance")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityIdentifier("settingsNative.legal.noAcceptance")
        }
    }

    private func legalVersion(_ page: SettingsLegalAgreementPage.Facts) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text("settingsNative.legal.version")
            Text(verbatim: page.versionText).accessibilityIdentifier(SettingsLegalAgreementPage.versionAccessibilityIdentifier)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func legalEffectiveDate(_ page: SettingsLegalAgreementPage.Facts) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text("settingsNative.legal.effectiveDate")
            Text(verbatim: page.effectiveDateText)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settingsNative.legal.effectiveDate")
    }
}
