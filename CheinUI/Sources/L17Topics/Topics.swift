import SwiftUI
import CheinDesign

@MainActor
final class L17Cart: ObservableObject {
    static let shared = L17Cart()
    @Published var option = 0
    @Published var qty = 1

    static let options: [(name: CheinCopy, short: CheinCopy, price: Int, symbol: String)] = [
        (L17Copy("标准单人票", "Standard solo ticket"), L17Copy("单人", "Solo"), 39, "person"),
        (L17Copy("双人同玩票", "Pair ticket"), L17Copy("双人", "Pair"), 69, "person.2"),
        (L17Copy("三人小队票", "Squad ticket"), L17Copy("小队", "Squad"), 99, "person.3")
    ]

    var name: CheinCopy { Self.options[option].name }
    var short: CheinCopy { Self.options[option].short }
    var unit: Int { Self.options[option].price }
    var people: Int { option + 1 }
    var subtotal: Int { unit * qty }
    var headcount: Int { people * qty }
}

@MainActor
final class L17PrepStore: ObservableObject {
    static let shared = L17PrepStore()
    @Published var checks = [false, false, false]
    var openCount: Int { checks.filter { !$0 }.count }
    var ready: Bool { checks.allSatisfy { $0 } }
}

struct L17Character: Identifiable, Equatable {
    let id: String
    var name: CheinCopy
    var identity: CheinCopy
    var role: CheinCopy
    var story: CheinCopy
    var quote: CheinCopy
    var chapters: [CheinCopy]
    var symbol: String
}

enum L17Cast {
    static let all: [L17Character] = [
        L17Character(
            id: "c1",
            name: L17Copy("钟表匠老周", "Old Zhou, the clockmaker"),
            identity: L17Copy("钟楼最后的守夜人", "Last night watch of the bell tower"),
            role: L17Copy("守夜人", "Night watch"),
            story: L17Copy("老周在钟楼里守了四十年夜。1937 年那个冬天，钟停在了 11:47 —— 他说那是有人故意的，可他从没说过是谁。", "Old Zhou kept the bell tower for forty years. In the winter of 1937 the clock stopped at 11:47. He says someone did it on purpose, and he has never said who."),
            quote: L17Copy("「钟会停，人不会。你只要记住它停下的那一刻。」", "“Clocks stop. People do not. Just remember the moment it stopped.”"),
            chapters: [L17Copy("第一章", "Chapter 1"), L17Copy("第三章", "Chapter 3")],
            symbol: "clock"
        ),
        L17Character(
            id: "c2",
            name: L17Copy("林小姐", "Miss Lin"),
            identity: L17Copy("1937 年的报社记者", "A newspaper reporter in 1937"),
            role: L17Copy("记者", "Reporter"),
            story: L17Copy("林小姐是报社最年轻的外勤记者，她的笔记本里夹着六张没有寄出的明信片，每张背面都写着一个年份。", "Miss Lin is the paper’s youngest reporter in the field. Six unsent postcards sit in her notebook, and each back carries a year."),
            quote: L17Copy("「门牌会骗人，年份不会。」", "“A doorplate can lie. A year cannot.”"),
            chapters: [L17Copy("第一章", "Chapter 1"), L17Copy("第二章", "Chapter 2")],
            symbol: "newspaper"
        ),
        L17Character(
            id: "c3",
            name: L17Copy("邮差阿福", "Ah Fu the postman"),
            identity: L17Copy("每封信都记得年份", "He remembers the year on every letter"),
            role: L17Copy("邮差", "Postman"),
            story: L17Copy("阿福送了一辈子信，每封信的年份都记得。他会在你最迷路的时候出现，递给你下一条线索。", "Ah Fu delivered letters his whole life and remembers the year on every one. He shows up when you are most lost and hands you the next clue."),
            quote: L17Copy("「这封信，晚到了八十年。」", "“This letter is eighty years late.”"),
            chapters: [L17Copy("第二章", "Chapter 2"), L17Copy("第三章", "Chapter 3")],
            symbol: "envelope"
        )
    ]
}

struct L17TopicDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @ObservedObject private var reading = L17Reading.shared
    @ObservedObject private var prep = L17PrepStore.shared
    @State private var tab = 0
    @State private var openChapter: String?
    @State private var spoiler = false
    @State private var reviewPhase = 0
    @State private var deck = 0
    @State private var gallery = 0
    @State private var fan = 0
    @State private var character: L17Character?
    @State private var flipChapter: Int?

    init(session: Binding<L17Session>) {
        _session = session
        _tab = State(initialValue: session.wrappedValue.pageState == "route" ? 2 : 0)
    }

    private var topic: L17Topic { L17Data.topic("t1") }
    private var blocked: Bool { session.pageState == "sold-out" || session.pageState == "ended" }
    private var applied: Bool { session.pageState == "applied" }

    var body: some View {
        Group {
            switch session.pageState {
            case "loading":
                L17Skeleton(rows: 5).padding(L17Metric.inset)
            case "error":
                L17ErrorState(title: L17Copy("主题详情加载失败", "Theme details failed to load"), detail: L17Copy("主题详情暂时无法加载，请稍后重试。", "Theme details are unavailable right now. Try again in a moment."), retry: L17Copy("重新加载", "Try again")) { session.pageState = "normal" }
            case "missing-param":
                VStack(spacing: L17Metric.section) {
                    L17Icon(name: "info.circle", style: .title1, color: CheinColor.textSecondary)
                    L17Text(L17Copy("链接已失效", "Link has expired"), style: .title3, weight: .bold, alignment: .center)
                    CheinButton(L17Copy("返回", "Back").text(lang)) { session.report(L17Copy("已返回上一页", "Went back")) }
                }
                .frame(maxWidth: .infinity)
                .padding(L17Metric.section)
            default:
                content
            }
        }
        .onChange(of: session.menuTick) { _, _ in
            switch session.menuPick {
            case "tdt-share", "tdt-poster": session.present(.share(shareText))
            case "tdt-history": session.presentFace(.history)
            case "tdt-text": session.presentFace(.textSize)
            case "tdt-map": session.go(CheinLink.to("roam-map"))
            case "tdt-report-false", "tdt-report-illegal", "tdt-report-rights":
                session.report(L17Copy("举报已提交，我们会尽快处理", "Report submitted. We'll handle it soon"))
            case "tdt-review-spam", "tdt-review-false", "tdt-review-abuse":
                session.report(L17Copy("已提交举报", "Report submitted"))
            case "tdt-report-other", "tdt-review-other": session.go(CheinLink.to("report"))
            case "tdt-report":
                session.present(.menu(reportMenu(page: false)))
            default: break
            }
        }
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, reading.size)
    }

    private func reportMenu(page: Bool) -> L17Menu {
        var items = [
            L17MenuItem(id: "tdt-report-false", title: L17Copy("内容不实或夸大", "Misleading or exaggerated")),
            L17MenuItem(id: "tdt-report-illegal", title: L17Copy("涉及违法违规", "Illegal"))
        ]
        if page {
            items.append(L17MenuItem(id: "tdt-report-rights", title: L17Copy("侵犯他人权益", "Harms someone else's rights")))
        }
        items.append(L17MenuItem(id: "tdt-report-other", title: L17Copy("其他（填写说明）", "Something else (add a note)")))
        return L17Menu(id: page ? "tdt-page-reasons" : "tdt-reasons", title: L17Copy("选择举报原因", "Choose a report reason"), items: items)
    }

    private var shareText: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        let named = topic.title.text(lang).isEmpty ? L17Copy("城市主题", "City theme").text(lang) : topic.title.text(lang)
        let poster = L17Copy("上海 · 城市定向 · 3 章", "Shanghai · City orienteering · 3 chapters")
        return "\(brand) · \(named)\n\(poster.text(lang))"
    }

    private var showsJourney: Bool { ["normal", "route", "applied"].contains(session.pageState) }

    private var content: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    welcome(proxy)
                    hero.id("hero")
                    banner
                    stats
                    if showsJourney { journey }
                    L17Tabs(titles: [L17Copy("详情", "Details"), L17Copy("剧情", "Story"), L17Copy("路线", "Route")], selection: $tab)
                    switch tab {
                    case 1: story
                    case 2: route
                    default: detail
                    }
                }
                .padding(L17Metric.inset)
                .padding(.bottom, L17Metric.section)
            }
        }
        .overlay {
            if let character {
                L17CharacterCard(character: character, onClose: { self.character = nil }, onRoute: {
                    self.character = nil
                    tab = 2
                })
            }
        }
        .overlay {
            if let flipChapter {
                L17ChapterFlip(index: flipChapter, onClose: { self.flipChapter = nil }) {
                    self.flipChapter = nil
                    session.go(CheinLink.to("play-session"))
                }
            }
        }
    }

    private var journey: some View {
        VStack(spacing: 0) {
            journeyRow(
                "ticket",
                L17Copy("我的门票", "My ticket"),
                applied
                    ? L17Copy("1 张可用 · 90 天内有效", "1 ready · valid for 90 days")
                    : L17Copy("还没有门票 · 看看票种和场次", "No ticket yet · see types and sessions"),
                L17Copy(applied ? "我的门票，1 张可用" : "我的门票，还没有门票", applied ? "My ticket, 1 ready" : "My ticket, none yet")
            ) { session.go(CheinLink.to("topic-tickets")) }
            journeyRow(
                "point.topleft.down.curvedto.point.bottomright.outward",
                L17Copy("游玩记录 · 2 次", "Run history · 2 runs"),
                L17Copy("最近 12月6日 19:40 · 通关 · 第 12 名", "Latest Dec 6, 19:40 · cleared · 12th"),
                L17Copy("游玩记录，2 次", "Run history, 2 runs")
            ) { session.presentFace(.history) }
            journeyRow(
                "square.and.arrow.up",
                L17Copy("分享海报", "Share poster"),
                L17Copy("带路线缩略图和主题码，好友扫码直达", "A route thumbnail and a theme code, so a friend can open it by scanning"),
                L17Copy("生成分享海报", "Make a share poster")
            ) { session.present(.share(shareText)) }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(L17Copy("我的旅程", "My journey").text(lang)))
    }

    private func journeyRow(_ symbol: String, _ title: CheinCopy, _ detail: CheinCopy, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: L17Metric.stack) {
                L17Icon(name: symbol, color: CheinColor.warning)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.warning.opacity(0.16), in: CheinRadius.continuous(CheinRadius.xs))
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    L17Text(title, style: .subhead, weight: .semibold)
                    L17Text(detail, style: .footnote, color: CheinColor.textTertiary)
                }
                Spacer(minLength: L17Metric.tight)
                L17Icon(name: "chevron.right", color: CheinColor.textTertiary)
            }
            .padding(L17Metric.stack)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    private func welcome(_ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack {
                CheinBackButton {}
                Spacer()
                L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) {
                    session.present(.menu(L17Menu(id: "tdt-more", title: nil, items: [
                        L17MenuItem(id: "tdt-share", title: L17Copy("分享", "Share")),
                        L17MenuItem(id: "tdt-poster", title: L17Copy("生成海报", "Make a poster")),
                        L17MenuItem(id: "tdt-history", title: L17Copy("游玩记录", "Run history")),
                        L17MenuItem(id: "tdt-text", title: L17Copy("文字大小", "Text size")),
                        L17MenuItem(id: "tdt-map", title: L17Copy("查看路线地图", "View the route map")),
                        L17MenuItem(id: "tdt-report", title: L17Copy("举报", "Report"), destructive: true)
                    ])))
                }
            }
            ZStack(alignment: .bottomLeading) {
                L17Mark(symbol: L17Data.chapters[deck].nodes.first?.symbol ?? topic.symbol)
                    .frame(maxWidth: .infinity)
                    .frame(height: L17Metric.poster)
                    .modifier(L17KenBurns())
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    L17Text(
                        L17Copy("\(topic.city.zh) · \(topic.type.zh) · \(L17Data.chapters.count) 章", "\(topic.city.en) · \(topic.type.en) · \(L17Data.chapters.count) chapters"),
                        style: .caption,
                        weight: .semibold,
                        color: CheinColor.textSecondary
                    )
                    L17ChapterDeck(chapters: L17Data.chapters, index: $deck)
                }
                .padding(L17Metric.inset)
            }
            if session.pageState == "offline" {
                L17Banner(symbol: "wifi.slash", text: L17Copy("网络未连接，请稍后再试", "No connection. Please try again later"), tone: CheinColor.warning)
            }
            L17Text(topic.type, style: .caption, color: CheinColor.textSecondary)
                .padding(.horizontal, L17Metric.stack)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
            L17Text(topic.title, style: .title1, weight: .bold)
            L17Text(topic.subtitle, style: .body, color: CheinColor.textSecondary)
            Button(action: { proxy.scrollTo("hero", anchor: .top) }) {
                HStack(spacing: L17Metric.tight) {
                    L17Text(L17Copy("查看详情与报名", "View details and sign up"), style: .body, weight: .semibold, color: CheinColor.primaryText)
                    L17Icon(name: "chevron.right", color: CheinColor.primaryText)
                }
                .padding(.horizontal, L17Metric.block)
                .frame(minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("查看详情与报名", "View details and sign up").text(lang)))
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            galleryStrip
            Button(action: { session.go(CheinLink.to("friend-profile")) }) {
                HStack {
                    L17Icon(name: "person.circle", style: .title3)
                    L17Text(lang == .en ? L17Copy("Published by \(topic.author.en)", "Published by \(topic.author.en)") : L17Copy("\(topic.author.zh) 发布", "\(topic.author.zh) 发布"), style: .footnote)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
            L17Text(L17Copy("\(topic.city.zh) · \(topic.type.zh)", "\(topic.city.en) · \(topic.type.en)"), style: .caption, color: CheinColor.textTertiary)
            L17Text(topic.title, style: .title1, weight: .bold)
            L17Text(L17Copy("沿着城市年轮，找到建筑细节与街区故事。六座老建筑、三章线索，一个下午走完一段上海。", "Follow the city's rings to building details and block stories. Six old buildings, three chapters of clues, one afternoon of Shanghai."), style: .footnote, color: CheinColor.textSecondary)
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                HStack(spacing: L17Metric.stack) {
                    Button(action: ctaAction) {
                        L17Text(ctaTitle, style: .body, weight: .semibold, color: ctaOff ? CheinColor.textSecondary : CheinColor.primaryText)
                            .padding(.horizontal, L17Metric.block)
                            .frame(minHeight: CheinSpace.cta)
                            .background(ctaOff ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(L17PressStyle())
                    .disabled(ctaOff)
                    L17IconButton(name: session.favorited.contains(topic.id) ? "bookmark.fill" : "bookmark", label: L17Copy("收藏主题", "Save theme")) {
                        if session.pageState == "signed-out" { session.go(CheinLink.to("login")) }
                        else {
                            let saved = session.favorited.contains(topic.id)
                            if saved { session.favorited.remove(topic.id) } else { session.favorited.insert(topic.id) }
                            if !saved { session.report(L17Copy("已收藏", "Saved")) }
                        }
                    }
                    L17IconButton(name: "square.and.arrow.up", label: L17Copy("分享主题", "Share theme")) {
                        session.present(.share(shareText))
                    }
                }
                if let ctaReason {
                    L17Text(ctaReason, style: .caption, color: CheinColor.textSecondary)
                }
            }
        }
    }

    private var gallerySymbols: [String] { ["building.columns", "clock.arrow.circlepath", "film"] }

    private var galleryStrip: some View {
        VStack(spacing: L17Metric.tight) {
            L17Mark(symbol: gallerySymbols[gallery])
                .frame(maxWidth: .infinity)
                .frame(height: L17Metric.hero)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .gesture(DragGesture(minimumDistance: 24).onEnded { value in
                    if value.translation.width < 0 { gallery = min(gallery + 1, gallerySymbols.count - 1) }
                    else { gallery = max(gallery - 1, 0) }
                })
                .animation(CheinMotion.push, value: gallery)
                .accessibilityLabel(Text(L17Copy("主题图片 \(gallery + 1)", "Theme photo \(gallery + 1)").text(lang)))
            HStack(spacing: L17Metric.tight) {
                ForEach(gallerySymbols.indices, id: \.self) { index in
                    Capsule()
                        .fill(index == gallery ? CheinColor.textPrimary : CheinColor.secondaryFill)
                        .frame(width: index == gallery ? 16 : 6, height: 6)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private var ctaTitle: CheinCopy {
        switch session.pageState {
        case "applied": return L17Copy("去票夹", "Go to wallet")
        case "sold-out": return L17Copy("已售罄", "Sold out")
        case "ended": return L17Copy("已截止", "Closed")
        case "signed-out", "offline":
            return topic.price == 0 ? L17Copy("立即报名", "Sign up now") : L17Copy("¥\(topic.price) 立即购买", "¥\(topic.price) Buy now")
        default:
            return topic.price == 0 ? L17Copy("立即报名", "Sign up now") : L17Copy("¥\(topic.price) 立即购买", "¥\(topic.price) Buy now")
        }
    }

    private var ctaOff: Bool { session.pageState == "sold-out" || session.pageState == "ended" }

    private var ctaReason: CheinCopy? {
        switch session.pageState {
        case "sold-out": return L17Copy("本期已售罄，收藏后加场会通知你", "Sold out this period. Save it to get notified when sessions are added")
        case "ended": return L17Copy("主题已截止", "Theme closed")
        default: return nil
        }
    }

    private func ctaAction() {
        switch session.pageState {
        case "applied": session.go(CheinLink.to("ticket-wallet"))
        case "sold-out", "ended": break
        case "signed-out": session.go(CheinLink.to("login"))
        case "offline": session.report(L17Copy("网络未连接，请稍后再试", "No connection. Please try again later"))
        default:
            if topic.price == 0 { session.present(.sessionPick) } else { session.present(.buy) }
        }
    }

    @ViewBuilder
    private var banner: some View {
        switch session.pageState {
        case "signed-out":
            L17Banner(symbol: "person", text: L17Copy("登录后可购买、收藏和评价", "Log in to buy, save, and review"), actionTitle: L17Copy("登录", "Log in")) { session.go(CheinLink.to("login")) }
        case "sold-out":
            L17Banner(symbol: "ticket", text: L17Copy("本期票已售罄，收藏后加场会第一时间通知你", "Tickets sold out this period. Save it to be the first to know when sessions are added"))
        case "ended":
            L17Banner(symbol: "clock", text: L17Copy("主题已截止，不再开放购买", "Theme closed; no longer available to buy"), tone: CheinColor.destructive)
        case "applied":
            L17Banner(symbol: "ticket", text: L17Copy("你已购买此主题，通行证在票夹里", "You've bought this theme; the pass is in your tickets wallet"), actionTitle: L17Copy("去票夹", "Go to wallet")) { session.go(CheinLink.to("ticket-wallet")) }
        default:
            EmptyView()
        }
    }

    private var stats: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                Button(action: { session.report(L17Copy("通关得勋章「\(topic.title.zh) · 通关」", "Finish to earn the badge “\(topic.title.en) · clear”")) }) {
                    VStack(spacing: L17Metric.tight) {
                        L17Text(L17Copy("主题徽章", "Theme badge"), style: .caption, color: CheinColor.textTertiary, alignment: .center)
                        L17Icon(name: "star.fill", color: CheinColor.warning)
                        L17Text(L17Copy("通关可得", "Earn on finish"), style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    }
                    .frame(minWidth: L17Metric.hero / 2, maxWidth: L17Metric.hero / 2, minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("通关勋章", "Finish badge").text(lang)))
                stat(L17Copy("评价", "Rating"), L17Copy(String(format: "%.1f", topic.rating), String(format: "%.1f", topic.rating)), stars: topic.rating)
                stat(L17Copy("预计游玩", "Time"), L17Copy("\(topic.hours)+", "\(topic.hours)+"), sub: L17Copy("小时", "hr"))
                stat(L17Copy("总里程", "Distance"), L17Copy("3.2", "3.2"), sub: L17Copy("公里", "km"))
                stat(L17Copy("游玩关卡", "Stops"), L17Copy("\(topic.nodes)", "\(topic.nodes)"), sub: L17Copy("站", "stops"))
                stat(L17Copy("已参加", "Joined"), L17Copy("\(topic.sold)", "\(topic.sold)"), sub: L17Copy("人", "people"))
            }
        }
    }

    private func stat(_ label: CheinCopy, _ value: CheinCopy, sub: CheinCopy? = nil, stars: Double? = nil) -> some View {
        VStack(spacing: L17Metric.tight) {
            L17Text(label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
            L17Text(value, style: .title3, weight: .semibold, alignment: .center)
            if let stars {
                L17Stars(rating: stars)
            } else if let sub {
                L17Text(sub, style: .caption, color: CheinColor.textTertiary, alignment: .center)
            }
        }
        .frame(width: L17Metric.hero / 2)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17Text(topic.title, style: .title3, weight: .bold)
            L17Text(topic.subtitle, style: .body, color: CheinColor.textSecondary)
            L17Text(L17Copy("参与商家 · 3 家", "Participating merchants · 3"), style: .title3, weight: .semibold)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.stack) {
                    merchant(L17Copy("思南书局", "Sinan Books"), L17Copy("到店送一张年份书签", "A year bookmark in the shop"), L17Copy("老洋房里的书店，第一章的线索藏在二楼", "A bookshop in an old house. Chapter one hides upstairs"), L17Copy("思南公馆", "Sinan Mansions"), L17Copy("书签", "Bookmark"), "book.closed")
                    merchant(L17Copy("老码头咖啡", "Old Dock Coffee"), L17Copy("出示通行证拿铁减 8 元", "Show the pass, ¥8 off a latte"), L17Copy("外滩边上的烘焙工坊", "A bakery by the Bund"), L17Copy("外滩信号塔", "Bund Signal Tower"), L17Copy("咖啡券", "Coffee voucher"), "cup.and.saucer")
                    merchant(L17Copy("大世界茶室", "Great World teahouse"), L17Copy("免费续一壶茶", "A free refill of tea"), L17Copy("钟声曾经传到的地方", "Where the bell once reached"), L17Copy("大世界", "The Great World"), nil, "cup.and.heat.waves")
                }
            }
            if applied {
                Button(action: { session.present(.prep) }) {
                    HStack {
                        L17Icon(name: "clock")
                        L17Text(L17Copy("开局前准备 · 还有 \(prep.openCount) 项未勾选", "Before you start · \(prep.openCount) still unchecked"), style: .body)
                        Spacer()
                        L17Icon(name: "chevron.right", color: CheinColor.textTertiary)
                    }
                    .padding(L17Metric.inset)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L17PressStyle())
            }
            L17Text(L17Copy("节点介绍", "Stop intro"), style: .title3, weight: .semibold)
            ForEach(L17Data.chapters) { chapter in
                Button(action: { openChapter = openChapter == chapter.id ? nil : chapter.id }) {
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(chapter.title, style: .body, weight: .semibold)
                        L17Text(L17Copy("\(chapter.nodes.count) 个节点 · \(chapter.nodes.count) 个玩法 · 约 \(chapter.nodes.reduce(0) { $0 + $1.minutes }) 分钟", "\(chapter.nodes.count) stops · \(chapter.nodes.count) games · about \(chapter.nodes.reduce(0) { $0 + $1.minutes }) min"), style: .caption, color: CheinColor.textTertiary)
                        if openChapter == chapter.id {
                            L17Text(chapter.story, style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(L17Metric.stack)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L17PressStyle())
            }
            L17Text(L17Copy("活动内容", "Event content"), style: .title3, weight: .semibold)
            L17Text(L17Copy("1937 年的一个清晨，城里的钟楼一夜之间停摆。七十年后，有人在老建筑的门牌、窗棂和奠基石上留下了一串年份。\n\n你会收到第一张线索卡：从思南路出发，读懂每一栋房子开口说的那一年。", "One morning in 1937 the bell tower stopped. Seventy years later someone left a string of years on doorplates, window frames, and foundation stones.\n\nYou get the first clue card: start on Sinan Road and read the year each house is willing to say."), style: .body, color: CheinColor.textSecondary)
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(L17Copy("出发前", "Before you go"), style: .subhead, weight: .semibold)
                ForEach([
                    L17Copy("标准单人票 ¥39", "Standard solo ticket ¥39"),
                    L17Copy("双人同玩票 ¥69 · 2 人同玩一张票", "Pair ticket ¥69 · two people, one ticket"),
                    L17Copy("含 线索卡、到店礼、通关勋章", "Includes clue cards, shop gifts, and a finish badge"),
                    L17Copy("中途可暂停，下次接着玩", "You can pause and pick up next time"),
                    L17Copy("通关得勋章「老建筑年份线索 · 通关」", "Finish to earn the badge “Years in old buildings · clear”"),
                    L17Copy("全程步行约 3.2 公里，请穿舒适的鞋", "About 3.2 km on foot. Wear comfortable shoes")
                ], id: \.zh) { note in
                    L17Text(note, style: .footnote, color: CheinColor.textSecondary)
                }
            }
            .padding(L17Metric.inset)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            L17Text(L17Copy("场次", "Sessions"), style: .title3, weight: .semibold)
            L17Text(L17Copy("本期可售 \(blocked ? 0 : 40) 张", "\(blocked ? 0 : 40) tickets on sale this period"), style: .footnote, color: CheinColor.textTertiary)
            sessionRow(L17Copy("周六下午场", "Saturday afternoon"), L17Copy("12月13日 14:00–18:00", "Dec 13, 14:00–18:00"), L17Copy("思南公馆南门", "South gate, Sinan Mansions"), 39, blocked ? 0 : 8)
            sessionRow(L17Copy("周日夜行场", "Sunday night"), L17Copy("12月14日 19:00–22:30", "Dec 14, 19:00–22:30"), L17Copy("大世界正门", "Great World main gate"), 49, blocked ? 0 : 3)
            L17Text(L17Copy("场次内自由顺序，不带队", "Any order inside a session. Nobody leads the group"), style: .caption, color: CheinColor.textTertiary, alignment: .center).frame(maxWidth: .infinity)
            L17Text(L17Copy("参与品牌", "Participating brands"), style: .title3, weight: .semibold)
            HStack(spacing: L17Metric.inset) {
                brand(L17Copy("外滩夜行俱乐部", "Bund Night Club"), L17Copy("俱乐部", "Club")) { session.go(CheinLink.to("club-detail")) }
                brand(L17Copy("思南书局", "Sinan Books"), L17Copy("商家", "Shop")) { session.go(CheinLink.to("topic-merchant-info")) }
                brand(L17Copy("老码头咖啡", "Old Dock Coffee"), L17Copy("商家", "Shop")) { session.go(CheinLink.to("topic-merchant-info")) }
            }
            L17Text(L17Copy("组队", "Team up"), style: .title3, weight: .semibold)
            Button(action: {
                if applied { session.go(CheinLink.to("my-teams")) }
                else { session.report(L17Copy("购买后可在地图上组队", "After purchase, you can team up on the map")) }
            }) {
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    HStack {
                        L17Text(L17Copy("已组 2 支队伍", "2 teams so far"), style: .footnote)
                        Spacer()
                        L17Text(L17Copy("还差 3 人", "3 seats left"), style: .footnote, color: CheinColor.warning)
                    }
                    team(L17Copy("周六下午 · 年份侦探队", "Saturday · year detectives"), L17Copy("集合点 思南公馆南门", "Meet at the south gate, Sinan Mansions"), L17Copy("3/4", "3/4"), L17Copy("还差 1 人", "1 seat left"))
                    team(L17Copy("周日夜行 · 钟声小组", "Sunday night · bell group"), L17Copy("集合点 大世界正门", "Meet at the Great World main gate"), L17Copy("2/4", "2/4"), L17Copy("还差 2 人", "2 seats left"))
                    if applied {
                        HStack {
                            Spacer()
                            L17Text(L17Copy("查看本场全部队伍", "See every team in this session"), style: .footnote, color: CheinColor.textSecondary)
                            L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textSecondary)
                            Spacer()
                        }
                        .padding(.top, L17Metric.tight)
                    }
                }
                .padding(L17Metric.inset)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(L17PressStyle())
            reviews
            Button(action: { session.present(.menu(reportMenu(page: true))) }) {
                L17Text(L17Copy("举报", "Report"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
            if !applied && !blocked {
                Button(action: { session.present(.sessionPick) }) {
                    HStack {
                        L17Icon(name: "calendar")
                        L17Text(L17Copy("查看场次", "View sessions"), style: .body)
                        Spacer()
                        L17Icon(name: "chevron.right", color: CheinColor.textTertiary)
                    }
                    .padding(L17Metric.inset)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L17PressStyle())
            }
        }
    }

    private func merchant(_ name: CheinCopy, _ perk: CheinCopy, _ desc: CheinCopy, _ place: CheinCopy, _ gift: CheinCopy?, _ symbol: String) -> some View {
        Button(action: { session.go(CheinLink.to("topic-merchant-info")) }) {
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                ZStack(alignment: .topLeading) {
                    L17Mark(symbol: symbol).frame(width: L17Metric.hero, height: L17Metric.row)
                    if let gift {
                        L17Text(L17Copy("到店礼 · \(gift.zh)", "Shop gift · \(gift.en)"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                            .padding(.horizontal, L17Metric.tight)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.warning, in: Capsule())
                            .padding(L17Metric.tight)
                    }
                }
                L17Text(name, style: .body, weight: .semibold)
                L17Text(perk, style: .caption, color: CheinColor.warning)
                L17Text(desc, style: .caption, color: CheinColor.textSecondary)
                HStack {
                    L17Text(place, style: .caption, color: CheinColor.textTertiary)
                    Spacer()
                    L17Text(applied ? L17Copy("去核销", "Check in") : L17Copy("去看看", "Take a look"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                        .padding(.horizontal, L17Metric.stack)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
            }
            .padding(L17Metric.stack)
            .frame(width: L17Metric.hero, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L17PressStyle())
    }

    private func sessionRow(_ name: CheinCopy, _ time: CheinCopy, _ meet: CheinCopy, _ price: Int, _ left: Int) -> some View {
        Button(action: {
            if session.pageState == "ended" { session.report(L17Copy("主题已截止", "Theme closed")) }
            else if left == 0 { session.report(L17Copy("该场次已售罄", "This session is sold out")) }
            else if applied { session.go(CheinLink.to("ticket-wallet")) }
            else if session.pageState == "signed-out" { session.go(CheinLink.to("login")) }
            else { session.present(.sessionPick) }
        }) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    L17Text(name, style: .body, weight: .semibold)
                    L17Text(time, style: .footnote, color: CheinColor.textSecondary)
                    L17Text(L17Copy("集合点 · \(meet.zh)", "Meet · \(meet.en)"), style: .caption, color: CheinColor.textTertiary)
                    L17Text(L17Copy("退改 · 开场前 24 小时可退", "Changes · refund until 24 hours before"), style: .caption, color: CheinColor.textTertiary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: L17Metric.tight) {
                    L17Text(L17Copy("¥\(price)", "¥\(price)"), style: .title3, weight: .semibold)
                    L17Text(left > 0 ? L17Copy("余 \(left) 席", "\(left) seats left") : (session.pageState == "ended" ? L17Copy("已截止", "Closed") : L17Copy("已售罄", "Sold out")), style: .caption, color: left > 0 ? CheinColor.success : CheinColor.destructive)
                }
            }
            .padding(L17Metric.inset)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L17PressStyle())
    }

    private func brand(_ name: CheinCopy, _ role: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: L17Metric.tight) {
                L17Icon(name: "person.circle", style: .title2)
                L17Text(name, style: .caption, weight: .semibold, alignment: .center)
                L17Text(role, style: .caption, color: CheinColor.textTertiary, alignment: .center)
            }
            .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L17PressStyle())
    }

    private func team(_ title: CheinCopy, _ meet: CheinCopy, _ count: CheinCopy, _ missing: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: L17Metric.stack) {
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(title, style: .subhead, weight: .semibold)
                L17Text(meet, style: .caption, color: CheinColor.textTertiary)
            }
            Spacer(minLength: L17Metric.tight)
            VStack(alignment: .trailing, spacing: L17Metric.tight) {
                L17Text(count, style: .subhead, weight: .semibold)
                L17Text(missing, style: .caption, color: CheinColor.warning)
            }
        }
        .padding(.top, L17Metric.tight)
    }

    private var reviews: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17Text(L17Copy("评价", "Reviews"), style: .title3, weight: .semibold)
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                HStack(alignment: .center) {
                    L17Text(L17Copy("4.8", "4.8"), style: .title1, weight: .bold)
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Stars(rating: 5)
                        L17Text(L17Copy("基于23条评论", "Based on 23 reviews"), style: .caption, color: CheinColor.textTertiary)
                    }
                    Spacer()
                    Button(action: {
                        if session.pageState == "signed-out" { session.go(CheinLink.to("login")) } else { session.present(.vote) }
                    }) {
                        L17Text(L17Copy("写评价", "Write a review"), style: .footnote, weight: .semibold)
                            .padding(.horizontal, L17Metric.stack)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L17PressStyle())
                }
                ForEach([(5, 78, 18), (4, 17, 4), (3, 5, 1), (2, 0, 0), (1, 0, 0)], id: \.0) { star, percent, count in
                    HStack(spacing: L17Metric.stack) {
                        L17Text(L17Copy("\(star)★", "\(star)★"), style: .caption, color: CheinColor.textTertiary)
                        GeometryReader { geo in
                            Capsule().fill(CheinColor.secondaryFill)
                            Capsule().fill(CheinColor.warning).frame(width: geo.size.width * CGFloat(percent) / 100)
                        }
                        .frame(height: 5)
                        L17Text(L17Copy("\(count)", "\(count)"), style: .caption, color: CheinColor.textTertiary)
                    }
                }
                reviewRow("r1", L17Copy("阿柚", "Ayou"), L17Copy("12月7日", "Dec 7"), 5, true, [L17Copy("路线 5", "Route 5"), L17Copy("谜题 5", "Puzzles 5"), L17Copy("商家 4", "Shops 4")], [L17Copy("适合拍照", "Good for photos"), L17Copy("节奏刚好", "The pace is right")], L17Copy("第一次知道门牌上能读出这么多故事，走到外滩那一章真的有点感动。", "I had no idea a doorplate could hold this much story. The Bund chapter actually moved me."), false, 2)
                reviewRow("r2", L17Copy("城市漫步者", "City walker"), L17Copy("12月3日", "Dec 3"), 5, true, [L17Copy("路线 4", "Route 4"), L17Copy("谜题 5", "Puzzles 5")], [L17Copy("含剧透", "Contains spoilers")], L17Copy("最后的答案是把六个年份加起来，钟楼停摆那年就是密码……", "The last answer adds the six years. The year the bell stopped is the code…"), true, 0)
                reviewRow("r3", L17Copy("小林", "Xiao Lin"), L17Copy("11月29日", "Nov 29"), 4, false, [], [L17Copy("亲子友好", "Good with kids")], L17Copy("带孩子走了一半，剩下的下周接着玩，暂停很方便。", "I walked half of it with my kid and saved the rest for next week. Pausing was easy."), false, 0)
                if reviewPhase == 2 {
                    reviewRow("r4", L17Copy("Momo", "Momo"), L17Copy("11月21日", "Nov 21"), 5, true, [L17Copy("路线 5", "Route 5")], [], L17Copy("思南书局送的书签很好看，店员也知道这条线。", "The bookmark from Sinan Books is lovely, and the staff know the route."), false, 0)
                    reviewRow("r5", L17Copy("周末出逃", "Weekend escape"), L17Copy("11月18日", "Nov 18"), 4, true, [], [L17Copy("走得有点多", "A lot of walking")], L17Copy("3 公里多，穿运动鞋。线索设计很用心。", "A bit over 3 km, so wear trainers. The clues are carefully made."), false, 0)
                    reviewRow("r6", L17Copy("Echo", "Echo"), L17Copy("11月10日", "Nov 10"), 5, false, [], [], L17Copy("和朋友两个人买的双人票，很划算。", "Two of us bought the pair ticket. It was a good deal."), false, 0)
                }
                Button(action: loadReviews) {
                    L17Text(reviewButton, style: .footnote, weight: .semibold)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
                .disabled(reviewPhase == 1)
            }
            .padding(L17Metric.inset)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
    }

    private var reviewButton: CheinCopy {
        switch reviewPhase {
        case 1: return L17Copy("加载中…", "Loading…")
        case 2: return L17Copy("收起部分评价", "Hide some reviews")
        default: return L17Copy("查看全部 23 条评价", "View all 23 reviews")
        }
    }

    private func loadReviews() {
        if reviewPhase == 2 { reviewPhase = 0; return }
        reviewPhase = 1
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            if reviewPhase == 1 { reviewPhase = 2 }
        }
    }

    private func reviewRow(_ id: String, _ name: CheinCopy, _ when: CheinCopy, _ rating: Int, _ verified: Bool, _ dims: [CheinCopy], _ tags: [CheinCopy], _ text: CheinCopy, _ isSpoiler: Bool, _ photos: Int) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    HStack(spacing: L17Metric.tight) {
                        L17Text(name, style: .body, weight: .semibold)
                        if verified {
                            L17Text(L17Copy("已实走通关", "Finished for real"), style: .caption, color: CheinColor.success)
                        }
                    }
                    L17Text(when, style: .caption, color: CheinColor.textTertiary)
                }
                Spacer()
                HStack(spacing: L17Metric.tight) {
                    L17Stars(rating: Double(rating), size: .caption)
                    Button(action: {
                        session.present(.menu(L17Menu(id: "tdt-review-\(id)", title: L17Copy("举报评价", "Report this review"), items: [
                            L17MenuItem(id: "tdt-review-spam", title: L17Copy("垃圾广告", "Spam")),
                            L17MenuItem(id: "tdt-review-false", title: L17Copy("不实内容", "False content")),
                            L17MenuItem(id: "tdt-review-abuse", title: L17Copy("辱骂攻击", "Abuse")),
                            L17MenuItem(id: "tdt-review-other", title: L17Copy("其他原因", "Another reason"))
                        ])))
                    }) {
                        L17Text(L17Copy("举报", "Report"), style: .caption, color: CheinColor.textSecondary)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
            if !dims.isEmpty || !tags.isEmpty {
                L17Flow(spacing: L17Metric.tight) {
                    ForEach(dims, id: \.zh) { item in
                        L17Text(item, style: .caption, color: CheinColor.textSecondary)
                            .padding(.horizontal, L17Metric.tight)
                            .frame(minHeight: 28)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    ForEach(tags, id: \.zh) { item in
                        L17Text(item, style: .caption, color: CheinColor.textSecondary)
                            .padding(.horizontal, L17Metric.tight)
                            .frame(minHeight: 28)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                }
            }
            if isSpoiler && !spoiler {
                Button(action: { spoiler = true }) {
                    L17Text(L17Copy("含剧透 · 点击展开", "Contains spoilers · Tap to expand"), style: .footnote, weight: .semibold)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("含剧透评价，点此展开查看", "Spoiler review, tap to read").text(lang)))
            } else {
                L17Text(text, style: .footnote, color: CheinColor.textSecondary)
            }
            if photos > 0 {
                HStack(spacing: L17Metric.tight) {
                    ForEach(0..<photos, id: \.self) { index in
                        Button(action: { session.present(.photo) }) {
                            L17Mark(symbol: index == 0 ? "building.columns" : "camera").frame(width: 84, height: 84)
                        }
                        .buttonStyle(L17PressStyle())
                        .accessibilityLabel(Text(L17Copy("评价图片", "Review photo").text(lang)))
                    }
                }
            }
        }
        .padding(.vertical, L17Metric.tight)
    }

    private var story: some View {
        let shownPrice = topic.price == 0 ? 39 : topic.price
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            storyFan
            VStack(spacing: L17Metric.tight) {
                L17Text(topic.title, style: .title2, weight: .bold, alignment: .center).frame(maxWidth: .infinity)
                L17Text(L17Copy("\(L17Data.chapters.count) 章 · 约 \(topic.hours) 小时 · 3.2 公里", "\(L17Data.chapters.count) chapters · about \(topic.hours) hours · 3.2 km"), style: .footnote, color: CheinColor.textTertiary, alignment: .center).frame(maxWidth: .infinity)
            }
            L17Text(topic.subtitle, style: .footnote, color: CheinColor.textSecondary, alignment: .center).frame(maxWidth: .infinity)
            L17Text(L17Copy("人物", "People"), style: .title3, weight: .semibold)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.inset) {
                    ForEach(L17Cast.all) { person in
                        cast(person, caption: person.identity)
                    }
                }
            }
            L17Text(L17Copy("章节", "Chapters"), style: .title3, weight: .semibold)
            ForEach(Array(L17Data.chapters.enumerated()), id: \.offset) { index, chapter in
                let locked = !applied && index == 2
                let parts = chapterParts(chapter.title)
                Button(action: {
                    if locked {
                        session.present(session.pageState == "signed-out" ? .loginHint : .buy)
                    } else {
                        flipChapter = index
                    }
                }) {
                    HStack {
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            L17Text(parts.0, style: .caption, color: CheinColor.textTertiary)
                            L17Text(parts.1, style: .body, weight: .semibold)
                        }
                        Spacer()
                        L17Icon(name: locked ? "lock" : "chevron.right", color: CheinColor.textSecondary)
                    }
                    .padding(L17Metric.inset)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("\(chapter.title.zh)，\(locked ? "未解锁，点按解锁" : "展开")", "\(chapter.title.en), \(locked ? "locked, tap to unlock" : "expand")").text(lang)))
            }
            L17Text(L17Copy("主要角色", "Main characters"), style: .title3, weight: .semibold)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.inset) {
                    ForEach(L17Cast.all) { person in
                        cast(person, caption: L17Data.chapters[0].nodes[0].name)
                    }
                }
            }
            if !applied {
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    L17Text(L17Copy("解锁完整体验", "Unlock the whole thing"), style: .title3, weight: .bold)
                    L17Text(L17Copy("解锁后可看全部故事线、答题揭秘与到店权益", "Unlock every story line, the answers, and the shop perks"), style: .footnote, color: CheinColor.textSecondary)
                    L17Text(L17Copy("¥\(shownPrice)", "¥\(shownPrice)"), style: .title2, weight: .bold)
                    if session.pageState != "ended" {
                        CheinButton(L17Copy("立即解锁", "Unlock now").text(lang), enabled: session.pageState != "sold-out", disabledReason: session.pageState == "sold-out" ? L17Copy("本期已售罄", "Sold out this period").text(lang) : nil) {
                            if session.pageState == "signed-out" { session.go(CheinLink.to("login")) }
                            else { session.present(.buy) }
                        }
                    }
                    CheinButton(L17Copy("已购？去票夹", "Already bought? Open tickets").text(lang), kind: .secondary) { session.go(CheinLink.to("ticket-wallet")) }
                }
                .padding(L17Metric.inset)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
        }
    }

    private var storyFan: some View {
        ZStack {
            ForEach(0..<L17Data.chapters.count, id: \.self) { slot in
                let chapterIndex = (fan + slot) % L17Data.chapters.count
                let chapter = L17Data.chapters[chapterIndex]
                let parts = chapterParts(chapter.title)
                VStack(alignment: .leading) {
                    Spacer()
                    L17Text(parts.0, style: .caption, weight: .semibold)
                }
                .padding(L17Metric.stack)
                .frame(width: 172, height: 220)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .rotationEffect(.degrees(slot == 0 ? 0 : (slot == 1 ? -11 : 11)))
                .offset(x: slot == 0 ? 0 : (slot == 1 ? -74 : 74), y: slot == 0 ? 0 : 14)
                .zIndex(slot == 0 ? 3 : (slot == 1 ? 2 : 1))
                .onTapGesture {
                    if slot == 0 { flipChapter = chapterIndex }
                    else { fan = chapterIndex }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 250)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("翻看章节卡", "Flip through the chapter cards").text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    private func cast(_ person: L17Character, caption: CheinCopy) -> some View {
        Button(action: { character = person }) {
            VStack(spacing: L17Metric.tight) {
                L17Icon(name: person.symbol, style: .title2)
                L17Text(person.name, style: .caption, weight: .semibold, alignment: .center)
                L17Text(caption, style: .caption, color: CheinColor.textTertiary, alignment: .center)
            }
            .frame(minWidth: 84, maxWidth: 84, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(L17Copy("\(person.name.zh)，查看人物卡", "\(person.name.en), view character card").text(lang)))
    }

    private func chapterParts(_ title: CheinCopy) -> (CheinCopy, CheinCopy) {
        func pair(_ text: String) -> (String, String) {
            let bits = text.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
            if bits.count >= 2 { return (bits[0], bits[1]) }
            return (text, text)
        }
        let zh = pair(title.zh)
        let en = pair(title.en)
        return (L17Copy(zh.0, en.0), L17Copy(zh.1, en.1))
    }

    private var route: some View {
        let nodes = L17Data.chapters.flatMap(\.nodes)
        let done = applied ? 2 : 0
        let total = nodes.count
        let next = done > 0 && done < nodes.count ? nodes[done].name : nil
        let walks: [String: CheinCopy] = [
            "n2": L17Copy("直线约 450 米", "About 450 m in a straight line"),
            "n4": L17Copy("直线约 1.1 公里", "About 1.1 km in a straight line"),
            "n6": L17Copy("直线约 600 米", "About 600 m in a straight line")
        ]
        let gifts: [String: CheinCopy] = [
            "n1": L17Copy("年份书签", "Year bookmark"),
            "n5": L17Copy("拿铁减 8 元", "¥8 off a latte")
        ]
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack {
                L17Text(L17Copy("通关进度", "Progress"), style: .footnote, color: CheinColor.textSecondary)
                Spacer()
                L17Text(L17Copy("\(done)/\(total)", "\(done)/\(total)"), style: .body, weight: .semibold)
            }
            if let next {
                L17Text(L17Copy("已点亮 \(done) 站，继续前往\(next.zh)", "\(done) stops lit. Continue to \(next.en)"), style: .body)
            } else {
                L17Text(L17Copy("走完 \(total) 站，打开终点宝箱", "Finish \(total) stops and open the chest"), style: .body)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(CheinColor.secondaryFill)
                    Capsule().fill(CheinColor.warning).frame(width: geo.size.width * CGFloat(done) / CGFloat(max(total, 1)))
                    HStack {
                        Spacer()
                        L17Icon(name: "gift", color: CheinColor.warning)
                    }
                }
            }
            .frame(height: CheinHit.minimum)
            HStack {
                ForEach(nodes.indices, id: \.self) { index in
                    if index % 2 == 0 {
                        L17Text(L17Copy("第\(index + 1)站", "Stop \(index + 1)"), style: .caption, color: CheinColor.textTertiary)
                        if index + 2 < nodes.count { Spacer(minLength: 0) }
                    }
                }
            }
            Button(action: { session.go(CheinLink.to("roam-map")) }) {
                HStack {
                    L17Icon(name: "map", color: CheinColor.warning)
                    L17Text(L17Copy("查看地图", "View map"), style: .body, weight: .semibold)
                    Spacer()
                }
                .padding(L17Metric.inset)
                .frame(minHeight: L17Metric.hero)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("打开路线地图", "Open the route map").text(lang)))
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(L17Copy("固定路线", "Fixed route"), style: .body, weight: .bold)
                L17Text(L17Copy("按章节顺序解锁，全程约 3.2 公里，站间显示直线距离", "Unlocks in chapter order. About 3.2 km. Stops show the straight-line distance"), style: .footnote, color: CheinColor.textSecondary)
            }
            ForEach(L17Data.chapters) { chapter in
                L17Text(chapter.title, style: .subhead, weight: .semibold)
                ForEach(chapter.nodes) { node in
                    let number = (nodes.firstIndex { $0.id == node.id } ?? 0) + 1
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        if let walk = walks[node.id] {
                            L17Text(walk, style: .caption, color: CheinColor.textTertiary)
                        }
                        Button(action: { session.go(CheinLink.to("poi-detail")) }) {
                            HStack(alignment: .top, spacing: L17Metric.stack) {
                                L17Text(L17Copy("\(number)", "\(number)"), style: .caption, weight: .bold, color: CheinColor.primaryText, alignment: .center)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .background(CheinColor.warning, in: Circle())
                                VStack(alignment: .leading, spacing: L17Metric.tight) {
                                    L17Text(node.name, style: .body, weight: .semibold)
                                    L17Text(node.address, style: .caption, color: CheinColor.textTertiary)
                                    L17Text(L17Copy("约 \(node.minutes) 分钟 · \(node.game.zh)", "About \(node.minutes) min · \(node.game.en)"), style: .caption, color: CheinColor.textSecondary)
                                    if let gift = gifts[node.id] {
                                        L17Text(L17Copy("到店礼 · \(gift.zh)", "Shop gift · \(gift.en)"), style: .caption, color: CheinColor.warning)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: CheinSpace.rowHeight)
                        }
                        .buttonStyle(L17PressStyle())
                    }
                }
            }
        }
    }
}

struct L17BuySheet: View {
    @Binding var session: L17Session
    @ObservedObject private var cart = L17Cart.shared
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let unit = cart.unit
        let people = cart.people
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: cart.name, onClose: { session.dismissSheet() })
            L17Text(L17Copy("可玩至购买后 90 天，不用选场次", "Play for 90 days after purchase. No session to pick"), style: .footnote, color: CheinColor.textSecondary)
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(L17Copy("城瘾 · 主题门票", "Chein · theme ticket"), style: .caption, color: CheinColor.textTertiary)
                L17Text(L17Data.topic("t1").title, style: .title3, weight: .bold)
                L17Text(L17Copy("¥\(unit)", "¥\(unit)"), style: .title2, weight: .bold)
                L17Text(cart.name, style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(L17Metric.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            HStack {
                ForEach(L17Cart.options.indices, id: \.self) { index in
                    let item = L17Cart.options[index]
                    Button(action: { cart.option = index }) {
                        VStack(spacing: L17Metric.tight) {
                            L17Icon(name: item.symbol, color: cart.option == index ? CheinColor.primaryText : CheinColor.textPrimary)
                            L17Text(item.short, style: .caption, weight: .semibold, color: cart.option == index ? CheinColor.primaryText : CheinColor.textPrimary, alignment: .center)
                            L17Text(L17Copy("¥\(item.price)", "¥\(item.price)"), style: .caption, color: cart.option == index ? CheinColor.primaryText : CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                        .padding(L17Metric.tight)
                        .background(cart.option == index ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
            L17Flow(spacing: L17Metric.tight) {
                L17Text(L17Copy("3 章", "3 chapters"), style: .caption).chip()
                L17Text(L17Copy("约 4 小时", "About 4 hours"), style: .caption).chip()
                L17Text(L17Copy("3.2 公里", "3.2 km"), style: .caption).chip()
                L17Text(L17Copy("中途可暂停", "Pause anytime"), style: .caption).chip()
            }
            stepper(L17Copy("购买份数", "Tickets"), value: $cart.qty, range: 1...5)
            L17Text(L17Copy("期间可随时开玩本路线。请遵守安全须知，注意交通与人身安全。", "You can start this route anytime in the window. Read the safety note and watch traffic."), style: .footnote, color: CheinColor.textSecondary)
            HStack {
                L17Text(L17Copy("合计", "Total"), style: .body)
                Spacer()
                if people > 1 {
                    L17Text(L17Copy("人均 \(yuan(Double(unit) / Double(people)))", "\(yuan(Double(unit) / Double(people))) each"), style: .caption, color: CheinColor.textTertiary)
                }
                L17Text(L17Copy(yuan(Double(cart.subtotal)), yuan(Double(cart.subtotal))), style: .title3, weight: .bold)
            }
            CheinButton(L17Copy("去结算", "Settle up").text(lang)) { session.present(.checkout) }
            CheinButton(L17Copy("改为选场次", "Choose a session instead").text(lang), kind: .secondary) { session.present(.sessionPick) }
        }
        .padding(L17Metric.inset)
    }

    private func stepper(_ title: CheinCopy, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack {
            L17Text(title, style: .body)
            Spacer()
            Button(action: { if value.wrappedValue > range.lowerBound { value.wrappedValue -= 1 } }) {
                L17Icon(name: "minus").frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
            L17Text(L17Copy("\(value.wrappedValue)", "\(value.wrappedValue)"), style: .body, weight: .semibold)
            Button(action: { if value.wrappedValue < range.upperBound { value.wrappedValue += 1 } }) {
                L17Icon(name: "plus").frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
        }
    }

    private func yuan(_ value: Double) -> String {
        if value == value.rounded() { return "¥\(Int(value))" }
        return String(format: "¥%.1f", value)
    }
}

private extension View {
    func chip() -> some View {
        self.padding(.horizontal, L17Metric.stack).frame(minHeight: CheinHit.minimum).background(CheinColor.surface, in: Capsule())
    }
}

struct L17SessionSheet: View {
    @Binding var session: L17Session
    @State private var day = 0
    @State private var ticket: String?
    @State private var qty = 1
    @Environment(\.cheinLang) private var lang

    private var soldOut: Bool { session.pageState == "sold-out" }
    private var tickets: [(String, CheinCopy, CheinCopy, Int, Int)] {
        [
            ("k1", L17Copy("成人票 · 14:00 场", "Adult · 14:00"), L17Copy("含全程线索卡与到店礼", "Clue cards and shop gifts included"), 39, soldOut ? 0 : 8),
            ("k2", L17Copy("学生票 · 14:00 场", "Student · 14:00"), L17Copy("凭学生证到场核验", "Bring a student card"), 29, 0),
            ("k3", L17Copy("双人票 · 19:00 夜场", "Pair · 19:00 night"), L17Copy("2 人同玩一张票", "Two people, one ticket"), 69, soldOut ? 0 : 3)
        ]
    }
    private var days: [(CheinCopy, String, CheinCopy)] {
        [
            (L17Copy("周六", "Sat"), "12/13", L17Copy("2 场", "2 sessions")),
            (L17Copy("周日", "Sun"), "12/14", L17Copy("1 场", "1 session")),
            (L17Copy("周六", "Sat"), "12/20", L17Copy("2 场", "2 sessions")),
            (L17Copy("周日", "Sun"), "12/21", L17Copy("1 场", "1 session"))
        ]
    }
    private var picked: (String, CheinCopy, CheinCopy, Int, Int)? { tickets.first { $0.0 == ticket && $0.4 > 0 } }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("选择场次", "Choose a session"), onClose: { session.dismissSheet() })
            L17Text(L17Copy("日期", "Date"), style: .footnote, color: CheinColor.textTertiary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.tight) {
                    ForEach(days.indices, id: \.self) { index in
                        let item = days[index]
                        let on = day == index
                        Button(action: { day = index }) {
                            VStack(spacing: 0) {
                                L17Text(item.0, style: .caption, color: on ? CheinColor.primaryText : CheinColor.textTertiary)
                                L17Text(L17Copy(item.1, item.1), style: .body, weight: .bold, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
                                L17Text(item.2, style: .caption, color: on ? CheinColor.primaryText : CheinColor.textTertiary)
                            }
                            .padding(.horizontal, L17Metric.stack)
                            .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum)
                            .background(on ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                        }
                        .buttonStyle(L17PressStyle())
                        .accessibilityLabel(Text(L17Copy("选择 \(item.1)", "Choose \(item.1)").text(lang)))
                    }
                }
            }
            L17Text(L17Copy("票种", "Ticket types"), style: .footnote, color: CheinColor.textTertiary)
            ForEach(tickets, id: \.0) { item in
                Button(action: {
                    if item.4 == 0 { session.report(L17Copy("该票种已售罄", "This ticket type is sold out")) }
                    else { ticket = item.0 }
                }) {
                    HStack {
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            L17Text(item.1, style: .body, weight: .semibold, color: item.4 == 0 ? CheinColor.textTertiary : CheinColor.textPrimary)
                            L17Text(item.2, style: .caption, color: CheinColor.textTertiary)
                        }
                        Spacer()
                        VStack(alignment: .trailing) {
                            L17Text(L17Copy("¥\(item.3)", "¥\(item.3)"), style: .body, weight: .semibold)
                            L17Text(item.4 > 0 ? L17Copy("余 \(item.4) 张", "\(item.4) left") : L17Copy("已售罄", "Sold out"), style: .caption, color: item.4 > 0 ? CheinColor.textTertiary : CheinColor.destructive)
                        }
                    }
                    .padding(L17Metric.stack)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(ticket == item.0 ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L17PressStyle())
            }
            HStack {
                L17Text(L17Copy("参与人数", "People"), style: .body)
                Spacer()
                Button(action: { if qty > 1 { qty -= 1 } }) { L17Icon(name: "minus").frame(width: CheinHit.minimum, height: CheinHit.minimum) }.buttonStyle(L17PressStyle())
                L17Text(L17Copy("\(qty)", "\(qty)"), style: .body, weight: .semibold)
                Button(action: { if qty < 6 { qty += 1 } }) { L17Icon(name: "plus").frame(width: CheinHit.minimum, height: CheinHit.minimum) }.buttonStyle(L17PressStyle())
            }
            HStack {
                L17Text(L17Copy("共 \(qty) 张", "\(qty) tickets"), style: .footnote, color: CheinColor.textSecondary)
                Spacer()
                L17Text(picked == nil ? L17Copy("—", "—") : L17Copy("¥\((picked?.3 ?? 0) * qty)", "¥\((picked?.3 ?? 0) * qty)"), style: .title3, weight: .bold)
            }
            L17Commit(title: L17Copy("下一步 · 去结算", "Next · Go to checkout"), isComplete: picked != nil, missing: L17Copy("请选择还有余量的票种", "Choose a ticket type that is still available")) {
                guard picked != nil else {
                    session.report(L17Copy("请选择还有余量的票种", "Choose a ticket type that is still available"))
                    return
                }
                session.dismissSheets()
                session.go(CheinLink.to("checkout"))
            }
        }
        .padding(L17Metric.inset)
    }
}

struct L17CheckoutSheet: View {
    @Binding var session: L17Session
    @ObservedObject private var cart = L17Cart.shared
    @State private var name = "探索者"
    @State private var phone = ""
    @State private var promo = ""
    @State private var promoOK = false
    @State private var promoBusy = false
    @State private var promoError: CheinCopy?
    @State private var consent = false
    @State private var consentError = false
    @Environment(\.cheinLang) private var lang

    private var unit: Int { cart.unit }
    private var off: Int { promoOK ? min(10, cart.subtotal) : 0 }
    private var total: Int { cart.subtotal - off }
    private var missing: CheinCopy? {
        if name.trimmingCharacters(in: .whitespaces).isEmpty { return L17Copy("还差姓名", "Name is still missing") }
        if phone.isEmpty { return L17Copy("请先绑定手机号", "Link a phone number first") }
        if !consent { return L17Copy("请先勾选同意", "Check the box to agree first") }
        return nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                L17SheetHeader(title: L17Copy("确认订单", "Confirm order"), isComplete: missing == nil, missing: missing ?? L17Copy("请补全订单", "Finish the order"), onConfirm: pay) {
                    session.dismissSheet()
                }
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    L17Text(L17Data.topic("t1").title, style: .title3, weight: .bold)
                    L17Text(L17Copy("城市定向 · 3 章 · 上海", "City Orienteering · 3 chapters · Shanghai"), style: .caption, color: CheinColor.textSecondary)
                }
                .padding(L17Metric.inset)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                Button(action: { session.present(.buy) }) {
                    HStack {
                        L17Text(L17Copy("\(cart.name.zh) × \(cart.qty)", "\(cart.name.en) × \(cart.qty)"), style: .body, weight: .semibold)
                        Spacer()
                        L17Text(L17Copy("¥\(unit)", "¥\(unit)"), style: .body)
                        L17Icon(name: "chevron.right", color: CheinColor.textTertiary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
                L17Text(L17Copy("可玩至购买后 90 天 · 期间随时开玩", "Play for 90 days after purchase, whenever you want"), style: .footnote, color: CheinColor.textSecondary)
                L17Text(L17Copy("参与人信息", "Who is coming"), style: .title3, weight: .semibold)
                L17Text(L17Copy("姓名", "Name"), style: .footnote, color: CheinColor.textTertiary)
                CheinField(L17Copy("输入姓名", "Enter a name").text(lang), text: $name)
                Button(action: {
                    if phone.isEmpty {
                        phone = "138****6620"
                        session.report(L17Copy("已绑定手机号", "Phone number linked"))
                    } else {
                        session.report(L17Copy("手机号已绑定", "Phone number already linked"))
                    }
                }) {
                    HStack {
                        L17Text(L17Copy("手机号", "Phone"), style: .body)
                        Spacer()
                        L17Text(phone.isEmpty ? L17Copy("绑定手机号", "Link a phone number") : L17Copy(phone, phone), style: .body, color: phone.isEmpty ? CheinColor.textTertiary : CheinColor.success)
                    }
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .padding(.horizontal, L17Metric.inset)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L17PressStyle())
                L17Text(L17Copy("费用明细", "Charges"), style: .title3, weight: .semibold)
                fee(L17Copy("\(cart.name.zh) × \(cart.qty)", "\(cart.name.en) × \(cart.qty)"), "¥\(cart.subtotal)")
                if promoOK { fee(L17Copy("优惠码", "Promo code"), "-¥\(off)") }
                fee(L17Copy("截止日期", "Valid through"), lang == .en ? "90 days after purchase" : "购买后 90 天")
                fee(L17Copy("总计", "Total"), "¥\(total)")
                Button(action: {
                    session.ask(L17Dialog(
                        title: L17Copy("购买须知与退款规则", "Purchase notice and refund rules"),
                        message: L17Copy("未开始游玩可随时全额退款；已开始游玩不支持退款。通行证有效期 90 天，过期未玩自动退款。", "A full refund is available until you start. After you start, it is not refundable. The pass lasts 90 days and refunds itself if you never play."),
                        confirmTitle: L17Copy("知道了", "Got it"),
                        cancelTitle: nil,
                        confirmID: "rules-read"
                    ))
                }) {
                    HStack {
                        L17Text(L17Copy("购买须知与退款规则", "Purchase notice and refund rules"), style: .body)
                        Spacer()
                        L17Icon(name: "chevron.right", color: CheinColor.textTertiary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
                HStack {
                    trust("checkmark", L17Copy("未玩随时退", "Refund anytime if unplayed"))
                    trust("lock", L17Copy("支付安全", "Payment security"))
                    trust("ticket", L17Copy("即买即玩", "Buy and play instantly"))
                }
                L17Text(L17Copy("优惠码", "Promo code"), style: .title3, weight: .semibold)
                HStack {
                    CheinField(L17Copy("输入优惠码", "Enter a promo code").text(lang), text: $promo)
                    Button(action: applyPromo) {
                        L17Text(promoOK ? L17Copy("清除", "Remove") : (promoBusy ? L17Copy("核验中…", "Checking…") : L17Copy("使用", "Use")), style: .footnote, weight: .semibold)
                            .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                    .disabled(promoBusy)
                }
                if let promoError {
                    L17Text(promoError, style: .footnote, color: CheinColor.destructive)
                }
                Button(action: {
                    consent.toggle()
                    if consent { consentError = false }
                }) {
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        Image(systemName: consent ? "checkmark.circle.fill" : "circle")
                            .font(.chein(.title3))
                            .foregroundStyle(consent ? CheinColor.success : CheinColor.textTertiary)
                        L17Text(L17Copy("同意将姓名、手机号提供给主办方，用于报名核验", "I agree to share my name and phone number with the host for sign-up verification"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
                if consentError {
                    L17Text(L17Copy("请先勾选同意", "Check the box to agree first"), style: .footnote, color: CheinColor.destructive)
                }
                HStack {
                    VStack(alignment: .leading) {
                        L17Text(L17Copy("¥\(total)", "¥\(total)"), style: .title2, weight: .bold)
                        L17Text(L17Copy("\(cart.headcount) 人", cart.headcount == 1 ? "1 person" : "\(cart.headcount) people"), style: .caption, color: CheinColor.textTertiary)
                    }
                    Spacer()
                    L17Commit(title: L17Copy("去支付", "Pay"), isComplete: missing == nil, missing: missing ?? L17Copy("请补全订单", "Finish the order"), action: pay)
                        .frame(maxWidth: L17Metric.poster)
                }
                CheinButton(L17Copy("在完整结算页打开", "Open on the full settlement page").text(lang), kind: .secondary) { session.dismissSheets(); session.go(CheinLink.to("checkout")) }
            }
            .padding(L17Metric.inset)
        }
        .onChange(of: session.dialogTick) { _, _ in
            if session.dialogPick == "rules-read" { session.report(L17Copy("已阅读", "Read")) }
        }
    }

    private func fee(_ title: CheinCopy, _ value: String) -> some View {
        HStack {
            L17Text(title, style: .subhead, color: CheinColor.textSecondary)
            Spacer()
            L17Text(L17Copy(value, value), style: .subhead, weight: .semibold)
        }
    }

    private func trust(_ symbol: String, _ title: CheinCopy) -> some View {
        VStack(spacing: L17Metric.tight) {
            L17Icon(name: symbol, color: CheinColor.success)
            L17Text(title, style: .caption, alignment: .center)
        }
        .frame(maxWidth: .infinity)
    }

    private func applyPromo() {
        if promoOK { promoOK = false; promo = ""; promoError = nil; return }
        let code = promo.trimmingCharacters(in: .whitespaces)
        if code.isEmpty {
            promoError = L17Copy("请输入优惠码", "Enter a promo code")
            return
        }
        promoBusy = true
        promoError = nil
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            promoBusy = false
            if code.uppercased().hasPrefix("CHENGYIN") {
                promoOK = true
                session.report(L17Copy("已减免 ¥10", "¥10 off"))
            } else {
                promoError = L17Copy("优惠码无效或已使用（试试 CHENGYIN10）", "That code is invalid or already used (try CHENGYIN10)")
            }
        }
    }

    private func pay() {
        if phone.isEmpty {
            session.report(L17Copy("请先绑定手机号", "Link a phone number first"))
            return
        }
        if !consent {
            consentError = true
            return
        }
        if let missing {
            session.report(missing)
            return
        }
        session.dismissSheets()
        session.go(CheinLink.to("checkout-success"))
        session.report(L17Copy("正在去支付", "Taking you to pay"))
    }
}

struct L17VoteSheet: View {
    @Binding var session: L17Session
    @State private var stars = -1
    @State private var text = ""
    @State private var photos = 0
    @Environment(\.cheinLang) private var lang

    private var ready: Bool { stars >= 0 && !text.trimmingCharacters(in: .whitespaces).isEmpty }
    private var missing: CheinCopy {
        if stars < 0 { return L17Copy("请先评分", "Pick a rating first") }
        return L17Copy("请输入您的评价内容...", "Write your review...")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("评价路线", "Rate this route"), isComplete: ready, missing: missing, onConfirm: submit) { session.dismissSheet() }
            HStack {
                ForEach(0..<5, id: \.self) { index in
                    Button(action: { stars = index }) {
                        L17Icon(name: index <= stars ? "star.fill" : "star", style: .title2, color: index <= stars ? CheinColor.warning : CheinColor.textTertiary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(L17Copy("评 \(index + 1) 星", "Rate \(index + 1) stars").text(lang)))
                }
            }
            CheinField(L17Copy("请输入您的评价内容...", "Write your review...").text(lang), text: $text)
            HStack {
                ForEach(0..<photos, id: \.self) { index in
                    ZStack(alignment: .topTrailing) {
                        L17Mark(symbol: "photo").frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        Button(action: { photos = max(0, photos - 1) }) {
                            L17Icon(name: "trash", style: .caption, color: CheinColor.destructive)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(L17PressStyle())
                        .accessibilityLabel(Text(L17Copy("删除第\(index + 1)张图片", "Delete photo \(index + 1)").text(lang)))
                    }
                }
                if photos < 9 {
                    Button(action: { photos += 1 }) {
                        VStack {
                            L17Icon(name: "camera")
                            L17Text(L17Copy("添加图片", "Add a photo"), style: .caption)
                        }
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
            L17Commit(title: L17Copy("发布评价", "Post review"), isComplete: ready, missing: missing, action: submit)
        }
        .padding(L17Metric.inset)
    }

    private func submit() {
        guard ready else { session.report(missing); return }
        session.dismissSheet()
        session.report(L17Copy("评价成功", "Review posted"))
    }
}

struct L17PrepSheet: View {
    @Binding var session: L17Session
    @ObservedObject private var store = L17PrepStore.shared
    private var checks: [Bool] { store.checks }

    private var items: [CheinCopy] {
        [
            L17Copy("已阅读安全须知，注意交通与人身安全", "Safety notice read; watch for traffic and personal safety"),
            L17Copy("手机电量充足，已开启定位", "Phone is well charged and location is on"),
            L17Copy("已和同行伙伴确认集合点", "Meeting point confirmed with your companions")
        ]
    }
    private var ready: Bool { checks.allSatisfy { $0 } }
    private var missing: CheinCopy {
        if let index = checks.firstIndex(of: false) { return items[index] }
        return L17Copy("请勾选全部准备项", "Check every prep item")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("开局前准备", "Pre-round prep"), isComplete: ready, missing: missing, onConfirm: start) { session.dismissSheet() }
            HStack {
                L17Text(L17Copy("可玩时段", "Hours you can play"), style: .body)
                Spacer()
                L17Text(L17Copy("白天 06:00–20:00", "Daytime 06:00–20:00"), style: .footnote, color: CheinColor.textSecondary)
            }
            ForEach(items.indices, id: \.self) { index in
                Button(action: { store.checks[index].toggle() }) {
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        Image(systemName: checks[index] ? "checkmark.circle.fill" : "circle")
                            .font(.chein(.title3))
                            .foregroundStyle(checks[index] ? CheinColor.success : CheinColor.textTertiary)
                        L17Text(items[index], style: .body)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
            }
            L17Commit(title: L17Copy("开始游玩", "Start playing"), isComplete: ready, missing: missing, action: start)
        }
        .padding(L17Metric.inset)
    }

    private func start() {
        guard ready else { session.report(missing); return }
        session.dismissSheets()
        session.go(CheinLink.to("play-session"))
    }
}

struct L17PhotoSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("评价图片", "Review photo"), onClose: { session.dismissSheet() })
            L17Mark(symbol: "photo").frame(height: L17Metric.poster).frame(maxWidth: .infinity)
            CheinButton(L17Copy("关闭", "Close").text(lang), kind: .secondary) { session.dismissSheet() }
        }
        .padding(L17Metric.inset)
    }
}

struct L17LoginHintSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("登录后解锁", "Log in to unlock"), onClose: { session.dismissSheet() })
            L17Text(L17Copy("登录城瘾，购买后即可查看全部章节", "Log in to Chein. After you buy, every chapter opens"), style: .body, color: CheinColor.textSecondary, alignment: .center)
            CheinButton(L17Copy("登录", "Log in").text(lang)) { session.dismissSheets(); session.go(CheinLink.to("login")) }
        }
        .padding(L17Metric.inset)
    }
}

struct L17TopicTickets: View {
    @Binding var session: L17Session
    @State private var open = 0
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                CheinBackButton {}
                L17Text(L17Copy("主题", "Themes"), style: .body, weight: .semibold)
                    .frame(maxWidth: .infinity)
                L17IconButton(name: "magnifyingglass", label: L17Copy("搜索", "Search")) { session.go(CheinLink.to("topic-list")) }
            }
            .padding(.horizontal, L17Metric.tight)
            switch session.pageState {
            case "loading":
                VStack(spacing: L17Metric.stack) {
                    CheinColor.secondaryFill.frame(height: L17Metric.hero).clipShape(CheinRadius.continuous(CheinRadius.card))
                    L17Text(L17Copy("正在取票", "Getting ticket"), style: .footnote, color: CheinColor.textSecondary)
                }
                .padding(L17Metric.inset)
                Spacer()
            case "error":
                L17ErrorState(title: L17Copy("票夹没取到", "Couldn’t get the Tickets wallet"), retry: L17Copy("重试", "Try again")) { session.pageState = "normal" }
                Spacer()
            case "empty":
                L17EmptyState(symbol: "ticket", title: L17Copy("这座城市还没有主题", "This city has no themes yet"), actionTitle: L17Copy("换个城市", "Change city"), primary: false) { session.go(CheinLink.to("city-picker")) }
                Spacer()
            default:
                ScrollView {
                    VStack(spacing: L17Metric.tight) {
                        ForEach(Array(L17Data.topics.enumerated()), id: \.element.id) { index, topic in
                            ticket(topic, index: index)
                        }
                    }
                    .padding(L17Metric.inset)
                }
            }
        }
        .l17Chrome($session)
    }

    private func ticket(_ topic: L17Topic, index: Int) -> some View {
        let expanded = open == index
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            Button(action: { open = index }) {
                HStack(spacing: L17Metric.stack) {
                    L17Mark(symbol: topic.symbol).frame(width: L17Metric.row, height: L17Metric.row)
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(L17Copy(String(format: "No.%03d", index + 1), String(format: "No.%03d", index + 1)), style: .caption, color: CheinColor.textTertiary)
                        L17Text(topic.title, style: .body, weight: .bold)
                        L17Text(L17Copy("\(topic.city.zh) · \(topic.look.zh)", "\(topic.city.en) · \(topic.look.en)"), style: .caption, color: CheinColor.textSecondary)
                    }
                    Spacer()
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("打开主题 \(topic.title.zh)", "Open theme \(topic.title.en)").text(lang)))
            if expanded {
                L17Text(topic.subtitle, style: .footnote, color: CheinColor.textSecondary)
                HStack {
                    metric("\(topic.hours * 60)", L17Copy("分钟", "min"))
                    metric(String(format: "%.1f", 2 + Double(index) * 0.4), L17Copy("公里", "km"))
                    metric("\(3 + (index % 3))", L17Copy("章", "chapters"))
                    metric(topic.look.text(lang), L17Copy("外观", "Look"))
                }
                HStack {
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(L17Copy("\(topic.sold) 人已报名", "\(topic.sold) signed up"), style: .caption, color: CheinColor.success)
                        L17Text(L17Copy("一条步行路线 · \(topic.city.zh)", "A walking route · \(topic.city.en)"), style: .caption, color: CheinColor.textTertiary)
                    }
                    Spacer()
                    Button(action: { session.go(CheinLink.to("topic-detail")) }) {
                        L17Text(L17Copy("选择", "Select"), style: .body, weight: .semibold, color: CheinColor.primaryText)
                            .padding(.horizontal, L17Metric.block)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(L17Copy("选择 \(topic.title.zh)", "Select \(topic.title.en)").text(lang)))
                }
            }
        }
        .padding(L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .animation(CheinMotion.push, value: expanded)
    }

    private func metric(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: L17Metric.tight) {
            L17Text(L17Copy(value, value), style: .body, weight: .bold, alignment: .center)
            L17Text(label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
        }
        .frame(maxWidth: .infinity)
    }
}

struct L17RunHistorySheet: View {
    @Binding var session: L17Session

    private let runs: [(CheinCopy, CheinCopy, String)] = [
        (L17Copy("12月6日 19:40", "Dec 6, 19:40"), L17Copy("通关 · 第 12 名 · 6/6 站 · 3.4 公里 · 186 分钟", "Cleared · 12th · 6/6 stops · 3.4 km · 186 min"), "medal"),
        (L17Copy("11月22日 14:05", "Nov 22, 14:05"), L17Copy("中途结束 · 第 2 章 · 4/6 站 · 2.1 公里 · 142 分钟", "Stopped midway · chapter 2 · 4/6 stops · 2.1 km · 142 min"), "clock")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                L17SheetHeader(title: L17Copy("游玩记录", "Run history"), onClose: { session.dismissSheet() })
                ForEach(runs.indices, id: \.self) { index in
                    let run = runs[index]
                    Button(action: {
                        session.dismissSheets()
                        session.go(CheinLink.to("journey-report"))
                    }) {
                        HStack(spacing: L17Metric.stack) {
                            L17Icon(name: run.2, color: CheinColor.warning)
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Text(run.0, style: .body, weight: .semibold)
                                L17Text(run.1, style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer(minLength: L17Metric.tight)
                            L17Icon(name: "chevron.right", color: CheinColor.textTertiary)
                        }
                        .padding(L17Metric.stack)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(run.0.text(lang) + "，" + run.1.text(lang) + "，" + L17Copy("查看战报", "View the report").text(lang)))
                }
                L17Text(L17Copy("战报只读，记录不会因为重玩而被覆盖。", "The report is read-only. A replay does not overwrite the record."), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
            .padding(L17Metric.inset)
        }
    }

    @Environment(\.cheinLang) private var lang
}

struct L17TextSizeSheet: View {
    @Binding var session: L17Session
    @ObservedObject private var reading = L17Reading.shared
    @Environment(\.cheinLang) private var lang

    private let steps = [L17Copy("标准", "Standard"), L17Copy("大", "Large"), L17Copy("特大", "Extra large")]

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("文字大小", "Text size"), onClose: { session.dismissSheet() })
            HStack(spacing: L17Metric.tight) {
                ForEach(steps.indices, id: \.self) { index in
                    Button(action: {
                        reading.step = index
                        session.report(L17Copy("文字大小已调整", "Text size updated"))
                    }) {
                        L17Text(steps[index], style: .footnote, weight: .semibold, color: reading.step == index ? CheinColor.primaryText : CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .background(reading.step == index ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
            L17Text(L17Copy("只影响主题和模板页面；系统的「更大字体」会在 App 里自动生效。", "This only changes theme and template pages. The system’s larger text still applies across the app."), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity)
            Spacer()
        }
        .padding(L17Metric.inset)
        .environment(\.dynamicTypeSize, reading.size)
    }
}

struct L17CharacterCard: View {
    let character: L17Character
    let onClose: () -> Void
    let onRoute: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var open = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            CheinColor.ground.opacity(open ? 0.72 : 0).ignoresSafeArea()
                .onTapGesture(perform: close)
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                HStack {
                    Spacer()
                    L17IconButton(name: "xmark", label: L17Copy("关闭", "Close"), action: close)
                }
                L17Mark(symbol: character.symbol).frame(height: L17Metric.hero).frame(maxWidth: .infinity)
                L17Text(character.role, style: .caption, weight: .semibold)
                    .padding(.horizontal, L17Metric.stack)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                L17Text(character.name, style: .title2, weight: .bold)
                L17Text(character.identity, style: .footnote, color: CheinColor.textSecondary)
                L17Text(character.story, style: .body)
                L17Text(character.quote, style: .body, color: CheinColor.textSecondary)
                    .padding(L17Metric.stack)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                L17Flow(spacing: L17Metric.tight) {
                    ForEach(character.chapters, id: \.zh) { chapter in
                        L17Text(L17Copy("出场 · \(chapter.zh)", "Appears · \(chapter.en)"), style: .caption)
                            .padding(.horizontal, L17Metric.stack)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                }
                HStack(spacing: L17Metric.stack) {
                    CheinButton(L17Copy("关闭", "Close").text(lang), kind: .secondary, action: close)
                    CheinButton(L17Copy("看他的路线", "See their route").text(lang), action: onRoute)
                }
            }
            .padding(L17Metric.inset)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .padding(L17Metric.inset)
            .scaleEffect(open ? 1 : 0.6)
            .opacity(open ? 1 : 0)
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { open = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func close() {
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { open = false } completion: { onClose() }
    }
}

struct L17ChapterFlip: View {
    let index: Int
    let onClose: () -> Void
    let onStart: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var open = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var chapter: L17Chapter { L17Data.chapters[index] }

    var body: some View {
        let parts = split(chapter.title)
        let mins = chapter.nodes.reduce(0) { $0 + $1.minutes }
        ZStack {
            CheinColor.ground.opacity(open ? 0.55 : 0).ignoresSafeArea()
                .onTapGesture(perform: close)
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                ZStack(alignment: .topTrailing) {
                    L17Mark(symbol: chapter.nodes.first?.symbol ?? "book.closed").frame(height: L17Metric.hero).frame(maxWidth: .infinity)
                    L17IconButton(name: "xmark", label: L17Copy("收起章节卡", "Close the chapter card"), action: close)
                        .padding(L17Metric.tight)
                }
                L17Text(parts.0, style: .caption, weight: .semibold, color: CheinColor.warning)
                L17Text(parts.1, style: .title2, weight: .bold)
                L17Text(L17Copy("\(chapter.nodes.count) 个节点 · 约 \(mins) 分钟", "\(chapter.nodes.count) stops · about \(mins) min"), style: .footnote, color: CheinColor.textTertiary)
                L17Text(chapter.story, style: .body, color: CheinColor.textSecondary)
                L17Text(L17Copy("人物", "People"), style: .caption, weight: .semibold, color: CheinColor.textTertiary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: L17Metric.inset) {
                        ForEach(L17Cast.all) { person in
                            VStack(spacing: L17Metric.tight) {
                                L17Icon(name: person.symbol, style: .title3)
                                L17Text(person.name, style: .caption, alignment: .center)
                            }
                            .frame(width: CheinSpace.rowHeight)
                        }
                    }
                }
                L17Text(L17Copy("站点", "Stops"), style: .caption, weight: .semibold, color: CheinColor.textTertiary)
                ForEach(Array(chapter.nodes.enumerated()), id: \.element.id) { offset, node in
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        L17Text(L17Copy("\(offset + 1)", "\(offset + 1)"), style: .caption, weight: .bold, color: CheinColor.primaryText, alignment: .center)
                            .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                            .background(CheinColor.warning, in: Circle())
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            L17Text(node.name, style: .body, weight: .semibold)
                            L17Text(L17Copy("\(node.address.zh) · 约 \(node.minutes) 分钟 · \(node.game.zh)", "\(node.address.en) · about \(node.minutes) min · \(node.game.en)"), style: .caption, color: CheinColor.textTertiary)
                        }
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                CheinButton(L17Copy("开始这一章", "Start this chapter").text(lang), action: onStart)
            }
            .padding(L17Metric.inset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .padding(L17Metric.inset)
            .scaleEffect(open ? 1 : 0.35)
            .rotation3DEffect(.degrees(open ? 0 : -70), axis: (x: 0, y: 1, z: 0))
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.push) { open = true }
        }
        .accessibilityAddTraits(.isModal)
    }

    private func close() {
        withAnimation(reduceMotion ? nil : CheinMotion.push) { open = false } completion: { onClose() }
    }

    private func split(_ title: CheinCopy) -> (CheinCopy, CheinCopy) {
        func pair(_ text: String) -> (String, String) {
            let bits = text.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
            if bits.count >= 2 { return (bits[0], bits[1]) }
            return (text, text)
        }
        let zh = pair(title.zh)
        let en = pair(title.en)
        return (L17Copy(zh.0, en.0), L17Copy(zh.1, en.1))
    }
}
