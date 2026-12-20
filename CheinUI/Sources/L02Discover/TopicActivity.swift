import SwiftUI
import CheinDesign
import CheinAssets

// MARK: - topic-list (推荐主题 · 全部)
// proto/integrated-1218 home-search/zzz-a1-1219f.js `topic-list` (Direction A 朱印, ref handoff/parity-ref-1220/topic-list.png):
// large title, `城市 · N 个主题`, filter chips, then `.a1-trow` rows — 76×92 stamp, title / sub / tag · 区, price.

struct L02TopicList: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var chip = 0
    @State private var citySheet = false
    // Live data (nil: prototype sample data).
    @State private var liveState: String?
    @State private var liveTopics: [L02Topic]?
    @State private var liveNext = 1
    @State private var liveMore = false
    @State private var liveBusy = false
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
                liveState = (liveTopics ?? []).isEmpty ? "empty" : "normal"
            case .empty:
                if reset { liveTopics = []; liveState = "empty" }
                liveMore = false
            case .failed(let message):
                // A failed pull-to-refresh keeps the rows on screen under the offline banner (topic-list `offline`).
                if message == L02LiveUnavailable {
                    liveState = "unavailable"
                } else if reset, let rows = liveTopics, !rows.isEmpty {
                    liveState = "offline"
                } else if reset || liveTopics == nil {
                    liveState = "error"
                }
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
        withAnimation(CheinMotion.push) { liveChips = names }
    }

    /// Live pull-to-refresh: the 正在更新推荐主题… pill while the first page is read again.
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
    private var subtitle: String {
        let city = session.city.short(lang)
        guard current != "loading", !liveMore else { return city }
        return lang == .en ? "\(city) · \(source.count) themes" : "\(city) · \(source.count) 个主题"
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(subtitle)
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .l02Wrap()
                .padding(.horizontal, L02TALayout.paperSide)
                .padding(.bottom, 18)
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
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(chipList.enumerated()), id: \.offset) { index, item in
                    L02TAPaperChip(title: item.text(lang), isOn: chip == index) {
                        guard chip != index else { return }
                        withAnimation(CheinMotion.push) { chip = index }
                    }
                }
            }
            .padding(.horizontal, L02TALayout.paperSide)
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private var content: some View {
        if current == "loading" {
            VStack(spacing: CheinRadius.s) {
                ForEach(0..<3, id: \.self) { _ in
                    L02TASkeleton(height: L02TALayout.topicSkeleton)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载推荐主题", en: "Loading featured themes").text(lang)))
        } else if current == "unavailable" {
            CheinUnavailable()
        } else if current == "error" {
            L02TARetryBox(title: CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load recommended themes")) {
                if L02Live.data != nil {
                    Task { @MainActor in await loadLive(reset: true) }
                } else {
                    session.replaceState("normal")
                }
            }
        } else if current == "empty" {
            L02TAStateBox(
                symbol: L02TASymbol.route,
                title: CheinCopy(zh: "暂时没有主题", en: "No themes right now").text(lang),
                detail: CheinCopy(zh: "这个城市还没有推荐主题，换个城市看看", en: "No recommended themes in this city yet. Try another city").text(lang),
                actionTitle: L02Copy.switchCity.text(lang),
                action: { citySheet = true }
            )
        } else if showsList {
            listBody
        }
    }

    private var listBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            if current == "refreshing" {
                L02TARefreshPill(text: CheinCopy(zh: "正在更新推荐主题…", en: "Updating recommended themes…").text(lang))
            }
            cards
                // The prototype redraws the list on every chip tap, so the cards fly in again.
                .id(chip)
            Text((liveMore ? L02Copy.loadingMore : L02Copy.noMoreDot).text(lang))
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

    @ViewBuilder
    private var cards: some View {
        if shown.isEmpty {
            L02TAStateBox(
                symbol: L02TASymbol.route,
                title: CheinCopy(zh: "这个分类还没有主题", en: "No themes in this category yet").text(lang),
                detail: lang == .en ? "No themes under “\(chipList[min(chip, chipList.count - 1)].en)” yet" : "「\(chipList[min(chip, chipList.count - 1)].zh)」下还没有主题"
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
        Button { session.open(CheinLink.to("topic-detail"), item: topic.id) } label: {
            HStack(alignment: .center, spacing: 16) {
                CheinPaperStamp(border: 6, hole: 2.8, pitch: 8) {
                    L02LivePicture(url: topic.cover, fallback: L02Pic.topic(topic.id))
                        .frame(width: 64, height: 80)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(topic.title.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .lineLimit(2)
                    Text(topic.sub.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineLimit(1)
                        .padding(.top, 3)
                    HStack(spacing: 10) {
                        topicMark(topic.tag.text(lang).isEmpty ? topic.meta.text(lang) : topic.tag.text(lang), size: .subhead)
                        topicMark(topic.place.text(lang), size: .footnote)
                    }
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(topic.priceText(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(1)
                    .fixedSize()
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
        .accessibilityLabel(Text("\(topic.title.text(lang))，\(topic.sub.text(lang))，\(topic.priceText(lang))"))
        .accessibilityHint(Text(CheinCopy(zh: "打开主题详情", en: "Opens theme details").text(lang)))
    }

    @ViewBuilder private func topicMark(_ title: String, size: CheinTextStyle) -> some View {
        if !title.trimmingCharacters(in: .whitespaces).isEmpty {
            Text(title)
                .font(.chein(size))
                .foregroundStyle(CheinPaper.ink2)
                .lineLimit(1)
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

// MARK: - activity-list (官方活动)
// proto: home-search/feed.js `activity-list` (EV, EMPTY, oe, evList) + 00-shared.js `.home-search-oe / -sum`.
// No `nav` on this page, so proto.js leads it with the large title 官方活动 and a plain back chevron.

struct L02ActivityList: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var tab = 0
    @State private var query = ""
    @FocusState private var searching: Bool
    // Live data (nil: prototype sample data).
    @State private var liveState: String?
    @State private var liveEvents: [L02Event]?
    @State private var liveSignedIn = true
    @State private var liveMineFailed = false

    private var current: String { liveState ?? state }

    private func loadLive() async {
        guard let data = L02Live.data else { return }
        if liveEvents == nil { liveState = "loading" }
        let result = await data.l02OfficialEvents()
        guard !Task.isCancelled else { return }
        withAnimation(CheinMotion.push) {
            switch result {
            case .loaded(let value):
                liveEvents = value.events.map { L02Live.event($0) }
                liveSignedIn = value.signedIn
                liveMineFailed = value.mineFailed
                liveState = "normal"
            case .empty:
                liveEvents = []
                liveSignedIn = data.l02SignedIn
                liveState = "normal"
            case .failed(let message):
                liveState = message == L02LiveUnavailable ? "unavailable" : "error"
            case .loading:
                liveState = "loading"
            }
        }
    }

    /// Live pull-to-refresh: the 正在更新活动列表… pill while the list is read again.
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
        .init(zh: "暂无进行中的活动", en: "No events in progress"),
        .init(zh: "暂无即将上线的活动", en: "No upcoming events"),
        .init(zh: "暂无已结束的活动", en: "No ended events"),
        .init(zh: "还没有参与的活动", en: "No events joined yet")
    ]

    private var keyword: String { query.trimmingCharacters(in: .whitespaces) }

    /// The prototype binds the tabs and the search field only on the live list (normal / refreshing).
    /// In the other states the chips still toggle their selection, but the content below stays as rendered.
    private var bound: Bool { current == "normal" || current == "refreshing" }

    /// `sf.hidden = tab === 3` runs only in the bound states.
    private var showsSearch: Bool { bound ? tab != 3 : true }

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
            trailing: { EmptyView() },
            content: {
                VStack(alignment: .leading, spacing: 0) {
                    if showsSearch {
                        searchField
                            .padding(.bottom, L02TALayout.chipGap)
                            .transition(.opacity)
                    }
                    tabRow
                    Color.clear
                        .frame(height: L02TALayout.chipGap)
                        .accessibilityHidden(true)
                    content
                }
            }
        )
        .padding(.top, -CheinRadius.s)
        .background(CheinAmbientGround().ignoresSafeArea())
        .l02Screen()
        .onAppear { if (state == "signed-out" || state == "denied") && L02Live.data == nil { tab = 3 } }
        .task { await loadLive() }
        .refreshable { await refreshLive() }
        .onChange(of: state) { _, next in
            tab = (next == "signed-out" || next == "denied") ? 3 : 0
            query = ""
        }
    }

    /// `.searchf`: 48 pt, 22 pt radius, grey fill, 16 pt glyph, 15 pt text.
    private var searchField: some View {
        HStack(spacing: L02TALayout.tagGap) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            TextField(CheinCopy(zh: "搜索活动名称或城市", en: "Search event name or city").text(lang), text: $query)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .focused($searching)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit { searching = false }
                .accessibilityLabel(Text(CheinCopy(zh: "搜索活动", en: "Search events").text(lang)))
        }
        .padding(.horizontal, L02TALayout.chipGap)
        .frame(minHeight: CheinHit.minimum + CheinRadius.xs / 2)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
        .contentShape(CheinRadius.continuous(CheinRadius.card))
        .onTapGesture { searching = true }
        .padding(.horizontal, CheinSpace.side)
    }

    private var tabRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: L02TALayout.chipGap) {
                ForEach(Array(tabs.enumerated()), id: \.offset) { index, item in
                    L02ChipButton(title: item.text(lang), isOn: tab == index) {
                        guard tab != index else { return }
                        if index == 3 { searching = false }
                        withAnimation(CheinMotion.push) { tab = index }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, L02TALayout.chipPad - 4)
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
        } else if current == "unavailable" {
            CheinUnavailable()
        } else if current == "error" || (tab == 3 && liveMineFailed && !mineSignedOut) {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                manageRow(both: false)
            L02TARetryBox(title: CheinCopy(zh: "活动列表没能打开", en: "Couldn't open the event list")) {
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
            // P.ui.signedOut: person glyph, 登录 pushes login.
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                manageRow(both: true)
                L02TAStateBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后查看我的活动", en: "Log in to view my events").text(lang),
                    detail: CheinCopy(zh: "你参与过的官方活动会出现在这里", en: "Official events you've joined will show here").text(lang),
                    actionTitle: L02Copy.login.text(lang),
                    action: { session.open(CheinLink.to("login")) }
                )
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                if current == "refreshing" {
                    L02TARefreshPill(text: CheinCopy(zh: "正在更新活动列表…", en: "Updating event list…").text(lang))
                }
                eventList
                    // The prototype redraws on every tab tap and keystroke, so the cards rise again.
                    .id("\(tab)|\(keyword)")
            }
        }
    }

    /// `evList` manage row: loading and error show 我发布的; the live list, empty, denied and signed-out show both.
    private func manageRow(both: Bool) -> some View {
        HStack {
            Spacer(minLength: 0)
            manageLinks(both: both)
        }
        .padding(.horizontal, CheinSpace.side)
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
            // `.sum`: margin 4 16 12, 13 pt tertiary; the row keeps its height when there is nothing to count.
            HStack(spacing: CheinRadius.s) {
                Text(items.isEmpty ? " " : summary(items.count))
                    .font(.chein(.footnote))
                    .foregroundStyle(L02TATone.ink3)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: 19, alignment: .leading)
                    .accessibilityHidden(items.isEmpty)
                manageLinks(both: true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs / 2)
            .padding(.bottom, CheinRadius.s)
            if items.isEmpty {
                L02TAStateBox(
                    symbol: tab == 1 ? "clock" : "calendar",
                    title: keyword.isEmpty ? emptyTitles[tab].text(lang) : CheinCopy(zh: "没有找到相关活动", en: "No matching events found").text(lang),
                    detail: keyword.isEmpty ? nil : CheinCopy(zh: "换个关键词试试，当前：「\(keyword)」", en: "Try another keyword. Current: “\(keyword)”").text(lang)
                )
            } else {
                VStack(spacing: L02TALayout.bodyX) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, event in
                        eventCard(event)
                            .l02TAFly(index: index, step: L02TAStagger.event)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, L02TALayout.bodyX)
            }
        }
    }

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
            .background(CheinColor.surface)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L02PressStyle(scale: 0.97))
        .accessibilityIdentifier("activity.card")
        .accessibilityLabel(Text(CheinCopy(zh: "查看活动 \(event.title.zh)", en: "View event \(event.title.en)").text(lang)))
    }

    /// `.oe .cv`: 172 pt cover from the event's own `img`; without one, a raised plate with the 40 pt route glyph.
    private func eventCover(_ event: L02Event) -> some View {
        ZStack {
            CheinColor.secondaryFill
            if let url = event.cover {
                L02LivePicture(url: url, fallback: L02Pic.license)
            } else if event.hasCover, let cover = L02Pic.event(event.id) {
                CheinPicture(cover)
            } else {
                Image(systemName: L02TASymbol.route)
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityLabel(Text(CheinCopy(zh: "\(event.title.zh) 暂无封面", en: "\(event.title.en), no cover").text(lang)))
            }
        }
        .frame(maxWidth: .infinity, minHeight: L02TALayout.eventCover, maxHeight: L02TALayout.eventCover)
        .clipped()
    }

    private func eventBody(_ event: L02Event) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: CheinSpace.cardGap / 2) {
                Text(event.title.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .l02Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
                statusChip(event)
            }
            Text(event.sub.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(L02TATone.ink2)
                .multilineTextAlignment(.leading)
                .l02Wrap()
                .padding(.top, L02TALayout.subTop * 2)
            if let gap = event.gap {
                Text(gap.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.warning)
                    .l02Wrap()
                    .padding(.top, L02TALayout.tagGap)
            }
            Text(meta(event))
                .font(.chein(.caption))
                .foregroundStyle(L02TATone.ink3)
                .multilineTextAlignment(.leading)
                .l02Wrap()
                .padding(.top, CheinRadius.s)
            if event.pct >= 0 {
                HStack(spacing: CheinRadius.xs) {
                    L02TAGrowBar(fraction: CGFloat(event.pct) / 100)
                    Text(CheinCopy(zh: "全城已点亮 \(event.pct)%", en: "Whole city lit \(event.pct)%").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(1)
                        .fixedSize()
                }
                .padding(.top, CheinRadius.xs)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, CheinRadius.s)
        .padding(.horizontal, L02TALayout.bodyX)
        .padding(.bottom, L02TALayout.bodyX)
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
        if event.tone == "success" { return CheinColor.success }
        if event.tone == "warning" { return CheinColor.warning }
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

    private func meta(_ event: L02Event) -> String {
        let people: String
        if let count = event.people {
            let grouped = L02Format.count(count)
            people = lang == .en ? "\(grouped) joined" : "\(grouped) 人参与"
        } else {
            people = lang == .en ? "— joined" : "—参与"
        }
        return "\(event.time.text(lang)) · \(event.city.text(lang)) · \(people)"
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
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            content()
                .padding(.bottom, CheinSpace.sectionTop)
        }
        .scrollDismissesKeyboard(.interactively)
        .l02SNBar(title, onBack: onBack, trailing: trailing)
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

    var body: some View {
        VStack(spacing: L02TALayout.bodyX) {
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: L02TALayout.iconDisc, height: L02TALayout.iconDisc)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .l02Wrap()
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .l02Wrap()
            }
            if let actionTitle, let action {
                pill(actionTitle, action: action)
                    .padding(.top, L02TALayout.chipGap)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.sectionTop + 2)
        .padding(.horizontal, L02TALayout.bodyX + CheinRadius.xs)
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5)
        }
        .padding(.vertical, CheinSpace.sectionTop - 2)
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
    }

    private func pill(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Text(label)
                    .font(.chein(.body, weight: .semibold))
                    .lineLimit(1)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                }
            }
            .foregroundStyle(CheinColor.primaryText)
            .padding(.horizontal, L02TALayout.bodyX + CheinRadius.xs)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.primaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L02PressStyle(scale: 0.98))
        .allowsHitTesting(!busy)
        .accessibilityLabel(Text(label))
    }
}

/// `P.ui.error`: warn glyph, 网络开小差了 detail, 重试 goes busy (spinner) for 900 ms, then the page reloads
/// with a success haptic (proto.js `busy-then`).
fileprivate struct L02TARetryBox: View {
    let title: CheinCopy
    let reload: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var busy = false
    @State private var done = 0

    var body: some View {
        L02TAStateBox(
            symbol: "exclamationmark.triangle",
            title: title.text(lang),
            detail: L02Copy.net.text(lang),
            actionTitle: L02Copy.retry.text(lang),
            busy: busy,
            action: retry
        )
        .cheinHaptic(.success, trigger: done)
        .accessibilityValue(Text(busy ? CheinCopy(zh: "正在重试", en: "Retrying").text(lang) : ""))
    }

    private func retry() {
        guard !busy else { return }
        withAnimation(CheinMotion.press) { busy = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            done += 1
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
