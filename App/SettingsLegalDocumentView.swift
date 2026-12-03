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
    private let reader: any SettingsLegalReading
    @StateObject private var model: SettingsLegalViewModel
    @Environment(\.locale) private var locale
    init(type: SettingsLegalType, market: RegionalMarket?, reader: any SettingsLegalReading) {
        self.type = type; self.market = market; self.reader = reader
        _model = StateObject(wrappedValue: SettingsLegalViewModel(reader: reader))
    }
    private var loadID: String { type.rawValue + ":" + (market?.rawValue ?? "missing") }
    private var relatedLegalTypes: [SettingsLegalType] {
        SettingsLegalType.allCases.filter { $0 != type }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                // pages/agreement: phases, version, and date come from `SettingsLegalAgreementPage` (blank is an em dash).
                let page = SettingsLegalAgreementPage.facts(for: model.state)
                switch model.state {
                case .idle, .loading:
                    CYSkeleton(variant: .detail, label: "mpd.common.loading")
                        .accessibilityIdentifier("settingsNative.legal.loading")
                case .failed:
                    ContentUnavailableView {
                        Label { Text("settingsNative.legal.loadFailed").accessibilityIdentifier("settingsNative.legal.error") } icon: { Image(systemName: "exclamationmark.triangle") }
                    } actions: { CYStateActions {
                        Button { Task { await model.load(type: type, market: market) } } label: { Text("settingsNative.retry") }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier(SettingsLegalAgreementPage.retryAccessibilityIdentifier)
                    } }
                case .loaded(.missing(let reason)):
                    ContentUnavailableView {
                        Label { Text("settingsNative.legal.missingTitle").accessibilityIdentifier("settingsNative.legal.missing") } icon: { Image(systemName: "doc.questionmark") }
                    } description: {
                        Text(LocalizedStringKey(reason.messageKey))
                    }
                case .loaded(.sourceDocument):
                    if case .ready(let document) = page.phase {
                        readyBody(document, page: page)
                    } else {
                        // An all-blank shell is unknown, not a document with blank fields.
                        ContentUnavailableView {
                            Label { Text("settingsNative.legal.unknownTitle").accessibilityIdentifier("settingsNative.legal.unknown") } icon: { Image(systemName: "questionmark.circle") }
                        } description: {
                            Text(verbatim: SettingsLegalAgreementPage.unknownDisplay)
                        } actions: { CYStateActions {
                            Button { Task { await model.load(type: type, market: market) } } label: { Text("settingsNative.retry") }
                                .buttonStyle(.cy(.secondary))
                                .accessibilityIdentifier(SettingsLegalAgreementPage.retryAccessibilityIdentifier)
                        } }
                    }
                }
                if !relatedLegalTypes.isEmpty {
                    relatedLegalLinksCard
                }
            }
            .frame(maxWidth: 720, alignment: .leading)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x5)
            .frame(maxWidth: .infinity)
        }
        .background(CYDS.Tone.bg)
        .navigationTitle(Text(LocalizedStringKey(type.titleKey)))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav(progressiveBlur: true)
        .task(id: loadID) { await model.load(type: type, market: market) }
        .onDisappear { model.invalidate() }
    }

    @ViewBuilder private func readyBody(_ document: SettingsLegalDocument, page: SettingsLegalAgreementPage.Facts) -> some View {
        // Revolut OLED dark unfilled header: icon + bold heading + gray clauses directly on pure black.
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Image(systemName: legalSymbol(for: type))
                .cyText(.display)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityHidden(true)
            Text(LocalizedStringKey(type.titleKey))
                .cyText(.pageTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            // The mini-program page opens straight on the title; the Chinese-only note is for other UI languages.
            if locale.language.languageCode != .chinese {
                Label("settingsNative.legal.sourceNotice", systemImage: "info.circle").font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("settingsNative.legal.sourceNotice")
            }
            // B-AG-01: the inline bar carries the document title; version and date live in one footer (MP agreement wxml:23).
            if !document.intro.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(verbatim: document.intro)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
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

    private var relatedLegalLinksCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("settingsNative.legal.title")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.x1)
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                ForEach(Array(relatedLegalTypes.enumerated()), id: \.element.id) { index, relatedType in
                    if index > 0 {
                        Divider().overlay(CYDS.Tone.hairline)
                    }
                    NavigationLink {
                        SettingsLegalDocumentView(type: relatedType, market: market, reader: reader)
                    } label: {
                        HStack(spacing: CYDS.Space.x3) {
                            Image(systemName: legalSymbol(for: relatedType))
                                .cyText(.bodyMedium)
                                .foregroundStyle(CYDS.Tone.text)
                                .frame(width: 22)
                                .accessibilityHidden(true)
                            Text(LocalizedStringKey(relatedType.titleKey))
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .cyText(.meta, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settingsNative.legal.related.\(relatedType.rawValue)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        }
    }

    private func legalSymbol(for legalType: SettingsLegalType) -> String {
        switch legalType {
        case .userAgreement: return "doc.text"
        case .privacyPolicy: return "hand.raised"
        case .cancellationNotice: return "person.crop.circle.badge.minus"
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
