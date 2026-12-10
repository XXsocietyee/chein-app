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
    @State private var showsPlayGuide = false
    @State private var readerChange: UInt64 = 0
    @State private var loads = SignedInContentDetailLoadOwner()
    /// Activity cards zoom into the detail they open (iOS 18+; a plain push on iOS 17 and under Reduce Motion).
    @Namespace private var hero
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
                    .cyLoadSwapBranch()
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
                                            .cyHeroSource(item.id, in: hero, cornerRadius: CYDS.Radius.card)
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.horizontal, CYDS.Space.pageX)
                                    .cyPageArrival("activity-list", index: index)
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
                    .cyLoadSwapBranch()
                }
            }
            .cyLoadSwap(value: model.identity != identity || (model.isLoading && model.items.isEmpty))
            .appNavigationTitle("activity.browse")
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        CYHaptics.selection.play()
                        showsPlayGuide = true
                    } label: {
                        HStack(spacing: CYDS.Space.x1) {
                            Image(systemName: "book.pages.fill")
                            Text("playGuide.entry")
                        }
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x3)
                        .frame(minHeight: CYDS.Size.chip)
                        .cyGlass(in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("activity.playGuide.entry")
                }
            }
            .navigationDestination(isPresented: $showsPlayGuide) {
                CYPlayGuideListView()
            }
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
                    .cyHeroDestination(destination.id, in: hero)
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

// MARK: - 城瘾玩法指南 / 官方资讯列表与详情 (MP subpackageA/pages/infomation & infomationdetail)

struct CYPlayGuideArticle: Identifiable, Hashable {
    let id: String
    let category: String
    let tag: String
    let title: String
    let subtitle: String
    let readMinutes: Int
    let publishDate: String
    let systemImage: String
    let cover: CoverKind
    let sections: [SectionBlock]
    let tip: String

    /// Text fields hold catalog keys (`playGuide.*`); this reads one in the reader's language.
    static func text(_ key: String, locale: Locale) -> String {
        appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale)
    }

    enum CoverKind: Hashable {
        case routeCity, feCoffee, branchStory, flavorStamp, feNight, anomaly
        var image: Image {
            switch self {
            case .routeCity: return MPAsset.BannerCover.routeCityCover
            case .feCoffee: return MPAsset.BannerCover.feCoffee
            case .branchStory: return MPAsset.BannerCover.branchStory
            case .flavorStamp: return MPAsset.BannerCover.flavorStamp
            case .feNight: return MPAsset.BannerCover.feNight
            case .anomaly: return MPAsset.BannerCover.anomalyCoordinate
            }
        }
    }

    struct SectionBlock: Identifiable, Hashable {
        let id: String
        let heading: String
        let body: String
    }

    static let coreModes: [CYPlayGuideArticle] = [
        CYPlayGuideArticle(
            id: "mode-orienteering",
            category: "playGuide.category.coreModes",
            tag: "playGuide.orienteering.tag",
            title: "playGuide.orienteering.title",
            subtitle: "playGuide.orienteering.subtitle",
            readMinutes: 3,
            publishDate: "2026-11-28",
            systemImage: "flag.fill",
            cover: .routeCity,
            sections: [
                SectionBlock(
                    id: "o1",
                    heading: "playGuide.orienteering.s1.heading",
                    body: "playGuide.orienteering.s1.body"
                ),
                SectionBlock(
                    id: "o2",
                    heading: "playGuide.orienteering.s2.heading",
                    body: "playGuide.orienteering.s2.body"
                ),
                SectionBlock(
                    id: "o3",
                    heading: "playGuide.orienteering.s3.heading",
                    body: "playGuide.orienteering.s3.body"
                )
            ],
            tip: "playGuide.orienteering.tip"
        ),
        CYPlayGuideArticle(
            id: "mode-free-explore",
            category: "playGuide.category.coreModes",
            tag: "playGuide.freeExplore.tag",
            title: "playGuide.freeExplore.title",
            subtitle: "playGuide.freeExplore.subtitle",
            readMinutes: 2,
            publishDate: "2026-11-26",
            systemImage: "figure.walk",
            cover: .feCoffee,
            sections: [
                SectionBlock(
                    id: "f1",
                    heading: "playGuide.freeExplore.s1.heading",
                    body: "playGuide.freeExplore.s1.body"
                ),
                SectionBlock(
                    id: "f2",
                    heading: "playGuide.freeExplore.s2.heading",
                    body: "playGuide.freeExplore.s2.body"
                )
            ],
            tip: "playGuide.freeExplore.tip"
        ),
        CYPlayGuideArticle(
            id: "mode-mystery",
            category: "playGuide.category.coreModes",
            tag: "playGuide.mystery.tag",
            title: "playGuide.mystery.title",
            subtitle: "playGuide.mystery.subtitle",
            readMinutes: 4,
            publishDate: "2026-11-24",
            systemImage: "sparkles",
            cover: .branchStory,
            sections: [
                SectionBlock(
                    id: "m1",
                    heading: "playGuide.mystery.s1.heading",
                    body: "playGuide.mystery.s1.body"
                ),
                SectionBlock(
                    id: "m2",
                    heading: "playGuide.mystery.s2.heading",
                    body: "playGuide.mystery.s2.body"
                )
            ],
            tip: "playGuide.mystery.tip"
        ),
        CYPlayGuideArticle(
            id: "mode-roam-stamp",
            category: "playGuide.category.coreModes",
            tag: "playGuide.roam.tag",
            title: "playGuide.roam.title",
            subtitle: "playGuide.roam.subtitle",
            readMinutes: 2,
            publishDate: "2026-11-20",
            systemImage: "map.fill",
            cover: .flavorStamp,
            sections: [
                SectionBlock(
                    id: "r1",
                    heading: "playGuide.roam.s1.heading",
                    body: "playGuide.roam.s1.body"
                ),
                SectionBlock(
                    id: "r2",
                    heading: "playGuide.roam.s2.heading",
                    body: "playGuide.roam.s2.body"
                )
            ],
            tip: "playGuide.roam.tip"
        )
    ]

    static let officialDocs: [CYPlayGuideArticle] = [
        CYPlayGuideArticle(
            id: "doc-starter-checklist",
            category: "playGuide.category.docs",
            tag: "playGuide.starter.tag",
            title: "playGuide.starter.title",
            subtitle: "playGuide.starter.subtitle",
            readMinutes: 3,
            publishDate: "2026-11-18",
            systemImage: "checklist",
            cover: .feNight,
            sections: [
                SectionBlock(
                    id: "d1",
                    heading: "playGuide.starter.s1.heading",
                    body: "playGuide.starter.s1.body"
                ),
                SectionBlock(
                    id: "d2",
                    heading: "playGuide.starter.s2.heading",
                    body: "playGuide.starter.s2.body"
                )
            ],
            tip: "playGuide.starter.tip"
        ),
        CYPlayGuideArticle(
            id: "doc-team-rules",
            category: "playGuide.category.docs",
            tag: "playGuide.teamRules.tag",
            title: "playGuide.teamRules.title",
            subtitle: "playGuide.teamRules.subtitle",
            readMinutes: 3,
            publishDate: "2026-11-15",
            systemImage: "timer",
            cover: .anomaly,
            sections: [
                SectionBlock(
                    id: "t1",
                    heading: "playGuide.teamRules.s1.heading",
                    body: "playGuide.teamRules.s1.body"
                ),
                SectionBlock(
                    id: "t2",
                    heading: "playGuide.teamRules.s2.heading",
                    body: "playGuide.teamRules.s2.body"
                )
            ],
            tip: "playGuide.teamRules.tip"
        )
    ]
}

@MainActor struct CYPlayGuideListView: View {
    private enum PlayPaceOption: String, Hashable, CaseIterable {
        case casual, story, team
    }

    @State private var selectedPace: PlayPaceOption = .casual
    @Environment(\.locale) private var locale

    private func t(_ key: String) -> String { CYPlayGuideArticle.text(key, locale: locale) }

    private var paceOptions: [CYFluidSelectOption<PlayPaceOption>] {
        [
            CYFluidSelectOption(id: .casual, title: t("playGuide.pace.casual.title"), subtitle: t("playGuide.pace.casual.subtitle"), systemImage: "figure.walk"),
            CYFluidSelectOption(id: .story, title: t("playGuide.pace.story.title"), subtitle: t("playGuide.pace.story.subtitle"), systemImage: "book.pages"),
            CYFluidSelectOption(id: .team, title: t("playGuide.pace.team.title"), subtitle: t("playGuide.pace.team.subtitle"), systemImage: "person.2")
        ]
    }

    private var modeBubbles: [CYFluidBubbleItem] {
        CYPlayGuideArticle.coreModes.map { mode in
            CYFluidBubbleItem(
                id: mode.id,
                title: t(mode.title),
                subtitle: t(mode.tag),
                detail: "\(t(mode.subtitle))\n\(t(mode.tip))",
                systemImage: mode.systemImage
            )
        }
    }

    private var faqItems: [CYFluidTileItem] {
        [
            CYFluidTileItem(
                id: "faq-solo",
                title: t("playGuide.faq.solo.q"),
                answer: t("playGuide.faq.solo.a"),
                systemImage: "person.fill"
            ),
            CYFluidTileItem(
                id: "faq-pause",
                title: t("playGuide.faq.pause.q"),
                answer: t("playGuide.faq.pause.a"),
                systemImage: "pause.circle"
            ),
            CYFluidTileItem(
                id: "faq-location",
                title: t("playGuide.faq.location.q"),
                answer: t("playGuide.faq.location.a"),
                systemImage: "location.circle"
            ),
            CYFluidTileItem(
                id: "faq-refund",
                title: t("playGuide.faq.refund.q"),
                answer: t("playGuide.faq.refund.a"),
                systemImage: "ticket"
            )
        ]
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x5) {
                heroManifesto
                quickPaceSelector
                quickModeBubblesSection
                coreModesSection
                faqSection
                officialDocsSection
            }
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x8)
        }
        .scrollIndicators(.hidden)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .navigationTitle(Text("城瘾玩法"))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .cyDomainScreen(.player)
        .navigationDestination(for: CYPlayGuideArticle.self) { article in
            CYPlayGuideDetailView(article: article)
        }
        .accessibilityIdentifier("playGuide.list.view")
    }

    private var quickPaceSelector: some View {
        CYFluidSelect(
            label: t("playGuide.paceLabel"),
            selection: $selectedPace,
            options: paceOptions,
            accessibilityID: "playGuide.paceSelect"
        )
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private var quickModeBubblesSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .firstTextBaseline) {
                Text("playGuide.bubbles.title")
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer()
                Text("playGuide.bubbles.hint")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text3)
            }
            CYFluidBubbleAccordion(items: modeBubbles, showsStepper: true)
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private var faqSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .firstTextBaseline) {
                Text("playGuide.faq.title")
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer()
                Text("playGuide.faq.hint")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text3)
            }
            CYFluidTileAccordion(items: faqItems)
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .accessibilityIdentifier("playGuide.faq.section")
    }

    private var heroManifesto: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("playGuide.hero.title")
                .cyText(.pageTitle)
                .foregroundStyle(CYDS.Tone.text)
            Text("playGuide.hero.subtitle")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private var coreModesSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            ForEach(CYPlayGuideArticle.coreModes) { mode in
                NavigationLink(value: mode) {
                    CYPlayGuideModeCard(article: mode)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("playGuide.mode.\(mode.id)")
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private var officialDocsSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .firstTextBaseline) {
                Text("playGuide.docs.title")
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer()
                Text("playGuide.docs.subtitle")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text3)
            }
            .padding(.horizontal, CYDS.Space.pageX)

            VStack(spacing: CYDS.Space.x3) {
                ForEach(CYPlayGuideArticle.officialDocs) { doc in
                    NavigationLink(value: doc) {
                        CYPlayGuideDocRow(article: doc)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("playGuide.doc.\(doc.id)")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }
}

private struct CYPlayGuideModeCard: View {
    let article: CYPlayGuideArticle
    @Environment(\.locale) private var locale

    var body: some View {
        CYPhotoCard(aspectRatio: 16.0 / 9.5) {
            article.cover.image
                .resizable()
                .scaledToFill()
        } caption: {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: article.systemImage)
                    .cyText(.label)
                Text(LocalizedStringKey(article.title))
                    .cyText(.cardTitle)
                Text(verbatim: "·")
                    .cyText(.meta)
                    .foregroundStyle(Color.white.opacity(0.65))
                Text(LocalizedStringKey(article.tag))
                    .cyText(.meta)
                    .foregroundStyle(Color.white.opacity(0.82))
            }
            Text(LocalizedStringKey(article.subtitle))
                .cyText(.meta)
                .foregroundStyle(Color.white.opacity(0.85))
                .lineLimit(2)
        }
    }
}

private struct CYPlayGuideDocRow: View {
    let article: CYPlayGuideArticle
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            Image(systemName: article.systemImage)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: 40, height: 40)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(LocalizedStringKey(article.title))
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.leading)
                Text("playGuide.readTime \(CYPlayGuideArticle.text(article.tag, locale: locale)) \(article.readMinutes)")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            Spacer(minLength: CYDS.Space.x2)
            Image(systemName: "chevron.right")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text3)
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
    }
}

@MainActor struct CYPlayGuideDetailView: View {
    let article: CYPlayGuideArticle
    @State private var isBookmarked = false
    @State private var showsResetDialog = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private func t(_ key: String) -> String { CYPlayGuideArticle.text(key, locale: locale) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                CYFullBleedHero(height: 300) {
                    article.cover.image
                        .resizable()
                        .scaledToFill()
                } caption: {
                    Text(verbatim: "\(t(article.category)) · \(t(article.tag))")
                        .cyText(.caption)
                        .foregroundStyle(Color.white.opacity(0.8))
                    Text(LocalizedStringKey(article.title))
                        .cyText(.pageTitle)
                    Text("playGuide.readTime \(LocaleDisplay.civil(article.publishDate, locale: locale)) \(article.readMinutes)")
                        .cyText(.meta)
                        .foregroundStyle(Color.white.opacity(0.75))
                }

                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    Text(LocalizedStringKey(article.subtitle))
                        .cyText(.bodyMedium)
                        .foregroundStyle(CYDS.Tone.text)

                    ForEach(Array(article.sections.enumerated()), id: \.element.id) { idx, block in
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            HStack(spacing: CYDS.Space.x2) {
                                Text(verbatim: "0\(idx + 1)")
                                    .cyText(.numericBody)
                                    .foregroundStyle(CYDS.Tone.text3)
                                Text(LocalizedStringKey(block.heading))
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYDS.Tone.text)
                            }
                            Text(LocalizedStringKey(block.body))
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(CYDS.Space.x4)
                        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
                        )
                    }

                    HStack(alignment: .top, spacing: CYDS.Space.x3) {
                        Image(systemName: "lightbulb.fill")
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.accent)
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text("playGuide.tipHeader")
                                .cyText(.label)
                                .foregroundStyle(CYDS.Tone.text)
                            Text(LocalizedStringKey(article.tip))
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CYDS.Space.x4)
                    .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))

                    HStack {
                        Spacer()
                        CYFluidMenu(
                            title: t("playGuide.menu.more"),
                            systemImage: "ellipsis",
                            items: [
                                CYFluidMenuItem(
                                    id: "bookmark",
                                    title: t(isBookmarked ? "playGuide.menu.unbookmark" : "playGuide.menu.bookmark"),
                                    systemImage: isBookmarked ? "bookmark.slash" : "bookmark"
                                ) {
                                    isBookmarked.toggle()
                                    if isBookmarked { CYHaptics.success.play() } else { CYHaptics.selection.play() }
                                },
                                CYFluidMenuItem(
                                    id: "reset",
                                    title: t("playGuide.menu.reset"),
                                    systemImage: "arrow.counterclockwise",
                                    role: .destructive
                                ) {
                                    showsResetDialog = true
                                }
                            ],
                            accessibilityID: "playGuide.detail.fluidMenu"
                        )
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
            .padding(.bottom, CYDS.Space.x8)
        }
        .ignoresSafeArea(edges: .top)
        .scrollIndicators(.hidden)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .cyDomainScreen(.player)
        .cyFluidDialog(
            isPresented: $showsResetDialog,
            title: t("playGuide.reset.title"),
            subtitle: t("playGuide.reset.subtitle"),
            cancelTitle: t("playGuide.reset.cancel"),
            confirmTitle: t("playGuide.reset.confirm"),
            confirmRole: .destructive,
            onConfirm: {
                isBookmarked = false
                CYHaptics.selection.play()
            }
        )
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    let next = !isBookmarked
                    CYMotion.animate(.snappy, reduceMotion: reduceMotion) {
                        isBookmarked = next
                    }
                    if next {
                        CYHaptics.success.play()
                    } else {
                        CYHaptics.selection.play()
                    }
                } label: {
                    Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                        .foregroundStyle(isBookmarked ? CYDS.Tone.accent : CYDS.Tone.text)
                }
                .accessibilityIdentifier("playGuide.detail.bookmark")
            }
        }
        .accessibilityIdentifier("playGuide.detail.view")
    }
}
