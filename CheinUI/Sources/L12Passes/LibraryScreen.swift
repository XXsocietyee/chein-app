import CheinDesign
import SwiftUI

struct MarketLibraryScreen: View {
    @Environment(\.cheinLang) private var lang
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
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L12LargeTitle(text: L12Copy.themeLibrary.text(lang))
                        .padding(.horizontal, CheinSpace.side)
                    L12Tabs(
                        titles: [L12Copy.all.text(lang), L12Copy.orienteering.text(lang), L12Copy.freeExplore.text(lang)],
                        selection: $tab
                    )
                    bodyContent
                }
                .padding(.bottom, CheinSpace.sectionTop)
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
                ForEach(themes) { theme in
                    Button {
                        session.open("topic-detail", params: ["id": theme.topicID])
                    } label: {
                        card(theme)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func card(_ theme: L12Theme) -> some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            HStack(spacing: L12Metric.tight) {
                Text(L12Copy.mark.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Circle())
                if theme.free {
                    L12Badge(title: L12Copy.freePlay.text(lang), tone: .success)
                }
                Spacer(minLength: CheinSpace.side)
                Image(systemName: "mappin")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                Text(theme.city.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            Spacer(minLength: L12Metric.none)
            Image(systemName: theme.symbol)
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(theme.title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(theme.detail.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                HStack(spacing: L12Metric.tight) {
                    ForEach(theme.tags, id: \.zh) { tag in
                        L12Badge(title: tag.text(lang))
                    }
                }
                Spacer(minLength: CheinSpace.side)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: L12Metric.hero, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityLabel(theme.title.text(lang))
    }
}
