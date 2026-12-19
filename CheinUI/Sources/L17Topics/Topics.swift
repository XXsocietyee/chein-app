import SwiftUI
import CheinDesign
import CheinRoute

struct L17Cart: Equatable {
    var topicID: String?
    var topic: L17Topic { L17Data.topic(topicID) }
    var option = 0
    var qty = 1

    static let options: [(name: CheinCopy, short: CheinCopy, price: Int, symbol: String)] = [
        (L17Copy("标准单人票", "Standard solo ticket"), L17Copy("单人", "Solo"), 39, "person"),
        (L17Copy("双人同玩票", "Pair ticket"), L17Copy("双人", "Pair"), 69, "person.2"),
        (L17Copy("三人小队票", "Squad ticket"), L17Copy("小队", "Squad"), 99, "person.3")
    ]

    var name: CheinCopy { Self.options[option].name }
    var short: CheinCopy { Self.options[option].short }
    func price(for index: Int) -> Int {
        let base = topic.price
        let solo = Self.options[0].price
        return Int((Double(base == 0 ? solo : base) * Double(Self.options[index].price) / Double(solo)).rounded())
    }
    var unit: Int { price(for: option) }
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
    // v4 (owner review 12-19): the 开局前准备 row / sheet states (TopicsV4Team.swift).
    @Published var phase: L17PrepPhase = .ready
    @Published var items: [CheinCopy] = L17PrepV4.sampleItems
    @Published var windowText: CheinCopy? = L17PrepV4.day
    @Published var closed = false
    @Published var refused = false
    @Published var starting = false
    /// Sample `prep-refused`: the safety pre-check refuses at 开始游玩.
    var refuseOnStart = false
    var seeded: String?
    /// Live topic whose /api/play/setup is shown; nil for samples.
    var liveTopicID: Int?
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


fileprivate struct L17TdReview: Identifiable {
    let id: String
    let who: CheinCopy
    let when: CheinCopy
    let rating: Int
    let verified: Bool
    let dims: [CheinCopy]
    let tags: [CheinCopy]
    let text: CheinCopy
    var spoiler = false
    var photos: [String] = []
}

fileprivate enum L17TdReviews {
    static let first: [L17TdReview] = [
        L17TdReview(id: "r1", who: L17Copy("阿柚", "Ayou"), when: L17Copy("12月7日", "Dec 7"), rating: 5, verified: true, dims: [L17Copy("路线 5", "Route 5"), L17Copy("谜题 5", "Puzzles 5"), L17Copy("商家 4", "Shops 4")], tags: [L17Copy("适合拍照", "Good for photos"), L17Copy("节奏刚好", "The pace is right")], text: L17Copy("第一次知道门牌上能读出这么多故事，走到外滩那一章真的有点感动。", "I had no idea a doorplate could hold this much story. The Bund chapter actually moved me."), photos: [L17Pic.cover("topic-old-movie"), L17Pic.cover("topic-shanghai-slice")]),
        L17TdReview(id: "r2", who: L17Copy("城市漫步者", "City walker"), when: L17Copy("12月3日", "Dec 3"), rating: 5, verified: true, dims: [L17Copy("路线 4", "Route 4"), L17Copy("谜题 5", "Puzzles 5")], tags: [L17Copy("含剧透", "Contains spoilers")], text: L17Copy("最后的答案是把六个年份加起来，钟楼停摆那年就是密码……", "The last answer adds the six years. The year the bell stopped is the code…"), spoiler: true),
        L17TdReview(id: "r3", who: L17Copy("小林", "Xiao Lin"), when: L17Copy("11月29日", "Nov 29"), rating: 4, verified: false, dims: [], tags: [L17Copy("亲子友好", "Good with kids")], text: L17Copy("带孩子走了一半，剩下的下周接着玩，暂停很方便。", "I walked half of it with my kid and saved the rest for next week. Pausing was easy."))
    ]
    static let more: [L17TdReview] = [
        L17TdReview(id: "r4", who: L17Copy("Momo", "Momo"), when: L17Copy("11月21日", "Nov 21"), rating: 5, verified: true, dims: [L17Copy("路线 5", "Route 5")], tags: [], text: L17Copy("思南书局送的书签很好看，店员也知道这条线。", "The bookmark from Sinan Books is lovely, and the staff know the route.")),
        L17TdReview(id: "r5", who: L17Copy("周末出逃", "Weekend escape"), when: L17Copy("11月18日", "Nov 18"), rating: 4, verified: true, dims: [], tags: [L17Copy("走得有点多", "A lot of walking")], text: L17Copy("3 公里多，穿运动鞋。线索设计很用心。", "A bit over 3 km, so wear trainers. The clues are carefully made.")),
        L17TdReview(id: "r6", who: L17Copy("Echo", "Echo"), when: L17Copy("11月10日", "Nov 10"), rating: 5, verified: false, dims: [], tags: [], text: L17Copy("和朋友两个人买的双人票，很划算。", "Two of us bought the pair ticket. It was a good deal."))
    ]
    static var total: Int { first.count + more.count + 17 }
}

fileprivate struct L17TdMerchant: Identifiable {
    let id: String
    let name: CheinCopy
    let perk: CheinCopy
    let desc: CheinCopy
    let place: CheinCopy
    let gift: CheinCopy?
    let symbol: String
}

fileprivate enum L17TdDetailData {
    static let merchants: [L17TdMerchant] = [
        L17TdMerchant(id: "m1", name: L17Copy("思南书局", "Sinan Books"), perk: L17Copy("到店送一张年份书签", "A year bookmark in the shop"), desc: L17Copy("老洋房里的书店，第一章的线索藏在二楼", "A bookshop in an old house. Chapter one hides upstairs"), place: L17Copy("思南公馆", "Sinan Mansions"), gift: L17Copy("书签", "Bookmark"), symbol: "book.closed"),
        L17TdMerchant(id: "m2", name: L17Copy("老码头咖啡", "Old Dock Coffee"), perk: L17Copy("出示通行证拿铁减 8 元", "Show the pass, ¥8 off a latte"), desc: L17Copy("外滩边上的烘焙工坊", "A bakery by the Bund"), place: L17Copy("外滩信号塔", "Bund Signal Tower"), gift: L17Copy("咖啡券", "Coffee voucher"), symbol: "cup.and.saucer"),
        L17TdMerchant(id: "m3", name: L17Copy("大世界茶室", "Great World teahouse"), perk: L17Copy("免费续一壶茶", "A free refill of tea"), desc: L17Copy("钟声曾经传到的地方", "Where the bell once reached"), place: L17Copy("大世界", "The Great World"), gift: nil, symbol: "cup.and.heat.waves")
    ]
    static func departNotes(for topic: L17Topic) -> [CheinCopy] {
        let cart = L17Cart(topicID: topic.id)
        let prices = topic.price == 0 ? [L17Copy("请在场次页查看票种", "See session options for tickets")] : [
            L17Copy("标准单人票 ¥\(cart.unit)", "Standard solo ticket ¥\(cart.unit)"),
            L17Copy("双人同玩票 ¥\(cart.price(for: 1)) · 2 人同玩一张票", "Pair ticket ¥\(cart.price(for: 1)) · two people, one ticket")
        ]
        return prices + [
            L17Copy("含 线索卡、到店礼、通关勋章", "Includes clue cards, shop gifts, and a finish badge"),
            L17Copy("中途可暂停，下次接着玩", "You can pause and pick up next time"),
            L17Copy("通关得勋章「\(topic.title.zh) · 通关」", "Finish to earn the badge “\(topic.title.en) · clear”"),
            L17Copy("全程步行约 3.2 公里，请穿舒适的鞋", "About 3.2 km on foot. Wear comfortable shoes")
        ]
    }
    static let gallery: [String] = L17Pic.gallery
    static let walks: [String: CheinCopy] = [
        "n2": L17Copy("直线约 450 米", "About 450 m in a straight line"),
        "n4": L17Copy("直线约 1.1 公里", "About 1.1 km in a straight line"),
        "n6": L17Copy("直线约 600 米", "About 600 m in a straight line")
    ]
    static let gifts: [String: CheinCopy] = [
        "n1": L17Copy("年份书签", "Year bookmark"),
        "n5": L17Copy("拿铁减 8 元", "¥8 off a latte")
    ]
}

struct L17TopicDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var welcomeSize: CGFloat = 40
    @ObservedObject private var reading = L17Reading.shared
    @ObservedObject private var prep = L17PrepStore.shared
    @State private var tab = 0
    @State private var openChapters: Set<String> = []
    @State private var revealed: Set<String> = []
    @State private var reviewPhase = 0
    @State private var deck = 0
    @State private var galleryPage: Int?
    @State private var fan = 0
    @State private var character: L17Character?
    @State private var flip: L17TdFlipRequest?
    @State private var frameBox = L17TdFrameBox()
    @State private var solidNav = false
    /// Content has scrolled under the bar: its material shows, the inline title still waits for `solidNav`.
    @State private var navEdge = false
    @State private var showsPoster = false
    @State private var favTaps = 0
    @State private var didJump = false
    @State private var pulse = false
    @State private var railIn = false

    @State private var topicID: String

    init(session: Binding<L17Session>) {
        _session = session
        _tab = State(initialValue: session.wrappedValue.pageState == "route" ? 2 : 0)
        let handed = L17Handoff.topicID
        L17Handoff.topicID = nil
        let raw = session.wrappedValue.params["id"] ?? session.wrappedValue.params["topic"] ?? handed ?? "t1"
        // A server id (`12`, from the home feed or my-projects) is the live topic `live-12`.
        _topicID = State(initialValue: Int(raw) != nil ? "live-\(raw)" : raw)
    }

    /// Live read (`L17TopicsData.l17Topic`, `api/topic/info-to-user` like the old topic screen): loading / normal / error.
    @State private var livePhase = "loading"

    /// True for a server topic while a provider is registered (prototype preview states keep the samples).
    private var liveMode: Bool {
        L17Live.isLive && L17Live.serverID(topicID) != nil && ["normal", "route"].contains(session.pageState)
    }

    /// topic.js `topicOf(params)`: the tapped topic, else t1.
    private var topic: L17Topic { L17Data.topic(topicID) }
    /// v4: prep-* review states are the bought (`applied`) page with the 开局前准备 row in that state.
    private var state: String {
        let raw = rawState
        return CheinFeature.v4Review1219 && raw.hasPrefix("prep-") ? "applied" : raw
    }
    private var rawState: String {
        if liveMode {
            guard livePhase == "normal" else { return livePhase }
            return L17LiveCache.topicStates[topicID] ?? session.pageState
        }
        // With a live provider, a sample id (or the t1 fallback) must not render the sample topic as real content.
        if L17Live.isLive && ["normal", "route"].contains(session.pageState) { return "missing-param" }
        return topic.id == topicID ? session.pageState : "missing-param"
    }

    /// v4 开局前准备: which prep source this page shows (sample state, or the live topic once bought).
    private var prepKey: String {
        guard CheinFeature.v4Review1219 else { return "" }
        if liveMode, applied, let id = L17Live.serverID(topicID) { return "live-\(id)" }
        return rawState
    }

    private func syncPrep() async {
        guard CheinFeature.v4Review1219 else { return }
        if liveMode {
            guard applied, let id = L17Live.serverID(topicID) else { return }
            guard let provider = L17PrepV4.provider else { prep.phase = .hidden; return }
            await L17PrepV4.load(prep, topicID: id, provider: provider)
        } else {
            L17PrepV4.seed(prep, state: rawState)
        }
    }

    private func retryPrep() {
        if let id = prep.liveTopicID, let provider = L17PrepV4.provider {
            Task { @MainActor in await L17PrepV4.load(prep, topicID: id, provider: provider) }
            return
        }
        // Sample prep-error: retry lands on the bought page with its prep row.
        prep.phase = .loading
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            prep.seeded = nil
            L17PrepV4.seed(prep, state: "applied")
            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "applied" }
        }
    }

    private func loadLive() async {
        guard liveMode, let id = L17Live.serverID(topicID), let provider = L17Live.provider else { return }
        if L17LiveCache.topics[topicID] == nil || L17LiveCache.chapters[topicID] == nil { livePhase = "loading" }
        switch await provider.l17Topic(id: id) {
        case .loaded(let value):
            L17Live.remember(value)
            L17LiveCache.chaptersKey = topicID
            livePhase = "normal"
        case .empty:
            livePhase = "missing-param"
        case .failed:
            livePhase = L17LiveCache.topics[topicID] == nil ? "error" : "normal"
        case .loading:
            break
        }
    }
    private var blocked: Bool { state == "sold-out" || state == "ended" }
    private var applied: Bool { state == "applied" }
    /// A live topic read while the provider reports no account: topic.js `signed-out` (login banner, buy / save /
    /// vote ask to log in, no journey strip) on top of the live state, so `route` keeps its tab jump.
    private var liveSignedOut: Bool {
        guard liveMode, livePhase == "normal", let provider = L17Live.provider else { return false }
        return !provider.l17SignedIn && state != "applied"
    }
    private var signedOut: Bool { state == "signed-out" || liveSignedOut }
    private var showsJourney: Bool { !liveSignedOut && ["normal", "route", "applied"].contains(state) }
    private var saved: Bool { session.favorited.contains(topic.id) }

    var body: some View {
        Group {
            switch state {
            case "loading":
                loadingView
            case "error":
                VStack(spacing: 0) {
                    nav(solid: false, menu: false)
                    Spacer(minLength: 0)
                    L17ErrorState(title: L17Copy("主题详情加载失败", "Theme details failed to load"), detail: L17Copy("主题详情暂时无法加载，请稍后重试。", "Theme details are unavailable right now. Try again in a moment."), retry: L17Copy("重新加载", "Try again")) {
                        if liveMode { Task { await loadLive() } }
                        else { withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "normal" } }
                    }
                    Spacer(minLength: 0)
                }
            case "missing-param":
                VStack(spacing: 0) {
                    nav(solid: false, menu: false)
                    Spacer(minLength: 0)
                    missingView
                    Spacer(minLength: 0)
                }
            default:
                content
            }
        }
        .onAppear {
            session.cart.topicID = topicID
            // Chapters shown are this topic's live chapters (or the samples).
            L17LiveCache.chaptersKey = liveMode ? topicID : nil
        }
        .task { await loadLive() }
        .task(id: prepKey) { await syncPrep() }
        .onChange(of: session.menuTick) { _, _ in handleMenu(session.menuPick) }
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, max(typeSize, reading.size))
    }

    // MARK: states

    private var loadingView: some View {
        VStack(alignment: .leading, spacing: 0) {
            nav(solid: false, menu: false)
            CheinColor.secondaryFill
                .frame(height: CheinSpace.rowHeight * 4 + CheinRadius.s)
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                CheinColor.secondaryFill
                    .frame(height: CheinRadius.l)
                    .containerRelativeFrame(.horizontal, alignment: .leading) { length, _ in length * 0.7 }
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                CheinColor.secondaryFill
                    .frame(height: CheinSpace.side)
                    .containerRelativeFrame(.horizontal, alignment: .leading) { length, _ in length * 0.5 }
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                CheinColor.secondaryFill
                    .frame(height: CheinSpace.rowHeight * 2 - 4)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                CheinColor.secondaryFill
                    .frame(height: CheinSpace.rowHeight * 2 - 4)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
            }
            .padding(L17Metric.inset)
            .padding(.top, CheinSpace.side)
            Spacer(minLength: 0)
        }
        .opacity(pulse ? 0.55 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(CheinMotion.push.speed(0.4).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
    }

    private var missingView: some View {
        VStack(spacing: CheinSpace.side) {
            L17Icon(name: "info.circle", style: .title1, color: CheinColor.textSecondary)
            L17Text(L17Copy("链接已失效", "Link has expired"), style: .body, weight: .semibold, alignment: .center)
            Button(action: { session.back() }) {
                L17Text(L17Copy("返回", "Back"), style: .subhead, weight: .semibold, color: CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.titleToContent - 2)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L17PressStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(L17Metric.section)
    }

    // MARK: nav

    private func nav(solid: Bool, edge: Bool = false, menu: Bool) -> some View {
        let titled = state == "route" || solid
        return HStack(spacing: 0) {
            L17BackButton()
                .background(.ultraThinMaterial, in: Circle())
            Spacer(minLength: L17Metric.tight)
            if menu {
                L17IconButton(name: "ellipsis", label: L17Copy("更多", "More"), action: openMore)
                    .background(.ultraThinMaterial, in: Circle())
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .overlay {
            if titled && menu {
                Text(topic.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, CheinHit.minimum + L17Metric.tight)
                    .transition(.opacity)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .padding(.horizontal, L17Metric.tight)
        .frame(minHeight: CheinHit.minimum)
        .background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(CheinColor.ground.opacity(0.45))
                .opacity(solid || edge ? 1 : 0)
                .ignoresSafeArea(edges: .top)
        }
        .animation(reduceMotion ? nil : CheinMotion.glass, value: titled)
        .animation(reduceMotion ? nil : CheinMotion.glass, value: solid || edge)
    }

    private func openMore() {
        var items = [
            L17MenuItem(id: "tdt-share", title: L17Copy("分享", "Share")),
            L17MenuItem(id: "tdt-poster", title: L17Copy("生成海报", "Make a poster"))
        ]
        // Run history is sample-only; the live contract carries no runs.
        if !liveMode { items.append(L17MenuItem(id: "tdt-history", title: L17Copy("游玩记录", "Run history"))) }
        items += [
            L17MenuItem(id: "tdt-text", title: L17Copy("文字大小", "Text size")),
            L17MenuItem(id: "tdt-map", title: L17Copy("查看路线地图", "View the route map")),
            L17MenuItem(id: "tdt-report", title: L17Copy("举报", "Report"), destructive: true)
        ]
        session.present(.menu(L17Menu(id: "tdt-more", title: nil, items: items)))
    }

    private func handleMenu(_ pick: String?) {
        switch pick {
        case "tdt-share": session.present(.share(shareText))
        case "tdt-poster": openPoster()
        case "tdt-history": if !L17Live.isLive { session.presentFace(.history) }
        case "tdt-text": session.presentFace(.textSize)
        case "tdt-map": session.go(CheinLink.to("roam-map"))
        case "tdt-report": session.present(.menu(reportMenu(page: false)))
        case "tdt-report-false", "tdt-report-illegal", "tdt-report-rights":
            if liveMode { return reportTopic(Self.reportReasons[pick ?? ""] ?? "其他") }
            session.report(L17Copy("举报已提交，我们会尽快处理", "Report submitted. We'll handle it soon"))
        case "tdt-review-spam", "tdt-review-false", "tdt-review-abuse", "tdt-review-other":
            // Reviews on a live topic are still the sample list, so there is nothing real to report.
            if liveMode { return session.report(L17Copy("这里暂时还不能举报", "Reporting isn't available here yet")) }
            if pick == "tdt-review-other" { return session.go(CheinLink.to("report")) }
            session.report(L17Copy("已提交举报", "Report submitted"))
        case "tdt-report-other":
            if liveMode { return reportTopic("其他") }
            session.go(CheinLink.to("report"))
        default: break
        }
    }

    private static let reportReasons: [String: String] = [
        "tdt-report-false": "内容不实或夸大",
        "tdt-report-illegal": "涉及违法违规",
        "tdt-report-rights": "侵犯他人权益"
    ]

    /// `api/topic/report` with the picked reason; the server answers "already reported" itself.
    private func reportTopic(_ reason: String) {
        guard let id = L17Live.serverID(topicID), let safety = CheinSafety.data else {
            return session.report(L17Copy("这里暂时还不能举报", "Reporting isn't available here yet"))
        }
        Task { @MainActor in
            let result = await safety.report(.topic(id: id), reason: reason, note: "")
            if result == .done {
                session.report(L17Copy("举报已提交，我们会尽快处理", "Report submitted. We'll handle it soon"))
            } else {
                let text = CheinSafety.failureText(result)
                session.report(L17Copy(text.zh, text.en))
            }
        }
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
        return "\(brand) · \(topic.title.text(lang))\n\(posterLine.text(lang))"
    }

    private var posterLine: CheinCopy {
        guard liveMode else { return L17Copy("上海 · 城市定向 · 3 章", "Shanghai · City orienteering · 3 chapters") }
        return topicLine
    }

    /// 「城市 · 类型 · N 章」; a topic without chapters leaves the count out.
    private var topicLine: CheinCopy {
        let count = L17Data.chapters.count
        guard count > 0 else { return L17Copy("\(topic.city.zh) · \(topic.type.zh)", "\(topic.city.en) · \(topic.type.en)") }
        return L17Copy("\(topic.city.zh) · \(topic.type.zh) · \(count) 章", "\(topic.city.en) · \(topic.type.en) · \(count) chapters")
    }

    /// A live topic whose route has no chapters yet.
    @ViewBuilder private var noChapters: some View {
        if L17Data.chapters.isEmpty {
            L17Text(L17Copy("路线还在准备中，开放后会在这里出现", "The route is still being prepared. It will appear here once it opens"), style: .footnote, color: CheinColor.textSecondary)
                .padding(.vertical, CheinRadius.s)
        }
    }

    private var posterCode: String { "CY-\(topic.title.zh.count * 7919 % 100_000)" }

    private func openPoster() {
        showsPoster = true
    }

    // MARK: content

    private var content: some View {
        GeometryReader { outer in
            let inset = outer.safeAreaInsets.top
            let viewport = max(outer.size.height + inset + outer.safeAreaInsets.bottom, CheinSpace.rowHeight * 8)
            // topic.js places the tabs 300 pt from the screen top, including the navigation bar.
            let lead = max(0, min(viewport / 2, CheinTopic.routeTop - inset - CheinHit.minimum))
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        cover(viewport: viewport, inset: inset, proxy: proxy)
                            .id("s1")
                        gallery
                            .id("s2")
                        banner
                        stats
                        ZStack(alignment: .bottom) {
                            if showsJourney { journey }
                            if state == "route" {
                                Color.clear
                                    .frame(height: lead)
                                    .id("route-start")
                                    .allowsHitTesting(false)
                            }
                        }
                        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                            Section {
                                pane
                                    .id(tab)
                                    .transition(.opacity)
                                    .padding(.horizontal, L17Metric.inset)
                                    .padding(.bottom, CheinSpace.rowHeight)
                            } header: {
                                L17Tabs(titles: [L17Copy("详情", "Details"), L17Copy("剧情", "Story"), L17Copy("路线", "Route")], selection: tabBinding)
                                    .padding(.horizontal, L17Metric.inset)
                                    .padding(.top, 4)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(CheinColor.ground)
                            }
                        }
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                        guard state == "route", !didJump, height > 0 else { return }
                        didJump = true
                        proxy.scrollTo("route-start", anchor: .top)
                    }
                    .background(alignment: .top) {
                        GeometryReader { geo in
                            Color.clear.preference(key: L17TdScrollKey.self, value: geo.frame(in: .named(L17TdSpace.scroll)).minY)
                        }
                    }
                }
                .coordinateSpace(.named(L17TdSpace.scroll))
                .onPreferenceChange(L17TdScrollKey.self) { y in
                    let next = -y > viewport - CheinHit.minimum + CheinSpace.rowHeight * 5
                    if next != solidNav { solidNav = next }
                    let edge = -y > CheinSpace.rowHeight
                    if edge != navEdge { navEdge = edge }
                }
                .onPreferenceChange(L17TdFrameKey.self) { frameBox.frames = $0 }
                .safeAreaInset(edge: .top, spacing: 0) {
                    nav(solid: solidNav, edge: navEdge, menu: true)
                        .padding(.top, inset)
                }
            }
            .ignoresSafeArea(.container, edges: .vertical)
        }
        .coordinateSpace(.named(L17TdSpace.name))
        .overlay { overlays }
    }

    private var tabBinding: Binding<Int> {
        Binding(
            get: { tab },
            set: { next in withAnimation(reduceMotion ? nil : CheinMotion.push) { tab = next } }
        )
    }

    @ViewBuilder
    private var pane: some View {
        switch tab {
        case 1: story
        case 2: route
        default: detail
        }
    }

    private var overlays: some View {
        ZStack {
            if let flip {
                L17TdChapterFlip(index: flip.index, source: flip.rect, onClose: { self.flip = nil }) {
                    session.go(CheinLink.to("play-session"))
                }
                .id(flip.id)
            }
            if let character {
                L17CharacterCard(character: character, onClose: { self.character = nil }, onRoute: {
                    self.character = nil
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 200_000_000)
                        withAnimation(reduceMotion ? nil : CheinMotion.push) { tab = 2 }
                    }
                })
            }
            if showsPoster {
                L17TdPoster(
                    title: topic.title,
                    sub: posterLine,
                    symbol: topic.symbol,
                    picture: topic.cover,
                    code: posterCode,
                    live: liveMode,
                    onClose: { showsPoster = false },
                    onShareTo: { session.present(.share(shareText)) },
                    onPost: { session.go(CheinLink.to("post-compose")) },
                    onSaved: { saved in session.report(saved ? CheinPhotoSave.saved : CheinPhotoSave.denied) }
                )
            }
        }
    }

    // MARK: cover (welcome)

    private func cover(viewport: CGFloat, inset: CGFloat, proxy: ScrollViewProxy) -> some View {
        let chapterless = L17Data.liveChapterless
        let chapter: L17Chapter? = chapterless ? nil : L17Data.chapters[min(deck, L17Data.chapters.count - 1)]
        let key = chapter.map { L17TdSplit.title($0.title).0 } ?? topic.title
        return ZStack(alignment: .bottomLeading) {
            L17TdArt(symbol: chapter?.nodes.first?.symbol ?? topic.symbol, picture: chapter?.cover ?? topic.cover)
                .modifier(L17KenBurns())
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.35), location: 0),
                    .init(color: CheinColor.ground.opacity(0.05), location: 0.22),
                    .init(color: CheinColor.ground.opacity(0), location: 0.45),
                    .init(color: CheinColor.ground.opacity(0.55), location: 0.68),
                    .init(color: CheinColor.ground.opacity(0.92), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
            VStack(spacing: 0) {
                if state == "offline" {
                    HStack(spacing: L17Metric.tight) {
                        L17Icon(name: "wifi.slash", style: .footnote, color: CheinColor.destructive)
                        L17Text(L17Copy("网络未连接，显示的是上次缓存的内容", "No connection; showing content cached last time"), style: .footnote)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, L17Metric.stack)
                    .padding(.vertical, L17Metric.tight)
                    .background(CheinColor.ground.opacity(0.72), in: CheinRadius.continuous(CheinRadius.s))
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, inset + CheinHit.minimum + 4)
                }
                VStack(spacing: 4) {
                    Text(topicLine.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .tracking(1.5)
                        .foregroundStyle(CheinColor.textSecondary)
                    Text(key.text(lang))
                        .font(.chein(.title3, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .contentTransition(.opacity)
                        .animation(reduceMotion ? nil : CheinMotion.glass, value: deck)
                }
                .multilineTextAlignment(.center)
                .padding(.top, state == "offline" ? L17Metric.stack : max(CheinTopic.welcomeTop, inset + CheinHit.minimum))
                if !chapterless {
                    L17TdWelcomeDeck(chapters: L17Data.chapters, index: $deck)
                        .padding(.top, state == "offline" ? L17Metric.tight : CheinSpace.sectionTop * 2)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                Text(topic.type.text(lang))
                    .font(.chein(.caption))
                    .tracking(2)
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, L17Metric.stack)
                    .frame(minHeight: CheinSpace.titleToContent)
                    .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                    .overlay(Capsule().stroke(CheinColor.textPrimary.opacity(0.35), lineWidth: 1))
                Text(topic.title.text(lang))
                    .font(.system(size: welcomeSize, weight: .bold))
                    .tracking(-1)
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                L17Text(topic.subtitle, style: .subhead, color: CheinColor.textPrimary.opacity(0.78))
                Button(action: {
                    withAnimation(reduceMotion ? nil : CheinMotion.push) { proxy.scrollTo("s2", anchor: .top) }
                }) {
                    HStack(spacing: L17Metric.tight) {
                        L17Text(L17Copy("查看详情与报名", "View details and sign up"), style: .subhead, weight: .semibold, color: CheinColor.primaryText)
                        L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.primaryText)
                    }
                    .padding(.horizontal, CheinSpace.titleToContent + 2)
                    .frame(minHeight: CheinSpace.cta - 2)
                    .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L17PressStyle())
                .padding(.top, L17Metric.stack)
                .accessibilityLabel(Text(L17Copy("查看详情与报名", "View details and sign up").text(lang)))
            }
            .padding(.horizontal, CheinSpace.titleToContent)
            .padding(.bottom, CheinSpace.rowHeight + CheinSpace.sectionTop + 4)
        }
        .frame(height: viewport)
        .clipped()
        .padding(.top, -CheinHit.minimum - inset)
    }

    // MARK: gallery hero

    private var gallery: some View {
        // The sample gallery shows other themes' photos; a live topic shows only its own cover.
        let symbols: [String?] = liveMode ? [topic.cover] : L17TdDetailData.gallery.map { Optional($0) }
        let page = galleryPage ?? 0
        return ZStack(alignment: .bottomLeading) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(symbols.indices, id: \.self) { index in
                        L17TdArt(symbol: "photo", picture: symbols[index])
                            .containerRelativeFrame(.horizontal)
                            .id(index)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $galleryPage)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L17Copy("主题图片 \(page + 1)/\(symbols.count)", "Theme photo \(page + 1) of \(symbols.count)").text(lang)))
            .accessibilityAdjustableAction { direction in
                let next = direction == .increment ? min(page + 1, symbols.count - 1) : max(page - 1, 0)
                withAnimation(CheinMotion.push) { galleryPage = next }
            }
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0), location: 0.3),
                    .init(color: CheinColor.ground.opacity(0.65), location: 0.62),
                    .init(color: CheinColor.ground, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
            VStack {
                HStack(spacing: 5) {
                    ForEach(symbols.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == page ? CheinColor.textPrimary : CheinColor.textPrimary.opacity(0.35))
                            .frame(width: index == page ? 16 : 6, height: 6)
                    }
                }
                .padding(.top, CheinHit.minimum + CheinSpace.titleToContent)
                .animation(reduceMotion ? nil : CheinMotion.pop, value: page)
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            heroInfo
        }
        .frame(height: L17Metric.poster)
    }

    private var heroInfo: some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            Button(action: { session.go(CheinLink.to("friend-profile"), params: ["name": liveMode ? topic.author.zh : "城瘾官方"]) }) {
                HStack(spacing: 6) {
                    L17Mark(symbol: "person.fill", picture: L17Pic.avatar)
                        .frame(width: CheinSpace.titleToContent - 2, height: CheinSpace.titleToContent - 2)
                        .clipShape(Circle())
                    if lang == .en {
                        L17Text(L17Copy("Published by", "Published by"), style: .footnote, color: CheinColor.textSecondary)
                        L17Text(topic.author, style: .footnote, weight: .semibold)
                    } else {
                        L17Text(topic.author, style: .footnote, weight: .semibold)
                        L17Text(L17Copy("发布", "Published"), style: .footnote, color: CheinColor.textSecondary)
                    }
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("发布者 \(topic.author.zh)", "Published by \(topic.author.en)").text(lang)))
            Text(L17Copy("\(topic.city.zh) · \(topic.type.zh)", "\(topic.city.en) · \(topic.type.en)").text(lang))
                .font(.chein(.caption))
                .tracking(lang == .en ? 0.3 : 2)
                .foregroundStyle(CheinColor.textTertiary)
            L17Text(topic.title, style: .largeTitle, weight: .semibold)
            if !liveMode {
                L17Text(L17Copy("沿着城市年轮，找到建筑细节与街区故事。六座老建筑、三章线索，一个下午走完一段上海。", "Follow the city's rings to building details and block stories. Six old buildings, three chapters of clues, one afternoon of Shanghai."), style: .footnote, color: CheinColor.textSecondary)
            } else if !topic.subtitle.zh.isEmpty {
                L17Text(topic.subtitle, style: .footnote, color: CheinColor.textSecondary)
            }
            HStack(spacing: L17Metric.stack - 2) {
                Button(action: ctaAction) {
                    L17Text(ctaTitle, style: .subhead, weight: .semibold, color: ctaOff ? CheinColor.textSecondary : CheinColor.primaryText, alignment: .center)
                        .padding(.horizontal, CheinSpace.titleToContent + 3)
                        .frame(minWidth: L17Metric.hero * 0.62, minHeight: CheinSpace.cta)
                        .background(ctaOff ? CheinColor.textPrimary.opacity(0.2) : CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L17PressStyle())
                .disabled(ctaOff)
                Button(action: toggleFav) {
                    L17Icon(name: saved ? "bookmark.fill" : "bookmark", style: .title3)
                        .symbolEffect(.bounce, value: favTaps)
                        .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
                        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.3), lineWidth: 0.5))
                }
                .buttonStyle(L17PressStyle())
                .cheinHaptic(.light, trigger: favTaps)
                .accessibilityLabel(Text(L17Copy("收藏主题", "Save theme").text(lang)))
                .accessibilityAddTraits(saved ? .isSelected : [])
                Button(action: openPoster) {
                    L17Icon(name: "square.and.arrow.up", style: .title3)
                        .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
                        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.3), lineWidth: 0.5))
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("分享主题", "Share theme").text(lang)))
            }
            .padding(.top, 6)
            if let ctaReason {
                L17Text(ctaReason, style: .caption, color: CheinColor.textSecondary)
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.bottom, CheinSpace.side + 2)
    }

    private func toggleFav() {
        if signedOut {
            session.go(CheinLink.to("login"))
            return
        }
        favTaps += 1
        if saved {
            session.favorited.remove(topic.id)
            session.report(L17Copy("已取消收藏", "Removed from saved"))
        } else {
            session.favorited.insert(topic.id)
            session.report(L17Copy("已收藏", "Saved"))
        }
    }

    /// A live server topic is not for sale (v1 takes no payment). Previews keep the prototype price.
    private var sells: Bool { !liveMode || topic.price == 0 }

    private var ctaTitle: CheinCopy {
        switch state {
        case "applied": return L17Copy("去票夹", "Go to wallet")
        case "sold-out": return L17Copy("已售罄", "Sold out")
        case "ended": return L17Copy("已截止", "Closed")
        default:
            if topic.price == 0 { return L17Copy("立即报名", "Sign up now") }
            if liveMode { return L17Copy("查看场次", "See sessions") }
            return L17Copy("¥\(topic.price) 立即购买", "¥\(topic.price) Buy now")
        }
    }

    private var ctaOff: Bool { blocked || state == "offline" }

    private var ctaReason: CheinCopy? {
        switch state {
        case "sold-out": return L17Copy("本期已售罄，收藏后加场会通知你", "Sold out this period. Save it to get notified when sessions are added")
        case "offline": return L17Copy("网络未连接，请稍后再试", "No connection. Please try again later")
        case "ended": return L17Copy("主题已截止", "Theme closed")
        default: return nil
        }
    }

    private func ctaAction() {
        switch state {
        case "applied": session.go(CheinLink.to("ticket-wallet"))
        case "sold-out", "ended": break
        case "signed-out": session.go(CheinLink.to("login"))
        case "offline": session.report(L17Copy("网络未连接，请稍后再试", "No connection. Please try again later"))
        default:
            // Priced live topics only browse sessions. The session sheet does not check out while live.
            if sells { session.present(topic.price == 0 ? .sessionPick : .buy) }
            else { session.present(.sessionPick) }
        }
    }

    @ViewBuilder
    private var banner: some View {
        if ["signed-out", "sold-out", "ended", "applied"].contains(state) || liveSignedOut {
            bannerBody
                .padding(.horizontal, L17Metric.inset)
                .padding(.top, L17Metric.stack)
        }
    }

    /// A live signed-out read keeps its live state (normal / route); sold-out / ended still win.
    private var bannerState: String {
        if liveSignedOut && !blocked { return "signed-out" }
        return state
    }

    @ViewBuilder
    private var bannerBody: some View {
        switch bannerState {
        case "signed-out":
            L17Banner(symbol: "person", text: liveMode ? L17Copy("登录后可收藏和评价", "Log in to save and review") : L17Copy("登录后可购买、收藏和评价", "Log in to buy, save, and review"), tone: CheinColor.accent, actionTitle: L17Copy("登录", "Log in")) { session.go(CheinLink.to("login")) }
        case "sold-out":
            L17Banner(symbol: "ticket", text: L17Copy("本期票已售罄，收藏后加场会第一时间通知你", "Tickets sold out this period. Save it to be the first to know when sessions are added"))
        case "ended":
            L17Banner(symbol: "clock", text: L17Copy("主题已截止，不再开放购买", "Theme closed; no longer available to buy"), tone: CheinColor.destructive)
        default:
            L17Banner(symbol: "ticket", text: L17Copy("你已购买此主题，通行证在票夹里", "You've bought this theme; the pass is in your tickets wallet"), tone: CheinColor.accent, actionTitle: L17Copy("去票夹", "Go to wallet")) { session.go(CheinLink.to("ticket-wallet")) }
        }
    }

    // MARK: stats + journey

    private var stats: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                Button(action: { session.report(L17Copy("通关得勋章「\(topic.title.zh) · 通关」", "Finish to earn the badge “\(topic.title.en) · clear”")) }) {
                    VStack(spacing: 3) {
                        L17Text(L17Copy("主题徽章", "Theme badge"), style: .caption, color: CheinColor.textTertiary, alignment: .center)
                        L17PicIcon(symbol: "star.fill", picture: L17Pic.icon("3d/star"), style: .title2, color: CheinColor.warning)
                            .frame(width: CheinSpace.titleToContent + 10, height: CheinSpace.titleToContent + 10)
                        L17Text(L17Copy("通关可得", "Earn on finish"), style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    }
                    .frame(width: L17Metric.hero / 2)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("通关勋章", "Finish badge").text(lang)))
                stat(L17Copy("评价", "Rating"), String(format: "%.1f", topic.rating), stars: topic.rating)
                stat(L17Copy("预计游玩", "Time"), "\(topic.hours)+", sub: L17Copy("小时", "hr"))
                if !liveMode {
                    stat(L17Copy("总里程", "Distance"), "3.2", sub: L17Copy("公里", "km"))
                }
                stat(L17Copy("游玩关卡", "Stops"), "\(topic.nodes)", sub: L17Copy("站", "stops"))
                stat(L17Copy("已参加", "Joined"), "\(topic.sold)", sub: L17Copy("人", "people"))
            }
            .scrollTargetLayout()
            .padding(.horizontal, L17Metric.tight)
        }
        .scrollTargetBehavior(.viewAligned)
        .padding(.vertical, CheinRadius.s + 2)
        .mask(
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0), location: 0),
                    .init(color: CheinColor.ground, location: 0.04),
                    .init(color: CheinColor.ground, location: 0.92),
                    .init(color: CheinColor.ground.opacity(0), location: 1)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .overlay(alignment: .top) { hairline }
        .overlay(alignment: .bottom) { hairline }
        .padding(.top, L17Metric.stack)
    }

    private var hairline: some View {
        Rectangle().fill(CheinColor.textPrimary.opacity(0.1)).frame(height: 0.5)
    }

    private func stat(_ label: CheinCopy, _ value: String, sub: CheinCopy? = nil, stars: Double? = nil) -> some View {
        HStack(spacing: 0) {
            Rectangle().fill(CheinColor.textPrimary.opacity(0.1)).frame(width: 0.5, height: CheinSpace.titleToContent + CheinSpace.side)
            VStack(spacing: 3) {
                L17Text(label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                Text(value)
                    .font(.chein(.title3, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                if let stars {
                    L17Stars(rating: stars)
                } else if let sub {
                    L17Text(sub, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(width: L17Metric.hero / 2)
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }

    private var journey: some View {
        VStack(spacing: 0) {
            journeyRow(
                "ticket",
                CheinColor.warning,
                L17Copy("我的门票", "My ticket"),
                ticketDetail,
                ticketLabel
            ) { session.go(CheinLink.to(liveMode && applied ? "ticket-wallet" : "topic-tickets")) }
            hairline.padding(.leading, CheinSpace.rowHeight)
            // Run counts, dates and ranks are sample-only; the live contract carries no runs.
            if !L17Live.isLive {
                journeyRow(
                    "point.topleft.down.to.point.bottomright.curvepath",
                    CheinColor.accent,
                    L17Copy("游玩记录 · 2 次", "Run history · 2 runs"),
                    L17Copy("最近 12月6日 19:40 · 通关 · 第 12 名", "Latest Dec 6, 19:40 · cleared · 12th"),
                    L17Copy("游玩记录，2 次", "Run history, 2 runs")
                ) { session.presentFace(.history) }
                hairline.padding(.leading, CheinSpace.rowHeight)
            }
            journeyRow(
                "square.and.arrow.up",
                CheinColor.success,
                L17Copy("分享海报", "Share poster"),
                L17Copy("带路线缩略图和主题码，好友扫码直达", "Includes a route thumbnail and theme code. Friends scan to go straight in"),
                L17Copy("生成分享海报", "Make a share poster")
            ) { openPoster() }
        }
        .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.m))
        .overlay(CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, 6)
        .padding(.bottom, CheinSpace.side + 2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(L17Copy("我的旅程", "My journey").text(lang)))
    }

    /// A live signup carries no ticket count or validity window, so it only points at the wallet.
    private var ticketDetail: CheinCopy {
        if !applied { return L17Copy("还没有门票 · 看看票种和场次", "No ticket yet · see types and sessions") }
        if liveMode { return L17Copy("已报名 · 去票夹查看", "Signed up · see it in your wallet") }
        return L17Copy("1 张可用 · 90 天内有效", "1 ready · valid for 90 days")
    }

    private var ticketLabel: CheinCopy {
        if !applied { return L17Copy("我的门票，还没有门票", "My ticket, none yet") }
        if liveMode { return L17Copy("我的门票，已报名", "My ticket, signed up") }
        return L17Copy("我的门票，1 张可用", "My ticket, 1 ready")
    }

    private func journeyRow(_ symbol: String, _ tint: Color, _ title: CheinCopy, _ detail: CheinCopy, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: L17Metric.stack) {
                L17Icon(name: symbol, color: tint)
                    .frame(width: CheinSpace.sectionTop + 4, height: CheinSpace.sectionTop + 4)
                    .background(tint.opacity(0.16), in: CheinRadius.continuous(CheinRadius.xs))
                VStack(alignment: .leading, spacing: 2) {
                    L17Text(title, style: .subhead, weight: .semibold)
                    L17Text(detail, style: .footnote, color: CheinColor.textTertiary)
                }
                Spacer(minLength: L17Metric.tight)
                L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinRadius.s + 2)
            .padding(.vertical, CheinRadius.s + 1)
            .frame(minHeight: CheinSpace.cta + 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    // MARK: detail pane

    private func heading(_ title: CheinCopy, top: CGFloat = CheinSpace.titleToContent, trailing: CheinCopy? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            L17Text(title, style: .body, weight: .semibold, color: CheinColor.textPrimary)
            Spacer(minLength: L17Metric.tight)
            if let trailing {
                L17Text(trailing, style: .footnote, color: CheinColor.textTertiary)
            }
        }
        .padding(.top, top)
        .padding(.bottom, CheinRadius.s)
        .accessibilityAddTraits(.isHeader)
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(topic.title, top: CheinSpace.side + 4)
            L17Text(topic.subtitle, style: .body, color: CheinColor.textSecondary)
            // Shops, chapters, story, sessions, brands and reviews below are fixtures: live shows only what the server sent.
            if !liveMode {
                heading(L17Copy("参与商家 · \(L17TdDetailData.merchants.count) 家", "Participating shops · \(L17TdDetailData.merchants.count)"))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinRadius.s) {
                        ForEach(L17TdDetailData.merchants) { merchant in
                            merchantCard(merchant)
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.bottom, 4)
                }
                .scrollTargetBehavior(.viewAligned)
                .padding(.horizontal, -L17Metric.inset)
            }
            if CheinFeature.v4Review1219 {
                if (applied && prep.phase != .hidden) || state == "signed-out" {
                    L17V4PrepRow(
                        store: prep,
                        signedOut: state == "signed-out",
                        onOpen: { session.present(.prep) },
                        onRetry: { retryPrep() },
                        onLogin: { session.go(CheinLink.to("login")) }
                    )
                }
            } else if applied {
                rowButton("clock", L17Copy("开局前准备 · 还有 \(prep.openCount) 项未勾选", "Before you start · \(prep.openCount) still unchecked")) { session.present(.prep) }
            }
            heading(L17Copy("节点介绍", "Stop intro"))
            VStack(spacing: CheinRadius.s - 2) {
                ForEach(L17Data.chapters) { chapter in
                    chapterRow(chapter)
                }
            }
            noChapters
            hairline.padding(.top, CheinSpace.side + 4)
            if !liveMode {
                heading(L17Copy("活动内容", "Event content"))
                L17Text(L17Copy("1937 年的一个清晨，城里的钟楼一夜之间停摆。七十年后，有人在老建筑的门牌、窗棂和奠基石上留下了一串年份。\n\n你会收到第一张线索卡：从思南路出发，读懂每一栋房子开口说的那一年。", "One morning in 1937 the bell tower stopped. Seventy years later someone left a string of years on doorplates, window frames, and foundation stones.\n\nYou get the first clue card: start on Sinan Road and read the year each house is willing to say."), style: .body, color: CheinColor.textSecondary)
                    .lineSpacing(4)
                VStack(alignment: .leading, spacing: 0) {
                    L17Text(L17Copy("出发前", "Before you go"), style: .footnote, weight: .semibold)
                        .padding(.bottom, L17Metric.tight)
                    ForEach(L17TdDetailData.departNotes(for: topic), id: \.zh) { note in
                        HStack(alignment: .firstTextBaseline, spacing: L17Metric.tight) {
                            Circle().fill(CheinColor.textTertiary).frame(width: 5, height: 5)
                                .alignmentGuide(.firstTextBaseline) { d in d[.bottom] }
                            L17Text(note, style: .footnote, color: CheinColor.textSecondary)
                        }
                        .padding(.vertical, 5)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s + 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.top, CheinSpace.side)
                heading(L17Copy("场次", "Sessions"), top: CheinSpace.sectionTop - 2)
                L17Text(L17Copy("本期可售 \(blocked ? 0 : 40) 张", "\(blocked ? 0 : 40) tickets on sale this period"), style: .caption, color: CheinColor.textTertiary)
                    .padding(.top, -6)
                    .padding(.bottom, CheinRadius.s - 2)
                VStack(spacing: CheinRadius.s - 2) {
                    sessionRow(L17Copy("周六下午场", "Saturday afternoon"), L17Copy("12月13日 14:00–18:00", "Dec 13, 14:00–18:00"), L17Copy("思南公馆南门", "South gate, Sinan Mansions"), 39, blocked ? 0 : 8)
                    sessionRow(L17Copy("周日夜行场", "Sunday night"), L17Copy("12月14日 19:00–22:30", "Dec 14, 19:00–22:30"), L17Copy("大世界正门", "Great World main gate"), 49, blocked ? 0 : 3)
                }
                L17Text(L17Copy("场次内自由顺序，不带队", "Any order inside a session. Nobody leads the group"), style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                hairline.padding(.top, CheinSpace.side + 4)
                heading(L17Copy("参与品牌", "Participating brands"))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CheinRadius.s + 2) {
                        brand("person.3", L17Copy("外滩夜行俱乐部", "Bund Night Club"), L17Copy("俱乐部", "Club"), picture: L17Pic.clubHero) { session.go(CheinLink.to("club-detail")) }
                        brand("book.closed", L17Copy("思南书局", "Sinan Books"), L17Copy("商家", "Shop"), picture: L17Pic.merchant("m1")) { session.go("topic-merchant-info", params: L17LiveCache.merchantParams(topicLaneID: topicID)) }
                        brand("cup.and.saucer", L17Copy("老码头咖啡", "Old Dock Coffee"), L17Copy("商家", "Shop"), picture: L17Pic.merchant("m2")) { session.go("topic-merchant-info", params: L17LiveCache.merchantParams(topicLaneID: topicID)) }
                    }
                }
                heading(L17Copy("组队", "Team up"))
                if CheinFeature.v4Review1219 {
                    L17V4TeamsCard(
                        teams: L17V4TeamsCard.sample,
                        bought: applied,
                        onTeam: { team in session.go(CheinLink.to("team-detail"), params: ["teamId": team.id]) },
                        onAll: {
                            session.go(CheinLink.to("my-teams"), params: [
                                "tab": "recruit",
                                "scope": "\(topic.title.zh) · 12月13日 14:00 场"
                            ])
                        },
                        onLocked: { session.report(L17Copy("购买后可在地图上组队", "Buy a ticket to team up on the map")) }
                    )
                } else {
                    teams
                }
                heading(L17Copy("评价", "Reviews"))
                reviews
            }
            Button(action: { session.present(.menu(reportMenu(page: true))) }) {
                Text(L17Copy("举报", "Report").text(lang))
                    .font(.chein(.footnote))
                    .underline()
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
            .padding(.top, CheinRadius.s)
            if !applied && !ctaOff {
                rowButton("calendar", L17Copy("查看场次", "View sessions")) { session.present(.sessionPick) }
            }
        }
    }

    private func rowButton(_ symbol: String, _ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.s - 2) {
                L17Icon(name: symbol, style: .title3)
                L17Text(title, style: .subhead)
                Spacer(minLength: L17Metric.tight)
                L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
            }
            .padding(CheinRadius.s + 2)
            .frame(minHeight: CheinSpace.cta)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .padding(.top, CheinRadius.s)
    }

    private func merchantCard(_ merchant: L17TdMerchant) -> some View {
        Button(action: { session.go("topic-merchant-info", params: L17LiveCache.merchantParams(topicLaneID: topicID)) }) {
            ZStack(alignment: .bottomLeading) {
                L17TdArt(symbol: merchant.symbol, picture: L17Pic.merchant(merchant.id))
                LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground.opacity(0.85)], startPoint: UnitPoint(x: 0.5, y: 0.25), endPoint: .bottom)
                VStack(alignment: .leading, spacing: 3) {
                    L17Text(merchant.name, style: .subhead, weight: .semibold)
                    L17Text(merchant.perk, style: .caption, color: CheinColor.warning)
                    L17Text(merchant.desc, style: .caption, color: CheinColor.textSecondary)
                    HStack {
                        L17Text(merchant.place, style: .caption, color: CheinColor.textTertiary)
                        Spacer(minLength: L17Metric.tight)
                        L17Text(applied ? L17Copy("去核销", "Check in") : L17Copy("去看看", "Take a look"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                            .padding(.horizontal, CheinRadius.s)
                            .frame(minHeight: CheinRadius.l)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .padding(.top, 4)
                }
                .padding(CheinRadius.s)
            }
            .overlay(alignment: .topLeading) {
                if let gift = merchant.gift {
                    L17Text(L17Copy("到店礼 · \(gift.zh)", "Shop gift · \(gift.en)"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                        .padding(.horizontal, L17Metric.tight)
                        .padding(.vertical, 3)
                        .background(CheinColor.warning.opacity(0.9), in: CheinRadius.continuous(CheinRadius.xs))
                        .padding(CheinRadius.s - 2)
                }
            }
            .frame(width: L17Metric.hero, height: L17Metric.hero - CheinSpace.titleToContent * 2)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L17PressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(L17Copy("打开商家页", "Opens the shop page").text(lang)))
    }

    private func chapterRow(_ chapter: L17Chapter) -> some View {
        let isOpen = openChapters.contains(chapter.id)
        let mins = chapter.minutes
        return Button(action: {
            withAnimation(reduceMotion ? nil : CheinMotion.push) {
                if isOpen { openChapters.remove(chapter.id) } else { openChapters.insert(chapter.id) }
            }
        }) {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                L17TdArt(symbol: chapter.nodes.first?.symbol ?? "book.closed", style: .title3, picture: chapter.cover)
                    .frame(width: L17Metric.cover + 10, height: CheinSpace.rowHeight + 10)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading, spacing: 4) {
                    L17Text(chapter.title, style: .subhead, weight: .semibold)
                    L17Text(L17Copy("\(chapter.nodes.count) 个节点 · \(chapter.nodes.count) 个玩法 · 约 \(mins) 分钟", "\(chapter.nodes.count) stops · \(chapter.nodes.count) games · about \(mins) min"), style: .caption, color: CheinColor.textTertiary)
                    if isOpen {
                        L17Text(chapter.story, style: .footnote, color: CheinColor.textSecondary)
                            .lineSpacing(3)
                            .padding(.top, 2)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(CheinRadius.s - 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isOpen ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityValue(Text(isOpen ? L17Copy("已展开", "Expanded").text(lang) : L17Copy("已收起", "Collapsed").text(lang)))
    }

    private func sessionRow(_ name: CheinCopy, _ time: CheinCopy, _ meet: CheinCopy, _ price: Int, _ left: Int) -> some View {
        Button(action: {
            if state == "ended" { session.report(L17Copy("主题已截止", "Theme closed")) }
            else if blocked { session.report(L17Copy("该场次已售罄", "This session is sold out")) }
            else if applied { session.go(CheinLink.to("ticket-wallet")) }
            else if signedOut { session.go(CheinLink.to("login")) }
            else { session.present(.sessionPick) }
        }) {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: 3) {
                    L17Text(name, style: .subhead, weight: .semibold)
                    L17Text(time, style: .footnote, color: CheinColor.textSecondary)
                    L17Text(L17Copy("集合点 · \(meet.zh)", "Meet · \(meet.en)"), style: .caption, color: CheinColor.textTertiary)
                    L17Text(L17Copy("退改 · 开场前 24 小时可退", "Changes · refund until 24 hours before"), style: .caption, color: CheinColor.textTertiary)
                }
                Spacer(minLength: L17Metric.tight)
                VStack(alignment: .trailing, spacing: 4) {
                    L17Text(L17Copy("¥\(price)", "¥\(price)"), style: .body, weight: .semibold)
                    if let ctaReason {
                        L17Text(ctaReason, style: .caption, color: CheinColor.textSecondary)
                    } else {
                        L17Text(L17Copy("余 \(left) 席", "\(left) seats left"), style: .caption, color: CheinColor.success)
                    }
                }
            }
            .padding(CheinRadius.s + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .disabled(ctaOff)
    }

    private func brand(_ symbol: String, _ name: CheinCopy, _ role: CheinCopy, picture: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                L17Mark(symbol: symbol, picture: picture)
                    .frame(width: CheinSpace.titleToContent * 2 - 1, height: CheinSpace.titleToContent * 2 - 1)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(CheinColor.textPrimary.opacity(0.18), lineWidth: 0.5))
                L17Text(name, style: .caption, weight: .medium, alignment: .center)
                L17Text(role, style: .caption, color: CheinColor.textTertiary, alignment: .center)
            }
            .frame(width: L17Metric.cover - 2)
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L17PressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(L17Copy("查看\(role.zh)：\(name.zh)", "View \(role.en.lowercased()): \(name.en)").text(lang)))
    }

    private var teams: some View {
        Button(action: {
            if applied { session.go(CheinLink.to("my-teams")) }
            else if liveMode { session.report(L17Copy("报名后可在地图上组队", "After you sign up, you can team up on the map")) }
            else { session.report(L17Copy("购买后可在地图上组队", "After purchase, you can team up on the map")) }
        }) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    L17Text(L17Copy("已组 2 支队伍", "2 teams so far"), style: .footnote)
                    Spacer()
                    L17Text(L17Copy("还差 3 人", "3 seats left"), style: .footnote, color: CheinColor.warning)
                }
                .padding(.bottom, 6)
                team(L17Copy("周六下午 · 年份侦探队", "Saturday · year detectives"), L17Copy("集合点 思南公馆南门", "Meet at the south gate, Sinan Mansions"), "3/4", 1)
                team(L17Copy("周日夜行 · 钟声小组", "Sunday night · bell group"), L17Copy("集合点 大世界正门", "Meet at the Great World main gate"), "2/4", 2)
                if applied {
                    VStack(spacing: 0) {
                        hairline
                        HStack(spacing: 4) {
                            L17Text(L17Copy("查看本场全部队伍", "See every team in this session"), style: .footnote, color: CheinColor.textSecondary)
                            L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s + 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(L17Copy("组队", "Team up").text(lang)))
    }

    private func team(_ title: CheinCopy, _ meet: CheinCopy, _ count: String, _ missing: Int) -> some View {
        VStack(spacing: 0) {
            hairline
            HStack(spacing: CheinRadius.s - 2) {
                HStack(spacing: -6) {
                    ForEach(0..<(4 - missing), id: \.self) { index in
                        L17Icon(name: ["person.fill", "figure.walk", "person.2.fill"][index % 3], style: .caption, color: CheinColor.textSecondary)
                            .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                            .background(CheinColor.secondaryFill, in: Circle())
                            .overlay(Circle().stroke(CheinColor.surface, lineWidth: 1.5))
                    }
                }
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    L17Text(title, style: .footnote, weight: .medium)
                    L17Text(meet, style: .caption, color: CheinColor.textTertiary)
                }
                Spacer(minLength: L17Metric.tight)
                VStack(alignment: .trailing, spacing: 2) {
                    L17Text(L17Copy(count, count), style: .subhead, weight: .semibold)
                    L17Text(L17Copy("还差 \(missing) 人", missing == 1 ? "1 seat left" : "\(missing) seats left"), style: .caption, color: CheinColor.warning)
                }
            }
            .padding(.vertical, CheinRadius.s - 3)
        }
    }

    // MARK: reviews

    private var reviews: some View {
        let list = L17TdReviews.first + (reviewPhase == 2 ? L17TdReviews.more : [])
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: CheinRadius.s + 2) {
                Text(String(format: "%.1f", topic.rating))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                VStack(alignment: .leading, spacing: 3) {
                    L17Stars(rating: 5, size: .footnote)
                    L17Text(L17Copy("基于\(L17TdReviews.total)条评论", "Based on \(L17TdReviews.total) reviews"), style: .caption, color: CheinColor.textTertiary)
                }
                Spacer(minLength: L17Metric.tight)
                Button(action: {
                    if signedOut { session.go(CheinLink.to("login")) } else { session.present(.vote) }
                }) {
                    L17Text(L17Copy("写评价", "Write a review"), style: .footnote, weight: .semibold)
                        .padding(.horizontal, CheinRadius.s + 2)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                        .overlay(Capsule().stroke(CheinColor.textPrimary.opacity(0.2), lineWidth: 0.5))
                }
                .buttonStyle(L17PressStyle())
            }
            VStack(spacing: 5) {
                ForEach([(5, 78, 18), (4, 17, 4), (3, 5, 1), (2, 0, 0), (1, 0, 0)], id: \.0) { star, percent, count in
                    HStack(spacing: L17Metric.tight) {
                        L17Text(L17Copy("\(star)★", "\(star)★"), style: .caption, color: CheinColor.textTertiary)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(CheinColor.textPrimary.opacity(0.1))
                                Capsule().fill(CheinColor.warning).frame(width: geo.size.width * CGFloat(percent) / 100)
                            }
                        }
                        .frame(height: 5)
                        L17Text(L17Copy("\(count)", "\(count)"), style: .caption, color: CheinColor.textTertiary)
                    }
                }
            }
            .padding(.top, CheinRadius.s)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L17Copy("五星 78%，四星 17%，三星 5%", "5 stars 78%, 4 stars 17%, 3 stars 5%").text(lang)))
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.id) { offset, review in
                    if offset > 0 { hairline }
                    reviewRow(review)
                        .transition(.l17TdInsert)
                }
            }
            .padding(.top, 6)
            Button(action: loadReviews) {
                L17Text(reviewButton, style: .footnote, weight: .medium, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .disabled(reviewPhase == 1)
            .padding(.top, 6)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var reviewButton: CheinCopy {
        switch reviewPhase {
        case 1: return L17Copy("加载中…", "Loading…")
        case 2: return L17Copy("收起部分评价", "Collapse some reviews")
        default: return L17Copy("查看全部 \(L17TdReviews.total) 条评价", "View all \(L17TdReviews.total) reviews")
        }
    }

    private func loadReviews() {
        if reviewPhase == 2 {
            withAnimation(reduceMotion ? nil : CheinMotion.push) { reviewPhase = 0 }
            return
        }
        reviewPhase = 1
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            if reviewPhase == 1 {
                withAnimation(reduceMotion ? nil : CheinMotion.pop) { reviewPhase = 2 }
            }
        }
    }

    private func reviewRow(_ review: L17TdReview) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        L17Text(review.who, style: .subhead, weight: .semibold)
                        if review.verified {
                            L17Text(L17Copy("已实走通关", "Cleared on foot"), style: .caption, weight: .medium, color: CheinColor.success)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(CheinColor.success.opacity(0.14), in: CheinRadius.continuous(CheinRadius.xs))
                        }
                    }
                    L17Text(review.when, style: .caption, color: CheinColor.textTertiary)
                }
                Spacer(minLength: L17Metric.tight)
                HStack(spacing: L17Metric.tight) {
                    L17Stars(rating: Double(review.rating), size: .caption)
                    Button(action: {
                        session.present(.menu(L17Menu(id: "tdt-review-\(review.id)", title: L17Copy("举报评价", "Report this review"), items: [
                            L17MenuItem(id: "tdt-review-spam", title: L17Copy("垃圾广告", "Spam")),
                            L17MenuItem(id: "tdt-review-false", title: L17Copy("不实内容", "False content")),
                            L17MenuItem(id: "tdt-review-abuse", title: L17Copy("辱骂攻击", "Abuse")),
                            L17MenuItem(id: "tdt-review-other", title: L17Copy("其他原因", "Another reason"))
                        ])))
                    }) {
                        L17Text(L17Copy("举报", "Report"), style: .caption, color: CheinColor.textTertiary)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(L17Copy("举报 \(review.who.zh) 的评价", "Report \(review.who.en)'s review").text(lang)))
                }
            }
            if !review.dims.isEmpty || !review.tags.isEmpty {
                L17Flow(spacing: 6) {
                    ForEach(review.dims, id: \.zh) { item in
                        L17Text(item, style: .caption, color: CheinColor.textSecondary)
                            .padding(.horizontal, L17Metric.tight)
                            .padding(.vertical, 2)
                            .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.xs))
                    }
                    ForEach(review.tags, id: \.zh) { item in
                        L17Text(item, style: .caption, color: CheinColor.accent)
                            .padding(.horizontal, L17Metric.tight)
                            .padding(.vertical, 2)
                            .background(CheinColor.accent.opacity(0.12), in: CheinRadius.continuous(CheinRadius.xs))
                    }
                }
                .padding(.top, L17Metric.tight)
            }
            Group {
                if review.spoiler && !revealed.contains(review.id) {
                    L17TdSpoiler(text: review.text) {
                        withAnimation(reduceMotion ? nil : CheinMotion.pop) { _ = revealed.insert(review.id) }
                    }
                    .transition(.opacity)
                } else {
                    L17Text(review.text, style: .footnote, color: CheinColor.textSecondary)
                        .lineSpacing(3)
                        .transition(.l17TdInsert)
                }
            }
            .padding(.top, L17Metric.tight)
            if !review.photos.isEmpty {
                HStack(spacing: L17Metric.tight) {
                    ForEach(Array(review.photos.enumerated()), id: \.offset) { offset, symbol in
                        Button(action: {
                            L17TdPhotoStore.shared.symbol = symbol
                            session.present(.photo)
                        }) {
                            L17TdArt(symbol: "photo", style: .title3, picture: symbol)
                                .frame(width: L17Metric.cover - 2, height: L17Metric.cover - 2)
                                .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        }
                        .buttonStyle(L17PressStyle())
                        .accessibilityLabel(Text(L17Copy("评价图片 \(offset + 1)", "Review photo \(offset + 1)").text(lang)))
                    }
                }
                .padding(.top, CheinRadius.s - 2)
            }
        }
        .padding(.vertical, CheinRadius.s + 2)
    }

    // MARK: story pane

    private var story: some View {
        let shownPrice = topic.price == 0 ? 39 : topic.price
        return VStack(alignment: .leading, spacing: 0) {
            storyFan
                .padding(.top, CheinSpace.side)
                .padding(.bottom, 6)
            VStack(spacing: 4) {
                L17Text(topic.title, style: .title3, weight: .bold, alignment: .center)
                L17Text(liveMode
                    ? (L17Data.chapters.isEmpty
                        ? L17Copy("约 \(topic.hours) 小时", "About \(topic.hours) hours")
                        : L17Copy("\(L17Data.chapters.count) 章 · 约 \(topic.hours) 小时", "\(L17Data.chapters.count) chapters · about \(topic.hours) hours"))
                    : L17Copy("\(L17Data.chapters.count) 章 · 约 \(topic.hours) 小时 · 3.2 公里", "\(L17Data.chapters.count) chapters · about \(topic.hours) hours · 3.2 km"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
            }
            .frame(maxWidth: .infinity)
            L17Text(topic.subtitle, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinRadius.s)
                .padding(.top, CheinRadius.s - 2)
            // The cast is the sample story's; live topics carry no characters.
            if !liveMode {
                heading(L17Copy("人物", "People"))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        ForEach(L17Cast.all) { person in
                            cast(person, caption: person.identity, size: CheinSpace.cta + 2, width: CheinSpace.rowHeight + CheinRadius.s + 2)
                        }
                    }
                }
            }
            heading(L17Copy("章节", "Chapters"))
            VStack(spacing: CheinRadius.s - 2) {
                ForEach(Array(L17Data.chapters.enumerated()), id: \.element.id) { index, chapter in
                    storyCard(index, chapter)
                }
            }
            noChapters
            if !liveMode {
                heading(L17Copy("主要角色", "Main characters"))
                HStack(alignment: .top) {
                    ForEach(L17Cast.all) { person in
                        Spacer(minLength: 0)
                        cast(person, caption: L17Data.chapters[0].nodes[0].name, size: CheinSpace.rowHeight + CheinRadius.xs + 1, width: CheinSpace.rowHeight + CheinSpace.titleToContent + 10)
                        Spacer(minLength: 0)
                    }
                }
            }
            if !applied {
                VStack(spacing: 6) {
                    if !liveMode {
                        L17Text(L17Copy("解锁完整体验", "Unlock the full experience"), style: .title3, weight: .bold, alignment: .center)
                        L17Text(L17Copy("解锁后可看全部故事线、答题揭秘与到店权益", "Unlock every story line, the answers, and the shop perks"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                        Text("¥\(shownPrice)")
                            .font(.chein(.title1, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.vertical, 6)
                        if state != "ended" {
                            CheinButton(
                                L17Copy("立即解锁", "Unlock now").text(lang),
                                enabled: !ctaOff,
                                disabledReason: ctaReason?.text(lang)
                            ) {
                                if signedOut { session.go(CheinLink.to("login")) } else { session.present(.buy) }
                            }
                        }
                    }
                    CheinButton(L17Copy("已购？去票夹", "Already bought? Open tickets").text(lang), kind: .secondary) { session.go(CheinLink.to("ticket-wallet")) }
                }
                .padding(.horizontal, CheinSpace.side + 2)
                .padding(.vertical, CheinSpace.titleToContent - 2)
                .frame(maxWidth: .infinity)
                .background(
                    LinearGradient(colors: [CheinColor.warning.opacity(0.16), CheinColor.surface], startPoint: .topLeading, endPoint: UnitPoint(x: 0.6, y: 0.6)),
                    in: CheinRadius.continuous(CheinRadius.card)
                )
                .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.warning.opacity(0.3), lineWidth: 0.5))
                .padding(.top, CheinSpace.side + 4)
            }
        }
    }

    private var storyFan: some View {
        let count = L17Data.chapters.count
        return ZStack {
            ForEach(0..<count, id: \.self) { chapterIndex in
                let slot = (chapterIndex - fan + count) % count
                let chapter = L17Data.chapters[chapterIndex]
                let key = slot == 0 ? L17TdSpace.fanKey : L17TdSpace.fanKey + 1 + chapterIndex
                ZStack(alignment: .bottomLeading) {
                    L17TdArt(symbol: chapter.nodes.first?.symbol ?? "book.closed", picture: chapter.cover)
                    LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground.opacity(0.8)], startPoint: UnitPoint(x: 0.5, y: 0.45), endPoint: .bottom)
                    L17Text(L17TdSplit.title(chapter.title).0, style: .footnote, weight: .semibold)
                        .padding(CheinRadius.s)
                }
                .frame(width: L17Metric.cover * 2, height: L17Metric.hero - CheinRadius.l)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .shadow(color: CheinColor.ground.opacity(0.6), radius: CheinSpace.side + 4, y: CheinSpace.side + 2)
                .l17TdFrame(key)
                .opacity(flip?.id == key ? 0 : 1)
                .rotationEffect(.degrees(slot == 0 ? 0 : (slot == 1 ? -11 : 11)))
                .offset(x: slot == 0 ? 0 : (slot == 1 ? -74 : 74), y: slot == 0 ? 0 : 14)
                .zIndex(slot == 0 ? 3 : (slot == 1 ? 2 : 1))
                .onTapGesture {
                    if slot == 0 {
                        openFlip(index: chapterIndex, key: key)
                    } else {
                        withAnimation(reduceMotion ? nil : CheinMotion.pop) { fan = chapterIndex }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: L17Metric.hero + 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("翻看章节卡", "Flip through the chapter cards").text(lang)))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { openFlip(index: fan, key: L17TdSpace.fanKey) }
        .accessibilityAction(named: Text(L17Copy("下一张", "Next card").text(lang))) {
            guard count > 0 else { return }
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { fan = (fan + 1) % count }
        }
    }

    private func openFlip(index: Int, key: Int) {
        guard flip == nil, L17Data.chapters.indices.contains(index) else { return }
        flip = L17TdFlipRequest(id: key, index: index, rect: frameBox.frames[key] ?? .zero)
    }

    private func storyCard(_ index: Int, _ chapter: L17Chapter) -> some View {
        let locked = !liveMode && !applied && index == 2
        let parts = L17TdSplit.title(chapter.title)
        return Button(action: {
            if locked {
                if !liveMode { session.present(signedOut ? .loginHint : .buy) }
            } else {
                openFlip(index: index, key: index)
            }
        }) {
            ZStack(alignment: .leading) {
                L17TdArt(symbol: chapter.nodes.first?.symbol ?? "book.closed", picture: chapter.cover)
                    .saturation(0.9)
                LinearGradient(colors: [CheinColor.ground.opacity(0.8), CheinColor.ground.opacity(0.35)], startPoint: .leading, endPoint: .trailing)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(parts.0.text(lang))
                            .font(.chein(.caption))
                            .tracking(1)
                            .foregroundStyle(CheinColor.textTertiary)
                        L17Text(parts.1, style: .body, weight: .semibold, color: locked ? CheinColor.textSecondary : CheinColor.textPrimary)
                    }
                    Spacer(minLength: L17Metric.tight)
                    L17Icon(name: locked ? "lock" : "chevron.right", style: .subhead, color: CheinColor.textSecondary)
                        .padding(.top, CheinRadius.s)
                }
                .padding(CheinSpace.side)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.titleToContent + 1, alignment: .leading)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L17PressStyle())
        .disabled(locked && ctaOff)
        .l17TdFrame(index)
        .opacity(flip?.id == index ? 0 : 1)
        .accessibilityLabel(Text(L17Copy("\(chapter.title.zh)，\(locked ? "未解锁，点按解锁" : "展开")", "\(chapter.title.en), \(locked ? "locked, tap to unlock" : "open")").text(lang)))
    }

    private func cast(_ person: L17Character, caption: CheinCopy, size: CGFloat, width: CGFloat) -> some View {
        Button(action: { character = person }) {
            VStack(spacing: 4) {
                L17Mark(symbol: person.symbol, picture: person.face)
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                L17Text(person.name, style: .caption, weight: .medium, alignment: .center)
                L17Text(caption, style: .caption, color: CheinColor.textTertiary, alignment: .center)
            }
            .frame(width: width)
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L17PressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("\(person.name.zh)，查看人物卡", "\(person.name.en), view character card").text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    // MARK: route pane

    private var route: some View {
        let nodes = L17Data.chapters.flatMap(\.nodes)
        // Live progress isn't in the topic contract; never light sample stops on a real topic.
        let done = applied && !liveMode ? 2 : 0
        let total = nodes.count
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    L17Text(L17Copy("通关进度", "Clear progress"), style: .footnote, weight: .semibold)
                    Spacer()
                    Text("\(done)/\(total)")
                        .font(.chein(.footnote, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                }
                L17Text(done > 0 ? L17Copy("已点亮 \(done) 站，继续前往\(nodes[done].name.zh)", "\(done) stops lit. Next: \(nodes[done].name.en)") : L17Copy("走完 \(total) 站，打开终点宝箱", "Finish \(total) stops to open the chest at the end"), style: .caption, color: CheinColor.textTertiary)
                    .padding(.top, 3)
                    .padding(.bottom, CheinRadius.s + 2)
                if typeSize.isAccessibilitySize {
                    ProgressView(value: Double(done), total: Double(max(1, total)))
                        .tint(CheinColor.warning)
                        .accessibilityLabel(Text(L17Copy("已点亮 \(done) / \(total) 站", "\(done) of \(total) stops lit").text(lang)))
                } else {
                    rail(done: done, total: total)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s + 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.top, CheinSpace.side)
            .accessibilityElement(children: .combine)
            Button(action: { session.go(CheinLink.to("roam-map"), params: ["topic": L17LiveCache.wireID(topic.id)]) }) {
                L17TdRouteMap(lit: done)
                    .frame(height: CheinSpace.rowHeight * 3 + 4)
                    .overlay(alignment: .bottomTrailing) {
                        HStack(spacing: 4) {
                            L17Icon(name: "map", style: .caption)
                            L17Text(L17Copy("查看地图", "View map"), style: .caption)
                        }
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinSpace.sectionTop)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(CheinColor.textPrimary.opacity(0.18), lineWidth: 0.5))
                        .padding(CheinRadius.s - 2)
                    }
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(L17PressStyle())
            .padding(.top, CheinRadius.s)
            .accessibilityLabel(Text(L17Copy("打开路线地图", "Open the route map").text(lang)))
            HStack(spacing: L17Metric.tight) {
                L17Text(L17Copy("固定路线", "Fixed route"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(CheinColor.warning, in: CheinRadius.continuous(CheinRadius.xs))
                L17Text(liveMode
                    ? L17Copy("按章节顺序解锁", "Unlocks in chapter order")
                    : L17Copy("按章节顺序解锁，全程约 3.2 公里，站间显示直线距离", "Unlocks in chapter order. About 3.2 km. Stops show the straight-line distance"), style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(.horizontal, CheinRadius.s + 2)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.top, CheinRadius.s)
            ForEach(L17Data.chapters) { chapter in
                L17Text(chapter.title, style: .body, weight: .semibold)
                    .padding(.top, CheinSpace.titleToContent)
                    .padding(.bottom, CheinRadius.s - 2)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(chapter.nodes.enumerated()), id: \.element.id) { offset, node in
                    if offset > 0 {
                        connector(L17TdDetailData.walks[node.id])
                    }
                    nodeRow(node, number: (nodes.firstIndex { $0.id == node.id } ?? 0) + 1)
                }
            }
        }
    }

    private func rail(done: Int, total: Int) -> some View {
        GeometryReader { geo in
            let width = max(geo.size.width - CheinSpace.titleToContent - 4, 1)
            ZStack(alignment: .topLeading) {
                Capsule()
                    .fill(CheinColor.textPrimary.opacity(0.12))
                    .frame(width: width, height: 4)
                    .offset(y: 9)
                Capsule()
                    .fill(CheinColor.warning)
                    .frame(width: width * CGFloat(done) / CGFloat(max(total, 1)), height: 4)
                    .scaleEffect(x: railIn ? 1 : 0, anchor: .leading)
                    .offset(y: 9)
                ForEach(0..<total, id: \.self) { index in
                    let x = width * CGFloat(index + 1) / CGFloat(max(total, 1))
                    Circle()
                        .fill(index < done ? CheinColor.warning : CheinColor.surface)
                        .overlay(Circle().stroke(index < done ? CheinColor.warning : CheinColor.textPrimary.opacity(0.3), lineWidth: 2))
                        .frame(width: 14, height: 14)
                        .offset(x: x - 7, y: 4)
                    if index % 2 == 0 {
                        Text(L17Copy("第\(index + 1)站", "Stop \(index + 1)").text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize()
                            .alignmentGuide(.leading) { d in d.width / 2 - x }
                            .offset(y: 20)
                    }
                }
                L17Icon(name: "gift", style: .title3, color: CheinColor.warning)
                    .offset(x: width + 2, y: -2)
            }
        }
        .frame(height: CheinHit.minimum)
        .padding(.leading, 6)
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.push.delay(0.15)) { railIn = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("已点亮 \(done) / \(total) 站", "\(done) of \(total) stops lit").text(lang)))
    }

    private func connector(_ walk: CheinCopy?) -> some View {
        HStack(spacing: 0) {
            L17TdDash()
                .stroke(CheinColor.warning.opacity(0.55), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                .frame(width: 2)
                .padding(.leading, CheinRadius.s + CheinSpace.titleToContent / 2 - 1)
            if let walk {
                L17Text(walk, style: .caption, color: CheinColor.warning)
                    .padding(.horizontal, CheinRadius.s - 2)
                    .padding(.vertical, 3)
                    .background(CheinColor.warning.opacity(0.12), in: CheinRadius.continuous(CheinRadius.xs))
                    .padding(.leading, CheinSpace.titleToContent - 2)
            }
            Spacer(minLength: 0)
        }
        .frame(height: walk == nil ? CheinRadius.m - 2 : CheinSpace.titleToContent * 2 - 2)
    }

    private func nodeRow(_ node: L17Node, number: Int) -> some View {
        Button(action: { session.go(CheinLink.to("poi-detail"), params: ["id": node.id, "name": node.name.zh]) }) {
            HStack(spacing: CheinRadius.s) {
                Text("\(number)")
                    .font(.chein(.footnote, weight: .heavy))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinSpace.titleToContent + 3, height: CheinSpace.titleToContent + 3)
                    .background(CheinColor.warning, in: Circle())
                    .overlay(Circle().stroke(CheinColor.surface, lineWidth: 4))
                L17TdArt(symbol: node.symbol, style: .title3, picture: node.cover)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                VStack(alignment: .leading, spacing: 3) {
                    L17Text(node.name, style: .subhead, weight: .semibold)
                    L17Text(node.address, style: .caption, color: CheinColor.textTertiary)
                    L17Text(L17Copy("约 \(node.minutes) 分钟 · \(node.game.zh)", "About \(node.minutes) min · \(node.game.en)"), style: .caption, color: CheinColor.textTertiary)
                    if let gift = L17TdDetailData.gifts[node.id] {
                        L17Text(L17Copy("到店礼 · \(gift.zh)", "Shop gift · \(gift.en)"), style: .caption, color: CheinColor.warning)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(L17Copy("站点 \(number) \(node.name.zh)", "Stop \(number), \(node.name.en)").text(lang)))
    }
}

// MARK: - topic-detail sheets

fileprivate func l17TdYuan(_ value: Double) -> String {
    if value == value.rounded() { return "¥\(Int(value))" }
    return String(format: "¥%.1f", value)
}

struct L17BuySheet: View {
    @Binding var session: L17Session
    private var cart: L17Cart { session.cart }
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var optionTaps = 0

    /// Live: only what the topic read carries (chapter count, hours); the distance and pause rule are sample copy.
    private func chips(_ topic: L17Topic) -> [CheinCopy] {
        guard L17Live.isLive else { return [L17Copy("3 章", "3 chapters"), L17Copy("约 4 小时", "About 4 hours"), L17Copy("3.2 公里", "3.2 km"), L17Copy("中途可暂停", "Pause anytime")] }
        var out: [CheinCopy] = []
        let count = L17Data.chapters.count
        if count > 0 { out.append(L17Copy("\(count) 章", "\(count) chapters")) }
        if topic.hours > 0 { out.append(L17Copy("约 \(topic.hours) 小时", "About \(topic.hours) hours")) }
        return out
    }

    var body: some View {
        let unit = cart.unit
        let people = cart.people
        let topic = cart.topic
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L17SheetHeader(title: cart.name, onClose: { session.dismissSheet() })
                    .animation(reduceMotion ? nil : CheinMotion.glass, value: cart.option)
                L17Text(L17Copy("可玩至购买后 90 天，不用选场次", "Play for 90 days after purchase. No session to pick"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
                L17TdHoloTicket(symbol: topic.symbol, picture: topic.cover, title: topic.title, price: l17TdYuan(Double(unit)), option: cart.name)
                    .animation(reduceMotion ? nil : CheinMotion.push, value: cart.option)
                HStack(spacing: L17Metric.tight) {
                    ForEach(L17Cart.options.indices, id: \.self) { index in
                        let item = L17Cart.options[index]
                        let price = cart.price(for: index)
                        let on = cart.option == index
                        Button(action: {
                            guard !on else { return }
                            optionTaps += 1
                            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.cart.option = index }
                        }) {
                            VStack(spacing: 2) {
                                L17Icon(name: item.symbol, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
                                L17Text(item.short, style: .footnote, weight: .semibold, color: on ? CheinColor.primaryText : CheinColor.textPrimary, alignment: .center)
                                L17Text(L17Copy("¥\(price)", "¥\(price)"), style: .caption, color: on ? CheinColor.primaryText.opacity(0.7) : CheinColor.textSecondary)
                            }
                            .padding(.vertical, CheinRadius.s - 2)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                            .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.s))
                            .overlay(CheinRadius.continuous(CheinRadius.s).stroke(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.12), lineWidth: 1))
                        }
                        .buttonStyle(L17PressStyle())
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .cheinHaptic(.selection, trigger: optionTaps)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(chips(topic), id: \.zh) { chip in
                            L17Text(chip, style: .caption, color: CheinColor.textSecondary)
                                .padding(.horizontal, CheinRadius.xs + 1)
                                .padding(.vertical, 4)
                                .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.xs))
                        }
                    }
                }
                VStack(spacing: 0) {
                    Rectangle().fill(CheinColor.textPrimary.opacity(0.1)).frame(height: 0.5)
                    HStack {
                        L17Text(L17Copy("购买份数", "Tickets"), style: .body)
                        Spacer()
                        L17TdStepper(value: $session.cart.qty, range: 1...5, label: L17Copy("购买份数", "Tickets"))
                    }
                    .padding(.vertical, L17Metric.tight)
                }
                L17Text(L17Copy("期间可随时开玩本路线。请遵守安全须知，注意交通与人身安全。", "You can start this route anytime in the window. Read the safety note and watch traffic."), style: .caption, color: CheinColor.textTertiary)
                HStack(alignment: .firstTextBaseline, spacing: L17Metric.tight) {
                    Spacer()
                    L17Text(L17Copy("合计", "Total"), style: .footnote, color: CheinColor.textTertiary)
                    if people > 1 {
                        L17Text(L17Copy("人均 \(l17TdYuan(Double(unit) / Double(people)))", "\(l17TdYuan(Double(unit) / Double(people))) each"), style: .footnote, color: CheinColor.textTertiary)
                            .transition(.opacity)
                    }
                    Text(l17TdYuan(Double(cart.subtotal)))
                        .font(.chein(.title2, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                        .contentTransition(.numericText(value: Double(cart.subtotal)))
                }
                .animation(reduceMotion ? nil : CheinMotion.push, value: cart.subtotal)
                CheinButton(L17Copy("去结算", "Settle up").text(lang)) { session.present(.checkout) }
                CheinButton(L17Copy("改为选场次", "Choose a session instead").text(lang), kind: .secondary) { session.present(.sessionPick) }
            }
            .padding(L17Metric.inset)
        }
    }
}

struct L17SessionSheet: View {
    @Binding var session: L17Session
    @State private var day = 0
    @State private var ticket: String?
    @State private var qty = 1
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
    /// The dates and ticket types above are fixtures; a live topic has no session read or registration write here.
    private var liveTopic: Bool { L17Live.isLive && L17Live.serverID(session.cart.topic.id) != nil }

    var body: some View {
        if liveTopic {
            VStack(alignment: .leading, spacing: 0) {
                L17SheetHeader(title: L17Copy("选择场次", "Choose a session"), onClose: { session.dismissSheet() })
                L17EmptyState(
                    symbol: "calendar",
                    title: L17Copy("场次暂未开放", "Sessions not available yet"),
                    detail: L17Copy("这个主题的场次还没有在 App 里开放，开放后会在这里出现。", "This theme's sessions aren't open in the app yet. They'll appear here once they open.")
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinSpace.sectionTop)
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.inset)
        } else {
            sampleBody
        }
    }

    private var sampleBody: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L17SheetHeader(title: L17Copy("选择场次", "Choose a session"), onClose: { session.dismissSheet() })
                    if live {
                        // The live topic contract has no sessions or ticket types; the dates and seats below are samples.
                        L17Text(L17Copy("暂无可选场次，请以主办方公布的安排为准", "No sessions to choose yet. Follow the organizer's schedule"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, CheinSpace.sectionTop)
                    } else {
                        label(L17Copy("日期", "Date"))
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: L17Metric.tight) {
                                ForEach(days.indices, id: \.self) { index in
                                    let item = days[index]
                                    let on = day == index
                                    Button(action: { withAnimation(reduceMotion ? nil : CheinMotion.push) { day = index } }) {
                                        VStack(spacing: 2) {
                                            L17Text(item.0, style: .caption, color: on ? CheinColor.primaryText.opacity(0.7) : CheinColor.textTertiary)
                                            L17Text(L17Copy(item.1, item.1), style: .subhead, weight: .semibold, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
                                            L17Text(item.2, style: .caption, color: on ? CheinColor.primaryText.opacity(0.7) : CheinColor.textTertiary)
                                        }
                                        .padding(.vertical, CheinRadius.s - 2)
                                        .frame(minWidth: CheinSpace.rowHeight + CheinRadius.s - 2, minHeight: CheinHit.minimum)
                                        .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.s))
                                        .overlay(CheinRadius.continuous(CheinRadius.s).stroke(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.12), lineWidth: 1))
                                    }
                                    .buttonStyle(L17PressStyle())
                                    .accessibilityLabel(Text(L17Copy("选择 \(item.1)", "Choose \(item.1)").text(lang)))
                                    .accessibilityAddTraits(on ? .isSelected : [])
                                }
                            }
                        }
                        label(L17Copy("票种", "Ticket types"))
                        VStack(spacing: L17Metric.tight) {
                            ForEach(tickets, id: \.0) { item in
                                let off = item.4 == 0
                                let on = picked?.0 == item.0
                                Button(action: {
                                    if off { session.report(L17Copy("该票种已售罄", "This ticket type is sold out")) }
                                    else { withAnimation(reduceMotion ? nil : CheinMotion.push) { ticket = item.0 } }
                                }) {
                                    HStack(spacing: CheinRadius.s - 2) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            L17Text(item.1, style: .subhead, weight: .semibold)
                                            L17Text(item.2, style: .caption, color: CheinColor.textTertiary)
                                        }
                                        Spacer(minLength: L17Metric.tight)
                                        VStack(alignment: .trailing, spacing: 2) {
                                            L17Text(L17Copy("¥\(item.3)", "¥\(item.3)"), style: .subhead, weight: .semibold)
                                            L17Text(off ? L17Copy("已售罄", "Sold out") : L17Copy("余 \(item.4) 张", "\(item.4) left"), style: .caption, color: off ? CheinColor.destructive : CheinColor.textTertiary)
                                        }
                                    }
                                    .padding(CheinRadius.s + 2)
                                    .frame(minHeight: CheinSpace.rowHeight)
                                    .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.m))
                                    .overlay(CheinRadius.continuous(CheinRadius.m).stroke(on ? CheinColor.textPrimary : CheinColor.textPrimary.opacity(0), lineWidth: 1.5))
                                    .opacity(off ? 0.45 : 1)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(L17PressStyle())
                                .accessibilityAddTraits(on ? .isSelected : [])
                                .accessibilityHint(off ? Text(L17Copy("已售罄", "Sold out").text(lang)) : Text(""))
                            }
                        }
                        VStack(spacing: 0) {
                            Rectangle().fill(CheinColor.textPrimary.opacity(0.1)).frame(height: 0.5)
                            HStack {
                                L17Text(L17Copy("参与人数", "People"), style: .body)
                                Spacer()
                                L17TdStepper(value: $qty, range: 1...6, label: L17Copy("参与人数", "People"))
                            }
                            .padding(.vertical, L17Metric.tight)
                        }
                        .padding(.top, L17Metric.tight)
                    }
                }
                .padding(.horizontal, L17Metric.inset)
                .padding(.top, L17Metric.inset)
            }
            if !live {
                VStack(spacing: CheinRadius.s - 2) {
                    HStack {
                        L17Text(L17Copy("共 \(qty) 张", qty == 1 ? "1 ticket" : "\(qty) tickets"), style: .footnote, color: CheinColor.textSecondary)
                        Spacer()
                        Text(picked == nil ? "—" : "¥\((picked?.3 ?? 0) * qty)")
                            .font(.chein(.title3, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textPrimary)
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : CheinMotion.push, value: (picked?.3 ?? 0) * qty)
                    }
                    L17Commit(title: L17Copy("下一步 · 去结算", "Next · Go to checkout"), isComplete: picked != nil, missing: L17Copy("请选择还有余量的票种", "Choose a ticket type that is still available")) {
                        guard picked != nil else {
                            session.report(L17Copy("请选择还有余量的票种", "Choose a ticket type that is still available"))
                            return
                        }
                        session.dismissSheets()
                        // topic.js sess-next: push checkout { topic, ticket, qty, day }.
                        session.go(CheinLink.to("checkout"), params: [
                            "topic": L17LiveCache.wireID(session.cart.topic.id),
                            "ticket": picked?.1.zh ?? "",
                            "qty": "\(qty)",
                            "day": days[day].1
                        ])
                    }
                }
                .padding(.horizontal, L17Metric.inset)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, L17Metric.inset)
                .background(.ultraThinMaterial)
            }
        }
    }

    private var live: Bool { L17Live.isLive }

    private func label(_ title: CheinCopy) -> some View {
        L17Text(title, style: .footnote, color: CheinColor.textTertiary)
            .padding(.horizontal, 4)
            .padding(.top, CheinRadius.s + 2)
            .padding(.bottom, L17Metric.tight)
    }
}

struct L17CheckoutSheet: View {
    @Binding var session: L17Session
    private var cart: L17Cart { session.cart }
    @State private var name = "探索者"
    @State private var phone = ""
    @State private var promo = ""
    @State private var promoOK = false
    @State private var promoBusy = false
    @State private var promoError: CheinCopy?
    @State private var consent = false
    @State private var consentError = false
    @State private var paying = false
    @State private var consentTaps = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        let topic = cart.topic
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L17SheetHeader(title: L17Copy("确认订单", "Confirm order"), isComplete: missing == nil, missing: missing ?? L17Copy("请补全订单", "Finish the order"), onConfirm: pay) {
                    session.dismissSheet()
                }
                .padding(.bottom, CheinRadius.s)
                ZStack(alignment: .bottomLeading) {
                    L17TdArt(symbol: topic.symbol, picture: topic.cover)
                    LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground.opacity(0.8)], startPoint: UnitPoint(x: 0.5, y: 0.3), endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 6) {
                        L17Text(topic.title, style: .title3, weight: .bold)
                        HStack(spacing: 6) {
                            ForEach([topic.type, L17Copy("\(L17Data.chapters.count) 章", "\(L17Data.chapters.count) chapters"), topic.city], id: \.zh) { pill in
                                L17Text(pill, style: .caption)
                                    .padding(.horizontal, L17Metric.tight)
                                    .padding(.vertical, 2)
                                    .background(CheinColor.textPrimary.opacity(0.18), in: CheinRadius.continuous(CheinRadius.xs))
                            }
                        }
                    }
                    .padding(CheinRadius.s + 2)
                }
                .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + 2)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .allowsHitTesting(false)
                Button(action: { session.present(.buy) }) {
                    HStack(spacing: CheinRadius.s - 2) {
                        Circle().fill(CheinColor.success).frame(width: 10, height: 10)
                        L17Text(L17Copy("\(cart.name.zh) × \(cart.qty)", "\(cart.name.en) × \(cart.qty)"), style: .subhead, weight: .semibold)
                        Spacer()
                        L17Text(L17Copy("¥\(unit)", "¥\(unit)"), style: .subhead)
                        L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
                    }
                    .padding(CheinRadius.s + 2)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.m))
                    .overlay(CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.textPrimary, lineWidth: 1.5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .padding(.top, CheinRadius.s)
                .accessibilityHint(Text(L17Copy("更换票种", "Change the ticket type").text(lang)))
                L17Text(L17Copy("可玩至购买后 90 天 · 期间随时开玩", "Play for 90 days after purchase, whenever you want"), style: .caption, color: CheinColor.textTertiary)
                    .padding(.horizontal, 4)
                    .padding(.top, 6)
                section(L17Copy("参与人信息", "Who is coming"))
                group {
                    HStack(spacing: CheinRadius.s - 2) {
                        L17Text(L17Copy("姓名", "Name"), style: .footnote, color: CheinColor.textSecondary)
                            .frame(minWidth: CheinSpace.rowHeight + 2, alignment: .leading)
                        TextField(L17Copy("输入姓名", "Enter a name").text(lang), text: $name)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    .frame(minHeight: CheinSpace.cta - 4)
                    divider
                    Button(action: bindPhone) {
                        HStack(spacing: CheinRadius.s - 2) {
                            L17Text(L17Copy("手机号", "Phone"), style: .footnote, color: CheinColor.textSecondary)
                                .frame(minWidth: CheinSpace.rowHeight + 2, alignment: .leading)
                            L17Text(phone.isEmpty ? L17Copy("绑定手机号", "Link a phone number") : L17Copy(phone, phone), style: .body, color: phone.isEmpty ? CheinColor.textSecondary : CheinColor.textPrimary)
                            Spacer()
                            L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
                        }
                        .frame(minHeight: CheinSpace.cta - 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                }
                section(L17Copy("费用明细", "Charges"))
                group {
                    fee(L17Copy("\(cart.name.zh) × \(cart.qty)", "\(cart.name.en) × \(cart.qty)"), "¥\(cart.subtotal)")
                    if promoOK {
                        divider
                        fee(L17Copy("优惠码", "Promo code"), "-¥\(off)", tint: CheinColor.success)
                            .transition(.l17TdInsert)
                    }
                    divider
                    fee(L17Copy("截止日期", "Valid through"), lang == .en ? "90 days after purchase" : "购买后 90 天")
                    divider
                    HStack(alignment: .firstTextBaseline) {
                        L17Text(L17Copy("总计", "Total"), style: .subhead)
                        Spacer()
                        Text("¥\(total)")
                            .font(.chein(.title3, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textPrimary)
                            .contentTransition(.numericText(value: Double(total)))
                    }
                    .padding(.vertical, CheinRadius.s)
                }
                .animation(reduceMotion ? nil : CheinMotion.push, value: promoOK)
                section(L17Copy("购买须知", "Purchase notice"))
                group {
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
                            L17Text(L17Copy("购买须知与退款规则", "Purchase notice and refund rules"), style: .subhead)
                            Spacer()
                            L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
                        }
                        .frame(minHeight: CheinSpace.cta - 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                }
                HStack {
                    trust("checkmark", L17Copy("未玩随时退", "Refund anytime if unplayed"))
                    trust("lock", L17Copy("支付安全", "Secure payment"))
                    trust("ticket", L17Copy("即买即玩", "Buy and play instantly"))
                }
                .padding(.top, CheinRadius.s - 2)
                section(L17Copy("优惠码", "Promo code"))
                group {
                    HStack(spacing: CheinRadius.s - 2) {
                        L17Text(L17Copy("优惠码", "Promo code"), style: .footnote, color: CheinColor.textSecondary)
                            .frame(minWidth: CheinSpace.rowHeight + 2, alignment: .leading)
                        TextField(L17Copy("输入优惠码", "Enter a promo code").text(lang), text: $promo)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .disabled(promoOK)
                        Button(action: applyPromo) {
                            ZStack {
                                if promoBusy {
                                    ProgressView().tint(CheinColor.primaryText)
                                } else {
                                    L17Text(promoOK ? L17Copy("清除", "Remove") : L17Copy("使用", "Use"), style: .footnote, weight: .semibold, color: CheinColor.primaryText)
                                }
                            }
                            .padding(.horizontal, CheinRadius.s + 2)
                            .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinSpace.sectionTop + 2)
                            .background(CheinColor.primaryFill, in: Capsule())
                            .frame(minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L17PressStyle())
                        .disabled(promoBusy)
                        .accessibilityLabel(Text(promoBusy ? L17Copy("核验中…", "Checking…").text(lang) : (promoOK ? L17Copy("清除", "Remove") : L17Copy("使用", "Use")).text(lang)))
                    }
                    .frame(minHeight: CheinSpace.cta - 4)
                }
                if let promoError {
                    L17Text(promoError, style: .caption, color: CheinColor.destructive)
                        .padding(.horizontal, 4)
                        .padding(.top, 6)
                        .transition(.opacity)
                }
                Button(action: {
                    consentTaps += 1
                    withAnimation(reduceMotion ? nil : CheinMotion.glass) {
                        consent.toggle()
                        if consent { consentError = false }
                    }
                }) {
                    HStack(alignment: .top, spacing: CheinRadius.s - 2) {
                        ZStack {
                            Circle()
                                .fill(consent ? CheinColor.success : CheinColor.ground.opacity(0))
                            Circle()
                                .stroke(consent ? CheinColor.success : (consentError ? CheinColor.destructive : CheinColor.textPrimary.opacity(0.4)), lineWidth: 1.5)
                            if consent {
                                L17Icon(name: "checkmark", style: .caption, color: CheinColor.textPrimary)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .frame(width: CheinSpace.side + 4, height: CheinSpace.side + 4)
                        L17Text(L17Copy("同意将姓名、手机号提供给主办方，用于报名核验", "I agree to share my name and phone number with the host for sign-up verification"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .padding(.horizontal, 4)
                .padding(.top, CheinSpace.side)
                .accessibilityAddTraits(consent ? .isSelected : [])
                if consentError {
                    L17Text(L17Copy("请先勾选同意", "Check the box to agree first"), style: .caption, color: CheinColor.destructive)
                        .padding(.horizontal, 4)
                        .transition(.opacity)
                }
                HStack(spacing: CheinRadius.s) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("¥\(total)")
                            .font(.chein(.title3, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textPrimary)
                            .contentTransition(.numericText(value: Double(total)))
                        L17Text(L17Copy("\(cart.headcount) 人", cart.headcount == 1 ? "1 person" : "\(cart.headcount) people"), style: .caption, color: CheinColor.textTertiary)
                    }
                    if !L17Live.isLive {
                        L17TdBusyPill(title: L17Copy("去支付", "Pay"), isComplete: missing == nil, busy: paying, action: pay)
                    }
                }
                .padding(.top, CheinRadius.s)
                if !L17Live.isLive {
                    CheinButton(L17Copy("在完整结算页打开", "Open on the full settlement page").text(lang), kind: .secondary) {
                        session.dismissSheets()
                        // topic.js buy sheet: push checkout { topic, sku, qty }.
                        session.go(CheinLink.to("checkout"), params: ["topic": L17LiveCache.wireID(topic.id), "sku": cart.name.zh, "qty": "\(cart.qty)"])
                    }
                    .padding(.top, CheinRadius.s - 2)
                }
            }
            .padding(L17Metric.inset)
        }
        .onChange(of: session.dialogTick) { _, _ in
            if session.dialogPick == "rules-read" { session.report(L17Copy("已阅读", "Read")) }
        }
    }

    private var divider: some View {
        Rectangle().fill(CheinColor.textPrimary.opacity(0.1)).frame(height: 0.5)
    }

    private func section(_ title: CheinCopy) -> some View {
        L17Text(title, style: .footnote, weight: .semibold, color: CheinColor.textTertiary)
            .padding(.horizontal, 4)
            .padding(.top, CheinSpace.side + 2)
            .padding(.bottom, L17Metric.tight)
            .accessibilityAddTraits(.isHeader)
    }

    private func group<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .padding(.horizontal, CheinRadius.s + 2)
            .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.m))
    }

    private func fee(_ title: CheinCopy, _ value: String, tint: Color = CheinColor.textPrimary) -> some View {
        HStack {
            L17Text(title, style: .subhead, color: CheinColor.textSecondary)
            Spacer()
            L17Text(L17Copy(value, value), style: .subhead, color: tint)
        }
        .padding(.vertical, CheinRadius.s)
    }

    private func trust(_ symbol: String, _ title: CheinCopy) -> some View {
        VStack(spacing: 4) {
            L17Icon(name: symbol, color: CheinColor.textTertiary)
            L17Text(title, style: .caption, color: CheinColor.textTertiary, alignment: .center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func bindPhone() {
        if phone.isEmpty {
            withAnimation(reduceMotion ? nil : CheinMotion.glass) { phone = "138****6620" }
            session.report(L17Copy("已绑定手机号", "Phone number linked"))
        } else {
            session.report(L17Copy("手机号已绑定", "Phone number already linked"))
        }
    }

    private func applyPromo() {
        if promoOK {
            withAnimation(reduceMotion ? nil : CheinMotion.push) {
                promoOK = false
                promo = ""
                promoError = nil
            }
            return
        }
        let code = promo.trimmingCharacters(in: .whitespaces)
        if code.isEmpty {
            withAnimation(reduceMotion ? nil : CheinMotion.glass) { promoError = L17Copy("请输入优惠码", "Enter a promo code") }
            return
        }
        promoBusy = true
        promoError = nil
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            promoBusy = false
            if code.uppercased().hasPrefix("CHENGYIN") {
                withAnimation(reduceMotion ? nil : CheinMotion.push) { promoOK = true }
                session.report(L17Copy("已减免 ¥10", "¥10 off"))
            } else {
                withAnimation(reduceMotion ? nil : CheinMotion.glass) {
                    promoError = L17Copy("优惠码无效或已使用（试试 CHENGYIN10）", "That code is invalid or already used (try CHENGYIN10)")
                }
            }
        }
    }

    private func pay() {
        guard !paying else { return }
        if name.trimmingCharacters(in: .whitespaces).isEmpty {
            session.report(L17Copy("还差姓名", "Name is still missing"))
            return
        }
        if phone.isEmpty {
            session.report(L17Copy("请先绑定手机号", "Link a phone number first"))
            return
        }
        if !consent {
            withAnimation(reduceMotion ? nil : CheinMotion.glass) { consentError = true }
            return
        }
        paying = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            paying = false
            session.dismissSheets()
            session.go(CheinLink.to("checkout-success"))
        }
    }
}

struct L17VoteSheet: View {
    @Binding var session: L17Session
    @State private var stars = -1
    @State private var text = ""
    @State private var photos: [L17TdVotePhoto] = []
    @State private var removed: (L17TdVotePhoto, Int)?
    @State private var undoTick = 0
    @State private var busy = false
    @State private var starTaps = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let pool = [L17Pic.cover("topic-old-movie"), L17Pic.cover("topic-shanghai-slice"), L17Pic.cover("topic-fe-craft"), L17Pic.cover("topic-time-pollution")]

    private var ready: Bool { stars >= 0 && !text.trimmingCharacters(in: .whitespaces).isEmpty }
    private var missing: CheinCopy {
        if stars < 0 { return L17Copy("请先评分", "Pick a rating first") }
        return L17Copy("请输入您的评价内容...", "Write your review...")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L17SheetHeader(title: L17Copy("评价路线", "Rate this route"), isComplete: ready, missing: missing, onConfirm: submit) { session.dismissSheet() }
                HStack(spacing: CheinRadius.s - 2) {
                    ForEach(0..<5, id: \.self) { index in
                        Button(action: {
                            starTaps += 1
                            withAnimation(reduceMotion ? nil : CheinMotion.pop) { stars = index }
                        }) {
                            L17Icon(name: index <= stars ? "star.fill" : "star", style: .largeTitle, color: index <= stars ? CheinColor.warning : CheinColor.textPrimary.opacity(0.25))
                                .symbolEffect(.bounce, value: index <= stars ? starTaps : 0)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(L17TdSquishStyle())
                        .accessibilityLabel(Text(L17Copy("评 \(index + 1) 星", "Rate \(index + 1) stars").text(lang)))
                        .accessibilityAddTraits(index == stars ? .isSelected : [])
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                TextField(L17Copy("请输入您的评价内容...", "Write your review...").text(lang), text: $text, axis: .vertical)
                    .lineLimit(4...8)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(CheinRadius.s + 2)
                    .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.m))
                    .accessibilityLabel(Text(L17Copy("评价内容", "Review text").text(lang)))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: L17Metric.tight), count: 3), spacing: L17Metric.tight) {
                    ForEach(Array(photos.enumerated()), id: \.element.id) { offset, photo in
                        L17TdArt(symbol: "photo", style: .title2, picture: photo.symbol)
                            .aspectRatio(1, contentMode: .fit)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                            .overlay(alignment: .topTrailing) {
                                Button(action: { remove(photo) }) {
                                    L17Icon(name: "trash", style: .caption, color: CheinColor.textPrimary)
                                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                        .background(CheinColor.ground.opacity(0.6), in: Circle())
                                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(L17PressStyle())
                                .accessibilityLabel(Text(L17Copy("删除第\(offset + 1)张图片", "Delete photo \(offset + 1)").text(lang)))
                            }
                            .transition(.l17TdInsert)
                    }
                    if photos.count < 9 {
                        Button(action: add) {
                            VStack(spacing: 4) {
                                L17Icon(name: "camera", style: .title3, color: CheinColor.textSecondary)
                                L17Text(L17Copy("添加图片", "Add a photo"), style: .caption, color: CheinColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                            .aspectRatio(1, contentMode: .fit)
                            .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.s))
                        }
                        .buttonStyle(L17PressStyle())
                    }
                }
                .padding(.vertical, L17Metric.tight)
                if let removed {
                    HStack {
                        L17Text(L17Copy("已删除第 \(removed.1 + 1) 张图片", "Photo \(removed.1 + 1) deleted"), style: .footnote, color: CheinColor.textSecondary)
                        Spacer()
                        Button(action: undo) {
                            L17Text(L17Copy("撤销", "Undo"), style: .footnote, weight: .semibold, color: CheinColor.primaryText)
                                .padding(.horizontal, CheinRadius.s + 2)
                                .frame(minHeight: CheinSpace.sectionTop + 2)
                                .background(CheinColor.primaryFill, in: Capsule())
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L17PressStyle())
                    }
                    .padding(.horizontal, CheinRadius.s + 2)
                    .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.m))
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                L17TdBusyPill(title: L17Copy("发布评价", "Post review"), isComplete: ready, busy: busy, action: submit)
            }
            .padding(L17Metric.inset)
        }
        .cheinHaptic(.selection, trigger: starTaps)
        .cheinHaptic(.light, trigger: undoTick)
    }

    private func add() {
        let next = L17TdVotePhoto(symbol: Self.pool[photos.count % Self.pool.count])
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { photos.append(next) }
    }

    private func remove(_ photo: L17TdVotePhoto) {
        guard let index = photos.firstIndex(of: photo) else { return }
        withAnimation(reduceMotion ? nil : CheinMotion.push) {
            photos.remove(at: index)
            removed = (photo, index)
        }
        let id = photo.id
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
            if removed?.0.id == id {
                withAnimation(reduceMotion ? nil : CheinMotion.glass) { removed = nil }
            }
        }
    }

    private func undo() {
        guard let removed else { return }
        undoTick += 1
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            photos.insert(removed.0, at: min(removed.1, photos.count))
            self.removed = nil
        }
    }

    private func submit() {
        guard ready else {
            session.report(missing)
            return
        }
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            stars = -1
            text = ""
            photos = []
            session.dismissSheets()
            session.report(L17Copy("评价成功", "Review posted"))
        }
    }
}

struct L17TdVotePhoto: Identifiable, Equatable {
    let id = UUID()
    let symbol: String
}

/// proto `.topic-template-tpd-stars button:active{transform:scale(.85)}`.
struct L17TdSquishStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.85 : 1)
            .animation(CheinMotion.pop, value: configuration.isPressed)
    }
}

struct L17PrepSheet: View {
    @Binding var session: L17Session
    @ObservedObject private var store = L17PrepStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
        if CheinFeature.v4Review1219 {
            v4Body
        } else {
            classicBody
        }
    }

    // MARK: v4 (topic.js `prepSheet`, MP `_buildPrep` / `startPrepPlay`)

    private var v4Ready: Bool { !store.closed && !store.refused && !store.starting && store.checks.allSatisfy { $0 } }
    private var v4Missing: CheinCopy {
        if store.closed { return L17Copy("当前未开放", "Not open now") }
        if store.refused { return L17PrepV4.refusedNote }
        if store.starting { return L17Copy("正在检查…", "Checking…") }
        if let index = store.checks.firstIndex(of: false), index < store.items.count { return store.items[index] }
        return L17Copy("请勾选全部准备项", "Check every prep item")
    }

    private var v4Body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L17SheetHeader(title: L17Copy("开局前准备", "Before you start"), isComplete: v4Ready, missing: v4Missing, onConfirm: v4Start) { session.dismissSheet() }
                .padding(.bottom, L17Metric.tight)
            if let window = store.windowText {
                HStack {
                    L17Text(L17Copy("可玩时段", "Hours you can play"), style: .body)
                    Spacer()
                    L17Text(store.closed ? L17Copy("\(window.zh) · 当前未开放", "\(window.en) · not open now") : window,
                            style: .footnote, color: store.closed ? CheinColor.destructive : CheinColor.textSecondary)
                }
                .padding(.vertical, CheinRadius.s)
            }
            ForEach(Array(store.items.enumerated()), id: \.offset) { index, item in
                Rectangle().fill(CheinColor.textPrimary.opacity(0.1)).frame(height: 0.5)
                let on = index < store.checks.count && store.checks[index]
                Button(action: {
                    guard index < store.checks.count else { return }
                    withAnimation(reduceMotion ? nil : CheinMotion.glass) { store.checks[index].toggle() }
                }) {
                    HStack(spacing: CheinRadius.s - 2) {
                        ZStack {
                            Circle().fill(on ? CheinColor.success : CheinColor.ground.opacity(0))
                            Circle().stroke(on ? CheinColor.success : CheinColor.textPrimary.opacity(0.4), lineWidth: 1.5)
                            if on {
                                L17Icon(name: "checkmark", style: .caption, color: CheinColor.textPrimary)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .frame(width: CheinSpace.side + 6, height: CheinSpace.side + 6)
                        L17Text(item, style: .body)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: CheinSpace.cta)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            L17Commit(title: L17Copy("开始游玩", "Start playing"), isComplete: v4Ready, missing: v4Missing, action: v4Start)
                .padding(.top, CheinRadius.s)
            if store.refused {
                L17Text(L17PrepV4.refusedNote, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinRadius.s)
                    .transition(.opacity)
            }
        }
        .padding(L17Metric.inset)
        .cheinHaptic(.warning, trigger: store.refused)
    }

    /// 安全预检 (POST /api/orient/safety/check) before the round; refused → neutral note, stay on the sheet.
    private func v4Start() {
        guard v4Ready else {
            session.report(v4Missing)
            return
        }
        store.starting = true
        Task { @MainActor in
            var outcome: L17LiveSafety = .allowed
            if let id = store.liveTopicID, let provider = L17PrepV4.provider {
                outcome = await provider.l17SafetyCheck(topicID: id)
            } else {
                try? await Task.sleep(nanoseconds: 700_000_000)
                if store.refuseOnStart { outcome = .refused }
            }
            store.starting = false
            switch outcome {
            case .allowed:
                session.dismissSheets()
                session.go(CheinLink.to("play-session"))
            case .refused:
                withAnimation(reduceMotion ? nil : CheinMotion.push) { store.refused = true }
            case .signedOut:
                session.dismissSheets()
                session.go(CheinLink.to("login"))
            case .failed:
                session.report(L17Copy("网络异常，请重试", "Network error. Please try again."))
            }
        }
    }

    private var classicBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            L17SheetHeader(title: L17Copy("开局前准备", "Before you start"), isComplete: ready, missing: missing, onConfirm: start) { session.dismissSheet() }
                .padding(.bottom, L17Metric.tight)
            HStack {
                L17Text(L17Copy("可玩时段", "Hours you can play"), style: .body)
                Spacer()
                L17Text(L17Copy("白天 06:00–20:00", "Daytime 06:00–20:00"), style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(.vertical, CheinRadius.s)
            ForEach(items.indices, id: \.self) { index in
                Rectangle().fill(CheinColor.textPrimary.opacity(0.1)).frame(height: 0.5)
                Button(action: {
                    withAnimation(reduceMotion ? nil : CheinMotion.glass) { store.checks[index].toggle() }
                }) {
                    HStack(spacing: CheinRadius.s - 2) {
                        ZStack {
                            Circle().fill(checks[index] ? CheinColor.success : CheinColor.ground.opacity(0))
                            Circle().stroke(checks[index] ? CheinColor.success : CheinColor.textPrimary.opacity(0.4), lineWidth: 1.5)
                            if checks[index] {
                                L17Icon(name: "checkmark", style: .caption, color: CheinColor.textPrimary)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .frame(width: CheinSpace.side + 6, height: CheinSpace.side + 6)
                        L17Text(items[index], style: .body)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: CheinSpace.cta)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityAddTraits(checks[index] ? .isSelected : [])
            }
            L17Commit(title: L17Copy("开始游玩", "Start playing"), isComplete: ready, missing: missing, action: start)
                .padding(.top, CheinRadius.s)
        }
        .padding(L17Metric.inset)
    }

    private func start() {
        guard ready else {
            session.report(missing)
            return
        }
        session.dismissSheets()
        session.go(CheinLink.to("play-session"))
    }
}

struct L17PhotoSheet: View {
    @Binding var session: L17Session
    @ObservedObject private var store = L17TdPhotoStore.shared
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            L17SheetHeader(title: L17Copy("评价图片", "Review photo"), onClose: { session.dismissSheet() })
            L17TdArt(symbol: "photo", picture: store.symbol)
                .frame(maxWidth: .infinity)
                .frame(height: L17Metric.hero + CheinSpace.rowHeight)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .accessibilityLabel(Text(L17Copy("评价图片", "Review photo").text(lang)))
            CheinButton(L17Copy("关闭", "Close").text(lang), kind: .secondary) { session.dismissSheet() }
        }
        .padding(L17Metric.inset)
    }
}

struct L17LoginHintSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L17SheetHeader(title: L17Copy("登录后解锁", "Log in to unlock"), onClose: { session.dismissSheet() })
            L17Text(L17Copy("登录城瘾，购买后即可查看全部章节", "Log in to Chein. After you buy, every chapter opens"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity)
            CheinButton(L17Copy("登录", "Log in").text(lang)) {
                session.dismissSheets()
                session.go(CheinLink.to("login"))
            }
        }
        .padding(L17Metric.inset)
    }
}

// MARK: - topic-tickets (stacked ticket deck)

struct L17TopicTickets: View {
    @Binding var session: L17Session
    @State private var open = 0
    @State private var retrying = false
    @State private var pulse = false
    @State private var shown = false
    @State private var compactTitle = false
    @State private var narrow = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Live read (`L17TopicsData.l17Topics`, the public `api/topic/list` the old topic list used).
    @State private var livePhase = "loading"

    /// The live provider, only for the normal prototype state (other states stay previews).
    private var provider: L17TopicsData? {
        session.pageState == "normal" ? L17Live.provider : nil
    }

    private var phase: String { provider == nil ? session.pageState : livePhase }

    private func load() async {
        guard let provider else { return }
        if L17LiveCache.topicOrder.isEmpty { livePhase = "loading" }
        switch await provider.l17Topics() {
        case .loaded(let rows):
            var order: [String] = []
            for row in rows { order.append(L17Live.remember(row).id) }
            L17LiveCache.topicOrder = order
            livePhase = order.isEmpty ? "empty" : "normal"
        case .empty:
            L17LiveCache.topicOrder = []
            livePhase = "empty"
        case .failed:
            livePhase = L17LiveCache.topicOrder.isEmpty ? "error" : "normal"
        case .loading:
            break
        }
    }

    private let looks = [L17Copy("城市", "City"), L17Copy("纸本", "On paper"), L17Copy("末世", "Apocalypse"), L17Copy("星尘", "Stardust"), L17Copy("城市", "City"), L17Copy("纸本", "On paper")]

    private var largeText: Bool { typeSize > .large || narrow }
    private var topics: [L17Topic] { L17Data.topics }
    private var closedHeight: CGFloat { CheinHit.minimum + gap }
    private var closedTail: CGFloat { closedHeight + L17Metric.section }
    private var openHeight: CGFloat { CheinSpace.rowHeight * 7 + CheinSpace.titleToContent + 10 }
    private var headerOpen: CGFloat { CheinSpace.rowHeight * 3 + CheinRadius.s - 2 }
    private var gap: CGFloat { 6 }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                L17BackButton()
                Spacer(minLength: L17Metric.tight)
                L17IconButton(name: "magnifyingglass", label: L17Copy("搜索", "Search")) { session.go(CheinLink.to("topic-list")) }
                    .background(.ultraThinMaterial, in: Circle())
            }
            .overlay {
                if compactTitle && !largeText {
                    L17Text(L17Copy("主题", "Themes"), style: .body, weight: .semibold, alignment: .center)
                        .accessibilityAddTraits(.isHeader)
                        .allowsHitTesting(false)
                }
            }
            .padding(.leading, L17Metric.tight)
            .padding(.trailing, L17Metric.inset)
            .frame(minHeight: CheinHit.minimum)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L17Text(L17Copy("主题", "Themes"), style: .largeTitle, weight: .bold)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityHidden(compactTitle && !largeText)
                        .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).maxY <= 0 } action: { compactTitle = $0 }
                        .padding(.horizontal, L17Metric.inset)
                        .padding(.bottom, L17Metric.block - gap)
                    ticketContent
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .l17Chrome($session)
        .task { await load() }
    }

    @ViewBuilder private var ticketContent: some View {
        switch phase {
        case "loading":
            stateBox {
                CheinColor.secondaryFill
                    .frame(maxWidth: L17Metric.poster * 0.66, minHeight: headerOpen, maxHeight: headerOpen)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                    .opacity(pulse ? 0.5 : 1)
                    .onAppear {
                        guard !reduceMotion else { return }
                        withAnimation(CheinMotion.push.speed(0.4).repeatForever(autoreverses: true)) { pulse = true }
                    }
                L17Text(L17Copy("正在取票", "Getting ticket"), style: .subhead, color: CheinColor.textSecondary)
            }
            .padding(.horizontal, L17Metric.inset)
            .accessibilityElement(children: .combine)
        case "error":
            stateBox {
                L17Text(L17Copy("票夹没取到", "Couldn’t get the Tickets wallet"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                smallPill(retrying ? nil : L17Copy("重试", "Try again"), busy: retrying) { retry() }
            }
        case "empty":
            stateBox {
                L17Icon(name: "ticket", style: .title1, color: CheinColor.textSecondary)
                L17Text(L17Copy("这座城市还没有主题", "This city has no themes yet"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                smallPill(L17Copy("换个城市", "Change city"), busy: false) { session.go(CheinLink.to("city-picker")) }
            }
        default:
            deck
                .padding(.horizontal, L17Metric.inset)
                .padding(.top, L17Metric.tight / 2)
                .padding(.bottom, CheinSpace.sectionTop + 10)
        }
    }

    private func stateBox<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: CheinRadius.s + 2) {
            Spacer(minLength: 0)
            content()
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: L17Metric.row * 8 + L17Metric.block)
    }

    private func smallPill(_ title: CheinCopy?, busy: Bool, action: @escaping () -> Void) -> some View {
        Button(action: { if !busy { action() } }) {
            ZStack {
                if busy {
                    ProgressView().tint(CheinColor.textPrimary)
                } else if let title {
                    L17Text(title, style: .subhead, weight: .semibold)
                }
            }
            .padding(.horizontal, CheinSpace.titleToContent - 2)
            .frame(minWidth: CheinSpace.rowHeight + CheinSpace.titleToContent, minHeight: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text((title ?? L17Copy("重试中", "Retrying")).text(lang)))
    }

    private func retry() {
        retrying = true
        if provider != nil {
            Task { @MainActor in
                await load()
                retrying = false
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            retrying = false
            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "normal" }
        }
    }

    private var deck: some View {
        // topic.js tkLayout advances 50 pt for a dense closed ticket, including its gap.
        VStack(spacing: 0) {
            ForEach(Array(topics.enumerated()), id: \.element.id) { index, topic in
                ticket(topic, index: index)
                    .offset(y: shown || reduceMotion ? 0 : CheinSpace.titleToContent * CGFloat(index + 1))
                    .opacity(shown || reduceMotion ? 1 : 0)
                    .zIndex(Double(index + 1))
                    .animation(reduceMotion ? nil : CheinMotion.push.delay(shown ? 0 : Double(index) * 0.04), value: shown)
                if index < topics.count - 1 {
                    Color.clear.frame(height: index == open || topics.count <= 5 || largeText ? gap : 0)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .onGeometryChange(for: Bool.self) { $0.size.width < L17Metric.row * 5 + L17Metric.block } action: { narrow = $0 }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: CheinRadius.card, topTrailingRadius: CheinRadius.card, style: .continuous))
        .animation(reduceMotion ? nil : CheinMotion.push, value: open)
        .onAppear {
            open = min(open, max(topics.count - 1, 0))
            shown = true
        }
        .accessibilityElement(children: .contain)
    }

    private func ticket(_ topic: L17Topic, index: Int) -> some View {
        let on = open == index
        let folded = index == topics.count - 1 && !largeText ? closedTail : closedHeight
        let look = looks[index % looks.count]
        return VStack(alignment: .leading, spacing: 0) {
            Button(action: { open = index }) {
                VStack(alignment: .leading, spacing: 0) {
                    if on && provider == nil {
                        Text(String(format: "No.%03d", index + 1))
                            .font(.chein(.caption, weight: .semibold))
                            .fontDesign(.monospaced)
                            .foregroundStyle(CheinColor.textSecondary)
                            .padding(.leading, CheinRadius.s + 2)
                            .padding(.top, CheinRadius.s - 2)
                        Spacer(minLength: L17Metric.tight)
                    }
                    let labels = largeText ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(alignment: .bottom, spacing: L17Metric.tight))
                    labels {
                        Text(topic.title.text(lang))
                            .font(.chein(on ? .title1 : .title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(largeText ? nil : 1)
                            .minimumScaleFactor(largeText ? 1 : 0.65)
                            .padding(.bottom, on ? 5 : 0)
                        if !largeText { Spacer(minLength: 0) }
                        let tag = provider != nil ? topic.type : look
                        L17Text(L17Copy("\(topic.city.zh) · \(tag.zh)", "\(topic.city.en) · \(tag.en)"), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                            .fixedSize(horizontal: !largeText, vertical: true)
                            .padding(.bottom, 3)
                    }
                    .padding(.horizontal, CheinRadius.s + 2)
                    .padding(.bottom, CheinRadius.s - 1)
                }
                .frame(height: on && !largeText ? headerOpen : nil)
                .frame(maxWidth: .infinity, minHeight: closedHeight, alignment: .bottomLeading)
                .background {
                    // The title and address sit on this art, open or folded: no placeholder glyph under them.
                    L17TdArt(symbol: topic.symbol, picture: topic.cover, showsSymbol: false)
                    LinearGradient(colors: [CheinColor.ground.opacity(0.15), CheinColor.ground.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                }
                .clipped()
                .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("打开主题 \(topic.title.zh)", "Open theme \(topic.title.en)").text(lang)))
            .accessibilityAddTraits(on ? .isSelected : [])
            if on {
                ticketBody(topic, index: index, look: look)
            } else if folded > closedHeight {
                L17Text(topic.subtitle, style: .subhead, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s + 2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: folded - closedHeight, alignment: .top)
                    .clipped()
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: on ? openHeight : folded, alignment: .top)
        .background(CheinColor.surface)
        .clipShape(UnevenRoundedRectangle(
            topLeadingRadius: CheinRadius.card, bottomLeadingRadius: on ? CheinRadius.card : 0,
            bottomTrailingRadius: on ? CheinRadius.card : 0, topTrailingRadius: CheinRadius.card, style: .continuous
        ))
        .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinSpace.side + 4, y: -6)
    }

    private func ticketBody(_ topic: L17Topic, index: Int, look: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L17Text(topic.subtitle, style: .subhead, color: CheinColor.textSecondary)
            let metrics = largeText ? AnyLayout(VStackLayout(alignment: .leading, spacing: L17Metric.tight)) : AnyLayout(HStackLayout(spacing: CheinSpace.sectionTop))
            metrics {
                metric("\(topic.hours * 60)", L17Copy("分钟", "min"))
                // Distance, chapter count and look are index-made samples; live rows show their real stop count.
                if provider != nil {
                    metric("\(topic.nodes)", L17Copy("站", "stops"))
                } else {
                    metric(String(format: "%.1f", 2 + Double(index) * 0.4), L17Copy("公里", "km"))
                    metric("\(3 + (index % 3))", L17Copy("章", "chapters"))
                    metric(look.text(lang), L17Copy("外观", "Appearance"))
                }
            }
            .padding(.top, CheinRadius.s + 2)
            .padding(.horizontal, 6)
            ZStack {
                L17TdDash(vertical: false)
                    .stroke(CheinColor.textPrimary.opacity(0.18), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .frame(height: 2)
                HStack {
                    Circle().fill(CheinColor.ground).frame(width: CheinSpace.side + 4, height: CheinSpace.side + 4).offset(x: -(CheinSpace.side + L17Metric.tight / 2) / 2)
                    Spacer()
                    Circle().fill(CheinColor.ground).frame(width: CheinSpace.side + 4, height: CheinSpace.side + 4).offset(x: (CheinSpace.side + L17Metric.tight / 2) / 2)
                }
            }
            .frame(height: L17Metric.tight / 4)
            .padding(.horizontal, -CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent - 2)
            .padding(.bottom, CheinSpace.side + 2)
            .accessibilityHidden(true)
            let stub = largeText ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            stub {
                VStack(alignment: .leading, spacing: 2) {
                    if topic.sold > 0 {
                        L17Text(L17Copy("● \(topic.sold) 人已报名", "● \(topic.sold) signed up"), style: .caption, weight: .semibold, color: CheinColor.success)
                    }
                    L17Text(L17Copy("一条步行路线 · \(topic.city.zh)", "A walking route · \(topic.city.en)"), style: .caption, color: CheinColor.textTertiary)
                }
                if !largeText { Spacer(minLength: L17Metric.tight) }
                Button(action: {
                    L17Handoff.topicID = topic.id
                    session.go(CheinLink.to("topic-detail"), params: ["id": topic.id])
                }) {
                    L17Text(L17Copy("选择", "Select"), style: .subhead, weight: .bold, color: CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.titleToContent + 4)
                        .frame(minHeight: CheinHit.minimum + 2)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L17TdPressStyle())
                .accessibilityLabel(Text(L17Copy("选择 \(topic.title.zh)", "Select \(topic.title.en)").text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s + 2)
    }

    private func metric(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.chein(.title3, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            L17Text(label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
        }
        .accessibilityElement(children: .combine)
    }
}

/// proto `.go:active{transform:scale(.96)}`.
struct L17TdPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

// MARK: - run history + text size (zz-opt.js tto-history / tto-textsize)

struct L17RunHistorySheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private let runs: [(CheinCopy, CheinCopy, String)] = [
        (L17Copy("12月6日 19:40", "Dec 6, 19:40"), L17Copy("通关 · 第 12 名 · 6/6 站 · 3.4 公里 · 186 分钟", "Cleared · 12th · 6/6 stops · 3.4 km · 186 min"), "medal"),
        (L17Copy("11月22日 14:05", "Nov 22, 14:05"), L17Copy("中途结束 · 第 2 章 · 4/6 站 · 2.1 公里 · 142 分钟", "Stopped midway · chapter 2 · 4/6 stops · 2.1 km · 142 min"), "clock")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s - 2) {
                L17SheetHeader(title: L17Copy("游玩记录", "Run history"), onClose: { session.dismissSheet() })
                    .padding(.bottom, 4)
                ForEach(runs.indices, id: \.self) { index in
                    let run = runs[index]
                    Button(action: {
                        session.dismissSheets()
                        // zz-opt.js tto-history: read-only run report { readonly: 1, run: i }.
                        session.go(CheinLink.to("journey-report"), params: ["readonly": "1", "run": "\(index)"])
                    }) {
                        HStack(spacing: CheinRadius.s) {
                            L17Icon(name: run.2)
                                .frame(width: CheinSpace.sectionTop + 4, height: CheinSpace.sectionTop + 4)
                                .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.xs))
                            VStack(alignment: .leading, spacing: 2) {
                                L17Text(run.0, style: .subhead, weight: .semibold)
                                L17Text(run.1, style: .footnote, color: CheinColor.textTertiary)
                            }
                            Spacer(minLength: L17Metric.tight)
                            L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
                        }
                        .padding(.horizontal, CheinRadius.s + 2)
                        .padding(.vertical, CheinRadius.s + 1)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta + 4, alignment: .leading)
                        .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.m))
                        .overlay(CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(run.0.text(lang) + "，" + run.1.text(lang) + "，" + L17Copy("查看战报", "View the report").text(lang)))
                }
                L17Text(L17Copy("战报只读，记录不会因为重玩而被覆盖。", "The report is read-only. A replay does not overwrite the record."), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinRadius.s - 2)
            }
            .padding(L17Metric.inset)
        }
    }
}

struct L17TextSizeSheet: View {
    @Binding var session: L17Session
    @ObservedObject private var reading = L17Reading.shared
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let steps = [L17Copy("标准", "Standard"), L17Copy("大", "Large"), L17Copy("特大", "Extra large")]

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L17SheetHeader(title: L17Copy("文字大小", "Text size"), onClose: { session.dismissSheet() })
            HStack(spacing: L17Metric.tight) {
                ForEach(steps.indices, id: \.self) { index in
                    let on = reading.step == index
                    Button(action: {
                        guard !on else { return }
                        withAnimation(reduceMotion ? nil : CheinMotion.push) { reading.step = index }
                        session.report(L17Copy("文字大小已调整", "Text size updated"))
                    }) {
                        L17Text(steps[index], style: .subhead, weight: .semibold, color: on ? CheinColor.primaryText : CheinColor.textPrimary, alignment: .center)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            L17Text(L17Copy("只影响主题和模板页面；系统的「更大字体」会在 App 里自动生效。", "This only changes theme and template pages. The system’s larger text still applies across the app."), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.top, L17Metric.tight)
            Spacer(minLength: 0)
        }
        .padding(L17Metric.inset)
        .environment(\.dynamicTypeSize, reading.size)
    }
}

// MARK: - character pop-up (native.js openChar)

struct L17CharacterCard: View {
    let character: L17Character
    let onClose: () -> Void
    let onRoute: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinSheetHost(kind: .medium, onClose: onClose) {
            ScrollView { card }
                .background(CheinColor.surface)
                .accessibilityLabel(Text(character.name.text(lang)))
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topTrailing) {
                L17TdArt(symbol: character.symbol, picture: character.face)
                    .frame(height: CheinSpace.rowHeight * 3 + CheinHit.minimum)
                    .overlay {
                        LinearGradient(colors: [CheinColor.surface.opacity(0), CheinColor.surface.opacity(0.95)], startPoint: UnitPoint(x: 0.5, y: 0.45), endPoint: .bottom)
                    }
                CheinRoundButton(systemName: "xmark", label: L17Copy("关闭", "Close").text(lang), action: { close(nil) })
                    .padding(CheinRadius.s)
            }
            VStack(alignment: .leading, spacing: 0) {
                L17Text(character.role, style: .caption, weight: .semibold, color: CheinColor.accent)
                    .padding(.horizontal, CheinRadius.xs + 1)
                    .padding(.vertical, 3)
                    .background(CheinColor.accent.opacity(0.22), in: CheinRadius.continuous(CheinRadius.xs))
                L17Text(character.name, style: .title2, weight: .bold)
                    .padding(.top, L17Metric.tight)
                L17Text(character.identity, style: .footnote, color: CheinColor.textSecondary)
                    .padding(.top, 2)
                L17Text(character.story, style: .subhead)
                    .lineSpacing(3)
                    .padding(.top, CheinRadius.s + 2)
                L17Text(character.quote, style: .subhead, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinRadius.s + 2)
                    .padding(.vertical, CheinRadius.s)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.textPrimary.opacity(0.07))
                    .overlay(alignment: .leading) {
                        CheinColor.accent.frame(width: 3)
                    }
                .clipShape(CheinRadius.continuous(CheinRadius.s))
                .padding(.top, CheinRadius.s + 2)
                L17Flow(spacing: 6) {
                    ForEach(character.chapters, id: \.zh) { chapter in
                        L17Text(L17Copy("出场 · \(chapter.zh)", "Appears · \(chapter.en)"), style: .caption, weight: .medium)
                            .padding(.horizontal, CheinRadius.s - 2)
                            .padding(.vertical, 4)
                            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    }
                }
                .padding(.top, CheinRadius.s + 2)
                HStack(spacing: CheinRadius.s - 2) {
                    CheinButton(L17Copy("关闭", "Close").text(lang), kind: .secondary) { close(nil) }
                    CheinButton(L17Copy("看他的路线", "See his route").text(lang)) { close(onRoute) }
                }
                .padding(.top, CheinSpace.side + 2)
            }
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.bottom, CheinSpace.side + 4)
            .padding(.top, -CheinSpace.titleToContent * 2 + 2)
        }
    }

    private func close(_ then: (() -> Void)?) {
        if let then { then() } else { onClose() }
    }
}
