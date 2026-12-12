import SwiftUI
import CheinDesign

struct L02HomeFeed: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var mode = ""
    @State private var segment = 0
    @State private var extra: [L02FeedCard] = []
    @State private var moreFailed = false
    @State private var showPlayer = false
    @State private var address: (String, String)?
    @State private var share = false
    @State private var splashAd = 0

    private var live: String { mode.isEmpty ? state : mode }

    var body: some View {
        ZStack(alignment: .top) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        reco(proxy)
                        nearby(proxy)
                        story("club", CheinCopy(zh: "成为俱乐部", en: "Start a club"), CheinCopy(zh: "CLUBS", en: "CLUBS"), CheinCopy(zh: "把同好聚在一起。", en: "Bring like-minded people together."), CheinCopy(zh: "建一个俱乐部，带成员去走城市主题、办线下活动。成员报名、签到和结算都在城瘾里完成。", en: "Create a club to lead members on city themes and offline events. Member sign-ups, check-ins, and settlement all happen in Chein."), CheinCopy(zh: "创建俱乐部", en: "Create club"), "clubs", proxy, 2)
                        story("shop", CheinCopy(zh: "成为商家", en: "Partner with Chein"), CheinCopy(zh: "MERCHANTS", en: "MERCHANTS"), CheinCopy(zh: "让你的店成为城市据点。", en: "Make your store a city hub."), CheinCopy(zh: "玩家沿着路线走到你店门口，打卡、停留、消费。入驻后你的店会出现在附近玩家的地图和主题里。", en: "Players follow the route to your door to check in, stay, and spend. Once you join, your shop appears on nearby players’ maps and in themes."), CheinCopy(zh: "申请入驻", en: "Apply to join"), "merchant-intro", proxy, 3)
                        publish(proxy)
                        xmas(proxy)
                        feed
                    }
                }
            }
            if live != "splash" { nav }
            overlays
            if showPlayer, live != "splash", live != "promo" {
                VStack {
                    Spacer()
                    Button {
                        session.open("play-hub")
                    } label: {
                        CheinMiniPlayer(
                            title: CheinCopy(zh: "城市定向", en: "City Orienteering").text(lang),
                            chapter: CheinCopy(zh: "外滩夜行 · 第 2 章", en: "Bund Night Walk · Chapter 2").text(lang)
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
                }
            }
            if let address {
                L02AddressPanel(name: address.0, address: address.1, onClose: { self.address = nil }) { outcome in
                    self.address = nil
                    session.say(outcome, lang)
                }
            }
            if share {
                L02SharePanel(onClose: { share = false }) { outcome in
                    share = false
                    session.say(outcome, lang)
                }
            }
        }
        .l02Screen()
        .onAppear {
            if mode.isEmpty { mode = state }
            moreFailed = state == "load-more-error"
        }
        .task(id: live) {
            guard live == "splash" else { return }
            for index in 1..<3 {
                try? await Task.sleep(nanoseconds: L02Timing.toast)
                if live == "splash" { splashAd = index }
            }
        }
    }

    private var nav: some View {
        HStack(spacing: 0) {
            L02IconButton(system: "qrcode.viewfinder", label: CheinCopy(zh: "扫一扫", en: "Scan")) {
                session.open("scan-entry")
            }
            Spacer(minLength: 0)
            L02IconButton(system: "magnifyingglass", label: L02Copy.search) { session.open("search") }
            ZStack(alignment: .topTrailing) {
                L02IconButton(system: "bell", label: CheinCopy(zh: "通知", en: "Notifications")) {
                    session.open("notifications")
                }
                if session.unread > 0 {
                    Text("\(session.unread)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.cardGap)
                        .background(CheinColor.destructive, in: Capsule())
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .background(.ultraThinMaterial)
    }

    @ViewBuilder
    private var overlays: some View {
        switch live {
        case "splash":
            splash
        case "promo":
            promo
        case "locate":
            locate
        case "offline":
            VStack {
                Spacer()
                L02Banner(text: L02Copy.offline.text(lang))
                    .padding(.bottom, CheinSpace.sectionTop)
            }
        default:
            EmptyView()
        }
    }

    private var splash: some View {
        ZStack(alignment: .topLeading) {
            CheinColor.surface.ignoresSafeArea()
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(0..<3, id: \.self) { index in
                        Capsule()
                            .fill(index <= splashAd ? CheinColor.primaryFill : CheinColor.secondaryFill)
                            .frame(height: CheinRadius.xs)
                    }
                }
                Spacer()
                Text(CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk").text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(splashAd == 0 ? "12.20 — 12.26" : CheinCopy(zh: "开屏 \(splashAd + 1) / 3", en: "Splash \(splashAd + 1) of 3").text(lang))
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            VStack {
                HStack {
                    Spacer()
                    L02Pill(title: CheinCopy(zh: "跳过", en: "Skip").text(lang), filled: false) { mode = "normal" }
                }
                Spacer()
            }
            .padding(CheinSpace.side)
        }
    }

    private var promo: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            VStack(spacing: CheinSpace.sectionTop) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    Text("MERRY")
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text("CHRISTMAS")
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text("12.20 — 12.26")
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinColor.sealInk)
                    Text(CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk").text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    CheinButton(CheinCopy(zh: "去看看", en: "Take a look").text(lang)) {
                        mode = "normal"
                        session.open("xmas-intro")
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.l))
                CheinGlassClose { mode = "normal" }
            }
            .padding(CheinSpace.side)
        }
    }

    private var locate: some View {
        VStack {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Text(CheinCopy(zh: "首页城市定位", en: "Home city location").text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(CheinCopy(zh: "精确位置会发送给城瘾以确定首页城市，之后自动定位，不用于附近排序。", en: "Your precise location is sent to Chein to determine your home city, then updates automatically; it isn’t used to sort nearby results.").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                HStack(spacing: CheinSpace.side) {
                    CheinButton(CheinCopy(zh: "暂不定位", en: "Not now").text(lang), kind: .secondary) {
                        mode = "normal"
                        session.say(CheinCopy(zh: "已使用默认城市：\(session.city.zh)", en: "Using the default city: \(session.city.en)"), lang)
                    }
                    CheinButton(CheinCopy(zh: "同意定位", en: "Allow location").text(lang)) {
                        mode = "normal"
                        session.say(CheinCopy(zh: "已定位到上海市", en: "Located in Shanghai"), lang)
                    }
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            Spacer()
        }
    }

    private func head(_ zh: CheinCopy, _ en: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(zh.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            if lang == .zh {
                Text(en.zh)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private func chevron(_ proxy: ScrollViewProxy, _ next: Int) -> some View {
        L02IconButton(system: "chevron.down", label: CheinCopy(zh: "下一屏", en: "Next section")) {
            withAnimation(CheinMotion.push) { proxy.scrollTo(next, anchor: .top) }
        }
        .frame(maxWidth: .infinity)
    }

    private func reco(_ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            head(CheinCopy(zh: "推荐主题", en: "Featured themes"), CheinCopy(zh: "EDITOR'S PICKS", en: "EDITOR'S PICKS"))
            if live == "empty" {
                L02StateBox(
                    title: CheinCopy(zh: "这个城市还没有推荐主题", en: "No recommended themes in this city yet").text(lang),
                    detail: CheinCopy(zh: "换个城市看看，或者去搜索", en: "Try another city, or search").text(lang),
                    action: { session.open("city-picker") },
                    actionTitle: L02Copy.switchCity.text(lang)
                )
            } else {
                HStack {
                    Text(CheinCopy(zh: "主题 THEMES", en: "Themes").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer()
                    L02TextButton(title: CheinCopy(zh: "全部", en: "All").text(lang)) { session.open("topic-list") }
                }
                .padding(.horizontal, CheinSpace.side)
                if live == "refreshing" {
                    L02Banner(text: CheinCopy(zh: "正在更新推荐主题…", en: "Updating recommended themes…").text(lang))
                }
                if live == "loading" {
                    L02Skeleton(tall: true).padding(.horizontal, CheinSpace.side)
                } else if live == "error" {
                    L02StateBox(title: CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load recommended themes").text(lang), detail: L02Copy.net.text(lang), action: { mode = "normal" }, actionTitle: L02Copy.retry.text(lang))
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(L02Topics.reco) { topic in
                                Button { session.open("topic-detail") } label: {
                                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                                        HStack(spacing: CheinSpace.cardGap) {
                                            if topic.beta {
                                                Text(CheinCopy(zh: "Beta 试玩", en: "Beta play").text(lang))
                                                    .font(.chein(.caption, weight: .semibold))
                                                    .foregroundStyle(CheinColor.primaryText)
                                                    .padding(.horizontal, CheinSpace.side)
                                                    .frame(minHeight: CheinHit.minimum)
                                                    .background(CheinColor.warning, in: Capsule())
                                            }
                                            Text(topic.tag.text(lang))
                                                .font(.chein(.caption, weight: .semibold))
                                                .foregroundStyle(CheinColor.primaryText)
                                                .padding(.horizontal, CheinSpace.side)
                                                .frame(minHeight: CheinHit.minimum)
                                                .background(CheinColor.primaryFill, in: Capsule())
                                        }
                                        Text(topic.title.text(lang))
                                            .font(.chein(.title2, weight: .bold))
                                            .foregroundStyle(CheinColor.textPrimary)
                                            .l02Wrap()
                                        Text(topic.line.text(lang))
                                            .font(.chein(.footnote))
                                            .foregroundStyle(CheinColor.textSecondary)
                                            .l02Wrap()
                                    }
                                    .padding(CheinSpace.side)
                                    .frame(width: CheinSpace.rowHeight * 5, alignment: .bottomLeading)
                                    .frame(minHeight: CheinSpace.rowHeight * 4)
                                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
            }
            chevron(proxy, 1)
        }
        .id(0)
    }

    private func nearby(_ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            head(CheinCopy(zh: "附近活动", en: "Nearby events"), CheinCopy(zh: "NEARBY EVENTS", en: "NEARBY EVENTS"))
            HStack {
                Text(L02Copy.themes.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                Spacer()
                L02TextButton(title: CheinCopy(zh: "官方活动", en: "Official events").text(lang)) { session.open("activity-list") }
            }
            .padding(.horizontal, CheinSpace.side)
            if live == "refreshing" {
                L02Banner(text: CheinCopy(zh: "正在更新附近活动…", en: "Updating nearby events…").text(lang))
            }
            if live == "loading" {
                L02Skeleton(tall: true).padding(.horizontal, CheinSpace.side)
            } else if live == "error" {
                L02StateBox(title: CheinCopy(zh: "附近活动加载失败", en: "Couldn't load nearby events").text(lang), detail: L02Copy.net.text(lang), action: { mode = "normal" }, actionTitle: L02Copy.retry.text(lang))
            } else if live == "empty" {
                L02StateBox(
                    title: CheinCopy(zh: "附近暂时没有主题", en: "No themes nearby right now").text(lang),
                    detail: CheinCopy(zh: "换个城市看看，或者去搜索", en: "Try another city, or search").text(lang),
                    action: { session.open("city-picker") },
                    actionTitle: L02Copy.switchCity.text(lang)
                )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(L02Topics.nearby) { topic in
                            Button { session.open("topic-detail") } label: {
                                VStack(alignment: .leading, spacing: CheinSpace.side) {
                                    ZStack(alignment: .topLeading) {
                                        CheinColor.secondaryFill
                                        Text(topic.kind.text(lang))
                                            .font(.chein(.caption, weight: .bold))
                                            .foregroundStyle(CheinColor.primaryText)
                                            .padding(.horizontal, CheinSpace.side)
                                            .frame(minHeight: CheinHit.minimum)
                                            .background(CheinColor.primaryFill, in: Capsule())
                                            .padding(CheinSpace.side)
                                    }
                                    .frame(minHeight: CheinSpace.rowHeight * 3)
                                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                                    Text(topic.title.text(lang))
                                        .font(.chein(.title3, weight: .bold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .l02Wrap()
                                    if let dist = topic.dist {
                                        Text(dist.text(lang))
                                            .font(.chein(.footnote))
                                            .foregroundStyle(CheinColor.textSecondary)
                                    }
                                }
                                .frame(width: CheinSpace.rowHeight * 3, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                        Button { session.open("activity-detail") } label: {
                            VStack(alignment: .leading, spacing: CheinSpace.side) {
                                Text(CheinCopy(zh: "3 天后开始", en: "Starts in 3 days").text(lang))
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.primaryText)
                                    .padding(.horizontal, CheinSpace.side)
                                    .frame(minHeight: CheinHit.minimum)
                                    .background(CheinColor.primaryFill, in: Capsule())
                                Text(CheinCopy(zh: "寻宝猎人 · 豫园站", en: "Treasure Hunter · Yu Garden").text(lang))
                                    .font(.chein(.title3, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .l02Wrap()
                            }
                            .frame(width: CheinSpace.rowHeight * 3, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            chevron(proxy, 2)
        }
        .id(1)
    }

    private func story(_ id: String, _ title: CheinCopy, _ en: CheinCopy, _ lead: CheinCopy, _ body: CheinCopy, _ button: CheinCopy, _ page: String, _ proxy: ScrollViewProxy, _ index: Int) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            head(title, en)
            Text(lead.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side)
            Text(body.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side)
            L02Pill(title: button.text(lang)) { session.open(page) }
                .padding(.horizontal, CheinSpace.side)
            chevron(proxy, index + 1)
        }
        .id(index)
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private func publish(_ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            head(CheinCopy(zh: "发布你的城市主题", en: "Publish your city theme"), CheinCopy(zh: "PUBLISH YOUR CITY THEME", en: "PUBLISH YOUR CITY THEME"))
            Text(CheinCopy(zh: "在一座城里挑几个地点，给每个地点配一个玩法——解谜、拍照打卡、问答、寻物，多个玩法串成一条路线，再写一段只属于那里的故事，就是你的城市主题。", en: "Pick a few places in a city and give each a game: puzzle, photo check-in, quiz, or hunt. String several games into a route, then write a story that belongs only there. That's your city theme.").text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side)
            L02Pill(title: CheinCopy(zh: "去发布", en: "Post").text(lang)) { session.open("template") }
                .padding(.horizontal, CheinSpace.side)
            chevron(proxy, 5)
        }
        .id(4)
    }

    private func xmas(_ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            head(CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol"), CheinCopy(zh: "CHRISTMAS CAROL", en: "CHRISTMAS CAROL"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.cardGap) {
                    Button { session.open("xmas-intro") } label: {
                        VStack(alignment: .leading, spacing: CheinSpace.side) {
                            HStack(spacing: CheinSpace.cardGap) {
                                Circle().fill(CheinColor.warning).frame(width: CheinSpace.side, height: CheinSpace.side)
                                Circle().fill(CheinColor.success).frame(width: CheinSpace.side, height: CheinSpace.side)
                                Circle().fill(CheinColor.warning).frame(width: CheinRadius.m, height: CheinRadius.m)
                            }
                            Text(CheinCopy(zh: "选一座城，去找圣诞树", en: "Pick a city and go find Christmas trees").text(lang))
                                .font(.chein(.title3, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l02Wrap()
                            Text(CheinCopy(zh: "\(L02XmasCities.all.count) 座城、\(L02XmasCities.trees) 棵树，一路走一路收集。往左滑选城。", en: "\(L02XmasCities.all.count) cities, \(L02XmasCities.trees) trees, collect as you walk. Swipe left to pick a city.").text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .l02Wrap()
                            Text(CheinCopy(zh: "改编自狄更斯《圣诞颂歌》（1843）", en: "Adapted from Dickens' A Christmas Carol (1843)").text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .l02Wrap()
                        }
                        .padding(CheinSpace.side)
                        .frame(width: CheinSpace.rowHeight * 5, alignment: .leading)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    }
                    .buttonStyle(.plain)
                    ForEach(L02XmasCities.all) { city in
                        Button { session.open("xmas-hunt") } label: {
                            VStack(alignment: .leading, spacing: CheinSpace.side) {
                                Text("\(city.no) / \(L02XmasCities.all.count)")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.textSecondary)
                                Text(city.name.text(lang))
                                    .font(.chein(.title3, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .l02Wrap()
                                Text(city.blurb.text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .l02Wrap()
                                Text("\(city.trees) \(CheinCopy(zh: "棵树", en: "trees").text(lang)) · \(city.best.text(lang))")
                                    .font(.chein(.caption, weight: .semibold))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .l02Wrap()
                                L02Pill(title: CheinCopy(zh: "进入", en: "Enter").text(lang)) { session.open("xmas-hunt") }
                            }
                            .padding(CheinSpace.side)
                            .frame(width: CheinSpace.rowHeight * 5, alignment: .leading)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            chevron(proxy, 6)
        }
        .id(5)
    }

    private var feed: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(spacing: CheinSpace.cardGap) {
                L02ChipButton(title: L02Copy.themes.text(lang), isOn: segment == 0) { segment = 0 }
                L02ChipButton(title: L02Copy.events.text(lang), isOn: segment == 1) { segment = 1 }
            }
            .padding(.horizontal, CheinSpace.side)
            if live == "loading" {
                L02Skeleton(tall: true).padding(.horizontal, CheinSpace.side)
                L02Skeleton().padding(.horizontal, CheinSpace.side)
            } else if live == "error" {
                L02StateBox(
                    title: CheinCopy(zh: segment == 0 ? "主题列表加载失败" : "活动列表加载失败", en: segment == 0 ? "Couldn't load themes" : "Couldn't load events").text(lang),
                    detail: L02Copy.net.text(lang),
                    action: { mode = "normal" },
                    actionTitle: L02Copy.retry.text(lang)
                )
            } else if live == "empty" {
                L02StateBox(title: CheinCopy(zh: segment == 0 ? "暂时没有主题" : "暂时没有活动", en: segment == 0 ? "No themes right now" : "No events right now").text(lang), detail: nil, action: nil, actionTitle: nil)
            } else {
                let cards = segment == 0 ? L02Feed.topics + extra : L02Feed.activities
                ForEach(cards) { card in
                    feedCard(card)
                }
                if segment == 0, moreFailed {
                    L02Banner(text: CheinCopy(zh: "更多主题加载失败", en: "Couldn't load more themes").text(lang), actionTitle: L02Copy.retry.text(lang)) {
                        extra = L02Feed.moreTopics
                        moreFailed = false
                        session.say(L02Copy.noMore, lang)
                    }
                } else if segment == 0, extra.isEmpty {
                    L02TextButton(title: L02Copy.loadingMore.text(lang)) {
                        extra = L02Feed.moreTopics
                        session.say(L02Copy.noMore, lang)
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    Text(L02Copy.noMoreDot.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .l02Wrap()
                }
            }
        }
        .id(6)
        .padding(.vertical, CheinSpace.sectionTop)
        .onAppear { showPlayer = true }
    }

    private func feedCard(_ card: L02FeedCard) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { session.open(card.page) } label: {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Text(card.eyebrow.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                    Text(card.name.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(card.tags, id: \.zh) { tag in
                            Text(tag.text(lang))
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Capsule())
                        }
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(.plain)
            meta(L02Copy.price, card.priceText(lang)) { session.open(card.page) }
            meta(L02Copy.time, card.time.text(lang)) { session.open(card.page) }
            meta(L02Copy.place, card.place.text(lang)) {
                address = (card.name.text(lang), card.place.text(lang))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func meta(_ key: CheinCopy, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(key.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                Spacer(minLength: CheinSpace.side)
                Text(value)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                    .multilineTextAlignment(.trailing)
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
