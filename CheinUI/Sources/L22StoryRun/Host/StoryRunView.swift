#if canImport(UIKit)
import CheinDesign
import SRCore
import SRQuestions
import SRSkins
import SRStory
import SwiftUI

/// 掷骰一局的总入口：票夹那一屏起的进场（不是从票夹来的是飞行） → 开局 → 路线地图 → 第一章的封面 → 故事（题、路上那一掷、支线、恢复球都盖在上面）→ 结尾 → 结局 → 走过的路线 → 护照。
/// 一个账号的一局用一个，换账号、换局加 `.id`。没开掷骰的主题同样能走，只是没有骰子那几步。
/// 自己不联网、不算输赢：骰子问 `store`，走站和答题问 `source`。
public struct StoryRunView: View {
    private let source: any StoryRunSource, store: RunStore, look: Look, palette: Palette, picked: String?
    private let actions: StoryRunActions, haptics: Bool, outbox: any QZOutbox, launch: StoryRunLaunch?

    @State private var host = StoryHost()
    /// 进场走完了；没走完时底下那一屏跟着它的镜头。
    @State private var hasEntered = false
    /// 底下那一屏自己的开场演完、站定了，进场才往下露。
    @State private var isSettled = false
    @State private var lens = StoryEntranceLens()
    @State private var reach = StoryPageReach()
    /// 结局上「收下」那行字走到纪念卡上面去。
    @Namespace private var titles
    /// 陪着的那只。进了故事才有，一局一只，不能中途换。
    @State private var buddy: StoryHostPet?
    /// 做完的题的记号在屏幕哪里，成品往那里飞。
    /// 这一次进来做完的。重进以后从主机给的答案画。
    @State private var kept: [Int: Kept] = [:]
    /// 刚答对、还没按「继续」的那一份。
    @State private var passed: (stop: Int, one: Kept)?
    /// 打开过的题。返回时只藏起来，摆好的东西还在。
    @State private var opened: Opened?
    @State private var veil = QZStoryVeil.none
    /// 按了返回，题正收回成故事里那几句。
    @State private var isReturning = false
    /// 掷骰里按了返回，骰子正缩回故事里。
    @State private var isRetreating = false
    /// 题把整屏换了底色，顶栏和状态栏跟着换。
    @State private var bar: QZBarColors?
    /// 新题面没起来的那几站，这一次进来都用现有的画面。
    @State private var given: Set<Int> = []
    @State private var isDragging = false
    @State private var isWorking = false
    /// 要等服务器的三件事，和答完以后的重读。
    @State private var posts = StoryRunPosts()
    /// 正在问到没到的那一站，等到什么样子了。
    @State private var arriving: (stop: Int, look: StoryWaitLook)?
    /// 正在要提示的那道题，同上。
    @State private var hinting: (stop: Int, look: StoryWaitLook)?
    /// 只在这一局里听网断没断。
    @State private var net = StoryNetMonitor()
    /// 网好了几回，说给停在「没送到」的题听。
    @State private var netBacks = 0
    /// 正读着的时候网通了：这一次没读出来就再读一次。
    @State private var isEnterOwed = false
    /// 哪一站点「我已到达」时没连上。
    @State private var cut: Int?
    /// 一共打开过几次题，认得出进度是给哪一次的。
    @State private var turns = 0
    /// 掷完了，倒下去的那一页正在立起来。
    @State private var isStanding = false
    @State private var isWithPet = false
    /// 点了宠物头像，它还没备好：先记着。
    @State private var knock = StoryPetKnock()
    /// 提前备好的骰子数字，这一局里一直拿着。
    @State private var warm: AnyObject?
    /// 骰子备过了（没有显卡也算）。开局前先等它，落地就能掷。
    @State private var isWarm = false
    @State private var isReading = false
    /// 护照里写什么，结局一出来就开始备。
    @State private var passport: SRPassportContent?
    /// 护照上的图到了几张、内容写过几版。
    @State private var passportPictures: [URL: CGImage] = [:]
    @State private var passportLate = 0
    /// 护照合上了，票夹那一屏正盖回来。
    @State private var isGoingHome = false
    /// 第一章的封面正在淡出；故事已经在它底下。
    @State private var isGateLeaving = false
    /// 封面正盖上来，地图还在它底下；盖满了再撤。
    @State private var isRouteUnder = false
    /// 封面上那行章名在哪；它正往第一章的标题走时，`walk` 里是从哪到哪。
    @State private var gateTitle = CGRect.zero
    @State private var walk: (from: CGRect, to: CGRect?)?
    @State private var screen = CGSize(width: 402, height: 874)
    @State private var insets = EdgeInsets()
    @State private var sideTries: [String: Int] = [:]
    /// 没有掷骰的局，打开着的那道题。
    @State private var desks: [Int: QZStepDesk] = [:]
    @State private var pets = PetSheetStore()
    @StateObject private var feel: StoryHostFeel
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.cheinLang) private var lang

    private struct Opened {
        var stop: Int, ask: StoryRunQuestion
        /// 打开那一刻正在读的字，题从它们里面长出来。
        var glyphs: [QZGlyph] = []
        /// 没有掷骰的局，打开时判到哪了。
        var judge: QZJudge?
        /// 第几次打开的。换了一份题面也算新的一次。
        var turn = 0
        /// 玩家动过手了：后到的进度不许换掉他摆的。
        var isTouched = false
        var end: CGPoint? { glyphs.last.map { CGPoint(x: $0.x + $0.width, y: $0.top + $0.height / 2) } }
    }
    private struct Kept { var question: QZQuestion, answer: QZPayload, word: String? = nil }
    @ScaledMetric(relativeTo: .body) private var em = 17.0

    /// - picked: 玩家在「我的伙伴」里选的。这一局已经开始就用开始时那只。
    /// - haptics: 设置里的震动开关。
    /// - launch: 从票夹点进来的带着票夹那一屏，先放这一套的进场；没有就是现在的飞行。
    public init(source: any StoryRunSource, store: RunStore, look: Look, palette: Palette, picked: String?, haptics: Bool = true,
                outbox: any QZOutbox = QZFileOutbox.standard(), launch: StoryRunLaunch? = nil, actions: StoryRunActions) {
        self.source = source; self.store = store; self.look = look; self.palette = palette; self.picked = picked
        self.haptics = haptics; self.outbox = outbox; self.actions = actions; self.launch = launch
        _feel = StateObject(wrappedValue: StoryHostFeel(look: look, isEnabled: haptics))
    }

    private var run: RunState? { store.run }
    private var page: StoryRunPage { source.page }
    private var runKey: StoryRunKey { StoryRunKey(account: page.account, run: run?.sessionId ?? page.run) }
    private var scope: String { "\(page.account ?? "")|\(run?.sessionId ?? page.run ?? "")" }
    private var pet: Pet { .current(run: run, picked: picked) }
    private var skin: Skin { .of(look, palette) }
    private var chapters: [StoryChapter] { StoryWeave.chapters(StoryWeave.walked(page.chapters, run: run, kept: Set(kept.keys)).map(echoed), run: run, sideAnswer: page.sideSaid.map { .said([$0]) } ?? .none) }
    private var snapshot: StoryRunSnapshot { StoryRunSnapshot(store.snapshot ?? .off, picked: picked, finished: page.isFinished) }
    private var ending: StoryEnding { StoryWeave.ending(page.ending ?? StoryEnding(id: "", name: "", blocks: [], perfect: nil), run: run) }
    private var rolls: [DieResult] { [run?.start, run?.mid, run?.end].compactMap { $0 } }

    public var body: some View {
        guided
        .task(id: isEnded ? (page.tools == nil ? 1 : 2) : 0) { await pack() }
        .onChange(of: host.seen) { _, seen in if run != nil, seen != .init(), let placeScope { StorySeenDefaults().save(seen, placeScope) } }
        .onAppear { posts.isHere = true; if store.snapshot != .off { net.start() } }
        .onChange(of: store.snapshot == .off, initial: true) { _, isPlain in if isPlain { net.stop() } else { net.start() } }
        .onChange(of: net.backs) { netBack() }
        .onDisappear { net.stop(); posts.leave(); feel.stop(); buddy?.stage.shutdown() }
    }
    /// 进场盖在最上面，底下那一屏早早备着。
    private var stacked: some View {
        ZStack {
            // 从一屏到下一屏之间，露出来的永远是这一套的底色，不是系统的白
            (isEntering ? Color.black : Color(skin.ground)).ignoresSafeArea()
            screens.environment(\.srHushed, isEntering).environment(\.srEntrance, lens).accessibilityHidden(isEntering)
            if isEntering, let launch {
                StoryEntranceView(input: launch.input, plan: StoryEntrancePlan(look, palette, reduced: reduced || voiceOver), lens: lens, skin: skin, canReveal: host.stage != .flight && isSettled,
                                  failed: isFailed, retry: { Task { await enter() } }, leave: actions.leave) { hasEntered = true }
            }
            if isGoingHome { homeward }
        }
    }
    private var guided: some View {
        stacked
        .background { GeometryReader { g in Color.clear.onAppear { screen = g.size }.onChange(of: g.size) { _, new in screen = new } }.ignoresSafeArea() }
        .background { GeometryReader { g in Color.clear.onChange(of: g.safeAreaInsets, initial: true) { _, new in insets = new } } }
        .environment(\.storySkin, StorySkin(look, palette))
        .preferredColorScheme(isPale ? .light : .dark)
        // 主机读过一次才进来的，不再读第二次
        .task { await enter() }
        .task(id: run == nil) { if run != nil, !isWarm { warm = await StoryHostWarm.dice(look, palette); isWarm = true } }
        .task(id: ahead) { if let ahead { await QZQuestionWarm.ready(ahead, look: look) } }
        .task(id: host.stage == .flight) {
            guard host.stage != .flight, !isSettled else { return }
            // 掷骰那一屏落地、站好要 0.9 秒左右；别的一出来就是好的
            try? await Task.sleep(for: .seconds(host.stage == .opening ? 1.1 : 0.2))
            if !Task.isCancelled { isSettled = true }
        }
        .onChange(of: phase) { _, now in
            guard now == .active else { return }
            net.look()
            if host.stage != .flight { Task { await reload(); host.changed(run) } }
        }
        .onChange(of: run?.stat) { old, new in if !isRolling, host.cover != .heal { feel.changed(from: old, to: new) } }
        .onChange(of: page.tools?.names, initial: true) { _, names in feel.know(names ?? StoryStatNames(), caps: run?.caps) }
        .onChange(of: host.stage, initial: true) { _, _ in accompany() }
        .onChange(of: run?.stateVersion) { _, _ in accompany() }
        .onChange(of: run.flatMap { source.metersLeft($0.road.now) }) { _, _ in accompany() }
    }

    /// 票夹那一屏。不是从票夹来的就是黑的。
    @ViewBuilder private var homeward: some View {
        Group {
            if let one = launch?.input { Image(decorative: one.page, scale: one.scale).resizable().frame(width: one.size.width, height: one.size.height) } else { Color.black }
        }
        .ignoresSafeArea().transition(.opacity)
    }
    private func pack() async {
        guard isEnded else { return }
        // 从票夹重开时背包那一份还在路上：它一到这里会重来一遍；等两秒还没有，就先写别的
        if page.tools == nil { try? await Task.sleep(for: .seconds(2)) }
        guard !Task.isCancelled else { return }
        let still = StoryPassport.draw(StoryHostPetFrame(pets: pets, sheet: PetSheet(pet, .cheer, .stage), reduced: true).frame(width: 110))
        func write() {
            passportLate += 1
            passport = StoryPassport.content(page, run, ending: ending, spot: { source.radar($0)?.stop }, pet: still, cover: launch?.input.cover, pictures: passportPictures, late: passportLate)
        }
        write()
        // 图来得密的时候攒一攒再换，不一张重画一遍
        var last = Date.now, isBehind = false
        await StoryPassport.pictures(page, run, but: Set(passportPictures.keys)) { url, image in
            passportPictures[url] = image; isBehind = true
            guard Date.now.timeIntervalSince(last) > 0.6 else { return }
            write(); last = .now; isBehind = false
        }
        if isBehind, !Task.isCancelled { write() }
    }

    private var isEnded: Bool { [.ending, .road, .passport].contains(host.stage) }
    private var isEntering: Bool { launch != nil && !hasEntered }
    private var isFailed: Bool { !isReading && isBlank }
    /// 这一局还没读出来。
    private var isBlank: Bool { store.snapshot == nil || page.chapters.isEmpty }

    private var screens: some View {
        ZStack {
            stage
            if host.stage == .gate || isGateLeaving, let first = chapters.first {
                StoryChapterGate(chapter: first, stopCount: first.stops.count, images: page.chapterImages,
                                 topicTitle: page.title, summary: page.summary, advances: true, isTitleAway: walk?.to != nil, isHeld: walk != nil && walk?.to == nil,
                                 onEvent: handle, onTitle: { gateTitle = $0 }, onOpen: gateOpened)
            }
            // 地图、封面上也能走开，和网页一样
            if host.stage == .route || host.stage == .gate {
                StoryHostBack(skin: skin, act: actions.leave).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            if let walk, let to = walk.to, let first = chapters.first { StoryTitleWalk(name: first.name, from: walk.from, to: to) { self.walk = nil } }
            if let spot = rolling { duel(spot).id(spot) }
            // 掷骰那一场自己画输赢和加减
            if host.stage == .story, !isRolling { SRFeelOverlay(stage: feel.stage, ink: Color(skin.ink), tint: dotTint, hasStrip: isAsking).ignoresSafeArea() }
        }
    }

    private var isAsking: Bool { switch host.cover { case .stop, .side: true; default: false } }
    private var rolling: RollSpot? { if case .roll(let spot) = host.cover { spot } else { host.stage == .opening ? .start : nil } }
    private var isRolling: Bool { rolling != nil }

    @ViewBuilder private var stage: some View {
        switch host.stage {
        // 四步共用一层背景，天气从头到尾不断、不重画
        case .flight, .opening, .route, .gate:
            ZStack {
                backdrop(BackdropPlace(chapter: 0, credited: host.stage == .flight || host.stage == .gate, isBare: host.stage == .opening || (host.stage == .flight && launch != nil)))
                front
            }
        case .story: story
        case .ending:
            StoryEndingView(ending: ending, said: page.said, roll: run?.end, title: page.title, take: page.card.heading, titleSpace: titles, onEvent: handle)
        case .road:
            if let road = page.endRoute { road { host.roadSeen() } }
        case .passport:
            ZStack {
                Color.black.ignoresSafeArea()
                if let passport { SRPassportView(content: passport, look: look, feel: haptics ? feel.haptics : nil, onDone: goHome) }
            }
        case .card:
            StoryCardView(title: page.title, ending: ending, said: page.said, sideSaid: page.sideSaid, rolls: rolls, pet: pet, extras: card, onAgain: actions.again, onRecord: actions.record, titleSpace: titles, onEvent: handle)
        }
    }

    @ViewBuilder private var front: some View {
        if host.stage == .flight {
            StoryHostFlight(isBare: launch != nil, isReady: isReady, failed: isFailed, pets: pets, pet: pet, skin: skin, reduced: reduced,
                            retry: { Task { await enter() } }, onLanded: land)
                .overlay(alignment: .topLeading) { if launch == nil { StoryHostBack(skin: skin, act: actions.leave) } }
        } else if host.stage == .route || isRouteUnder, let route = page.route {
            route(routeSeen)
        }
    }

    private func backdrop(_ place: BackdropPlace) -> SkinBackdrop { SkinBackdrop(skin: skin, reducedMotion: reduced, place: place) }
    private var card: StoryCardExtras {
        var c = page.card
        c.serial = c.serial ?? run?.card?.serial
        return c
    }

    // MARK: 进来

    private func enter() async {
        isReading = true
        if store.snapshot == nil { await reload() } else { await source.refresh() }
        isReading = false
        guard isEnterOwed else { return }
        isEnterOwed = false
        if posts.isHere, isBlank { await enter() }
    }

    /// 网从断到通了：整局没读出来就自己再读一次；题停在「没送到」由题自己交。别的不替玩家点，只把「没连上」收掉。
    private func netBack() {
        cut = nil
        switch StoryNetWatch.duty(store.snapshot, isBlank: isBlank) {
        case .none: break
        case .enter: if isReading { isEnterOwed = true } else { Task { await enter() } }
        case .answer: netBacks += 1
        }
    }
    /// 刚才那一下是没连上，不是服务器不收。没开掷骰的主题照旧，不多说。
    private var isCut: Bool { run != nil && (net.isOff || store.failure == .offline) }

    private var placeScope: StoryPlaceScope? { StoryPlaceScope(account: page.account, run: run?.sessionId ?? page.run) }
    /// 正文、这一局、骰子都备好了，飞行才落地。
    private var isReady: Bool { store.snapshot != nil && !page.chapters.isEmpty && (isWarm || run?.phase != .start && run?.phase != .points) }

    /// 开场点过「开始阅读」才会有读到哪的记录，有它就是看完过。
    private func land() {
        host.hasRoute = page.route != nil
        host.landed(store.snapshot, chapters: chapters, finished: page.isFinished, hasOpened: placeScope.flatMap { StoryPlaceDefaults().load($0) } != nil,
                    seen: placeScope.flatMap { StorySeenDefaults().load($0) } ?? .init())
    }

    private func routeSeen() {
        guard host.stage == .route else { return }
        isRouteUnder = true
        host.routeSeen()
        Task {
            try? await Task.sleep(for: .seconds(StoryGateTimeline.enter))
            isRouteUnder = false
        }
    }

    private func gateOpened() {
        if let placeScope, let first = chapters.first { StoryPlaceDefaults().save(.top(first.id), placeScope) }
        isGateLeaving = true
        let walks = !reduced && !voiceOver && gateTitle.width > 0
        if walks { walk = (gateTitle, nil) }
        host.gateOpened(); host.changed(run)
        guard walks else { gateGone(); return }
        // 故事页一直没报标题在哪，就不走了，照常淡掉
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            if walk != nil, walk?.to == nil { walk = nil; gateGone() }
        }
    }

    /// 故事页的标题排好了：封面这才开始淡，章名同时起步。后来位置又变，跟着改。
    private func titlePlaced(_ spot: CGRect) {
        guard let from = walk?.from, spot.width > 0 else { return }
        let isFirst = walk?.to == nil
        walk = (from, spot)
        if isFirst { gateGone() }
    }

    /// 封面淡完再拿掉。
    private func gateGone() {
        Task {
            try? await Task.sleep(for: .seconds(StoryGateTimeline.leave))
            isGateLeaving = false
        }
    }

    /// 书退到票背后，票夹那一屏盖回来，再不带动画地换页：底下就是同一页。
    private func goHome() {
        guard !isGoingHome else { return }
        withAnimation(.linear(duration: 0.25)) { isGoingHome = true } completion: { (actions.home ?? actions.leave)() }
    }

    // MARK: 故事

    @ViewBuilder private var story: some View {
        let all = chapters, at = min(host.chapter, all.count - 1)
        if at >= 0 {
            // 头顶那张纸带给这一章的下一站
            let next = nextStop(all), isCarrying = all[at].stops.contains { $0.id == next }
            StoryPageView(chapter: StoryWeave.oneEntry(all[at], next: next, run: run), snapshot: snapshot, onEvent: handle)
                .storyPage(StoryPageContext(
                    next: at + 1 < all.count ? .chapter(number: all[at + 1].number, name: all[at + 1].name) : .ending, theme: page.title,
                    firstStop: all[at].stops.first?.id ?? 1, stopsDone: all.reduce(0) { $0 + $1.stops.filter(\.isDone).count },
                    stops: all[at].stops, pet: buddy.map { AnyView(StoryHostPetCorner(stage: $0.stage, isCarrying: isCarrying)) }, scope: placeScope, reach: reach, busy: store.busy != nil || isWorking,
                    stop: extra, onMap: actions.map, dragging: isDragging, overlay: isRolling ? AnyView(Color.clear.contentShape(Rectangle())) : nil, cover: coverLayer, isCovered: isCovered, isUncovering: isUncovering, isCoverClear: isAsking && bar == nil, barSkin: barSkin,
                    isTextHidden: veil == .all || host.cover == .heal, isToldHidden: veil != .none, onBack: onBack, onNotice: actions.notice,
                    stopsTotal: all.reduce(0) { $0 + $1.stops.count }, nextStop: next, meters: { source.metersLeft($0) }, bearing: { source.bearing($0) },
                    bag: bagCount, onBag: { actions.bag?() }, petFace: petFace, onPet: visitPet, radar: { source.radar($0) }, guide: { source.guide($0) },
                    arriving: walk == nil ? nil : titlePlaced))
                .environment(\.storyEchoMarks, marks(all))
                .storyStampFlights(page.tools, paused: isCovered || isRolling)
                .storyItemNotices(page.tools, paused: isCovered || isRolling)
                // 掷骰时这一页往后倒，成了场地
                .duelPage(isRolling: isRolling && !isStanding, look: DGLook(look), camera: SRRunScene.camera(screen), insets: insets)
            if let buddy { StoryHostPetHand(stage: buddy.stage, isCarrying: isCarrying) }
            if let buddy { StoryHostPetFace(stage: buddy.stage, isOpen: $isWithPet) }
        }
    }

    /// 下一道题，读故事的时候先备着。
    private var ahead: QZQuestion? { nextStop(source.page.chapters).flatMap { source.question($0) }?.question }
    /// 该去的那一站。服务器说了到第几站，就不往回找。
    private func nextStop(_ all: [StoryChapter]) -> Int? {
        let from = run?.road.now ?? 0
        return all.flatMap(\.stops).first { !$0.isDone && $0.id >= from }?.id
    }
    /// 行首那颗记号外面的圈和口。
    private func marks(_ all: [StoryChapter]) -> StoryEchoMarks {
        guard let tally = run?.tally else { return .none }
        return StoryEchoMarks(first: tally.first, wrong: tally.wrong, questions: all.flatMap(\.stops).filter { source.question($0.id)?.question.body.kind != .story }.count)
    }
    private var bagCount: Int? { actions.bag == nil ? nil : page.tools.flatMap { StoryHudBag.count($0) } }
    /// 右下角那只不出来的站，头像也不画。
    private var petFace: Pet? {
        guard let run, !run.road.over, !run.place.quiet.contains(run.road.now) else { return nil }
        return pet
    }
    /// 收在边上的先叫出来，再进宠物那一面。
    private func visitPet() {
        guard knock.tapped(isReady: buddy != nil), let stage = buddy?.stage else { return }
        if stage.corner.isTucked { stage.send(.unstow) }
        stage.send(.open)
    }

    /// 开局那只定下来以后才有它；没开掷骰的主题没有。
    private func accompany() {
        guard host.stage == .story, let run, run.pet != nil else { return }
        let meters = source.metersLeft(run.road.now)
        if let buddy { buddy.follow(run, meters: meters) } else { buddy = StoryHostPet(run, store: store, pet: pet, look: look, palette: palette, feel: feel.haptics, meters: meters) }
        // 这一站已经到了，按「回到故事」收起来以后直接开它的题；没到就只是回去接着读，不报到站
        buddy?.stage.onOpenStop = { openStop($0, fromPet: true) }
        if knock.ready(), host.cover == nil { visitPet() }
    }

    /// 玩到一半按返回，先回到故事里刚才那一行；在故事里再按才是离开。左边缘往右滑走的是同一个出口。
    /// 题先倒着收回成那几句，收完再关。
    private var onBack: (() -> Void)? {
        if isWithPet { return { buddy?.stage.send(.close) } }
        switch host.cover {
        case nil: return nil
        case .stop, .side: return { isReturning = true }
        // 掷骰那一场自己有返回，底下这一页不接
        case .roll: return {}
        case .heal: return { host.back(run) }
        }
    }

    private func duel(_ spot: RollSpot) -> some View {
        StoryHostDuel(spot: spot, store: store, look: look, palette: palette, pet: pet, haptics: { haptics && !isEntering }, origin: host.stage == .story ? reach.dieFrame() : nil,
                      title: page.title, home: { reach.dieFrame() }, isHolding: $isDragging, onFinish: { isStanding = true }, onGone: gone, onBack: retreat,
                      split: placeScope.flatMap { StorySplitDefaults().load($0) }, onSplit: { if let placeScope { StorySplitDefaults().save($0, placeScope) } },
                      onPet: { spot != .start && walkBack($0) })
    }

    private func gone() {
        let hasLeft = isRetreating
        isStanding = false; isRetreating = false
        guard host.stage == .opening else { return hasLeft ? host.back(run) : host.closed(run) }
        host.opened(run)
        if host.stage != .opening, let placeScope { StorySplitDefaults().remove(placeScope) }
        // 没分完点就收了：不往下走，这一局留着
        if host.stage == .opening, !hasLeft { actions.leave() }
    }

    /// 掷骰里按了返回：故事立起来，骰子往那颗小骰子缩，收干净了再关。
    /// 开局那一场底下没有故事页，返回就是离开，下次接着掷。
    private func retreat() {
        isRetreating = true; isDragging = false
        if host.stage == .opening { actions.leave() } else { isStanding = true }
    }

    /// 台上那只走回右下角。这一站安静、还没有它，就让台上的自己淡掉。
    private func walkBack(_ at: CGRect) -> Bool {
        guard !reduced, let stage = buddy?.stage, !stage.stop.isQuiet else { return false }
        stage.corner.take(SRPetModeHand(from: .init(x: at.minX, y: at.minY, width: at.width, height: at.height), width: screen.width, height: screen.height))
        return true
    }

    private var coverLayer: AnyView? {
        if host.cover == .heal, let run {
            return AnyView(StoryHostHeal(run: run, store: store, look: look, skin: skin, pet: pet, feel: feel.haptics, misses: run.tally.wrong, hpName: page.tools?.names.hp ?? StoryHPName.plain) { host.closed(store.run) })
        }
        guard let opened else { return nil }
        let isShown = host.cover == .stop(opened.stop) || opened.stop == 0 && host.cover == .side
        return AnyView(question(opened, isShown).allowsHitTesting(isShown))
    }
    private var barSkin: StorySkin? { bar.map { StorySkin(look, palette).on(ground: $0.ground, ink: $0.ink, isLight: isPale) } }
    /// 状态栏要深字还是浅字。
    /// 圆形句号那种题，心和星跟「提示」两个字一个颜色；做完以后底色收回去，用正文的。
    private var dotTint: Color? {
        guard isAsking, look.choiceStyle == .dot, opened?.ask.question.body.kind == .choice, opened?.ask.question.table == nil else { return nil }
        return Color(bar?.ink ?? skin.ink)
    }
    private var isPale: Bool { bar?.flipsStatusBar(skin) == true ? !skin.isLight : skin.isLight }
    /// 按了「继续」、按了返回：顶栏、宠物和故事一起回来，不等成品飞到、不等字收完。
    private var isUncovering: Bool { isAsking && (isReturning || veil == .none) }
    private var isCovered: Bool { switch host.cover { case .stop, .side, .heal: true; default: false } }

    // MARK: 题

    private func keep(_ stop: Int) -> Kept? {
        kept[stop] ?? source.question(stop).flatMap { q in q.answer.map { Kept(question: q.question, answer: $0, word: q.passed?.word) } }
    }

    /// 做完的题留在故事里的是一行「记号、答案、已完成」。主机没给答案的，用交过的那份补上。
    /// 刚做完、按了「继续」的那一站当场就是做完的样子，不等主机重读。
    private func echoed(_ chapter: StoryChapter) -> StoryChapter {
        var out = chapter
        for i in out.blocks.indices {
            guard case .stop(var stop) = out.blocks[i].kind else { continue }
            // 正在问到没到：头 0.6 秒按钮还是原样，再久才写「正在核对」，太久了又能点
            if let arriving, arriving.stop == stop.id, stop.state == .open || stop.state == .checking {
                stop.state = arriving.look == .waiting ? .checking : .open
                out.blocks[i].kind = .stop(stop)
            }
            guard stop.state == .done(.none), let one = keep(stop.id), one.question.body.kind != .story else { continue }
            stop.state = .done(StoryHostEcho.answer(one.question, one.answer, word: run?.words.first { $0.stop == stop.id }?.text ?? one.word))
            out.blocks[i].kind = .stop(stop)
        }
        return out
    }

    /// 只有剧情选择写过的那句整宽留在故事里。
    private func extra(_ stop: StoryStop) -> StoryStopExtra {
        var extra = source.stopExtra(stop)
        if let arriving, arriving.stop == stop.id, arriving.look == .again { extra.detail.delivery = .failed(StoryStopCopy.slow.text(lang)) }
        if cut == stop.id, arriving == nil { extra.detail.delivery = .failed(StoryNetCopy.cut.text(lang)) }
        guard extra.keepsake == nil, case .done = stop.state else { return extra }
        if let one = keep(stop.id), one.question.body.kind == .story { extra.keepsake = AnyView(QZKeepsake(question: one.question, answer: one.answer, context: QZContext(look: look, palette: palette, pet: pet, reduced: reduced, width: screen.width)).environment(\.qzStoryScope, scope)) }
        return extra
    }

    private func readingGlyphs() -> [QZGlyph] { reach.glyphs(look: look, scale: em / 17) }

    private func question(_ one: Opened, _ isShown: Bool) -> some View {
        QZQuestionScreen(question: one.ask.question, scope: scope, look: look, palette: palette, pet: pet,
                         shown: isShown, returning: isShown && isReturning, hearts: run?.stat?.hp, missedBefore: one.ask.missedBefore, passed: one.ask.passed, answer: one.ask.answer,
                         judge: run?.judges["\(one.stop)"].map(QZJudge.init) ?? one.judge, glyphs: one.glyphs, sentenceEnd: one.end, reducedMotion: reduced, outbox: outbox,
                         host: QZQuestionHost(submit: { await answered(one, $0) }, hint: { await hint(one.stop) }, feel: { if $0 == .grab || $0 == .pick { touched(one) }; feel.play($0) },
                                              lockBack: { if $0 { touched(one) }; if isCurrent(one) { isDragging = $0 } }, hideStory: { if isCurrent(one) { veil = $0 } }, kept: { keep(one, $0) },
                                              slot: { await reach.markFrame(stop: one.stop) }, returned: { returned() }, finished: { done(one, $0) },
                                              barColors: { if isCurrent(one) { bar = $0 } }, failed: { if isCurrent(one) { giveUp(one.stop) } }),
                         petVisit: { visit, speaks in StoryHostPetVisit(visit: visit, speaks: speaks, pet: pet, pets: pets, reduced: reduced) },
                         // 掉心、得星在外面那一层画，听服务器的数，不听题自己说的
                         feel: { _ in EmptyView() })
            .environment(\.storyNetBacks, netBacks)
            .environment(\.storyWaitSign, StoryWaitSign(look: hinting.flatMap { $0.stop == one.stop ? $0.look : nil }, ink: Color(bar?.ink ?? skin.ink)))
            .id("\(one.stop)|\(one.ask.question.id)|\(one.turn)")
    }

    /// 换了一份题面以后，换下来的那份收摊时说的话不算。
    private func isCurrent(_ one: Opened) -> Bool { opened.map { $0.stop == one.stop && $0.turn == one.turn } ?? true }
    private func touched(_ one: Opened) { if opened?.isTouched == false, isCurrent(one) { opened?.isTouched = true } }

    /// 支线点了就给，不扣东西；主线先用一点幸运换，换到了再照现有接口去看。
    private func hint(_ stop: Int) async -> String? {
        let got = await posts.hints.run("\(stop)", place: { runKey }, keeps: { $0 != nil }, look: { look in hinting = look.map { (stop: stop, look: $0) } }) { await askHint(stop) }
        // 8 秒没回的按钮上已经写着「再试一次」，这里只说断了的
        if got != nil, isCut, (got ?? nil) == nil { actions.notice(StoryNetCopy.hint) }
        guard let line = got ?? nil else { return nil }
        // 先给提示，重读放后面
        if stop != 0, run != nil { Task { await store.reload() } }
        return line
    }
    private func askHint(_ stop: Int) async -> String? {
        guard let now = run else { return await source.hint(stop) }
        guard stop == 0 else {
            if now.passes["\(stop)"] == nil {
                guard await store.send(.hint(stop: stop, seq: now.swaps)), store.failure == nil else { return nil }
            }
            return await source.hint(stop)
        }
        let seen = now.side?.hints.count ?? 0
        await store.send(.hint(stop: 0, seq: seen))
        return run?.side?.hints.last
    }

    /// 题收回去了，故事又能滚、能点；那一站还是没做完的样子，点它接着做。
    private func returned() {
        veil = .none; isReturning = false; isDragging = false; bar = nil
        host.back(run)
        buddy?.stage.corner.rest()   // 做题那段时间不算它没人理，回来别是睡着的
    }

    private func done(_ one: Opened, _ result: QZFinished) {
        source.finished(one.stop, result)
        if let answer = result.answer { kept[one.stop] = Kept(question: one.ask.question, answer: answer, word: result.verdict.word) }
        desks[one.stop] = nil; passed = nil; hinting = nil
        veil = .none; isReturning = false; isDragging = false; bar = nil; opened = nil
        host.closed(run)
        buddy?.stage.corner.rest()
        Task { await reload(); host.changed(run) }
        // 做成一站，它在角落里也替你高兴
        Task { try? await Task.sleep(for: .seconds(0.35)); buddy?.stage.corner.cheer() }
    }

    private func answered(_ one: Opened, _ request: QZSession.Request) async -> QZSubmitResult {
        touched(one)
        if one.ask.question.body.kind == .match { feel.quietUntil = Date().addingTimeInterval(QZMatchBoard.hold(look, reduced: reduced)) }
        let result = await submit(one, request)
        if case .verdict(let v) = result, v.outcome == .right || v.outcome == .ended {
            passed = (one.stop, Kept(question: one.ask.question, answer: v.confirmed ?? request.payload, word: v.word))
        }
        return result
    }

    /// 按了「继续」：故事在底下先换成做完的样子，题那边等它排好再来量小记号在哪。
    private func keep(_ one: Opened, _ answer: QZPayload) {
        kept[one.stop] = passed.flatMap { $0.stop == one.stop ? $0.one : nil } ?? Kept(question: one.ask.question, answer: answer)
    }

    /// 逐项判的先问掷骰接口，全对以后整份走现有接口；支线整份走支线接口。
    /// 结果一回来就给题面，重读在后面做：题面只听这一份，重读回来不碰它。
    /// 8 秒没回先当没送到，题面给重交；还在路上时重交是接着等同一份，不多发，断了才用原来的编号再发。
    private func submit(_ one: Opened, _ request: QZSession.Request) async -> QZSubmitResult {
        let got = await posts.answers.run(request.id, place: { runKey }, keeps: { $0 != .offline }) { await judge(one, request) }
        guard let got else { return .offline }
        if request.seq == nil, one.stop != 0 { Task { if posts.isHere { await reload() } } }
        return got
    }

    private func judge(_ one: Opened, _ request: QZSession.Request) async -> QZSubmitResult {
        if let seq = request.seq { return await check(one, request, seq) }
        if one.stop == 0 { return await side(one, request) }
        return await source.submit(one.stop, request)
    }

    private func check(_ one: Opened, _ request: QZSession.Request, _ seq: Int) async -> QZSubmitResult {
        guard let payload = request.payload.check(for: one.ask.question.body) else { return .refused(retryAt: 0) }
        func judged() -> QZSubmitResult? {
            guard let j = run?.judges["\(one.stop)"], j.seq > seq else { return nil }
            let word = run?.words.first { $0.stop == one.stop }?.text
            return QZJudge(j).verdict(for: one.ask.question.body, word: word).map(QZSubmitResult.verdict)
        }
        // 上一次的回应丢在路上：已经判过了，不再交
        if let result = judged() { return result }
        guard run != nil else { return await checkNode(one, request, seq) }
        await store.send(.check(stop: one.stop, seq: seq, payload: payload))
        if let result = judged() { return result }
        // 做到一半急停了：换成没有掷骰的那一种，接着做
        if run == nil || store.failure?.code == "DR_OFF" { return await checkNode(one, request, seq) }
        return unsent
    }

    /// 没有掷骰的局，一道题一个，开题、判、退回整份都在里面。
    private func makeDesk(_ stop: Int, _ ask: StoryRunQuestion) -> QZStepDesk? {
        guard ask.question.body.kind.isStepwise, let node = ask.node, let service = store.nodes else { return nil }
        let source = source
        return QZStepDesk(kit: QZKit(ask.question, passed: ask.passed, answer: ask.answer, missedBefore: ask.missedBefore), nodeId: node,
                          wire: QZStepNode(service, begin: { await source.begin(stop) }, submit: { await source.submit(stop, $0) }))
    }

    private func checkNode(_ one: Opened, _ request: QZSession.Request, _ seq: Int) async -> QZSubmitResult {
        if desks[one.stop] == nil, let new = makeDesk(one.stop, one.ask) {
            guard await new.join(at: seq) else { return .offline }
            if desks[one.stop] == nil { desks[one.stop] = new }
        }
        guard let desk = desks[one.stop] else {
            // 主机没给 nodeId：排序、选字本来就是整份，连线、分类交给原来的画面
            switch one.ask.question.body {
            case .order, .spell: return await source.submit(one.stop, request)
            default: giveUp(one.stop); return .refused(retryAt: 0)
            }
        }
        let result = await desk.submit(request)
        if await desk.run.needsOldScreen { giveUp(one.stop) }
        return result
    }

    private func side(_ one: Opened, _ request: QZSession.Request) async -> QZSubmitResult {
        guard let now = run?.side else { return .refused(retryAt: 0) }
        let seq = sideTries[request.id] ?? now.tries
        sideTries[request.id] = seq
        func judged() -> QZSubmitResult? {
            guard let side = run?.side, side.done || side.tries > seq else { return nil }
            return .verdict(QZVerdict(side: side, kind: one.ask.question.body.kind))
        }
        if let result = judged() { return result }
        await store.send(.side(seq: seq, payload: request.payload.side))
        return judged() ?? unsent
    }

    /// 没拿到结果：服务器明确不收的，放开再改；其余当没送到，答案留着。
    private var unsent: QZSubmitResult { if case .refused = store.failure { .refused(retryAt: 0) } else { .offline } }

    // MARK: 事件

    private func reload() async {
        await posts.reread.run {
            async let one: Void = store.reload()
            async let two: Void = source.refresh()
            _ = await (one, two)
        }
    }

    private func handle(_ event: StoryEvent) {
        // 点了头像在等，又去做别的了：那一下不算
        if case .feel = event {} else { knock.drop() }
        switch event {
        case .leave: actions.leave()
        case .openMenu: actions.menu()
        case .openStop(let id): openStop(id)
        case .findRoll: host.findRoll(chapters)
        case .openSide: openSide()
        case .roll: host.openRoll(run)
        case .nextChapter: host.next(run, chapters: chapters, finished: page.isFinished)
        case .openCard: withAnimation(reduced ? nil : .easeInOut(duration: 0.35)) { host.endingRead() }
        case .feel(let name): feel.play(name)
        }
    }

    /// `isGathered`：照片等过了，不再等。
    private func openStop(_ id: Int, fromPet: Bool = false, isGathered: Bool = false) {
        guard !isWorking else { return }
        switch StoryHost.step(id, in: chapters, fromPet: fromPet) {
        case .none: return
        case .arrive:
            arrive(id)
            return
        case .open: break
        }
        if opened?.stop != id {
            guard !given.contains(id), let ask = source.question(id), QZQuestionScreen.canStart(ask.question, look: look) else { source.openOther(id); return }
            // 照片题：图先到手再进，进来就看得见。故事页等一秒半，这里等得比它短；没到的照旧占着位子等
            if run != nil, !isGathered, case .image(let items) = ask.question.body, !QZImageShelf.has(items) {
                isWorking = true
                Task {
                    await QZImageShelf.gather(items, limit: QZImageWait.limit)
                    isWorking = false
                    if posts.isHere, fromPet || !isWithPet, host.cover == nil { openStop(id, fromPet: fromPet, isGathered: true) }
                }
                return
            }
            turns += 1
            let turn = turns
            opened = Opened(stop: id, ask: ask, glyphs: readingGlyphs(), turn: turn)
            host.openStop(id, run)
            // 没有掷骰的局不带判题的进度：题面先起来，进度回来再接
            if run == nil, let desk = makeDesk(id, ask) { Task { await meet(id, ask, desk, turn) } }
            return
        }
        // 收起来过的：故事可能滚过，字的位置重新量
        opened?.glyphs = readingGlyphs()
        host.openStop(id, run)
    }

    /// 问到没到。等的时候再点不重复发；8 秒没回给「再试一次」，还在路上就接着等那一次。
    private func arrive(_ id: Int) {
        cut = nil
        Task {
            let got = await posts.arrivals.run("\(id)", place: { runKey }, keeps: { _ in false }, look: { look in
                arriving = look.map { (stop: id, look: $0) }
                isWorking = look == .sent || look == .waiting
            }) { await source.arrive(id); return true }
            if got != nil, isCut, StoryHost.step(id, in: chapters) == .arrive { cut = id }
        }
    }

    /// 判到哪了，题面起来以后才知道。
    private func meet(_ id: Int, _ ask: StoryRunQuestion, _ desk: QZStepDesk, _ turn: Int) async {
        let at = await desk.open()
        // 等的时候换了题、收掉了、急着交的那一份已经自己接上了：这一份不要
        guard posts.isHere, run == nil, let now = opened, now.stop == id, now.turn == turn, desks[id] == nil else { return }
        let hasNews = at.judge != nil || at.passed != ask.passed || at.missedBefore != ask.missedBefore || at.question.body != ask.question.body
        let isShown = host.cover == .stop(id)
        switch StoryLateProgress.meet(needsOld: at.needsOldScreen, hasNews: hasNews, isTouched: now.isTouched || isReturning, isShown: isShown) {
        case .attach: desks[id] = desk
        // 交的时候 `checkNode` 会照题面数到第几次去对
        case .keep: break
        case .forget: opened = nil
        case .old: if isShown { giveUp(id) } else { given.insert(id); opened = nil }
        case .rebuild:
            desks[id] = desk
            // 问服务器花掉的那一会儿也算在时限里
            var question = at.question
            if let left = source.question(id)?.question.limit { question.limit = left }
            turns += 1
            // 字已经飞过一次了，不给它们，就不再飞
            opened = Opened(stop: id, ask: StoryRunQuestion(question, missedBefore: at.missedBefore, passed: at.passed, answer: at.answer, node: ask.node), judge: at.judge, turn: turns)
        }
    }

    /// 新题面没起来：收掉它，换现有的画面。没送到的那份还在本机。
    private func giveUp(_ stop: Int) {
        guard !given.contains(stop) else { return }
        given.insert(stop); desks[stop] = nil
        veil = .none; isReturning = false; isDragging = false; bar = nil; opened = nil
        host.closed(run)
        source.openOther(stop)
    }

    private func openSide() {
        guard let side = run?.side, !side.done, let config = side.question else { return }
        if opened?.stop != 0 {
            guard var question = QZQuestion(side: config, id: "side") ?? QZKit(config.kit, config: config.config, id: "side")?.question ?? source.sideQuestion(config),
                  !given.contains(0), QZQuestionScreen.canStart(question, look: look) else { source.openOther(0); return }
            question.canHint = side.hintLeft > 0 || !side.hints.isEmpty
            opened = Opened(stop: 0, ask: StoryRunQuestion(question, missedBefore: side.tries > 0 && config.kind != .story), glyphs: readingGlyphs())
        }
        host.openSide(run)
    }
}

/// 总入口发出去的事。一局一份，离开就都不等了。
@MainActor private final class StoryRunPosts {
    let arrivals = StoryErrandDesk<Bool>(), answers = StoryErrandDesk<QZSubmitResult>(), hints = StoryErrandDesk<String?>(), reread = StoryReread()
    var isHere = true
    func leave() { isHere = false; arrivals.leave(); answers.leave(); hints.leave() }
}

private extension StoryChapter { var stops: [StoryStop] { blocks.compactMap { if case .stop(let s) = $0.kind { s } else { nil } } } }
private extension StoryStop { var isDone: Bool { if case .done = state { true } else { false } } }

#endif
