import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// c1-P1-2: "all routes in this city" — the mini program `pages/topic/routes` catalog.
/// Read-only over `TopicReading.topicList` with `city_keyword`; rows open the ordinary topic detail.
/// Entries: home 编辑精选 header 全部路线, empty ticket wallet 去找路线.
@MainActor struct CityRoutesView: View {
    let city: String?
    let reader: any TopicReading
    let destination: (Int) -> AnyView
    @State private var cards: [CityRouteCatalog.Card] = []
    @State private var phase: Phase = .loading
    @State private var page = 1
    @State private var hasMore = false
    @State private var loadingMore = false

    private enum Phase: Equatable { case loading, failed, ready }
    private var cityKey: String { CityRouteCatalog.cityKey(city) }

    var body: some View {
        List {
            switch phase {
            case .loading:
                ProgressView().frame(maxWidth: .infinity).accessibilityIdentifier("cityRoutes.loading")
            case .failed:
                ContentUnavailableView {
                    Label("cityRoutes.failed", systemImage: "wifi.exclamationmark")
                } actions: {
                    Button("action.retry") { Task { await load(reset: true) } }
                        .accessibilityIdentifier("cityRoutes.retry")
                }
            case .ready where cards.isEmpty:
                ContentUnavailableView("cityRoutes.empty \(cityKey)", systemImage: "map")
                    .accessibilityIdentifier("cityRoutes.empty")
            case .ready:
                ForEach(cards) { card in
                    NavigationLink { destination(card.id) } label: { CityRouteRow(card: card) }
                        .accessibilityIdentifier("cityRoutes.row.\(card.id)")
                        .onAppear { if card.id == cards.last?.id { Task { await loadMore() } } }
                }
                if loadingMore { ProgressView().frame(maxWidth: .infinity) }
            }
        }
        .listStyle(.plain)
        .cyDomainScreen(.player)
        .navigationTitle(Text("cityRoutes.title \(cityKey)"))
        .task(id: cityKey) { await load(reset: true) }
        .refreshable { await load(reset: true) }
    }

    private func load(reset: Bool) async {
        if reset { phase = .loading; page = 1 }
        do {
            let result = try await reader.topicList(query: CityRouteCatalog.query(city: city), pageNumber: page)
            cards = CityRouteCatalog.cards(result.rows)
            hasMore = result.hasMore
            phase = .ready
        } catch {
            phase = .failed
        }
    }

    private func loadMore() async {
        guard hasMore, !loadingMore, phase == .ready else { return }
        loadingMore = true
        defer { loadingMore = false }
        let next = page + 1
        guard let result = try? await reader.topicList(query: CityRouteCatalog.query(city: city), pageNumber: next) else { return }
        page = next
        let known = Set(cards.map(\.id))
        cards += CityRouteCatalog.cards(result.rows).filter { !known.contains($0.id) }
        hasMore = result.hasMore
    }
}

private struct CityRouteRow: View {
    let card: CityRouteCatalog.Card
    @Environment(\.locale) private var locale

    private var facts: [String] {
        var out: [String] = []
        if let minutes = card.minutes {
            out.append(minutes < 60
                ? appLocalized("cityRoutes.minutes \(minutes)", locale: locale)
                : appLocalized("cityRoutes.hours \(minutes / 60) \(minutes % 60)", locale: locale))
        }
        if let km = card.kilometres { out.append(appLocalized("cityRoutes.km \(km.formatted(.number.precision(.fractionLength(0...1))))", locale: locale)) }
        if let stops = card.stops { out.append(appLocalized("cityRoutes.stops \(stops)", locale: locale)) }
        if let level = card.difficulty { out.append(appLocalized(String.LocalizationValue("topicXcx.difficulty." + level), locale: locale)) }
        return out
    }

    var body: some View {
        HStack(alignment: .top, spacing: CYSpacing.md) {
            Group {
                if let url = QuestifyCardArtwork.safeURL(card.imageURL) {
                    PlayerFeedRemoteImage(url: url, maxPixel: 400, placeholder: { Color.secondary.opacity(0.12) }, failure: { Color.secondary.opacity(0.12) })
                } else {
                    Color.secondary.opacity(0.12)
                }
            }
            .frame(width: 88, height: 88)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                Text(card.name).font(.headline).fixedSize(horizontal: false, vertical: true)
                if !facts.isEmpty {
                    Text(facts.joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: CYSpacing.sm) {
                    if let price = card.price {
                        Text("cityRoutes.priceFrom \(price.formatted(.number.precision(.fractionLength(0...2))))").font(.subheadline.weight(.semibold))
                    }
                    if let rating = card.rating {
                        Label { Text(rating.formatted(.number.precision(.fractionLength(1)))) } icon: { Image(systemName: "star.fill") }
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, CYSpacing.xxs)
        .accessibilityElement(children: .combine)
    }
}
