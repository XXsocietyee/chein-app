import CheinDesign
import SwiftUI

struct MarketLibraryScreen: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var tab = 0

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        _live = State(initialValue: state)
    }

    private var themes: [L12Theme] {
        guard live != "empty" else { return [] }
        if tab == 0 { return L12Data.themes }
        return L12Data.themes.filter { $0.kind == tab }
    }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            ZStack {
                L12Wash()
                ScrollView {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        L12LargeTitle(text: L12Copy.themeLibrary.text(lang))
                            .padding(.horizontal, CheinSpace.side)
                        L12FillTabs(
                            titles: [L12Copy.all.text(lang), L12Copy.orienteering.text(lang), L12Copy.freeExplore.text(lang)],
                            selection: $tab
                        )
                        bodyContent
                    }
                    .padding(.bottom, CheinSpace.sectionTop)
                }
            }
        }
    }

    @ViewBuilder
    private var bodyContent: some View {
        if live == "loading" {
            L12Skeleton(rows: 3, tall: true)
        } else if live == "error" {
            L12Status(
                symbol: "exclamationmark.triangle",
                title: L12Copy.libraryFailed.text(lang),
                detail: L12Copy.networkRetry.text(lang),
                actionTitle: L12Copy.retry.text(lang)
            ) { live = "normal" }
        } else if themes.isEmpty {
            L12Status(symbol: "flag", title: L12Copy.emptyKind.text(lang))
        } else {
            VStack(spacing: CheinSpace.cardGap) {
                ForEach(Array(themes.enumerated()), id: \.element.id) { index, theme in
                    Button {
                        session.open("topic-detail", params: ["id": theme.topicID])
                    } label: {
                        card(theme)
                    }
                    .buttonStyle(L12PressStyle())
                    .modifier(L12Rise(index: index, reduceMotion: reduceMotion))
                    .accessibilityLabel(viewTheme(theme))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .animation(reduceMotion ? nil : CheinMotion.glass, value: tab)
        }
    }

    private func viewTheme(_ theme: L12Theme) -> String {
        CheinCopy(zh: "查看主题：\(theme.title.zh)", en: "View theme: \(theme.title.en)").text(lang)
    }

    private func card(_ theme: L12Theme) -> some View {
        ZStack {
            CheinColor.surface
            Image(systemName: theme.symbol)
                .font(.system(size: CheinSpace.rowHeight * 2))
                .foregroundStyle((theme.kind == 1 ? CheinColor.warning : CheinColor.accent).opacity(0.9))
                .accessibilityHidden(true)
            LinearGradient(
                colors: [CheinColor.ground.opacity(0.1), CheinColor.ground.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: L12Metric.none) {
                HStack(alignment: .center, spacing: L12Metric.tight) {
                    Text(L12Copy.mark.text(lang))
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: L12PassMetric.mark, height: L12PassMetric.mark)
                        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                    if theme.free {
                        L12TintChip(title: L12Copy.freePlay.text(lang), tint: CheinColor.success)
                    }
                    Spacer(minLength: CheinSpace.side)
                    Image(systemName: "mappin")
                        .font(.chein(.caption))
                    Text(theme.city.text(lang))
                        .font(.chein(.caption))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.textSecondary)
                Spacer(minLength: L12Metric.none)
                Text(theme.title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(theme.detail.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, L12Metric.hair)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: L12Metric.tight) {
                        tagRow(theme)
                        Spacer(minLength: CheinSpace.side)
                        chevron
                    }
                    VStack(alignment: .leading, spacing: L12Metric.tight) {
                        tagRow(theme)
                        HStack {
                            Spacer(minLength: L12Metric.none)
                            chevron
                        }
                    }
                }
                .padding(.top, L12Metric.tight)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, minHeight: L12PassMetric.cover, alignment: .leading)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
    }

    private func tagRow(_ theme: L12Theme) -> some View {
        HStack(spacing: L12Metric.tight) {
            ForEach(theme.tags, id: \.zh) { tag in
                L12TintChip(title: tag.text(lang), tint: CheinColor.textPrimary, fill: CheinColor.secondaryFill)
            }
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .accessibilityHidden(true)
    }
}

enum L12PassMetric {
    static let cover = CheinSpace.cta * 4 - L12Metric.tight
    static let mark = CheinSpace.titleToContent + L12Metric.hair / 2
    static let gift = CheinSpace.rowHeight * 2 + L12Metric.hair
    static let thumb = CheinSpace.rowHeight * 2 - L12Metric.hair
    static let qr = CheinSpace.rowHeight * 3 + CheinSpace.titleToContent
    static let gap = CheinSpace.side - L12Metric.hair
    static let inset = L12Metric.tight + L12Metric.hair / 2
    static let avatar = CheinSpace.fieldHeight - L12Metric.hair / 2
    static let tilePad = CheinSpace.side - L12Metric.hair / 2
}

struct L12Wash: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                CheinColor.ground
                RadialGradient(
                    colors: [CheinColor.accent.opacity(0.16), .clear],
                    center: .topLeading,
                    startRadius: L12Metric.none,
                    endRadius: geo.size.width
                )
                RadialGradient(
                    colors: [CheinColor.warning.opacity(0.14), .clear],
                    center: .topTrailing,
                    startRadius: L12Metric.none,
                    endRadius: geo.size.width
                )
                RadialGradient(
                    colors: [CheinColor.accent.opacity(0.12), .clear],
                    center: .bottom,
                    startRadius: L12Metric.none,
                    endRadius: geo.size.width
                )
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

struct L12FillTabs: View {
    let titles: [String]
    @Binding var selection: Int
    @State private var taps = 0

    var body: some View {
        VStack(spacing: L12Metric.none) {
            HStack(alignment: .center, spacing: L12Metric.none) {
                ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                    Button {
                        selection = index
                        taps += 1
                    } label: {
                        Text(title)
                            .font(.chein(.subhead, weight: selection == index ? .bold : .semibold))
                            .foregroundStyle(selection == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .padding(.horizontal, L12Metric.hair)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection == index ? .isSelected : [])
                }
            }
            Rectangle()
                .fill(CheinColor.secondaryFill)
                .frame(height: L12Metric.hair / 4)
        }
        .overlay(alignment: .bottomLeading) {
            GeometryReader { geo in
                let count = CGFloat(max(titles.count, 1))
                let slot = geo.size.width / count
                let mark = min(CheinSpace.side * 2 + L12Metric.hair, slot)
                Capsule()
                    .fill(CheinColor.textPrimary)
                    .frame(width: mark, height: L12Metric.hair * 0.75)
                    .offset(x: slot * CGFloat(selection) + (slot - mark) / 2)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .animation(CheinMotion.push, value: selection)
            }
            .allowsHitTesting(false)
        }
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L12TintChip: View {
    let title: String
    var tint: Color
    var fill: Color? = nil

    var body: some View {
        Text(title)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(tint)
            .fixedSize(horizontal: true, vertical: true)
            .padding(.horizontal, L12Metric.tight + L12Metric.hair / 4)
            .frame(minHeight: CheinSpace.titleToContent - L12Metric.hair / 2)
            .background((fill ?? tint.opacity(0.16)), in: Capsule())
    }
}

struct L12PressStyle: ButtonStyle {
    var scale: CGFloat = 0.98

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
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
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || shown ? 1 : 0)
            .offset(y: reduceMotion || shown ? 0 : L12Metric.tight)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.push.delay(Double(index) * 0.06)) {
                    shown = true
                }
            }
    }
}

struct L12SheetTitle: View {
    let title: String
    var symbol: String? = nil
    let close: () -> Void

    var body: some View {
        HStack(spacing: L12Metric.tight) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .padding(.horizontal, CheinHit.minimum)
        .overlay(alignment: .leading) {
            CheinGlassClose(action: close)
        }
    }
}
