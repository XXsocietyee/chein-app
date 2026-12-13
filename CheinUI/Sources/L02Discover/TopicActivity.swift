import SwiftUI
import CheinDesign
import CheinAssets

// MARK: - topic-list (推荐主题 · 全部)
// proto: home-search/feed.js `topic-list` + 00-shared.js `.home-search-tcard / -rlist / -fly / -refresh / -end`.

struct L02TopicList: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var chip = 0
    @State private var citySheet = false

    private let chips: [CheinCopy] = [
        .init(zh: "全部", en: "All"),
        .init(zh: "自由探索", en: "Free Explore"),
        .init(zh: "城市剧情", en: "City story"),
        .init(zh: "玩法", en: "Games")
    ]

    /// The list is filtered by chip index (labels are translated in English), like the prototype's bind.
    private var shown: [L02Topic] {
        let tag = chips[chip].zh
        if tag == "全部" { return L02Topics.all }
        return L02Topics.all.filter { $0.tag.zh == tag }
    }

    private var showsList: Bool {
        state == "normal" || state == "refreshing" || state == "offline"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                navBar
                head
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .scrollDismissesKeyboard(.interactively)
        .overlay {
            if citySheet {
                L02MCCitySheet(onClose: { citySheet = false })
            }
        }
        .l02Screen()
    }

    private var navBar: some View {
        HStack(spacing: 0) {
            CheinBackButton { session.pop() }
            Spacer(minLength: 0)
            L02IconButton(system: "magnifyingglass", label: L02Copy.search) { session.open(CheinLink.to("search")) }
            L02IconButton(system: "map", label: CheinCopy(zh: "地图", en: "Map")) { session.open(CheinLink.to("search-map")) }
        }
        .padding(.horizontal, CheinSpace.side / 2)
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            L02LargeTitle(
                title: CheinCopy(zh: "推荐主题", en: "Featured themes").text(lang),
                subtitle: "EDITOR'S PICKS · \(session.city.short(lang))"
            )
            if state == "offline" {
                L02Banner(text: L02Copy.offline.text(lang))
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            chipRow
        }
        .padding(.bottom, CheinRadius.s)
    }

    private var chipRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.cardGap / 2) {
                ForEach(Array(chips.enumerated()), id: \.offset) { index, item in
                    L02ChipButton(title: item.text(lang), isOn: chip == index) {
                        guard chip != index else { return }
                        withAnimation(CheinMotion.push) { chip = index }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.cardGap / 4)
        }
    }

    @ViewBuilder
    private var content: some View {
        if state == "loading" {
            VStack(spacing: CheinRadius.s) {
                ForEach(0..<3, id: \.self) { _ in
                    L02TASkeleton(height: CheinSpace.rowHeight * 3.9)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载推荐主题", en: "Loading featured themes").text(lang)))
        } else if state == "error" {
            L02TARetryBox(title: CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load recommended themes")) {
                session.replaceState("normal")
            }
        } else if state == "empty" {
            L02StateBox(
                title: CheinCopy(zh: "暂时没有主题", en: "No themes right now").text(lang),
                detail: CheinCopy(zh: "这个城市还没有推荐主题，换个城市看看", en: "No recommended themes in this city yet. Try another city").text(lang),
                symbol: "point.topleft.down.curvedto.point.bottomright.up",
                action: { citySheet = true },
                actionTitle: L02Copy.switchCity.text(lang)
            )
        } else if showsList {
            listBody
        }
    }

    private var listBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            if state == "refreshing" {
                L02RefreshPill(text: CheinCopy(zh: "正在更新推荐主题…", en: "Updating recommended themes…").text(lang))
                    .padding(.bottom, CheinSpace.cardGap / 2)
            }
            cards
                // The prototype redraws the list on every chip tap, so the cards fly in again.
                .id(chip)
            Text(L02Copy.noMoreDot.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinSpace.side + CheinSpace.cardGap / 4)
                .padding(.bottom, CheinSpace.side)
        }
    }

    @ViewBuilder
    private var cards: some View {
        if shown.isEmpty {
            L02StateBox(
                title: CheinCopy(zh: "暂时没有主题", en: "No themes right now").text(lang),
                detail: lang == .en ? "No themes under “\(chips[chip].en)” yet" : "「\(chips[chip].zh)」下还没有主题",
                symbol: "point.topleft.down.curvedto.point.bottomright.up",
                action: nil,
                actionTitle: nil
            )
        } else {
            VStack(spacing: CheinRadius.s) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, topic in
                    topicCard(topic)
                        .l02TAFly(index: index, step: L02TAStagger.topic)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.cardGap / 4)
        }
    }

    private func topicCard(_ topic: L02Topic) -> some View {
        Button { session.open(CheinLink.to("topic-detail"), item: topic.id) } label: {
            VStack(alignment: .leading, spacing: 0) {
                topicMedia(topic)
                topicBody(topic)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L02PressStyle(scale: 0.97))
        .accessibilityLabel(Text("\(topic.title.text(lang))，\(topic.sub.text(lang))，\(topic.priceText(lang))"))
        .accessibilityHint(Text(CheinCopy(zh: "打开主题详情", en: "Opens theme details").text(lang)))
    }

    private func topicMedia(_ topic: L02Topic) -> some View {
        ZStack(alignment: .topLeading) {
            CheinColor.secondaryFill
            CheinPicture(L02Pic.topic(topic.id))
            Text(topic.tag.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, CheinSpace.cardGap / 2)
                .padding(.vertical, CheinSpace.cardGap / 8)
                .background(CheinColor.ground.opacity(0.55), in: CheinRadius.continuous(CheinRadius.xs))
                .padding(CheinRadius.s)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2.4, maxHeight: CheinSpace.rowHeight * 2.4)
        .clipped()
    }

    private func topicBody(_ topic: L02Topic) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 8) {
            Text(topic.title.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.leading)
                .l02Wrap()
            Text(topic.sub.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.leading)
                .l02Wrap()
            HStack(alignment: .center, spacing: CheinSpace.cardGap / 2) {
                HStack(spacing: CheinSpace.cardGap * 0.375) {
                    topicMark(topic.meta.text(lang))
                    topicMark(topic.place.text(lang))
                }
                Spacer(minLength: CheinSpace.cardGap / 2)
                Text(topic.priceText(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
            }
            .padding(.top, CheinSpace.cardGap / 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, CheinRadius.s)
        .padding(.horizontal, CheinSpace.side * 0.875)
        .padding(.bottom, CheinSpace.side * 0.875)
    }

    private func topicMark(_ title: String) -> some View {
        Text(title)
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textSecondary)
            .lineLimit(1)
            .padding(.horizontal, CheinSpace.cardGap / 2)
            .padding(.vertical, CheinSpace.cardGap / 8)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
    }
}

// MARK: - activity-list (官方活动)
// proto: home-search/feed.js `activity-list` (EV, EMPTY, oe, evList) + 00-shared.js `.home-search-oe / -sum`.

struct L02ActivityList: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var tab = 0
    @State private var query = ""
    @FocusState private var searching: Bool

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

    /// The prototype hides the search field only when 我的 is picked on the live list.
    private var showsSearch: Bool {
        if state == "normal" || state == "refreshing" { return tab != 3 }
        return true
    }

    private var listsEvents: Bool {
        state == "normal" || state == "refreshing" || (state == "signed-out" && tab != 3)
    }

    private var shown: [L02Event] {
        guard listsEvents else { return [] }
        return L02Events.all.filter { event in
            let inTab = tab == 3 ? event.mine : event.tab == tab
            let blob = event.title.zh + event.title.en + event.sub.zh + event.sub.en + event.city.zh + event.city.en
            let hit = keyword.isEmpty || blob.localizedCaseInsensitiveContains(keyword)
            return inTab && hit
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                navBar
                if showsSearch {
                    searchField
                        .padding(.bottom, CheinSpace.cardGap * 0.625)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                tabRow
                    .padding(.bottom, CheinSpace.cardGap * 0.625)
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .scrollDismissesKeyboard(.interactively)
        .l02Screen()
        .onAppear { if state == "signed-out" { tab = 3 } }
        .onChange(of: state) { _, next in
            if next == "signed-out" { tab = 3 }
        }
    }

    private var navBar: some View {
        ZStack {
            Text(CheinCopy(zh: "官方活动", en: "Official events").text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, CheinHit.minimum + CheinSpace.side)
                .accessibilityAddTraits(.isHeader)
            HStack {
                CheinBackButton { session.pop() }
                Spacer(minLength: 0)
            }
        }
        .frame(minHeight: CheinHit.minimum)
        .padding(.horizontal, CheinSpace.side / 2)
        .padding(.bottom, CheinSpace.cardGap / 2)
    }

    private var searchField: some View {
        HStack(spacing: CheinSpace.cardGap * 0.375) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            TextField(CheinCopy(zh: "搜索活动名称或城市", en: "Search event name or city").text(lang), text: $query)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .focused($searching)
                .submitLabel(.search)
                .onSubmit { searching = false }
                .accessibilityLabel(Text(CheinCopy(zh: "搜索活动", en: "Search events").text(lang)))
        }
        .padding(.horizontal, CheinSpace.cardGap * 0.625)
        .frame(minHeight: CheinHit.minimum + CheinSpace.cardGap / 4)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
        .contentShape(CheinRadius.continuous(CheinRadius.card))
        .onTapGesture { searching = true }
        .padding(.horizontal, CheinSpace.side)
    }

    private var tabRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.cardGap / 2) {
                ForEach(Array(tabs.enumerated()), id: \.offset) { index, item in
                    L02ChipButton(title: item.text(lang), isOn: tab == index) {
                        guard tab != index else { return }
                        if index == 3 { searching = false }
                        withAnimation(CheinMotion.push) { tab = index }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.cardGap / 4)
        }
    }

    @ViewBuilder
    private var content: some View {
        if state == "loading" {
            VStack(spacing: CheinRadius.s) {
                ForEach(0..<2, id: \.self) { _ in
                    L02TASkeleton(height: CheinSpace.rowHeight * 4)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载活动列表", en: "Loading the event list").text(lang)))
        } else if state == "error" {
            L02TARetryBox(title: CheinCopy(zh: "活动列表没能打开", en: "Couldn't open the event list")) {
                session.replaceState("normal")
            }
        } else if state == "empty" {
            L02StateBox(
                title: emptyTitles[0].text(lang),
                detail: nil,
                symbol: "calendar",
                action: nil,
                actionTitle: nil
            )
        } else if state == "signed-out", tab == 3 {
            L02StateBox(
                title: CheinCopy(zh: "登录后查看我的活动", en: "Log in to view my events").text(lang),
                detail: CheinCopy(zh: "你参与过的官方活动会出现在这里", en: "Official events you've joined will show here").text(lang),
                symbol: "person",
                action: { session.open(CheinLink.to("login")) },
                actionTitle: L02Copy.login.text(lang)
            )
        } else if listsEvents {
            VStack(alignment: .leading, spacing: 0) {
                if state == "refreshing" {
                    L02RefreshPill(text: CheinCopy(zh: "正在更新活动列表…", en: "Updating event list…").text(lang))
                        .padding(.bottom, CheinSpace.cardGap / 2)
                }
                eventList
                    // The prototype redraws on every tab tap and keystroke, so the cards rise again.
                    .id("\(tab)|\(keyword)")
            }
        }
    }

    private var eventList: some View {
        let items = shown
        return VStack(alignment: .leading, spacing: 0) {
            Text(items.isEmpty ? " " : summary(items.count))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.cardGap / 4)
                .padding(.bottom, CheinRadius.s)
                .accessibilityHidden(items.isEmpty)
            if items.isEmpty {
                L02StateBox(
                    title: keyword.isEmpty ? emptyTitles[tab].text(lang) : CheinCopy(zh: "没有找到相关活动", en: "No matching events found").text(lang),
                    detail: keyword.isEmpty ? nil : CheinCopy(zh: "换个关键词试试，当前：「\(keyword)」", en: "Try another keyword. Current: “\(keyword)”").text(lang),
                    symbol: tab == 1 ? "clock" : "calendar",
                    action: nil,
                    actionTitle: nil
                )
            } else {
                VStack(spacing: CheinSpace.side * 0.875) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, event in
                        eventCard(event)
                            .l02TAFly(index: index, step: L02TAStagger.event)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private func eventCard(_ event: L02Event) -> some View {
        Button {
            searching = false
            session.open(CheinLink.to("activity-detail"), item: event.id)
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
        .accessibilityLabel(Text(CheinCopy(zh: "查看活动 \(event.title.zh)", en: "View event \(event.title.en)").text(lang)))
    }

    private func eventCover(_ event: L02Event) -> some View {
        ZStack {
            CheinColor.secondaryFill
            if event.hasCover, let cover = L02Pic.event(event.id) {
                CheinPicture(cover)
            } else {
                Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityLabel(Text(CheinCopy(zh: "\(event.title.zh) 暂无封面", en: "\(event.title.en), no cover").text(lang)))
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2.8, maxHeight: CheinSpace.rowHeight * 2.8)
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
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.leading)
                .l02Wrap()
                .padding(.top, CheinSpace.cardGap / 8)
            if let gap = event.gap {
                Text(gap.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.warning)
                    .l02Wrap()
                    .padding(.top, CheinSpace.cardGap * 0.375)
            }
            Text(meta(event))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.leading)
                .l02Wrap()
                .padding(.top, CheinSpace.cardGap / 2)
            if event.pct >= 0 {
                HStack(spacing: CheinSpace.cardGap / 2) {
                    L02TAGrowBar(fraction: CGFloat(event.pct) / 100)
                    Text(CheinCopy(zh: "全城已点亮 \(event.pct)%", en: "Whole city lit \(event.pct)%").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(1)
                        .fixedSize()
                }
                .padding(.top, CheinSpace.cardGap / 2)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, CheinRadius.s)
        .padding(.horizontal, CheinSpace.side * 0.875)
        .padding(.bottom, CheinSpace.side * 0.875)
    }

    private func statusChip(_ event: L02Event) -> some View {
        let tone = toneColor(event)
        return HStack(spacing: CheinSpace.cardGap / 4) {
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
        .padding(.horizontal, CheinSpace.cardGap * 0.5625)
        .padding(.vertical, CheinSpace.cardGap * 0.1875)
        .background(tone.map { $0.opacity(0.16) } ?? CheinColor.secondaryFill, in: Capsule())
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

/// Prototype stagger: topic cards `i * 40ms`, event cards `i * 50ms` (feed.js `animation-delay`).
fileprivate enum L02TAStagger {
    static let topic: Double = 0.04
    static let event: Double = 0.05
}

/// `.home-search-fly` / `.home-search-oe`: rise 18 pt + fade in on the spring, staggered by index.
fileprivate struct L02TAFly: ViewModifier {
    let index: Int
    let step: Double
    @State private var settled = false

    func body(content: Content) -> some View {
        content
            .opacity(settled ? 1 : 0)
            .offset(y: settled ? 0 : CheinSpace.side)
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

/// `.sk` skeleton: surface block with a sweeping highlight.
fileprivate struct L02TASkeleton: View {
    let height: CGFloat
    @State private var sweep = false

    var body: some View {
        CheinRadius.continuous(CheinRadius.m)
            .fill(CheinColor.surface)
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
            .overlay {
                GeometryReader { geo in
                    LinearGradient(
                        colors: [CheinColor.surface.opacity(0), CheinColor.secondaryFill, CheinColor.surface.opacity(0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width / 2)
                    .offset(x: sweep ? geo.size.width : -geo.size.width / 2)
                }
            }
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .onAppear {
                withAnimation(CheinMotion.push.speed(0.3).repeatForever(autoreverses: false)) { sweep = true }
            }
            .accessibilityHidden(true)
    }
}

/// `P.ui.error`: the 重试 button goes busy (spinner) for a beat, then the page reloads with a success haptic.
fileprivate struct L02TARetryBox: View {
    let title: CheinCopy
    let reload: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var busy = false
    @State private var taps = 0
    @State private var done = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            Text(L02Copy.net.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
            retryButton
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .cheinHaptic(.success, trigger: done)
    }

    private var retryButton: some View {
        Button(action: retry) {
            ZStack {
                Text(L02Copy.retry.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                }
            }
            .foregroundStyle(CheinColor.primaryText)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.primaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L02PressStyle(scale: 0.98))
        .allowsHitTesting(!busy)
        .cheinHaptic(.medium, trigger: taps)
        .accessibilityLabel(Text(busy ? CheinCopy(zh: "正在重试", en: "Retrying").text(lang) : L02Copy.retry.text(lang)))
    }

    private func retry() {
        guard !busy else { return }
        taps += 1
        withAnimation(CheinMotion.press) { busy = true }
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.beat * 2)
            busy = false
            done += 1
            withAnimation(CheinMotion.push) { reload() }
        }
    }
}

/// `.pg .b i`: the city-lit bar grows from zero when the card appears.
fileprivate struct L02TAGrowBar: View {
    let fraction: CGFloat
    @State private var grown = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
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
