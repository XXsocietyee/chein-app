import SwiftUI

/// The existing activity route owns its destination independently of refreshed list rows.
/// This identity does not select a gameplay mode.
private struct ActivityListDestination: Hashable { let id: Int }

private enum ActivityBrowserFilter: String, CaseIterable, Identifiable {
    case all, live, upcoming, ended
    var id: String { rawValue }
    var systemImage: String {
        switch self {
        case .all: return CYChipIcons.all
        case .live: return "flame.fill"
        case .upcoming: return "calendar"
        case .ended: return "checkmark.circle"
        }
    }
    func title(locale: Locale) -> String {
        switch self {
        case .all: return locale.pick("全部", "All")
        case .live: return appLocalized("activity.list.state.live", locale: locale)
        case .upcoming: return appLocalized("activity.list.state.upcoming", locale: locale)
        case .ended: return appLocalized("activity.list.state.ended", locale: locale)
        }
    }
}

@MainActor struct ActivityBrowserView: View {
    let reader: any ActivityReading
    var playReaderForActivity: ((Int)->PlaySessionReader)? = nil
    var peopleProfile: ActivityPeopleProfileContext? = nil
    var registrationEnabled=false
    @StateObject private var model = ActivityListModel()
    @State private var query = ""
    @State private var filter: ActivityBrowserFilter = .all
    @State private var path: [ActivityListDestination] = []
    @State private var readerChange: UInt64 = 0
    @State private var loads = SignedInContentDetailLoadOwner()
    @Environment(\.locale) private var locale
    private var identity: ActivityListReadIdentity { _ = readerChange; return ActivityListReadIdentity(reader) }
    private var filteredItems: [ActivitySummary] {
        guard filter != .all else { return model.items }
        return model.items.filter { item in
            guard let state = E1ActivityState.of(start: item.startDate, end: item.endDate) else { return false }
            switch filter {
            case .all: return true
            case .live: return state == .live
            case .upcoming: return state == .upcoming
            case .ended: return state == .ended
            }
        }
    }
    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                CYDS.Tone.bg.ignoresSafeArea()
                if !reader.activityListIsConfigured {
                    ContentUnavailableView {
                        Label { Text("activity.unavailable") } icon: { Image(systemName: "network.slash") }
                    } description: {
                        Text(LocalizedStringKey(reader.activityListUnavailableMessageKey ?? "auth.notConfigured"))
                    }
                } else if model.identity != identity || (model.isLoading && model.items.isEmpty) {
                    ScrollView {
                        CYSkeleton(variant: .card, label: "activity.loading")
                            .padding(.horizontal, CYDS.Space.pageX)
                            .padding(.top, CYDS.Space.x3)
                            .accessibilityIdentifier("activity.list.loading")
                    }
                    .scrollIndicators(.hidden)
                } else if model.failed && model.items.isEmpty {
                    ContentUnavailableView {
                        Label { Text("activity.loadFailed").accessibilityIdentifier("activity.list.error") } icon: { Image(systemName: "wifi.exclamationmark") }
                    } actions: { CYStateActions {
                        Button {
                            loads.start { await model.load(reader: reader, reset: true, keyword: query) }
                        } label: { Text("action.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("activity.list.retry")
                    } }
                } else if model.items.isEmpty {
                    ContentUnavailableView {
                        Label { Text("activity.empty").accessibilityIdentifier("activity.list.empty") } icon: { Image(systemName: "map") }
                    } description: {
                        Text("activity.emptyHint")
                    }
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: CYDS.Space.x3) {
                            filterChipRail
                            if filteredItems.isEmpty {
                                ContentUnavailableView {
                                    Label { Text("activity.empty") } icon: { Image(systemName: "map") }
                                } description: {
                                    Text("activity.emptyHint")
                                }
                                .padding(.horizontal, CYDS.Space.pageX)
                                .padding(.top, CYDS.Space.x6)
                            } else {
                                ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                                    NavigationLink(value: ActivityListDestination(id: item.id)) {
                                        ActivityBrowserPhotoCard(item: item, index: index)
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.horizontal, CYDS.Space.pageX)
                                    .accessibilityIdentifier("activity.row.\(item.id)")
                                }
                            }
                            if model.failed {
                                // mp-states r3: a failed next page says what failed, with its retry inside the same row.
                                CYSectionFailure {
                                    Text("activity.list.more.failed")
                                } actions: {
                                    Button("action.retry") {
                                        loads.start { await model.load(reader: reader, reset: false, keyword: query) }
                                    }
                                    .buttonStyle(.cy(.secondary, fullWidth: false))
                                    .disabled(model.isLoading)
                                    .accessibilityIdentifier("activity.list.loadMore")
                                }
                                .padding(.horizontal, CYDS.Space.pageX)
                            } else if model.hasMore {
                                CYLoadMoreRow("activity.loadMore", isLoading: model.isLoading) {
                                    loads.start { await model.load(reader: reader, reset: false, keyword: query) }
                                }
                                .padding(.horizontal, CYDS.Space.pageX)
                                .accessibilityIdentifier("activity.list.loadMore")
                            }
                            if model.isLoading {
                                ProgressView("activity.loading")
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, CYDS.Space.x3)
                            }
                        }
                        .padding(.top, CYDS.Space.x2)
                        .padding(.bottom, CYDS.Space.x8)
                    }
                    .scrollIndicators(.hidden)
                    .background(CYDS.Tone.bg.ignoresSafeArea())
                    .refreshable { await loads.run { await model.load(reader: reader, reset: true, keyword: query) } }
                    .accessibilityIdentifier("activity.list.content")
                }
            }
            .appNavigationTitle("activity.browse")
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .searchable(text:$query,placement:.navigationBarDrawer(displayMode:.always),prompt:"activity.search")
            .onSubmit(of:.search) { loads.start { await model.load(reader: reader, reset: true, keyword: query) } }
            .onChange(of: query) { _, text in
                if text.isEmpty, model.canClearSearch(reader: reader) {
                    loads.start { await model.clearSearchIfNeeded(reader: reader) }
                }
            }
            .task(id: identity) {
                if model.identity != identity { query = "" }
                await loads.run { await model.resume(reader: reader, keyword: query) }
            }
            .onDisappear { loads.cancel(); model.cancelPending() }
            // Kept outside replaceable content, preserving a pushed Activity→topic route.
            .navigationDestination(for: ActivityListDestination.self) { destination in
                ActivityDetailView(id:destination.id,reader:reader,playReaderForActivity:playReaderForActivity,
                    registrationEnabled:registrationEnabled,peopleProfile:peopleProfile)
            }
        }
        .onReceive(reader.activityPresentationChanges) { readerChange &+= 1 }
        .onChange(of: ObjectIdentifier(reader)) { _, _ in path = [] }
        .cyDomainScreen(.player)
    }

    private var filterChipRail: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                ForEach(ActivityBrowserFilter.allCases) { item in
                    CYFilterChip(
                        verbatim: item.title(locale: locale),
                        systemImage: item.systemImage,
                        isSelected: filter == item
                    ) {
                        filter = item
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("activity.list.filter")
        .cyHaptic(.selection, trigger: filter)
    }
}

/// Full-bleed dark photo activity card using `CYPhotoCard` with bundled cover fallback.
private struct ActivityBrowserPhotoCard: View {
    let item: ActivitySummary
    let index: Int
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    private var titleText: Text {
        ActivityPresentation.nonempty(item.name).map { Text(verbatim: $0) } ?? Text("activity.untitled")
    }
    private var metaLine: String? {
        QuestifyCardText.metaLine(
            date: QuestifyCardText.date(item.startDate, locale: locale, displayTimeZone: timeZone),
            place: ActivityPresentation.place(item)
        )
    }
    private var fallbackCover: Image {
        index.isMultiple(of: 2) ? MPAsset.BannerCover.feNight : MPAsset.BannerCover.routeCityCover
    }

    var body: some View {
        CYPhotoCard(aspectRatio: typeSize.isAccessibilitySize ? 1.15 : 16.0 / 10.0) {
            ZStack {
                fallbackCover
                    .resizable()
                    .scaledToFill()
                if let url = QuestifyCardArtwork.safeURL(item.imageURL) {
                    CYAsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        } caption: {
            titleText
                .cyText(.cardTitle)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
            if let metaLine {
                Text(verbatim: metaLine)
                    .cyText(.meta)
                    .opacity(0.85)
                    .lineLimit(2)
            }
        }
        .overlay(alignment: .top) {
            topBadges
        }
        .accessibilityElement(children: .combine)
    }

    private var topBadges: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            if let state = E1ActivityState.of(start: item.startDate, end: item.endDate) {
                stateBadge(state)
            }
            Spacer(minLength: CYDS.Space.x2)
            if let amount = item.minimumAmount, amount >= 0 {
                priceBadge(amount)
            }
        }
        .padding(CYDS.Space.x3)
    }

    private func stateBadge(_ state: E1ActivityState) -> some View {
        let info: (String, String) = {
            switch state {
            case .upcoming: return (appLocalized("activity.list.state.upcoming", locale: locale), "clock")
            case .live: return (appLocalized("activity.list.state.live", locale: locale), "dot.radiowaves.left.and.right")
            case .ended: return (appLocalized("activity.list.state.ended", locale: locale), "checkmark")
            }
        }()
        return Label {
            Text(verbatim: info.0)
        } icon: {
            Image(systemName: info.1)
        }
        .cyText(.caption)
        .foregroundStyle(Color.white)
        .padding(.horizontal, CYDS.Space.x2)
        .padding(.vertical, CYDS.Space.x1)
        .cyGlass(in: Capsule())
    }

    private func priceBadge(_ amount: Decimal) -> some View {
        let label: String = amount == 0
            ? appLocalized("activity.price.free", locale: locale)
            : appLocalized("activity.price.from \(LocaleDisplay.money(amount, locale: locale))", locale: locale)
        return Text(verbatim: label)
            .cyText(.caption)
            .monospacedDigit()
            .foregroundStyle(amount == 0 ? CYDS.Tone.success : Color.white)
            .padding(.horizontal, CYDS.Space.x2)
            .padding(.vertical, CYDS.Space.x1)
            .cyGlass(in: Capsule())
    }
}

@MainActor final class ActivityListModel: ObservableObject {
    @Published private(set) var items: [ActivitySummary] = []
    @Published private(set) var identity: ActivityListReadIdentity?
    @Published private(set) var page = 0
    @Published private(set) var hasMore = false
    @Published private(set) var isLoading = false
    @Published private(set) var failed = false
    private var generation: UInt64 = 0
    private var appliedQuery = ""
    func cancelPending() { generation &+= 1; isLoading = false }
    /// Navigation return is not a new search. Preserve accepted pages and any
    /// later-page retry; only an initial unfinished read or changed reader needs loading.
    func resume(reader: any ActivityReading, keyword: String) async {
        guard !Task.isCancelled else { return }
        let sameReader = identity == ActivityListReadIdentity(reader)
        if sameReader, page > 0 { return }
        await load(reader: reader, reset: true, keyword: sameReader ? appliedQuery : keyword)
    }
    /// Clearing the search field explicitly returns to the unfiltered first page.
    func canClearSearch(reader: any ActivityReading) -> Bool {
        identity == ActivityListReadIdentity(reader) && !appliedQuery.isEmpty
    }
    func clearSearchIfNeeded(reader: any ActivityReading) async {
        guard !Task.isCancelled, canClearSearch(reader: reader) else { return }
        await load(reader: reader, reset: true, keyword: "")
    }
    func load(reader: any ActivityReading, reset: Bool, keyword: String) async {
        let captured = ActivityListReadIdentity(reader)
        let replaced = identity != captured
        guard reset || replaced || !isLoading else { return }
        if replaced || reset {
            generation &+= 1; items = []; page = 0; hasMore = false; failed = false
            identity = captured; appliedQuery = keyword
        }
        guard reader.activityListIsConfigured else { isLoading = false; return }
        let operation = generation, next = page + 1
        isLoading = true; failed = false
        func current() -> Bool {
            !Task.isCancelled && generation == operation && identity == captured && ActivityListReadIdentity(reader) == captured
        }
        defer { if generation == operation && identity == captured { isLoading = false } }
        do {
            let result = try await reader.activities(page: next, keyword: appliedQuery)
            guard current() else { return }
            var existing = Set(items.map(\.id))
            items.append(contentsOf: result.filter { existing.insert($0.id).inserted })
            page = next; hasMore = result.count >= 10
        } catch is CancellationError { }
        catch { if current() { failed = true } }
    }
}

/// One formatter per locale: rows re-render on scroll and must not rebuild an ICU formatter each time.
private final class AmountLabelFormatterCache: @unchecked Sendable {
    private static let shared = AmountLabelFormatterCache()
    private let lock = NSLock()
    private var formatters: [String: NumberFormatter] = [:]
    static func formatter(for locale: Locale) -> NumberFormatter { shared.cached(for: locale) }
    private func cached(for locale: Locale) -> NumberFormatter {
        lock.lock(); defer { lock.unlock() }
        if let cached = formatters[locale.identifier] { return cached }
        let formatter = NumberFormatter()
        formatter.locale = locale; formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2; formatter.maximumFractionDigits = 2
        formatters[locale.identifier] = formatter
        return formatter
    }
}

struct AmountLabel: View {
    let amount: Decimal?
    @Environment(\.locale) private var locale
    private var formatted: String? {
        guard let amount else { return nil }
        return AmountLabelFormatterCache.formatter(for: locale).string(from:NSDecimalNumber(decimal:amount))
    }
    var captionKey: String? = nil
    var body: some View {
        if let formatted {
            RevolutAmountView(figure: formatted, label: quietLabel(includeCurrency: true))
        } else if let captionKey {
            RevolutAmountView(figure: appLocalized("activity.priceUnknown", locale: locale), label: localized(captionKey))
        } else { Text("activity.priceUnknown").foregroundStyle(.secondary) }
    }
    private func quietLabel(includeCurrency: Bool) -> String {
        var parts: [String] = []
        if let captionKey { parts.append(localized(captionKey)) }
        if includeCurrency { parts.append(appLocalized("activity.currencyUnconfirmed", locale: locale)) }
        return parts.joined(separator: "\n")
    }
    private func localized(_ key: String) -> String {
        appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale)
    }
}
