import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// 首页 — proto/integrated-1218 `core/zzz-a1-roots-1219f.js` (home H) with the embedded `home-feed` from
/// `home-search/zzz-a1-1219f.js`: the 冬季·老城 印章册, 开始探索, 我的票夹, then 推荐主题 / 附近 / 季节限定 / 发起 / 发现.
/// Reference: handoff/parity-ref-1220/home.png. Live builds show only what the server answers: no sample stamps,
/// unread counts or ticket counts.
struct HomePage: View {
    @Environment(\.l01Account) private var source
    let state: String
    @Environment(\.cheinLoginHost) private var loginHost
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @AppStorage(L01HomeCity.storageKey) private var previewCity = L01HomeCity.fallback
    @AppStorage("homeIndex.manualCity") private var manualCity = ""
    private var cityKey: String { loginHost.isPreview ? previewCity : L01HomeCity.selected(manualCity) }
    @State private var citySheet = false
    @State private var taps = 0
    @State private var retries = 0
    @State private var feedKind = 0
    @State private var live: CheinLoad<L01LiveTemplates>? = nil
    @State private var locateAlert = false
    @State private var privacySheet = false

    private var preview: Bool { loginHost.isPreview }
    private var signedOut: Bool { source.profileState(state) == "signed-out" }
    private func t(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                switch state {
                case "loading": skeleton
                case "error": failure
                default: content
                }
            }
            .padding(.top, 10)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .background(CheinSealTone.ground.ignoresSafeArea())
        .sheet(isPresented: $citySheet) {
            L01HomeCitySheet(isPresented: $citySheet)
                .environmentObject(session)
                .environment(\.cheinLang, lang)
        }
        .alert(t("允许“城瘾”使用你的位置？", "Allow “Chein” to use your location?"), isPresented: $locateAlert) {
            Button(t("使用 App 时允许", "Allow While Using App")) { located(true) }
            Button(t("允许一次", "Allow Once")) { located(true) }
            Button(t("不允许", "Don’t Allow"), role: .cancel) { located(false) }
        } message: {
            Text(t("用来确定首页城市和附近的主题。", "Used to set your home city and nearby themes."))
        }
        .sheet(isPresented: $privacySheet) { privacyCard }
        .onAppear {
            locateAlert = state == "locate"
            privacySheet = state == "privacy"
        }
        .task { await load() }
        .cheinHaptic(.light, trigger: taps)
        .cheinHaptic(.success, trigger: retries)
    }

    private func go(_ page: String, params: [String: String] = [:]) {
        taps += 1
        session.open(page, params: params, fromCard: !params.isEmpty)
    }

    // MARK: toolbar (d.nav: city · 首页 · search · bell)

    private var topBar: some View {
        ZStack {
            Text(t("首页", "Home"))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinSealTone.ink)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 12) {
                Button {
                    taps += 1
                    citySheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.chein(.footnote, weight: .semibold))
                            .opacity(0.8)
                        Text(L01HomeCity.short(cityKey, lang))
                            .font(.chein(.body, weight: .semibold))
                        Image(systemName: "chevron.down")
                            .font(.chein(.caption, weight: .semibold))
                            .opacity(0.8)
                    }
                    .foregroundStyle(CheinSealTone.ink)
                    .padding(.leading, 12)
                    .padding(.trailing, 14)
                    .frame(minHeight: CheinHit.minimum)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(CheinSealTone.ink.opacity(0.12), lineWidth: 0.5))
                    .contentShape(Capsule())
                }
                .buttonStyle(CheinSealPressStyle())
                .accessibilityIdentifier("home.city")
                .accessibilityLabel(Text(t("切换城市：\(cityKey)", "Switch city: \(L01HomeCity.short(cityKey, .en))")))
                Spacer(minLength: 0)
                glassCircle("magnifyingglass", label: t("搜索", "Search"), id: "home.search") { go("search") }
                glassCircle("bell", label: preview ? t("通知，3 条未读", "Notifications, 3 unread") : t("通知", "Notifications"),
                            id: "home.notifications", badge: preview ? 3 : nil) { go("notifications") }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 4)
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(CheinSealTone.ground.opacity(0.55))
                .ignoresSafeArea(edges: .top)
                .opacity(session.contentScrolled ? 1 : 0)
                .animation(CheinMotion.glass, value: session.contentScrolled)
        }
    }

    private func glassCircle(_ symbol: String, label: String, id: String, badge: Int? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .medium))
                .foregroundStyle(CheinSealTone.ink)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(CheinSealTone.ink.opacity(0.12), lineWidth: 0.5))
                .overlay(alignment: .topTrailing) {
                    if let badge {
                        Text(verbatim: "\(badge)")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(CheinSealTone.accent, in: Capsule())
                            .offset(x: 4, y: -4)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(CheinSealPressStyle())
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(id)
    }

    // MARK: hero (A1.passport · a1-homebar · 我的票夹)

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01HomeSealBook(progress: preview && !signedOut ? .sample : nil, signedOut: signedOut) {
                go(signedOut ? "login" : "stamp-set")
            }
            Group {
                if signedOut {
                    CheinSealPrimaryButton(t("登录", "Sign in")) { go("login") }
                        .accessibilityIdentifier("home.signIn")
                } else {
                    CheinSealPrimaryButton(t("开始探索", "Start exploring"), symbol: "safari") {
                        taps += 1
                        session.select(tab: .roam)
                    }
                    .accessibilityIdentifier("home.explore")
                }
            }
            .padding(.horizontal, CheinSealMetric.side)
            .padding(.top, 16)
            CheinSealList([heroRow])
                .padding(.top, 20)
            feed
        }
    }

    private var heroRow: CheinSealRowModel {
        if signedOut {
            return CheinSealRowModel(id: "browse", lead: .icon("safari.fill", tint: CheinSealTone.tileStone), title: t("先逛逛", "Look around first"),
                                     subtitle: AnyView(Text(t("不登录也能看主题和活动", "Browse themes and events without signing in"))),
                                     dense: true, action: { taps += 1; session.select(tab: .roam) })
        }
        return CheinSealRowModel(id: "tickets", lead: .icon("ticket.fill", tint: CheinSealTone.seal), title: t("我的票夹", "My tickets"),
                                 value: preview ? t("2 张待使用", "2 to use") : nil, dense: true, action: { go("ticket-wallet") })
    }

    // MARK: embedded home-feed

    private var feed: some View {
        VStack(alignment: .leading, spacing: 0) {
            recommended
                .padding(.top, 36)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("l01scroll")).minY } action: { session.noteFeed($0) }
            if preview {
                nearby.padding(.top, CheinSealMetric.section)
                seasonal.padding(.top, CheinSealMetric.section)
            }
            start.padding(.top, CheinSealMetric.section)
            if preview {
                discover.padding(.top, CheinSealMetric.section)
            }
        }
    }

    private struct Reco: Identifiable {
        let id: String
        let title: String
        let tag: String
        let meta: String
        let beta: Bool
        let local: String
        let coverURL: String?
    }

    private var recoItems: [Reco] {
        if case .loaded(let value)? = live {
            return value.themes.prefix(4).map {
                Reco(id: $0.id, title: $0.title, tag: lang == .en ? $0.tagEn : $0.tagZh, meta: lang == .en ? $0.metaEn : $0.metaZh,
                     beta: false, local: "", coverURL: $0.coverURL)
            }
        }
        guard preview else { return [] }
        return L01HomeData.reco.map {
            Reco(id: $0.id, title: $0.title.text(lang), tag: $0.tag.text(lang), meta: $0.meta.text(lang), beta: $0.beta,
                 local: L01Pictures.topic($0.id), coverURL: nil)
        }
    }

    @ViewBuilder private var recommended: some View {
        let items = recoItems
        VStack(alignment: .leading, spacing: 12) {
            CheinSealSectionHeader(t("推荐主题", "Featured themes"), more: t("全部", "All")) { go("topic-list") }
                .accessibilityIdentifier("home.feed")
            if items.isEmpty, case .loading? = live {
                ScrollView(.horizontal) {
                    HStack(spacing: 14) {
                        ForEach(0..<2, id: \.self) { i in
                            L01HomeShimmer(delay: Double(i) * 0.08, radius: 14).frame(width: 228, height: 300)
                        }
                    }
                    .padding(.horizontal, CheinSealMetric.side)
                }
                .scrollDisabled(true)
            } else if !items.isEmpty {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(items) { item in recoCard(item) }
                    }
                    .scrollTargetLayout()
                    .padding(.top, 4)
                    .padding(.bottom, 8)
                }
                .contentMargins(.horizontal, CheinSealMetric.side, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
            }
        }
    }

    private func recoCard(_ item: Reco) -> some View {
        Button { go("topic-detail", params: ["id": item.id]) } label: {
            VStack(alignment: .leading, spacing: 0) {
                CheinStamp(width: 228, height: 270) {
                    L01LivePicture(local: item.local, url: item.coverURL)
                }
                .padding(.bottom, 12)
                CheinSealDot(item.beta ? t("Beta 试玩", "Beta trial") : item.tag, tone: item.beta ? CheinSealTone.warn : CheinSealTone.accent)
                    .padding(.bottom, 4)
                Text(verbatim: item.title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinSealTone.ink)
                    .lineLimit(2)
                Text(verbatim: item.meta)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinSealTone.ink2)
                    .lineLimit(1)
                    .padding(.top, 2)
            }
            .frame(width: 228, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinSealPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.reco." + item.id)
    }

    private var nearby: some View {
        VStack(alignment: .leading, spacing: 12) {
            CheinSealSectionHeader(t("附近", "Nearby"), more: t("官方活动", "Official events")) { go("activity-list") }
            CheinSealList(L01HomeData.nearby.map { event in
                let picture = event.page == "activity-detail" ? L01Pictures.activity(event.id) : L01Pictures.topic(event.id)
                let sub: AnyView = event.distance == nil
                    ? AnyView(CheinSealDot(event.badge.text(lang), tone: CheinSealTone.warn))
                    : AnyView(Text(event.badge.text(lang)))
                return CheinSealRowModel(id: "near." + event.id, lead: .picture(AnyView(L01HomePhoto(picture))), title: event.title.text(lang),
                                         subtitle: sub, value: event.distance?.replacingOccurrences(of: "km", with: " km")) {
                    go(event.page, params: ["id": event.id])
                }
            })
        }
    }

    private static let xmasPictures = ["sh": "fe-night.jpg", "bj": "city-camera.jpg", "gz": "home-search/fog.jpg"]

    private var seasonal: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinSealSectionHeader(t("季节限定", "Seasonal"))
                .padding(.bottom, 12)
            Button { go("xmas-intro") } label: {
                ZStack(alignment: .bottomLeading) {
                    CheinSealTone.ground
                    L01HomePhoto("home-search/fog.jpg").opacity(0.82)
                    LinearGradient(stops: [.init(color: CheinSealTone.ground.opacity(0), location: 0.35),
                                           .init(color: CheinSealTone.ground.opacity(0.9), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(t("12月20日 – 12月26日", "Dec 20 – Dec 26"))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinSealTone.ink.opacity(0.85))
                        Text(t("圣诞颂歌", "A Christmas Carol"))
                            .font(.cheinSeal(size: 32))
                            .foregroundStyle(CheinSealTone.ink)
                            .padding(.top, 6)
                            .padding(.bottom, 4)
                        Text(t("\(L01HomeData.xmas.count) 座城 · \(L01HomeData.treeTotal) 棵树",
                               "\(L01HomeData.xmas.count) cities · \(L01HomeData.treeTotal) trees"))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinSealTone.ink.opacity(0.85))
                    }
                    .padding(.horizontal, CheinSealMetric.side)
                    .padding(.bottom, 18)
                }
                .overlay(alignment: .topTrailing) { CheinSeal("颂", size: 46, rotation: -7).padding(18) }
                .frame(maxWidth: .infinity)
                .frame(height: 300)
                .clipShape(RoundedRectangle(cornerRadius: CheinSealMetric.hero, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: CheinSealMetric.hero, style: .continuous))
            }
            .buttonStyle(CheinSealPressStyle())
            .padding(.horizontal, CheinSealMetric.side)
            .accessibilityLabel(Text(t("圣诞颂歌", "A Christmas Carol")))
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(L01HomeData.xmas) { city in
                        Button { go("xmas-hunt", params: ["city": city.id]) } label: {
                            HStack(spacing: 10) {
                                L01HomePhoto(Self.xmasPictures[city.id] ?? "fe-night.jpg")
                                    .frame(width: 40, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(verbatim: city.name.text(lang).components(separatedBy: " · ").first ?? "")
                                        .font(.chein(.subhead, weight: .semibold))
                                        .foregroundStyle(CheinSealTone.ink)
                                    Text(t("\(city.trees) 棵树", "\(city.trees) trees"))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinSealTone.ink2)
                                }
                            }
                            .padding(.leading, 8)
                            .padding(.trailing, 16)
                            .frame(minHeight: CheinSealMetric.denseRow)
                            .background(CheinSealTone.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(CheinSealPressStyle())
                    }
                }
                .padding(.top, 14)
                .padding(.bottom, 2)
            }
            .contentMargins(.horizontal, CheinSealMetric.side, for: .scrollContent)
            .scrollIndicators(.hidden)
        }
    }

    private var start: some View {
        VStack(alignment: .leading, spacing: 12) {
            CheinSealSectionHeader(t("发起", "Start something"))
            CheinSealList([
                CheinSealRowModel(id: "make.publish", lead: .icon("doc.badge.plus", tint: CheinSealTone.seal), title: t("发布城市主题", "Publish a city theme"),
                                  subtitle: AnyView(Text(t("地点 + 玩法 + 故事", "Places + games + story")))) { go("template") },
                CheinSealRowModel(id: "make.club", lead: .icon("person.2.fill", tint: CheinSealTone.tileJade), title: t("创建俱乐部", "Create a club"),
                                  subtitle: AnyView(Text(t("带同好走城市", "Walk the city with your people")))) { go("club-apply") }
            ] + (preview ? [
                CheinSealRowModel(id: "make.merchant", lead: .icon("storefront.fill", tint: CheinSealTone.tileGold), title: t("成为商家", "Become a merchant"),
                                  subtitle: AnyView(Text(t("让你的店成为一站", "Make your shop a stop")))) { go("merchant-intro") }
            ] : []))
        }
    }

    private var discover: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinSealSectionHeader(t("发现", "Discover"))
                .padding(.bottom, 12)
            Picker(t("发现", "Discover"), selection: $feedKind) {
                Text(t("主题", "Themes")).tag(0)
                Text(t("活动", "Events")).tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, CheinSealMetric.side)
            .padding(.bottom, 20)
            let items = feedKind == 0 ? L01HomeData.feedTopics + L01HomeData.moreTopics : L01HomeData.feedActivities
            LazyVStack(alignment: .leading, spacing: 28) {
                ForEach(items) { item in feedCard(item, activity: feedKind == 1) }
            }
            Text(t("没有更多了", "No more"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinSealTone.ink3)
                .frame(maxWidth: .infinity)
                .padding(.top, 28)
                .padding(.bottom, 28)
        }
    }

    private func feedCard(_ item: L01HomeData.FeedItem, activity: Bool) -> some View {
        Button { go(activity ? "activity-detail" : "topic-detail", params: ["id": item.id]) } label: {
            VStack(alignment: .leading, spacing: 0) {
                L01HomePhoto(activity ? L01Pictures.activity(item.id) : L01Pictures.topic(item.id))
                    .frame(maxWidth: .infinity)
                    .frame(height: 210)
                    .background(CheinSealTone.raised)
                    .clipShape(RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
                VStack(alignment: .leading, spacing: 0) {
                    Text(item.eyebrow.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinSealTone.accent)
                    Text(item.name.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinSealTone.ink)
                        .padding(.top, 2)
                    HStack(spacing: 6) {
                        Text(item.price > 0 ? t("¥\(item.price) 起", "From ¥\(item.price)") : t("免费", "Free"))
                            .fontWeight(.semibold)
                            .foregroundStyle(CheinSealTone.ink)
                        Text(verbatim: "·")
                        Text(item.time.text(lang))
                        Text(verbatim: "·")
                        Text(item.place.text(lang)).lineLimit(1)
                    }
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinSealTone.ink2)
                    .padding(.top, 6)
                }
                .padding(.top, 14)
                .padding(.horizontal, 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinSealPressStyle())
        .padding(.horizontal, CheinSealMetric.side)
        .accessibilityElement(children: .combine)
    }

    // MARK: states

    private var skeleton: some View {
        VStack(alignment: .leading, spacing: 16) {
            L01HomeShimmer(radius: CheinSealMetric.hero).frame(height: 300)
            L01HomeShimmer(radius: CheinSealMetric.cta / 2).frame(height: CheinSealMetric.cta)
            HStack(spacing: 14) {
                ForEach(0..<2, id: \.self) { i in
                    L01HomeShimmer(delay: Double(i) * 0.08, radius: 14).frame(width: 228, height: 300)
                }
            }
            .padding(.top, 16)
        }
        .padding(.horizontal, CheinSealMetric.side)
        .accessibilityElement()
        .accessibilityLabel(Text(t("正在加载首页", "Loading home")))
    }

    private var failure: some View {
        ContentUnavailableView {
            Label(t("首页没有加载出来", "Home didn’t load"), systemImage: "wifi.slash")
        } description: {
            Text(t("检查网络后重试", "Check your connection and try again"))
        } actions: {
            Button(t("重试", "Retry")) {
                retries += 1
                session.setState("home", "normal")
            }
            .buttonStyle(.borderedProminent)
        }
        .foregroundStyle(CheinSealTone.ink)
        .padding(.top, 48)
    }

    private func located(_ allowed: Bool) {
        session.setState("home", "normal")
        session.toast(allowed ? CheinCopy(zh: "已定位到上海市", en: "Located in Shanghai")
                              : CheinCopy(zh: "已使用默认城市：\(L01HomeCity.short(cityKey, .zh))", en: "Using default city: \(L01HomeCity.short(cityKey, .en))"))
    }

    /// `home?state=privacy`: the consent sheet (three rows, legal line, 同意并继续 / 不同意).
    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(t("隐私保护", "Privacy protection"))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinSealTone.ink)
                .accessibilityAddTraits(.isHeader)
            CheinSealList([
                CheinSealRowModel(id: "privacy.location", lead: .icon("mappin", tint: CheinSealTone.tileJade), title: t("位置只用于城市和漫游", "Location is only for your city and roams"), dense: true) {},
                CheinSealRowModel(id: "privacy.minimal", lead: .icon("lock.fill", tint: CheinSealTone.tileStone), title: t("只在用到时收集", "Collected only when used"), dense: true) {},
                CheinSealRowModel(id: "privacy.settings", lead: .icon("gearshape.fill", tint: CheinSealTone.tileStone), title: t("随时在设置里撤回", "Withdraw any time in Settings"), dense: true) {
                    privacySheet = false
                    go("privacy")
                }
            ])
            .padding(.horizontal, -CheinSealMetric.side)
            Text(t("继续即表示同意《用户服务协议》和《隐私保护指引》", "Continuing means you agree to the Terms of Service and the Privacy Guide"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinSealTone.ink2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            CheinSealPrimaryButton(t("同意并继续", "Agree and continue")) {
                privacySheet = false
                session.setState("home", "normal")
            }
            Button(t("不同意", "Don’t agree")) {
                privacySheet = false
                session.setState("home", "normal")
            }
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinSealTone.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
        }
        .padding(.horizontal, CheinSealMetric.side)
        .padding(.top, 24)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinSealTone.card)
    }

    private func load() async {
        guard !preview, let provider = L01Live.provider else { return }
        if live == nil { live = .loading }
        let result = await provider.l01Templates()
        guard !Task.isCancelled else { return }
        live = result
    }
}

/// `A1.passport`: the 冬季·老城 stamp book — kicker row, the big count, twelve seals, then 下一枚.
struct L01HomeSealBook: View {
    struct Progress {
        let lit: Set<Int>
        let next: String
        let distance: String

        static let sample = Progress(lit: [0, 1, 3, 4, 5], next: "老西门", distance: "1.2 km")
    }

    /// The set (design-direction A / bets-passport stamp-set): glyph, place.
    static let set: [(String, String)] = [("园", "豫园"), ("庙", "城隍庙"), ("门", "老西门"), ("文", "文庙"), ("渡", "董家渡"), ("铺", "十六铺"),
                                          ("浜", "方浜中路"), ("南", "小南门"), ("阁", "大境阁"), ("香", "露香园"), ("乔", "乔家路"), ("书", "书隐楼")]
    static let tilt: [Double] = [-6, 4, -3, 7, -4, 3, -7, 5, -2, 6, -5, 2]

    /// Nil when the progress is unknown (live builds until the stamp-set read exists).
    let progress: Progress?
    let signedOut: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 6)

    private func t(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(t("冬季 · 老城", "Winter · Old Town"))
                    Spacer(minLength: 8)
                    Text(t("印章册", "Stamp book"))
                }
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinSealTone.ink2)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let progress {
                        Text(verbatim: "\(progress.lit.count)")
                            .font(.cheinSealNumber(size: 64))
                            .tracking(-1)
                            .foregroundStyle(CheinSealTone.ink)
                        Text(t("/ 12 枚", "/ 12 seals"))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinSealTone.ink2)
                    } else {
                        Text(signedOut ? t("0", "0") : t("12", "12"))
                            .font(.cheinSealNumber(size: 64))
                            .tracking(-1)
                            .foregroundStyle(CheinSealTone.ink)
                        Text(signedOut ? t("/ 12 枚", "/ 12 seals") : t("枚待收集", "seals to collect"))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinSealTone.ink2)
                    }
                }
                .padding(.top, 6)
                .padding(.bottom, 16)
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Array(Self.set.enumerated()), id: \.offset) { index, seal in
                        let lit = progress?.lit.contains(index) == true
                        CheinSeal(seal.0, size: 38, rotation: lit ? Self.tilt[index] : 0, off: !lit)
                    }
                }
                HStack(spacing: 8) {
                    if signedOut {
                        Text(t("登录后开始收集", "Sign in to start collecting"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else if let progress {
                        Text(t("下一枚 · \(progress.next)", "Next · \(progress.next)"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(verbatim: progress.distance)
                            .foregroundStyle(CheinSealTone.ink2)
                    } else {
                        Text(t("去漫游，盖下一枚印", "Roam to collect the next seal"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinSealTone.ink3)
                }
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinSealTone.ink)
                .padding(.top, 14)
                .overlay(alignment: .top) { CheinSealTone.line.frame(height: 0.5) }
                .padding(.top, 18)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 16)
            .background {
                RoundedRectangle(cornerRadius: CheinSealMetric.hero, style: .continuous)
                    .fill(CheinSealTone.card)
                    .overlay {
                        RoundedRectangle(cornerRadius: CheinSealMetric.hero, style: .continuous)
                            .fill(EllipticalGradient(colors: [CheinSealTone.passWash, CheinSealTone.passWash.opacity(0)],
                                                     center: .topTrailing, startRadiusFraction: 0, endRadiusFraction: 0.75))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: CheinSealMetric.hero, style: .continuous)
                            .strokeBorder(CheinSealTone.line, lineWidth: 0.5)
                    }
            }
            .contentShape(RoundedRectangle(cornerRadius: CheinSealMetric.hero, style: .continuous))
        }
        .buttonStyle(CheinSealPressStyle())
        .padding(.horizontal, CheinSealMetric.side)
        .accessibilityLabel(Text(progress.map { t("冬季·老城 印章册 \($0.lit.count)/12", "Winter · Old Town stamp book \($0.lit.count)/12") }
                                 ?? t("冬季·老城 印章册", "Winter · Old Town stamp book")))
        .accessibilityIdentifier("home.sealBook")
    }
}

// MARK: - shared metrics

enum L01HomeMetric {
    /// .screen.with-tab reserves the dock, .home-c pads the menu, and .home-search-ovw overlaps the art.
    static let tabReserve: CGFloat = 190
    static let heroBottom: CGFloat = 150
    static let feedOverlap: CGFloat = 106
    /// `.home-c` and `.home-search-head` side inset (22 pt).
    static let heroSide: CGFloat = CheinSpace.side + CheinRadius.xs * 0.75
    /// `.home-city` / glass chip visual height (34 pt) inside a 44 pt hit area.
    static let chipHeight: CGFloat = CheinHit.minimum - CheinRadius.xs - 2
    /// `.hm` row pitch: 24 px × 1.15 line + 12 px collapsed margin.
    static let rowPitch: CGFloat = 40
    /// Space above / below the text inside a 40 pt `.hm` row.
    static let rowInset: CGFloat = 6
}

// MARK: - city sheet (zz-citysheet.js)

enum L01HomeCity {
    static let storageKey = "l01.home.city"
    static let recentKey = "l01.home.recent"
    static let fallback = "上海市"
    static let recentFallback = "杭州市,苏州市"
    static let hot = ["上海市", "北京市", "杭州市", "成都市", "广州市", "深圳市"]
    private static let english: [String: String] = [
        "上海市": "Shanghai", "北京市": "Beijing", "杭州市": "Hangzhou", "成都市": "Chengdu",
        "广州市": "Guangzhou", "深圳市": "Shenzhen", "苏州市": "Suzhou",
        "重庆市": "Chongqing", "武汉市": "Wuhan", "西安市": "Xi’an", "南京市": "Nanjing",
        "天津市": "Tianjin", "长沙市": "Changsha", "郑州市": "Zhengzhou", "青岛市": "Qingdao",
        "厦门市": "Xiamen", "昆明市": "Kunming", "沈阳市": "Shenyang", "济南市": "Jinan", "合肥市": "Hefei"
    ]

    static func selected(_ raw: String) -> String {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return fallback }
        return name.hasSuffix("市") ? name : name + "市"
    }

    static func short(_ key: String, _ lang: CheinLang) -> String {
        if lang == .en { return english[key] ?? key }
        return key.hasSuffix("市") ? String(key.dropLast()) : key
    }

    static func full(_ key: String, _ lang: CheinLang) -> String {
        lang == .en ? (english[key] ?? key) : key
    }
}

/// Small bottom sheet: current location, recent and hot cities, then 全部城市 for the full A–Z page.
struct L01HomeCitySheet: View {
    @Environment(\.cheinLoginHost) private var loginHost
    @Binding var isPresented: Bool
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @AppStorage(L01HomeCity.storageKey) private var previewCity = L01HomeCity.fallback
    @AppStorage("homeIndex.manualCity") private var manualCity = ""
    private var cityKey: String { loginHost.isPreview ? previewCity : L01HomeCity.selected(manualCity) }
    @AppStorage(L01HomeCity.recentKey) private var recentRaw = L01HomeCity.recentFallback
    @State private var picks = 0

    @AppStorage("homeIndex.recentCities") private var manualRecent = ""
    private var recent: [String] {
        Array((loginHost.isPreview ? recentRaw : manualRecent).split(separator: ",").map(String.init).filter { $0 != cityKey }.prefix(3))
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs + 2), count: 3)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    L01Text(CheinCopy(zh: "切换城市", en: "Switch city"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    HStack {
                        CheinGlassClose { isPresented = false }
                        Spacer(minLength: 0)
                    }
                }
                .frame(minHeight: CheinHit.minimum)
                .padding(.bottom, CheinSpace.side)
                Button { pick(loginHost.isPreview ? L01HomeCity.fallback : cityKey) } label: {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: loginHost.isPreview ? "location.fill" : "mappin")
                            .font(.chein(.body, weight: .semibold))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L01HomeCity.full(loginHost.isPreview ? L01HomeCity.fallback : cityKey, lang))
                                .font(.chein(.subhead, weight: .semibold))
                            L01Text(loginHost.isPreview ? CheinCopy(zh: "当前定位", en: "Current location") : CheinCopy(zh: "当前城市", en: "Selected city"))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        Spacer(minLength: 0)
                        if !loginHost.isPreview || cityKey == L01HomeCity.fallback {
                            Image(systemName: "checkmark")
                                .font(.chein(.body, weight: .semibold))
                        }
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L01PressStyle(scale: 0.98))
                if !recent.isEmpty {
                    heading(CheinCopy(zh: "最近访问", en: "Recent"))
                    grid(recent)
                }
                heading(CheinCopy(zh: "热门城市", en: "Popular cities"))
                grid(L01HomeCity.hot)
                L01Button(title: CheinCopy(zh: "全部城市", en: "All cities"), kind: .secondary, haptic: .light) {
                    isPresented = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + L01Time.sheetTravel) {
                        session.open("city-picker")
                    }
                }
                .padding(.top, CheinSpace.side + 2)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(CheinRadius.sheet)
        .presentationBackground(.ultraThinMaterial)
        .cheinHaptic(.selection, trigger: picks)
    }

    private func heading(_ title: CheinCopy) -> some View {
        L01Text(title)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textTertiary)
            .padding(.top, CheinSpace.side + 2)
            .padding(.bottom, CheinRadius.xs + 2)
            .padding(.horizontal, 2)
    }

    private func grid(_ keys: [String]) -> some View {
        LazyVGrid(columns: columns, spacing: CheinRadius.xs + 2) {
            ForEach(keys, id: \.self) { key in
                let on = key == cityKey
                Button { pick(key) } label: {
                    Text(L01HomeCity.short(key, lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.xs)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L01PressStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private func pick(_ key: String) {
        picks += 1
        var list = (loginHost.isPreview ? recentRaw : manualRecent).split(separator: ",").map(String.init).filter { $0 != key }
        list.insert(key, at: 0)
        let saved = list.prefix(4).joined(separator: ",")
        if loginHost.isPreview {
            recentRaw = saved
            previewCity = key
        } else {
            manualRecent = saved
            manualCity = L01HomeCity.short(key, .zh)
        }
        isPresented = false
        session.toast(CheinCopy(zh: "已切换到" + L01HomeCity.short(key, .zh), en: "Switched to " + L01HomeCity.short(key, .en)))
    }
}

// MARK: - shared pieces (also used by 漫游)

/// `.banner` (orange) / `.banner.err` (red): icon, wrapping text, text action on the right.
struct L01HomeNotice: View {
    let text: CheinCopy
    var symbol: String = "exclamationmark.triangle.fill"
    var tone: Color = CheinColor.warning
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.footnote, weight: .semibold))
                .accessibilityHidden(true)
            L01Text(text)
                .font(.chein(.footnote))
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.xs)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01HomeFadeStyle())
            }
        }
        .foregroundStyle(tone)
        .padding(.leading, CheinRadius.s + 2)
        .padding(.trailing, CheinRadius.xs / 2)
        .frame(minHeight: CheinHit.minimum)
        .background(tone.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
    }
}

/// `:active{opacity:.6}` press feedback used by `.hm` rows and text links.
struct L01HomeFadeStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Staggered rise for lists (`home-search-rise`, `§rise`): fades up once, 50 ms apart, capped at 5.
struct L01HomeRise: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 18)
            .onAppear {
                guard !shown else { return }
                withAnimation(CheinMotion.push.delay(Double(min(index, 5)) * 0.05)) { shown = true }
            }
    }
}

/// `.sk` skeleton bar with the shimmer sweep.
struct L01HomeShimmer: View {
    var delay: Double = 0
    var radius: CGFloat = CheinRadius.s
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate + delay
            let phase = (sin(t * 2 * .pi / 1.2) + 1) / 2
            CheinRadius.continuous(radius)
                .fill(CheinColor.textPrimary.opacity(0.05 + 0.06 * phase))
        }
        .accessibilityHidden(true)
    }
}

/// A cover photo (`<img class="fill">` / `background-image:url(...)`): the item's own prototype picture,
/// aspect-filled and clipped.
struct L01HomePhoto: View {
    let path: String

    init(_ path: String) {
        self.path = path
    }

    var body: some View {
        CheinPicture(path)
    }
}

/// The 城瘾 hexagon mark with its C cut out (`P.icon('logo')`); fill with `eoFill`.
struct L01HomeLogo: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        var path = Path()
        path.move(to: p(12, 1.5))
        path.addLine(to: p(21, 6.8))
        path.addLine(to: p(21, 17.2))
        path.addLine(to: p(12, 22.5))
        path.addLine(to: p(3, 17.2))
        path.addLine(to: p(3, 6.8))
        path.closeSubpath()
        let center = p(12, 12)
        path.move(to: p(12, 6.4))
        path.addArc(center: center, radius: 5.6 * s, startAngle: .degrees(-90), endAngle: .degrees(18.8), clockwise: true)
        path.addLine(to: p(14.1, 13.8))
        path.addArc(center: center, radius: 2.7 * s, startAngle: .degrees(40.6), endAngle: .degrees(270), clockwise: false)
        path.closeSubpath()
        return path
    }
}
