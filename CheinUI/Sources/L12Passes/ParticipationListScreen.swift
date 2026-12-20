import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

struct ParticipationListScreen: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var tab = 0
    @State private var sheet: L12Sheet?
    /// Live participations; nil keeps the sample records (previews, CheinHost, tests).
    @State private var feed: [L12Record]?

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        // Live: loading until the first read lands, so no sample row renders first.
        _live = State(initialValue: L12Live.data != nil && state == "normal" ? "loading" : state)
    }

    private var logInTitle: CheinCopy { CheinCopy(zh: "登录后查看", en: "Sign in to view") }
    private var logInDetail: CheinCopy {
        CheinCopy(zh: "登录后查看你参与过的活动", en: "Sign in to view events you’ve joined")
    }
    private var logIn: CheinCopy { CheinCopy(zh: "登录", en: "Sign in") }

    private var records: [L12Record] {
        guard live != "empty" else { return [] }
        let all = feed ?? L12Data.records
        if tab == 0 { return all }
        return all.filter { $0.tab == tab }
    }

    private func loadLive(quiet: Bool) async {
        guard let data = L12Live.data else { return }
        guard data.isSignedIn else {
            feed = nil
            live = "signed-out"
            return
        }
        if !quiet || feed == nil { live = "loading" }
        let result = await data.participations()
        switch result {
        case .loaded(let values):
            feed = values.map(L12Live.record)
            live = values.isEmpty ? "empty" : "normal"
        case .empty:
            feed = []
            live = "empty"
        case .failed:
            // mycanyu keeps an existing snapshot silently when a refresh fails.
            if feed == nil { live = "error" }
        case .loading:
            break
        }
    }

    var body: some View {
        L12ParticipationNav(showsBack: showsBack) {
            ScrollView {
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    L12LargeTitle(text: L12Copy.myParticipation.text(lang))
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, L12Metric.tight)
                        .padding(.bottom, CheinSpace.titleToContent)
                    if live == "signed-out" {
                        L12Status(
                            symbol: "person",
                            title: logInTitle.text(lang),
                            detail: logInDetail.text(lang),
                            actionTitle: logIn.text(lang)
                        ) { session.signIn() }
                    } else {
                        L12FillTabs(
                            titles: [
                                L12Copy.all.text(lang),
                                L12Copy.notStarted.text(lang),
                                L12Copy.inProgress.text(lang),
                                L12Copy.completed.text(lang)
                            ],
                            selection: $tab
                        )
                        list
                            .id(tab)
                            .transition(.opacity)
                            .padding(.top, L12PassMetric.tilePad)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .task(id: live) {
            guard live == "privacy" else { return }
            try? await Task.sleep(nanoseconds: 380_000_000)
            guard !Task.isCancelled, live == "privacy" else { return }
            sheet = .privacy
        }
        .overlay {
            if sheet == .privacy {
                L12LibraryDragSheet(onDismiss: { sheet = nil }) { dismiss in
                    L12SheetTitle(
                        title: L12Copy.privacy.text(lang), dismiss: dismiss,
                        primary: (L12Copy.agreeContinue.text(lang), false, acceptPrivacy)
                    )
                    privacy
                }
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.glass, value: tab)
        .animation(reduceMotion ? nil : CheinMotion.push, value: live)
        .task { await loadLive(quiet: false) }
    }

    @ViewBuilder
    private var list: some View {
        if live == "loading" {
            L12RowSkeleton()
        } else if live == "error" {
            L12RetryStatus(
                symbol: "exclamationmark.triangle",
                title: L12Copy.historyFailed.text(lang),
                detail: L12Copy.networkLater.text(lang),
                retryTitle: L12Copy.retry.text(lang)
            ) {
                if L12Live.data != nil {
                    Task { @MainActor in await loadLive(quiet: true) }
                } else {
                    live = "normal"
                }
            }
        } else if live == "empty" || records.isEmpty {
            L12Status(
                symbol: "flag",
                title: tab == 0 ? L12Copy.emptyParticipation.text(lang) : L12Copy.emptyFilter.text(lang),
                actionTitle: L12Copy.seeEvents.text(lang),
                compactAction: true
            ) { session.open(CheinLink.to("activity-list")) }
        } else if live == "normal" || live == "privacy" {
            // `.xm-cy { margin: 0 16px 24px }`.
            VStack(spacing: L12CYMetric.gap) {
                ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                    card(record)
                        .modifier(L12Rise(index: index, reduceMotion: reduceMotion))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .animation(reduceMotion ? nil : CheinMotion.glass, value: tab)
        }
    }

    /// `.xm-cy`: min-height 168, 16 pt radius, #1C1C1E; a 216 pt cover fills the leading side and the 168 pt `.tx`
    /// panel (12 pt padding, 16 / 18 / 16 margin) sits on the trailing side over the cover's edge.
    /// Accessibility sizes stack the cover above the text so nothing is squeezed.
    private func card(_ record: L12Record) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return layout {
            if stacked {
                L12Cover(path: record.img)
                    .frame(maxWidth: .infinity)
                    .frame(height: L12CYMetric.minHeight)
                    .clipped()
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            } else {
                Spacer(minLength: 0)
            }
            cardText(record)
                .frame(width: stacked ? nil : L12CYMetric.panel, alignment: .leading)
                .frame(maxWidth: stacked ? .infinity : nil, alignment: .leading)
                .padding(.top, stacked ? 0 : CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
                .padding(.trailing, stacked ? 0 : L12CYMetric.trailing)
        }
        .frame(maxWidth: .infinity, minHeight: L12CYMetric.minHeight, alignment: .topTrailing)
        .background(alignment: .leading) {
            Button {
                session.open(CheinLink.to("participation-detail"), params: ["id": record.id])
            } label: {
                ZStack(alignment: .leading) {
                    CheinColor.surface
                    if !stacked {
                        L12Cover(path: record.img)
                            .frame(width: L12CYMetric.cover)
                            .frame(maxHeight: .infinity)
                            .clipped()
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(L12LibraryPressStyle())
            .accessibilityLabel(record.name.text(lang))
        }
        .clipShape(CheinRadius.continuous(CheinRadius.m))
    }

    private func cardText(_ record: L12Record) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                statusBadge(record)
                    .padding(.bottom, 4)
                // `b`: 700 18 / 1.25, two lines.
                Text(record.name.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if !record.date.text(lang).isEmpty {
                    meta(symbol: "calendar", text: record.date.text(lang))
                        .padding(.top, 6)
                }
                meta(symbol: "mappin", text: "\(record.type.text(lang)) · \(record.address.text(lang))")
                    .padding(.top, 6)
                if let verify = record.verify {
                    L12TintChip(title: verify.text(lang), tint: CheinColor.textPrimary, fill: CheinColor.textPrimary.opacity(0.16))
                        .padding(.top, 6)
                }
            }
            .allowsHitTesting(false)
            if record.voucher {
                // `.gh`: full width, 32 pt, 8 pt radius, #2C2C2E, 600 12 px, 10 pt down.
                Button {
                    session.open(CheinLink.to("ticket-detail"), params: ["id": feed == nil ? "k1" : record.id])
                } label: {
                    Text(L12Copy.viewReceipt.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: L12CYMetric.button)
                        .background(CheinColor.textPrimary.opacity(0.12), in: CheinRadius.continuous(CheinRadius.xs))
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                        .padding(.vertical, -6)
                }
                .buttonStyle(L12LibraryPressStyle())
                .padding(.top, 10)
            }
        }
        .padding(CheinRadius.s)
    }

    private func thumb(_ record: L12Record) -> some View {
        ZStack {
            CheinColor.secondaryFill
            L12Cover(path: record.img)
        }
        .frame(width: L12PassMetric.thumb, height: L12PassMetric.thumb)
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .accessibilityHidden(true)
    }

    /// `.st`: 20 pt, 0 8 padding, 6 pt radius, #2A2A2C, 700 12 px.
    private func statusBadge(_ record: L12Record) -> some View {
        Text(record.status.text(lang))
            .font(.chein(.caption, weight: .bold))
            .foregroundStyle(record.tone == .neutral ? CheinColor.textPrimary : toneInk(record.tone))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinRadius.xs)
            .frame(minHeight: L12CYMetric.badge)
            .background(CheinColor.textPrimary.opacity(0.12), in: CheinRadius.continuous(6))
    }

    private func toneInk(_ tone: L12Tone) -> Color {
        switch tone {
        case .success: CheinColor.success
        case .accent: CheinColor.accent
        case .neutral: CheinColor.textSecondary
        }
    }

    private func meta(symbol: String, text: String) -> some View {
        // .m: 12 pt ink3 line, 12 pt glyph, 4 pt gap
        HStack(alignment: .firstTextBaseline, spacing: L12Metric.hair) {
            Image(systemName: symbol)
                .font(.chein(.caption))
                .frame(minWidth: L12Metric.tight + L12Metric.hair)
            Text(text)
                .font(.chein(.caption))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(CheinColor.textPrimary.opacity(0.78))
    }

    private var agreeLine: some View {
        Text(L12Copy.continueAgree.text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func agreeLink(_ title: String, fills: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: fills ? .infinity : nil, minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(L12LibraryPressStyle())
    }

    private func acceptPrivacy() {
        live = "normal"
        sheet = nil
    }

    private var privacy: some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            VStack(alignment: .leading, spacing: L12Metric.tight) {
                Text(CheinCopy(zh: "• 仅在你使用对应功能时收集必要信息", en: "• Collects only the necessary information when you use the related feature").text(lang))
                Text(CheinCopy(zh: "• 可随时在「设置 · 隐私与定位」中撤回授权", en: "• You can withdraw permission anytime in Settings · Privacy & Location").text(lang))
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: L12Metric.tight) {
                    agreeLine
                    agreeLink(L12Copy.terms.text(lang)) {
                        sheet = nil
                        session.open(CheinLink.to("legal"))
                    }
                    agreeLink(L12Copy.privacyGuide.text(lang)) {
                        sheet = nil
                        session.open(CheinLink.to("privacy"))
                    }
                }
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    agreeLine
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    agreeLink(L12Copy.terms.text(lang), fills: true) {
                        sheet = nil
                        session.open(CheinLink.to("legal"))
                    }
                    agreeLink(L12Copy.privacyGuide.text(lang), fills: true) {
                        sheet = nil
                        session.open(CheinLink.to("privacy"))
                    }
                }
            }
            CheinButton(L12Copy.agreeContinue.text(lang), action: acceptPrivacy)
            CheinButton(L12Copy.notNow.text(lang), kind: .secondary) {
                sheet = nil
                session.back()
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinHit.minimum)
    }
}

/// `.xm-cy` geometry (participation.js).
enum L12CYMetric {
    static let minHeight: CGFloat = 168
    static let cover: CGFloat = 216
    static let panel: CGFloat = 168
    static let trailing: CGFloat = 18
    static let button: CGFloat = 32
    static let badge: CGFloat = 20
    static let gap: CGFloat = 24
}
