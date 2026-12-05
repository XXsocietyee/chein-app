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
                                    .cyPageArrival("activity.list", index: index)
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
                            Text(verbatim: "玩法指南")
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
            category: "核心玩法",
            tag: "组队 · 按顺序",
            title: "城市定向",
            subtitle: "按顺序打卡通关，到点了大家一起出发。适合约人、适合有剧情与竞速节奏的路线。",
            readMinutes: 3,
            publishDate: "2026-11-28",
            systemImage: "flag.fill",
            cover: .routeCity,
            sections: [
                SectionBlock(
                    id: "o1",
                    heading: "出发前如何组队",
                    body: "报名场次后可创建或加入小队。开赛倒计时结束时，全队同步解锁第一个任务坐标，队内成员的打卡进度会实时同步。"
                ),
                SectionBlock(
                    id: "o2",
                    heading: "按站点顺序推进",
                    body: "每抵达一个真实城市点位，系统通过定位与现场线索验证解锁下一站。遇到岔路时可查看队友位置与路线提示，不必担心掉队。"
                ),
                SectionBlock(
                    id: "o3",
                    heading: "完赛结算与勋章",
                    body: "完成终点打卡后立即生成队伍耗时、排名与专属电子勋章，支持一键生成完赛轨迹分享到广场。"
                )
            ],
            tip: "建议穿着舒适步行鞋，提前 15 分钟在起点附近完成小队集结与定位校准。"
        ),
        CYPlayGuideArticle(
            id: "mode-free-explore",
            category: "核心玩法",
            tag: "随时 · 自己走",
            title: "自由探索",
            subtitle: "点位全开，想从哪个开始都行。买张通行证随时开玩，不用等人凑齐。",
            readMinutes: 2,
            publishDate: "2026-11-26",
            systemImage: "figure.walk",
            cover: .feCoffee,
            sections: [
                SectionBlock(
                    id: "f1",
                    heading: "无固定顺序，随心规划",
                    body: "自由探索路线的全部点位在地图上同时开放。你可以就近从咖啡馆、书店或街角地标开始，今天走一半、周末再接着走完。"
                ),
                SectionBlock(
                    id: "f2",
                    heading: "通行证即买即用",
                    body: "领取或购买自由探索通行证后，在有效期内随时从票夹继续上次进度。支持单人轻装出行，也欢迎拉上朋友边逛边拍。"
                )
            ],
            tip: "在活动页或票夹中点击「继续探索」，可随时恢复未打卡的剩余点位。"
        ),
        CYPlayGuideArticle(
            id: "mode-mystery",
            category: "核心玩法",
            tag: "实景 · 分支叙事",
            title: "剧情解谜",
            subtitle: "把整座街区变成沉浸式舞台，结合建筑细节、现场线索与分支选择推动故事结局。",
            readMinutes: 4,
            publishDate: "2026-11-24",
            systemImage: "sparkles",
            cover: .branchStory,
            sections: [
                SectionBlock(
                    id: "m1",
                    heading: "读懂环境里的线索",
                    body: "谜题答案藏在真实街道的门牌、铭文、雕塑与店招里。仔细观察现场并结合手头证据，输入密码或触发互动机关即可推进章节。"
                ),
                SectionBlock(
                    id: "m2",
                    heading: "多结局与内置提示",
                    body: "关键节点的选择会影响后续剧情走向。如果卡关超过 3 分钟，可随时打开分级提示，在不剧透的前提下获得方向指引。"
                )
            ],
            tip: "夜间或雨天游玩剧情路线时，优先留意安全照明区域，蓝牙耳机可获得更好的语音沉浸感。"
        ),
        CYPlayGuideArticle(
            id: "mode-roam-stamp",
            category: "核心玩法",
            tag: "无终点 · 散步集章",
            title: "漫游集章",
            subtitle: "边走边点亮城市迷雾，没有任务也没有终点。顺路散个步、顺手盖枚街区印章都算数。",
            readMinutes: 2,
            publishDate: "2026-11-20",
            systemImage: "map.fill",
            cover: .flavorStamp,
            sections: [
                SectionBlock(
                    id: "r1",
                    heading: "走过即点亮迷雾",
                    body: "开启漫游模式后，你的步行轨迹会自动擦除地图迷雾，累计探索面积与跨城足迹，生成专属城市热力图。"
                ),
                SectionBlock(
                    id: "r2",
                    heading: "收集街区限定印章",
                    body: "路过合作独立店铺或城市地标时，靠近即可触发电子集章。集齐同系列印章可解锁限定称号与 3D 徽章。"
                )
            ],
            tip: "开启后台定位权限后锁屏散步同样记录轨迹，结束漫游即可查看本次点亮战报。"
        )
    ]

    static let officialDocs: [CYPlayGuideArticle] = [
        CYPlayGuideArticle(
            id: "doc-starter-checklist",
            category: "玩法文档",
            tag: "新手必看",
            title: "第一次参加城瘾：出发前 3 分钟清单",
            subtitle: "电量、定位权限、小队集结与现场签到一文看懂。",
            readMinutes: 3,
            publishDate: "2026-11-18",
            systemImage: "checklist",
            cover: .feNight,
            sections: [
                SectionBlock(
                    id: "d1",
                    heading: "确认定位与通知权限",
                    body: "进入路线前请允许「使用 App 期间定位」与精确位置，确保抵达街区打卡点时能秒级识别。"
                ),
                SectionBlock(
                    id: "d2",
                    heading: "查看票夹核销码与路线简报",
                    body: "报名成功后，电子通行证会自动收纳在底部「票夹」中。开赛前可先预览集合点、预计步行里程与补给建议。"
                )
            ],
            tip: "若现场信号较弱，App 会自动缓存已解锁章节内容，恢复网络后同步打卡记录。"
        ),
        CYPlayGuideArticle(
            id: "doc-team-rules",
            category: "玩法文档",
            tag: "规则说明",
            title: "小队计时、补时与排行榜判定规则",
            subtitle: "了解城市定向冲榜成绩如何计算，以及同分时的排序方式。",
            readMinutes: 3,
            publishDate: "2026-11-15",
            systemImage: "timer",
            cover: .anomaly,
            sections: [
                SectionBlock(
                    id: "t1",
                    heading: "统一发令与终点停表",
                    body: "城市定向以队长触发起点签到为计时开始，全部必达点位完成并在终点核销时停止计时。"
                ),
                SectionBlock(
                    id: "t2",
                    heading: "公平竞赛与提示扣时",
                    body: "部分竞速主题在使用终极答案提示时会附带固定加时，具体以路线开篇规则卡为准。"
                )
            ],
            tip: "路线途中请严格遵守交通规则，禁止翻越围栏或进入未开放区域。"
        )
    ]
}

@MainActor struct CYPlayGuideListView: View {
    private enum PlayPaceOption: String, Hashable, CaseIterable {
        case casual, story, team
    }

    @State private var selectedPace: PlayPaceOption = .casual

    private var paceOptions: [CYFluidSelectOption<PlayPaceOption>] {
        [
            CYFluidSelectOption(id: .casual, title: "轻松慢走 · 1–2 小时", subtitle: "适合初次体验，随走随停", systemImage: "figure.walk"),
            CYFluidSelectOption(id: .story, title: "沉浸剧情 · 2–3 小时", subtitle: "含音频线索与章节推理", systemImage: "book.pages"),
            CYFluidSelectOption(id: .team, title: "多人组队 · 约 3 小时", subtitle: "双人或好友协作解锁", systemImage: "person.2")
        ]
    }

    private var modeBubbles: [CYFluidBubbleItem] {
        CYPlayGuideArticle.coreModes.map { mode in
            CYFluidBubbleItem(
                id: mode.id,
                title: mode.title,
                subtitle: mode.tag,
                detail: "\(mode.subtitle)\n\(mode.tip)",
                systemImage: mode.systemImage
            )
        }
    }

    private var faqItems: [CYFluidTileItem] {
        [
            CYFluidTileItem(
                id: "faq-solo",
                title: "一个人可以玩吗？需要提前组队吗？",
                answer: "随时可以独自出发。自游主题与探索打卡模式均支持 1 人即开即玩，不需要凑齐人数，也不受固定开场时间限制。",
                systemImage: "person.fill"
            ),
            CYFluidTileItem(
                id: "faq-pause",
                title: "中途有事可以暂停，改天继续吗？",
                answer: "支持。你的章节进度、已解锁线索与打卡记录会自动保存在当前账号下，下次回到对应点位即可无缝接着玩。",
                systemImage: "pause.circle"
            ),
            CYFluidTileItem(
                id: "faq-location",
                title: "必须到达现场才能解锁下一站吗？",
                answer: "大部分站点需在真实街区附近触发定位或扫码核销，确保沉浸感；部分主题的第一章支持在家预览或远程开篇。",
                systemImage: "location.circle"
            ),
            CYFluidTileItem(
                id: "faq-refund",
                title: "买错场次或临时去不了怎么办？",
                answer: "未核销的自游通行证与活动票据可在票夹中查看退改规则；若遇天气等特殊情况，也可联系主办俱乐部协调改期。",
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
        .navigationTitle(Text(verbatim: "城瘾玩法"))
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
            label: "出发节奏",
            selection: $selectedPace,
            options: paceOptions,
            accessibilityID: "playGuide.paceSelect"
        )
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private var quickModeBubblesSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: "一分钟看懂四种玩法")
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer()
                Text(verbatim: "轻点展开")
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
                Text(verbatim: "常见问题")
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer()
                Text(verbatim: "行前必看")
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
            Text(verbatim: "四种玩法，即开即玩")
                .cyText(.pageTitle)
                .foregroundStyle(CYDS.Tone.text)
            Text(verbatim: "不用先学规则。挑一种出发方式，城市自己会讲下去。")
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
                Text(verbatim: "玩法文档")
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer()
                Text(verbatim: "规则与玩法细节")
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

    var body: some View {
        CYPhotoCard(aspectRatio: 16.0 / 9.5) {
            article.cover.image
                .resizable()
                .scaledToFill()
        } caption: {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: article.systemImage)
                    .cyText(.label)
                Text(verbatim: article.title)
                    .cyText(.cardTitle)
                Text(verbatim: "·")
                    .cyText(.meta)
                    .foregroundStyle(Color.white.opacity(0.65))
                Text(verbatim: article.tag)
                    .cyText(.meta)
                    .foregroundStyle(Color.white.opacity(0.82))
            }
            Text(verbatim: article.subtitle)
                .cyText(.meta)
                .foregroundStyle(Color.white.opacity(0.85))
                .lineLimit(2)
        }
    }
}

private struct CYPlayGuideDocRow: View {
    let article: CYPlayGuideArticle

    var body: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            Image(systemName: article.systemImage)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: 40, height: 40)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: article.title)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.leading)
                Text(verbatim: "\(article.tag) · 约 \(article.readMinutes) 分钟阅读")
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                CYFullBleedHero(height: 300) {
                    article.cover.image
                        .resizable()
                        .scaledToFill()
                } caption: {
                    Text(verbatim: "\(article.category) · \(article.tag)")
                        .cyText(.caption)
                        .foregroundStyle(Color.white.opacity(0.8))
                    Text(verbatim: article.title)
                        .cyText(.pageTitle)
                    Text(verbatim: "\(article.publishDate) · 约 \(article.readMinutes) 分钟阅读")
                        .cyText(.meta)
                        .foregroundStyle(Color.white.opacity(0.75))
                }

                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    Text(verbatim: article.subtitle)
                        .cyText(.bodyMedium)
                        .foregroundStyle(CYDS.Tone.text)

                    ForEach(Array(article.sections.enumerated()), id: \.element.id) { idx, block in
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            HStack(spacing: CYDS.Space.x2) {
                                Text(verbatim: "0\(idx + 1)")
                                    .cyText(.numericBody)
                                    .foregroundStyle(CYDS.Tone.text3)
                                Text(verbatim: block.heading)
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYDS.Tone.text)
                            }
                            Text(verbatim: block.body)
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
                            Text(verbatim: "出发小贴士")
                                .cyText(.label)
                                .foregroundStyle(CYDS.Tone.text)
                            Text(verbatim: article.tip)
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
                            title: "更多操作",
                            systemImage: "ellipsis",
                            items: [
                                CYFluidMenuItem(
                                    id: "bookmark",
                                    title: isBookmarked ? "取消收藏指南" : "收藏这份指南",
                                    systemImage: isBookmarked ? "bookmark.slash" : "bookmark"
                                ) {
                                    isBookmarked.toggle()
                                    if isBookmarked { CYHaptics.success.play() } else { CYHaptics.selection.play() }
                                },
                                CYFluidMenuItem(
                                    id: "reset",
                                    title: "重置阅读记录",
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
            title: "重置阅读记录？",
            subtitle: "将清除这篇玩法指南的本地收藏标记，不影响已购买的主题进度。",
            cancelTitle: "再看看",
            confirmTitle: "确认重置",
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
