import SwiftUI
import CheinDesign

struct L17TopicDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @State private var tab = 0
    @State private var openChapter: String?
    @State private var spoiler = false
    @State private var showMoreReviews = false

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
                    CheinButton(L17Copy("返回", "Back").text(lang), kind: .secondary) { session.report(L17Copy("已返回上一页", "Went back")) }
                }
                .frame(maxWidth: .infinity)
                .padding(L17Metric.section)
            default:
                content
            }
        }
        .onChange(of: session.menuTick) { _, _ in
            switch session.menuPick {
            case "tdt-share": session.show(.share(shareText))
            case "tdt-map": session.go("roam-map")
            case "tdt-report-false": session.report(L17Copy("举报已提交，我们会尽快处理", "Report submitted. We'll handle it soon"))
            case "tdt-report-illegal": session.report(L17Copy("举报已提交，我们会尽快处理", "Report submitted. We'll handle it soon"))
            case "tdt-report-other": session.go("report")
            case "tdt-report":
                session.show(.menu(L17Menu(id: "tdt-reasons", title: L17Copy("选择举报原因", "Choose a report reason"), items: [
                    L17MenuItem(id: "tdt-report-false", title: L17Copy("内容不实或夸大", "Misleading or exaggerated")),
                    L17MenuItem(id: "tdt-report-illegal", title: L17Copy("涉及违法违规", "Illegal")),
                    L17MenuItem(id: "tdt-report-other", title: L17Copy("其他（填写说明）", "Something else (add a note)"))
                ])))
            default: break
            }
        }
    }

    private var shareText: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(topic.title.text(lang))"
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                welcome
                if session.pageState == "offline" {
                    L17Banner(symbol: "wifi.slash", text: L17Copy("网络未连接，请稍后再试", "No connection. Please try again later"), tone: CheinColor.warning)
                }
                hero
                banner
                stats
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

    private var welcome: some View {
        VStack(spacing: L17Metric.stack) {
            HStack {
                CheinBackButton {}
                Spacer()
                L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) {
                    session.show(.menu(L17Menu(id: "tdt-more", title: nil, items: [
                        L17MenuItem(id: "tdt-share", title: L17Copy("分享", "Share")),
                        L17MenuItem(id: "tdt-map", title: L17Copy("查看路线地图", "View the route map")),
                        L17MenuItem(id: "tdt-report", title: L17Copy("举报", "Report"), destructive: true)
                    ])))
                }
            }
            L17Mark(symbol: topic.symbol).frame(height: L17Metric.poster).frame(maxWidth: .infinity).clipShape(CheinRadius.continuous(CheinRadius.card))
            L17Text(topic.type, style: .caption, color: CheinColor.textSecondary, alignment: .center).frame(maxWidth: .infinity)
            L17Text(topic.title, style: .title1, weight: .bold, alignment: .center).frame(maxWidth: .infinity)
            L17Text(topic.subtitle, style: .body, color: CheinColor.textSecondary, alignment: .center).frame(maxWidth: .infinity)
            Button(action: { tab = 0 }) {
                L17Text(L17Copy("查看详情与报名", "View details and sign up"), style: .body, weight: .semibold)
                    .frame(minHeight: CheinHit.minimum)
                    .padding(.horizontal, L17Metric.block)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            Button(action: { session.go("friend-profile") }) {
                HStack {
                    L17Icon(name: "person.circle", style: .title3)
                    L17Text(lang == .en ? L17Copy("Published by \(topic.author.en)", "Published by \(topic.author.en)") : L17Copy("\(topic.author.zh) 发布", "\(topic.author.zh) 发布"), style: .footnote)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            L17Text(L17Copy("\(topic.city.zh) · \(topic.type.zh)", "\(topic.city.en) · \(topic.type.en)"), style: .caption, color: CheinColor.textTertiary)
            L17Text(topic.title, style: .title1, weight: .bold)
            L17Text(L17Copy("沿着城市年轮，找到建筑细节与街区故事。六座老建筑、三章线索，一个下午走完一段上海。", "Follow the city's rings to building details and block stories. Six old buildings, three chapters of clues, one afternoon of Shanghai."), style: .footnote, color: CheinColor.textSecondary)
            HStack(spacing: L17Metric.stack) {
                Button(action: ctaAction) {
                    L17Text(ctaTitle, style: .body, weight: .semibold, color: ctaOff ? CheinColor.textSecondary : CheinColor.primaryText)
                        .padding(.horizontal, L17Metric.block)
                        .frame(minHeight: CheinSpace.cta)
                        .background(ctaOff ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(false)
                L17IconButton(name: session.favorited.contains(topic.id) ? "bookmark.fill" : "bookmark", label: L17Copy("收藏主题", "Save theme")) {
                    if session.pageState == "signed-out" { session.go("login") }
                    else {
                        if session.favorited.contains(topic.id) { session.favorited.remove(topic.id) } else { session.favorited.insert(topic.id) }
                        session.report(L17Copy("已收藏", "Saved"))
                    }
                }
                L17ShareButton(title: topic.title, label: L17Copy("分享主题", "Share theme"))
            }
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

    private func ctaAction() {
        switch session.pageState {
        case "applied": session.go("ticket-wallet")
        case "sold-out": session.report(L17Copy("本期已售罄，收藏后加场会通知你", "Sold out this period. Save it to get notified when sessions are added"))
        case "ended": session.report(L17Copy("主题已截止", "Theme closed"))
        case "signed-out": session.go("login")
        case "offline": session.report(L17Copy("网络未连接，请稍后再试", "No connection. Please try again later"))
        default:
            if topic.price == 0 { session.show(.sessionPick) } else { session.show(.buy) }
        }
    }

    @ViewBuilder
    private var banner: some View {
        switch session.pageState {
        case "signed-out":
            L17Banner(symbol: "person", text: L17Copy("登录后可购买、收藏和评价", "Log in to buy, save, and review"), actionTitle: L17Copy("登录", "Log in")) { session.go("login") }
        case "sold-out":
            L17Banner(symbol: "ticket", text: L17Copy("本期票已售罄，收藏后加场会第一时间通知你", "Tickets sold out this period. Save it to be the first to know when sessions are added"))
        case "ended":
            L17Banner(symbol: "clock", text: L17Copy("主题已截止，不再开放购买", "Theme closed; no longer available to buy"), tone: CheinColor.destructive)
        case "applied":
            L17Banner(symbol: "ticket", text: L17Copy("你已购买此主题，通行证在票夹里", "You've bought this theme; the pass is in your tickets wallet"), actionTitle: L17Copy("去票夹", "Go to wallet")) { session.go("ticket-wallet") }
        default:
            EmptyView()
        }
    }

    private var stats: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                Button(action: { session.report(L17Copy("通关得勋章「\(topic.title.zh) · 通关」", "Finish to earn the badge “\(topic.title.en) · clear”")) }) {
                    stat(L17Copy("主题徽章", "Theme badge"), L17Copy("通关可得", "Earn on finish"), symbol: "star")
                }
                .buttonStyle(.plain)
                stat(L17Copy("评价", "Rating"), L17Copy(String(format: "%.1f", topic.rating), String(format: "%.1f", topic.rating)))
                stat(L17Copy("预计游玩", "Time"), L17Copy("\(topic.hours)+ 小时", "\(topic.hours)+ hr"))
                stat(L17Copy("总里程", "Distance"), L17Copy("3.2 公里", "3.2 km"))
                stat(L17Copy("游玩关卡", "Stops"), L17Copy("\(topic.nodes) 站", "\(topic.nodes) stops"))
                stat(L17Copy("已参加", "Joined"), L17Copy("\(topic.sold) 人", "\(topic.sold) people"))
            }
        }
    }

    private func stat(_ label: CheinCopy, _ value: CheinCopy, symbol: String? = nil) -> some View {
        VStack(spacing: L17Metric.tight) {
            L17Text(label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
            if let symbol { L17Icon(name: symbol, color: CheinColor.warning) }
            else { L17Text(value, style: .title3, weight: .semibold, alignment: .center) }
            if symbol != nil { L17Text(value, style: .caption, color: CheinColor.textTertiary, alignment: .center) }
        }
        .frame(width: L17Metric.hero / 2)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17Text(topic.title, style: .title3, weight: .bold)
            L17Text(topic.subtitle, style: .body, color: CheinColor.textSecondary)
            L17Text(L17Copy("参与商家 · 3 家", "Participating merchants · 3"), style: .title3, weight: .semibold)
            merchant(L17Copy("思南书局", "Sinan Books"), L17Copy("到店送一张年份书签", "A year bookmark in the shop"), L17Copy("老洋房里的书店，第一章的线索藏在二楼", "A bookshop in an old house. Chapter one hides upstairs"), "book.closed")
            merchant(L17Copy("老码头咖啡", "Old Dock Coffee"), L17Copy("出示通行证拿铁减 8 元", "Show the pass, ¥8 off a latte"), L17Copy("外滩边上的烘焙工坊", "A bakery by the Bund"), "cup.and.saucer")
            merchant(L17Copy("大世界茶室", "Great World teahouse"), L17Copy("免费续一壶茶", "A free refill of tea"), L17Copy("钟声曾经传到的地方", "Where the bell once reached"), "cup.and.heat.waves")
            if applied {
                Button(action: { session.show(.prep) }) {
                    HStack {
                        L17Icon(name: "clock")
                        L17Text(L17Copy("开局前准备 · 还有未勾选的项", "Before you start · some items are still open"), style: .body)
                        Spacer()
                        L17Icon(name: "chevron.right", color: CheinColor.textTertiary)
                    }
                    .padding(L17Metric.inset)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(.plain)
            }
            L17Text(L17Copy("节点介绍", "Stop intro"), style: .title3, weight: .semibold)
            ForEach(L17Data.chapters) { chapter in
                Button(action: { openChapter = openChapter == chapter.id ? nil : chapter.id }) {
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(chapter.title, style: .body, weight: .semibold)
                        L17Text(L17Copy("\(chapter.nodes.count) 个节点 · 约 \(chapter.nodes.reduce(0) { $0 + $1.minutes }) 分钟", "\(chapter.nodes.count) stops · about \(chapter.nodes.reduce(0) { $0 + $1.minutes }) min"), style: .caption, color: CheinColor.textTertiary)
                        if openChapter == chapter.id {
                            L17Text(chapter.story, style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(L17Metric.stack)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(.plain)
            }
            L17Text(L17Copy("活动内容", "Event content"), style: .title3, weight: .semibold)
            L17Text(L17Copy("1937 年的一个清晨，城里的钟楼一夜之间停摆。七十年后，有人在老建筑的门牌、窗棂和奠基石上留下了一串年份。", "One morning in 1937 the bell tower stopped. Seventy years later someone left a string of years on doorplates, window frames, and foundation stones."), style: .body, color: CheinColor.textSecondary)
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(L17Copy("出发前", "Before you go"), style: .subhead, weight: .semibold)
                ForEach([
                    L17Copy("标准单人票 ¥39", "Standard solo ticket ¥39"),
                    L17Copy("双人同玩票 ¥69 · 2 人同玩一张票", "Pair ticket ¥69 · two people, one ticket"),
                    L17Copy("含线索卡、到店礼、通关勋章", "Includes clue cards, shop gifts, and a finish badge"),
                    L17Copy("中途可暂停，下次接着玩", "You can pause and pick up next time"),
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
                brand(L17Copy("外滩夜行俱乐部", "Bund Night Club"), L17Copy("俱乐部", "Club")) { session.go("club-detail") }
                brand(L17Copy("思南书局", "Sinan Books"), L17Copy("商家", "Shop")) { session.go("topic-merchant-info") }
                brand(L17Copy("老码头咖啡", "Old Dock Coffee"), L17Copy("商家", "Shop")) { session.go("topic-merchant-info") }
            }
            L17Text(L17Copy("组队", "Team up"), style: .title3, weight: .semibold)
            Button(action: {
                if applied { session.go("my-teams") }
                else { session.report(L17Copy("购买后可在地图上组队", "After purchase, you can team up on the map")) }
            }) {
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    HStack {
                        L17Text(L17Copy("已组 2 支队伍", "2 teams so far"), style: .footnote)
                        Spacer()
                        L17Text(L17Copy("还差 3 人", "3 seats left"), style: .footnote, color: CheinColor.warning)
                    }
                    team(L17Copy("周六下午 · 年份侦探队", "Saturday · year detectives"), L17Copy("3/4 · 还差 1 人", "3/4 · 1 seat left"))
                    team(L17Copy("周日夜行 · 钟声小组", "Sunday night · bell group"), L17Copy("2/4 · 还差 2 人", "2/4 · 2 seats left"))
                }
                .padding(L17Metric.inset)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(.plain)
            reviews
            Button(action: { session.menuPick = "tdt-report"; session.menuTick += 1 }) {
                L17Text(L17Copy("举报", "Report"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            if !applied && !blocked {
                Button(action: { session.show(.sessionPick) }) {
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
                .buttonStyle(.plain)
            }
        }
    }

    private func merchant(_ name: CheinCopy, _ perk: CheinCopy, _ desc: CheinCopy, _ symbol: String) -> some View {
        Button(action: { session.go("topic-merchant-info") }) {
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Mark(symbol: symbol).frame(height: L17Metric.hero).frame(maxWidth: .infinity)
                L17Text(name, style: .body, weight: .semibold)
                L17Text(perk, style: .caption, color: CheinColor.warning)
                L17Text(desc, style: .caption, color: CheinColor.textSecondary)
                L17Text(applied ? L17Copy("去核销", "Check in") : L17Copy("去看看", "Take a look"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                    .padding(.horizontal, L17Metric.stack)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .padding(L17Metric.stack)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
    }

    private func sessionRow(_ name: CheinCopy, _ time: CheinCopy, _ meet: CheinCopy, _ price: Int, _ left: Int) -> some View {
        Button(action: {
            if session.pageState == "ended" { session.report(L17Copy("主题已截止", "Theme closed")) }
            else if left == 0 { session.report(L17Copy("该场次已售罄", "This session is sold out")) }
            else if applied { session.go("ticket-wallet") }
            else if session.pageState == "signed-out" { session.go("login") }
            else { session.show(.sessionPick) }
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
        .buttonStyle(.plain)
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
        .buttonStyle(.plain)
    }

    private func team(_ title: CheinCopy, _ sub: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(title, style: .subhead, weight: .semibold)
            L17Text(sub, style: .caption, color: CheinColor.warning)
        }
    }

    private var reviews: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack {
                L17Text(L17Copy("4.8", "4.8"), style: .title1, weight: .bold)
                VStack(alignment: .leading) {
                    L17Icon(name: "star.fill", color: CheinColor.warning)
                    L17Text(L17Copy("基于 23 条评论", "Based on 23 reviews"), style: .caption, color: CheinColor.textTertiary)
                }
                Spacer()
                Button(action: {
                    if session.pageState == "signed-out" { session.go("login") } else { session.show(.vote) }
                }) {
                    L17Text(L17Copy("写评价", "Write a review"), style: .footnote, weight: .semibold)
                        .padding(.horizontal, L17Metric.stack)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            review(L17Copy("阿柚", "Ayou"), L17Copy("12月7日", "Dec 7"), L17Copy("第一次知道门牌上能读出这么多故事，走到外滩那一章真的有点感动。", "I had no idea a doorplate could hold this much story. The Bund chapter actually moved me."), spoiler: false)
            Button(action: { spoiler = true }) {
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    L17Text(L17Copy("城市漫步者", "City walker"), style: .body, weight: .semibold)
                    L17Text(spoiler ? L17Copy("最后的答案是把六个年份加起来，钟楼停摆那年就是密码。", "The last answer adds the six years. The year the bell stopped is the code.") : L17Copy("含剧透 · 点击展开", "Contains spoilers · Tap to expand"), style: .footnote, color: CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            if showMoreReviews {
                review(L17Copy("Momo", "Momo"), L17Copy("11月21日", "Nov 21"), L17Copy("思南书局送的书签很好看，店员也知道这条线。", "The bookmark from Sinan Books is lovely, and the staff know the route."), spoiler: false)
            }
            Button(action: { showMoreReviews.toggle() }) {
                L17Text(showMoreReviews ? L17Copy("收起部分评价", "Hide some reviews") : L17Copy("查看全部 23 条评价", "View all 23 reviews"), style: .footnote, weight: .semibold)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
        }
        .padding(L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func review(_ name: CheinCopy, _ when: CheinCopy, _ text: CheinCopy, spoiler: Bool) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            HStack {
                L17Text(name, style: .body, weight: .semibold)
                L17Text(L17Copy("已实走通关", "Finished for real"), style: .caption, color: CheinColor.success)
                Spacer()
                Button(action: { session.report(L17Copy("已提交举报", "Report submitted")) }) {
                    L17Text(L17Copy("举报", "Report"), style: .caption, color: CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
            L17Text(when, style: .caption, color: CheinColor.textTertiary)
            L17Text(text, style: .footnote, color: CheinColor.textSecondary)
            Button(action: { session.show(.photo) }) {
                L17Mark(symbol: "photo").frame(width: L17Metric.row, height: L17Metric.row)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(L17Copy("评价图片", "Review photo").text(lang)))
        }
    }

    private var story: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17Text(topic.title, style: .title2, weight: .bold)
            L17Text(L17Copy("3 章 · 约 \(topic.hours) 小时 · 3.2 公里", "3 chapters · about \(topic.hours) hours · 3.2 km"), style: .footnote, color: CheinColor.textSecondary)
            L17Text(L17Copy("人物", "People"), style: .title3, weight: .semibold)
            cast(L17Copy("钟表匠老周", "Old Zhou, the clockmaker"), L17Copy("钟楼最后的守夜人", "Last night watch of the bell tower"))
            cast(L17Copy("林小姐", "Miss Lin"), L17Copy("1937 年的报社记者", "A newspaper reporter in 1937"))
            cast(L17Copy("邮差阿福", "Ah Fu the postman"), L17Copy("每封信都记得年份", "He remembers the year on every letter"))
            L17Text(L17Copy("章节", "Chapters"), style: .title3, weight: .semibold)
            ForEach(Array(L17Data.chapters.enumerated()), id: \.offset) { index, chapter in
                let locked = !applied && index == 2
                Button(action: {
                    if locked {
                        session.show(session.pageState == "signed-out" ? .loginHint : .buy)
                    } else {
                        openChapter = openChapter == chapter.id ? nil : chapter.id
                    }
                }) {
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        HStack {
                            L17Text(chapter.title, style: .body, weight: .semibold)
                            Spacer()
                            L17Icon(name: locked ? "lock" : "chevron.right", color: CheinColor.textSecondary)
                        }
                        if openChapter == chapter.id && !locked {
                            L17Text(chapter.story, style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                    .padding(L17Metric.inset)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(.plain)
            }
            if !applied && session.pageState != "ended" {
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    L17Text(L17Copy("解锁完整体验", "Unlock the whole thing"), style: .title3, weight: .bold)
                    L17Text(L17Copy("解锁后可看全部故事线、答题揭秘与到店权益", "Unlock every story line, the answers, and the shop perks"), style: .footnote, color: CheinColor.textSecondary)
                    L17Text(L17Copy(topic.price == 0 ? "免费" : "¥\(topic.price)", topic.price == 0 ? "Free" : "¥\(topic.price)"), style: .title2, weight: .bold)
                    CheinButton(L17Copy("立即解锁", "Unlock now").text(lang), enabled: session.pageState != "sold-out", disabledReason: session.pageState == "sold-out" ? L17Copy("本期已售罄", "Sold out this period").text(lang) : nil) {
                        if session.pageState == "signed-out" { session.go("login") }
                        else if session.pageState == "sold-out" { session.report(L17Copy("本期已售罄", "Sold out this period")) }
                        else { session.show(.buy) }
                    }
                    CheinButton(L17Copy("已购？去票夹", "Already bought? Open tickets").text(lang), kind: .secondary) { session.go("ticket-wallet") }
                }
                .padding(L17Metric.inset)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
        }
    }

    private func cast(_ name: CheinCopy, _ identity: CheinCopy) -> some View {
        Button(action: { session.report(L17Copy("\(name.zh) · \(identity.zh)", "\(name.en) · \(identity.en)")) }) {
            HStack(spacing: L17Metric.stack) {
                L17Icon(name: "person.crop.square", style: .title2)
                VStack(alignment: .leading) {
                    L17Text(name, style: .body, weight: .semibold)
                    L17Text(identity, style: .caption, color: CheinColor.textSecondary)
                }
                Spacer()
            }
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(L17Copy("\(name.zh)，查看人物卡", "\(name.en), view character card").text(lang)))
    }

    private var route: some View {
        let done = applied ? 2 : 0
        let total = 6
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack {
                L17Text(L17Copy("通关进度", "Progress"), style: .footnote, color: CheinColor.textSecondary)
                Spacer()
                L17Text(L17Copy("\(done)/\(total)", "\(done)/\(total)"), style: .body, weight: .semibold)
            }
            L17Text(done > 0 ? L17Copy("已点亮 \(done) 站，继续前往下一站", "\(done) stops lit. Keep going") : L17Copy("走完 \(total) 站，打开终点宝箱", "Finish \(total) stops and open the chest"), style: .body)
            Capsule().fill(CheinColor.secondaryFill).frame(height: L17Metric.tight).overlay(alignment: .leading) {
                Capsule().fill(CheinColor.warning).frame(width: L17Metric.hero * CGFloat(done) / CGFloat(total))
            }
            Button(action: { session.go("roam-map") }) {
                HStack {
                    L17Icon(name: "map", color: CheinColor.warning)
                    L17Text(L17Copy("查看地图", "View map"), style: .body, weight: .semibold)
                    Spacer()
                }
                .padding(L17Metric.inset)
                .frame(minHeight: L17Metric.hero)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(.plain)
            L17Text(L17Copy("固定路线", "Fixed route"), style: .body, weight: .bold)
            L17Text(L17Copy("按章节顺序解锁，全程约 3.2 公里，站间显示直线距离", "Unlocks in chapter order. About 3.2 km. Stops show the straight-line distance"), style: .footnote, color: CheinColor.textSecondary)
            ForEach(L17Data.chapters) { chapter in
                L17Text(chapter.title, style: .subhead, weight: .semibold)
                ForEach(chapter.nodes) { node in
                    Button(action: { session.go("poi-detail") }) {
                        HStack(alignment: .top, spacing: L17Metric.stack) {
                            L17Mark(symbol: node.symbol).frame(width: L17Metric.row, height: L17Metric.row)
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Text(node.name, style: .body, weight: .semibold)
                                L17Text(node.address, style: .caption, color: CheinColor.textTertiary)
                                L17Text(L17Copy("约 \(node.minutes) 分钟 · \(node.game.zh)", "About \(node.minutes) min · \(node.game.en)"), style: .caption, color: CheinColor.textSecondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct L17BuySheet: View {
    @Binding var session: L17Session
    @State private var option = 0
    @State private var qty = 1
    @Environment(\.cheinLang) private var lang

    private let options: [(CheinCopy, Int, String)] = [
        (L17Copy("标准单人票", "Standard solo ticket"), 39, "person"),
        (L17Copy("双人同玩票", "Pair ticket"), 69, "person.2"),
        (L17Copy("三人小队票", "Squad ticket"), 99, "person.3")
    ]

    var body: some View {
        let unit = options[option].1
        let people = option + 1
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: options[option].0, onClose: { session.presented = nil })
            L17Text(L17Copy("可玩至购买后 90 天，不用选场次", "Play for 90 days after purchase. No session to pick"), style: .footnote, color: CheinColor.textSecondary)
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(L17Copy("城瘾 · 主题门票", "Chein · theme ticket"), style: .caption, color: CheinColor.textTertiary)
                L17Text(L17Data.topic("t1").title, style: .title3, weight: .bold)
                L17Text(L17Copy("¥\(unit)", "¥\(unit)"), style: .title2, weight: .bold)
                L17Text(options[option].0, style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(L17Metric.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            HStack {
                ForEach(options.indices, id: \.self) { index in
                    Button(action: { option = index }) {
                        VStack(spacing: L17Metric.tight) {
                            L17Icon(name: options[index].2, color: option == index ? CheinColor.primaryText : CheinColor.textPrimary)
                            L17Text(options[index].0, style: .caption, weight: .semibold, color: option == index ? CheinColor.primaryText : CheinColor.textPrimary, alignment: .center)
                            L17Text(L17Copy("¥\(options[index].1)", "¥\(options[index].1)"), style: .caption, color: option == index ? CheinColor.primaryText : CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                        .padding(L17Metric.tight)
                        .background(option == index ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                L17Text(L17Copy("3 章", "3 chapters"), style: .caption).chip()
                L17Text(L17Copy("约 4 小时", "About 4 hours"), style: .caption).chip()
                L17Text(L17Copy("3.2 公里", "3.2 km"), style: .caption).chip()
                L17Text(L17Copy("中途可暂停", "Pause anytime"), style: .caption).chip()
            }
            stepper(L17Copy("购买份数", "Tickets"), value: $qty, range: 1...5)
            L17Text(L17Copy("期间可随时开玩本路线。请遵守安全须知，注意交通与人身安全。", "You can start this route anytime in the window. Read the safety note and watch traffic."), style: .footnote, color: CheinColor.textSecondary)
            HStack {
                L17Text(L17Copy("合计", "Total"), style: .body)
                Spacer()
                if people > 1 {
                    L17Text(L17Copy("人均 ¥\(unit / people)", "¥\(unit / people) each"), style: .caption, color: CheinColor.textTertiary)
                }
                L17Text(L17Copy("¥\(unit * qty)", "¥\(unit * qty)"), style: .title3, weight: .bold)
            }
            CheinButton(L17Copy("去结算", "Settle up").text(lang)) { session.show(.checkout) }
            CheinButton(L17Copy("改为选场次", "Choose a session instead").text(lang), kind: .secondary) { session.show(.sessionPick) }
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
            .buttonStyle(.plain)
            L17Text(L17Copy("\(value.wrappedValue)", "\(value.wrappedValue)"), style: .body, weight: .semibold)
            Button(action: { if value.wrappedValue < range.upperBound { value.wrappedValue += 1 } }) {
                L17Icon(name: "plus").frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(.plain)
        }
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
    private var days: [CheinCopy] {
        [L17Copy("周六 12/13", "Sat 12/13"), L17Copy("周日 12/14", "Sun 12/14"), L17Copy("周六 12/20", "Sat 12/20"), L17Copy("周日 12/21", "Sun 12/21")]
    }
    private var picked: (String, CheinCopy, CheinCopy, Int, Int)? { tickets.first { $0.0 == ticket && $0.4 > 0 } }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("选择场次", "Choose a session"), onClose: { session.presented = nil })
            L17Text(L17Copy("日期", "Date"), style: .footnote, color: CheinColor.textTertiary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(days.indices, id: \.self) { index in
                        CheinChip(days[index].text(lang), isOn: day == index) { day = index }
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
                .buttonStyle(.plain)
            }
            HStack {
                L17Text(L17Copy("参与人数", "People"), style: .body)
                Spacer()
                Button(action: { if qty > 1 { qty -= 1 } }) { L17Icon(name: "minus").frame(width: CheinHit.minimum, height: CheinHit.minimum) }.buttonStyle(.plain)
                L17Text(L17Copy("\(qty)", "\(qty)"), style: .body, weight: .semibold)
                Button(action: { if qty < 6 { qty += 1 } }) { L17Icon(name: "plus").frame(width: CheinHit.minimum, height: CheinHit.minimum) }.buttonStyle(.plain)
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
                session.show(.checkout)
            }
        }
        .padding(L17Metric.inset)
    }
}

struct L17CheckoutSheet: View {
    @Binding var session: L17Session
    @State private var name = "探索者"
    @State private var phone = ""
    @State private var promo = ""
    @State private var promoOK = false
    @State private var consent = false
    @Environment(\.cheinLang) private var lang

    private var unit: Int { 39 }
    private var off: Int { promoOK ? min(10, unit) : 0 }
    private var total: Int { unit - off }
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
                    session.presented = nil
                }
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    L17Text(L17Data.topic("t1").title, style: .title3, weight: .bold)
                    L17Text(L17Copy("城市定向 · 3 章 · 上海", "City Orienteering · 3 chapters · Shanghai"), style: .caption, color: CheinColor.textSecondary)
                }
                .padding(L17Metric.inset)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                Button(action: { session.show(.buy) }) {
                    HStack {
                        L17Text(L17Copy("标准单人票 × 1", "Standard solo ticket × 1"), style: .body, weight: .semibold)
                        Spacer()
                        L17Text(L17Copy("¥\(unit)", "¥\(unit)"), style: .body)
                        L17Icon(name: "chevron.right", color: CheinColor.textTertiary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                L17Text(L17Copy("可玩至购买后 90 天 · 期间随时开玩", "Play for 90 days after purchase, whenever you want"), style: .footnote, color: CheinColor.textSecondary)
                L17Text(L17Copy("参与人信息", "Who is coming"), style: .title3, weight: .semibold)
                CheinField(L17Copy("姓名", "Name").text(lang), text: $name)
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
                .buttonStyle(.plain)
                L17Text(L17Copy("费用明细", "Charges"), style: .title3, weight: .semibold)
                fee(L17Copy("标准单人票 × 1", "Standard solo ticket × 1"), "¥\(unit)")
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
                .buttonStyle(.plain)
                HStack {
                    trust("checkmark", L17Copy("未玩随时退", "Refund anytime if unplayed"))
                    trust("lock", L17Copy("支付安全", "Payment security"))
                    trust("ticket", L17Copy("即买即玩", "Buy and play instantly"))
                }
                L17Text(L17Copy("优惠码", "Promo code"), style: .title3, weight: .semibold)
                HStack {
                    CheinField(L17Copy("输入优惠码", "Enter a promo code").text(lang), text: $promo)
                    Button(action: applyPromo) {
                        L17Text(promoOK ? L17Copy("清除", "Remove") : L17Copy("使用", "Use"), style: .footnote, weight: .semibold)
                            .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                }
                Button(action: { consent.toggle() }) {
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        Image(systemName: consent ? "checkmark.circle.fill" : "circle")
                            .font(.chein(.title3))
                            .foregroundStyle(consent ? CheinColor.success : CheinColor.textTertiary)
                        L17Text(L17Copy("同意将姓名、手机号提供给主办方，用于报名核验", "I agree to share my name and phone number with the host for sign-up verification"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                HStack {
                    VStack(alignment: .leading) {
                        L17Text(L17Copy("¥\(total)", "¥\(total)"), style: .title2, weight: .bold)
                        L17Text(L17Copy("1 人", "1 person"), style: .caption, color: CheinColor.textTertiary)
                    }
                    Spacer()
                    L17Commit(title: L17Copy("去支付", "Pay"), isComplete: missing == nil, missing: missing ?? L17Copy("请补全订单", "Finish the order"), action: pay)
                        .frame(maxWidth: L17Metric.poster)
                }
                CheinButton(L17Copy("在完整结算页打开", "Open on the full settlement page").text(lang), kind: .secondary) { session.go("checkout"); session.presented = nil }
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
        if promoOK { promoOK = false; promo = ""; return }
        let code = promo.trimmingCharacters(in: .whitespaces)
        if code.isEmpty {
            session.report(L17Copy("请输入优惠码", "Enter a promo code"))
        } else if code.uppercased().hasPrefix("CHENGYIN") {
            promoOK = true
            session.report(L17Copy("已减免 ¥10", "¥10 off"))
        } else {
            session.report(L17Copy("优惠码无效或已使用（试试 CHENGYIN10）", "That code is invalid or already used (try CHENGYIN10)"))
        }
    }

    private func pay() {
        if let missing {
            session.report(missing)
            return
        }
        session.presented = nil
        session.go("checkout-success")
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
        return L17Copy("请输入您的评价内容", "Write your review")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("评价路线", "Rate this route"), isComplete: ready, missing: missing, onConfirm: submit) { session.presented = nil }
            HStack {
                ForEach(0..<5, id: \.self) { index in
                    Button(action: { stars = index }) {
                        L17Icon(name: index <= stars ? "star.fill" : "star", style: .title2, color: index <= stars ? CheinColor.warning : CheinColor.textTertiary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(L17Copy("评 \(index + 1) 星", "Rate \(index + 1) stars").text(lang)))
                }
            }
            CheinField(L17Copy("请输入您的评价内容", "Write your review").text(lang), text: $text)
            HStack {
                ForEach(0..<photos, id: \.self) { index in
                    ZStack(alignment: .topTrailing) {
                        L17Mark(symbol: "photo").frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        Button(action: { photos = max(0, photos - 1) }) {
                            L17Icon(name: "trash", style: .caption, color: CheinColor.destructive)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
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
                    .buttonStyle(.plain)
                }
            }
            L17Commit(title: L17Copy("发布评价", "Post review"), isComplete: ready, missing: missing, action: submit)
        }
        .padding(L17Metric.inset)
    }

    private func submit() {
        guard ready else { session.report(missing); return }
        session.presented = nil
        session.report(L17Copy("评价成功", "Review posted"))
    }
}

struct L17PrepSheet: View {
    @Binding var session: L17Session
    @State private var checks = [false, false, false]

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
            L17SheetHeader(title: L17Copy("开局前准备", "Pre-round prep"), isComplete: ready, missing: missing, onConfirm: start) { session.presented = nil }
            HStack {
                L17Text(L17Copy("可玩时段", "Hours you can play"), style: .body)
                Spacer()
                L17Text(L17Copy("白天 06:00–20:00", "Daytime 06:00–20:00"), style: .footnote, color: CheinColor.textSecondary)
            }
            ForEach(items.indices, id: \.self) { index in
                Button(action: { checks[index].toggle() }) {
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        Image(systemName: checks[index] ? "checkmark.circle.fill" : "circle")
                            .font(.chein(.title3))
                            .foregroundStyle(checks[index] ? CheinColor.success : CheinColor.textTertiary)
                        L17Text(items[index], style: .body)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
            L17Commit(title: L17Copy("开始游玩", "Start playing"), isComplete: ready, missing: missing, action: start)
        }
        .padding(L17Metric.inset)
    }

    private func start() {
        guard ready else { session.report(missing); return }
        session.presented = nil
        session.go("play-session")
    }
}

struct L17PhotoSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("评价图片", "Review photo"), onClose: { session.presented = nil })
            L17Mark(symbol: "photo").frame(height: L17Metric.poster).frame(maxWidth: .infinity)
            CheinButton(L17Copy("关闭", "Close").text(lang), kind: .secondary) { session.presented = nil }
        }
        .padding(L17Metric.inset)
    }
}

struct L17LoginHintSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("登录后解锁", "Log in to unlock"), onClose: { session.presented = nil })
            L17Text(L17Copy("登录城瘾，购买后即可查看全部章节", "Log in to Chein. After you buy, every chapter opens"), style: .body, color: CheinColor.textSecondary, alignment: .center)
            CheinButton(L17Copy("登录", "Log in").text(lang)) { session.go("login"); session.presented = nil }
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
                L17IconButton(name: "magnifyingglass", label: L17Copy("搜索", "Search")) { session.go("topic-list") }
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
                L17EmptyState(symbol: "ticket", title: L17Copy("这座城市还没有主题", "This city has no themes yet"), actionTitle: L17Copy("换个城市", "Change city"), primary: false) { session.go("city-picker") }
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
            .buttonStyle(.plain)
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
                    Button(action: { session.go("topic-detail") }) {
                        L17Text(L17Copy("选择", "Select"), style: .body, weight: .semibold, color: CheinColor.primaryText)
                            .padding(.horizontal, L17Metric.block)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(L17Copy("选择 \(topic.title.zh)", "Select \(topic.title.en)").text(lang)))
                }
            }
        }
        .padding(L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .animation(CheinMotion.sheet, value: expanded)
    }

    private func metric(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: L17Metric.tight) {
            L17Text(L17Copy(value, value), style: .body, weight: .bold, alignment: .center)
            L17Text(label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
        }
        .frame(maxWidth: .infinity)
    }
}
