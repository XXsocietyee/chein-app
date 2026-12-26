import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// MARK: - topic-list (推荐主题 · 全部)
// proto/integrated-1218 home-search/zzz-a1-1219f.js `topic-list` (Direction A 朱印, ref handoff/parity-ref-1220/topic-list.png):
// large title, `城市 · N 个主题`, filter chips, then `.a1-trow` rows — 76×92 stamp, title / sub / tag · 区, price.

struct L02TopicList: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var chip = 0
    @State private var citySheet = false
    // Live data (nil: prototype sample data).
    @State private var liveState: String?
    @State private var liveTopics: [L02Topic]?
    @State private var liveNext = 1
    @State private var liveMore = false
    @State private var liveBusy = false
    /// u3-allin-1226: the next page did not answer; the footer offers 点按重试 instead of 没有更多了.
    @State private var liveMoreFailed = false
    /// Server categories (`searchMapReader.categories()`), the full chip row after 全部.
    @State private var liveChips: [String] = []

    private var current: String { liveState ?? state }
    private var source: [L02Topic] { liveTopics ?? L02Topics.all }

    /// Live rows carry server categories: the chips are 全部 plus the first categories on screen
    /// (only 全部 until the first page lands, never the sample categories).
    private var chipList: [CheinCopy] {
        if !liveChips.isEmpty { return [chips[0]] + liveChips.map { L02Live.copy($0) } }
        guard let liveTopics else { return L02Live.data == nil ? chips : [chips[0]] }
        var seen: [String] = []
        for topic in liveTopics where !topic.tag.zh.isEmpty && !seen.contains(topic.tag.zh) {
            seen.append(topic.tag.zh)
        }
        return [chips[0]] + seen.prefix(4).map { L02Live.copy($0) }
    }

    private let chips: [CheinCopy] = [
        .init(zh: "全部", en: "All"),
        .init(zh: "自由探索", en: "Free Explore"),
        .init(zh: "城市剧情", en: "City story"),
        .init(zh: "玩法", en: "Games")
    ]

    /// The list is filtered by chip index (labels are translated in English), like the prototype's bind.
    private var shown: [L02Topic] {
        let list = chipList
        let tag = list[min(chip, list.count - 1)].zh
        if chip == 0 || tag == "全部" { return source }
        return source.filter { $0.tag.zh == tag || $0.meta.zh.components(separatedBy: " · ").contains(tag) }
    }

    private var showsList: Bool {
        current == "normal" || current == "refreshing" || current == "offline"
    }

    private func loadLive(reset: Bool) async {
        guard let data = L02Live.data, !liveBusy else { return }
        liveBusy = true
        defer { liveBusy = false }
        if reset && liveTopics == nil { liveState = "loading" }
        let page = reset ? 1 : liveNext
        let result = await data.l02FeedPage(kind: .topic, page: page)
        guard !Task.isCancelled else { return }
        withAnimation(CheinMotion.push) {
            switch result {
            case .loaded(let value):
                let rows = value.cards.map { L02Live.topic($0) }
                if reset {
                    liveTopics = rows
                } else {
                    let seen = Set((liveTopics ?? []).map(\.id))
                    liveTopics = (liveTopics ?? []) + rows.filter { !seen.contains($0.id) }
                }
                liveNext = value.page + 1
                liveMore = value.hasMore
                liveMoreFailed = false
                liveState = (liveTopics ?? []).isEmpty ? "empty" : "normal"
            case .empty:
                if reset { liveTopics = []; liveState = "empty" }
                liveMore = false
                liveMoreFailed = false
            case .failed(let message):
                // A failed pull-to-refresh keeps the rows on screen. Only a real lost connection (the adapter's
                // "offline") shows the offline banner (topic-list `offline`); any other failure keeps the list as it was.
                if reset, let rows = liveTopics, !rows.isEmpty {
                    liveState = message == "offline" ? "offline" : "normal"
                } else if reset || liveTopics == nil {
                    liveState = "error"
                }
                // A failed next page is not the end of the list: the footer keeps a retry (home-feed does the same).
                liveMoreFailed = (liveMore || liveMoreFailed) && !(liveTopics ?? []).isEmpty
                liveMore = false
            case .loading:
                liveState = "loading"
            }
        }
    }

    var body: some View {
        L02TAPage(
            title: CheinCopy(zh: "推荐主题", en: "Featured themes").text(lang),
            onBack: { session.pop() },
            ownGlass: true,
            trailing: {
                HStack(spacing: CheinSpace.cardGap / 2) {
                    L02TAGlassButton(system: "magnifyingglass", label: L02Copy.search) { session.open(CheinLink.to("search")) }
                    L02TAGlassButton(system: "map.fill", label: CheinCopy(zh: "地图", en: "Map")) { session.open(CheinLink.to("search-map")) }
                }
            },
            content: {
                VStack(alignment: .leading, spacing: 0) {
                    head
                    content
                }
            }
        )
        // Only the list scrolls to refresh (not the city sheet overlay below).
        .refreshable { await refreshLive() }
        .background(CheinPaper.ground.ignoresSafeArea())
        .overlay {
            // zz-citysheet.js: every push to city-picker opens the compact 切换城市 sheet instead.
            if citySheet {
                L02MCCitySheet(onClose: { citySheet = false })
            }
        }
        .l02Screen()
        .task { await loadLive(reset: true) }
        .task { await loadChips() }
    }

    private func loadChips() async {
        guard let data = L02Live.data else { return }
        guard case .loaded(let entry) = await data.l02SearchEntry(), !Task.isCancelled else { return }
        let names = entry.categories.map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        // u3-allin15: the chip is an index; the server's row can land after a chip of the first page was picked, so
        // the picked category is found again by name (gone: 全部), never another category at the same place.
        let before: [String] = chipList.map { $0.zh }
        let picked: String = chip < before.count ? before[chip] : ""
        withAnimation(CheinMotion.push) {
            liveChips = names
            chip = L02TopicChips.index(of: picked, in: chipList.map { $0.zh })
        }
    }

    /// Live pull-to-refresh: the 更新中… pill while the first page is read again.
    private func refreshLive() async {
        guard L02Live.data != nil else { return }
        if current == "normal" || current == "offline" {
            withAnimation(CheinMotion.push) { liveState = "refreshing" }
        }
        await loadLive(reset: true)
        // loadLive skips while another page read is in flight; never leave the pill up.
        if liveState == "refreshing" {
            withAnimation(CheinMotion.push) { liveState = "normal" }
        }
    }

    /// `.subtitle`: 城市 · N 个主题 (the count once every page is in).
    /// Live: the feed is read without a city (`l02FeedPage` takes none), so the line names no city: `N 个主题` only.
    private var subtitle: String {
        if L02Live.data != nil {
            // LATE L02-2: after a failed next page the count is not the full one, so it is not shown.
            guard let rows = liveTopics, current != "loading", !liveMore, !liveMoreFailed else { return "" }
            return lang == .en ? (rows.count == 1 ? "1 theme" : "\(rows.count) themes") : "\(rows.count) 个主题"
        }
        let city = session.city.short(lang)
        guard current != "loading", !liveMore else { return city }
        return lang == .en ? "\(city) · " + L02Format.en(source.count, "theme") : "\(city) · \(source.count) 个主题"
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .l02Wrap()
                    .padding(.horizontal, L02TALayout.headSide)
                    .padding(.bottom, 18)
            }
            if current == "offline" {
                L02TAOfflineBanner()
                    .padding(.bottom, CheinRadius.s)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            chipRow
            Color.clear
                .frame(height: 12)
                .accessibilityHidden(true)
        }
    }

    private var chipRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(chipList.enumerated()), id: \.offset) { index, item in
                        L02TAPaperChip(title: item.text(lang), isOn: chip == index) {
                            guard chip != index else { return }
                            withAnimation(CheinMotion.push) { chip = index }
                        }
                        .id(index)
                    }
                }
                .padding(.horizontal, L02TALayout.headSide)
                .padding(.vertical, 2)
            }
            // The selected chip stays in view (a chip past the edge scrolls in when picked or when the row reloads).
            .onChange(of: chip) { _, index in
                withAnimation(CheinMotion.push) { proxy.scrollTo(index, anchor: .center) }
            }
            .onChange(of: chipList.count) { _, _ in
                proxy.scrollTo(chip, anchor: .center)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if current == "loading" {
            // Reference topic-list@loading (`A1.skel('rows', 5)` inside the `.a1-list` card): block + two lines per row.
            VStack(spacing: 0) {
                ForEach(0..<5, id: \.self) { i in
                    HStack(spacing: 14) {
                        G1CSkeletonBlock(height: 52, radius: 8, width: 52)
                        VStack(alignment: .leading, spacing: 8) {
                            G1CSkeletonBlock(height: 14, radius: 4, width: 150)
                            G1CSkeletonBlock(height: 11, radius: 4, width: 100)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 11)
                    .overlay(alignment: .bottom) {
                        if i < 4 { Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 66) }
                    }
                }
            }
            .padding(.horizontal, 12)
            .background(CheinColor.surface.opacity(0.5), in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, L02TALayout.paperSide)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载推荐主题", en: "Loading featured themes").text(lang)))
        } else if current == "error" {
            L02TARetryBox(title: CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load featured themes")) {
                if L02Live.data != nil {
                    Task { @MainActor in await loadLive(reset: true) }
                } else {
                    session.replaceState("normal")
                }
            }
        } else if current == "empty" {
            if L02Live.data != nil {
                // Live: the feed takes no city, so neither the city nor 切换城市 (it would change nothing here).
                L02TAStateBox(
                    symbol: L02TASymbol.route,
                    title: CheinCopy(zh: "还没有推荐主题", en: "No featured themes yet").text(lang)
                )
            } else {
                L02TAStateBox(
                    symbol: L02TASymbol.route,
                    title: CheinCopy(zh: "\(session.city.short(.zh))还没有推荐主题", en: "No featured themes in \(session.city.short(.en)) yet").text(lang),
                    actionTitle: L02Copy.switchCity.text(lang),
                    action: { citySheet = true }
                )
            }
        } else if showsList {
            listBody
        }
    }

    private var listBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            if current == "refreshing" {
                L02TARefreshPill(text: L02TACopy.updating.text(lang))
            }
            cards
                // The prototype redraws the list on every chip tap, so the cards fly in again.
                .id(chip)
            if liveMoreFailed {
                Button {
                    liveMoreFailed = false
                    liveMore = true
                    Task { @MainActor in await loadLive(reset: false) }
                } label: {
                    Text(L02TACopy.moreRetry.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, L02TALayout.endTop)
                .padding(.bottom, L02TALayout.endTop)
            } else {
                Text((liveMore ? L02Copy.loadingMore : L02TACopy.noMore).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .onAppear {
                        guard liveMore else { return }
                        Task { @MainActor in await loadLive(reset: false) }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, L02TALayout.endTop)
                    .padding(.bottom, L02TALayout.endTop)
            }
        }
    }

    @ViewBuilder
    private var cards: some View {
        if shown.isEmpty {
            L02TAStateBox(
                symbol: L02TASymbol.route,
                title: CheinCopy(zh: "这个分类还没有主题", en: "No themes in this category yet").text(lang)
            )
        } else {
            LazyVStack(spacing: 0) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, topic in
                    topicRow(topic, first: index == 0)
                        .l02TAFly(index: index, step: L02TAStagger.topic)
                }
            }
        }
    }

    /// `.a1-trow`: 16 pt gap, 12 / 20 padding, hairline from the text column (112 pt) to 20 pt short of the edge.
    private func topicRow(_ topic: L02Topic, first: Bool) -> some View {
        // Largest text: tag, place and price each on their own line under the title.
        let stacked = typeSize.isAccessibilitySize
        let price = Self.listPrice(topic, lang)
        let marks = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3)) : AnyLayout(HStackLayout(spacing: 10))
        return Button { session.open(CheinLink.to("topic-detail"), item: topic.id) } label: {
            HStack(alignment: .center, spacing: 16) {
                CheinPaperStamp(border: 6, hole: 2.8, pitch: 8) {
                    L02LivePicture(url: topic.cover, fallback: L02Pic.topic(topic.id), title: topic.title.text(lang))
                        .frame(width: 64, height: 80)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(topic.title.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    Text(topic.sub.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .padding(.top, 3)
                    marks {
                        topicTag(topic.tag.text(lang).isEmpty ? topic.meta.text(lang) : topic.tag.text(lang))
                        topicMark(topic.place.text(lang), size: .footnote)
                    }
                    .padding(.top, 6)
                    if stacked, let price {
                        priceText(price)
                            .padding(.top, 6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // `.a1-trow .pr`: ¥39 / 免费 (no 起 on this list); nothing when the server sent no price.
                if !stacked, let price { priceText(price) }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, L02TALayout.paperSide)
            .overlay(alignment: .top) {
                if !first {
                    Rectangle()
                        .fill(CheinPaper.line)
                        .frame(height: 0.5)
                        .padding(.leading, L02TALayout.paperSide + 76 + 16)
                        .padding(.trailing, L02TALayout.paperSide)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(L02TAPaperRowStyle())
        .accessibilityIdentifier("topic.card")
        // The row is one Button, so one VoiceOver element: title, line and the price only when there is one.
        .accessibilityLabel(Text(([topic.title.text(lang), topic.sub.text(lang)] + [Self.listPrice(topic, lang)].compactMap { $0 })
            .filter { !$0.isEmpty }
            .joined(separator: lang == .en ? ", " : "，")))
        .accessibilityHint(Text(CheinCopy(zh: "打开主题详情", en: "Opens theme details").text(lang)))
    }

    private func priceText(_ price: String) -> some View {
        Text(price)
            .font(.chein(.subhead, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(CheinPaper.ink)
            .multilineTextAlignment(.trailing)
            .lineLimit(1)
            .fixedSize()
    }

    /// ¥39 / 免费, or nil for a theme without a price (never ¥0 or 免费 for "unknown").
    static func listPrice(_ topic: L02Topic, _ lang: CheinLang) -> String? {
        if topic.unknownPrice || !CheinRoutePrice.shows(topic.price) { return nil }
        return topic.price == 0 ? L02Copy.free.text(lang) : "¥\(topic.price)"
    }

    /// The row's tag (自由探索 / 城市剧情): the approved picture shows the word with no dot in front, so it starts on
    /// the title's line; the same font and ink as `CheinPaperDot`'s word.
    @ViewBuilder private func topicTag(_ title: String) -> some View {
        if !title.trimmingCharacters(in: .whitespaces).isEmpty {
            Text(title)
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        }
    }

    @ViewBuilder private func topicMark(_ title: String, size: CheinTextStyle) -> some View {
        if !title.trimmingCharacters(in: .whitespaces).isEmpty {
            Text(title)
                .font(.chein(size))
                .foregroundStyle(CheinPaper.ink2)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        }
    }
}

/// `.chips button` on the 朱印 skin: 34 pt capsule, 14 pt sides, 500/14; selected is cream on ink.
private struct L02TAPaperChip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(isOn ? CheinPaper.onPrimary : CheinPaper.ink)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(minHeight: 34)
                .background(isOn ? CheinPaper.primary : CheinPaper.press, in: Capsule())
                .overlay { Capsule().strokeBorder(CheinPaper.line, lineWidth: isOn ? 0 : 0.5) }
                .padding(.vertical, (CheinHit.minimum - 34) / 2)
                .contentShape(Capsule())
        }
        .buttonStyle(L02PressStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `.a1-trow:active`: the row fills with the press tint while held.
private struct L02TAPaperRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinPaper.press : Color.clear)
    }
}

/// u3-allin15: the topic-list chip row is replaced by the server's categories while the page is open.
enum L02TopicChips {
    /// The index of the chip named `picked` in the new row; 全部 (0) when it is gone or none was picked.
    static func index(of picked: String, in names: [String]) -> Int {
        guard !picked.isEmpty, let found = names.firstIndex(of: picked) else { return 0 }
        return found
    }
}

/// u3-allin15: what a failed re-read of activity-list does with the rows on screen.
enum L02ActivityListReload {
    /// Rows read with the same sign-in stay; rows of another sign-in state (the 我的 tab would be someone else's)
    /// or no rows at all give the error with 重试.
    static func keepsRows(hasRows: Bool, signedIn: Bool, readWith: Bool) -> Bool {
        hasRows && signedIn == readWith
    }
}

// MARK: - activity-list (官方活动)
// proto: home-search/feed.js `activity-list` (EV, EMPTY, oe, evList) + 00-shared.js `.home-search-oe / -sum`.
// No `nav` on this page, so proto.js leads it with the large title 官方活动 and a plain back chevron.

struct L02ActivityList: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tab = 0
    @State private var query = ""
    @FocusState private var searching: Bool
    // Live data (nil: prototype sample data).
    @State private var liveState: String?
    @State private var liveEvents: [L02Event]?
    @State private var liveSignedIn = true
    @State private var liveMineFailed = false
    /// can-publish said yes: the live ⋯ menu offers 我发布的.
    @State private var liveCanPublish = false
    /// u3-allin15: only the newest read lands (a pull and the read after a sign-in change can overlap).
    @State private var liveTicket = 0

    private var current: String { liveState ?? state }

    /// MP activity/list: 邀约 once the list has loaded (`!loading && !curError`); 我发布的 only with `canPublish`.
    private var liveMenuShown: Bool { L02Live.data != nil && liveEvents != nil && liveState == "normal" }

    private func loadLive() async {
        guard let data = L02Live.data else { return }
        liveTicket += 1
        let ticket: Int = liveTicket
        if liveEvents == nil { liveState = "loading" }
        let result = await data.l02OfficialEvents()
        guard !Task.isCancelled, ticket == liveTicket else { return }
        withAnimation(CheinMotion.push) {
            switch result {
            case .loaded(let value):
                liveEvents = value.events.map { L02Live.event($0) }
                liveSignedIn = value.signedIn
                liveMineFailed = value.mineFailed
                liveCanPublish = value.canPublish
                liveState = "normal"
            case .empty:
                liveEvents = []
                liveSignedIn = data.l02SignedIn
                liveState = "normal"
            case .failed:
                if L02ActivityListReload.keepsRows(hasRows: !(liveEvents ?? []).isEmpty, signedIn: data.l02SignedIn, readWith: liveSignedIn) {
                    // A failed re-read keeps the list it has (as topic-list and search do) and says so once.
                    liveState = "normal"
                    session.say(L02SearchPull.failed, lang)
                } else {
                    liveState = "error"
                }
            case .loading:
                liveState = "loading"
            }
        }
    }

    /// Live pull-to-refresh: the 更新中… pill while the list is read again.
    private func refreshLive() async {
        guard L02Live.data != nil else { return }
        if current == "normal" {
            withAnimation(CheinMotion.push) { liveState = "refreshing" }
        }
        await loadLive()
        if liveState == "refreshing" {
            withAnimation(CheinMotion.push) { liveState = "normal" }
        }
    }

    /// Live: 我的 needs sign-in (P.ui.signedOut), as on the old official list.
    private var mineSignedOut: Bool { liveEvents != nil && tab == 3 && !liveSignedIn }

    private let tabs: [CheinCopy] = [
        .init(zh: "进行中", en: "In progress"),
        .init(zh: "即将上线", en: "Coming soon"),
        .init(zh: "已结束", en: "Ended"),
        .init(zh: "我的", en: "Mine")
    ]
    private let emptyTitles: [CheinCopy] = [
        .init(zh: "没有进行中的活动", en: "No events in progress"),
        .init(zh: "没有即将上线的活动", en: "No upcoming events"),
        .init(zh: "没有已结束的活动", en: "No ended events"),
        .init(zh: "还没有参与的活动", en: "No events joined yet")
    ]

    private var keyword: String { query.trimmingCharacters(in: .whitespaces) }

    /// The prototype binds the tabs and the search field only on the live list (normal / refreshing).
    /// In the other states the chips still toggle their selection, but the content below stays as rendered.
    private var bound: Bool { current == "normal" || current == "refreshing" }

    /// `sf.hidden = tab === 3` runs only in the bound states.
    /// A1 (zzz-a1-1219f.js): the search field stays above the segmented control on every tab.
    private var showsSearch: Bool { true }

    private var shown: [L02Event] {
        guard bound else { return [] }
        let kw = keyword
        return (liveEvents ?? L02Events.all).filter { event in
            let inTab = tab == 3 ? event.mine : event.tab == tab
            let blob = event.title.zh + event.title.en + event.sub.zh + event.sub.en + event.city.zh + event.city.en
            let hit = kw.isEmpty || blob.localizedCaseInsensitiveContains(kw)
            return inTab && hit
        }
    }

    var body: some View {
        L02TAPage(
            title: CheinCopy(zh: "官方活动", en: "Official events").text(lang),
            onBack: { session.pop() },
            showsTrailing: L02Live.data == nil || liveMenuShown,
            trailing: { moreMenu },
            content: {
                VStack(alignment: .leading, spacing: 0) {
                    if showsSearch {
                        searchField
                            .padding(.bottom, 14)
                            .transition(.opacity)
                    }
                    CheinPaperSegmented(tabs.map { $0.text(lang) }, selection: Binding(
                        get: { tab },
                        set: { index in
                            guard tab != index else { return }
                            if index == 3 { searching = false }
                            withAnimation(CheinMotion.push) { tab = index }
                        }
                    ))
                    .padding(.horizontal, L02TALayout.activitySide)
                    Color.clear
                        .frame(height: CheinSpace.titleToContent)
                        .accessibilityHidden(true)
                    content
                }
            }
        )
        .l02PaperScreen()
        .onAppear { if (state == "signed-out" || state == "denied") && L02Live.data == nil { tab = 3 } }
        .task { await loadLive() }
        // Back from 登录 (or after logging out elsewhere): `.task` does not run again, so read the list again
        // when the page shows and the sign-in state is no longer the one the list was read with.
        .onAppear {
            guard let data = L02Live.data, liveEvents != nil, data.l02SignedIn != liveSignedIn else { return }
            Task { @MainActor in await loadLive() }
        }
        .refreshable { await refreshLive() }
        .onChange(of: state) { _, next in
            tab = (next == "signed-out" || next == "denied") ? 3 : 0
            query = ""
        }
    }

    /// `.a1-searchf`: 40 pt warm field, 12 pt radius, magnifier + 活动名称或城市.
    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinPaper.ink3)
                .accessibilityHidden(true)
            TextField(text: $query, prompt: Text(CheinCopy(zh: "活动名称或城市", en: "Event name or city").text(lang)).foregroundColor(CheinPaper.ink3)) {
                Text(CheinCopy(zh: "搜索活动", en: "Search events").text(lang))
            }
            .font(.chein(.body))
            .foregroundStyle(CheinPaper.ink)
            .focused($searching)
            .submitLabel(.search)
            .autocorrectionDisabled()
            .onSubmit { searching = false }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 40)
        .background(CheinPaper.segTrack, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, L02TALayout.activitySide)
    }

    /// Toolbar ⋯ (`data-asheet` 我发布的 / 邀约). Live: both pages read the server; 我发布的 only when can-publish says yes.
    @ViewBuilder
    private var moreMenu: some View {
        if L02Live.data == nil || liveMenuShown {
            Menu {
                if L02Live.data == nil || liveCanPublish {
                    Button(CheinCopy(zh: "我发布的", en: "Published by me").text(lang)) { session.open("official-mine") }
                }
                Button(CheinCopy(zh: "邀约", en: "Invitations").text(lang)) { session.open("official-inbox") }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Circle())
            }
            .accessibilityLabel(Text(L02SNCopy.more.text(lang)))
        }
    }

    @ViewBuilder
    private var content: some View {
        if current == "loading" {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                manageRow(both: false)
                VStack(spacing: CheinRadius.s) {
                    ForEach(0..<2, id: \.self) { _ in
                        L02TASkeleton(height: L02TALayout.eventSkeleton)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载活动列表", en: "Loading the event list").text(lang)))
            }
        } else if current == "error" || (tab == 3 && liveMineFailed && !mineSignedOut) {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                manageRow(both: false)
            L02TARetryBox(title: CheinCopy(zh: "活动加载失败", en: "Couldn't load events")) {
                if L02Live.data != nil {
                    Task { @MainActor in await loadLive() }
                } else {
                    session.replaceState("normal")
                }
            }
            }
        } else if current == "empty" {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                manageRow(both: true)
                L02TAStateBox(symbol: "calendar", title: emptyTitles[0].text(lang))
            }
        } else if current == "denied" {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                manageRow(both: true)
                L02TAStateBox(
                    symbol: "lock.fill",
                    title: CheinCopy(zh: "当前身份不能查看这些活动", en: "This account cannot view these events").text(lang),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry").text(lang),
                    action: { session.replaceState("normal") }
                )
            }
        } else if current == "signed-out" || mineSignedOut {
            // `A1.signedOut({icon:'calendar', title:'登录后查看我的活动'})`: calendar glyph, no detail, 登录 pushes login.
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                manageRow(both: true)
                L02TAStateBox(
                    symbol: "calendar",
                    title: CheinCopy(zh: "登录后查看我的活动", en: "Sign in to view my events").text(lang),
                    actionTitle: L02Copy.login.text(lang),
                    action: { session.open(CheinLink.to("login")) }
                )
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                if current == "refreshing" {
                    L02TARefreshPill(text: L02TACopy.updating.text(lang))
                }
                eventList
                    // The prototype redraws on every tab tap and keystroke, so the cards rise again.
                    .id("\(tab)|\(keyword)")
            }
        }
    }

    /// `evList` manage row: loading and error show 我发布的; the live list, empty, denied and signed-out show both.
    private func manageRow(both: Bool) -> some View {
        // A1: 我发布的 / 邀约 moved into the toolbar ⋯ menu.
        EmptyView()
    }

    /// The publisher list, invites and host console have no live read, so a live list links to neither.
    @ViewBuilder
    private func manageLinks(both: Bool) -> some View {
        if L02Live.data == nil { sampleManageLinks(both: both) }
    }

    private func sampleManageLinks(both: Bool) -> some View {
        HStack(spacing: CheinRadius.s) {
            Button(CheinCopy(zh: "我发布的", en: "Mine").text(lang)) { session.open("official-mine") }
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
            if both {
                Button(CheinCopy(zh: "邀约", en: "Invite").text(lang)) { session.open("official-inbox") }
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .buttonStyle(.plain)
    }

    private var eventList: some View {
        let items = shown
        return VStack(alignment: .leading, spacing: 0) {
            if items.isEmpty {
                L02TAStateBox(
                    symbol: tab == 1 ? "clock" : "calendar",
                    title: keyword.isEmpty ? emptyTitles[tab].text(lang) : CheinCopy(zh: "没有找到相关活动", en: "No matching events found").text(lang),
                    detail: keyword.isEmpty ? nil : CheinCopy(zh: "换个关键词试试，当前：「\(keyword)」", en: "Try another keyword. Current: “\(keyword)”").text(lang)
                )
            } else {
                LazyVStack(spacing: 28) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, event in
                        eventCard(event)
                            .l02TAFly(index: index, step: L02TAStagger.event)
                    }
                }
                .padding(.horizontal, L02TALayout.activitySide)
                .padding(.bottom, CheinSpace.titleToContent)
            }
        }
    }

    /// `.a1-ev`: 180 pt cover (20 pt radius), title + status dot, date · 人参与, 全城点亮 meter.
    private func eventCard(_ event: L02Event) -> some View {
        Button {
            searching = false
            session.open(CheinLink.to("official-detail"), item: event.id)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                eventCover(event)
                eventBody(event)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.97))
        .accessibilityIdentifier("activity.card")
        .accessibilityLabel(Text(CheinCopy(zh: "查看活动 \(event.title.zh)", en: "View event \(event.title.en)").text(lang)))
        .accessibilityValue(Text("\(event.status.text(lang))\(lang == .en ? ", " : "，")\(meta(event))"))
    }

    private func eventCover(_ event: L02Event) -> some View {
        ZStack {
            CheinPaper.well
            if let url = event.cover {
                L02LivePicture(url: url, fallback: L02Pic.license)
            } else if event.hasCover, let cover = L02Pic.event(event.id) {
                CheinPicture(cover)
            } else {
                Image(systemName: L02TASymbol.route)
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 180, maxHeight: 180)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func eventBody(_ event: L02Event) -> some View {
        // u3-allin15: at the largest sizes the status goes under the title, so a long English title keeps the width.
        let head: AnyLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.xs))
        return VStack(alignment: .leading, spacing: 0) {
            head {
                Text(event.title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .multilineTextAlignment(.leading)
                    .l02Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
                CheinPaperDot(event.status.text(lang), tint: toneColor(event) ?? CheinPaper.ink3)
                    .fixedSize()
            }
            Text(meta(event))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .multilineTextAlignment(.leading)
                .l02Wrap()
                .padding(.top, 4)
            if let gap = event.gap {
                Text(gap.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.warn)
                    .l02Wrap()
                    .padding(.top, 4)
            }
            // `e.pct >= 0 && e.pct < 100`: no meter once the whole city is lit.
            if event.pct >= 0 && event.pct < 100 {
                HStack(spacing: 10) {
                    L02A1Meter(fraction: CGFloat(event.pct) / 100)
                    Text(CheinCopy(zh: "全城点亮 \(event.pct)%", en: "City lit \(event.pct)%").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                }
                .padding(.top, 12)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 14)
        .padding(.horizontal, 2)
    }

    /// `.chip` / `.chip.green` / `.chip.orange`: 12 pt medium, 3/9 padding, 16 % tint behind the tone colour.
    private func statusChip(_ event: L02Event) -> some View {
        let tone = toneColor(event)
        return HStack(spacing: CheinRadius.xs / 2) {
            if event.live {
                Image(systemName: "play.fill")
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
            Text(event.status.text(lang))
                .lineLimit(1)
        }
        .font(.chein(.caption, weight: .medium))
        .foregroundStyle(tone ?? CheinColor.textPrimary)
        .padding(.horizontal, L02TALayout.chipX)
        .padding(.vertical, L02TALayout.chipY)
        .background(tone.map { $0.opacity(0.16) } ?? CheinColor.textPrimary.opacity(0.12), in: Capsule())
        .fixedSize()
    }

    private func toneColor(_ event: L02Event) -> Color? {
        if event.tone == "success" { return CheinPaper.ok }
        if event.tone == "warning" { return CheinPaper.warn }
        return nil
    }

    private func summary(_ n: Int) -> String {
        let word = [
            CheinCopy(zh: "进行中", en: "ongoing"),
            CheinCopy(zh: "即将上线", en: "upcoming"),
            CheinCopy(zh: "已结束", en: "ended"),
            CheinCopy(zh: "我参与的", en: "joined")
        ][tab]
        return lang == .en
            ? "\(n) \(word.en) \(n == 1 ? "event" : "events")"
            : "共 \(n) 场\(word.zh)活动"
    }

    /// `.a1-ev .s`: dates · 人参与 (the city is in the search, not on the card); without a count only the dates
    /// (zzz-a1-1219f.js `e.n != null ? … : ''`).
    private func meta(_ event: L02Event) -> String {
        guard let count = event.people else { return event.time.text(lang) }
        let grouped = L02Format.count(count)
        let people = lang == .en ? "\(grouped) joined" : "\(grouped) 人参与"
        return "\(event.time.text(lang)) · \(people)"
    }
}

/// `.a1-ev .meter .bar`: 4 pt coral fill on a 12 % ink track.
fileprivate struct L02A1Meter: View {
    let fraction: CGFloat

    var body: some View {
        Capsule()
            .fill(CheinPaper.ink.opacity(0.12))
            .frame(height: 4)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(CheinPaper.hot)
                    .frame(maxWidth: .infinity)
                    .scaleEffect(x: max(0, min(1, fraction)), y: 1, anchor: .leading)
            }
            .clipShape(Capsule())
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

// MARK: - Shared helpers for these two pages

/// Measurements from proto.css / 00-shared.js, expressed in design tokens.
/// Prototype text inks on the elevated card: `--ink2` #C7C7C7 and `--ink3` #A8A8A8 over #F8F8F8 ink.
fileprivate enum L02TATone {
    static let ink2: Color = CheinColor.textPrimary.opacity(199.0 / 248.0)
    static let ink3: Color = CheinColor.textPrimary.opacity(168.0 / 248.0)
}

fileprivate enum L02TALayout {
    /// Direction A page margin (`.a1-trow` / `.subtitle` / `.chips`: 20 pt).
    static let paperSide: CGFloat = 20
    /// topic-list's 城市 · N 个主题 line and chips start on the large title's line: the approved final layer sets 16
    /// (`zzzzz-forms-1219g/00-kit.js` `--fk-m`); the rows keep their 20.
    static let headSide: CGFloat = CheinSpace.side
    /// activity-list: search field, segments and cards start on the large title's line (system bar, 16 pt), as the
    /// HTML puts `.a1-searchf`, the segments and `.a1-ev` on the title's margin (zzz-a1-1219f.js:73, :83).
    static let activitySide: CGFloat = CheinSpace.side
    /// `.subtitle { margin: -6px 16px 18px }` after the 24 pt `.lt` margin.
    static let subtitleGap: CGFloat = CheinSpace.titleToContent - CheinRadius.xs * 0.75
    /// `.chips { gap: 10px; padding: 6px 16px }`.
    static let chipGap: CGFloat = CheinSpace.cardGap * 0.625
    static let chipPad: CGFloat = CheinSpace.cardGap * 0.375
    /// `.k` / `.chip` padding 3 × 9.
    static let chipX: CGFloat = CheinSpace.cardGap * 0.5625
    static let chipY: CGFloat = CheinSpace.cardGap * 0.1875
    /// Card body side and bottom padding (14) and the event-card gap.
    static let bodyX: CGFloat = CheinSpace.side * 0.875
    static let subTop: CGFloat = CheinRadius.xs / 4
    static let tagGap: CGFloat = CheinRadius.xs * 0.75
    /// `.tcard .md` 150, `.oe .cv` 172.
    static let topicMedia: CGFloat = CheinSpace.sectionTop * 5
    static let eventCover: CGFloat = CheinSpace.cta * 3 + CheinSpace.side
    /// Loading skeletons: 240 (topics) and 250 (events), 16 pt radius.
    static let topicSkeleton: CGFloat = CheinSpace.titleToContent * 10
    static let eventSkeleton: CGFloat = CheinSpace.titleToContent * 10 + CheinRadius.xs * 1.25
    /// `.end { padding-top: 20px; padding-bottom: 20px }`.
    static let endTop: CGFloat = CheinSpace.side + CheinRadius.xs / 2
    /// `.state-box .ico` 56 pt disc.
    static let iconDisc: CGFloat = CheinSpace.cta + CheinRadius.xs / 2
}

/// This page's own words (zzz-a1-1219f.js `topic-list` / `activity-list`); L02Copy.noMoreDot stays for the other pages.
fileprivate enum L02TACopy {
    /// `.a1-upd`: 更新中… (both lists).
    static let updating = CheinCopy(zh: "更新中…", en: "Updating…")
    /// `.a1-endrow`: 没有更多了.
    static let noMore = CheinCopy(zh: "没有更多了", en: "No more")
    static let moreRetry = CheinCopy(zh: "更多主题加载失败，点按重试", en: "Couldn't load more themes. Tap to retry")
}

fileprivate enum L02TASymbol {
    /// The prototype's `route` glyph.
    static let route = "point.topleft.down.curvedto.point.bottomright.up"
}

/// Prototype stagger: topic cards `i * 40ms`, event cards `i * 50ms` (feed.js `animation-delay`).
fileprivate enum L02TAStagger {
    static let topic: Double = 0.04
    static let event: Double = 0.05
}

/// Pushed-page scaffold for both lists: the title on the system bar, the glass trailing buttons in its toolbar.
fileprivate struct L02TAPage<Trailing: View, Content: View>: View {
    let title: String
    let onBack: () -> Void
    /// topic-list's search / map bring their own disc; activity-list's ⋯ keeps the bar's glass.
    var ownGlass = false
    /// False when the page has no trailing action right now: the bar then draws no empty disc.
    var showsTrailing = true
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            content()
                .padding(.bottom, CheinSpace.sectionTop)
        }
        .scrollDismissesKeyboard(.interactively)
        .l02SNBar(title, ownGlass: ownGlass, showsTrailing: showsTrailing, onBack: onBack, trailing: trailing)
    }
}

/// `.glass-btn`: 44 pt glass circle, presses to 0.9.
fileprivate struct L02TAGlassButton: View {
    let system: String
    let label: CheinCopy
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceTransparency) private var solid
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background {
                    if solid {
                        Circle().fill(CheinColor.surface)
                    } else {
                        Circle().fill(.ultraThinMaterial)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(L02PressStyle(scale: 0.9))
        #if os(iOS)
        .accessibilityShowsLargeContentViewer()
        #endif
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `P.ui.offline()`: red `.banner.err` with the wifi-off glyph.
fileprivate struct L02TAOfflineBanner: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash")
                .font(.chein(.footnote, weight: .semibold))
                .accessibilityHidden(true)
            Text(L02Copy.offline.text(lang))
                .font(.chein(.footnote))
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, L02TALayout.bodyX)
        .frame(minHeight: 43)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }
}

/// `.home-search-refresh`: a small centred pill with a spinning ring, 4 pt above and 10 pt below.
fileprivate struct L02TARefreshPill: View {
    let text: String

    var body: some View {
        HStack(spacing: L02TALayout.tagGap) {
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                let turn = t.truncatingRemainder(dividingBy: 0.8) / 0.8
                Circle()
                    .trim(from: 0, to: 0.75)
                    .stroke(CheinColor.textSecondary, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: CheinRadius.xs + 2, height: CheinRadius.xs + 2)
                    .rotationEffect(.degrees(turn * 360))
            }
            .accessibilityHidden(true)
            Text(text)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, L02TALayout.subTop * 2.5)
        .background(CheinColor.surface, in: Capsule())
        .frame(maxWidth: .infinity)
        .padding(.top, CheinRadius.xs / 2)
        .padding(.bottom, L02TALayout.chipGap)
        .accessibilityElement(children: .combine)
    }
}

/// `.home-search-fly` / `.home-search-oe`: rise 18 pt + fade in on the spring, staggered by index.
fileprivate struct L02TAFly: ViewModifier {
    let index: Int
    let step: Double
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var settled = false

    func body(content: Content) -> some View {
        content
            .opacity(settled ? 1 : 0)
            .offset(y: settled || still ? 0 : CheinSpace.side + CheinRadius.xs / 4)
            .onAppear {
                withAnimation(CheinMotion.push.delay(Double(index) * step)) { settled = true }
            }
    }
}

fileprivate extension View {
    func l02TAFly(index: Int, step: Double) -> some View {
        modifier(L02TAFly(index: index, step: step))
    }
}

/// `.sk`: 5 % white block with a 10 % sweep (1.2 s loop) that only fades in after 0.3 s (`skIn .2s .3s`),
/// so a fast load never flashes the skeleton.
fileprivate struct L02TASkeleton: View {
    let height: CGFloat
    @State private var visible = false

    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let phase = CGFloat(t.truncatingRemainder(dividingBy: 1.2) / 1.2)
            CheinRadius.continuous(CheinRadius.m)
                .fill(CheinColor.textPrimary.opacity(0.05))
                .overlay {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [CheinColor.textPrimary.opacity(0), CheinColor.textPrimary.opacity(0.05), CheinColor.textPrimary.opacity(0)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width / 2)
                        .offset(x: -geo.size.width / 2 + phase * geo.size.width * 1.5)
                    }
                }
                .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
        .opacity(visible ? 1 : 0)
        .onAppear { withAnimation(CheinMotion.glass.delay(0.3)) { visible = true } }
        .accessibilityHidden(true)
    }
}

/// `P.ui.empty / error / signedOut` stateBox: centred card with a 0.5 pt hairline, 56 pt icon disc,
/// 20 pt bold title, 15 pt grey detail and an auto-width white pill.
fileprivate struct L02TAStateBox: View {
    let symbol: String
    let title: String
    var detail: String? = nil
    var actionTitle: String? = nil
    var busy = false
    var action: (() -> Void)? = nil

    /// `.a1-cuv` (core/a1-skin-1219f.js): ink3 symbol, 20 pt title, 15 pt detail, small primary capsule.
    var body: some View {
        G1CUnavailable(symbol: symbol, title: title, detail: detail, actionTitle: actionTitle, busy: busy, action: action)
    }
}

/// `P.ui.error`: warn glyph, 网络开小差了 detail, 重试 goes busy (spinner) for 900 ms, then the page reloads
/// (proto.js `busy-then`). No success haptic: the box does not know whether the reload worked.
fileprivate struct L02TARetryBox: View {
    let title: CheinCopy
    let reload: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var busy = false

    var body: some View {
        L02TAStateBox(
            symbol: "wifi.slash",
            title: title.text(lang),
            detail: CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again").text(lang),
            actionTitle: L02Copy.retry.text(lang),
            busy: busy,
            action: retry
        )
        .accessibilityValue(Text(busy ? CheinCopy(zh: "正在重试", en: "Retrying").text(lang) : ""))
    }

    private func retry() {
        guard !busy else { return }
        withAnimation(CheinMotion.press) { busy = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            withAnimation(CheinMotion.push) { reload() }
        }
    }
}

/// `.pg .b i`: the 4 pt city-lit bar grows from zero when the card appears (`growx 1s`).
fileprivate struct L02TAGrowBar: View {
    let fraction: CGFloat
    @State private var grown = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.textPrimary.opacity(0.12))
                Capsule()
                    .fill(CheinColor.success)
                    .frame(width: geo.size.width * (grown ? min(max(fraction, 0), 1) : 0))
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinRadius.xs / 2, maxHeight: CheinRadius.xs / 2)
        .accessibilityHidden(true)
        .onAppear { withAnimation(CheinMotion.push.speed(0.4)) { grown = true } }
    }
}

#Preview("topic-list · parity 1220") {
    L02DiscoverScreen(pageID: "topic-list")
        .preferredColorScheme(.dark)
}
