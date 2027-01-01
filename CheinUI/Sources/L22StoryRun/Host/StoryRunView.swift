#if canImport(UIKit)
import CheinDesign
import SRCore
import SRQuestions
import SRSkins
import SRStory
import SwiftUI

/// 掷骰一局的总入口：进游戏的飞行 → 开局 → 路线地图 → 第一章的封面 → 故事（题、路上那一掷、支线、恢复球都盖在上面）→ 结尾 → 结局 → 纪念卡。
/// 一个账号的一局用一个，换账号、换局加 `.id`。没开掷骰的主题同样能走，只是没有骰子那几步。
/// 自己不联网、不算输赢：骰子问 `store`，走站和答题问 `source`。
public struct StoryRunView: View {
    private let obscured: Bool, bagOpen: Bool
    private let source: any StoryRunSource, store: RunStore, look: Look, palette: Palette, picked: String?
    private let actions: StoryRunActions, haptics: Bool, outbox: any QZOutbox

    @State private var host = StoryHost()
    @State private var reach = StoryPageReach()
    @State private var keepsake: (trip: StoryTrip, page: StoryRunPage, ending: StoryEnding)?
    @State private var preparing = false
    @State private var attempt = 0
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
    /// 掷完了，倒下去的那一页正在立起来。
    @State private var isStanding = false
    @State private var isWithPet = false
    /// 提前备好的骰子数字，这一局里一直拿着。
    @State private var warm: AnyObject?
    /// 骰子备过了（没有显卡也算）。开局前先等它，落地就能掷。
    @State private var isWarm = false
    @State private var isReading = false
    @State private var resumedChapter: Int?
    /// 第一章的封面正在淡出；故事已经在它底下。
    @State private var isGateLeaving = false
    /// 封面正盖上来，地图还在它底下；盖满了再撤。
    @State private var isRouteUnder = false
    @State private var screen = CGSize(width: 402, height: 874)
    @State private var insets = EdgeInsets()
    @State private var sideTries: [String: Int] = [:]
    /// 没有掷骰的局，打开着的那道题。
    @State private var desks: [Int: QZStepDesk] = [:]
    @State private var pets = PetSheetStore()
    @StateObject private var feel: StoryHostFeel
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase

    private struct Opened {
        var stop: Int, ask: StoryRunQuestion
        /// 打开那一刻正在读的字，题从它们里面长出来。
        var glyphs: [QZGlyph] = []
        /// 没有掷骰的局，打开时判到哪了。
        var judge: QZJudge?
        var end: CGPoint? { glyphs.last.map { CGPoint(x: $0.x + $0.width, y: $0.top + $0.height / 2) } }
    }
    private struct Kept { var question: QZQuestion, answer: QZPayload, word: String? = nil }
    @ScaledMetric(relativeTo: .body) private var em = 17.0

    /// - picked: 玩家在「我的伙伴」里选的。这一局已经开始就用开始时那只。
    /// - haptics: 设置里的震动开关。
    public init(source: any StoryRunSource, store: RunStore, look: Look, palette: Palette, picked: String?, haptics: Bool = true,
                outbox: any QZOutbox = QZFileOutbox.standard(), obscured: Bool = false, bagOpen: Bool = false, actions: StoryRunActions) {
        self.obscured = obscured
        self.bagOpen = bagOpen
        self.source = source; self.store = store; self.look = look; self.palette = palette; self.picked = picked
        self.haptics = haptics; self.outbox = outbox; self.actions = actions
        _feel = StateObject(wrappedValue: StoryHostFeel(look: look, isEnabled: haptics))
    }

    #if DEBUG && targetEnvironment(simulator)
    // Let hosted tests resume after the flight without writing an account's reading history.
    private var captureStop: Int?
    private var capturePet = false

    func resumingForCapture(stop: Int?, pet: Bool) -> Self {
        var copy = self
        var landing = StoryHost()
        landing.landed(store.snapshot, chapters: page.chapters, finished: page.isFinished, hasOpened: true)
        copy._host = State(initialValue: landing)
        copy.captureStop = stop
        copy.capturePet = pet
        return copy
    }
    #endif

    private var run: RunState? { store.run }
    private var page: StoryRunPage { source.page }
    private var scope: String { "\(page.account ?? "")|\(run?.sessionId ?? page.run ?? "")" }
    private var pet: Pet { .current(run: run, picked: picked) }
    private var skin: Skin { .of(look, palette) }
    private var chapters: [StoryChapter] { StoryWeave.chapters(page.chapters.map(echoed), run: run, sideAnswer: page.sideSaid.map { .said([$0]) } ?? .none).map(StoryTrail.folded) }
    private var snapshot: StoryRunSnapshot { StoryRunSnapshot(store.snapshot ?? .off, picked: picked, finished: page.isFinished) }
    private var ending: StoryEnding { StoryWeave.ending(page.ending ?? StoryEnding(id: "", name: "", blocks: [], perfect: nil), run: run) }

    public var body: some View {
        ZStack {
            stage
            if host.stage == .gate || isGateLeaving, let first = chapters.first {
                StoryChapterGate(chapter: first, stopCount: first.stops.count, images: page.chapterImages,
                                 topicTitle: page.title, summary: page.summary, advances: true, isTitleAway: false, isHeld: false,
                                 onEvent: handle, onTitle: { _ in }, onOpen: gateOpened)
            }
            // 地图、封面上也能走开，和网页一样
            if host.stage == .route || host.stage == .gate {
                StoryHostBack(skin: skin, act: actions.leave).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            if let spot = rolling { duel(spot).id(spot) }
            // 掷骰那一场自己画输赢和加减
            if host.stage == .story, !isRolling { SRFeelOverlay(stage: feel.stage, ink: Color(skin.ink), tint: dotTint, hasStrip: isAsking).ignoresSafeArea() }
        }
        .background { GeometryReader { g in Color.clear.onAppear { screen = g.size }.onChange(of: g.size) { _, new in screen = new } }.ignoresSafeArea() }
        .background { GeometryReader { g in Color.clear.onChange(of: g.safeAreaInsets, initial: true) { _, new in insets = new } } }
        .environment(\.storySkin, StorySkin(look, palette))
        .preferredColorScheme(isPale ? .light : .dark)
        // 主机读过一次才进来的，不再读第二次
        .task {
            await enter()
            #if DEBUG && targetEnvironment(simulator)
            if let captureStop { openStop(captureStop) }
            if capturePet { accompany(); buddy?.stage.send(.open) }
            #endif
        }
        .task(id: run == nil) { if run != nil, !isWarm { warm = await StoryHostWarm.dice(look, palette); isWarm = true } }
        .task(id: ahead) { if let ahead { await QZQuestionWarm.ready(ahead, look: look) } }
        .onChange(of: phase) { _, now in if now == .active, host.stage != .flight { Task { await reload(); host.changed(run) } } }
        .onChange(of: scope) { _, _ in
            if host.stage == .card || host.stage == .ending { keepsake = nil; host.reset() }
        }
        .onChange(of: run?.stat) { old, new in if !isRolling, host.cover != .heal { feel.changed(from: old, to: new) } }
        .simultaneousGesture(DragGesture(minimumDistance: 4).onChanged { value in
            if host.stage == .story, host.cover == nil, !isWithPet,
               abs(value.translation.height) > abs(value.translation.width) { buddy?.stage.corner.scrolled() }
        })
        .onChange(of: host.stage, initial: true) { _, _ in accompany() }
        .onChange(of: run?.stateVersion) { _, _ in accompany() }
        .onChange(of: run.flatMap { source.metersLeft($0.road.now) }) { _, _ in accompany() }
        .onDisappear { feel.stop(); buddy?.stage.shutdown() }
    }

    private var isAsking: Bool { switch host.cover { case .stop, .side: true; default: false } }
    private var rolling: RollSpot? { if case .roll(let spot) = host.cover { spot } else { host.stage == .opening ? .start : nil } }
    private var isRolling: Bool { rolling != nil }

    @ViewBuilder private var stage: some View {
        switch host.stage {
        // 四步共用一层背景，天气从头到尾不断、不重画
        case .flight, .opening, .route, .gate:
            ZStack {
                backdrop(BackdropPlace(chapter: 0, credited: host.stage == .flight || host.stage == .gate))
                front
            }
        case .story: story
        case .ending: lastPage
        case .card:
            if let keepsake {
                StorySouvenirView(trip: keepsake.trip, page: keepsake.page, ending: keepsake.ending,
                                  sessionID: keepsake.page.run, wallet: actions.home ?? actions.leave, event: handle)
            } else { lastPage }
        }
    }

    private var trip: StoryTrip? {
        let current = page
        guard store.snapshot != nil, let tools = current.tools, tools.topic == current.title else { return nil }
        let done = current.chapters.flatMap(\.stops).filter(\.isDone).map(\.id)
        return StoryTrip(tools, finished: current.isFinished, run: run, completedStops: Set(done)) { source.radar($0)?.stop }
    }

    private var lastPage: some View {
        let ready = trip != nil
        return StoryEndingView(ending: ending, said: page.said, roll: run?.end?.final == true ? run?.end : nil,
                               title: page.title, take: page.card.heading, loading: !ready && preparing,
                               retry: ready ? nil : { attempt += 1 }, onEvent: handle)
            .environment(\.storyStill, true)
            .safeAreaInset(edge: .top, alignment: .leading, spacing: 0) { StoryHostBack(skin: skin, act: actions.leave) }
            .task(id: attempt) {
                guard !ready else { return }
                preparing = true
                defer { preparing = false }
                await reload()
            }
    }

    @ViewBuilder private var front: some View {
        if host.stage == .flight {
            StoryHostFlight(isReady: isReady, failed: !isReading && (store.snapshot == nil || page.chapters.isEmpty), pets: pets, pet: pet, skin: skin, reduced: reduced,
                            retry: { Task { await enter() } }, onLanded: land)
                .opacity(isReady ? 0 : 1)
                .overlay(alignment: .topLeading) { StoryHostBack(skin: skin, act: actions.leave) }
        } else if host.stage == .route || isRouteUnder {
            if let route = page.route {
                route(routeSeen)
            } else {
                SRRouteView(stops: page.routeStops, title: page.title, moment: .start,
                            look: look, palette: palette, onDone: routeSeen)
            }
        }
    }

    private func backdrop(_ place: BackdropPlace) -> SkinBackdrop { SkinBackdrop(skin: skin, reducedMotion: reduced, place: place) }
    // MARK: 进来

    private func enter() async {
        isReading = true
        if store.snapshot == nil { await reload() }
        else if page.chapters.isEmpty { await source.refresh() }
        isReading = false
    }
    private var placeScope: StoryPlaceScope? { StoryPlaceScope(account: page.account, run: run?.sessionId ?? page.run) }
    /// 正文、这一局、骰子都备好了，飞行才落地。
    private var isReady: Bool { store.snapshot != nil && !page.chapters.isEmpty && (isWarm || run?.phase != .start && run?.phase != .points) }

    /// 开场点过「开始阅读」才会有读到哪的记录，有它就是看完过。
    private func land() {
        host.hasRoute = page.route != nil || page.routeStops.contains(where: \.hasPosition)
        let saved = placeScope.flatMap { StoryPlaceDefaults().load($0) }
        let all = chapters
        // 阅读记录可以指向过往。服务器仍有当前站时，回到当前站所在的章。
        let current = nextStop(all)
        let hasStation = all.contains { $0.readable && $0.stops.contains { $0.id == current && !$0.isDone } }
        host.landed(store.snapshot, chapters: all, finished: page.isFinished, hasOpened: saved != nil,
                    savedChapter: hasStation ? nil : saved?.chapterID)
        resumedChapter = host.stage == .story ? host.chapter : nil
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
        host.gateOpened(); host.changed(run)
        gateGone()
    }

    /// 封面淡完再拿掉。
    private func gateGone() {
        Task {
            try? await Task.sleep(for: .seconds(StoryGateTimeline.leave))
            isGateLeaving = false
        }
    }

    // MARK: 故事

    @ViewBuilder private var story: some View {
        let all = chapters, at = min(host.chapter, all.count - 1)
        if at >= 0 {
            // 头顶那张纸带给这一章的下一站
            let paused = obscured || isWithPet || isGateLeaving
            let next = nextStop(all), isCarrying = all[at].stops.contains { $0.id == next }
            StoryPageView(chapter: StoryTrail.visible(all[at], road: snapshot.road), snapshot: snapshot, onEvent: handle)
                .storyPage(StoryPageContext(
                    next: at + 1 < all.count ? .chapter(number: all[at + 1].number, name: all[at + 1].name) : .ending, theme: page.title,
                    firstStop: all[at].stops.first?.id ?? 1, stopsDone: all.reduce(0) { $0 + $1.stops.filter(\.isDone).count },
                    stops: all[at].stops, pet: buddy.map { AnyView(StoryHostPetCorner(stage: $0.stage, isCarrying: isCarrying)) }, scope: placeScope, reach: reach, busy: store.busy != nil || isWorking,
                    stop: extra, onMap: actions.map, dragging: isDragging, paused: paused, overlay: isRolling ? AnyView(Color.clear.contentShape(Rectangle())) : nil, cover: coverLayer, isCovered: isCovered, isUncovering: isUncovering, isCoverClear: isAsking && bar == nil, barSkin: barSkin,
                    isTextHidden: veil == .all || host.cover == .heal, isToldHidden: veil != .none, onBack: onBack, onNotice: actions.notice,
                    stopsTotal: all.reduce(0) { $0 + $1.stops.count }, nextStop: next, meters: { source.metersLeft($0) }, bearing: { source.bearing($0) },
                    bag: bagCount, onBag: { actions.bag?() }, petFace: nil, radar: { source.radar($0) }, guide: { source.guide($0) },
                    trail: StoryTrail(all, current: all[at].id),
                    chapterArt: all[at].readable ? page.tools?.covers[all[at].id] : nil,
                    resuming: resumedChapter == at, interruption: isWithPet ? .pet : bagOpen ? .bag : nil))
                .environment(\.storyEchoMarks, marks(all))
                .storyStampFlights(page.tools, paused: isCovered || isRolling)
                .storyItemNotices(page.tools, paused: paused || isCovered || isRolling,
                                  marked: Set(all.flatMap(\.blocks).flatMap(\.pickupIDs)),
                                  roadStore: isCarrying && !isWorking ? store : nil)
                // 掷骰时这一页往后倒，成了场地
                .duelPage(isRolling: isRolling && !isStanding, look: DGLook(look), camera: SRRunScene.camera(screen), insets: insets)
            if let buddy { StoryHostPetFace(stage: buddy.stage, isOpen: $isWithPet) }
        }
    }

    /// 下一道题，读故事的时候先备着。
    private var ahead: QZQuestion? { nextStop(source.page.chapters).flatMap { source.question($0) }?.question }
    /// 该去的那一站。服务器说了到第几站，就不往回找。
    private func nextStop(_ all: [StoryChapter]) -> Int? {
        if let road = run?.road { return road.over ? nil : road.now }
        return all.flatMap(\.stops).first { !$0.isDone }?.id
    }
    /// 行首那颗记号外面的圈和口。
    private func marks(_ all: [StoryChapter]) -> StoryEchoMarks {
        guard let tally = run?.tally else { return .none }
        return StoryEchoMarks(first: tally.first, wrong: tally.wrong, questions: all.flatMap(\.stops).filter { source.question($0.id)?.question.body.kind != .story }.count)
    }
    private var bagCount: Int? {
        guard actions.bag != nil, let tools = page.tools, let count = StoryHudBag.count(tools) else { return nil }
        return count + StoryBagInbox.open(tools).finds.filter { !tools.blockedPickups.contains($0.id) }.count
    }
    /// 右下角那只不出来的站，头像也不画。
    /// 开局那只定下来以后才有它；没开掷骰的主题没有。
    private func accompany() {
        guard host.stage == .story, let run, run.pet != nil else { return }
        let meters = source.metersLeft(run.road.now)
        if let buddy { buddy.follow(run, meters: meters) } else { buddy = StoryHostPet(run, store: store, pet: pet, look: look, palette: palette, feel: feel.haptics, meters: meters) }
        // 这一站已经到了，按「回到故事」收起来以后直接开它的题；没到就只是回去接着读，不报到站
        buddy?.stage.onOpenStop = { openStop($0, fromPet: true) }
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

    private func lastLine(_ run: RunState) -> String {
        let answers = run.answers.compactMap { answer -> SRDuelMemory.Answer? in
            guard answer.stop > 0, answer.payload != .null, answer.kind != "story",
                  let stop = chapters.flatMap(\.stops).first(where: { $0.id == answer.stop && $0.isDone }),
                  let question = source.question(stop.id), question.node == answer.nodeId else { return nil }
            let title = question.question.title.trimmingCharacters(in: .whitespacesAndNewlines)
            return .init(title: title.isEmpty ? stop.name : title,
                         misses: answer.misses ?? run.misses[String(stop.id)] ?? 0, clean: answer.clean)
        }
        return SRDuelMemory.line(written: run.say.end, won: run.mid.flatMap { $0.final ? $0.ok : nil },
                                 roadWin: run.authorLines?.roadWin, roadLose: run.authorLines?.roadLose,
                                 memoWin: run.memo?.won, memoLose: run.memo?.lost, answers: answers)
    }

    private func duel(_ spot: RollSpot) -> some View {
        StoryHostDuel(spot: spot, store: store, look: look, palette: palette, pet: pet, haptics: { haptics }, origin: host.stage == .story ? reach.dieFrame() : nil,
                      title: page.title, home: { reach.dieFrame() }, isHolding: $isDragging, onFinish: { isStanding = true }, onGone: gone, onBack: retreat,
                      split: placeScope.flatMap { StorySplitDefaults().load($0) }, onSplit: { if let placeScope { StorySplitDefaults().save($0, placeScope) } },
                      memory: lastLine)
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

    private var coverLayer: AnyView? {
        if host.cover == .heal, let run {
            return AnyView(StoryHostHeal(run: run, store: store, look: look, skin: skin, pet: pet, feel: feel.haptics, misses: run.tally.wrong) { host.closed(store.run) })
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
            if kept[stop.id] != nil { if case .done = stop.state {} else { stop.state = .done(.none); out.blocks[i].kind = .stop(stop) } }
            guard stop.state == .done(.none), let one = keep(stop.id), one.question.body.kind != .story else { continue }
            stop.state = .done(StoryHostEcho.answer(one.question, one.answer, word: run?.words.first { $0.stop == stop.id }?.text ?? one.word))
            out.blocks[i].kind = .stop(stop)
        }
        return out
    }

    /// 只有剧情选择写过的那句整宽留在故事里。
    private func extra(_ stop: StoryStop) -> StoryStopExtra {
        var extra = source.stopExtra(stop)
        if stop.state == .arrived, let ask = source.question(stop.id), case .story = ask.question.body {
            extra.choices = AnyView(StoryInlineChoice(ask: ask, scope: scope, outbox: outbox) { request in
                guard source.question(stop.id)?.question.id == request.questionID else { return .offline }
                return await source.submit(stop.id, request)
            } finish: { result in
                source.finished(stop.id, result)
                Task { await reload(); host.changed(run) }
            }.id("\(scope)|\(ask.question.id)"))
        }
        guard extra.keepsake == nil, case .done = stop.state else { return extra }
        if let one = keep(stop.id), one.question.body.kind == .story { extra.keepsake = AnyView(QZKeepsake(question: one.question, answer: one.answer, context: QZContext(look: look, palette: palette, pet: pet, reduced: reduced)).environment(\.qzStoryScope, scope)) }
        return extra
    }

    private func readingGlyphs() -> [QZGlyph] { reach.glyphs(look: look, scale: em / 17) }

    private func question(_ one: Opened, _ isShown: Bool) -> some View {
        QZQuestionScreen(question: one.ask.question, scope: scope, look: look, palette: palette, pet: pet,
                         shown: isShown, returning: isShown && isReturning, hearts: run?.stat?.hp, missedBefore: one.ask.missedBefore, passed: one.ask.passed, answer: one.ask.answer,
                         judge: run?.judges["\(one.stop)"].map(QZJudge.init) ?? one.judge, glyphs: one.glyphs, sentenceEnd: one.end, reducedMotion: reduced, outbox: outbox,
                         host: QZQuestionHost(submit: { await answered(one, $0) }, hint: { await hint(one.stop) }, feel: feel.play,
                                              lockBack: { isDragging = $0 }, hideStory: { veil = $0 }, kept: { keep(one, $0) },
                                              slot: { await reach.markFrame(stop: one.stop) }, returned: { returned() }, finished: { done(one, $0) },
                                              barColors: { bar = $0 }, failed: { giveUp(one.stop) }),
                         petVisit: { visit, speaks in StoryHostPetVisit(visit: visit, speaks: speaks, pet: pet, pets: pets, reduced: reduced) },
                         // 掉心、得星在外面那一层画，听服务器的数，不听题自己说的
                         feel: { _ in EmptyView() })
            .environment(\.showRunPet, run == nil ? nil : buddy != nil && !isReturning && !isUncovering && buddy?.stage.corner.isTucked == false && buddy?.stage.stop.isQuiet == false)
            .id("\(one.stop)|\(one.ask.question.id)")
    }

    /// 支线点了就给，不扣东西；主线先用一点幸运换，换到了再照现有接口去看。
    private func hint(_ stop: Int) async -> String? {
        guard let now = run else { return await source.hint(stop) }
        guard stop == 0 else {
            if now.passes["\(stop)"] == nil {
                guard await store.send(.hint(stop: stop, seq: now.swaps)), store.failure == nil else { return nil }
            }
            let line = await source.hint(stop)
            await store.reload()
            return line
        }
        let seen = now.side?.hints.count ?? 0
        await store.send(.hint(stop: 0, seq: seen))
        return run?.side?.hints.last
    }

    /// 题收回去了，故事又能滚、能点；那一站还是没做完的样子，点它接着做。
    private func returned() {
        veil = .none; isReturning = false; isDragging = false; bar = nil
        host.back(run)
    }

    private func done(_ one: Opened, _ result: QZFinished) {
        source.finished(one.stop, result)
        if let answer = result.answer { kept[one.stop] = Kept(question: one.ask.question, answer: answer, word: result.verdict.word) }
        desks[one.stop] = nil; passed = nil
        veil = .none; isReturning = false; isDragging = false; bar = nil; opened = nil
        host.closed(run)
        Task { await reload(); host.changed(run) }
        // 做成一站，它在角落里也替你高兴
        Task { try? await Task.sleep(for: .seconds(0.35)); buddy?.stage.corner.cheer() }
    }

    private func answered(_ one: Opened, _ request: QZSession.Request) async -> QZSubmitResult {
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
    private func submit(_ one: Opened, _ request: QZSession.Request) async -> QZSubmitResult {
        if let seq = request.seq { return await check(one, request, seq) }
        if one.stop == 0 { return await side(one, request) }
        let result = await source.submit(one.stop, request)
        await reload()
        return result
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
        async let one: Void = store.reload()
        async let two: Void = source.refresh()
        _ = await (one, two)
    }

    private func handle(_ event: StoryEvent) {
        switch event {
        case .leave: actions.leave()
        case .openMenu: actions.menu()
        case .openStop(let id): openStop(id)
        case .findRoll: host.findRoll(chapters)
        case .openSide: openSide()
        case .roll: host.openRoll(run)
        case .nextChapter: host.next(run, chapters: chapters, finished: page.isFinished)
        case .openCard:
            guard host.stage == .ending, let trip else { return }
            keepsake = (trip, page, ending)
            withAnimation(.easeInOut(duration: reduced ? 0.15 : 0.3)) { host.openCard() }
        case .feel(let name): feel.play(name)
        }
    }

    private func openStop(_ id: Int, fromPet: Bool = false) {
        guard !isWorking else { return }
        switch StoryHost.step(id, in: chapters, fromPet: fromPet) {
        case .none: return
        case .arrive:
            isWorking = true
            Task { await source.arrive(id); isWorking = false }
            return
        case .open: break
        }
        if opened?.stop != id {
            guard !given.contains(id), let ask = source.question(id), QZQuestionScreen.canStart(ask.question, look: look) else { source.openOther(id); return }
            guard run == nil, let desk = makeDesk(id, ask) else {
                opened = Opened(stop: id, ask: ask, glyphs: readingGlyphs())
                host.openStop(id, run); return
            }
            // 没有掷骰的局不带判题的进度，打开前问一次
            isWorking = true
            Task {
                let at = await desk.open()
                isWorking = false
                guard !at.needsOldScreen else { given.insert(id); source.openOther(id); return }
                desks[id] = desk
                // 问服务器花掉的那一会儿也算在时限里
                var question = at.question
                if let left = source.question(id)?.question.limit { question.limit = left }
                opened = Opened(stop: id, ask: StoryRunQuestion(question, missedBefore: at.missedBefore, passed: at.passed, answer: at.answer, node: ask.node), glyphs: readingGlyphs(), judge: at.judge)
                host.openStop(id, run)
            }
            return
        }
        // 收起来过的：故事可能滚过，字的位置重新量
        opened?.glyphs = readingGlyphs()
        host.openStop(id, run)
    }

    /// 新题面没起来：收掉它，换现有的画面。没送到的那份还在本机。
    private func giveUp(_ stop: Int) {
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

private extension StoryChapter { var stops: [StoryStop] { blocks.compactMap { if case .stop(let s) = $0.kind { s } else { nil } } } }
private extension StoryStop { var isDone: Bool { if case .done = state { true } else { false } } }

#endif
