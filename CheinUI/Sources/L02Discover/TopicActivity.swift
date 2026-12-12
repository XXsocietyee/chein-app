import SwiftUI
import CheinDesign

struct L02TopicList: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var chip = 0

    private let chips: [CheinCopy] = [
        .init(zh: "全部", en: "All"),
        .init(zh: "自由探索", en: "Free Explore"),
        .init(zh: "城市剧情", en: "City story"),
        .init(zh: "玩法", en: "Games")
    ]

    private var shown: [L02Topic] {
        guard state != "empty" else { return [] }
        let tag = chips[chip].zh
        if tag == "全部" { return L02Topics.all }
        return L02Topics.all.filter { $0.tag.zh == tag }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { session.pop() }
                    Spacer()
                    L02IconButton(system: "magnifyingglass", label: L02Copy.search) { session.open(CheinLink.to("search")) }
                    L02IconButton(system: "map", label: CheinCopy(zh: "地图", en: "Map")) { session.open(CheinLink.to("search-map")) }
                }
                .padding(.horizontal, CheinSpace.side)
                L02LargeTitle(
                    title: CheinCopy(zh: "推荐主题", en: "Featured themes").text(lang),
                    subtitle: CheinCopy(zh: "EDITOR'S PICKS · \(session.city.short(.zh))", en: "EDITOR'S PICKS· \(session.city.short(.en))").text(lang)
                )
                if state == "offline" {
                    L02Banner(text: L02Copy.offline.text(lang))
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(Array(chips.enumerated()), id: \.offset) { index, item in
                            L02ChipButton(title: item.text(lang), isOn: chip == index) { chip = index }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                if state == "refreshing" {
                    L02RefreshPill(text: CheinCopy(zh: "正在更新推荐主题…", en: "Updating recommended themes…").text(lang))
                }
                if state == "loading" {
                    L02Skeleton(tall: true).padding(.horizontal, CheinSpace.side)
                    L02Skeleton(tall: true).padding(.horizontal, CheinSpace.side)
                    L02Skeleton(tall: true).padding(.horizontal, CheinSpace.side)
                } else if state == "error" {
                    L02StateBox(title: CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load recommended themes").text(lang), detail: L02Copy.net.text(lang), symbol: "exclamationmark.triangle", action: { session.replaceState("normal") }, actionTitle: L02Copy.retry.text(lang))
                } else if state == "empty" {
                    L02StateBox(
                        title: CheinCopy(zh: "暂时没有主题", en: "No themes right now").text(lang),
                        detail: CheinCopy(zh: "这个城市还没有推荐主题，换个城市看看", en: "This city has no featured themes yet. Try another city.").text(lang),
                        symbol: "point.topleft.down.curvedto.point.bottomright.up",
                        action: { session.open(CheinLink.to("city-picker")) },
                        actionTitle: L02Copy.switchCity.text(lang)
                    )
                } else if state == "normal" || state == "refreshing" || state == "offline", shown.isEmpty {
                    L02StateBox(
                        title: CheinCopy(zh: "暂时没有主题", en: "No themes right now").text(lang),
                        detail: lang == .en ? "「 \(chips[chip].en) 」 No themes under yet" : "「\(chips[chip].zh)」下还没有主题",
                        symbol: "point.topleft.down.curvedto.point.bottomright.up",
                        action: nil,
                        actionTitle: nil
                    )
                } else if state == "normal" || state == "refreshing" || state == "offline" {
                    ForEach(shown) { topic in
                        Button { session.open(CheinLink.to("topic-detail")) } label: {
                            VStack(alignment: .leading, spacing: CheinSpace.side) {
                                ZStack(alignment: .topLeading) {
                                    CheinColor.secondaryFill
                                    Text(topic.tag.text(lang))
                                        .font(.chein(.caption, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .l02Wrap()
                                        .padding(.horizontal, CheinSpace.cardGap / 2)
                                        .padding(.vertical, CheinSpace.cardGap / 4)
                                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                                        .padding(CheinSpace.side)
                                }
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
                                .clipShape(CheinRadius.continuous(CheinRadius.m))
                                Text(topic.title.text(lang))
                                    .font(.chein(.title3, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .l02Wrap()
                                Text(topic.sub.text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .l02Wrap()
                                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap / 2) {
                                    topicMark(topic.meta.text(lang))
                                    topicMark(topic.place.text(lang))
                                    Spacer(minLength: CheinSpace.side)
                                    Text(topic.priceText(lang))
                                        .font(.chein(.subhead, weight: .bold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .l02Wrap()
                                }
                            }
                            .padding(CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        }
                        .buttonStyle(L02PressStyle())
                        .l02Rise()
                        .padding(.horizontal, CheinSpace.side)
                    }
                    Text(L02Copy.noMoreDot.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l02Screen()
    }

    private func topicMark(_ title: String) -> some View {
        Text(title)
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textSecondary)
            .l02Wrap()
            .padding(.horizontal, CheinSpace.cardGap / 2)
            .padding(.vertical, CheinSpace.cardGap / 4)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
    }
}

struct L02ActivityList: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var tab = 0
    @State private var query = ""

    private let tabs: [CheinCopy] = [
        .init(zh: "进行中", en: "In progress"),
        .init(zh: "即将上线", en: "Coming soon"),
        .init(zh: "已结束", en: "Ended"),
        .init(zh: "我的", en: "Profile")
    ]
    private let emptyTitles: [CheinCopy] = [
        .init(zh: "暂无进行中的活动", en: "No events in progress"),
        .init(zh: "暂无即将上线的活动", en: "No upcoming events"),
        .init(zh: "暂无已结束的活动", en: "No ended events"),
        .init(zh: "还没有参与的活动", en: "No events joined yet")
    ]

    private var showsSearch: Bool {
        if state == "signed-out" || state == "empty" || state == "loading" || state == "error" { return true }
        return tab != 3
    }

    private var shown: [L02Event] {
        guard state != "empty", state != "loading", state != "error" else { return [] }
        if state == "signed-out", tab == 3 { return [] }
        return L02Events.all.filter { event in
            let inTab = tab == 3 ? event.mine : event.tab == tab
            let blob = event.title.zh + event.title.en + event.sub.zh + event.sub.en + event.city.zh + event.city.en
            let hit = query.trimmingCharacters(in: .whitespaces).isEmpty || blob.localizedCaseInsensitiveContains(query)
            return inTab && hit
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                ZStack {
                    Text(CheinCopy(zh: "官方活动", en: "Official event").text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, CheinHit.minimum + CheinSpace.side)
                    HStack {
                        CheinBackButton { session.pop() }
                        Spacer(minLength: 0)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if showsSearch {
                    HStack(spacing: CheinSpace.side) {
                        Image(systemName: "magnifyingglass")
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                        TextField(CheinCopy(zh: "搜索活动名称或城市", en: "Search event name or city").text(lang), text: $query)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .accessibilityLabel(Text(CheinCopy(zh: "搜索活动", en: "Search events").text(lang)))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .padding(.horizontal, CheinSpace.side)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(Array(tabs.enumerated()), id: \.offset) { index, item in
                            L02ChipButton(title: item.text(lang), isOn: tab == index) { tab = index }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                if state == "refreshing" {
                    L02RefreshPill(text: CheinCopy(zh: "正在更新活动列表…", en: "Updating event list…").text(lang))
                }
                if state == "loading" {
                    L02Skeleton(tall: true).padding(.horizontal, CheinSpace.side)
                    L02Skeleton(tall: true).padding(.horizontal, CheinSpace.side)
                } else if state == "error" {
                    L02StateBox(title: CheinCopy(zh: "活动列表没能打开", en: "Couldn't open the event list").text(lang), detail: L02Copy.net.text(lang), symbol: "exclamationmark.triangle", action: { session.replaceState("normal") }, actionTitle: L02Copy.retry.text(lang))
                } else if state == "signed-out", tab == 3 {
                    L02StateBox(
                        title: CheinCopy(zh: "登录后查看我的活动", en: "Log in to view my events").text(lang),
                        detail: CheinCopy(zh: "你参与过的官方活动会出现在这里", en: "Official events you've joined will show here").text(lang),
                        symbol: "person",
                        action: { session.open(CheinLink.to("login")) },
                        actionTitle: L02Copy.login.text(lang)
                    )
                } else if state == "normal" || state == "refreshing" || (state == "signed-out" && tab != 3), shown.isEmpty {
                    L02StateBox(
                        title: query.isEmpty ? emptyTitles[tab].text(lang) : CheinCopy(zh: "没有找到相关活动", en: "No matching events found").text(lang),
                        detail: query.isEmpty ? nil : CheinCopy(zh: "换个关键词试试，当前：「\(query)」", en: "Try another keyword. Current: “\(query)”").text(lang),
                        symbol: tab == 1 ? "clock" : "calendar",
                        action: nil,
                        actionTitle: nil
                    )
                } else if state == "normal" || state == "refreshing" || (state == "signed-out" && tab != 3) {
                    Text(summary)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l02Wrap()
                        .padding(.horizontal, CheinSpace.side)
                    ForEach(shown) { event in
                        Button { session.open(CheinLink.to("activity-detail")) } label: {
                            VStack(alignment: .leading, spacing: CheinSpace.side) {
                                ZStack {
                                    CheinColor.secondaryFill
                                    if !event.hasCover {
                                        Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                                            .font(.chein(.title2))
                                            .foregroundStyle(CheinColor.textTertiary)
                                            .accessibilityLabel(Text(CheinCopy(zh: "\(event.title.text(lang)) 暂无封面", en: "\(event.title.text(lang)), no cover yet").text(lang)))
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
                                .clipShape(CheinRadius.continuous(CheinRadius.m))
                                HStack(alignment: .top) {
                                    Text(event.title.text(lang))
                                        .font(.chein(.title3, weight: .bold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .l02Wrap()
                                    Spacer(minLength: CheinSpace.side)
                                    HStack(spacing: CheinSpace.cardGap / 4) {
                                        if event.live {
                                            Image(systemName: "play.fill")
                                                .font(.chein(.caption))
                                                .accessibilityHidden(true)
                                        }
                                        Text(event.status.text(lang))
                                            .l02Wrap()
                                    }
                                    .font(.chein(.caption, weight: .semibold))
                                    .foregroundStyle(event.tone == "success" ? CheinColor.success : event.tone == "warning" ? CheinColor.warning : CheinColor.textSecondary)
                                }
                                Text(event.sub.text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .l02Wrap()
                                if let gap = event.gap {
                                    Text(gap.text(lang))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.warning)
                                        .l02Wrap()
                                }
                                Text(meta(event))
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .l02Wrap()
                                if event.pct >= 0 {
                                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                        L02GrowBar(fraction: CGFloat(event.pct) / 100)
                                        .frame(height: CheinRadius.xs)
                                        Text(CheinCopy(zh: "全城已点亮 \(event.pct)%", en: "Whole city lit \(event.pct)%").text(lang))
                                            .font(.chein(.caption))
                                            .foregroundStyle(CheinColor.textSecondary)
                                    }
                                }
                            }
                            .padding(CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        }
                        .buttonStyle(L02PressStyle())
                        .l02Rise()
                        .accessibilityLabel(Text(CheinCopy(zh: "查看活动 \(event.title.zh)", en: "View event \(event.title.en)").text(lang)))
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l02Screen()
        .onAppear { if state == "signed-out" { tab = 3 } }
    }

    private var summary: String {
        let n = shown.count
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
            people = lang == .en ? "\(grouped) people have joined" : "\(grouped) 人参与"
        } else {
            people = lang == .en ? "— joined" : "—参与"
        }
        return "\(event.time.text(lang)) · \(event.city.text(lang)) · \(people)"
    }
}

private struct L02GrowBar: View {
    let fraction: CGFloat
    @State private var grown = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule().fill(CheinColor.success).frame(width: geo.size.width * (grown ? fraction : 0))
            }
        }
        .frame(height: CheinRadius.xs)
        .onAppear { withAnimation(CheinMotion.push) { grown = true } }
    }
}
