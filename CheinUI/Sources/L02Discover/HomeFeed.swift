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
    @State private var loadingMore = false
    @State private var address: (String, String)?
    @State private var splashAd = 0
    @State private var recoID: String?
    @State private var xmasID: String?
    @State private var promoTaps = 0
    @State private var promoIn = false
    @State private var locateIn = false

    private var live: String { mode.isEmpty ? state : mode }

    var body: some View {
        ZStack(alignment: .top) {
            wash
            GeometryReader { geo in
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            reco(proxy, height: geo.size.height)
                            nearby(proxy, height: geo.size.height)
                            story(
                                CheinCopy(zh: "成为俱乐部", en: "Start a club"),
                                "CLUBS",
                                CheinCopy(zh: "把同好聚在一起。", en: "Bring like-minded people together."),
                                CheinCopy(zh: "建一个俱乐部，带成员去走城市主题、办线下活动。成员报名、签到和结算都在城瘾里完成。", en: "Create a club to lead members on city themes and offline events. Member sign-ups, check-ins, and settlement all happen in Chein."),
                                CheinCopy(zh: "创建俱乐部", en: "Create club"),
                                CheinLink.to("clubs"),
                                proxy,
                                2,
                                geo.size.height,
                                CheinColor.sealInk
                            )
                            story(
                                CheinCopy(zh: "成为商家", en: "Partner with Chein"),
                                "MERCHANTS",
                                CheinCopy(zh: "让你的店成为城市据点。", en: "Make your store a city hub."),
                                CheinCopy(zh: "玩家沿着路线走到你店门口，打卡、停留、消费。入驻后你的店会出现在附近玩家的地图和主题里。", en: "Players follow the route to your door to check in, stay, and spend. Once you join, your shop appears on nearby players’ maps and in themes."),
                                CheinCopy(zh: "申请入驻", en: "Apply to join"),
                                CheinLink.to("merchant-intro"),
                                proxy,
                                3,
                                geo.size.height,
                                CheinColor.warning
                            )
                            publish(proxy, height: geo.size.height)
                            xmas(proxy, height: geo.size.height)
                            feed
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                }
            }
            if live != "splash" { nav }
            overlays
            if let address {
                L02AddressPanel(name: address.0, address: address.1, onClose: { self.address = nil }) { outcome in
                    self.address = nil
                    session.say(outcome, lang)
                }
            }
        }
        .l02Screen()
        .onAppear {
            if mode.isEmpty { mode = state }
            moreFailed = state == "load-more-error"
            if recoID == nil { recoID = L02Topics.reco.first?.id }
        }
        .task(id: live) {
            guard live == "splash" else { return }
            for index in 1..<3 {
                try? await Task.sleep(nanoseconds: L02Timing.toast)
                if live == "splash" { splashAd = index }
            }
        }
    }

    private var wash: some View {
        Circle()
            .fill(CheinColor.sealInk)
            .frame(width: CheinSpace.rowHeight * 6, height: CheinSpace.rowHeight * 6)
            .blur(radius: CheinSpace.sectionTop)
            .offset(y: -CheinSpace.rowHeight)
            .allowsHitTesting(false)
    }

    private var nav: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            L02IconButton(system: "magnifyingglass", label: L02Copy.search) { session.open(CheinLink.to("search")) }
            ZStack(alignment: .topTrailing) {
                L02IconButton(system: "bell", label: CheinCopy(zh: "通知", en: "Notifications")) {
                    session.open(CheinLink.to("notifications"))
                }
                if session.unread > 0 {
                    Text("\(session.unread)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.cardGap / 2)
                        .background(CheinColor.destructive, in: Capsule())
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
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
            splashWash.ignoresSafeArea()
                .accessibilityLabel(Text(CheinCopy(zh: "开屏广告", en: "Splash ad").text(lang)))
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(spacing: CheinSpace.cardGap / 2) {
                    ForEach(0..<3, id: \.self) { index in
                        Capsule()
                            .fill(CheinColor.secondaryFill)
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(CheinColor.primaryFill)
                                    .scaleEffect(x: index <= splashAd ? 1 : 0.02, anchor: .leading)
                                    .animation(CheinMotion.push, value: splashAd)
                            }
                            .frame(height: CheinRadius.xs / 2)
                            .clipShape(Capsule())
                    }
                }
                .padding(.top, CheinSpace.rowHeight)
                Spacer()
                Text(CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk").text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text("12.20 — 12.26")
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            VStack {
                HStack {
                    Spacer()
                    L02Pill(title: CheinCopy(zh: "跳过", en: "Skip").text(lang), filled: false) { mode = "normal" }
                        .accessibilityLabel(Text(CheinCopy(zh: "跳过开屏", en: "Skip splash screen").text(lang)))
                }
                Spacer()
            }
            .padding(CheinSpace.side)
            .padding(.top, CheinSpace.rowHeight)
        }
    }

    private var splashWash: some View {
        LinearGradient(
            colors: splashAd == 0 ? [CheinColor.sealInk, CheinColor.ground] : splashAd == 1 ? [CheinColor.surface, CheinColor.ground] : [CheinColor.warning, CheinColor.ground],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var promo: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(promoIn ? 1 : 0)
                .animation(CheinMotion.glass, value: promoIn)
                .ignoresSafeArea()
            VStack(spacing: CheinSpace.sectionTop) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: CheinSpace.cardGap) {
                        Circle().fill(CheinColor.primaryFill).frame(width: CheinSpace.side, height: CheinSpace.side)
                        Circle().fill(CheinColor.warning).frame(width: CheinSpace.side, height: CheinSpace.side)
                        Circle().fill(CheinColor.success).frame(width: CheinSpace.side, height: CheinSpace.side)
                    }
                    .padding(.bottom, CheinSpace.side)
                    Text("MERRY")
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text("CHRISTMAS")
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.bottom, CheinSpace.side)
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Text("12.20 — 12.26")
                            .font(.chein(.subhead, weight: .bold))
                            .foregroundStyle(CheinColor.sealInk)
                        Text(CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk").text(lang))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .l02Wrap()
                        Button {
                            promoTaps += 1
                            mode = "normal"
                            session.open(CheinLink.to("xmas-intro"))
                        } label: {
                            Text(CheinCopy(zh: "去看看", en: "Take a look").text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l02Wrap()
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                .background(CheinColor.sealInk, in: Capsule())
                        }
                        .buttonStyle(L02PressStyle())
                        .cheinHaptic(.heavy, trigger: promoTaps)
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.primaryFill)
                }
                .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.l))
                .scaleEffect(promoIn ? 1 : 0.9)
                .offset(y: promoIn ? 0 : CheinSpace.sectionTop)
                .opacity(promoIn ? 1 : 0)
                .onAppear { withAnimation(CheinMotion.push) { promoIn = true } }
                .padding(.horizontal, CheinSpace.sectionTop)
                CheinGlassClose { mode = "normal" }
                    .accessibilityLabel(Text(L02Copy.close.text(lang)))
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
                    CheinButton(CheinCopy(zh: "暂不定位", en: "Not now (location)").text(lang), kind: .secondary) {
                        mode = "normal"
                        session.say(CheinCopy(zh: "已使用默认城市：\(session.city.zh)", en: "Using default city: \(session.city.en)"), lang)
                    }
                    CheinButton(CheinCopy(zh: "同意定位", en: "Allow location").text(lang)) {
                        mode = "normal"
                        session.say(CheinCopy(zh: "已定位到上海市", en: "Located in Shanghai"), lang)
                    }
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .offset(y: locateIn ? 0 : CheinSpace.side)
            .opacity(locateIn ? 1 : 0)
            .onAppear { withAnimation(CheinMotion.push) { locateIn = true } }
            .padding(CheinSpace.side)
            .padding(.top, CheinSpace.rowHeight + CheinSpace.sectionTop)
            Spacer()
        }
    }

    private func head(_ title: CheinCopy, _ eyebrow: String) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            if lang == .zh {
                Text(eyebrow)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chevron(_ proxy: ScrollViewProxy, _ next: Int) -> some View {
        L02IconButton(system: "chevron.down", label: CheinCopy(zh: "下一屏", en: "Next screen")) {
            withAnimation(CheinMotion.push) { proxy.scrollTo(next, anchor: .top) }
        }
        .l02Bob()
        .frame(maxWidth: .infinity)
    }

    private func link(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.cardGap / 4) {
                Text(title)
                    .l02Wrap()
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .bold))
                    .accessibilityHidden(true)
            }
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L02PressStyle())
    }

    private func reco(_ proxy: ScrollViewProxy, height: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            head(CheinCopy(zh: "推荐主题", en: "Featured themes"), "EDITOR'S PICKS")
                .padding(.top, CheinSpace.rowHeight + CheinSpace.side)
            if live == "empty" {
                L02StateBox(
                    title: CheinCopy(zh: "这个城市还没有推荐主题", en: "No recommended themes in this city yet").text(lang),
                    detail: CheinCopy(zh: "换个城市看看，或者去搜索", en: "Try another city, or search").text(lang),
                    symbol: "point.topleft.down.curvedto.point.bottomright.up",
                    action: { session.open(CheinLink.to("city-picker")) },
                    actionTitle: L02Copy.switchCity.text(lang)
                )
                .padding(.top, CheinSpace.rowHeight * 2)
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text(CheinCopy(zh: "主题 THEMES", en: "Themes").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                    Spacer(minLength: CheinSpace.side)
                    link(L02Copy.all.text(lang)) { session.open(CheinLink.to("topic-list")) }
                }
                if live == "refreshing" {
                    L02RefreshPill(text: CheinCopy(zh: "正在更新推荐主题…", en: "Updating recommended themes…").text(lang))
                }
                if live == "loading" {
                    L02Skeleton(tall: true)
                        .frame(minHeight: CheinSpace.rowHeight * 4)
                } else if live == "error" {
                    L02StateBox(
                        title: CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load recommended themes").text(lang),
                        detail: L02Copy.net.text(lang),
                        symbol: "exclamationmark.triangle",
                        action: { mode = "normal" },
                        actionTitle: L02Copy.retry.text(lang)
                    )
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(L02Topics.reco) { topic in
                                Button { session.open(CheinLink.to("topic-detail")) } label: {
                                    recoCard(topic)
                                }
                                .buttonStyle(L02PressStyle())
                                .l02Rise()
                                .id(topic.id)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .scrollPosition(id: $recoID)
                    .frame(minHeight: CheinSpace.rowHeight * 5)
                    progress
                }
                chevron(proxy, 1)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: height, alignment: .top)
        .id(0)
    }

    private func recoCard(_ topic: L02Topic) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Spacer(minLength: 0)
            HStack(spacing: CheinSpace.cardGap) {
                if topic.beta {
                    tag(CheinCopy(zh: "Beta 试玩", en: "Beta play").text(lang), fill: CheinColor.warning, ink: CheinColor.primaryText)
                }
                tag(topic.tag.text(lang), fill: CheinColor.primaryFill, ink: CheinColor.primaryText)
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
        .frame(maxHeight: .infinity)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var progress: some View {
        GeometryReader { geo in
            let count = CGFloat(max(L02Topics.reco.count, 1))
            let index = CGFloat(L02Topics.reco.firstIndex(where: { $0.id == recoID }) ?? 0)
            let width = geo.size.width / count
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule()
                    .fill(CheinColor.primaryFill)
                    .frame(width: width)
                    .offset(x: width * index)
            }
        }
        .frame(height: CheinRadius.xs / 2)
        .accessibilityHidden(true)
    }

    private func nearby(_ proxy: ScrollViewProxy, height: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            head(CheinCopy(zh: "附近活动", en: "Nearby events"), "NEARBY EVENTS")
                .padding(.top, CheinSpace.rowHeight)
            HStack(alignment: .firstTextBaseline) {
                Text(L02Copy.themes.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                Spacer(minLength: CheinSpace.side)
                link(CheinCopy(zh: "官方活动", en: "Official events").text(lang)) { session.open(CheinLink.to("activity-list")) }
            }
            if live == "refreshing" {
                L02RefreshPill(text: CheinCopy(zh: "正在更新附近活动…", en: "Updating nearby events…").text(lang))
            }
            if live == "loading" {
                HStack(spacing: CheinSpace.cardGap) {
                    L02Skeleton(tall: true)
                    L02Skeleton(tall: true)
                }
                .frame(minHeight: CheinSpace.rowHeight * 4)
            } else if live == "error" {
                L02StateBox(
                    title: CheinCopy(zh: "附近活动加载失败", en: "Couldn't load nearby events").text(lang),
                    detail: L02Copy.net.text(lang),
                    symbol: "exclamationmark.triangle",
                    action: { mode = "normal" },
                    actionTitle: L02Copy.retry.text(lang)
                )
            } else if live == "empty" {
                L02StateBox(
                    title: CheinCopy(zh: "附近暂时没有主题", en: "No themes nearby right now").text(lang),
                    detail: CheinCopy(zh: "换个城市看看，或者去搜索", en: "Try another city, or search").text(lang),
                    symbol: "mappin",
                    action: { session.open(CheinLink.to("city-picker")) },
                    actionTitle: L02Copy.switchCity.text(lang)
                )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                        ForEach(L02Topics.nearby) { topic in
                            nearCard(
                                badge: topic.kind.text(lang),
                                dist: topic.dist?.text(lang),
                                title: topic.title.text(lang),
                                page: "topic-detail"
                            )
                        }
                        ForEach(L02UpcomingEvents.all) { item in
                            nearCard(badge: item.remaining.text(lang), dist: nil, title: item.name.text(lang), page: item.page)
                        }
                    }
                }
            }
            chevron(proxy, 2)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: height, alignment: .top)
        .id(1)
    }

    private func nearCard(badge: String, dist: String?, title: String, page: String) -> some View {
        Button { session.open(CheinLink.to(page)) } label: {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                ZStack(alignment: .top) {
                    CheinColor.surface
                    HStack(alignment: .top) {
                        Text(badge)
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .l02Wrap()
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(
                                CheinColor.primaryFill,
                                in: UnevenRoundedRectangle(
                                    cornerRadii: RectangleCornerRadii(
                                        topLeading: 0,
                                        bottomLeading: 0,
                                        bottomTrailing: CheinRadius.xs,
                                        topTrailing: CheinRadius.xs
                                    )
                                )
                            )
                        Spacer(minLength: CheinSpace.side)
                        if let dist {
                            Text(dist)
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l02Wrap()
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Capsule())
                                .padding(CheinSpace.side)
                        }
                    }
                }
                .frame(width: CheinSpace.rowHeight * 3 + CheinSpace.sectionTop, height: CheinSpace.rowHeight * 5)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
                Text(title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                    .frame(width: CheinSpace.rowHeight * 3 + CheinSpace.sectionTop, alignment: .leading)
            }
        }
        .buttonStyle(L02PressStyle())
        .l02Rise()
    }

    private func story(_ title: CheinCopy, _ eyebrow: String, _ lead: CheinCopy, _ body: CheinCopy, _ button: CheinCopy, _ page: String, _ proxy: ScrollViewProxy, _ index: Int, _ height: CGFloat, _ tint: Color) -> some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [tint, CheinColor.ground], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                head(title, eyebrow)
                    .padding(.top, CheinSpace.rowHeight)
                Spacer(minLength: CheinSpace.sectionTop)
                Text(lead.text(lang))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(body.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                CheinButton(button.text(lang)) { session.open(CheinLink.to(page)) }
                chevron(proxy, index + 1)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: height, alignment: .top)
        .id(index)
    }

    private func publish(_ proxy: ScrollViewProxy, height: CGFloat) -> some View {
        ZStack {
            L02Confetti()
                .allowsHitTesting(false)
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                head(CheinCopy(zh: "发布你的城市主题", en: "Publish your city theme"), "PUBLISH YOUR CITY THEME")
                    .padding(.top, CheinSpace.rowHeight)
                Spacer(minLength: CheinSpace.sectionTop)
                Text(CheinCopy(zh: "在一座城里挑几个地点，给每个地点配一个玩法——解谜、拍照打卡、问答、寻物，多个玩法串成一条路线，再写一段只属于那里的故事，就是你的城市主题。", en: "Pick a few places in a city and give each a game: puzzle, photo check-in, quiz, or hunt. String several games into a route, then write a story that belongs only there. That's your city theme.").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                CheinButton(CheinCopy(zh: "去发布", en: "Post").text(lang)) { session.open(CheinLink.to("publish")) }
                    .accessibilityLabel(Text(CheinCopy(zh: "去发布", en: "Post").text(lang)))
                chevron(proxy, 5)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: height, alignment: .top)
        .id(4)
    }

    private func xmas(_: ScrollViewProxy, height: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            head(CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol"), "CHRISTMAS CAROL")
                .padding(.top, CheinSpace.rowHeight)
                .padding(.horizontal, CheinSpace.side)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.cardGap) {
                    Button { session.open(CheinLink.to("xmas-intro")) } label: {
                        xmasIntro
                    }
                    .buttonStyle(L02PressStyle())
                    .l02Rise()
                    .accessibilityLabel(Text(CheinCopy(zh: "圣诞寻树，选一座城", en: "Christmas Tree Hunt: pick a city").text(lang)))
                    .id("intro")
                    ForEach(L02XmasCities.all) { city in
                        xmasCity(city)
                            .id(city.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, CheinSpace.side)
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $xmasID)
            .frame(minHeight: CheinSpace.rowHeight * 6)
            HStack(spacing: CheinSpace.cardGap) {
                Circle().fill((xmasID == nil || xmasID == "intro") ? CheinColor.primaryFill : CheinColor.secondaryFill).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                ForEach(L02XmasCities.all) { city in
                    Circle().fill(xmasID == city.id ? CheinColor.primaryFill : CheinColor.secondaryFill).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
        }
        .frame(minHeight: height, alignment: .top)
        .background {
            ZStack {
                LinearGradient(colors: [CheinColor.sealInk, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                L02Snow()
            }
        }
        .id(5)
    }

    private var xmasIntro: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L02PacDots()
            Spacer(minLength: 0)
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
        .frame(maxHeight: .infinity)
        .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func xmasCity(_ city: L02Xmas) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [CheinColor.sealInk, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                Text("\(city.no) / \(L02XmasCities.all.count)")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.cardGap / 2)
                    .padding(.vertical, CheinSpace.cardGap / 4)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(CheinSpace.side)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Text(city.name.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    Text(city.blurb.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                    HStack(spacing: CheinSpace.side) {
                        Text("\(city.trees) \(CheinCopy(zh: "棵树", en: "trees").text(lang))")
                        Text(city.best.text(lang))
                    }
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.ground)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { session.open(CheinLink.to("xmas-hunt")) }
            CheinButton(CheinCopy(zh: "进入", en: "Enter").text(lang)) { session.open(CheinLink.to("xmas-hunt")) }
                .padding(CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "进入\(city.name.zh)", en: "Enter \(city.name.en)").text(lang)))
        }
        .frame(width: CheinSpace.rowHeight * 5)
        .frame(maxHeight: .infinity)
        .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.card))
        .clipShape(CheinRadius.continuous(CheinRadius.card))
    }

    private var feed: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L02FillTabs(titles: [L02Copy.themes.text(lang), L02Copy.events.text(lang)], selection: $segment)
                .padding(.top, CheinSpace.side)
            if live == "loading" {
                L02Skeleton(tall: true).padding(.horizontal, CheinSpace.side)
                L02Skeleton().padding(.horizontal, CheinSpace.side)
            } else if live == "error" {
                L02StateBox(
                    title: CheinCopy(zh: segment == 0 ? "主题列表加载失败" : "活动列表加载失败", en: segment == 0 ? "Themes Couldn't load list" : "Events Couldn't load list").text(lang),
                    detail: L02Copy.net.text(lang),
                    symbol: "exclamationmark.triangle",
                    action: { mode = "normal" },
                    actionTitle: L02Copy.retry.text(lang)
                )
            } else if live == "empty" {
                L02StateBox(
                    title: CheinCopy(zh: segment == 0 ? "暂时没有主题" : "暂时没有活动", en: segment == 0 ? "No themes right now" : "None right now Events").text(lang),
                    symbol: segment == 0 ? "point.topleft.down.curvedto.point.bottomright.up" : "calendar",
                    action: nil,
                    actionTitle: nil
                )
            } else if live == "normal" || live == "refreshing" || live == "load-more-error" || live == "offline" || live == "locate" || live == "splash" || live == "promo" {
                let cards = segment == 0 ? L02Feed.topics + extra : L02Feed.activities
                ForEach(cards) { card in
                    feedCard(card)
                }
                footer
            }
        }
        .id(6)
        .padding(.bottom, CheinSpace.sectionTop)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var footer: some View {
        if moreFailed {
            L02Banner(
                text: CheinCopy(zh: segment == 0 ? "更多主题加载失败" : "更多活动加载失败", en: segment == 0 ? "More Theme failed to load" : "More Couldn't load event").text(lang),
                actionTitle: L02Copy.retry.text(lang)
            ) {
                if segment == 0 { extra = L02Feed.moreTopics }
                moreFailed = false
            }
        } else if segment == 0, extra.isEmpty {
            Text(L02Copy.loadingMore.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .l02Wrap()
                .frame(maxWidth: .infinity)
                .frame(minHeight: CheinHit.minimum)
                .onAppear { loadMore() }
        } else {
            Text(L02Copy.noMoreDot.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .l02Wrap()
                .frame(maxWidth: .infinity)
                .frame(minHeight: CheinHit.minimum)
        }
    }

    private func loadMore() {
        guard extra.isEmpty, !loadingMore, !moreFailed, live != "load-more-error" else { return }
        loadingMore = true
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.beat * 2)
            extra = L02Feed.moreTopics
            loadingMore = false
        }
    }

    private func feedCard(_ card: L02FeedCard) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { session.open(CheinLink.to(card.page)) } label: {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Spacer(minLength: 0)
                    Text(card.eyebrow.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                    Text(card.name.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    L02Flow(spacing: CheinSpace.cardGap) {
                        ForEach(card.tags, id: \.zh) { item in
                            tag(item.text(lang), fill: CheinColor.secondaryFill, ink: CheinColor.textPrimary)
                        }
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
                .background(
                    LinearGradient(colors: [CheinColor.secondaryFill, CheinColor.surface], startPoint: .top, endPoint: .bottom),
                    in: CheinRadius.continuous(CheinRadius.m)
                )
            }
            .buttonStyle(L02PressStyle())
            meta(L02Copy.price, card.priceText(lang), bold: true, chevron: false) { session.open(CheinLink.to(card.page)) }
            meta(L02Copy.time, card.time.text(lang), bold: false, chevron: false) { session.open(CheinLink.to(card.page)) }
            meta(L02Copy.place, card.place.text(lang), bold: false, chevron: true, map: true) {
                address = (card.name.text(lang), card.place.text(lang))
            }
        }
        .l02Rise()
        .padding(.horizontal, CheinSpace.side)
    }

    private func meta(_ key: CheinCopy, _ value: String, bold: Bool, chevron: Bool, map: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline) {
                Text(key.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                Spacer(minLength: CheinSpace.side)
                Text(value)
                    .font(.chein(.footnote, weight: bold ? .bold : .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                    .multilineTextAlignment(.trailing)
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .accessibilityLabel(Text(map
            ? CheinCopy(zh: "在地图中打开 \(value)", en: "Open in Maps \(value)").text(lang)
            : "\(key.text(lang)) \(value)"))
    }

    private func tag(_ title: String, fill: Color, ink: Color) -> some View {
        Text(title)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(ink)
            .l02Wrap()
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(fill, in: Capsule())
    }
}

private struct L02PacDots: View {
    @State private var step = 0
    @State private var chomp = false
    private let count = 9

    var body: some View {
        ZStack(alignment: .leading) {
            HStack(spacing: CheinSpace.side) {
                ForEach(0..<count, id: \.self) { index in
                    Circle()
                        .fill(index < step ? CheinColor.ground : (index % 4 == 3 ? CheinColor.success : CheinColor.warning))
                        .frame(
                            width: index % 4 == 3 ? CheinSpace.side : CheinRadius.xs,
                            height: index % 4 == 3 ? CheinSpace.side : CheinRadius.xs
                        )
                        .opacity(index < step ? 0 : 1)
                        .animation(CheinMotion.push, value: step)
                }
            }
            Circle()
                .fill(CheinColor.warning)
                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                .scaleEffect(chomp ? 0.72 : 1, anchor: .leading)
                .offset(x: CGFloat(step) * (CheinSpace.side + CheinRadius.xs))
                .animation(CheinMotion.pop.repeatForever(autoreverses: true), value: chomp)
                .animation(CheinMotion.push, value: step)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .task {
            chomp = true
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: L02Timing.beat)
                step = (step + 1) % (count + 2)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct L02Confetti: View {
    var body: some View {
        ZStack {
            speck(CheinColor.sealInk, -CheinSpace.rowHeight, -CheinSpace.sectionTop, false)
            speck(CheinColor.warning, CheinSpace.rowHeight, CheinSpace.side, true)
            speck(CheinColor.success, CheinSpace.sectionTop, CheinSpace.rowHeight, false)
            speck(CheinColor.accent, -CheinSpace.sectionTop, CheinSpace.rowHeight, true)
            speck(CheinColor.warning, CheinSpace.side, -CheinSpace.rowHeight, false)
            speck(CheinColor.success, -CheinSpace.side, CheinSpace.sectionTop, true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    private func speck(_ color: Color, _ x: CGFloat, _ y: CGFloat, _ late: Bool) -> some View {
        L02Speck(color: color, x: x, y: y, late: late)
    }
}

private struct L02Speck: View {
    let color: Color
    let x: CGFloat
    let y: CGFloat
    let late: Bool
    @State private var popped = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: CheinRadius.s, height: CheinRadius.s)
            .scaleEffect(popped ? 1 : 0.4)
            .opacity(popped ? 0.9 : 0.2)
            .offset(x: x, y: y)
            .animation(late ? CheinMotion.pop.repeatForever(autoreverses: true) : CheinMotion.push.repeatForever(autoreverses: true), value: popped)
            .onAppear { popped = true }
    }
}

private struct L02Snow: View {
    var body: some View {
        ZStack {
            flake(-CheinSpace.rowHeight, false)
            flake(CheinSpace.sectionTop, true)
            flake(CheinSpace.rowHeight, false)
            flake(-CheinSpace.sectionTop, true)
            flake(CheinSpace.side, false)
            flake(-CheinSpace.side, true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func flake(_ x: CGFloat, _ late: Bool) -> some View {
        L02Flake(x: x, late: late)
    }
}

private struct L02Flake: View {
    let x: CGFloat
    let late: Bool
    @State private var falling = false

    var body: some View {
        Circle()
            .fill(CheinColor.primaryFill)
            .frame(width: CheinRadius.xs, height: CheinRadius.xs)
            .offset(x: x, y: falling ? CheinSpace.rowHeight * 8 : -CheinSpace.rowHeight)
            .animation(late ? CheinMotion.glass.repeatForever(autoreverses: false) : CheinMotion.push.repeatForever(autoreverses: false), value: falling)
            .onAppear { falling = true }
    }
}
