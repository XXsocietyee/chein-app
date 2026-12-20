import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

struct MarketLibraryScreen: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var tab = 0
    @State private var filterTaps = 0
    /// Live themes for the current tab; nil keeps the sample themes (previews, CheinHost, tests).
    @State private var feed: [L12Theme]?

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        // Live: loading until the first read lands, so no sample row renders first.
        _live = State(initialValue: L12Live.data != nil && state == "normal" ? "loading" : state)
    }

    private var themes: [L12Theme] {
        guard live != "empty" else { return [] }
        if let feed { return feed }
        if tab == 0 { return L12Data.themes }
        return L12Data.themes.filter { $0.kind == tab }
    }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            ScrollView {
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    L12PaperTitle(text: L12Copy.themeLibrary.text(lang))
                    L12Segment(
                        titles: [L12Copy.all.text(lang), L12Copy.orienteering.text(lang), L12Copy.freeExplore.text(lang)],
                        selection: $tab
                    )
                    bodyContent
                        .id(tab)
                        .transition(.opacity)
                        .padding(.top, 14)
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.push, value: live)
        .task(id: tab) { await loadLive() }
    }

    private func loadLive() async {
        guard let data = L12Live.data else { return }
        let kind = tab == 1 ? "city" : tab == 2 ? "free" : "all"
        live = "loading"
        let result = await data.library(kind: kind)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let values):
            feed = values.map(L12Live.theme)
            live = values.isEmpty ? "empty" : "normal"
        case .empty:
            feed = []
            live = "empty"
        case .failed:
            live = "error"
        case .loading:
            break
        }
    }

    @ViewBuilder
    private var bodyContent: some View {
        if live == "loading" {
            L12CardSkeleton()
        } else if live == "error" {
            L12RetryStatus(
                symbol: "exclamationmark.triangle",
                title: L12Copy.libraryFailed.text(lang),
                detail: L12Copy.networkRetry.text(lang),
                retryTitle: L12Copy.retry.text(lang)
            ) {
                if L12Live.data != nil {
                    Task { @MainActor in await loadLive() }
                } else {
                    live = "normal"
                }
            }
        } else if live == "empty" || themes.isEmpty {
            CheinPaperUnavailable(symbol: "flag", title: L12Copy.emptyKind.text(lang))
        } else {
            // `.r2ta-grid`: two equal columns of stamp cards (`R.stamp`, title, meta, availability dot).
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 16, alignment: .top), GridItem(.flexible(), spacing: 16, alignment: .top)],
                alignment: .leading,
                spacing: 24
            ) {
                ForEach(Array(themes.enumerated()), id: \.element.id) { index, theme in
                    Button {
                        session.open(CheinLink.to("topic-detail"), params: ["id": theme.topicID])
                    } label: {
                        card(theme)
                    }
                    .buttonStyle(L12LibraryPressStyle())
                    .modifier(L12Rise(index: index, reduceMotion: reduceMotion, distance: L12PassMetric.tilePad))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(viewTheme(theme))
                }
            }
            .padding(.horizontal, L12Paper.side)
        }
    }

    private func viewTheme(_ theme: L12Theme) -> String {
        CheinCopy(zh: "查看主题：\(theme.title.zh)", en: "View theme: \(theme.title.en)").text(lang)
    }

    private func card(_ theme: L12Theme) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            CheinPaperStamp(border: 6, hole: 2.8, pitch: 8) {
                Color.clear
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .overlay { L12Cover(path: theme.img) }
                    .clipped()
            }
            .padding(.bottom, 10)
            Text(theme.title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if !theme.detail.text(lang).isEmpty {
                Text(theme.detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineLimit(1)
            }
            CheinStatusDot(theme.free ? L12Copy.freePlay.text(lang) : L12Copy.needsPass.text(lang), tone: theme.free ? .ok : .off)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

enum L12PassMetric {
    static let cover = CheinSpace.rowHeight * 3 + CheinSpace.side
    static let mark = CheinSpace.titleToContent + L12Metric.hair / 2
    static let gift = CheinSpace.rowHeight * 2 + L12Metric.hair
    static let thumb = CheinSpace.rowHeight * 2 - L12Metric.hair
    static let qr = CheinSpace.rowHeight * 3 + CheinSpace.titleToContent
    static let gap = CheinSpace.side - L12Metric.hair
    static let inset = L12Metric.tight + L12Metric.hair / 2
    static let avatar = CheinSpace.fieldHeight - L12Metric.hair / 2
    static let tilePad = CheinSpace.side - L12Metric.hair / 2
    static let libraryCard = CheinSpace.rowHeight * 3 + tilePad
    static let chipGap = L12Metric.tight - L12Metric.hair / 2
}

struct L12CardSkeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 24) {
            ForEach(0..<4, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 8) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(CheinPaper.card)
                        .aspectRatio(4 / 3, contentMode: .fit)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(CheinPaper.card)
                        .frame(width: 110, height: 16)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(CheinPaper.card)
                        .frame(width: 80, height: 12)
                }
            }
        }
        .padding(.horizontal, L12Paper.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L12Copy.processing.text(lang))
    }
}

struct L12RowSkeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L12PassMetric.gap) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(alignment: .center, spacing: L12PassMetric.gap) {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(
                            width: CheinSpace.rowHeight + CheinSpace.fieldHeight - L12Metric.tight,
                            height: CheinSpace.rowHeight + L12Metric.tight
                        )
                    VStack(alignment: .leading, spacing: L12Metric.tight) {
                        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(maxWidth: .infinity)
                            .frame(height: CheinSpace.side)
                        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(height: CheinSpace.side - L12Metric.hair)
                            .padding(.trailing, CheinSpace.rowHeight)
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(L12Copy.processing.text(lang))
    }
}

struct L12RetryStatus: View {
    let symbol: String
    let title: String
    let detail: String
    let retryTitle: String
    let retry: () -> Void
    @State private var busy = false
    @State private var finished = 0

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.title1))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(detail)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if busy {
                L12BusyButton()
            } else {
                CheinButton(retryTitle, action: run)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .cheinHaptic(.success, trigger: finished)
    }

    private func run() {
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            finished += 1
            retry()
        }
    }
}

struct L12TintChip: View {
    let title: String
    var tint: Color
    var fill: Color? = nil
    var weight: Font.Weight = .semibold
    var height: CGFloat = CheinSpace.titleToContent - L12Metric.hair / 2

    var body: some View {
        Text(title)
            .font(.chein(.caption, weight: weight))
            .foregroundStyle(tint)
            .fixedSize(horizontal: true, vertical: true)
            .padding(.horizontal, L12Metric.tight + L12Metric.hair / 4)
            .frame(minHeight: height)
            .background((fill ?? tint.opacity(0.16)), in: Capsule())
    }
}

struct L12LibraryPressStyle: ButtonStyle {
    var scale: CGFloat = 0.98

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L12TabDimStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.62 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L12SpokenLabel: ViewModifier {
    let text: String?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let text {
            content.accessibilityLabel(text)
        } else {
            content
        }
    }
}

struct L12Rise: ViewModifier {
    let index: Int
    let reduceMotion: Bool
    var distance: CGFloat = L12Metric.tight
    var step: Double = 0.06
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || shown ? 1 : 0)
            .offset(y: reduceMotion || shown ? 0 : distance)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.push.delay(Double(index) * step)) {
                    shown = true
                }
            }
    }
}

/// The participation pages: system navigation (back, edge swipe) like every other page of the lane.
struct L12ParticipationNav<Content: View>: View {
    let showsBack: Bool
    @ViewBuilder var content: () -> Content

    var body: some View {
        L12Nav(title: "", showsBack: showsBack, clear: true) {
            content()
        }
    }
}

/// A sheet's title bar, as system chrome: inline title, Close in `.cancellationAction` (leading), the optional
/// confirm in `.confirmationAction` (trailing). It draws nothing itself; `L12LibraryDragSheet` hosts the bar.
struct L12SheetTitle: View {
    let title: String
    let dismiss: () -> Void
    var primary: (label: String, busy: Bool, action: () -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Color.clear
            .frame(height: 0)
            .accessibilityHidden(true)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: dismiss) {
                        Image(systemName: "xmark")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                    }
                    .accessibilityLabel(L12Copy.closeSheet.text(lang))
                }
                if let primary {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(primary.label, action: primary.action)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .disabled(primary.busy)
                    }
                }
            }
    }
}

struct L12FrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next.width > 0 { value = next }
    }
}

struct L12LibraryDragSheet<Content: View>: View {
    let onDismiss: () -> Void
    @ViewBuilder var content: (@escaping () -> Void) -> Content

    var body: some View {
        CheinSheetHost(kind: .medium, onClose: onDismiss) {
            L12SheetCloser { dismiss in
                NavigationStack {
                    ScrollView {
                        VStack(spacing: 0) { content(dismiss) }
                            .frame(maxWidth: .infinity)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .toolbarBackground(.hidden, for: .navigationBar)
                }
                .tint(CheinPaper.ink)
            }
        }
    }
}

/// Hands sheet content a close action that dismisses the native sheet it sits in.
struct L12SheetCloser<Content: View>: View {
    @ViewBuilder var content: (@escaping () -> Void) -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        content { dismiss() }
    }
}
