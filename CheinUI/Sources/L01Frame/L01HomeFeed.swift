import CheinDesign
import CheinRoute
import SwiftUI

/// The scroll below the home hero (`home-feed`, `proto/pages/home-search/feed.js`, normal state):
/// full-screen pages 推荐主题 · 附近活动 · 成为俱乐部 · 成为商家 · 发布你的城市主题 · 圣诞颂歌, then the
/// 主题 / 活动 feed with its infinite list. Each page's bobbing chevron snaps to the next page.
struct L01HomeFeed: View {
    let scrollTo: (String) -> Void
    @Environment(\.cheinLoginHost) private var loginHost
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var recoID: String? = L01HomeData.reco.first?.id
    @State private var xmasID: String? = "pac"
    @State private var feedTab = 0
    @State private var moreLoaded = false
    @State private var taps = 0

    private static let order = ["l01home.reco", "l01home.nearby", "l01home.club", "l01home.shop", "l01home.pub", "l01home.xmas", "l01home.feed"]

    var body: some View {
        VStack(spacing: 0) {
            recoPage
            nearbyPage
            storyPage(
                id: Self.order[2],
                picture: L01Pictures.aClubPage,
                title: CheinCopy(zh: "成为俱乐部", en: "Start a club"),
                eyebrow: "CLUBS",
                lead: CheinCopy(zh: "把同好聚在一起。", en: "Bring like-minded people together."),
                detail: CheinCopy(zh: "建一个俱乐部，带成员去走城市主题、办线下活动。成员报名、签到和结算都在城瘾里完成。", en: "Create a club to lead members on city themes and offline events. Member sign-ups, check-ins, and settlement all happen in Chein."),
                button: CheinCopy(zh: "创建俱乐部", en: "Create club"),
                page: "clubs"
            )
            if loginHost.isPreview {
                storyPage(
                    id: Self.order[3],
                    picture: L01Pictures.aShopPage,
                    title: CheinCopy(zh: "成为商家", en: "Partner with Chein"),
                    eyebrow: "MERCHANTS",
                    lead: CheinCopy(zh: "让你的店成为城市据点。", en: "Make your store a city hub."),
                    detail: CheinCopy(zh: "玩家沿着路线走到你店门口，打卡、停留、消费。入驻后你的店会出现在附近玩家的地图和主题里。", en: "Players follow the route to your door to check in, stay, and spend. Once you join, your shop appears on nearby players’ maps and in themes."),
                    button: CheinCopy(zh: "申请入驻", en: "Apply to join"),
                    page: "merchant-intro"
                )
            }
            publishPage
            xmasPage
            feed
        }
        .cheinHaptic(.light, trigger: taps)
    }

    static func pageOrder(preview: Bool) -> [String] {
        preview ? order : order.filter { $0 != "l01home.shop" }
    }

    private func next(after id: String) -> String? {
        let pages = Self.pageOrder(preview: loginHost.isPreview)
        guard let i = pages.firstIndex(of: id), i + 1 < pages.count else { return nil }
        return pages[i + 1]
    }

    private func go(_ page: String, params: [String: String] = [:], card: Bool = true) {
        taps += 1
        session.open(page, params: params, fromCard: card)
    }

    // MARK: page frame

    /// `.home-search-page`: one screen tall, black, content placed by fractions of the height like the CSS.
    private func screenPage<Content: View>(_ id: String, @ViewBuilder content: @escaping (CGSize) -> Content) -> some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical)
            .overlay {
                GeometryReader { geo in
                    content(geo.size)
                }
            }
            .overlay(alignment: .bottom) {
                if let target = next(after: id) {
                    L01HomeChevron { scrollTo(target) }
                        .padding(.bottom, CheinSpace.side * 2)
                }
            }
            .clipped()
            .id(id)
    }

    private func head(_ title: CheinCopy, _ eyebrow: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            L01Text(title)
                .font(.chein(.title2, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if lang == .zh {
                Text(verbatim: eyebrow)
                    .font(.chein(.body, weight: .bold).width(.condensed))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, L01HomeMetric.heroSide)
    }

    private func label(_ left: CheinCopy, link: CheinCopy, page: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            L01Text(left)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
            Spacer(minLength: CheinSpace.side)
            Button { go(page, card: false) } label: {
                HStack(spacing: 2) {
                    Text(link.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .semibold))
                }
                .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01HomeFadeStyle())
        }
        .padding(.horizontal, L01HomeMetric.heroSide)
    }

    // MARK: 推荐主题

    private var recoPage: some View {
        screenPage(Self.order[0]) { size in
            ZStack(alignment: .topLeading) {
                head(CheinCopy(zh: "推荐主题", en: "Featured themes"), "EDITOR'S PICKS")
                    .offset(y: size.height * 0.152)
                label(CheinCopy(zh: "主题 THEMES", en: "Themes"), link: CheinCopy(zh: "全部", en: "All"), page: "topic-list")
                    .offset(y: size.height * 0.291 - CheinRadius.s)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: CheinRadius.s) {
                        ForEach(L01HomeData.reco) { item in
                            recoCard(item)
                                .frame(width: size.width - L01HomeMetric.heroSide - CheinSpace.titleToContent - 1, height: size.height * 0.52)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, L01HomeMetric.heroSide, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $recoID)
                .frame(height: size.height * 0.52)
                .offset(y: size.height * 0.34)
                progress(width: size.width - L01HomeMetric.heroSide * 2)
                    .padding(.horizontal, L01HomeMetric.heroSide)
                    .offset(y: size.height * 0.89)
            }
        }
    }

    private func recoCard(_ item: L01HomeData.Reco) -> some View {
        Button { go("topic-detail", params: ["id": item.id]) } label: {
            ZStack(alignment: .bottomLeading) {
                L01HomePhoto(item.picture)
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.settingsGround.opacity(0), location: 0.4),
                        .init(color: CheinColor.settingsGround.opacity(0.82), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        if item.beta {
                            L01HomeTag(text: CheinCopy(zh: "Beta 试玩", en: "Beta play"), fill: CheinColor.warning, ink: CheinColor.primaryText)
                        }
                        L01HomeTag(text: item.tag, fill: CheinColor.primaryFill, ink: CheinColor.primaryText)
                    }
                    L01Text(item.title)
                        .font(.chein(.title2, weight: .heavy))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.leading)
                        .padding(.top, CheinRadius.xs)
                        .padding(.bottom, 6)
                    L01Text(item.meta)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                        .multilineTextAlignment(.leading)
                }
                .padding(.horizontal, CheinSpace.side + 2)
                .padding(.bottom, CheinSpace.side + 4)
            }
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(item.title.text(lang) + "，" + item.meta.text(lang)))
    }

    /// `.home-search-bar`: a thumb one card wide slides along the track as the rail scrolls.
    private func progress(width: CGFloat) -> some View {
        let count = max(L01HomeData.reco.count, 1)
        let index = L01HomeData.reco.firstIndex { $0.id == recoID } ?? 0
        let thumb = width / CGFloat(count)
        return ZStack(alignment: .leading) {
            Capsule().fill(CheinColor.textPrimary.opacity(0.2))
            Capsule()
                .fill(CheinColor.textPrimary)
                .frame(width: thumb)
                .offset(x: thumb * CGFloat(index))
        }
        .frame(width: width, height: 3)
        .animation(CheinMotion.push, value: index)
        .accessibilityHidden(true)
    }

    // MARK: 附近活动

    private var nearbyPage: some View {
        screenPage(Self.order[1]) { size in
            ZStack(alignment: .topLeading) {
                head(CheinCopy(zh: "附近活动", en: "Nearby events"), "NEARBY EVENTS")
                    .offset(y: size.height * 0.152)
                label(CheinCopy(zh: "主题", en: "Themes"), link: CheinCopy(zh: "官方活动", en: "Official events"), page: "activity-list")
                    .offset(y: size.height * 0.291 - CheinRadius.s)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: CheinRadius.s) {
                        ForEach(L01HomeData.nearby) { item in
                            eventCard(item)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, L01HomeMetric.heroSide, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .frame(height: size.height * 0.52, alignment: .top)
                .offset(y: size.height * 0.34)
            }
        }
    }

    private func eventCard(_ item: L01HomeData.Event) -> some View {
        Button { go(item.page, params: ["id": item.id]) } label: {
            VStack(alignment: .leading, spacing: CheinRadius.s + 1) {
                L01HomePhoto(item.picture)
                    .frame(width: L01HomeData.eventWidth, height: L01HomeData.eventHeight)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                    .overlay(alignment: .topLeading) {
                        Text(item.badge.text(lang))
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinRadius.s - 1)
                            .padding(.vertical, 5)
                            .background(
                                CheinColor.primaryFill,
                                in: UnevenRoundedRectangle(bottomTrailingRadius: 9, topTrailingRadius: 9, style: .continuous)
                            )
                            .padding(.top, CheinRadius.s + 1)
                    }
                    .overlay(alignment: .topTrailing) {
                        if let distance = item.distance {
                            Text(verbatim: distance)
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(CheinColor.settingsGround.opacity(0.5), in: Capsule())
                                .padding(.top, CheinRadius.s + 1)
                                .padding(.trailing, 9)
                        }
                    }
                L01Text(item.title)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .frame(width: L01HomeData.eventWidth, alignment: .leading)
            }
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(item.title.text(lang) + "，" + item.badge.text(lang)))
    }

    // MARK: 成为俱乐部 / 成为商家

    private func storyPage(id: String, picture: String, title: CheinCopy, eyebrow: String, lead: CheinCopy, detail: CheinCopy, button: CheinCopy, page: String) -> some View {
        screenPage(id) { size in
            ZStack(alignment: .topLeading) {
                L01HomePhoto(picture)
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.settingsGround.opacity(0.55), location: 0),
                        .init(color: CheinColor.settingsGround.opacity(0.1), location: 0.4),
                        .init(color: CheinColor.settingsGround.opacity(0.85), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                head(title, eyebrow)
                    .offset(y: size.height * 0.152)
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 0)
                    copyBlock(lead: lead, detail: detail, button: button) {
                        taps += 1
                        session.open(page)
                    }
                }
                .padding(.bottom, size.height * 0.16)
            }
        }
    }

    private func copyBlock(lead: CheinCopy?, detail: CheinCopy, button: CheinCopy, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let lead {
                L01Text(lead)
                    .font(.chein(.title1, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.bottom, CheinRadius.s - 1)
            }
            L01Text(detail)
                .font(.chein(.subhead))
                .lineSpacing(6)
                .foregroundStyle(CheinColor.textPrimary.opacity(0.82))
            Button(action: action) {
                Text(button.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.titleToContent + 5)
                    .frame(minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L01PressStyle())
            .padding(.top, CheinSpace.side + 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, L01HomeMetric.heroSide)
    }

    // MARK: 发布你的城市主题

    private var publishPage: some View {
        screenPage(Self.order[4]) { size in
            ZStack(alignment: .topLeading) {
                CheinColor.settingsGround
                L01HomeConfetti()
                head(CheinCopy(zh: "发布你的城市主题", en: "Publish your city theme"), "PUBLISH YOUR CITY THEME")
                    .offset(y: size.height * 0.152)
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 0)
                    copyBlock(
                        lead: nil,
                        detail: CheinCopy(zh: "在一座城里挑几个地点，给每个地点配一个玩法——解谜、拍照打卡、问答、寻物，多个玩法串成一条路线，再写一段只属于那里的故事，就是你的城市主题。", en: "Pick a few places in a city and give each a game: puzzle, photo check-in, quiz, or hunt. String several games into a route, then write a story that belongs only there. That's your city theme."),
                        button: CheinCopy(zh: "去发布", en: "Post")
                    ) {
                        taps += 1
                        session.open("publish")
                    }
                }
                .padding(.bottom, size.height * 0.16)
            }
        }
    }

    // MARK: 圣诞颂歌

    private var xmasPage: some View {
        screenPage(Self.order[5]) { size in
            ZStack(alignment: .topLeading) {
                RadialGradient(
                    colors: [CheinColor.textPrimary.opacity(0.14), CheinColor.textPrimary.opacity(0.04), CheinColor.settingsGround],
                    center: .top,
                    startRadius: 0,
                    endRadius: size.height * 0.9
                )
                head(CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol"), "CHRISTMAS CAROL")
                    .offset(y: size.height * 0.152)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: CheinRadius.s) {
                        pacCard.id("pac")
                        ForEach(L01HomeData.xmas) { city in
                            xmasCard(city).id(city.id)
                        }
                    }
                    .scrollTargetLayout()
                    .frame(height: size.height * 0.64)
                }
                .contentMargins(.horizontal, L01HomeMetric.heroSide, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $xmasID)
                .frame(height: size.height * 0.64)
                .offset(y: size.height * 0.27)
                xmasDots
                    .frame(width: size.width)
                    .offset(y: size.height * 0.95 - CheinRadius.xs)
                L01HomeSnow()
                    .allowsHitTesting(false)
            }
        }
    }

    private var pacCard: some View {
        Button { go("xmas-intro") } label: {
            ZStack(alignment: .bottomLeading) {
                CheinColor.settingsGround
                L01HomePacRow()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                VStack(alignment: .leading, spacing: 6) {
                    L01Text(CheinCopy(zh: "选一座城，去找圣诞树", en: "Pick a city and go find Christmas trees"))
                        .font(.chein(.title2, weight: .heavy))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(
                        zh: "\(L01HomeData.xmas.count) 座城、\(L01HomeData.treeTotal) 棵树，一路走一路收集。往左滑选城。",
                        en: "\(L01HomeData.xmas.count) cities, \(L01HomeData.treeTotal) trees, collect as you walk. Swipe left to pick a city."
                    ))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.88))
                    L01Text(CheinCopy(zh: "改编自狄更斯《圣诞颂歌》（1843）", en: "Adapted from Dickens' A Christmas Carol (1843)"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.55))
                        .padding(.top, 2)
                }
                .multilineTextAlignment(.leading)
                .padding(CheinSpace.side + 1)
            }
            .frame(width: L01HomeData.xmasWidth)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "圣诞寻树，选一座城", en: "Christmas Tree Hunt: pick a city").text(lang)))
    }

    private func xmasCard(_ city: L01HomeData.XmasCity) -> some View {
        ZStack(alignment: .bottomLeading) {
            Button { go("xmas-hunt", params: ["city": city.id]) } label: {
                L01HomePhoto(city.picture)
                    .overlay(alignment: .topTrailing) {
                        Text(verbatim: "\(city.no) / \(L01HomeData.xmas.count)")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(CheinColor.settingsGround.opacity(0.45), in: CheinRadius.continuous(CheinRadius.xs))
                            .padding(CheinRadius.s)
                    }
            }
            .buttonStyle(L01PressStyle())
            .accessibilityLabel(Text(city.name.text(lang)))
            VStack(alignment: .leading, spacing: 0) {
                L01Text(city.name)
                    .font(.chein(.title2, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(city.blurb)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.88))
                    .padding(.top, 6)
                HStack(spacing: CheinRadius.s) {
                    Text(CheinCopy(zh: "\(city.trees) 棵树", en: "\(city.trees) trees").text(lang))
                    Text(city.best.text(lang))
                }
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
                .padding(.top, CheinRadius.xs)
                Button { go("xmas-hunt", params: ["city": city.id]) } label: {
                    Text(CheinCopy(zh: "进入", en: "Enter").text(lang))
                        .font(.chein(.subhead, weight: .heavy))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.titleToContent + 1)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L01PressStyle())
                .padding(.top, CheinRadius.s)
                .accessibilityLabel(Text(CheinCopy(zh: "进入\(city.name.zh)", en: "Enter \(city.name.en)").text(lang)))
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, CheinSpace.side + 1)
            .padding(.top, CheinSpace.rowHeight - 4)
            .padding(.bottom, CheinSpace.side + 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.settingsGround.opacity(0), location: 0),
                        .init(color: CheinColor.settingsGround.opacity(0.55), location: 0.38),
                        .init(color: CheinColor.settingsGround.opacity(0.85), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
            )
        }
        .frame(width: L01HomeData.xmasWidth)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
    }

    private var xmasDots: some View {
        let ids = ["pac"] + L01HomeData.xmas.map(\.id)
        return HStack(spacing: 5) {
            ForEach(ids, id: \.self) { id in
                Capsule()
                    .fill(id == xmasID ? CheinColor.textPrimary : CheinColor.textTertiary)
                    .frame(width: id == xmasID ? 16 : 6, height: 6)
            }
        }
        .animation(CheinMotion.push, value: xmasID)
        .accessibilityHidden(true)
    }

    // MARK: 主题 / 活动 feed

    private var feed: some View {
        VStack(spacing: 0) {
            L01HomeFillTabs(
                titles: [CheinCopy(zh: "主题", en: "Themes"), CheinCopy(zh: "活动", en: "Events")],
                index: $feedTab
            )
            Color.clear.frame(height: CheinSpace.side + 2).accessibilityHidden(true)
            if feedTab == 0 {
                list(L01HomeData.feedTopics + (moreLoaded ? L01HomeData.moreTopics : []), kind: .topic)
                    .transition(.opacity)
                endMarker(loading: !moreLoaded) {
                    guard !moreLoaded else { return }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 700_000_000)
                        withAnimation(CheinMotion.push) { moreLoaded = true }
                    }
                }
            } else {
                list(L01HomeData.feedActivities, kind: .activity)
                    .transition(.opacity)
                endMarker(loading: false) {}
            }
        }
        .padding(.top, CheinSpace.side + 4)
        .padding(.bottom, CheinSpace.sectionTop + CheinSpace.rowHeight)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 9, alignment: .top)
        .animation(CheinMotion.push, value: feedTab)
        .id(Self.order[6])
    }

    private func list(_ items: [L01HomeData.FeedItem], kind: L01HomeData.Kind) -> some View {
        LazyVStack(spacing: CheinSpace.titleToContent + 2) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                feedItem(item, kind: kind)
                    .modifier(L01HomeRise(index: index))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func feedItem(_ item: L01HomeData.FeedItem, kind: L01HomeData.Kind) -> some View {
        let page = kind == .activity ? "activity-detail" : "topic-detail"
        return VStack(spacing: 3) {
            Button { go(page, params: ["id": item.id]) } label: {
                ZStack(alignment: .bottomLeading) {
                    L01HomePhoto(item.picture)
                    LinearGradient(
                        stops: [
                            .init(color: CheinColor.settingsGround.opacity(0), location: 0.3),
                            .init(color: CheinColor.settingsGround.opacity(0.72), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    VStack(alignment: .leading, spacing: 0) {
                        L01Text(item.eyebrow)
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
                        L01Text(item.name)
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.top, 2)
                            .padding(.bottom, 6)
                        HStack(spacing: 6) {
                            ForEach(item.tags.indices, id: \.self) { i in
                                L01HomeTag(text: item.tags[i], fill: CheinColor.textPrimary.opacity(0.18), ink: CheinColor.textPrimary)
                            }
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, CheinSpace.side - 2)
                    .padding(.bottom, CheinRadius.s)
                }
                .frame(height: 200)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .contentShape(CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(L01PressStyle())
            .accessibilityLabel(Text(item.eyebrow.text(lang) + "，" + item.name.text(lang)))
            VStack(spacing: 0) {
                statusRow(CheinCopy(zh: "价格", en: "Price"), value: price(item.price), bold: true) { go(page, params: ["id": item.id]) }
                Divider().overlay(CheinColor.textTertiary)
                statusRow(CheinCopy(zh: "时间", en: "Time"), value: item.time, bold: false) { go(page, params: ["id": item.id]) }
                Divider().overlay(CheinColor.textTertiary)
                statusRow(CheinCopy(zh: "地点", en: "Place"), value: item.place, bold: false, chevron: true) {
                    taps += 1
                    session.menu = addressMenu(name: item.name, place: item.place)
                }
                .cheinMenuSource()
                .accessibilityLabel(Text(CheinCopy(zh: "在地图中打开 \(item.place.zh)", en: "Open in Maps: \(item.place.en)").text(lang)))
            }
            .padding(.horizontal, CheinRadius.s)
        }
    }

    private func statusRow(_ key: CheinCopy, value: CheinCopy, bold: Bool, chevron: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
                L01Text(key)
                    .foregroundStyle(CheinColor.textTertiary)
                Spacer(minLength: CheinRadius.s)
                L01Text(value)
                    .fontWeight(bold ? .bold : .regular)
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.trailing)
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .font(.chein(.footnote))
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01HomeFadeStyle())
    }

    private func price(_ value: Int) -> CheinCopy {
        value > 0 ? CheinCopy(zh: "¥\(value) 起", en: "From ¥\(value)") : CheinCopy(zh: "免费", en: "Free")
    }

    /// `hs-addr`: the place, then the map apps on this phone and 复制地址 (only with a real address). Only a refused app gets a message.
    private func addressMenu(name: CheinCopy, place: CheinCopy) -> L01Menu {
        let owner = session
        let shownPlace = place.text(lang)
        let shownName = name.text(lang)
        let apps = CheinData.samplesAllowed ? CheinMapApp.allCases : CheinMapApp.installed()
        let rows = apps.map { app in
            L01MenuItem(title: app.title) { [weak owner] in
                Task { @MainActor in
                    guard await !app.open(name: shownName, address: shownPlace) else { return }
                    owner?.toast(app.failure)
                }
            }
        }
        // No address (empty or "—"): no line under the name and no 复制地址.
        let address = CheinMapApp.usable(shownPlace)
        var items = rows
        if let address {
            items.append(L01MenuItem(title: CheinCopy(zh: "复制地址", en: "Copy address")) { [weak owner] in
                // The place on the menu, written before the message says it was copied.
                CheinShareTargets.copy(address)
                owner?.toast(CheinCopy(zh: "地址已复制", en: "Address copied"))
            })
        }
        return L01Menu(
            title: name,
            message: address == nil ? nil : place,
            items: items
        )
    }

    private func endMarker(loading: Bool, onShow: @escaping () -> Void) -> some View {
        HStack(spacing: CheinRadius.xs) {
            if loading {
                ProgressView()
                    .controlSize(.small)
                    .tint(CheinColor.textTertiary)
            }
            L01Text(loading ? CheinCopy(zh: "正在加载更多", en: "Loading more") : CheinCopy(zh: "· 没有更多了 ·", en: "· No more ·"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .padding(.bottom, CheinSpace.side + 4)
        .onAppear(perform: onShow)
    }
}

// MARK: - pieces

/// `.home-search-tag`: a small capsule label.
struct L01HomeTag: View {
    let text: CheinCopy
    let fill: Color
    let ink: Color
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(text.text(lang))
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(fill, in: Capsule())
    }
}

/// `.home-search-chev`: a 44 pt glass circle with a down chevron that bobs 6 pt every 1.8 s.
private struct L01HomeChevron: View {
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let bob = reduceMotion ? 0 : (1 - cos(t * 2 * .pi / 1.8)) * 3
            Button(action: action) {
                Image(systemName: "chevron.down")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(L01PressStyle(scale: 0.9))
            .opacity(0.7)
            .offset(y: bob)
        }
        .accessibilityLabel(Text(CheinCopy(zh: "下一屏", en: "Next screen").text(lang)))
    }
}

/// `cyt-fill` tabs: equal-width labels, a 36 pt bar that springs under the selection, hairline below.
private struct L01HomeFillTabs: View {
    let titles: [CheinCopy]
    @Binding var index: Int
    @Environment(\.cheinLang) private var lang
    @Namespace private var bar

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    index = i
                } label: {
                    Text(titles[i].text(lang))
                        .font(.chein(.subhead, weight: index == i ? .bold : .semibold))
                        .foregroundStyle(index == i ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .overlay(alignment: .bottom) {
                            if index == i {
                                Capsule()
                                    .fill(CheinColor.textPrimary)
                                    .frame(width: 36, height: 3)
                                    .matchedGeometryEffect(id: "bar", in: bar)
                                    .offset(y: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01HomeFadeStyle())
                .accessibilityAddTraits(index == i ? [.isSelected, .isButton] : .isButton)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(CheinColor.textPrimary.opacity(0.08)).frame(height: 1)
        }
        .animation(CheinMotion.pop, value: index)
        .cheinHaptic(.selection, trigger: index)
    }
}

/// `.home-search-dots` on 发布: 26 coloured dots that pop between 0.4× and 1× on a 2.4 s cycle.
private struct L01HomeConfetti: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let tones = [CheinColor.textSecondary, CheinColor.warning, CheinColor.success, CheinColor.accent, CheinColor.textTertiary]
        return TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                for i in 0..<26 {
                    let delay = Double(i % 7) * 0.3
                    let wave = (sin((t + delay) * .pi / 2.4) + 1) / 2
                    let k = reduceMotion ? 0.8 : 0.4 + 0.6 * wave
                    let d = 10 * k
                    let x = CGFloat((i * 37) % 100) / 100 * size.width
                    let y = CGFloat((i * 53) % 100) / 100 * size.height
                    let rect = CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)
                    ctx.fill(Path(ellipseIn: rect), with: .color(tones[i % tones.count].opacity(0.2 + 0.7 * k)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `.home-search-snow`: 26 flakes falling at 6–11 s per screen.
private struct L01HomeSnow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                for i in 0..<26 {
                    let flake = CGFloat(3 + (i % 4) * 2)
                    let duration = Double(6 + i % 6)
                    let delay = Double(i % 9)
                    let progress = ((t + delay).truncatingRemainder(dividingBy: duration)) / duration
                    let x = CGFloat((i * 41) % 100) / 100 * size.width
                    let y = CGFloat(progress) * (size.height + 20) - 10
                    let rect = CGRect(x: x, y: y, width: flake, height: flake)
                    ctx.fill(Path(ellipseIn: rect), with: .color(CheinColor.textPrimary.opacity(0.4 + Double(i % 5) / 10)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// `.home-search-pac`: Pac-Man eats the dots across the Christmas card, one step every 420 ms.
private struct L01HomePacRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.42)) { context in
            let step = reduceMotion ? 0 : Int(context.date.timeIntervalSinceReferenceDate / 0.42) % 11
            ZStack(alignment: .topLeading) {
                ForEach(0..<9, id: \.self) { i in
                    let big = i % 4 == 3
                    Circle()
                        .fill(big ? CheinColor.success : CheinColor.warning)
                        .frame(width: big ? 16 : 8, height: big ? 16 : 8)
                        .opacity(i < step ? 0 : 1)
                        .offset(x: CGFloat(24 + i * 30), y: big ? 176 : 180)
                }
                L01HomePacMan(open: step.isMultiple(of: 2))
                    .fill(CheinColor.warning)
                    .frame(width: 26, height: 26)
                    .offset(x: CGFloat(4 + step * 30), y: 172)
                    .animation(CheinMotion.glass, value: step)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct L01HomePacMan: Shape {
    var open: Bool

    func path(in rect: CGRect) -> Path {
        let mouth: Double = open ? 30 : 4
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        path.move(to: center)
        path.addArc(center: center, radius: min(rect.width, rect.height) / 2, startAngle: .degrees(mouth), endAngle: .degrees(360 - mouth), clockwise: false)
        path.closeSubpath()
        return path
    }
}

// MARK: - data (proto/pages/home-search/00-shared.js `hs`)

enum L01HomeData {
    enum Kind { case topic, activity }

    struct Reco: Identifiable {
        let id: String
        let title: CheinCopy
        let tag: CheinCopy
        let meta: CheinCopy
        let beta: Bool
        let seed: Int
    }

    struct Event: Identifiable {
        let id: String
        let title: CheinCopy
        let badge: CheinCopy
        let distance: String?
        let page: String
        let seed: Int
    }

    struct XmasCity: Identifiable {
        let id: String
        let no: Int
        let name: CheinCopy
        let blurb: CheinCopy
        let trees: Int
        let best: CheinCopy
        let seed: Int
    }

    struct FeedItem: Identifiable {
        let id: String
        let name: CheinCopy
        let eyebrow: CheinCopy
        let tags: [CheinCopy]
        let price: Int
        let time: CheinCopy
        let place: CheinCopy
        let seed: Int
    }

    static let eventWidth: CGFloat = 219
    static let eventHeight: CGFloat = 307
    static let xmasWidth: CGFloat = 309

    private static let free = CheinCopy(zh: "自由探索", en: "Free Explore")
    private static let orienteering = CheinCopy(zh: "城市定向", en: "City Orienteering")
    private static let always = CheinCopy(zh: "长期开放", en: "Open long term")

    static let reco: [Reco] = {
        let metas = [
            CheinCopy(zh: "上海 · 4 个据点 · 约 4 小时", en: "Shanghai · 4 stops · About 4 hours"),
            CheinCopy(zh: "上海 · 4 个镜头 · 约 5 小时", en: "Shanghai · 4 shots · About 5 hours"),
            CheinCopy(zh: "浦东 · 4 座方舟 · 约 6 小时", en: "Pudong · 4 arks · about 6 hours"),
            CheinCopy(zh: "上海 · 5 个任务 · 约 3 小时", en: "Shanghai · 5 tasks · About 3 hours")
        ]
        return L01Fixtures.topics.prefix(4).enumerated().map { i, topic in
            Reco(id: topic.id, title: topic.title, tag: topic.tag, meta: metas[i], beta: i == 1, seed: i)
        }
    }()

    static let nearby: [Event] = [
        Event(id: "t1", title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), badge: free, distance: "1.2km", page: "topic-detail", seed: 0),
        Event(id: "t2", title: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), badge: free, distance: "2.8km", page: "topic-detail", seed: 1),
        Event(id: "t5", title: CheinCopy(zh: "中年的一天", en: "A day in midlife"), badge: orienteering, distance: "3.5km", page: "topic-detail", seed: 6),
        Event(id: "a3", title: CheinCopy(zh: "寻宝猎人 · 豫园站", en: "Treasure Hunter · Yu Garden stop"), badge: CheinCopy(zh: "3 天后开始", en: "Starts in 3 days"), distance: nil, page: "activity-detail", seed: 3)
    ]

    static let xmas: [XmasCity] = [
        XmasCity(id: "sh", no: 1, name: CheinCopy(zh: "上海 · 外滩到武康路", en: "Shanghai · the Bund to Wukang Road"), blurb: CheinCopy(zh: "沿着外滩的灯，一路找到武康路尽头那棵最高的树。", en: "Follow the Bund's lights to the tallest tree at the end of Wukang Road."), trees: 12, best: CheinCopy(zh: "最佳 18:00 后", en: "Best after 18:00"), seed: 5),
        XmasCity(id: "bj", no: 2, name: CheinCopy(zh: "北京 · 三里屯到国贸", en: "Beijing · Sanlitun to Guomao"), blurb: CheinCopy(zh: "在胡同与玻璃幕墙之间，听见第一声颂歌。", en: "Between the hutong and the glass curtain wall, hear the first carol."), trees: 9, best: CheinCopy(zh: "最佳 17:30 后", en: "Best after 17:30"), seed: 7),
        XmasCity(id: "gz", no: 3, name: CheinCopy(zh: "广州 · 沙面到花城", en: "Guangzhou · Shamian to Huacheng"), blurb: CheinCopy(zh: "南方没有雪，但有一整条会发光的江。", en: "No snow in the south, but a whole river that glows."), trees: 7, best: CheinCopy(zh: "最佳 19:00 后", en: "Best after 19:00"), seed: 9)
    ]

    static var treeTotal: Int { xmas.reduce(0) { $0 + $1.trees } }

    static let feedTopics: [FeedItem] = [
        FeedItem(id: "t1", name: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), eyebrow: free, tags: [CheinCopy(zh: "美食", en: "Food"), CheinCopy(zh: "老街", en: "Old street"), CheinCopy(zh: "4 小时", en: "4 hr")], price: 39, time: always, place: CheinCopy(zh: "黄浦区 · 云南南路", en: "Huangpu District · South Yunnan Road"), seed: 0),
        FeedItem(id: "t2", name: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), eyebrow: free, tags: [CheinCopy(zh: "摄影", en: "Photography"), CheinCopy(zh: "苏州河", en: "Suzhou Creek")], price: 49, time: always, place: CheinCopy(zh: "静安区 · 苏州河", en: "Jing'an District · Suzhou Creek"), seed: 1),
        FeedItem(id: "t3", name: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), eyebrow: orienteering, tags: [CheinCopy(zh: "生存", en: "Survival"), CheinCopy(zh: "室内", en: "Indoor")], price: 59, time: CheinCopy(zh: "12月13日 10:00", en: "Dec 13 10:00"), place: CheinCopy(zh: "浦东新区 · 陆家嘴", en: "Pudong New Area · Lujiazui"), seed: 2),
        FeedItem(id: "t5", name: CheinCopy(zh: "中年的一天", en: "A day in midlife"), eyebrow: CheinCopy(zh: "城市剧情", en: "City story"), tags: [CheinCopy(zh: "剧情", en: "Story"), CheinCopy(zh: "3 小时", en: "3 hr")], price: 39, time: always, place: CheinCopy(zh: "徐汇区 · 武康路", en: "Xuhui District · Wukang Road"), seed: 6)
    ]

    static let moreTopics: [FeedItem] = [
        FeedItem(id: "t4", name: CheinCopy(zh: "反预制人生实验", en: "Anti-prefab Life Experiment"), eyebrow: free, tags: [CheinCopy(zh: "反套路", en: "Anti-routine")], price: 29, time: always, place: CheinCopy(zh: "长宁区 · 愚园路", en: "Changning District · Yuyuan Road"), seed: 3),
        FeedItem(id: "t6", name: CheinCopy(zh: "城市相机", en: "City Camera"), eyebrow: CheinCopy(zh: "玩法", en: "Games"), tags: [CheinCopy(zh: "拍照", en: "Take photo"), CheinCopy(zh: "2 小时", en: "2 hr")], price: 0, time: always, place: CheinCopy(zh: "黄浦区 · 外滩", en: "Huangpu District · The Bund"), seed: 8)
    ]

    static let feedActivities: [FeedItem] = [
        FeedItem(id: "a1", name: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), eyebrow: CheinCopy(zh: "官方活动", en: "Official events"), tags: [CheinCopy(zh: "夜游", en: "Night tours"), CheinCopy(zh: "剩 6 席", en: "6 spots left")], price: 68, time: CheinCopy(zh: "今晚 19:30", en: "Tonight 19:30"), place: CheinCopy(zh: "黄浦区 · 外滩", en: "Huangpu District · The Bund"), seed: 5),
        FeedItem(id: "a2", name: CheinCopy(zh: "城市相机漫步", en: "City Camera walk"), eyebrow: CheinCopy(zh: "俱乐部活动", en: "Club events"), tags: [CheinCopy(zh: "免费", en: "Free"), CheinCopy(zh: "摄影", en: "Photography")], price: 0, time: CheinCopy(zh: "周六 14:00", en: "Sat 14:00"), place: CheinCopy(zh: "徐汇区 · 武康路", en: "Xuhui District · Wukang Road"), seed: 8),
        FeedItem(id: "a3", name: CheinCopy(zh: "寻宝猎人", en: "Treasure Hunter"), eyebrow: CheinCopy(zh: "官方活动", en: "Official events"), tags: [CheinCopy(zh: "亲子", en: "Family"), CheinCopy(zh: "剩 12 席", en: "12 spots left")], price: 88, time: CheinCopy(zh: "周日 10:00", en: "Sun 10:00"), place: CheinCopy(zh: "黄浦区 · 豫园", en: "Huangpu District · Yu Garden"), seed: 3)
    ]
}
