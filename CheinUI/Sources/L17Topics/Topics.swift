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
    /// The topic page's prep state (topic.js `S.prepMode`): `prep-night` closes the play window, `prep-refused`
    /// makes the safety pre-check refuse the start.
    @Published var mode: String?
    /// topic.js `S.prepRefused`: the pre-check said no; the sheet keeps its note and the start stays off.
    @Published var refused = false
    private var seeded: String?
    var openCount: Int { checks.filter { !$0 }.count }
    var ready: Bool { checks.allSatisfy { $0 } }
    var closed: Bool { mode == "prep-night" }

    /// topic.js `render`: ticks are re-seeded only when the page state changes (done / refused all ticked, a bought
    /// ticket one of three), so ticks made in the sheet survive a re-render.
    func seed(for state: String, mode next: String?) {
        mode = next
        guard seeded != state else { return }
        seeded = state
        refused = false
        switch state {
        case "prep-done", "prep-refused": checks = [true, true, true]
        case "applied", "club-session": checks = [true, false, false]
        default: checks = [false, false, false]
        }
    }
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
    static func departNotes(for topic: L17Topic, hidesPrices: Bool = false) -> [CheinCopy] {
        let cart = L17Cart(topicID: topic.id)
        let prices: [CheinCopy] = hidesPrices || !CheinRoutePrice.shows(topic.price) ? [] : topic.price == 0 ? [L17Copy("请在场次页查看票种", "See session options for tickets")] : [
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

/// The app's self-play sign-up for one topic, shown in its own sheet.
struct L17SelfPlayPage: Identifiable {
    let id: Int
    let page: AnyView
}

struct L17TopicDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var reading = L17Reading.shared
    @ObservedObject private var prep = L17PrepStore.shared
    @ObservedObject private var livePrep = L17PrepLive.shared
    @Environment(\.cheinPushedPage) private var pushed
    @State private var tab = 0
    @State private var openChapters: Set<String> = []
    @State private var revealed: Set<String> = []
    @State private var reviewPhase = 0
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
    @State private var railIn = false
    @State private var selfPlay: L17SelfPlayPage?
    @State private var selfPlayRefusal: CheinCopy?
    /// Bumped when a 免费开玩 tap finds the flow closed (signed in after the signed-out sale check), so the dock reads
    /// `l17SelfPlayOpens` again and shows 查看场次 or 暂无场次.
    @State private var selfPlayChecks = 0
    // US: start without a form, or the pass that opens the route (TopicStart.swift).
    @State private var startRunning = false
    /// The sign-up just closed and the route is read again: until then the button waits, never offers 免费开玩 (QA-488).
    @State private var signUpReread = false
    @State private var startFailed = false
    @State private var startedCount = 0
    @State private var showsPass = false
    /// Counts route reads: the offer belongs to the last one.
    @State private var routeReads = 0
    @StateObject private var runs = L17RunStore()
    // Live 评价 and stop places (TopicReviews.swift, TopicStopMap.swift).
    @StateObject private var liveReviews = L17ReviewStore()
    @State private var reviewSheet: L17ReviewComposeRequest?
    @State private var stopPlace: L17LiveStopPlace?
    /// A partner shop's page, opened from 合作伙伴.
    @State private var shopPage: L17TopicShopPage?
    @Environment(\.cheinMe) private var me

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
    @State private var countedOpen = false

    /// The states an opener may ask for on a server topic. QA-371: a club meetup opens the same live topic, so it reads too.
    private static let liveStates: Set<String> = ["normal", "route", "club-session", "club-ended"]

    /// True for a server topic while a provider is registered (prototype preview states keep the samples).
    private var liveMode: Bool {
        L17Live.isLive && L17Live.serverID(topicID) != nil && Self.liveStates.contains(session.pageState)
    }

    /// topic.js `topicOf(params)`: the tapped topic, else t1.
    private var topic: L17Topic { L17Data.topic(topicID) }
    private var state: String {
        if liveMode {
            guard livePhase == "normal" else { return livePhase }
            // Only the read says whether this viewer is signed up. `club-session` alone must not show a bought ticket.
            return L17LiveCache.topicStates[topicID] ?? (session.pageState == "route" ? "route" : "normal")
        }
        // With a live provider, a sample id (or the t1 fallback) must not render the sample topic as real content.
        if L17Live.isLive && Self.liveStates.contains(session.pageState) { return "missing-param" }
        return topic.id == topicID ? session.pageState : "missing-param"
    }

    /// True when the server answered; a failed read over a shown topic keeps it on screen.
    @discardableResult
    private func loadLive() async -> Bool {
        guard liveMode, let id = L17Live.serverID(topicID), let provider = L17Live.provider else { return false }
        defer { routeReads += 1 }
        if L17LiveCache.topics[topicID] == nil || L17LiveCache.chapters[topicID] == nil { livePhase = "loading" }
        switch await provider.l17Topic(id: id) {
        case .loaded(let value):
            L17Live.remember(value, detail: true)
            L17LiveCache.chaptersKey = topicID
            livePhase = "normal"
            if !countedOpen { countedOpen = true; CheinUsage.data?.topicOpened(id: id) }
            return true
        case .empty:
            livePhase = "missing-param"
            return true
        case .failed:
            livePhase = L17LiveCache.topics[topicID] == nil ? "error" : "normal"
            return false
        case .loading:
            return false
        }
    }
    private var blocked: Bool { state == "sold-out" || state == "ended" }
    /// topic.js `PREP_ST`: a bought ticket whose 开局前准备 row is in one of its preview states.
    private var prepMode: String? {
        ["prep-done", "prep-night", "prep-loading", "prep-error", "prep-refused"].contains(state) ? state : nil
    }
    /// zz-bets-clubs/event.js: a member reached from a club meetup (`club-session` on the bought ticket,
    /// `club-ended` on the topic as it is). L08 picks the state from the meetup's live status.
    private var clubMode: String? {
        ["club-session", "club-ended"].contains(state) ? state : nil
    }
    /// A bought ticket: `applied`, one of the prep previews on top of it, or a club meetup the member goes to.
    private var applied: Bool { state == "applied" || prepMode != nil || state == "club-session" }
    /// A live topic read while the provider reports no account: topic.js `signed-out` (login banner, buy / save /
    /// vote ask to log in, no journey strip) on top of the live state, so `route` keeps its tab jump.
    private var liveSignedOut: Bool {
        guard liveMode, livePhase == "normal", let provider = L17Live.provider else { return false }
        return !provider.l17SignedIn && !applied
    }
    private var signedOut: Bool { state == "signed-out" || liveSignedOut }
    private var showsJourney: Bool { signedOut || startSample != nil || ["normal", "route", "club-ended"].contains(state) || applied }
    private var saved: Bool { session.favorited.contains(topic.id) }

    var body: some View {
        Group {
            switch state {
            case "loading":
                loadingView
            case "error":
                VStack(spacing: 0) {
                    L17ErrorState(title: L17Copy("主题没能打开", "Couldn’t open this theme")) {
                        if liveMode { Task { await loadLive() } }
                        else { withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "normal" } }
                    }
                    Spacer(minLength: 0)
                }
            case "missing-param":
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    missingView
                    Spacer(minLength: 0)
                }
            default:
                content
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground.ignoresSafeArea())
        // proto r2 shell states (loading / error / missing-param): no title in the bar (12-21 pairs).
        .navigationTitle(["loading", "error", "missing-param"].contains(state) ? "" : topic.title.text(lang))
        .l17InlineTitle()
        .toolbar { toolbarItems }
        .l17NavEdge(navEdge)
        .l17HidesTabBar()
        .onAppear {
            prep.seed(for: state, mode: prepMode)
            session.cart.topicID = topicID
            // Chapters shown are this topic's live chapters (or the samples).
            L17LiveCache.chaptersKey = liveMode ? topicID : nil
        }
        .task { await loadLive() }
        .task(id: routeReads) { await readRuns() }
        .task(id: prepKey) { await readPrep() }
        // The name only: the shell reloads the avatar at every return to the app.
        .onChange(of: me?.nickname) {
            runs.clear()
            Task { await readRuns() }
        }
        #if DEBUG
        .task { if session.pageState.hasPrefix("link-"), !L17Live.isLive { session.present(.checkout) } }
        #endif
        .onChange(of: state) { _, next in prep.seed(for: next, mode: prepMode) }
        .sheet(item: $selfPlay, onDismiss: { rereadAfterSignUp() }) { $0.page }
        .modifier(L17TopicReviewSheets(request: $reviewSheet, account: L17Live.provider?.l17AccountKey,
                                       onPosted: { session.report(L17Copy("评价已发布", "Review posted"), haptic: .success); rereadReviews() },
                                       onUnconfirmed: { rereadReviews() }, onSignIn: { reviewSheet = nil; session.go(CheinLink.to("login")) }))
        .sheet(item: $stopPlace) { L17StopMapSheet(place: $0).environment(\.cheinLang, lang) }
        .alert(selfPlayRefusal?.text(lang) ?? "", isPresented: Binding(get: { selfPlayRefusal != nil }, set: { if !$0 { selfPlayRefusal = nil } })) {
            Button(L17Copy("知道了", "Got it").text(lang), role: .cancel) {}
        }
        .onChange(of: session.menuTick) { _, _ in
            let pick = session.menuPick
            guard Self.opensPopup.contains(pick ?? "") else { return handleMenu(pick) }
            // The menu is still closing: a pop-up opened now is dropped, or closed together with it (QA-386).
            Task { @MainActor in
                await CheinSystemPopupGate.closed()
                handleMenu(pick)
            }
        }
        .modifier(L17StartRouting(offer: startOffer, passHeld: passHeld, started: startedCount, showsPass: $showsPass,
                                  startFailed: $startFailed, readAgain: { Task { await loadLive() } }))
        .l17Chrome($session)
        .environment(\.l17Runs, liveMode ? runs : nil)
        .environment(\.dynamicTypeSize, max(typeSize, reading.size))
    }

    private func rereadReviews() {
        guard let id = L17Live.serverID(topicID), let data = L17ReviewRules.provider else { return }
        Task { await liveReviews.read(topicID: id, account: L17Live.provider?.l17AccountKey, from: data) }
    }

    // MARK: start (US)

    private var startSample: L17StartSample? { L17Live.isLive ? nil : L17StartSample(rawValue: session.pageState) }

    private var startOffer: L17StartOffer {
        if let startSample { return startSample.offer }
        _ = routeReads
        guard liveMode, livePhase == "normal", !applied, let id = L17Live.serverID(topicID) else { return .unchanged }
        return L17Live.provider?.l17StartOffer(topicID: id) ?? .unchanged
    }

    private var passIncluded: Bool {
        if let startSample { return startSample.passIncluded }
        _ = routeReads
        guard liveMode, livePhase == "normal", !applied, let id = L17Live.serverID(topicID) else { return false }
        return L17Live.provider?.l17PassIncluded(topicID: id) ?? false
    }

    private var passHeld: Bool { liveMode && L17Live.provider?.l17PassHeld == true }

    private var startDidFail: Bool { startOffer == .start && !startRunning && (startFailed || startSample == .failed) }

    private func rereadAfterSignUp() {
        guard !signUpReread else { return }
        signUpReread = true
        Task { @MainActor in
            await loadLive()
            signUpReread = false
        }
    }

    private var startFace: L17StartFace? {
        if signUpReread, !applied { return .updating }
        return L17StartFace.of(startOffer, running: startRunning || startSample == .running, failed: startDidFail)
    }

    private func startRoute() {
        guard !startRunning, startSample != .running else { return }
        guard liveMode, let id = L17Live.serverID(topicID), let provider = L17Live.provider else {
            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "applied" }
            startedCount += 1
            return
        }
        startRunning = true
        startFailed = false
        Task { @MainActor in
            let outcome = await provider.l17Start(topicID: id)
            switch outcome {
            case .opened:
                startedCount += 1
                if let page = provider.l17StartedPage(topicID: id) { selfPlay = L17SelfPlayPage(id: id, page: page) }
                else { await loadLive() }
            case .refresh, .failed:
                // The route may have closed, filled up or changed its offer meanwhile: show what it is now.
                await loadLive()
                if startOffer == .start { showStartFailed() }
            case .signIn:
                session.go(CheinLink.to("login"))
            case .ignored:
                break
            }
            startRunning = false
        }
    }

    private func showStartFailed() {
        startFailed = true
        AccessibilityNotification.Announcement(L17StartCopy.failed.text(lang)).post()
    }

    // MARK: states

    private var loadingView: some View {
        // `R.skeleton('detail')`: hero, title bar, line and a three-row card.
        VStack(spacing: 0) {
            L17R2Skeleton(kind: .detail)
            Spacer(minLength: 0)
        }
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

    /// System toolbar row: the lane back (a pushed page has the system back) leading, ··· trailing, and the inline
    /// title once the serif hero title has scrolled under the bar. Items that would be empty are left out, so iOS 26
    /// draws no empty glass circle.
    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        if !pushed {
            ToolbarItem(placement: .l17Lead) { L17BackButton() }
        }
        if showsContent {
            ToolbarItem(placement: .principal) {
                Text(topic.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .opacity(state == "route" || solidNav ? 1 : 0)
                    .animation(reduceMotion ? nil : CheinMotion.glass, value: solidNav)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityHidden(!(state == "route" || solidNav))
            }
            ToolbarItem(placement: .l17Trail) {
                L17IconButton(name: "ellipsis", label: L17Copy("更多", "More"), action: openMore)
                    .cheinMenuSource()
            }
        }
    }

    /// The second line of 游玩记录; nil leaves the row and its menu item out (signed out, or no ended run yet).
    private var runSummary: CheinCopy? {
        guard liveMode else { return L17Live.isLive ? nil : L17Copy("2 次 · 最近通关", "2 runs · cleared last time") }
        guard !signedOut, let last = runs.runs.first else { return nil }
        return L17RunText.subtitle(count: runs.runs.count, more: runs.next != nil, last: last)
    }

    private func readRuns() async {
        guard liveMode, livePhase == "normal", let id = L17Live.serverID(topicID), let provider = L17Live.provider else { return }
        await runs.read(topicID: id, from: provider)
    }

    private var showsContent: Bool { !["loading", "error", "missing-param"].contains(state) }

    /// The page's own text size (the reading size only enlarges the system one) is an accessibility size.
    private var largeType: Bool { max(typeSize, reading.size).isAccessibilitySize }

    private func openMore() {
        var items = [
            L17MenuItem(id: "tdt-share", title: L17Copy("分享", "Share")),
            L17MenuItem(id: "tdt-poster", title: L17Copy("生成海报", "Make a poster"))
        ]
        if runSummary != nil { items.append(L17MenuItem(id: "tdt-history", title: L17Copy("游玩记录", "Run history"))) }
        items += [
            L17MenuItem(id: "tdt-text", title: L17Copy("文字大小", "Text size"))
        ]
        // Live: roam-map shows the city map, not this route, so 查看路线地图 is left out.
        if !liveMode { items.append(L17MenuItem(id: "tdt-map", title: L17Copy("查看路线地图", "View the route map"))) }
        if reportOpen { items.append(L17MenuItem(id: "tdt-report", title: L17Copy("举报", "Report"), destructive: true)) }
        session.present(.menu(L17Menu(id: "tdt-more", title: nil, items: items)))
    }

    /// The ⋯ rows that open another menu or a sheet.
    private static let opensPopup: Set<String> = ["tdt-share", "tdt-poster", "tdt-history", "tdt-text", "tdt-report"]

    private func handleMenu(_ pick: String?) {
        switch pick {
        case "tdt-share": session.present(.share(shareText, friend: friendRequest))
        case "tdt-poster": openPoster()
        case "tdt-history": session.presentFace(.history)
        case "tdt-text": session.presentFace(.textSize)
        case "tdt-map": session.go(CheinLink.to("roam-map"))
        case "tdt-report": session.present(.menu(reportMenu(page: false)))
        case "tdt-report-false", "tdt-report-illegal", "tdt-report-rights":
            if liveMode { return reportTopic(Self.reportReasons[pick ?? ""] ?? "其他") }
            session.report(L17Copy("举报已提交，我们会尽快处理", "Report submitted. We'll handle it soon"))
        case "tdt-review-spam", "tdt-review-false", "tdt-review-abuse", "tdt-review-other":
            if liveMode { return reportLiveReview(pick ?? "") }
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

    /// 举报评价 on a live review (`CheinSafety` `.review`); one at a time, our own words for the answer.
    private func reportLiveReview(_ pick: String) {
        guard let reason = L17ReviewRules.reportReason(pick) else { return }
        Task { @MainActor in
            guard let result = await liveReviews.report(reason: reason) else { return }
            if result == .signedOut { return session.go(CheinLink.to("login")) }
            session.report(L17ReviewRules.reportLine(result))
        }
    }

    /// 举报 is drawn only where it sends: a sample, or a live topic with the app's report writer.
    private var reportOpen: Bool { !liveMode || (L17Live.serverID(topicID) != nil && CheinSafety.data != nil) }

    /// `api/topic/report` with the picked reason; the server answers "already reported" itself.
    private func reportTopic(_ reason: String) {
        guard let id = L17Live.serverID(topicID), let safety = CheinSafety.data else { return }
        Task { @MainActor in
            let result: CheinSafetyResult = await safety.report(.topic(id: id), reason: reason, note: "")
            if result == .signedOut { return session.go(CheinLink.to("login")) }
            session.report(L17TdReportText.of(result))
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

    /// What 发给朋友 sends: the live theme with its server id; nil for a sample theme.
    private var friendRequest: CheinSendToChatRequest? {
        guard liveMode, let id = L17Live.serverID(topicID) else { return nil }
        return L17SendToChat.request(serverID: id, title: topic.title.text(lang), line: topicLine.text(lang), picture: topic.cover)
    }

    private var posterLine: CheinCopy {
        guard liveMode else { return L17Copy("上海 · 城市定向 · 3 章", "Shanghai · City orienteering · 3 chapters") }
        return topicLine
    }

    /// 「城市 · 类型 · N 章」; a topic without chapters leaves the count out.
    private var topicLine: CheinCopy {
        let count = L17Data.chapters.count
        guard count > 0 else { return L17Copy("\(topic.city.zh) · \(topic.type.zh)", "\(topic.city.en) · \(topic.type.en)") }
        return L17Copy("\(topic.city.zh) · \(topic.type.zh) · \(count) 章", "\(topic.city.en) · \(topic.type.en) · \(count) \(count == 1 ? "chapter" : "chapters")")
    }

    /// A live topic whose route has no chapters yet.
    @ViewBuilder private var noChapters: some View {
        if L17Data.chapters.isEmpty {
            L17Text(L17Copy("路线准备中", "Route coming soon"), style: .footnote, color: CheinColor.textSecondary)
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
            let viewport = max(outer.size.height, CheinSpace.rowHeight * 8)
            // topic.js places the tabs 300 pt from the screen top; the top safe area already holds the toolbar row.
            let lead = max(0, min(viewport / 2, CheinTopic.routeTop - outer.safeAreaInsets.top))
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // The stamp starts directly under the toolbar row (ref topic-detail.png).
                        hero
                            .padding(.top, 8)
                        statusLine
                        bigStats
                        clubBlock
                        stopSeals
                        ZStack(alignment: .bottom) {
                            if showsJourney { journey.padding(.bottom, 30) } else { Color.clear.frame(height: 30) }
                            if state == "route" {
                                // Reaches up over the rows above without taking height: a short 我的旅程 kept a gap here.
                                Color.clear
                                    .frame(height: lead)
                                    .id("route-start")
                                    .frame(height: 0, alignment: .bottom)
                                    .allowsHitTesting(false)
                            }
                        }
                        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                            Section {
                                pane
                                    .id(tab)
                                    .transition(.opacity)
                                    .padding(.bottom, CheinSpace.rowHeight)
                            } header: {
                                // `.r2a-segw`: 30 pt below the journey list, the filled segmented strip.
                                L17TdSegment(titles: [L17Copy("详情", "Details"), L17Copy("剧情", "Story"), L17Copy("路线", "Route")], selection: tabBinding)
                                    .padding(.horizontal, CheinPaperMetric.side)
                                    .padding(.top, 6)
                                    .padding(.bottom, 2)
                                    .background(CheinPaper.ground)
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
                // On the page's own scroll view: the chapter card, the overlays and the dock do not inherit the pull.
                .refreshable {
                    if liveMode, !(await loadLive()), !Task.isCancelled { session.report(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")) }
                }
                .onPreferenceChange(L17TdScrollKey.self) { y in
                    // The inline title arrives once the serif hero title has scrolled under the bar.
                    let next = -y > 340
                    if next != solidNav { solidNav = next }
                    let edge = -y > CheinSpace.rowHeight
                    if edge != navEdge { navEdge = edge }
                }
                .onPreferenceChange(L17TdFrameKey.self) { frameBox.frames = $0 }
                .l17BottomBar(overlapping: 10) { dock }
            }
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
            // A chapter a refresh took away shows no card.
            if let flip, let index = L17Data.chapters.firstIndex(where: { $0.id == flip.chapterID }) {
                // Live: play-session reads a real play only with `topicId`, and only a ticket holder has one to play.
                L17TdChapterFlip(index: index, source: flip.rect, onClose: { self.flip = nil },
                                 onStart: chapterPlay.map { params -> () -> Void in { session.go(CheinLink.to("play-session"), params: params) } })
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
                    onShareTo: { session.present(.share(shareText, friend: friendRequest)) },
                    onPost: { session.go(CheinLink.to("post-compose")) },
                    onSaved: { saved in
                        if liveMode, let id = L17Live.serverID(topicID) { CheinUsage.data?.topicPosterSaved(id: id, saved: saved) }
                        session.report(saved ? CheinPhotoSave.saved : CheinPhotoSave.denied)
                    }
                )
            }
        }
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

    /// A live topic whose 收藏 reaches the server; nil hides the heart.
    private var liveFavID: Int? {
        guard liveMode, let id = L17Live.serverID(topicID), L17TopicActions.provider?.l17FavoriteOffered(topicID: id) == true else { return nil }
        return id
    }
    /// A live topic whose open teams can be read; nil hides 组队.
    private var liveTeamsID: Int? {
        guard liveMode, let id = L17Live.serverID(topicID), L17TopicActions.provider?.l17TeamsOffered(topicID: id) == true else { return nil }
        return id
    }

    /// A live server topic is not for sale (v1 takes no payment). Previews keep the prototype price.
    private var sells: Bool { !liveMode || topic.price == 0 }

    private var liveOffer: L17LiveOffer {
        _ = selfPlayChecks
        let id = L17Live.serverID(topicID)
        return L17LiveOffer.of(
            freeSelfPlay: liveMode && L17Live.offersFreeSelfPlay(topicID),
            selfPlayOpens: id.map { L17Live.provider?.l17SelfPlayOpens(topicID: $0) == true } ?? false,
            hasSessions: liveHasSessions
        )
    }

    private var freeSelfPlay: Bool { liveMode && liveOffer == .selfPlay }

    /// 开始这一章: previews push the sample play; live only with a ticket, carrying the topic's id.
    private var chapterPlay: [String: String]? {
        if liveMode && !applied { return nil }
        return L17PlayLink.params(topicLaneID: topicID)
    }

    private var liveHasSessions: Bool { !(L17LiveCache.tickets[topicID] ?? []).isEmpty }

    /// A live topic with neither open self-play nor a session: the button is off (`L17LiveOffer.none`).
    private var liveOfferOff: Bool {
        liveMode && !applied && startOffer == .unchanged && !["sold-out", "ended", "offline"].contains(state) && liveOffer == .none
    }

    private func openSelfPlay() {
        if signedOut {
            session.go(CheinLink.to("login"))
            return
        }
        guard let id = L17Live.serverID(topicID), let page = L17Live.provider?.l17SelfPlayPage(topicID: id) else {
            if let id = L17Live.serverID(topicID), let refusal = L17Live.provider?.l17SelfPlayRefusal(topicID: id) {
                selfPlayRefusal = refusal
                return
            }
            // Closed after all (e.g. this account's role or approval, known only signed in): no 暂未开放 message, the
            // dock is read again and offers what is there (查看场次, or 暂无场次 off), and sessions open if there are some.
            selfPlayChecks += 1
            if liveHasSessions { session.present(.sessionPick) }
            return
        }
        selfPlay = L17SelfPlayPage(id: id, page: page)
    }

    /// A bought sample ticket docks 开始游玩 with the 票夹 glass button (zzz-r2-1219f-a.js `cta`); a live signup
    /// keeps 去票夹, since the live contract carries no prep or run start.
    private var startsPlay: Bool { applied && !liveMode }

    /// `R.btn` icons: ▶ on 开始游玩, a bell on 加场时提醒我.
    private var ctaSymbol: String? {
        if startsPlay { return prepMode == "prep-night" ? nil : "play.fill" }
        return state == "sold-out" && !liveMode ? "bell.fill" : nil
    }

    private var ctaTitle: CheinCopy {
        if startsPlay {
            return prepMode == "prep-night" ? L17Copy("20:00 开放", "Opens 20:00") : L17Copy("开始游玩", "Start")
        }
        if applied { return L17Copy("去票夹", "Go to ticket wallet") }
        switch state {
        // The live contract has no add-a-session alert, so a live sold-out topic only says so.
        case "sold-out": return liveMode ? L17Copy("已售罄", "Sold out") : L17Copy("加场时提醒我", "Notify me")
        case "ended": return L17Copy("看看其他主题", "See other themes")
        default:
            if startSample == .included { return L17Copy("查看场次", "See sessions") }
            if liveMode { return liveOffer.title }
            if topic.price == 0 { return L17Copy("免费报名", "Sign up free") }
            return L17Copy("¥\(topic.price) · 购买", "¥\(topic.price) · Buy")
        }
    }

    /// Sold out and ended still dock an action (notify me / other topics); a loading prep and a live sold-out
    /// topic disable it.
    private var ctaOff: Bool { prepMode == "prep-loading" || (liveMode && state == "sold-out" && startOffer == .unchanged) || liveOfferOff || (signUpReread && !applied) }

    private var ctaReason: CheinCopy? {
        switch state {
        case "sold-out": return L17Copy("本期已售罄，收藏后加场会通知你", "Sold out this period. Save it to get notified when sessions are added")
        case "offline": return L17Copy("网络未连接，请稍后再试", "No connection. Please try again later")
        case "ended": return L17Copy("主题已截止", "Theme closed")
        default: return nil
        }
    }

    /// 去票夹: the wallet opens on this route's ticket, not on the newest one (QA-470).
    private func openWallet() {
        session.go(CheinLink.to("ticket-wallet"), params: L17Live.serverID(topicID).map { ["focusId": "topic-\($0)"] } ?? [:])
    }

    private func ctaAction() {
        switch startOffer {
        case .start: return startRoute()
        case .getPass:
            showsPass = true
            return
        case .unchanged: break
        }
        if startsPlay { session.present(.prep); return }
        if applied { openWallet(); return }
        switch state {
        case "sold-out": session.report(L17Copy("加场时会通知你", "We'll tell you when seats open"))
        case "ended": session.go("home")
        case "signed-out": session.go(CheinLink.to("login"))
        case "offline": session.report(L17Copy("网络未连接，请稍后再试", "No connection. Please try again later"))
        default:
            if signedOut { session.go(CheinLink.to("login")); return }
            if startSample == .included { session.present(.sessionPick); return }
            if freeSelfPlay { openSelfPlay(); return }
            // Live topics only browse sessions (the session sheet does not check out while live), and only when there is one.
            if liveMode {
                if liveOffer == .sessions { session.present(.sessionPick) }
                return
            }
            if sells { session.present(topic.price == 0 ? .sessionPick : .buy) }
            else { session.present(.sessionPick) }
        }
    }

    // MARK: hero (Direction A: stamp cover + seal, kicker, serif title, publisher + rating)

    /// proto zzz-r2-1219f-a.js `TOPIC_SEAL`; a live topic stamps the first character of its title.
    private var topicSeal: String {
        let sample = ["t1": "年", "t2": "味", "t3": "热", "t4": "影", "t5": "日", "t6": "异"]
        return sample[topic.id] ?? String(topic.title.zh.prefix(1))
    }

    /// `R2.hero`: 20 pt sides, the stamp 6 pt further in with the 54 pt seal over its lower-right corner.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperStamp {
                Color.clear
                    .aspectRatio(5 / 4, contentMode: .fit)
                    .overlay { L17TdArt(symbol: topic.symbol, picture: topic.cover) }
            }
            .overlay(alignment: .bottomTrailing) {
                CheinPaperSeal(topicSeal, size: 54, angle: -7)
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 6)
                    .offset(x: 6, y: 18)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 22)
            // A live read without a place has no city: the kicker is the type alone, never ` · type`.
            Text([topic.city.text(lang), topic.type.text(lang)].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.chein(.footnote, weight: .semibold))
                .tracking(0.2)
                .foregroundStyle(CheinPaper.ink2)
                .padding(.bottom, 6)
            Text(topic.title.text(lang))
                .font(.cheinSerif(32, relativeTo: .largeTitle))
                // `.r2-hero h1` is 900: the bundled bold serif; where it is not registered the stand-in is heavy too.
                .fontWeight(.heavy)
                .tracking(0.5)
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !topic.subtitle.text(lang).isEmpty {
                Text(topic.subtitle.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            if hasPublisher || topic.rating > 0 {
            HStack(spacing: 16) {
                if hasPublisher {
                if liveMode, let params = L17TopicLineupRules.memberParams(liveAuthorID) {
                    // A member author opens their profile by member id (member-profile), from any lane.
                    Button(action: { session.go("member-profile", params: params) }) {
                        publisherLabel
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(L17Copy("发布者 \(publisher.zh)", "Published by \(publisher.en)").text(lang)))
                    .accessibilityHint(Text(L17Copy("打开主页", "Opens their profile").text(lang)))
                } else if liveMode {
                    // A club or 城瘾官方 publisher is read by name only (the club is in 合作伙伴). The name stays, without a way in.
                    publisherLabel
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(L17Copy("发布者 \(publisher.zh)", "Published by \(publisher.en)").text(lang)))
                } else {
                Button(action: { session.go(CheinLink.to("friend-profile"), params: ["name": topic.author.zh]) }) {
                    publisherLabel
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("发布者 \(publisher.zh)", "Published by \(publisher.en)").text(lang)))
                }
                }
                if topic.rating > 0 {
                    HStack(spacing: 6) {
                        HStack(spacing: 1) {
                            ForEach(0..<5, id: \.self) { index in
                                Image(systemName: "star.fill")
                                    .font(.caption2)
                                    .opacity(index < Int(topic.rating.rounded()) ? 1 : 0.28)
                            }
                        }
                        Text(String(format: "%.1f", topic.rating))
                            .font(.chein(.subhead))
                            .monospacedDigit()
                    }
                    .foregroundStyle(CheinPaper.ink2)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(L17Copy("评分 \(String(format: "%.1f", topic.rating))", "Rated \(String(format: "%.1f", topic.rating))").text(lang)))
                }
            }
            .padding(.top, 4)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    /// `.r2a-by`: 24 pt avatar and the publisher's name. The read sends no publisher picture, so a live topic shows
    /// the person glyph instead of the sample face.
    private var publisherLabel: some View {
        HStack(spacing: 8) {
            L17Mark(symbol: "person.fill", picture: liveMode ? nil : L17Pic.avatar)
                .frame(width: 24, height: 24)
                .clipShape(Circle())
            Text(publisher.text(lang))
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinPaper.ink)
        }
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    /// A member author's id when this build can open their profile; nil for a club or 城瘾官方 publisher.
    private var liveAuthorID: Int? {
        guard let id = liveLineupID else { return nil }
        return L17TopicLineup.provider?.l17AuthorMemberID(topicID: id)
    }

    /// The publisher's name; the live read names the platform 城瘾官方, which English shows as Chein Official.
    private var publisher: CheinCopy {
        topic.author.zh == "城瘾官方" ? L17Copy("城瘾官方", "Chein Official") : topic.author
    }

    /// The publisher name (avatar + name) shows only with a name; the rating only with a score.
    private var hasPublisher: Bool { !publisher.text(lang).trimmingCharacters(in: .whitespaces).isEmpty }

    /// `.r2a-status` (dot + word, trailing link) and `.r2a-offline`.
    @ViewBuilder
    private var statusLine: some View {
        if state == "offline" {
            HStack(spacing: 10) {
                Image(systemName: "wifi.slash").foregroundStyle(CheinPaper.ink3)
                Text(L17Copy("网络未连接", "You're offline").text(lang)).foregroundStyle(CheinPaper.ink)
            }
            .font(.chein(.subhead, weight: .medium))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(CheinPaper.card, in: CheinRadius.continuous(16))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, hasPublisher || topic.rating > 0 ? 6 : 14)
        } else if let status {
            HStack(spacing: 10) {
                Circle().fill(status.tint).frame(width: 8, height: 8)
                Text(status.word.text(lang)).foregroundStyle(CheinPaper.ink2)
                Spacer(minLength: 0)
                if let link = status.link {
                    Button(link.title.text(lang)) { if link.page == "ticket-wallet" { openWallet() } else { session.go(CheinLink.to(link.page)) } }
                        .foregroundStyle(CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum)
                }
            }
            // 已截止 and 本期已售罄 have no link: the same row height, so they stand as far from both neighbours.
            .frame(minHeight: CheinHit.minimum)
            .font(.chein(.subhead, weight: .medium))
            .padding(.horizontal, CheinSpace.side)
            // `.r2a-status` sits 18 pt under the hero text; the publisher row already holds a 44 pt hit height.
            .padding(.top, hasPublisher || topic.rating > 0 ? 0 : 18)
        }
    }

    private struct L17TdStatus {
        let tint: Color
        let word: CheinCopy
        var link: (title: CheinCopy, page: String)? = nil
    }

    private var status: L17TdStatus? {
        if state == "sold-out" { return L17TdStatus(tint: CheinColor.warning, word: L17Copy("本期已售罄", "Sold out")) }
        if state == "ended" { return L17TdStatus(tint: CheinPaper.ink3, word: L17Copy("已截止", "Closed")) }
        if applied {
            let word = liveMode ? L17Copy("已报名", "Signed up") : L17Copy("已购 · 90 天内可玩", "Bought · playable for 90 days")
            return L17TdStatus(tint: CheinColor.success, word: word, link: (L17Copy("票夹", "Ticket wallet"), "ticket-wallet"))
        }
        // topic.js `signed-out`: 未登录 with a 登录 link; the buy button also asks them to sign in.
        if signedOut { return L17TdStatus(tint: CheinPaper.ink3, word: L17Copy("未登录", "Signed out"), link: (L17Copy("登录", "Sign in"), "login")) }
        return nil
    }

    /// Stations: the topic's count, else the stops its chapters list.
    private var stationCount: Int { max(topic.nodes, stops.count) }

    /// `R2.stats`: three equal columns (30 pt bold value, 15 pt unit, 13 pt label). A stat without data is left out
    /// rather than printed as 0; the columns keep their width.
    private var bigStats: some View {
        var items: [(String, CheinCopy, CheinCopy)] = []
        if stationCount > 0 { items.append(("\(stationCount)", L17Copy("站", ""), L17Copy("站点", "Stops"))) }
        if routeKm > 0 {
            items.append((routeKm.formatted(.number.precision(.fractionLength(0...1))), L17Copy("公里", "km"), L17Copy("全程", "Distance")))
        }
        if topic.hours > 0 { items.append(("\(topic.hours)+", L17Copy("小时", "h"), L17Copy("时长", "Time"))) }
        // Accessibility sizes stack the stats (as `L17TplStats`); no empty placeholder columns there.
        let stacked = largeType
        let columns = stacked ? items.count : max(items.count, 3)
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return Group {
            if !items.isEmpty {
                layout {
                    ForEach(0..<columns, id: \.self) { index in
                        if index < items.count {
                            let item = items[index]
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .firstTextBaseline, spacing: 2) {
                                    Text(item.0)
                                        .font(.title.bold())
                                        .monospacedDigit()
                                        .foregroundStyle(CheinPaper.ink)
                                    if !item.1.text(lang).isEmpty {
                                        Text(item.1.text(lang))
                                            .font(.chein(.subhead, weight: .semibold))
                                            .foregroundStyle(CheinPaper.ink2)
                                    }
                                }
                                .lineLimit(stacked ? nil : 1)
                                .minimumScaleFactor(stacked ? 1 : 0.7)
                                Text(item.2.text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinPaper.ink2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                        } else {
                            Color.clear
                                .frame(maxWidth: .infinity, maxHeight: 1)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                // `.r2a-stats` sits 26 pt under the hero text; the publisher row already holds a 44 pt hit height.
                .padding(.top, hasPublisher || topic.rating > 0 ? 10 : 26)
            }
        }
    }

    // MARK: club meetup (zz-bets-clubs/event.js `added`)

    /// The meetup block on the existing topic page: club · 本场, who goes, then the meetup actions (going) or the
    /// photo wall and the club calendar (ended).
    /// The meetup content (club row, faces, guest count, photo wall) is prototype sample data with no live read
    /// behind it, so it only draws on the sample path (previews / CheinHost), never for a signed-in user.
    @ViewBuilder
    private var clubBlock: some View {
        if let clubMode, L17Data.showsSamples {
            let ended = clubMode == "club-ended"
            VStack(alignment: .leading, spacing: 8) {
                Button(action: { session.go(CheinLink.to("club-detail"), params: clubParams) }) {
                    HStack(spacing: 12) {
                        L17Mark(symbol: "person.3.fill", picture: L17Pic.clubHero)
                            .frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L17Copy("外滩夜行俱乐部 · 本场", "Bund Night Walk Club · this meetup").text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(L17Copy("12月20日 周五 19:30 · 外白渡桥北堍", "Fri Dec 20, 19:30 · north end of Garden Bridge").text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinPaper.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                Button(action: { session.present(.guests) }) {
                    HStack(spacing: 10) {
                        L17TdFaces(paths: L17TdClub.faces, more: 8)
                        Text((ended ? L17Copy("13 人去过", "13 went") : L17Copy("13 人去 · 你也去", "13 going · you too")).text(lang))
                            .font(.chein(.subhead, weight: .medium))
                            .foregroundStyle(CheinPaper.ink)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("查看谁会去", "See who is going").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 22)
            if ended {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                    ForEach(L17TdClub.wall.indices, id: \.self) { index in
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { L17TdArt(symbol: "photo", picture: L17TdClub.wall[index], showsSymbol: false) }
                            .clipShape(CheinRadius.continuous(CheinRadius.xs))
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 8)
            }
            CheinPaperList {
                if ended {
                    CheinPaperRow(L17Copy("照片墙 · 28 张", "Photo wall · 28").text(lang), subtitle: L17Copy("只对来过的人和俱乐部成员可见", "Only people who came and club members can see it").text(lang), action: {
                        session.go(CheinLink.to("club-detail"), params: clubParams)
                    }) { CheinPaperLeadIcon("camera") }
                    CheinPaperRow(L17Copy("俱乐部日历", "Club calendar").text(lang), subtitle: L17Copy("接下来还有 3 场", "3 more coming up").text(lang), separator: 70, action: {
                        session.go(CheinLink.to("club-calendar"), params: clubParams)
                    }) { CheinPaperLeadIcon("calendar") }
                } else {
                    CheinPaperRow(L17Copy("加到日历", "Add to Calendar").text(lang), action: {
                        session.go(CheinLink.to("club-calendar"), params: clubParams)
                    }) { CheinPaperLeadIcon("calendar") }
                    CheinPaperRow(L17Copy("到场签到", "Check in on site").text(lang), subtitle: L17Copy("开始前 30 分钟起，在集合点 200 米内签到", "From 30 min before the start, within 200 m of the meeting point").text(lang), separator: 70, action: {
                        session.go(CheinLink.to("meetup-checkin"), params: clubParams)
                    }) { CheinPaperLeadIcon("mappin.and.ellipse") }
                    CheinPaperRow(L17Copy("找队友", "Find teammates").text(lang), subtitle: L17Copy("2–4 人一队，游戏结束自动解散", "Teams of 2–4, disbanded when the game ends").text(lang), separator: 70, action: {
                        session.go(CheinLink.to("pickup-teams"), params: clubParams)
                    }) { CheinPaperLeadIcon("person.2.fill") }
                    CheinPaperRow(L17Copy("邀请朋友", "Invite friends").text(lang), subtitle: L17Copy("对方打开的是活动邀请页，不用下载", "They open the invite page, no download needed").text(lang), separator: 70, action: {
                        session.present(.share(L17Copy("外滩夜行 · 周五夜游\n外滩夜行俱乐部 · 12月20日 19:30", "Bund Night Walk · Friday night\nBund Night Walk Club · Dec 20, 19:30").text(lang)))
                    }) { CheinPaperLeadIcon("square.and.arrow.up") }
                }
            }
            .padding(.top, 8)
        }
    }

    /// The club the member came from (`clubId` from L08), kept on every meetup push.
    private var clubParams: [String: String] {
        session.params["clubId"].map { ["id": $0, "clubId": $0] } ?? [:]
    }

    /// Route length: the live `totalMileage`, else the sample topic's (zzz-r2-1219f-a.js shows 3.2 公里 for t1).
    private var routeKm: Double {
        if topic.km > 0 { return topic.km }
        return liveMode ? 0 : (L17TdSampleRoute.km[topic.id] ?? 0)
    }

    /// Every stop of every chapter, in route order.
    private var stops: [L17Node] { L17Data.chapters.flatMap(\.nodes) }

    /// proto `STOP_SEAL`; a live stop stamps the first character of its name.
    private func stopSeal(_ node: L17Node) -> String {
        let sample = ["n1": "思", "n2": "周", "n3": "音", "n4": "世", "n5": "和", "n6": "塔"]
        return liveMode ? String(node.name.zh.prefix(1)) : (sample[node.id] ?? String(node.name.zh.prefix(1)))
    }

    /// Stamped stops of the samples: the `applied` run has two.
    private var stampedStops: Int { applied ? 2 : 0 }

    /// 沿途印章: a 40 pt seal per stop (dashed until stamped) over its name; a tap opens the 路线 tab.
    /// Samples only (QA-460): the server counts no stamps, so a real theme would promise them and stay at 0. The stops
    /// are in the 路线 tab.
    @ViewBuilder
    private var stopSeals: some View {
        let nodes = stops
        if !liveMode, !nodes.isEmpty {
            HStack(alignment: .firstTextBaseline) {
                Text(L17Copy("沿途印章", "Stamps on the route").text(lang))
                    .font(.system(.title2, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                Text("\(stampedStops)/\(nodes.count)")
                    .font(.chein(.subhead, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink2)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 18)
            .padding(.bottom, 12)
            HStack(alignment: .top, spacing: 6) {
                ForEach(Array(nodes.enumerated()), id: \.element.id) { index, node in
                    Button(action: { withAnimation(reduceMotion ? nil : CheinMotion.push) { tab = 2 } }) {
                        VStack(spacing: 8) {
                            CheinPaperSeal(stopSeal(node), size: 40, angle: [-5, 3, -2, 6, -4, 2][index % 6], stamped: index < stampedStops)
                            Text(node.name.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinPaper.ink2)
                                .multilineTextAlignment(.center)
                                .l17OneLine()
                                .truncationMode(.tail)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(node.name.text(lang)))
                    .accessibilityValue(Text(index < stampedStops ? L17Copy("已盖章", "Stamped").text(lang) : L17Copy("未盖章", "Not stamped").text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    /// `R2.cta`: ♡ glass circle and the primary capsule, pinned to the bottom safe area by `l17BottomBar` over the
    /// kit fade into the page ground. A pushed page reserves no tab-bar space.
    private var dock: some View {
        VStack(spacing: 8) {
            if startDidFail || passIncluded { L17StartLine(failed: startDidFail) }
            dockButtons
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private var dockButtons: some View {
        HStack(spacing: 10) {
            if startsPlay {
                // A bought ticket swaps ♡ for the 票夹 glass button.
                Button(action: { openWallet() }) {
                    Image(systemName: "ticket.fill")
                        .font(.title3.weight(.semibold))
                }
                .buttonStyle(CheinDockButtonStyle(.glass))
                .accessibilityLabel(Text(L17Copy("票夹", "Ticket wallet").text(lang)))
            } else if state != "ended", let favID = liveFavID {
                // Live: the server's 收藏 state and write (TopicPlayerActions.swift).
                L17TopicFavHeart(topicID: favID, session: $session)
            } else if state != "ended" && !liveMode {
                // Without a live 收藏 write the local-only heart stays on samples only.
                // `.r2-btn.glass` heart: one liked look in the whole app, the filled glyph in the text colour once saved
                // (U10); before that the same glyph in the secondary text colour.
                Button(action: toggleFav) {
                    Image(systemName: "heart.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(saved ? CheinPaper.ink : CheinPaper.ink2)
                        .symbolEffect(.bounce, value: favTaps)
                }
                .buttonStyle(CheinDockButtonStyle(.glass))
                .cheinHaptic(.light, trigger: favTaps)
                .accessibilityLabel(Text(L17Copy("收藏", "Save").text(lang)))
                .accessibilityValue(Text(saved ? L17Copy("已收藏", "Saved").text(lang) : L17Copy("未收藏", "Not saved").text(lang)))
                .accessibilityAddTraits(saved ? .isSelected : [])
            }
            Button(action: ctaAction) {
                if let startFace {
                    L17StartLabel(face: startFace)
                } else {
                    HStack(spacing: 6) {
                        if let ctaSymbol { Image(systemName: ctaSymbol) }
                        // `¥39 · 购买`: en spaces keep the HTML's open gap around the middle dot.
                        Text(ctaTitle.text(lang).replacingOccurrences(of: " · ", with: "\u{2002}·\u{2002}")).monospacedDigit()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(ctaTitle.text(lang)))
                }
            }
            .buttonStyle(CheinDockButtonStyle(.primary))
            // Kit pattern for a working button: only a real "off" dims it (the style dims a disabled button itself);
            // while a game starts the spinner stays at full strength and takes no taps. `startRoute` returns early
            // while it runs, so a VoiceOver activation cannot start it twice.
            .disabled(ctaOff)
            .allowsHitTesting(startFace?.working != true)
            .accessibilityIdentifier("topic.cta.primary")
        }
    }

    private var hairline: some View {
        Rectangle().fill(CheinPaper.line).frame(height: 0.5)
    }

    /// `.r2-list` 我的门票 / 游玩记录 (zzz-r2-1219f-a.js): 40 pt tinted icon squares, chevrons, hairline from 70 pt.
    /// 分享海报 stays in the ··· menu.
    private var journey: some View {
        CheinPaperList {
            if signedOut {
                // topic.js `signed-out`: the prep row asks to sign in; tickets and runs need an account.
                CheinPaperRow(L17Copy("开局前准备", "Before you start").text(lang), subtitle: L17Copy("登录并购买后查看", "Sign in and buy to see it").text(lang), action: {
                    session.go(CheinLink.to("login"))
                }) {
                    CheinPaperLeadIcon("clock")
                }
            } else {
                if applied {
                    if liveMode { livePrepRow } else { prepRow }
                }
                CheinPaperRow(L17Copy("我的门票", "My ticket").text(lang), subtitle: ticketDetail.text(lang), separator: applied ? 70 : nil, action: {
                    if liveMode && applied { openWallet() } else { session.go(CheinLink.to("topic-tickets")) }
                }) {
                    CheinPaperLeadIcon("ticket.fill")
                }
                .accessibilityLabel(Text(ticketLabel.text(lang)))
                if let runSummary {
                    CheinPaperRow(L17Copy("游玩记录", "Run history").text(lang), subtitle: runSummary.text(lang), separator: 70, action: {
                        session.presentFace(.history)
                    }) {
                        CheinPaperLeadIcon("point.topleft.down.to.point.bottomright.curvepath")
                    }
                    .accessibilityLabel(Text(L17Copy("游玩记录，\(runSummary.zh)", "Run history, \(runSummary.en)").text(lang).replacingOccurrences(of: " · ", with: lang == .en ? ", " : "，")))
                }
            }
        }
        .padding(.top, 28)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(L17Copy("我的旅程", "My journey").text(lang)))
    }

    /// A signed-up live theme: its preparation is the author's (`L17TopicPrepData`), read again with the theme.
    private var prepKey: String? {
        guard liveMode, livePhase == "normal", applied else { return nil }
        return "\(topicID)|\(L17Live.provider?.l17AccountKey ?? "")|\(routeReads)"
    }

    private func readPrep() async {
        guard prepKey != nil, let id = L17Live.serverID(topicID) else {
            if liveMode { livePrep.clear() }
            return
        }
        await livePrep.load(topicID: id, account: L17Live.provider?.l17AccountKey, provider: L17Live.provider as? any L17TopicPrepData,
                            current: { L17Live.provider?.l17AccountKey })
    }

    /// 开局前准备 of a live theme: no row when the author set nothing.
    @ViewBuilder
    private var livePrepRow: some View {
        let title = L17Copy("开局前准备", "Before you start").text(lang)
        if livePrep.topicID == L17Live.serverID(topicID) {
            switch livePrep.phase {
            case .hidden:
                EmptyView()
            case .loading:
                CheinPaperRow(title, subtitle: L17Copy("正在加载", "Loading").text(lang), action: nil) {
                    ProgressView()
                        .tint(CheinPaper.ink2)
                        .frame(width: 40, height: 40)
                        .background(CheinPaper.ink.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            case .failed:
                CheinPaperRow(title, subtitle: L17Copy("加载失败 · 轻点重试", "Couldn't load · tap to retry").text(lang), action: { Task { await readPrep() } }) {
                    CheinPaperLeadIcon("exclamationmark.triangle", tint: CheinColor.destructive)
                }
            case .loaded(let value):
                CheinPaperRow(title, subtitle: L17PrepRules.rowLine(value, ticked: livePrep.ticked).text(lang), action: { session.present(.prep) }) {
                    if value.closed {
                        CheinPaperLeadIcon("moon", tint: CheinPaper.ink2)
                    } else if L17PrepRules.ready(value, ticked: livePrep.ticked) {
                        CheinPaperLeadIcon("checkmark", tint: CheinPaper.jade)
                    } else {
                        CheinPaperLeadIcon("info.circle", tint: CheinPaper.gold)
                    }
                }
            }
        }
    }

    /// zzz-r2-1219f-a.js `prepRow`: 开局前准备 with its tinted lead per prep state (still open, all ticked, night only,
    /// loading, failed with retry).
    @ViewBuilder
    private var prepRow: some View {
        let ticked = prepMode == "prep-done" || prepMode == "prep-refused" || (prepMode == nil && prep.ready)
        let title = L17Copy("开局前准备", "Before you start").text(lang)
        switch prepMode ?? "" {
        case "prep-loading":
            CheinPaperRow(title, subtitle: L17Copy("正在加载", "Loading").text(lang), action: {
                session.report(L17Copy("正在加载…", "Loading…"))
            }) {
                ProgressView()
                    .tint(CheinPaper.ink2)
                    .frame(width: 40, height: 40)
                    .background(CheinPaper.ink.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        case "prep-error":
            CheinPaperRow(title, subtitle: L17Copy("加载失败 · 轻点重试", "Couldn't load · tap to retry").text(lang), action: retryPrep) {
                CheinPaperLeadIcon("exclamationmark.triangle", tint: CheinColor.destructive)
            }
        case "prep-night":
            CheinPaperRow(title, subtitle: L17Copy("夜间 20:00–06:00 开放", "Opens 20:00–06:00").text(lang), action: { session.present(.prep) }) {
                CheinPaperLeadIcon("moon", tint: CheinPaper.ink2)
            }
        default:
            if ticked {
                CheinPaperRow(title, subtitle: L17Copy("已全部勾选", "All ticked").text(lang), action: { session.present(.prep) }) {
                    CheinPaperLeadIcon("checkmark", tint: CheinPaper.jade)
                }
            } else {
                CheinPaperRow(title, subtitle: L17Copy("还有 \(prep.openCount) 项未勾选", "\(prep.openCount) still unchecked").text(lang), action: { session.present(.prep) }) {
                    CheinPaperLeadIcon("info.circle", tint: CheinPaper.gold)
                }
            }
        }
    }

    /// topic.js `busy-then { state: 'applied' }`: the row reloads (prep-loading) and lands on the bought ticket.
    private func retryPrep() {
        withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "prep-loading" }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard session.pageState == "prep-loading" else { return }
            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "applied" }
        }
    }

    /// A live signup carries no ticket count or validity window, so it only points at the wallet.
    private var ticketDetail: CheinCopy {
        if signUpReread, !applied { return L17Copy("更新中", "Updating") }
        if !applied { return L17Copy("还没有门票", "No ticket yet") }
        if liveMode { return L17Copy("已报名 · 去票夹查看", "Signed up · see it in the ticket wallet") }
        return L17Copy("1 张可用 · 90 天内有效", "1 ready · valid for 90 days")
    }

    private var ticketLabel: CheinCopy {
        if signUpReread, !applied { return L17Copy("我的门票，更新中", "My ticket, updating") }
        if !applied { return L17Copy("我的门票，还没有门票", "My ticket, none yet") }
        if liveMode { return L17Copy("我的门票，已报名", "My ticket, signed up") }
        return L17Copy("我的门票，1 张可用", "My ticket, 1 ready")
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

    /// A live theme read at least once; its 合作伙伴, author and author actions come from that read.
    private var liveLineupID: Int? {
        _ = routeReads
        guard liveMode, livePhase == "normal", let id = L17Live.serverID(topicID) else { return nil }
        return id
    }

    /// The author's own actions; nil for everyone else and where the writes are not admitted.
    @ViewBuilder
    private var ownerSection: some View {
        if let id = liveLineupID, let data = L17TopicLineup.provider {
            let facts: L17LiveOwnerFacts = data.l17OwnerFacts(topicID: id)
            if facts.graduates || facts.transfers {
                L17TopicOwnerSection(topicID: id, facts: facts, data: data, session: $session, readAgain: { await loadLive() })
            }
        }
    }

    private func openShop(_ memberID: Int) {
        guard let page = L17TopicLineup.provider?.l17ShopPage(memberID: memberID) else { return }
        shopPage = L17TopicShopPage(id: memberID, page: page)
    }

    /// 详情 (zzz-r2-1219f-a.js `r2a-pane` 0): 场次 · 组队 · 合作伙伴 · 评价 sections, then 购买须知.
    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            ownerSection
            // A bought ticket has no sessions to pick (zzz-r2-1219f-a.js `sessions`); its prep row is in 我的旅程.
            // A live topic without sessions has no 场次 section: its row would open an empty sheet.
            if !applied && (!liveMode || liveHasSessions) {
                CheinPaperSection(L17Copy("场次", "Sessions").text(lang)) {
                    if !liveMode {
                        Text(L17Copy("本期 \(blocked ? 0 : 40) 张", "\(blocked ? 0 : 40) this period").text(lang))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                }
                CheinPaperList {
                    if liveMode {
                        // Live sessions and ticket types come from the session sheet (live tickets).
                        CheinPaperRow(L17Copy("查看场次", "View sessions").text(lang), subtitle: L17Copy("选择场次和票种", "Pick a session and ticket type").text(lang), action: { sessionTap() }) {
                            CheinPaperLeadIcon("calendar")
                        }
                        .disabled(ctaOff)
                    } else {
                        sessionRow(L17Copy("周六下午场", "Saturday afternoon"), L17Copy("12月13日 14:00–18:00 · 思南公馆南门", "Dec 13, 14:00–18:00 · Sinan Mansions south gate"), 39, blocked ? 0 : 8, first: true)
                        sessionRow(L17Copy("周日夜行场", "Sunday night"), L17Copy("12月14日 19:00–22:30 · 大世界正门", "Dec 14, 19:00–22:30 · Great World main gate"), 49, blocked ? 0 : 3, first: false)
                    }
                }
            }
            if let teamsID = liveTeamsID { L17TopicTeamsSection(topicID: teamsID, session: $session) }
            if let lineupID = liveLineupID, let data = L17TopicLineup.provider {
                L17TopicPartnersSection(partners: data.l17Partners(topicID: lineupID), session: $session, onShop: { openShop($0) })
            }
            // Teams, partners and reviews are fixtures: live shows only what the server sent.
            if !liveMode {
                CheinPaperSection(L17Copy("组队", "Team up").text(lang)) {
                    Text(L17Copy("还差 3 人", "3 places left").text(lang))
                        .foregroundStyle(CheinPaper.gold)
                }
                CheinPaperList {
                    teamRow(L17Copy("周六下午 · 年份侦探队", "Sat afternoon · year detectives"), L17Copy("12/13 14:00 · 思南公馆南门", "12/13 14:00 · Sinan Mansions south gate"), members: 3, first: true)
                    teamRow(L17Copy("周日夜行 · 钟声小组", "Sun night · bell group"), L17Copy("12/14 19:00 · 大世界正门", "12/14 19:00 · Great World main gate"), members: 2, first: false)
                    teamRow(L17Copy("周日夜行 · 老码头四人组", "Sun night · Old Dock four"), L17Copy("12/14 19:30 · 大世界正门", "12/14 19:30 · Great World main gate"), members: 4, first: false)
                }
                CheinPaperSection(L17Copy("合作伙伴", "Partners").text(lang))
                CheinPaperList {
                    partnerRow(L17Copy("外滩夜行俱乐部", "Bund Night Club"), L17Copy("俱乐部 · 带队", "Club · leads the group"), picture: L17Pic.clubHero, symbol: "person.3", first: true) {
                        session.go(CheinLink.to("club-detail"))
                    }
                    ForEach(L17TdDetailData.merchants) { merchant in
                        partnerRow(merchant.name, merchant.perk, picture: L17Pic.merchant(merchant.id), symbol: merchant.symbol, first: false) {
                            session.go("topic-merchant-info", params: L17LiveCache.merchantParams(topicLaneID: topicID))
                        }
                    }
                }
                CheinPaperSection(L17Copy("评价", "Reviews").text(lang)) {
                    Button(action: loadReviews) {
                        Text(reviewButton.text(lang))
                            .foregroundStyle(CheinPaper.accent)
                            .frame(minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .disabled(reviewPhase == 1)
                }
                reviews
            }
            if liveMode, let id = L17Live.serverID(topicID), let data = L17ReviewRules.provider, data.l17ReviewsOpen {
                L17TopicReviewsSection(store: liveReviews, topicID: id, data: data, account: L17Live.provider?.l17AccountKey, signedOut: signedOut,
                                       onWrite: { reviewSheet = L17ReviewComposeRequest(topicID: id, account: L17Live.provider?.l17AccountKey) },
                                       onSignIn: { session.go(CheinLink.to("login")) },
                                       onReport: { review in liveReviews.reportingID = review.commentID; session.present(.menu(L17ReviewRules.reportMenu(review))) })
            }
            // The departure notes are sample words (walk length, gifts, ticket kinds): a live theme has none to show.
            if !liveMode { buyNote }
            if reportOpen {
                Button(action: { session.present(.menu(reportMenu(page: true))) }) {
                    Text(L17Copy("举报", "Report").text(lang))
                        .font(.chein(.footnote))
                        .underline()
                        .foregroundStyle(CheinPaper.ink3)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
                .cheinMenuSource()
                .padding(.top, 8)
            }
        }
        .sheet(item: $shopPage) { $0.page }
    }

    private func sessionTap() {
        if state == "ended" { session.report(L17Copy("主题已截止", "Theme closed")) }
        else if blocked { session.report(L17Copy("该场次已售罄", "This session is sold out")) }
        else if applied { openWallet() }
        else if signedOut { session.go(CheinLink.to("login")) }
        else { session.present(.sessionPick) }
    }

    /// `.r2-row` 场次: calendar square, name, time · meeting point; trailing ¥ (17 semibold) over the jade 余 N 席 dot.
    private func sessionRow(_ name: CheinCopy, _ when: CheinCopy, _ price: Int, _ left: Int, first: Bool) -> some View {
        CheinPaperRow(name.text(lang), subtitle: when.text(lang), separator: first ? nil : 70, action: { sessionTap() }) {
            CheinPaperLeadIcon("calendar")
        } trailing: {
            VStack(alignment: .trailing, spacing: 4) {
                Text("¥\(price)")
                    .font(.chein(.body, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink)
                if let ctaReason {
                    Text(ctaReason.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                } else {
                    CheinPaperDot(L17Copy("余 \(left) 席", "\(left) left").text(lang), color: left > 0 ? CheinPaper.jade : CheinPaper.ink3)
                }
            }
            .fixedSize()
        }
        .disabled(ctaOff)
    }

    /// 组队 row: team name, time · meeting point; 26 pt overlapping faces over 还差 N 人 (gold) or 已满. No chevron.
    private func teamRow(_ title: CheinCopy, _ meet: CheinCopy, members: Int, first: Bool) -> some View {
        let missing = max(0, 4 - members)
        return CheinPaperRow(title.text(lang), subtitle: meet.text(lang), chevron: false, separator: first ? nil : 16, action: {
            if applied { session.go(CheinLink.to("my-teams")) }
            else { session.report(L17Copy("购买后可在地图上组队", "After purchase, you can team up on the map")) }
        }) {
            EmptyView()
        } trailing: {
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: -8) {
                    ForEach(0..<4, id: \.self) { index in
                        if index < members {
                            L17Mark(symbol: "person.fill", picture: L17Cast.all[index % L17Cast.all.count].face)
                                .frame(width: 26, height: 26)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(CheinPaper.card, lineWidth: 2))
                        } else {
                            Circle()
                                .strokeBorder(CheinPaper.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                                .frame(width: 26, height: 26)
                        }
                    }
                }
                .accessibilityHidden(true)
                Text(missing == 0 ? L17Copy("已满", "Full").text(lang) : L17Copy("还差 \(missing) 人", cheinCount(missing, "place", "places") + " left").text(lang))
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(missing == 0 ? CheinPaper.ink3 : CheinPaper.gold)
            }
            .fixedSize()
        }
    }

    /// 合作伙伴 row: 44 pt picture (radius 10), name, perk, chevron; hairline from 70 pt.
    private func partnerRow(_ name: CheinCopy, _ detail: CheinCopy, picture: String, symbol: String, first: Bool, action: @escaping () -> Void) -> some View {
        CheinPaperRow(name.text(lang), subtitle: detail.text(lang), separator: first ? nil : 70, action: action) {
            L17Mark(symbol: symbol, picture: picture)
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
        }
    }

    /// `.r2-note` 购买须知: ⓘ + 15 pt ink2; opens the departure notes inline (`.r2-note-body`).
    @State private var notesOpen = false

    private var buyNote: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { withAnimation(reduceMotion ? nil : CheinMotion.push) { notesOpen.toggle() } }) {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(CheinPaper.ink3)
                        .accessibilityHidden(true)
                    Text(L17Copy("购买须知", "Before you buy").text(lang))
                        .foregroundStyle(CheinPaper.ink2)
                    Spacer(minLength: 0)
                }
                .font(.chein(.subhead))
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityValue(Text(notesOpen ? L17Copy("已展开", "Expanded").text(lang) : L17Copy("已收起", "Collapsed").text(lang)))
            if notesOpen {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(L17TdDetailData.departNotes(for: topic, hidesPrices: passIncluded), id: \.zh) { note in
                        Text("· " + note.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.bottom, 24)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.top, 14)
    }

    // MARK: reviews

    /// `.r2a-rv-top` (44 pt score, stars over 23 条评价, tinted 写评价) and the `.r2-list` of `.r2a-rv` reviews.
    private var reviews: some View {
        let list = Array(L17TdReviews.first.prefix(2)) + (reviewPhase == 2 ? Array(L17TdReviews.first.dropFirst(2)) + L17TdReviews.more : [])
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                Text(String(format: "%.1f", topic.rating))
                    .font(.cheinFigure(44, relativeTo: .largeTitle))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink)
                VStack(alignment: .leading, spacing: 4) {
                    CheinPaperStars(5, size: 12)
                    Text(L17Copy("\(L17TdReviews.total) 条评价", cheinCount(L17TdReviews.total, "review", "reviews")).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 8)
                Button(action: {
                    if signedOut { session.go(CheinLink.to("login")) } else { session.present(.vote) }
                }) {
                    Text(L17Copy("写评价", "Write a review").text(lang))
                }
                .buttonStyle(CheinPaperTintedButtonStyle())
            }
            .padding(.horizontal, CheinPaperMetric.side)
            .padding(.bottom, 14)
            CheinPaperList {
                ForEach(Array(list.enumerated()), id: \.element.id) { offset, review in
                    reviewRow(review)
                        .overlay(alignment: .top) { if offset > 0 { CheinPaperHairline() } }
                        .transition(.l17TdInsert)
                }
            }
        }
    }

    private var reviewButton: CheinCopy {
        switch reviewPhase {
        case 1: return L17Copy("加载中…", "Loading…")
        case 2: return L17Copy("收起", "Show less")
        default: return L17Copy("全部 \(L17TdReviews.total) 条", "All \(L17TdReviews.total)")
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

    /// `.r2a-rv`: name (15 semibold) · jade 已实走 dot · stars · date; 15 pt ink2 text; spoilers blur until tapped.
    private func reviewRow(_ review: L17TdReview) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(review.who.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                if review.verified {
                    CheinPaperDot(L17Copy("已实走", "Walked it").text(lang), style: .caption)
                }
                CheinPaperStars(review.rating, size: 10)
                Spacer(minLength: 4)
                Text(review.when.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink3)
            }
            .accessibilityElement(children: .combine)
            Group {
                if review.spoiler && !revealed.contains(review.id) {
                    Button(action: { withAnimation(reduceMotion ? nil : CheinMotion.pop) { _ = revealed.insert(review.id) } }) {
                        Text(review.text.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .blur(radius: 6)
                            .overlay {
                                Text(L17Copy("含剧透 · 轻点查看", "Spoiler · tap to read").text(lang))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinPaper.ink)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(L17Copy("含剧透评价，轻点查看", "Review with spoilers. Tap to read it").text(lang)))
                } else {
                    Text(review.text.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contextMenu {
            Button(role: .destructive) {
                session.present(.menu(L17Menu(id: "tdt-review-\(review.id)", title: L17Copy("举报评价", "Report this review"), items: [
                    L17MenuItem(id: "tdt-review-spam", title: L17Copy("垃圾广告", "Spam")),
                    L17MenuItem(id: "tdt-review-false", title: L17Copy("不实内容", "False content")),
                    L17MenuItem(id: "tdt-review-abuse", title: L17Copy("辱骂攻击", "Abuse")),
                    L17MenuItem(id: "tdt-review-other", title: L17Copy("其他原因", "Another reason"))
                ])))
            } label: {
                Label(L17Copy("举报评价", "Report this review").text(lang), systemImage: "flag")
            }
        }
    }

    // MARK: story pane

    /// 剧情 (`r2a-pane` 1): the story in 17 pt, 章节 (count) as expandable rows with 44 pt art, then 人物.
    private var story: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(storyText.text(lang))
                .font(.chein(.body))
                .lineSpacing(10)
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinPaperMetric.side)
                .padding(.top, 22)
            CheinPaperSection(L17Copy("章节", "Chapters").text(lang)) {
                Text("\(L17Data.chapters.count)")
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink2)
            }
            if L17Data.chapters.isEmpty {
                noChapters.padding(.horizontal, CheinPaperMetric.side)
            } else {
                CheinPaperList {
                    ForEach(Array(L17Data.chapters.enumerated()), id: \.element.id) { index, chapter in
                        storyChapterRow(index, chapter)
                    }
                }
            }
            // The cast is the sample story's; live topics carry no characters.
            if !liveMode {
                CheinPaperSection(L17Copy("人物", "People").text(lang))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 18) {
                        ForEach(L17Cast.all) { person in
                            castTile(person)
                        }
                    }
                    .padding(.horizontal, CheinPaperMetric.side)
                }
            }
        }
    }

    private var storyText: CheinCopy {
        if liveMode { return topic.subtitle }
        return L17Copy("1937 年的一个清晨，城里的钟楼一夜之间停摆。七十年后，有人在老建筑的门牌、窗棂和奠基石上留下了一串年份。\n\n你会收到第一张线索卡：从思南路出发，读懂每一栋房子开口说的那一年。", "One morning in 1937 the bell tower stopped. Seventy years later someone left a string of years on doorplates, window frames, and foundation stones.\n\nYou get the first clue card: start on Sinan Road and read the year each house is willing to say.")
    }

    /// `.r2a-ch`: 44 pt art, chapter title, N 站 · 约 M 分钟; opens its story under the row (rotating chevron);
    /// the last chapter stays locked (🔒 → buy) until a ticket is held.
    private func storyChapterRow(_ index: Int, _ chapter: L17Chapter) -> some View {
        // QA-207: a live topic locks exactly the chapters the server keeps locked for this viewer (their story is empty).
        let locked = liveMode ? (!applied && chapter.locked)
                              : (!applied && index == L17Data.chapters.count - 1 && L17Data.chapters.count > 1)
        let isOpen = openChapters.contains(chapter.id)
        return VStack(alignment: .leading, spacing: 0) {
            CheinPaperRow(
                chapter.title.text(lang),
                subtitle: L17Copy("\(chapter.nodes.count) 站 · 约 \(chapter.minutes) 分钟", "\(cheinCount(chapter.nodes.count, "stop", "stops")) · about \(chapter.minutes) min").text(lang),
                chevron: false,
                separator: index == 0 ? nil : 76,
                action: {
                    if locked {
                        // v1 sells nothing in the app (OD #2): a guest is asked to sign in; a ticketless viewer is told how it unlocks.
                        if liveMode && !signedOut { session.report(L17Copy("持票后可阅读这一章", "Hold a ticket to read this chapter")) }
                        else { session.present(signedOut ? .loginHint : .buy) }
                    } else {
                        withAnimation(reduceMotion ? nil : CheinMotion.push) {
                            if isOpen { openChapters.remove(chapter.id) } else { openChapters.insert(chapter.id) }
                        }
                    }
                }
            ) {
                L17TdArt(symbol: chapter.nodes.first?.symbol ?? "book.closed", style: .title3, picture: chapter.cover)
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
            } trailing: {
                Image(systemName: locked ? "lock.fill" : "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .accessibilityHidden(true)
            }
            .disabled(locked && ctaOff)
            .accessibilityValue(Text(locked ? L17Copy("未解锁", "Locked").text(lang) : (isOpen ? L17Copy("已展开", "Expanded").text(lang) : L17Copy("已收起", "Collapsed").text(lang))))
            if isOpen {
                Text(chapter.story.text(lang))
                    .font(.chein(.subhead))
                    .lineSpacing(5)
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 76)
                    .padding(.trailing, 16)
                    .padding(.bottom, 16)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    /// `.r2a-cast` tile: 64 pt face, name 15 medium, identity 13 ink2 (one line), 84 pt wide; opens the character card.
    private func castTile(_ person: L17Character) -> some View {
        Button(action: { character = person }) {
            VStack(spacing: 6) {
                L17Mark(symbol: person.symbol, picture: person.face)
                    .frame(width: 64, height: 64)
                    .clipShape(Circle())
                Text(person.name.text(lang))
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinPaper.ink)
                    .multilineTextAlignment(.center)
                Text(person.identity.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(width: largeType ? 150 : 84)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("\(person.name.zh)，查看人物卡", "\(person.name.en), view character card").text(lang)))
        .accessibilityAddTraits(.isButton)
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
                .cheinTapButton {
                    if slot == 0 {
                        openFlip(index: chapterIndex, key: key)
                    } else {
                        withAnimation(reduceMotion ? nil : CheinMotion.pop) { fan = chapterIndex }
                    }
                }
                .zIndex(slot == 0 ? 3 : (slot == 1 ? 2 : 1))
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
        flip = L17TdFlipRequest(id: key, chapterID: L17Data.chapters[index].id, rect: frameBox.frames[key] ?? .zero)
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

    @ViewBuilder private var route: some View {
        if L17Data.chapters.flatMap(\.nodes).isEmpty {
            ContentUnavailableView {
                Label(L17Copy("路线还在准备中", "Route coming soon").text(lang), systemImage: "map")
            } description: {
                Text(L17Copy("开放后会在这里出现", "It appears here once it opens").text(lang))
            }
            .padding(.top, CheinSpace.sectionTop)
        } else {
            routeSteps
        }
    }

    /// 路线 (`r2a-pane` 2): the 188 pt route map card with the 地图 pill, then per chapter its header and a
    /// `.c7-tl.card` timeline — 32 pt step discs on a 2 pt rail, stop name, address · game · minutes (+ gold 到店礼),
    /// and the walk to the next stop on the right.
    private var routeSteps: some View {
        let nodes = L17Data.chapters.flatMap(\.nodes)
        // Live progress isn't in the topic contract; never light sample stops on a real topic.
        let done = applied && !liveMode ? 2 : 0
        return VStack(alignment: .leading, spacing: 0) {
            // Live: roam-map reads no topic, so it would show the city map and not this route (ui-3, 12-23): the card
            // and its 地图 pill are left out. The chapters below keep their own 22 pt top.
            if !liveMode {
            Button(action: { session.go(CheinLink.to("roam-map"), params: ["topic": L17LiveCache.wireID(topic.id)]) }) {
                L17TdRouteMap(lit: done)
                    .frame(maxWidth: .infinity)
                    .frame(height: 188)
                    .background(CheinPaper.card)
                    .overlay(alignment: .bottomTrailing) {
                        HStack(spacing: 6) {
                            Image(systemName: "map")
                                .accessibilityHidden(true)
                            Text(L17Copy("地图", "Map").text(lang))
                        }
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinPaper.ink)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 34)
                        .background(.ultraThinMaterial, in: Capsule())
                        .background(CheinPaper.ground.opacity(0.72), in: Capsule())
                        .padding(12)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
            }
            .buttonStyle(L17PressStyle())
            .padding(.horizontal, CheinPaperMetric.side)
            .padding(.top, 22)
            .accessibilityLabel(Text(L17Copy("打开路线地图", "Open the route map").text(lang)))
            }
            ForEach(L17Data.chapters) { chapter in
                Text(chapter.title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                    .padding(.horizontal, CheinPaperMetric.side)
                    // Live has no map card above the first chapter: 12 pt more there (ui-3, 12-24).
                    .padding(.top, liveMode && chapter.id == L17Data.chapters.first?.id ? 34 : 22)
                    .padding(.bottom, 10)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(Array(chapter.nodes.enumerated()), id: \.element.id) { offset, node in
                        let number = (nodes.firstIndex { $0.id == node.id } ?? 0) + 1
                        stepRow(node, number: number, done: number <= done, last: offset == chapter.nodes.count - 1)
                    }
                }
                .padding(.vertical, 4)
                .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
                .padding(.horizontal, CheinPaperMetric.side)
            }
        }
    }

    /// `.c7-ts > .sm`: 60 pt, 10 / 16 padding, 14 pt gap; the rail runs from this disc's centre to the next one.
    private func stepRow(_ node: L17Node, number: Int, done: Bool, last: Bool) -> some View {
        var detail = L17Copy("\(node.address.zh) · \(node.game.zh) · \(node.minutes) 分钟", "\(node.address.en) · \(node.game.en) · \(node.minutes) min").text(lang)
        let gift = L17TdDetailData.gifts[node.id]
        if gift != nil { detail += " · " }
        let walk = L17TdDetailData.walks[node.id].map { copy in
            lang == .en
                ? copy.en.replacingOccurrences(of: "About ", with: "").replacingOccurrences(of: " in a straight line", with: "")
                : copy.zh.replacingOccurrences(of: "直线约 ", with: "")
        }
        let place: L17LiveStopPlace? = liveMode ? L17StopMapRules.place(topicID: L17Live.serverID(topicID), nodeID: node.serverNodeID) : nil
        return L17TdStopLink(opens: !liveMode || place != nil, style: CheinPaperRowPress(), action: { if let place { stopPlace = place } else { session.go(CheinLink.to("poi-detail"), params: ["id": node.id, "name": node.name.zh]) } }) {
            HStack(spacing: 14) {
                ZStack {
                    if done {
                        RoundedRectangle(cornerRadius: 7, style: .continuous).fill(CheinPaper.seal)
                        Image(systemName: "checkmark")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinPaper.onSeal)
                    } else {
                        Circle().fill(CheinPaper.raised)
                    }
                }
                .frame(width: 32, height: 32)
                .background(Circle().fill(CheinPaper.card).padding(-4))
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(node.name.text(lang))
                        .font(.chein(.body, weight: done ? .semibold : .medium))
                        .foregroundStyle(done ? CheinPaper.ink : CheinPaper.ink2)
                    (Text(detail).foregroundStyle(CheinPaper.ink3)
                        + Text(gift.map { L17Copy("到店礼 \($0.zh)", "Shop gift \($0.en)").text(lang) } ?? "").foregroundStyle(CheinPaper.gold))
                        .font(.chein(.subhead))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let walk {
                    Text(walk)
                        .font(.chein(.footnote, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(CheinPaper.ink3)
                        .fixedSize()
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .background(alignment: .topLeading) {
                if !last {
                    Rectangle()
                        .fill(done ? CheinPaper.seal : CheinPaper.line)
                        .frame(width: 2)
                        .padding(.leading, 31)
                        .padding(.top, 30)
                        .padding(.bottom, -30)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(L17Copy("站点 \(number) \(node.name.zh)", "Stop \(number), \(node.name.en)").text(lang)))
        .accessibilityValue(Text(done ? L17Copy("已点亮", "Lit").text(lang) : ""))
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
                    // At accessibility sizes the stop labels would run into each other: the rail's label reads the count.
                    if index % 2 == 0, !largeType {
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
        .accessibilityLabel(Text(L17Copy("已点亮 \(done) / \(total) 站", "\(done) of \(cheinCount(total, "stop", "stops")) lit").text(lang)))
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
        L17TdStopLink(opens: !liveMode, style: L17PressStyle(), action: { session.go(CheinLink.to("poi-detail"), params: ["id": node.id, "name": node.name.zh]) }) {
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
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(L17Copy("站点 \(number) \(node.name.zh)", "Stop \(number), \(node.name.en)").text(lang)))
    }
}

/// A route stop: pushes poi-detail in previews. poi-detail works live only with the city node's `poiId`, and a live
/// topic stop carries a topic node id (lane `live-…-ch…-n…`), so it would say 找不到这个节点: there the row is plain.
private struct L17TdStopLink<Label: View, Style: ButtonStyle>: View {
    let opens: Bool
    let style: Style
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        if opens {
            Button(action: action, label: label)
                .buttonStyle(style)
        } else {
            label()
        }
    }
}

// MARK: - topic-detail sheets

/// Sample route lengths for the prototype topics (previews and CheinHost only; live topics send `totalMileage`).
fileprivate enum L17TdSampleRoute {
    #if DEBUG
    static let km: [String: Double] = ["t1": 3.2, "t2": 2.4, "t3": 4.1, "t4": 3.6, "t5": 2.8, "t6": 1.9]
    #else
    static let km: [String: Double] = [:]
    #endif
}

/// What the page says after a live topic report: done, our line for no answer, and a refusal with the server's
/// sentence on the Chinese page only (`L17Reason`); the English page always has our own line.
enum L17TdReportText {
    static let done = L17Copy("举报已提交，我们会尽快处理", "Report submitted. We'll handle it soon")
    static let refused = L17Copy("没有提交成功，请稍后再试", "That didn't go through. Try again later.")
    static let unconfirmed = L17Copy(CheinSafety.reportUnconfirmedTitle.zh, CheinSafety.reportUnconfirmedTitle.en)

    static func of(_ result: CheinSafetyResult) -> CheinCopy {
        switch result {
        case .done: return done
        case .unconfirmed: return unconfirmed
        case .failed(let message):
            let words: CheinCopy = L17Reason.words(message, else: refused)
            return CheinCopy(zh: words.zh, en: refused.en)
        case .signedOut: return L17Copy("请先登录", "Sign in first")
        }
    }
}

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
        if count > 0 { out.append(L17Copy("\(count) 章", cheinCount(count, "chapter", "chapters"))) }
        if topic.hours > 0 { out.append(L17Copy("约 \(topic.hours) 小时", "About \(cheinCount(topic.hours, "hour", "hours"))")) }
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
                CheinButton(L17Copy("去结算", "Check out").text(lang)) { session.present(.checkout) }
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
    @Environment(\.dynamicTypeSize) private var typeSize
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
    /// Read-only: v1 sells no session in the app.
    private var liveTickets: [L17LiveTicket] { L17LiveCache.tickets[session.cart.topic.id] ?? [] }

    /// Session name and price side by side; the price goes under the name at accessibility sizes.
    private var ticketRowLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: CheinRadius.s - 2))
    }

    private func liveTicketRow(_ item: L17LiveTicket) -> some View {
        ticketRowLayout {
            VStack(alignment: .leading, spacing: 2) {
                L17Text(L17Copy(item.name, item.name), style: .subhead, weight: .semibold)
                if !item.time.isEmpty {
                    L17Text(L17Copy(item.time, item.time), style: .caption, color: CheinColor.textTertiary)
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: L17Metric.tight) }
            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                if CheinRoutePrice.shows(item.price) {
                    L17Text(item.price == 0 ? L17Copy("免费", "Free") : L17Copy("¥\(item.price)", "¥\(item.price)"), style: .subhead, weight: .semibold)
                }
                if item.soldOut {
                    L17Text(L17Copy("已售罄", "Sold out"), style: .caption, color: CheinColor.textTertiary)
                } else if let remaining = item.remaining {
                    L17Text(L17Copy("余 \(remaining) 张", "\(remaining) left"), style: .caption, color: CheinColor.textTertiary)
                }
            }
        }
        .padding(CheinRadius.s + 2)
        .frame(minHeight: CheinSpace.rowHeight)
        .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.m))
        .opacity(item.soldOut ? 0.45 : 1)
        .accessibilityElement(children: .combine)
    }

    /// Live sessions open their tickets and the sign-up page (TopicPlayerActions.swift); nil keeps the list below.
    private var pickerID: Int? { liveTopic && L17TopicActions.provider != nil ? L17Live.serverID(session.cart.topic.id) : nil }

    var body: some View {
        if let pickerID {
            L17TopicSessionPicker(topicID: pickerID, session: $session)
        } else if liveTopic {
            VStack(alignment: .leading, spacing: 0) {
                L17SheetHeader(title: L17Copy("选择场次", "Choose a session"), onClose: { session.dismissSheet() })
                if liveTickets.isEmpty {
                    L17EmptyState(
                        symbol: "calendar",
                        title: L17Copy("暂无场次", "No sessions"),
                        compact: true
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CheinSpace.sectionTop)
                } else {
                    ScrollView {
                        VStack(spacing: L17Metric.tight) {
                            ForEach(liveTickets) { liveTicketRow($0) }
                        }
                        .padding(.vertical, L17Metric.tight)
                    }
                }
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
                        // The module's state view, as the live sheet above: symbol, bold title, one line.
                        L17EmptyState(
                            symbol: "calendar",
                            title: L17Copy("暂无可选场次", "No sessions to choose yet"),
                            detail: L17Copy("请以主办方公布的安排为准", "Follow the organizer's schedule"),
                            compact: true
                        )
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
                                            L17Text(off ? L17Copy("已售罄", "Sold out") : L17Copy("余 \(item.4) 张", "\(item.4) left"), style: .caption, color: CheinColor.textTertiary)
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
                        L17Text(L17Copy("共 \(qty) 张", cheinCount(qty, "ticket", "tickets")), style: .footnote, color: CheinColor.textSecondary)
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
    /// The link form pushed inside this sheet. This whole sheet is a prototype sample, so a simulated server answers it.
    @State private var linking = false
    @State private var linkState = "link-phone"
    @State private var owned = false
    @State private var linkSeeded = false
    @State private var asksSupport = false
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
                ZStack(alignment: .bottomLeading) {
                    L17TdArt(symbol: topic.symbol, picture: topic.cover)
                    LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground.opacity(0.8)], startPoint: UnitPoint(x: 0.5, y: 0.3), endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 6) {
                        L17Text(topic.title, style: .title3, weight: .bold)
                        HStack(spacing: 6) {
                            ForEach([topic.type, L17Copy("\(L17Data.chapters.count) 章", "\(L17Data.chapters.count) \(L17Data.chapters.count == 1 ? "chapter" : "chapters")"), topic.city], id: \.zh) { pill in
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
                        L17Text(owned ? CheinPhoneLinkText.alreadyPurchased : L17Copy("\(cart.name.zh) × \(cart.qty)", "\(cart.name.en) × \(cart.qty)"), style: .subhead, weight: .semibold)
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
                                .accessibilityLabel(Text(phone.isEmpty ? CheinPhoneLinkText.linkRow.text(lang) : CheinPhoneLinkText.spoken(phone)))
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
                                L17Icon(name: "checkmark", style: .caption, color: CheinColor.primaryText)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .frame(width: CheinSpace.side + 4, height: CheinSpace.side + 4)
                        L17Text(L17Copy("同意将姓名、手机号提供给主办方，用于报名核验", "I agree to share my name and phone number with the organizer for sign-up verification"), style: .footnote, color: CheinColor.textSecondary)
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
                        L17Text(L17Copy("\(cart.headcount) 人", cheinCount(cart.headcount, "person", "people")), style: .caption, color: CheinColor.textTertiary)
                    }
                    if !L17Live.isLive {
                        L17TdBusyPill(title: owned ? CheinPhoneLinkText.keepPlaying : L17Copy("去支付", "Pay"), isComplete: owned || missing == nil, busy: paying, action: owned ? keepPlaying : pay)
                    }
                }
                .padding(.top, CheinRadius.s)
                if !L17Live.isLive {
                    CheinButton(L17Copy("在完整结算页打开", "Open the full checkout page").text(lang), kind: .secondary) {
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
        .navigationTitle(L17Copy("确认订单", "Confirm order").text(lang))
        .l17InlineTitle()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(L17Copy("关闭", "Close").text(lang), systemImage: "xmark") { session.dismissSheet() }
            }
        }
        .navigationDestination(isPresented: $linking) { linkForm }
        // QA-564: the kit's list, a full-width sheet at the accessibility text sizes.
        .cheinActions(supportTitle.text(lang), isPresented: $asksSupport, actions: supportActions)
        #if DEBUG
        .onAppear(perform: seedLink)
        #endif
    }

    /// The in-app way on, as the phone link of 我的 offers it (L15Account ProfilePhoneLink): 投诉建议 opens the
    /// complaint page. No support number reaches this page, so 复制号码 stays in previews only.
    private var supportActions: [CheinPopupAction] {
        var list: [CheinPopupAction] = [
            CheinPopupAction(CheinPhoneLinkText.feedback.text(lang)) {
                session.dismissSheets()
                session.go(CheinLink.to("complaint"))
            }
        ]
        if CheinData.samplesAllowed {
            list.append(CheinPopupAction(CheinPhoneLinkText.copyNumber.text(lang)) { session.report(CheinPhoneLinkText.copied) })
        }
        return list
    }

    /// Without a number to call the title names no hours (ProfilePhoneLink: 联系我们).
    private var supportTitle: CheinCopy {
        CheinData.samplesAllowed ? CheinPhoneLinkText.supportHours : L17Copy("联系我们", "Contact us")
    }

    @ViewBuilder private var linkForm: some View {
        #if DEBUG
        CheinPhoneLinkSample.form?(linkState, true, linkFinished)
        #endif
    }

    private func linkFinished(_ result: CheinPhoneLinkResult) {
        linking = false
        linkState = "link-phone"
        switch result {
        case .linked(let masked, let memberChanged):
            phone = masked
            // Consent belongs to an account.
            if memberChanged { consent = false }
            session.report(CheinPhoneLinkText.linked)
        case .payWith(let masked): phone = masked
        case .contactSupport:
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 450_000_000)
                asksSupport = true
            }
        case .expired: session.report(CheinPhoneLinkText.expired)
        case .unavailable: session.report(CheinPhoneLinkText.unavailable)
        case .signInAgain, .closed: break
        }
    }

    private func keepPlaying() {
        session.dismissSheets()
        // Without the topic's id a real play shows 链接已失效; then the sheet only closes and the topic page stays.
        guard let params = L17PlayLink.params(topicLaneID: session.cart.topicID) else { return }
        session.go(CheinLink.to("play-session"), params: params)
    }

    #if DEBUG
    /// Review host: a `link-*` state of #667 on topic-detail, once per opened sheet.
    private func seedLink() {
        let state = session.pageState
        guard state.hasPrefix("link-"), !linkSeeded else { return }
        linkSeeded = true
        if ["link-done", "link-done-empty", "link-done-switched", "link-owned"].contains(state) {
            phone = CheinPhoneLinkSample.maskedPhone
            owned = state == "link-owned"
            promo = "CHENGYIN10"
            promoOK = true
            consent = state == "link-done" || state == "link-done-empty"
            session.report(CheinPhoneLinkText.linked)
        }
        if state == "link-expired" { session.report(CheinPhoneLinkText.expired) }
        guard CheinPhoneLinkSample.formStates.contains(state) else { return }
        linkState = state
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 400_000_000)
            linking = true
        }
    }
    #endif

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
            // QA-139: never show an invented number as bound. The sample form is for the review host only.
            #if DEBUG
            if !L17Live.isLive { linking = true; return }
            #endif
            session.go("profile-edit")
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
    @ObservedObject private var liveStore = L17PrepLive.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    /// 安全预检 in flight (topic.js `prep-start` busy, 700 ms).
    @State private var checking = false
    @State private var startTask: Task<Void, Never>?
    /// The live theme's own preparation; nil for the samples.
    private var live: L17LivePrep? {
        guard L17Live.isLive, let id = L17Live.serverID(session.cart.topicID), id == liveStore.topicID else { return nil }
        return liveStore.prep
    }
    private var checks: [Bool] {
        guard let live else { return L17Live.isLive ? [] : store.checks }
        return live.items.indices.map { (index: Int) -> Bool in liveStore.ticked.contains(index) }
    }
    private var closed: Bool { live?.closed ?? store.closed }
    private var refused: Bool { live == nil ? store.refused : liveStore.refused }

    private var items: [CheinCopy] {
        if let live { return live.items.map { (text: String) -> CheinCopy in L17Copy(text, text) } }
        if L17Live.isLive { return [] }
        return [
            L17Copy("已阅读安全须知，注意交通与人身安全", "Safety notice read; watch for traffic and personal safety"),
            L17Copy("手机电量充足，已开启定位", "Phone is well charged and location is on"),
            L17Copy("已和同行伙伴确认集合点", "Meeting point confirmed with your companions")
        ]
    }
    /// topic.js `ready`: every tick, the play window open, and no refusal from the pre-check.
    private var ready: Bool { !(L17Live.isLive && live == nil) && !closed && !refused && checks.allSatisfy { $0 } }
    private var missing: CheinCopy {
        if closed { return live.map { (value: L17LivePrep) -> CheinCopy in L17PrepRules.closedLine(value) } ?? L17Copy("夜间 20:00–06:00 开放", "Opens 20:00–06:00") }
        if refused { return L17Copy("按平台规则，现在不能开始这个主题。", "Platform rules don’t allow starting this theme right now.") }
        if let index = checks.firstIndex(of: false) { return items[index] }
        return L17Copy("请勾选全部准备项", "Check every prep item")
    }

    /// 可玩时段; nil when the author set no hours.
    private var hours: CheinCopy? {
        if let live { return L17PrepRules.hoursLine(live) }
        if L17Live.isLive { return nil }
        return store.closed ? L17Copy("夜间 20:00–06:00 · 当前未开放", "Night 20:00–06:00 · not open now") : L17Copy("白天 06:00–20:00", "Daytime 06:00–20:00")
    }

    private func toggle(_ index: Int) {
        if live != nil { liveStore.toggle(index) } else if !L17Live.isLive { store.checks[index].toggle() }
    }

    /// Label and hours side by side; the hours go under the label at accessibility sizes.
    private var hoursLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout())
    }

    var body: some View {
        // Scrolls at the largest text sizes, so 开始游玩 stays reachable under the three checks.
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L17SheetHeader(title: L17Copy("开局前准备", "Before you start"), onClose: { session.dismissSheet() })
                    .padding(.bottom, L17Metric.tight)
                if let hours {
                    hoursLayout {
                        L17Text(L17Copy("可玩时段", "Hours you can play"), style: .body)
                        if !typeSize.isAccessibilitySize { Spacer() }
                        // 12-19 v4: a night-only topic outside its window says so; a state, not an error, so grey (red is for errors).
                        L17Text(hours, style: .footnote, color: CheinColor.textSecondary)
                    }
                    .padding(.vertical, CheinRadius.s)
                }
                ForEach(items.indices, id: \.self) { index in
                    Rectangle().fill(CheinColor.textPrimary.opacity(0.1)).frame(height: 0.5)
                    Button(action: {
                        withAnimation(reduceMotion ? nil : CheinMotion.glass) { toggle(index) }
                    }) {
                        HStack(spacing: CheinRadius.s - 2) {
                            ZStack {
                                Circle().fill(checks[index] ? CheinColor.success : CheinColor.ground.opacity(0))
                                Circle().stroke(checks[index] ? CheinColor.success : CheinColor.textPrimary.opacity(0.4), lineWidth: 1.5)
                                if checks[index] {
                                    L17Icon(name: "checkmark", style: .caption, color: CheinColor.primaryText)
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
                    .accessibilityIdentifier("topic.prep.item.\(index)")
                }
                // `isLoading` already shows the spinner, takes no taps and ignores a second activation (kit); only a
                // checklist that isn't ready dims the button.
                CheinCapsuleButton(L17Copy("开始游玩", "Start playing").text(lang), isLoading: checking, action: start)
                    .disabled(!ready)
                    .accessibilityIdentifier("topic.prep.start")
                    .padding(.top, CheinRadius.s)
                if refused {
                    // 安全预检 refusal: a neutral note, the sheet stays (未成年夜间等规则只在服务端判).
                    L17Text(L17Copy("按平台规则，现在不能开始这个主题。", "Platform rules don’t allow starting this theme right now."), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, CheinRadius.s)
                        .transition(.opacity)
                }
            }
            .padding(L17Metric.inset)
        }
        .scrollBounceBehavior(.basedOnSize)
        .animation(reduceMotion ? nil : CheinMotion.glass, value: refused)
        .onDisappear { startTask?.cancel() }
    }

    private func start() {
        guard !checking else { return }
        guard ready else {
            session.report(missing)
            return
        }
        checking = true
        if L17Live.isLive { return startLive() }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            checking = false
            if store.mode == "prep-refused" {
                store.refused = true
                return
            }
            session.dismissSheets()
            // Live: the topic's id comes along (a real play without one shows 链接已失效).
            guard let params = L17PlayLink.params(topicLaneID: session.cart.topicID) else { return }
            session.go(CheinLink.to("play-session"), params: params)
        }
    }

    /// Live: the server's pre-check decides (mini-program `startPrepPlay`). Closing the sheet meanwhile starts nothing.
    private func startLive() {
        let lane: String? = session.cart.topicID
        guard let id = L17Live.serverID(lane), let params = L17PlayLink.params(topicLaneID: lane) else {
            checking = false
            return
        }
        startTask = Task { @MainActor in
            let answer: L17PrepAnswer = await liveStore.check(topicID: id, provider: L17Live.provider as? any L17TopicPrepData)
            checking = false
            guard !Task.isCancelled else { return }
            switch answer {
            case .go:
                session.dismissSheets()
                session.go(CheinLink.to("play-session"), params: params)
            case .refused:
                break
            case .retry(let message):
                session.report(L17Reason.words(message, else: L17Copy("网络异常，请重试", "Network problem. Please try again")))
            }
        }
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
            L17SheetHeader(title: L17Copy("登录后解锁", "Sign in to unlock"), onClose: { session.dismissSheet() })
            L17Text(L17Copy("登录城瘾，购买后即可查看全部章节", "Sign in to Chein. After you buy, every chapter opens"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity)
            CheinButton(L17Copy("登录", "Sign in").text(lang)) {
                session.dismissSheets()
                session.go(CheinLink.to("login"))
            }
        }
        .padding(L17Metric.inset)
    }
}

// MARK: - topic-tickets (zzz-r2-1219f-a.js 主题票: one perforated stamp ticket per topic, one open)

struct L17TopicTickets: View {
    @Binding var session: L17Session
    /// The open ticket by id: after a refresh the same place can be another topic, and a ticket that is gone is not open.
    @State private var open: String?
    /// topic.js preset (`normal` the first ticket, `open` the second) by place, until a read or a tap names a ticket.
    @State private var openAt: Int?
    @State private var retrying = false
    @State private var pulse = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPushedPage) private var pushed
    /// Live read (`L17TopicsData.l17Topics`, the public `api/topic/list` the old topic list used).
    @State private var livePhase = "loading"

    init(session: Binding<L17Session>) {
        _session = session
        // topic.js: `normal` opens the first ticket, `open` the second.
        _openAt = State(initialValue: session.wrappedValue.pageState == "open" ? 1 : 0)
    }

    /// The live provider, only for the normal prototype state (other states stay previews).
    private var provider: L17TopicsData? {
        session.pageState == "normal" ? L17Live.provider : nil
    }

    private var phase: String {
        if provider == nil { return session.pageState == "open" ? "normal" : session.pageState }
        return livePhase
    }

    /// A pull to refresh (`refresh`) keeps the tickets, or the empty state, on screen while it reads and after a failed
    /// read. True when the server answered.
    @discardableResult
    private func load(refresh: Bool = false) async -> Bool {
        guard let provider else { return false }
        if !refresh && L17LiveCache.topicOrder.isEmpty { livePhase = "loading" }
        switch await provider.l17Topics() {
        case .loaded(let rows):
            var order: [String] = []
            for row in rows { order.append(L17Live.remember(row).id) }
            L17LiveCache.topicOrder = order
            // The preset place becomes the id of the ticket there now; later reads keep that id.
            if let at = openAt {
                open = cards.indices.contains(at) ? cards[at].id : nil
                openAt = nil
            }
            livePhase = order.isEmpty ? "empty" : "normal"
            return true
        case .empty:
            L17LiveCache.topicOrder = []
            livePhase = "empty"
            return true
        case .failed:
            if !refresh { livePhase = L17LiveCache.topicOrder.isEmpty ? "error" : "normal" }
            return false
        case .loading:
            return false
        }
    }

    private var topics: [L17Topic] { L17Data.topics }

    /// Live topics as tickets; without a provider the sample path shows the captured tickets (zzz-r2-1219f-a.js `TTK`).
    private var cards: [L17TicketCard] {
        if provider == nil && L17Data.showsSamples { return L17TicketCard.samples }
        return topics.enumerated().map { index, topic in
            L17TicketCard(
                id: topic.id,
                title: topic.title,
                city: topic.city,
                place: place(topic),
                cover: topic.cover,
                symbol: topic.symbol,
                desc: topic.subtitle,
                stats: stats(topic, index: index),
                topicID: topic.id
            )
        }
    }

    var body: some View {
        // `open` state: the second ticket is open; the page still starts at its top (topic-tickets@open).
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ticketContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground.ignoresSafeArea())
        .navigationTitle(L17Copy("主题票", "Theme tickets").text(lang))
        .l17LargeTitle()
        .toolbar {
            if !pushed {
                ToolbarItem(placement: .l17Lead) { L17BackButton() }
            }
        }
        .refreshable {
            if provider != nil, !(await load(refresh: true)), !Task.isCancelled { session.report(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")) }
        }
        .l17Chrome($session)
        .task { await load() }
    }

    @ViewBuilder private var ticketContent: some View {
        switch phase {
        case "loading":
            stateBox {
                CheinPaper.card
                    .frame(maxWidth: .infinity, minHeight: 200, maxHeight: 200)
                    .clipShape(CheinRadius.continuous(22))
                    .opacity(pulse ? 0.5 : 1)
                    .onAppear {
                        guard !reduceMotion else { return }
                        withAnimation(CheinMotion.push.speed(0.4).repeatForever(autoreverses: true)) { pulse = true }
                    }
                L17Text(L17Copy("正在加载门票", "Loading tickets"), style: .subhead, color: CheinPaper.ink2)
            }
            .padding(.horizontal, CheinPaperMetric.side)
            .accessibilityElement(children: .combine)
        case "error":
            // The module's state view (R2.error): symbol, bold title, 检查网络后重试, 重试.
            L17ErrorState(title: L17Copy("主题票加载失败", "Couldn’t load tickets")) {
                if !retrying { retry() }
            }
        case "empty":
            L17EmptyState(symbol: "ticket", title: L17Copy("这座城市还没有主题", "This city has no themes yet"), actionTitle: L17Copy("换个城市", "Change city")) {
                session.go(CheinLink.to("city-picker"))
            }
        default:
            lead
            VStack(spacing: 14) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    ticket(card, index: index).id("ticket-\(index)")
                }
            }
            .padding(.horizontal, CheinPaperMetric.side)
            .padding(.top, 18)
            .padding(.bottom, 24)
            .animation(reduceMotion ? nil : CheinMotion.push, value: open)
        }
    }

    /// `.r2a-lead`: 张数 · 城市, 15 pt ink2 under the large title.
    private var lead: some View {
        let city = cards.first?.city ?? L17Copy("", "")
        let count = cards.count
        let zh = city.zh.isEmpty ? "\(count) 张" : "\(count) 张 · \(city.zh)"
        let tickets: String = cheinCount(count, "ticket", "tickets")
        let en = city.en.isEmpty ? tickets : "\(tickets) · \(city.en)"
        return Text(L17Copy(zh, en).text(lang))
            .font(.chein(.subhead))
            .foregroundStyle(CheinPaper.ink2)
            .padding(.horizontal, CheinPaperMetric.side)
            .padding(.top, 6)
    }

    private func stateBox<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: CheinRadius.s + 2) {
            Spacer(minLength: 0)
            content()
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: L17Metric.row * 8 + L17Metric.block)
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

    /// The tag after the city: the live topic type, else the sample look (星尘 / 纸本 …).
    private func place(_ topic: L17Topic) -> CheinCopy {
        let tag = provider != nil ? topic.type : topic.look
        return L17Copy("\(topic.city.zh) · \(tag.zh)", "\(topic.city.en) · \(tag.en)")
    }

    /// Name and place side by side; stacked at accessibility sizes.
    private var ticketHead: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
    }

    /// `.r2a-tk`: the 22 pt card with the stamp across its top (16:7 folded, 16:9 open), the serif name with the
    /// place and a chevron, and for the open ticket the blurb, four stats and 选择这张.
    private func ticket(_ topic: L17TicketCard, index: Int) -> some View {
        let on = topic.opens && (open.map { $0 == topic.id } ?? (openAt == index))
        return VStack(alignment: .leading, spacing: 0) {
            Button(action: {
                guard topic.opens else { return }
                openAt = nil
                open = on ? nil : topic.id
            }) {
                VStack(alignment: .leading, spacing: 0) {
                    L17TkStamp(ratio: on ? 16 / 9 : 16 / 7) {
                        L17TdArt(symbol: topic.symbol, picture: topic.cover, showsSymbol: false)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        // Largest text: the place goes under the name and wraps, so it never runs past the card edge.
                        ticketHead {
                            Text(topic.title.text(lang))
                                .font(.cheinSerif(22, relativeTo: .title2))
                                .fontWeight(.heavy)
                                .foregroundStyle(CheinPaper.ink)
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(topic.place.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinPaper.ink2)
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                        }
                        // `TTK` tickets without copy stay folded and draw no chevron.
                        if topic.opens {
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink3)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("\(topic.title.zh)，\(topic.place.zh)", "\(topic.title.en), \(topic.place.en)").text(lang)))
            .accessibilityValue(Text(topic.opens ? (on ? L17Copy("已展开", "Expanded").text(lang) : L17Copy("已收起", "Collapsed").text(lang)) : ""))
            if on {
                ticketBody(topic)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinPaper.card)
        .clipShape(CheinRadius.continuous(22))
    }

    /// The four `.r2-stats` of a ticket. Live rows carry minutes, distance and stops; samples add chapters and look.
    private func stats(_ topic: L17Topic, index: Int) -> [(String, CheinCopy)] {
        var items: [(String, CheinCopy)] = []
        if topic.hours > 0 { items.append(("\(topic.hours * 60)", L17Copy("分钟", "min"))) }
        let km = topic.km > 0 ? topic.km : (provider == nil ? (L17TdSampleRoute.km[topic.id] ?? 0) : 0)
        if km > 0 { items.append((km.formatted(.number.precision(.fractionLength(0...2))), L17Copy("公里", "km"))) }
        if provider != nil {
            if topic.nodes > 0 { items.append(("\(topic.nodes)", L17Copy("站", "stops"))) }
        } else {
            items.append(("\(3 + (index % 3))", L17Copy("章", "ch")))
            items.append((topic.look.text(lang), L17Copy("外观", "look")))
        }
        return items
    }

    private func ticketBody(_ topic: L17TicketCard) -> some View {
        let items = topic.stats
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .leading), count: typeSize.isAccessibilitySize ? 2 : 4)
        return VStack(alignment: .leading, spacing: 0) {
            if !topic.desc.text(lang).isEmpty {
                Text(topic.desc.text(lang))
                    .font(.chein(.subhead))
                    .lineSpacing(4)
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 16)
            }
            if !items.isEmpty {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                    ForEach(items.indices, id: \.self) { slot in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(items[slot].0)
                                .font(.cheinFigure(24, relativeTo: .title2))
                                .monospacedDigit()
                                .foregroundStyle(CheinPaper.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(items[slot].1.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinPaper.ink2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.bottom, 16)
            }
            Button(action: {
                guard let id = topic.topicID else {
                    // A captured sample ticket only confirms the pick (zzz-r2-1219f-a.js `ttk-pick`).
                    session.report(L17Copy("已选择「\(topic.title.zh)」", "Chose “\(topic.title.en)”"))
                    return
                }
                L17Handoff.topicID = id
                session.go(CheinLink.to("topic-detail"), params: ["id": id])
            }) {
                Text(L17Copy("选择这张", "Choose").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.onPrimary)
                    .padding(.horizontal, 20)
                    .frame(minHeight: 52)
                    .background(CheinPaper.primary, in: Capsule())
            }
            .buttonStyle(L17TdPressStyle())
            .accessibilityLabel(Text(L17Copy("选择 \(topic.title.zh)", "Choose \(topic.title.en)").text(lang)))
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
    }
}

/// One stamp ticket on 主题票: a live topic, or a captured sample ticket (no topic behind it).
struct L17TicketCard: Identifiable {
    let id: String
    let title: CheinCopy
    let city: CheinCopy
    let place: CheinCopy
    let cover: String?
    let symbol: String
    let desc: CheinCopy
    let stats: [(String, CheinCopy)]
    /// The topic 选择这张 opens; nil for a captured sample ticket.
    let topicID: String?

    /// A live topic always unfolds (选择这张); a sample ticket only with copy (TTK: 末日寒冬 and 一猫三主).
    var opens: Bool { topicID != nil || !stats.isEmpty || !desc.zh.isEmpty }

    /// zzz-r2-1219f-a.js `TTK` (captured topic-tickets shots): five Shanghai tickets, two with copy.
    static let samples: [L17TicketCard] = {
        let city = L17Copy("上海", "Shanghai")
        let stardust = L17Copy("上海 · 星尘", "Shanghai · Stardust")
        let look = L17Copy("星尘", "Stardust")
        func stats(_ minutes: String, _ km: String, _ chapters: String) -> [(String, CheinCopy)] {
            [(minutes, L17Copy("分钟", "min")), (km, L17Copy("公里", "km")), (chapters, L17Copy("章", "ch")), (look.zh, L17Copy("外观", "look"))]
        }
        let none = L17Copy("", "")
        // Captured covers missing from the bundle fall back to a bundled cover of the same story, never a blank card.
        func cover(_ path: String, else fallback: String) -> String { L17Pic.usable(path) ?? fallback }
        return [
            L17TicketCard(id: "ttk-0", title: L17Copy("末日寒冬", "Deep Winter"), city: city, place: stardust, cover: cover("gameplay/cover-9915101.jpg", else: L17Pic.cover("topic-apocalypse-broadcast")), symbol: "snowflake",
                          desc: L17Copy("2043 极寒应急电台：零下 28°C 静安热网红警，05:40 维护窗口倒计时", "2043 deep-freeze emergency radio: −28°C, the Jing'an heat grid on red alert, counting down to the 05:40 maintenance window"),
                          stats: stats("120", "1.53", "12"), topicID: nil),
            L17TicketCard(id: "ttk-1", title: L17Copy("一猫三主", "One Cat, Three Owners"), city: city, place: stardust, cover: "gameplay/cover-9914601.jpg", symbol: "cat",
                          desc: L17Copy("借一只在三条街干饭的胖猫，慢逛徐汇梧桐区的红砖洋房与老弄堂", "Follow a chubby cat that eats on three streets through Xuhui's red-brick villas and old lanes"),
                          stats: stats("85", "1.38", "6"), topicID: nil),
            L17TicketCard(id: "ttk-2", title: L17Copy("冒牌货", "The Impostor"), city: city, place: stardust, cover: cover("gameplay/cover-9914501.jpg", else: L17Pic.cover("topic-fe-friends")), symbol: "theatermasks", desc: none, stats: [], topicID: nil),
            L17TicketCard(id: "ttk-3", title: L17Copy("陌生同学", "Strange Classmates"), city: city, place: stardust, cover: cover("gameplay/cover-9914401.jpg", else: L17Pic.cover("topic-shanghai-slice")), symbol: "person.2", desc: none, stats: [], topicID: nil),
            L17TicketCard(id: "ttk-4", title: L17Copy("旧物罢工", "Old Things on Strike"), city: city, place: L17Copy("上海 · 城市", "Shanghai · City"), cover: "gameplay/cover-9914301.jpg", symbol: "shippingbox", desc: none, stats: [], topicID: nil)
        ]
    }()
}

/// `.r2a-tk .r2-stamp` (`filter:none`): the perforated paper frame of `CheinPaperStamp` without its drop shadow,
/// filling the ticket's width at a fixed ratio. Kit request: a `shadow: false` option on `CheinPaperStamp`.
private struct L17TkStamp<Picture: View>: View {
    let ratio: CGFloat
    @ViewBuilder let picture: () -> Picture

    var body: some View {
        Color.clear
            .aspectRatio(ratio, contentMode: .fit)
            .overlay { picture() }
            .clipped()
            .overlay(Rectangle().strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
            .padding(9)
            .background(CheinPaper.stampPaper)
            .mask(CheinPerforatedEdge(hole: 3.6, pitch: 10).fill(style: FillStyle(eoFill: true)))
            .accessibilityHidden(true)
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

// MARK: - text size (zz-opt.js tto-textsize; the run history is in L17Runs.swift)

struct L17TextSizeSheet: View {
    @Binding var session: L17Session
    @ObservedObject private var reading = L17Reading.shared
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The reading size only ever enlarges the system text size (`max`), never shrinks it.
    @Environment(\.dynamicTypeSize) private var typeSize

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
        .environment(\.dynamicTypeSize, max(typeSize, reading.size))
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

#Preview("topic-detail · parity 1220") {
    L17TopicsScreen(pageID: "topic-detail", state: "normal")
        .preferredColorScheme(.dark)
}

// MARK: - 详情 / 剧情 / 路线 strip (proto `.seg.cyt.cyt-fill` inside `.r2a-segw`)

/// Three equal columns on the card fill; the selected label is ink with a 36 × 3 pt ink bar under it, the others ink2.
private struct L17TdSegment: View {
    let titles: [CheinCopy]
    @Binding var selection: Int
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                let on = selection == index
                Button(action: {
                    guard selection != index else { return }
                    selection = index
                    taps += 1
                }) {
                    VStack(spacing: 6) {
                        Text(titles[index].text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(on ? CheinPaper.ink : CheinPaper.ink2)
                            .multilineTextAlignment(.center)
                            .l17OneLine()
                        Capsule()
                            .fill(on ? CheinPaper.ink : Color.clear)
                            .frame(width: 36, height: 3)
                    }
                    .padding(.top, 12)
                    .padding(.bottom, 4)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityAddTraits(on ? [.isSelected, .isHeader] : [])
            }
        }
        .background(CheinPaper.card)
        .animation(CheinMotion.push, value: selection)
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityElement(children: .contain)
    }
}

#Preview("topic-detail · applied · parity 1220") {
    L17TopicsScreen(pageID: "topic-detail", state: "applied")
        .preferredColorScheme(.dark)
}

#Preview("topic-detail · club-session") {
    L17TopicsScreen(pageID: "topic-detail", state: "club-session")
        .preferredColorScheme(.dark)
}

#Preview("topic-detail · club-ended") {
    L17TopicsScreen(pageID: "topic-detail", state: "club-ended")
        .preferredColorScheme(.dark)
}

#Preview("topic-detail · prep-done") {
    L17TopicsScreen(pageID: "topic-detail", state: "prep-done")
        .preferredColorScheme(.dark)
}

#Preview("topic-detail · prep-error") {
    L17TopicsScreen(pageID: "topic-detail", state: "prep-error")
        .preferredColorScheme(.dark)
}

#Preview("topic-detail · prep-loading") {
    L17TopicsScreen(pageID: "topic-detail", state: "prep-loading")
        .preferredColorScheme(.dark)
}

#Preview("topic-detail · prep-night") {
    L17TopicsScreen(pageID: "topic-detail", state: "prep-night")
        .preferredColorScheme(.dark)
}

#Preview("topic-detail · prep-refused") {
    L17TopicsScreen(pageID: "topic-detail", state: "prep-refused")
        .preferredColorScheme(.dark)
}

#Preview("topic-tickets · open") {
    L17TopicsScreen(pageID: "topic-tickets", state: "open")
        .preferredColorScheme(.dark)
}

// MARK: - club meetup block (zz-bets-clubs/event.js)

/// The prototype meetup: `X.AV` faces, `X.PEOPLE` and the ended meetup's photo wall (sample path only — the meetup
/// itself and its state come from L08).
enum L17TdClub {
    static let faces: [String] = [
        "clubs-b/memoji-1.webp", "clubs-b/memoji-2.webp", "clubs-b/memoji-3.webp", "avatar.jpg", "clubs-b/d_profile.webp"
    ]
    static let allFaces: [String] = faces + ["city-camera.jpg", "flavor-tour.jpg", "treasure-hunter.jpg"]
    static let people: [String] = ["阿柚", "老周", "小满", "Kiki", "夜猫子", "林夏", "Momo", "周一一", "小鹿", "阿哲", "Leo", "豆豆"]
    static let wall: [String] = ["fe-night.jpg", "shanghai-slice.jpg", "city-camera.jpg", "flavor-tour.jpg", "treasure-hunter.jpg", "midlife-day.jpg"]
}

/// `.bc-faces`: overlapping 30 pt round avatars ringed in the page ground, then a `+n` bubble.
struct L17TdFaces: View {
    let paths: [String]
    var more: Int = 0
    var side: CGFloat = 30

    var body: some View {
        HStack(spacing: -side * 0.28) {
            ForEach(Array(paths.prefix(6).enumerated()), id: \.offset) { _, path in
                L17Mark(symbol: "person.fill", picture: path)
                    .frame(width: side, height: side)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(CheinPaper.ground, lineWidth: 2))
            }
            if more > 0 {
                Text(verbatim: "+\(more)")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                    .frame(width: side, height: side)
                    .background(CheinPaper.raised, in: Circle())
                    .overlay(Circle().strokeBorder(CheinPaper.ground, lineWidth: 2))
            }
        }
        .accessibilityHidden(true)
    }
}

/// `ev-guests`: 谁会去 — the meetup's people, the host first.
struct L17GuestsSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L17SheetHeader(title: L17Copy("谁会去", "Who's going"), onClose: { session.dismissSheet() })
                    .padding(.bottom, L17Metric.tight)
                ForEach(L17TdClub.people.indices, id: \.self) { index in
                    let name = L17TdClub.people[index]
                    HStack(spacing: 12) {
                        L17Mark(symbol: "person.fill", picture: L17TdClub.allFaces[index % L17TdClub.allFaces.count])
                            .frame(width: 36, height: 36)
                            .clipShape(Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: name)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                            if index == 0 {
                                Text(L17Copy("主理人", "Host").text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinPaper.ink2)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                    .padding(.horizontal, L17Metric.tight)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(L17Metric.inset)
        }
        .background(CheinPaper.ground.ignoresSafeArea())
    }
}

// MARK: - theme page: 合作伙伴, the author, the author's own actions (live; as TopicDetailView lineup / graduate / transfer)

/// One 合作伙伴 row: the topic's club first, then the stops' shops (`TopicXcxFacts.lineup`).
public struct L17LivePartner: Identifiable, Equatable, Sendable {
    public enum Kind: Sendable, Equatable { case club, shop }
    public let kind: Kind
    /// The club id, or the shop owner's member id; 0 when the server sent none.
    public let serverID: Int
    public let name: String
    /// True when this build has a page for it; otherwise the row shows without a way in.
    public let opens: Bool
    public var id: String { "\(kind == .club ? "club" : "shop")-\(serverID)-\(name)" }

    public init(kind: Kind, serverID: Int, name: String, opens: Bool) {
        self.kind = kind
        self.serverID = serverID
        self.name = name
        self.opens = opens
    }
}

/// A club the author owns that can take the theme over.
public struct L17LiveHostClub: Identifiable, Equatable, Sendable {
    public let id: Int
    public let name: String
    public init(id: Int, name: String) {
        self.id = id
        self.name = name
    }
}

public enum L17HostClubsRead: Equatable, Sendable {
    case clubs([L17LiveHostClub])
    case failed
}

/// What the author may do on their own theme; both false for everyone else.
public struct L17LiveOwnerFacts: Equatable, Sendable {
    /// The author, the theme is in Beta and the write is admitted.
    public let graduates: Bool
    /// The author and the hand-over is admitted.
    public let transfers: Bool
    public init(graduates: Bool, transfers: Bool) {
        self.graduates = graduates
        self.transfers = transfers
    }
    public static let hidden: L17LiveOwnerFacts = L17LiveOwnerFacts(graduates: false, transfers: false)
}

public enum L17OwnerWrite: Equatable, Sendable {
    /// The server confirmed; a hand-over carries the new draft's id.
    case done(newTopicID: Int?)
    /// The server said no, with its own sentence when it sent one.
    case refused(String?)
    /// Nothing was sent: the author can try again.
    case notSent
    /// Sent without a clear answer: the page reads the theme again before another try.
    case unclear
}

@MainActor
public protocol L17TopicLineupData: AnyObject {
    /// From the theme read last; empty hides 合作伙伴.
    func l17Partners(topicID: Int) -> [L17LivePartner]
    /// The app's page for a shop, by its owner's member id; nil when this build has none.
    func l17ShopPage(memberID: Int) -> AnyView?
    /// A member author whose profile this build can open; nil leaves the name without a way in.
    func l17AuthorMemberID(topicID: Int) -> Int?
    func l17OwnerFacts(topicID: Int) -> L17LiveOwnerFacts
    /// The clubs the signed-in author owns.
    func l17HostClubs() async -> L17HostClubsRead
    func l17Graduate(topicID: Int) async -> L17OwnerWrite
    func l17Transfer(topicID: Int, clubID: Int) async -> L17OwnerWrite
}

@MainActor
enum L17TopicLineup {
    /// The live provider when it also serves these parts. A DEBUG `@live` sample does not: they stay hidden.
    static var provider: (any L17TopicLineupData)? { L17Live.provider as? any L17TopicLineupData }
}

// MARK: Rules (no drawing; unit-tested)

enum L17TopicLineupRules {
    /// The MP shows at most 6 clubs; blank names are left out.
    static let clubLimit: Int = 6

    static func role(_ partner: L17LivePartner) -> CheinCopy {
        partner.kind == .club ? L17Copy("俱乐部", "Club") : L17Copy("合作商家", "Partner shop")
    }

    static func hostClubs(_ clubs: [L17LiveHostClub]) -> [L17LiveHostClub] {
        let named: [L17LiveHostClub] = clubs.filter { $0.id > 0 && !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return Array(named.prefix(clubLimit))
    }

    /// `member-profile` params for a live member id; nil without one.
    static func memberParams(_ memberID: Int?) -> [String: String]? {
        guard let memberID, memberID > 0 else { return nil }
        return ["id": String(memberID)]
    }

    /// `club-detail` params for a club id; nil without one.
    static func clubParams(_ clubID: Int) -> [String: String]? {
        clubID > 0 ? ["id": String(clubID), "clubId": String(clubID)] : nil
    }

    /// The server's short sentence on the Chinese page; our own line in English, and whenever the server sent no
    /// sentence (blank, too long, or no Chinese in it, such as a code).
    static func refusal(_ server: String?, ours: CheinCopy) -> CheinCopy {
        let text: String = (server ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let chinese: Bool = text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
        guard chinese, text.count <= 80 else { return ours }
        return CheinCopy(zh: text, en: ours.en)
    }

    static func transferTitle(club: String) -> CheinCopy {
        L17Copy("移交给「\(club)」？", "Hand over to \(club)?")
    }

    static func transferMessage(club: String) -> CheinCopy {
        L17Copy("将为「\(club)」生成一份新的城市定向草稿，由俱乐部带队。本主题会下架，已售出的票仍然有效。",
                "A new City Orienteering draft is made for \(club) to lead. This theme comes off sale; tickets already sold stay valid.")
    }

    /// The draft a hand-over made, opened in its edit page; nil without an id.
    static func draftParams(_ newTopicID: Int?) -> [String: String]? {
        guard let newTopicID, newTopicID > 0 else { return nil }
        return ["id": "live-topic-\(newTopicID)", "topicId": String(newTopicID)]
    }
}

/// The page's ways out to a partner: a club opens club-detail, a shop opens the app's shop page in a sheet.
struct L17TopicShopPage: Identifiable {
    let id: Int
    let page: AnyView
}

/// 合作伙伴 on a live theme (`TopicXcxLineup`): the club opens its page, a shop opens the app's shop page. Rows this
/// build cannot open show without a chevron. Nothing shows when the theme names no partner.
struct L17TopicPartnersSection: View {
    let partners: [L17LivePartner]
    @Binding var session: L17Session
    let onShop: (Int) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if !partners.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                CheinPaperSection(L17Copy("合作伙伴", "Partners").text(lang))
                CheinPaperList {
                    ForEach(Array(partners.enumerated()), id: \.element.id) { index, partner in
                        row(partner, first: index == 0)
                    }
                }
            }
        }
    }

    private func action(_ partner: L17LivePartner) -> (() -> Void)? {
        guard partner.opens else { return nil }
        switch partner.kind {
        case .club:
            guard let params = L17TopicLineupRules.clubParams(partner.serverID) else { return nil }
            return { session.go(CheinLink.to("club-detail"), params: params) }
        case .shop:
            guard partner.serverID > 0 else { return nil }
            let id: Int = partner.serverID
            return { onShop(id) }
        }
    }

    private func row(_ partner: L17LivePartner, first: Bool) -> some View {
        let open: (() -> Void)? = action(partner)
        let symbol: String = partner.kind == .club ? "person.3" : "storefront"
        return CheinPaperRow(partner.name, subtitle: L17TopicLineupRules.role(partner).text(lang), chevron: open != nil,
                             separator: first ? nil : 70, action: open) {
            CheinPaperLeadIcon(symbol)
                .accessibilityHidden(true)
        }
    }
}

/// The author's own actions on a live theme (TopicDetailView `heroMetaStrip`): 转为正式主题 while in Beta, and 移交给俱乐部
/// when the author owns a club. One request per tap; success only after the server confirmed; an unclear answer
/// reads the theme again before another try.
struct L17TopicOwnerSection: View {
    let topicID: Int
    let facts: L17LiveOwnerFacts
    let data: any L17TopicLineupData
    @Binding var session: L17Session
    /// Reads the theme again; true when the server answered.
    let readAgain: () async -> Bool
    @Environment(\.cheinLang) private var lang

    private enum Clubs: Equatable { case loading, loaded([L17LiveHostClub]), failed }

    @State private var clubs: Clubs = .loading
    @State private var busy = false
    @State private var asksGraduate = false
    @State private var picksClub = false
    @State private var club: L17LiveHostClub?
    @State private var notice: CheinCopy?
    @State private var draft: Int?
    /// A hand-over was confirmed on this page: it is never sent a second time from here (MP BL-201).
    @State private var transferred = false

    private var account: String { L17Live.provider?.l17AccountKey ?? "guest" }
    private var readKey: String { "\(topicID)-\(account)-\(facts.transfers)" }

    private var hostClubs: [L17LiveHostClub] {
        if case .loaded(let rows) = clubs { return rows }
        return []
    }

    private var showsTransfer: Bool {
        guard facts.transfers else { return false }
        if transferred { return true }
        switch clubs {
        case .loading: return false
        case .failed: return true
        case .loaded(let rows): return !rows.isEmpty
        }
    }

    var body: some View {
        // Always one view, also with no row to show: `.task` below reads the clubs, and an empty Group never runs it.
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 0).accessibilityHidden(true)
            if facts.graduates || showsTransfer {
                VStack(alignment: .leading, spacing: 0) {
                    CheinPaperSection(L17Copy("作者管理", "Your theme").text(lang))
                    CheinPaperList { rows }
                }
            }
        }
        .task(id: readKey) { await readClubs() }
        .alert(L17Copy("转为正式主题？", "Take this theme out of Beta?").text(lang), isPresented: $asksGraduate) {
            Button(L17Copy("取消", "Cancel").text(lang), role: .cancel) {}
            Button(L17Copy("转为正式", "Leave Beta").text(lang)) { graduate() }
        } message: {
            Text(L17Copy("Beta 标记会去掉。内容、已售出的票和进行中的游玩不受影响。",
                         "The Beta tag is removed. Content, sold tickets and runs in progress stay as they are.").text(lang))
        }
        .cheinActions(L17Copy("选择承接俱乐部", "Choose a club").text(lang), isPresented: $picksClub, actions: clubActions,
                      cancel: L17Copy("取消", "Cancel").text(lang))
        .alert(L17TopicLineupRules.transferTitle(club: club?.name ?? "").text(lang),
               isPresented: Binding(get: { club != nil }, set: { if !$0 { club = nil } })) {
            Button(L17Copy("取消", "Cancel").text(lang), role: .cancel) { club = nil }
            Button(L17Copy("确认移交", "Hand over").text(lang)) {
                if let picked = club { transfer(picked) }
                club = nil
            }
        } message: {
            Text(L17TopicLineupRules.transferMessage(club: club?.name ?? "").text(lang))
        }
        .alert(notice?.text(lang) ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button(L17Copy("知道了", "OK").text(lang), role: .cancel) {}
        }
        .alert(L17Copy("已移交", "Handed over").text(lang), isPresented: Binding(get: { draft != nil }, set: { if !$0 { draft = nil } })) {
            Button(L17Copy("稍后", "Later").text(lang), role: .cancel) {}
            Button(L17Copy("去配置", "Set up").text(lang)) {
                if let id = draft, L17TopicLineupRules.draftParams(id) != nil {
                    session.go("project-edit", params: ["id": "live-topic-\(id)", "topicId": String(id)])
                }
            }
        } message: {
            Text(L17Copy("新的城市定向草稿已生成，去配置票种并邀请俱乐部承接。", "The new City Orienteering draft is ready. Set up its tickets and invite the club.").text(lang))
        }
    }

    @ViewBuilder private var rows: some View {
        if facts.graduates {
            CheinPaperRow(L17Copy("转为正式主题", "Leave Beta").text(lang),
                          subtitle: busy ? L17Copy("正在处理…", "Working…").text(lang) : L17Copy("当前为 Beta", "Currently in Beta").text(lang),
                          chevron: false, action: busy ? nil : { asksGraduate = true }) {
                CheinPaperLeadIcon("checkmark.seal")
            }
        }
        if showsTransfer {
            CheinPaperRow(L17Copy("移交给俱乐部承接", "Hand over to a club").text(lang), subtitle: transferLine.text(lang),
                          chevron: false, separator: facts.graduates ? 70 : nil, action: busy ? nil : { openClubs() }) {
                CheinPaperLeadIcon("arrow.right.arrow.left")
            }
        }
    }

    private var transferLine: CheinCopy {
        if busy { return L17Copy("正在处理…", "Working…") }
        if transferred { return L17Copy("已移交，请到新草稿继续", "Handed over. Continue in the new draft") }
        if clubs == .failed { return L17Copy("俱乐部没有加载，点按重试", "Clubs didn't load. Tap to try again") }
        return L17Copy("由你的俱乐部带队", "Your club leads it")
    }

    private func readClubs() async {
        guard facts.transfers else { return }
        let asked: String = readKey
        if clubs == .failed { clubs = .loading }
        let read: L17HostClubsRead = await data.l17HostClubs()
        // Another account or theme meanwhile: this answer is not theirs.
        guard asked == readKey, !Task.isCancelled else { return }
        switch read {
        case .clubs(let rows): clubs = .loaded(L17TopicLineupRules.hostClubs(rows))
        case .failed: clubs = .failed
        }
    }

    private func openClubs() {
        guard !busy else { return }
        if transferred {
            notice = L17Copy("已移交，请到新草稿继续配置", "Already handed over. Continue in the new draft")
            return
        }
        if clubs == .failed {
            Task { await readClubs() }
            return
        }
        guard !hostClubs.isEmpty else { return }
        picksClub = true
    }

    private var clubActions: [CheinPopupAction] {
        hostClubs.map { (item: L17LiveHostClub) -> CheinPopupAction in CheinPopupAction(item.name) { pick(item) } }
    }

    /// The club list is still closing: the confirmation waits for it, or it is dropped (QA-386).
    private func pick(_ item: L17LiveHostClub) {
        Task { @MainActor in
            await CheinSystemPopupGate.closed()
            club = item
        }
    }

    private func graduate() {
        guard !busy else { return }
        busy = true
        let asked: String = account
        Task { @MainActor in
            let outcome: L17OwnerWrite = await data.l17Graduate(topicID: topicID)
            guard asked == account else { busy = false; return }
            await finish(outcome, ours: L17Copy("没能转为正式主题", "Couldn't take the theme out of Beta")) { _ in
                session.report(L17Copy("已转为正式主题", "Out of Beta"), haptic: .success)
            }
        }
    }

    private func transfer(_ picked: L17LiveHostClub) {
        guard !busy, !transferred else { return }
        busy = true
        let asked: String = account
        Task { @MainActor in
            let outcome: L17OwnerWrite = await data.l17Transfer(topicID: topicID, clubID: picked.id)
            guard asked == account else { busy = false; return }
            await finish(outcome, ours: L17Copy("没能移交给俱乐部", "Couldn't hand the theme over")) { newID in
                transferred = true
                if L17TopicLineupRules.draftParams(newID) != nil { draft = newID }
                else { session.report(L17Copy("已移交", "Handed over"), haptic: .success) }
            }
        }
    }

    private func finish(_ outcome: L17OwnerWrite, ours: CheinCopy, done: (Int?) -> Void) async {
        switch outcome {
        case .done(let newID):
            done(newID)
            _ = await readAgain()
        case .refused(let server):
            session.report(L17TopicLineupRules.refusal(server, ours: ours), haptic: .error)
        case .notSent:
            session.report(L17Copy("没有发送，请重试", "Not sent. Try again"), haptic: .warning)
        case .unclear:
            // Read first: the next tap sees what the server now has.
            _ = await readAgain()
            notice = L17Copy("结果未确认，已重新读取主题", "Couldn't confirm. The theme was read again")
        }
        busy = false
    }
}
