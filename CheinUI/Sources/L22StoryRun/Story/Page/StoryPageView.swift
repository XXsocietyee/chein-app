import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 故事页：一章从上滑到下，一直讲；到底接着滑就是下一章。
/// 换章时主机只换 `chapter`，不要给它加 `.id`：标题要自己走到下一页。
public struct StoryPageView: View {
    private let chapter: StoryChapter, snapshot: StoryRunSnapshot
    private let onEvent: (StoryEvent) -> Void

    @State private var model = StoryPageModel()
    @State private var known: Set<String>
    @State private var placed = false
    @State private var station = StoryStationPlacement()
    @State private var marker = 0.0
    @StateObject private var edge = StoryEdgeGuard()
    @StateObject private var pacer = StoryArrivalPacer()
    /// 点过「到了」的那一站；服务器说到了，才接着说它自己的话。
    @State private var asked: Int?
    @State private var told: Set<Int> = []
    /// 这一站的卡收走了：从它开始说话，到题关上。
    @State private var away: Int?
    /// 点开的那一站，做完了要回到它那里。
    @State private var doing: Int?
    /// 刚做完、页面正要停到它那里的那一站。
    @State private var landed: Int?
    /// 已经定了要开题、题还没盖上来：这一小会儿不许滚。
    @State private var isEntering = false
    /// 收起来又点开的那一站：话早说过了，对准就进，不再等。
    @State private var reopened: Int?
    @State private var knownDone: Set<Int>
    @State private var returning: Task<Void, Never>?
    /// 已经走上去的那一章；不是现在这一章，就还只有章名和第一句。
    @State private var released: String?
    @State private var sizer = StoryTypeCache()
    @State private var photo: Photo?
    @State private var isPhotoOpen = false
    /// 点小雷达打开的导航卡。
    @State private var nav = StoryNavDoor()
    @State private var chaptersOpen = false
    @State private var backgrounded = false
    @State private var reviewID: String?
    private var past: [StoryChapter] { page.trail?.prior ?? [] }
    private func historyID(_ id: String) -> String { "story.history." + id }
    @ScaledMetric(relativeTo: .body) private var em = 17.0
    /// 顶栏的字跟它长，和 `StoryBarView` 同一档。
    @ScaledMetric(relativeTo: .subheadline) private var barScale = 1.0

    private struct Photo { var url: URL, alt: String, frame: CGRect }

    @Environment(\.storyPage) private var page
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.scenePhase) private var scene
    @Environment(\.storyStill) private var storyStill
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    private static let space = "story.page", inside = "story.content", markerID = "story.marker"

    public init(chapter: StoryChapter, snapshot: StoryRunSnapshot, onEvent: @escaping (StoryEvent) -> Void) {
        self.chapter = chapter; self.snapshot = snapshot; self.onEvent = onEvent
        _known = State(initialValue: Set(StoryPageFlow.rows(chapter.blocks).map(\.id)))
        _knownDone = State(initialValue: StoryPageFlow.doneStops(chapter.blocks))
    }

    private var hold: StoryHold? { StoryPageFlow.hold(chapter.blocks, in: snapshot, last: page.next == .ending) }
    private var dragging: Bool { page.dragging || edge.isLocked }
    private var covered: Bool { chaptersOpen || page.isCovered || isSkyHidden }
    private var isSkyHidden: Bool { page.paused || page.overlay != nil || page.isCovered && !page.isCoverClear || isPhotoOpen || nav.isOpen }
    private var auto: Bool { placed && !page.busy && !voiceOver && !switchControl && !dragging && !covered && pacer.telling == nil && scene == .active }
    /// 此刻唯一一件该做的事。
    private var target: StoryCue.Target? {
        let now = StoryCue.current(chapter: chapter, snapshot: snapshot, busy: page.busy || pacer.telling != nil || raised, visible: model.visible)
        return StoryCue.demonstrates(now, snapshot: snapshot) ? now : nil
    }
    private var arrived: Int? {
        for case .stop(let stop) in chapter.blocks.map(\.kind) where stop.state == .arrived { return stop.id }
        return nil
    }
    private var revealScope: String { "\(page.scope?.key ?? "")|\(chapter.id)" }
    private var doneKey: String {
        chapter.blocks.map { if case .side(let side) = $0.kind, side.done { "s" } else if case .stop(let stop) = $0.kind, case .done = stop.state { "\(stop.id)" } else { "" } }.joined(separator: "|")
    }
    private var openKey: String { "\(chapter.id)|\(page.scope?.key ?? "")" }
    private var still: Bool { reduced || storyStill }
    /// 只有章名和第一句，别的都没出来。
    private var raised: Bool { !page.resuming && past.isEmpty && chapter.number == 1 && released != openKey && !still && !voiceOver && !switchControl }

    public var body: some View {
        GeometryReader { geo in
            let safe = geo.safeAreaInsets
            let bar = StoryHudLayout(scale: barScale), hud = self.hud(bar, width: geo.size.width), label = hud.nav?.label?.text(english: lang == .en)
            let basis = StoryPageLayout(width: geo.size.width, height: geo.size.height + safe.top + safe.bottom,
                                         safeTop: safe.top, safeBottom: safe.bottom, type: em / 17,
                                         sealed: skin.look == .paper && (page.stopsDone ?? 0) > 0,
                                         hud: bar.height(hasLabel: hud.nav != nil, stacked: hud.isStacked))
            let layout = docked(basis)
            ZStack(alignment: .top) {
                (skin.isLight ? skin.ground : StoryPaint.dark).ignoresSafeArea()
                StoryPageBackdrop(model: model, chapter: page.trail?.index ?? chapter.number, still: reduced,
                                  paused: isSkyHidden || scene != .active, dice: snapshot.phase != nil, artwork: page.chapterArt)
                    .opacity(raised ? StoryPageOpening.dim(skin.look) : 1)
                    .animation(raised ? nil : .timingCurve(0.4, 0, 0.2, 1, duration: StoryPageOpening.backdropSeconds), value: raised)
                StoryPageShadeView(isOn: page.overlay != nil)
                scroll(layout, viewport: geo)
                    .ignoresSafeArea(edges: .vertical)
                    .storyTapFinishesText()
                    .storyArrivalSkips(pacer)
                    .accessibilityElement(children: .contain)
                    .accessibilitySortPriority(StoryPageOrder.body.priority)
                    .accessibilityHidden(page.overlay != nil || page.isCovered || nav.isOpen)
                    .opacity(page.isTextHidden ? 0 : 1)
                    // 网页的 ease。做完回来那一下故事直接就在，成品从它上面飞过去；收起来的时候慢慢回来
                    .animation(reduced || !page.isTextHidden && doing == nil ? nil : .timingCurve(0.25, 0.1, 0.25, 1, duration: 0.3), value: page.isTextHidden)
                if let cover = page.cover {
                    cover.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                // 红印在下面：小雷达长出来盖住它
                if skin.look == .paper, let count = page.stopsDone, count > 0 {
                    StorySeals(count: count)
                        .modifier(StoryPageAround(raised: raised))
                        .padding(.leading, bar.sealLeft(label: label))
                        .padding(.top, layout.hudTop - Double(safe.top) + StoryHudLayout.sealTop)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .opacity(isBarAway ? 0 : 1)
                        .animation(reduced ? nil : .easeOut(duration: 0.22), value: isBarAway)
                }
                StoryBarView(title: StoryHudTitle.text(theme: page.theme, chapter: chapter.name), snapshot: snapshot, dragging: dragging, onBack: backing, asked: isBarAway, bare: page.barSkin != nil, hud: hud, onEvent: onEvent)
                    .environment(\.storySkin, page.barSkin ?? skin)
                    .modifier(StoryPageAround(raised: raised))
                    .accessibilityElement(children: .contain)
                    .accessibilitySortPriority(StoryPageOrder.bar.priority)
                    .accessibilityHidden(page.overlay != nil || nav.isOpen)
                if page.overlay == nil {
                    ZStack(alignment: .bottomTrailing) {
                        if let pet = page.pet, !covered, !page.paused, !page.isUncovering {
                            pet.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                                .scaleEffect(layout.petHeight / StoryPageLayout.petDock, anchor: .bottomTrailing)
                        }
                        if let listen = page.onListen {
                            StoryListenPill(model: model, away: page.petBubble > StoryPageLayout.tallBubble || covered, action: listen)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .modifier(StoryPageAround(raised: raised))
                    // 题开着时宠物和「边走边听」让开，也不接手指
                    .opacity(isPetAway ? 0 : 1)
                    .allowsHitTesting(!page.isCovered)
                    .accessibilityHidden(page.isCovered)
                    .animation(reduced ? nil : .easeOut(duration: 0.22), value: isPetAway)
                }
                navSheet.onChange(of: geo.size) { nav.resized() }
                if let overlay = page.overlay {
                    overlay.frame(maxWidth: .infinity, maxHeight: .infinity).ignoresSafeArea()
                }
                if let photo {
                    StoryLightbox(url: photo.url, alt: photo.alt, isPresented: $isPhotoOpen).storyPhotoOrigin(photo.frame)
                }
            }
        }
        .preference(key: StoryNoticeCoverKey.self, value: covered || raised || !placed)
        .environment(\.storyEdgeGuard, edge)
        .environment(\.storyGlyphLocator, page.reach?.locator)
        .environment(\.storyRevealScope, revealScope)
        .environment(\.storyImageOpen) { url, alt, frame in
            photo = Photo(url: url, alt: alt, frame: frame)
            isPhotoOpen = true
        }
        .onDisappear { save(); edge.releaseAll(); pacer.reset(); away = nil; returning?.cancel() }
        .onChange(of: covered, initial: true) { _, now in
            model.isCovered = now
            // 题关上了：没做完，卡回来，还能再点开；下一站的话重新算。话还没说完时（看大图）不动它。
            if !now, pacer.telling == nil { away = nil; pacer.reset() }
            isEntering = false
        }
        .onChange(of: page.paused) { _, now in if !now { pacer.reset() } }
        .onChange(of: page.interruption) { old, now in
            if let old, now == nil { placeStation(old) }
        }
        .onChange(of: scene) { _, now in
            if now != .active { save() }
            if now == .background { backgrounded = true }
            if now == .active, backgrounded {
                backgrounded = false
                if !covered { placeStation(.foreground) }
            }
        }
    }

    private func docked(_ basis: StoryPageLayout) -> StoryPageLayout {
        var layout = basis
        let pet = page.pet != nil || (snapshot.phase != nil && page.resuming)
        layout.dock = basis.safeBottom + (pet ? basis.petHeight : page.onListen != nil ? StoryPageLayout.listenDock : 0)
        return layout
    }

    // MARK: 顶栏

    /// 题、宠物那一面、整屏盖着：标题、下面一排、红印一起收掉。
    private var isBarAway: Bool { (page.onBack != nil || page.isCovered) && !page.isUncovering || page.overlay != nil }
    private var isPetAway: Bool { page.isCovered && !page.isUncovering }

    private func hud(_ bar: StoryHudLayout, width: Double) -> StoryHud {
        let page = self.page, (next, isHere) = ahead
        let desk = stopsHere.first(where: { $0.id == next }).map { StoryStartMode(page.stop($0).detail.runStartMode) == .desk } ?? false
        let label = StoryHudLabel.of(metres: isHere && !desk ? next.flatMap { page.meters($0) } : nil, hasStop: isHere, isEnding: StoryHudTitle.isEnding(chapter.name))
        var hud = StoryHud()
        hud.nav = StoryHud.Nav(label: label, bearing: { next.flatMap { page.bearing($0) } },
                               onMap: {},
                               number: next, radar: { next.flatMap { page.radar($0) } },
                               onSheet: isHere ? navOpener(next) : nil, returns: nav.returns)
        if desk || !isHere || next.flatMap({ page.radar($0)?.isReady }) != true { hud.nav = nil }
        if let trail = page.trail {
            hud.progress = StoryHudProgress(done: trail.index, total: trail.entries.count)
            hud.showChapters = { if !covered { chaptersOpen = true } }
        } else {
            hud.progress = StoryHudProgress(done: page.stopsDone, total: page.stopsTotal)
        }
        hud.bag = page.bag; hud.onBag = page.onBag
        hud.pet = page.petFace; hud.onPet = page.onPet
        let words = label?.text(english: lang == .en), buttons = 1 + (hud.bag == nil ? 0 : 1) + (hud.pet == nil ? 0 : 1)
        hud.isStacked = bar.stacks(width: width, label: words, progress: hud.progress, buttons: buttons)
        hud.isStackedByRadar = bar.stacks(width: width, label: words, progress: hud.progress, buttons: buttons, isRadar: true)
        return hud
    }

    /// 该去的那一站，和它在不在这一章。
    private var ahead: (stop: Int?, isHere: Bool) {
        let here = page.stops.isEmpty ? stopsHere : page.stops
        let open = here.filter { if case .done = $0.state { false } else { true } }.map(\.id)
        let next = page.nextStop ?? open.first
        return (next, next.map { open.contains($0) } ?? false)
    }

    // MARK: 导航卡

    /// 题、掷骰、宠物那一面、大图来了，导航卡让开。
    private var isNavBlocked: Bool { page.paused || page.overlay != nil || page.isCovered || isPhotoOpen || page.onBack != nil }

    /// 导航卡开着时，返回和左边缘侧滑先关它。
    private var backing: (() -> Void)? {
        guard nav.isOpen else { return page.onBack }
        return { nav.isOpen = false }
    }

    private func navOpener(_ stop: Int?) -> ((CGRect) -> Void)? {
        guard let stop else { return nil }
        return { circle in if !isNavBlocked { nav.open(stop, from: circle) } }
    }

    /// 开着才有这一层，收完就拆，地图不留。换站当场换内容；这一章走完、换章、切后台就关。
    @ViewBuilder private var navSheet: some View {
        if nav.isMounted, let stop = nav.stop {
            let page = self.page, now = ahead
            let name = (page.stops.isEmpty ? stopsHere : page.stops).first { $0.id == stop }?.name
            StoryNavSheet(number: stop, origin: nav.origin, isOpen: $nav.isOpen,
                          guide: { (page.guide(stop) ?? StoryNavGuide()).filled(metres: page.meters(stop), name: name) }, spot: { page.radar(stop) },
                          onMap: { page.onMap(stop) }, onTap: { onEvent(.feel("tap")) }) { nav.gone(returning: !isNavBlocked) }
                .onChange(of: now.isHere ? now.stop : nil) { _, to in nav.moved(to: to) }
                .onChange(of: chapter.id) { nav.isOpen = false }
                .onChange(of: isNavBlocked) { _, blocked in if blocked { nav.isOpen = false } }
                .onChange(of: scene) { _, now in if now == .background { nav.gone(returning: false) } }
        }
    }

    // MARK: 滚动

    private func signature(_ l: StoryPageLayout) -> String {
        "\(l.width)x\(l.height)/\(l.type)/\(skin.look.rawValue)/\(skin.bodyFont ?? "")/\(lang.rawValue)"
    }

    private func scroll(_ layout: StoryPageLayout, viewport: GeometryProxy) -> some View {
        let rows = StoryPageFlow.rows(chapter.blocks), sign = signature(layout), chapterID = chapter.id
        let scope = page.scope, opened = openKey, space = Self.space, done = StoryPageFlow.doneStops(chapter.blocks), intro = self.intro(rows, layout)
        return ScrollViewReader { proxy in
            // 分两段写：连成一串，机器忙的时候编译器推不完
            let shown = ScrollView {
                content(rows, layout: layout, proxy: proxy)
                    .environment(\.storyStill, true)
                    .background(alignment: .top) { landing }
                    .transformAnchorPreference(key: StoryStationAnchor.self, value: .bounds) { target, bounds in
                        target?.content = bounds
                    }
                    .backgroundPreferenceValue(StoryStationAnchor.self) { target in
                        if let target, let content = target.content {
                            let body = viewport[content], card = viewport[target.bounds]
                            let y = layout.stationOffset(top: card.minY - body.minY, cardHeight: card.height,
                                                         contentHeight: body.height)
                            stationMarker(y, reply: target.reply, proxy: proxy)
                        }
                    }
                    #if os(iOS)
                    .background { StoryHandProbe(hand: model.hand) }
                    #endif
                    .onGeometryChange(for: StoryPageMeasure.self) { geo in
                        let f = geo.frame(in: .named(space))
                        return StoryPageMeasure(offset: -f.minY, content: f.height)
                    } action: { m in
                        guard chapterID == model.chapterID else { return }
                        model.scrolled(m, rows: rows, layout: layout, signature: sign)
                        model.newlySeen(rows, layout: layout).forEach(page.onSeen)
                    }
            }
            .coordinateSpace(.named(Self.space))
            .scrollIndicators(.hidden)
            .scrollDisabled(dragging || isEntering || page.arriving != nil || page.overlay != nil || page.isCovered)
            .mask { fade(layout) }
            .storyCueHost(covered: covered) { seek(proxy, layout) }
            .opacity(placed ? 1 : 0)
            .animation(reduced ? nil : .easeOut(duration: 0.2), value: placed)
            .id(opened)
            .transition(.identity)
            .background {
                StoryPageTicker(model: model, fresh: "\(auto)|\(hold?.id ?? 0)", ask: { settle(proxy, layout) }, save: save)
            }
            shown
                .sheet(isPresented: $chaptersOpen, onDismiss: {
                    defer { reviewID = nil }
                    if let id = reviewID, past.contains(where: { $0.id == id }) {
                        proxy.scrollTo(historyID(id), anchor: .top)
                    }
                }) {
                    if let trail = page.trail {
                        StoryChaptersSheet(trail: trail) { id in
                            reviewID = id
                            chaptersOpen = false
                        }
                    }
                }
                .onChange(of: chaptersOpen) { _, open in
                    if !open, reviewID == nil { placeStation(.history) }
                }
                .onAppear { connect(proxy, layout) }
                .onChange(of: "\(opened)|\(sign)|\(rows.map(\.id))") { connect(proxy, layout) }
                .onChange(of: opened, initial: true) { old, now in
                    if old != now { save() } // 先把老位置存给原来那个人、那一局
                    placed = false
                    if page.resuming { placeStation(.resume) }
                    model.history = past.map { historyID($0.id) } + [StoryPageModel.live]
                    model.open(chapter, hold: hold?.id, scope: scope, layout: sign, saved: page.store.load)
                    save()
                    known = Set(rows.map(\.id)); knownDone = done
                    // 回到上次读的地方，就不从头出场了。
                    if model.keeper.place.blockID != nil { release(opened, animated: false) }
                }
                .task(id: "\(opened)|\(covered)|\(raised)|\(page.arriving == nil)") {
                    guard raised, !covered, page.arriving == nil, (try? await Task.sleep(for: .seconds(intro.hold))) != nil else { return }
                    release(opened)
                }
                .onChange(of: model.begun) { _, begun in if begun { release(opened) } }
                .simultaneousGesture(TapGesture().onEnded { release(opened) })
                .onChange(of: done) { old, now in
                    knownDone = now
                    if let id = doing, now.contains(id), !old.contains(id) { comeBack(to: id, proxy, layout) }
                }
                .onChange(of: rows.map(\.id)) { _, ids in known = Set(ids) }
                // 做没做完变了，行还是那几行：记号在哪要照新的答
                .onChange(of: doneKey) { connect(proxy, layout) }
                .onChange(of: layout.seen) { connect(proxy, layout) }
                .onChange(of: hold?.id) { _, id in model.setPending(id) }
                .onChange(of: arrived) { _, id in if let id, id == asked { tell(id, proxy, layout) } }
                .onChange(of: reopened) { _, id in
                    guard let id else { return }
                    reopened = nil
                    tell(id, proxy, layout)
                }
                .onChange(of: pacer.telling) { was, now in
                    // 话说完了，或者点了一下不等：先停住、再对准一次，60 毫秒后开题
                    guard now == nil, let was, was == doing, away == was else { return }
                    steady(was, proxy, layout)
                }
                .onChange(of: sign) { _, _ in
                    if placed || page.resuming { placeStation(.resize) }
                }
                .task(id: "\(opened)|\(sign)") {
                    // 章首和纯阅读仍用原书签。当前站由同一轮布局里的目标线直接停好。
                    if case .stop = hold, page.resuming || (placed && model.chapterID == chapter.id) { return }
                    await restore(proxy, rows: rows, layout: layout, sign: sign)
                }
        }
    }

    @discardableResult private func placeStation(_ reason: StoryStationPlacement.Reason) -> Bool {
        guard case .stop(let stop) = hold, away != stop.id else { return false }
        returning?.cancel()
        station.request(reason)
        return true
    }

    /// 卡、正文和目标线属于同一轮布局。异步地图和滚动回报不会重新发出请求。
    private func stationMarker(_ y: Double, reply: Bool, proxy: ScrollViewProxy) -> some View {
        let sequence = station.sequence
        return VStack(spacing: 0) {
            Color.clear.frame(height: y)
            Color.clear.frame(height: 1).id(StoryStationAnchor.marker)
            Spacer(minLength: 0)
        }
        .onChange(of: reply) { _, reply in
            if reply { placeStation(.reply) }
        }
        .task(id: sequence) {
            guard !Task.isCancelled, let animate = station.take(sequence, reduced: reduced) else { return }
            var transaction = Transaction(animation: animate ? .easeInOut(duration: 0.36) : nil)
            transaction.disablesAnimations = !animate
            withTransaction(transaction) { proxy.scrollTo(StoryStationAnchor.marker, anchor: .top) }
            model.restored()
            placed = true
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// 滚动的落点：一条看不见的线，摆到哪就能滚到哪。
    private var landing: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: max(0, marker))
            Color.clear.frame(height: 1).id(Self.markerID)
            Spacer(minLength: 0)
        }
        .accessibilityHidden(true)
    }

    private func restore(_ proxy: ScrollViewProxy, rows: [StoryPageRow], layout: StoryPageLayout, sign: String) async {
        let sequence = station.sequence
        defer { if !Task.isCancelled, sequence == station.sequence { placed = true } }
        for _ in 0..<20 {
            guard (try? await Task.sleep(for: .milliseconds(30))) != nil else { return }
            guard let y = model.restoreTarget(rows: rows, layout: layout, signature: sign) else { continue }
            guard sequence == station.sequence else { return }
            if abs(y - model.offset) > 1 {
                marker = y
                guard (try? await Task.sleep(for: .milliseconds(20))) != nil else { return }
                guard sequence == station.sequence else { return }
                proxy.scrollTo(Self.markerID, anchor: .top)
                guard (try? await Task.sleep(for: .milliseconds(20))) != nil else { return }
            }
            break
        }
        model.restored()
    }

    private func release(_ key: String, animated: Bool = true) {
        guard released != key else { return }
        var now = Transaction()
        now.disablesAnimations = !animated
        withTransaction(now) { released = key }
    }

    private func intro(_ rows: [StoryPageRow], _ layout: StoryPageLayout) -> StoryPageIntro {
        StoryPageIntro(first: rows.lazy.compactMap(Self.words).first, skin: skin, layout: layout, unit: em / 17, cache: sizer)
    }

    private func save() {
        guard let scope = model.scope else { return }
        page.store.save(model.keeper.place, scope)
    }

    private func fade(_ l: StoryPageLayout) -> some View {
        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .clear, location: l.fadeStart / l.height),
                               .init(color: .black, location: l.fadeTop / l.height), .init(color: .black, location: 1 - l.fadeBottom / l.height),
                               .init(color: .clear, location: 1 - l.fadeEnd / l.height), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
    }

    // MARK: 接着滑

    private func settle(_ proxy: ScrollViewProxy, _ layout: StoryPageLayout) { act(model.tick(auto: auto), tapped: false, proxy, layout) }

    private func act(_ outcome: StoryPageWay.Outcome?, tapped: Bool, _ proxy: ScrollViewProxy, _ layout: StoryPageLayout) {
        switch outcome {
        case .enter:
            guard !page.busy, !covered, hold == nil else { return }
            save()
            onEvent(.feel("chapter"))
            onEvent(.nextChapter(from: page.next == .ending ? model.dieSpot : nil))
        case .blocked:
            guard let hold else { return }
            let words = StoryPageCopy.held(hold)
            page.onNotice(words)
            AccessibilityNotification.Announcement(words.text(lang)).post()
            // 点了才带回去；只是滑到底，不抢读者的滚动。
            guard tapped else { return }
            let block = chapter.blocks.first { block in
                switch (hold, block.kind) {
                case (.stop(let held), .stop(let stop)): held.id == stop.id
                case (.die, .rollEntry): true
                default: false
                }
            }
            if let block { go(to: block.id, proxy, layout) } else { onEvent(.findRoll) }
        case nil: break
        }
    }

    private func go(to blockID: String, _ proxy: ScrollViewProxy, _ layout: StoryPageLayout) {
        guard let row = StoryPageFlow.rowID(of: blockID, in: StoryPageFlow.rows(chapter.blocks)), let f = model.frame(row) else { return }
        slide(to: f.top - layout.line, proxy, reduced ? nil : .easeInOut(duration: 0.5))
    }

    private func slide(to y: Double, _ proxy: ScrollViewProxy, _ motion: Animation?) {
        let sequence = station.sequence
        marker = max(0, y)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(20))
            guard station.sequence == sequence else { return }
            withAnimation(motion) { proxy.scrollTo(Self.markerID, anchor: .top) }
        }
    }

    /// 从题里回来：这一站的记号停在离顶 276 的地方。上面补了字、图才下来，也一直对着它，手一碰就不管了。
    private func comeBack(to id: Int, _ proxy: ScrollViewProxy, _ layout: StoryPageLayout) {
        doing = nil; away = nil; landed = id
        guard let block = chapter.blocks.first(where: { if case .stop(let stop) = $0.kind { stop.id == id } else { false } }) else { return }
        let model = model
        returning?.cancel()
        let turns = voiceOver || switchControl ? 43 : 500
        returning = Task { @MainActor in
            var aligned: Double?
            for _ in 0..<turns {
                guard (try? await Task.sleep(for: .milliseconds(60))) != nil, model.hand.touch == .none else { return }
                guard let f = model.frame(block.id) else { continue }
                let y = model.reachable(f.top - StoryPageLayout.backTop, height: layout.height)
                if abs(y - model.offset) <= 1 { aligned = y; continue }
                // 该停的地方没变，页面却走了：是别的办法滚的（点状态栏、旁白），不跟它抢
                if let aligned, abs(aligned - y) <= 1 { return }
                aligned = nil
                slide(to: y, proxy, nil)
            }
        }
    }

    /// 主机要问的三样位置。
    private func connect(_ proxy: ScrollViewProxy, _ layout: StoryPageLayout) {
        guard let reach = page.reach else { return }
        let model = model
        reach.telling = {
            guard let id = doing, told.contains(id), let stop = Self.stop(id, in: chapter) else { return [] }
            return StoryArrival.spoken(page.stop(stop).lines)
        }
        reach.seen = layout.seen
        reach.die = { model.dieSpot == .zero ? nil : model.dieSpot }
        reach.mark = { id in
            // 写过的那句整宽留着：没有小记号，成品就落在它自己那一行上
            let isWhole = Self.stop(id, in: chapter).map { page.stop($0).keepsake != nil } ?? false
            guard let block = Self.marked(id, in: chapter) else { return nil }
            let size = StoryEchoMetrics.markSize, unit = layout.type
            @MainActor func target() -> Double? { model.frame(block).map { model.reachable($0.top - StoryPageLayout.backTop, height: layout.height) } }
            // 多半早就停好了，那就不等；没停好的，先停好再答，东西才飞得准。
            for _ in 0..<8 {
                guard let y = target() else { break }
                if abs(y - model.offset) <= 1 { break }
                slide(to: y, proxy, nil)
                try? await Task.sleep(for: .milliseconds(40))
            }
            if id > 0 { comeBack(to: id, proxy, layout) }
            return model.frame(block).map {
                isWhole ? CGRect(x: 0, y: $0.top - model.offset, width: layout.width, height: 1) : CGRect(x: layout.margin + StoryEchoMetrics.markX, y: $0.top - model.offset + StoryEchoMetrics.markY(scale: unit), width: size, height: size)
            }
        }
    }

    private static func stop(_ id: Int, in chapter: StoryChapter) -> StoryStop? {
        for case .stop(let stop) in chapter.blocks.map(\.kind) where stop.id == id { return stop }
        return nil
    }

    /// 做完了、行首有记号的那一块。写过的话留下的是字，不往记号里缩。
    private static func marked(_ id: Int, in chapter: StoryChapter) -> String? {
        chapter.blocks.first { block in
            switch block.kind {
            case .stop(let stop):
                guard stop.id == id, case .done(let answer) = stop.state else { return false }
                if case .said = answer { return false }
                return true
            case .side(let side):
                guard id == 0, side.done else { return false }
                if case .said = side.answer { return false }
                return true
            default: return false
            }
        }?.id
    }

    /// 这一行真正排出来的字；不是正文就没有。
    private static func words(_ row: StoryPageRow) -> String? {
        guard case .text(let text) = row.kind else { return nil }
        return row.tails.isEmpty ? text : StoryTextFlow.beforeDie(text)
    }

    /// 旁白的「现在要做的」：先滚到它那里。
    private func seek(_ proxy: ScrollViewProxy, _ layout: StoryPageLayout) {
        guard let target = StoryCue.current(chapter: chapter, snapshot: snapshot, busy: page.busy) else { return }
        if let block = chapter.blocks.first(where: target.points(at:)) { go(to: block.id, proxy, layout) }
    }

    // MARK: 到站

    private func openStop(_ stop: StoryStop) {
        doing = stop.id; landed = nil
        returning?.cancel()
        // 已经到了的（收起来过、杀掉重进）：不用再问到没到，直接接着说
        if stop.state == .arrived { reopened = stop.id; return }
        asked = stop.id
        onEvent(.openStop(stop.id))
    }

    private func tell(_ id: Int, _ proxy: ScrollViewProxy, _ layout: StoryPageLayout) {
        asked = nil
        guard let block = chapter.blocks.first(where: { if case .stop(let s) = $0.kind { s.id == id } else { false } }), case .stop(let stop) = block.kind else { return }
        if page.stop(stop).choices != nil {
            // 内联选择自己在回执出现时滚一次，不再启动答题页回飞的跟随任务。
            doing = nil
            told.insert(id)
            return
        }
        let lines = page.stop(stop).lines, model = model, again = told.contains(id)
        // 卡当场收走，话在它原来的地方直接出来，都不淡。
        if !StoryArrival.spoken(lines).isEmpty { told.insert(id); away = id }
        pacer.begin(stop: id, lines: lines, waitsForTap: voiceOver) { stop in
            onEvent(.openStop(stop))
            // 题没开成，卡要回来，不能让人没处点。
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.5))
                if !model.isCovered, away == stop { away = nil; isEntering = false }
            }
        }
        // 听过了，马上走，不再等
        if again { steady(id, proxy, layout, after: 30); pacer.enter() }
        guard told.contains(id), !again else { return }
        Task { @MainActor in
            // 等卡收走、话排好再量。
            try? await Task.sleep(for: .milliseconds(40))
            guard let f = model.frame(block.id) else { return }
            slide(to: f.top + f.height - gap - layout.toldBottom, proxy, reduced ? nil : .easeInOut(duration: 0.6))
        }
    }

    /// 开题前的那一下：滑着的停住，最后一句的底边对到该在的高度，题没盖上来以前不许再滚。
    private func steady(_ id: Int, _ proxy: ScrollViewProxy, _ layout: StoryPageLayout, after wait: Int = 10) {
        isEntering = true
        model.hand.stop()
        guard let block = chapter.blocks.first(where: { if case .stop(let s) = $0.kind { s.id == id } else { false } }) else { return }
        let model = model
        Task { @MainActor in
            // 卡刚收走时先等它排好
            try? await Task.sleep(for: .milliseconds(wait))
            if let f = model.frame(block.id) { slide(to: f.top + f.height - gap - layout.toldBottom, proxy, nil) }
        }
    }

    // MARK: 内容

    private func content(_ rows: [StoryPageRow], layout: StoryPageLayout, proxy: ScrollViewProxy) -> some View {
        let grow = reduced ? [:] : StoryPageFlow.growth(old: known, new: rows.map(\.id))
        // 刚换章时 `known` 还是上一章的，不算新长出来的；做完一站接出来的那几段直接在，只有掷完才升上来。
        let fresh = model.chapterID == chapter.id && StoryPageFlow.doneStops(chapter.blocks) == knownDone ? grow : [:]
        let raised = self.raised
        let entrance = raised && page.arriving == nil
            ? StoryArrive(y: 0, opacity: 0, blur: 0, motion: .storyTitle)
            : StoryArrive(y: 0, opacity: 1, motion: .easeOut(duration: 0.2))
        let chapterID = chapter.id, target = self.target, opening = rows.first { if case .text = $0.kind { true } else { false } }?.id
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(past) { prior in
                StoryPastChapter(chapter: prior)
                    .padding(.top, layout.titleTop)
                    .id(historyID(prior.id))
                    .modifier(StoryRowProbe(id: historyID(prior.id), length: nil, space: Self.inside) {
                        model.measured($0, chapterID: chapterID, layout: layout)
                    })
            }
            VStack(alignment: .leading, spacing: 0) {
                Color.clear.frame(height: layout.titleTop)
                StoryChapterName(kicker: StoryPageCopy.kicker(number: chapter.number, theme: page.theme).text(lang), name: chapter.name, isShaded: true, arriving: page.arriving)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilitySortPriority(StoryPageOrder.title.priority)
                    .modifier(entrance)
                    .padding(.bottom, StoryChapterName.after)
                if let stop = stopsHere.first(where: { $0.state == .open }), rows.first?.kind != .stop(stop),
                   page.nextStop == nil || page.nextStop == stop.id {
                    let extra = destination(stop)
                    // A chapter lead is a map shortcut. Without a map it would just
                    // duplicate the destination's name without either action.
                    if !extra.detail.anywhere, extra.choices == nil, extra.detail.pin != nil || extra.map != nil {
                        StoryStopCard(stop: stop, distance: extra.distance, map: extra.map, cued: false, lead: true,
                                      onOpen: {}, onMap: { page.onMap(stop.id) })
                            .storyStopDetail(extra.detail)
                            .padding(.bottom, 24)
                    }
                }
            }
            .modifier(StoryRowProbe(id: StoryPageModel.live, length: nil, space: Self.inside) {
                model.measured($0, chapterID: chapterID, layout: layout)
            })
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    let delay = fresh[row.id]
                    VStack(alignment: .leading, spacing: 0) { view(row, layout, target) }
                        .environment(\.storyTextPace, row.id == opening && raised && page.arriving == nil ? .opening : raised ? .hold : .reading)
                        .storyCue(active: target == .readOn && !model.begun && row.id == rows.first?.id, kind: .scroll)
                        .modifier(StoryArrive(y: 0, opacity: delay == nil ? 1 : 0, motion: .easeOut(duration: 0.52).delay(delay ?? 0)))
                        .modifier(StoryPageRest(raised: raised && row.id != opening, index: index))
                        .modifier(StoryRowProbe(id: row.id, length: length(row), space: Self.inside) { model.measured($0, chapterID: chapterID, layout: layout) })
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(StoryPageOrder.body.priority)
            tail(layout, target, proxy, chapterID: chapterID)
                .modifier(StoryPageRest(raised: raised, index: rows.count))
        }
        .padding(.horizontal, layout.margin)
        .frame(width: layout.width)
        .coordinateSpace(.named(Self.inside))
    }

    /// 一章的尾巴：下一章的名字。还有一站没做完时，这一章就到那张卡为止，下面什么都没有。
    @ViewBuilder private func tail(_ layout: StoryPageLayout, _ target: StoryCue.Target?, _ proxy: ScrollViewProxy, chapterID: String) -> some View {
        if case .stop = hold {
            Color.clear.frame(height: away == nil ? layout.stationInset - Self.cardAfter : layout.endSpace(after: gap))
        } else {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                StoryNextRow(model: model, next: page.next, theme: page.theme, hold: hold, hasDice: snapshot.phase != nil && snapshot.end == nil,
                             layout: layout, cued: target == .nextChapter) { act(model.tap(), tapped: true, proxy, layout) }
                    .modifier(StoryRowProbe(id: StoryPageModel.nextID, length: nil, space: Self.inside) { model.measured($0, chapterID: chapterID, layout: layout) })
                Color.clear.frame(height: layout.nextBottom)
            }
            .frame(minHeight: layout.tail)
            .accessibilitySortPriority(StoryPageOrder.next.priority)
        }
    }

    /// 主机没给这一章的全部站时，用正文里有的。
    private var stopsHere: [StoryStop] {
        var out: [StoryStop] = []
        for case .stop(let stop) in chapter.blocks.map(\.kind) { out.append(stop) }
        return out
    }

    private func length(_ row: StoryPageRow) -> Int? {
        if case .text(let text) = row.kind { text.count } else { nil }
    }

    @ViewBuilder private func view(_ row: StoryPageRow, _ layout: StoryPageLayout, _ target: StoryCue.Target?) -> some View {
        let block = chapter.blocks.first { $0.id == row.id }
        let events = block?.events ?? []
        if let block, !block.pickupIDs.isEmpty || !events.isEmpty,
           placed, scene == .active, !page.paused, !covered, !raised, let frame = model.frame(row.id),
           StoryItemGains.readPast(offset: model.shownOffset, height: layout.height,
                                   rowBottom: frame.top + frame.height, atEnd: model.atEnd) {
            Color.clear.frame(height: 0)
                .preference(key: StoryReachedItems.self, value: block.pickupIDs)
                .preference(key: StoryReachedLines.self, value: events.compactMap {
                    if case .line(let line) = $0 { return line }
                    return nil
                })
        }
        if let album = events.first(where: { if case .album = $0 { return true }; return false }) {
            StoryBagBlockView(album, visible: model.visible.contains(row.id), readOnly: false).padding(.bottom, gap)
        } else {
            ordinaryRow(row, layout, target)
        }
    }

    @ViewBuilder private func ordinaryRow(_ row: StoryPageRow, _ layout: StoryPageLayout, _ target: StoryCue.Target?) -> some View {
        switch row.kind {
        case .text(let text):
            StoryTextView(text: Self.words(row) ?? text, revealed: false, tail: tail(row, layout, target))
                .padding(.bottom, gap)
        case .image(let url, let alt, let aspect):
            StoryImageView(url: url, alt: alt, aspect: aspect, revealKey: row.id)
                .padding(.horizontal, -layout.margin)
                .padding(.top, StoryImageView.above)
                .padding(.bottom, StoryImageView.below)
        case .stop(let stop):
            if case .done = stop.state {
                StoryCompletedStop(stop: stop).padding(.bottom, 24)
            } else {
                stopRow(stop, target)
            }
        case .side(let side):
            StorySideRow(side: side, cued: target == .side(side.id)) { doing = nil; onEvent(.openSide(side.id)) }
        case .roll, .rollEntry:
            EmptyView() // `StoryPageFlow.rows` 已经把骰子并到句尾
        }
    }

    private func destination(_ stop: StoryStop) -> StoryStopExtra {
        var extra = page.stop(stop)
        guard stop.state == .open || stop.state == .arrived || stop.state == .checking else { return extra }
        let place = StoryDestination(name: stop.name, address: extra.detail.address, hidden: extra.detail.addressHidden,
                                     point: extra.detail.pin ?? page.radar(stop.id)?.stop,
                                     meters: page.meters(stop.id), locationRequired: extra.detail.locationRequired,
                                     validationMethod: extra.detail.validationMethod, runStartMode: extra.detail.runStartMode)
        extra.detail.anywhere = place.anywhere
        if extra.detail.addressHidden { extra.detail.address = nil }
        if StoryStartMode(extra.detail.runStartMode) == .desk {
            extra.distance = nil
            extra.detail.walk = nil
        }
        extra.detail.pin = place.pin
        extra.detail.place = place.title
        if let minutes = place.minutes {
            extra.detail.walk = lang == .en ? "\(minutes) min walk" : "走过去 \(minutes) 分钟"
        }
        return extra
    }

    /// 还没做完的一站：先是它自己的话（说过才有），再是卡。说话和做题的时候卡收着。
    private func stopRow(_ stop: StoryStop, _ target: StoryCue.Target?) -> some View {
        let extra = destination(stop)
        return VStack(alignment: .leading, spacing: 0) {
            if told.contains(stop.id) && extra.choices == nil {
                // 网页里这几句一收卡就完整在那儿，不一个字一个字写，也不跟着远近淡。
                StoryStopTelling(stopID: stop.id, lines: extra.lines, pacer: pacer)
                    .environment(\.storyStill, true)
                    .opacity(page.isToldHidden && doing == stop.id ? 0 : 1)
                    .animation(nil, value: page.isToldHidden)
                    .padding(.bottom, gap)
            }
            if let choices = extra.choices {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(extra.lines.enumerated()), id: \.offset) { _, line in
                        StoryTextView(text: line, revealed: true, tail: nil)
                    }
                    choices
                }
                .disabled(page.busy || covered || (page.nextStop != nil && page.nextStop != stop.id))
                .padding(.bottom, Self.cardAfter)
            } else if away != stop.id {
                StoryStopCard(stop: stop, distance: extra.distance, map: extra.map, cued: target == .goToStop(stop.id) || target == .answerStop(stop.id),
                              onOpen: { openStop(stop) }, onMap: { page.onMap(stop.id) })
                    .storyStopDetail(extra.detail)
                    .anchorPreference(key: StoryStationAnchor.self, value: .bounds) { .init(bounds: $0, reply: false) }
                    .disabled(page.busy || covered || (page.nextStop != nil && page.nextStop != stop.id))
                    .padding(.top, 8)
                    .padding(.bottom, Self.cardAfter)
            }
        }
    }

    private static let cardAfter = 30.0
    private var gap: Double { StoryTextMetrics(look: skin.look, pal: skin.pal).gap }

    private func tail(_ row: StoryPageRow, _ layout: StoryPageLayout, _ target: StoryCue.Target?) -> StoryTextTail? {
        guard !row.tails.isEmpty else { return nil }
        let can = snapshot.canOpenDie && !page.busy
        return StoryTextTail(count: row.tails.count, width: layout.dieSlot) { i in
            let tail = row.tails[i]
            switch tail.kind {
            case .entry(let label):
                return AnyView(StoryPageDieButton(label: label, size: layout.die, cued: target == .roll(blockID: tail.id)) { spot in
                    onEvent(.feel("tap"))
                    model.dieSpot = spot
                    onEvent(.roll(blockID: tail.id, from: spot))
                }.disabled(!can))
            case .rolled(let roll):
                return AnyView(StoryDie(roll: roll, size: layout.die * 40 / 34)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(StoryPageCopy.rolled(roll).text(lang))))
            }
        }
    }
}

struct StoryStationAnchor: PreferenceKey {
    struct Target {
        let bounds: Anchor<CGRect>
        let reply: Bool
        var content: Anchor<CGRect>?
    }
    static let marker = "story.station.marker"
    static var defaultValue: Target? { nil }
    static func reduce(value: inout Target?, nextValue: () -> Target?) {
        if let next = nextValue() { value = next }
    }
}

/// 量一行在内容里的位置。滚动时不变，所以不会每一帧都来。
private struct StoryRowProbe: ViewModifier {
    let id: String, length: Int?, space: String
    let report: (StoryRowFrame) -> Void

    func body(content: Content) -> some View {
        let id = id, length = length, space = space
        content.onGeometryChange(for: StoryRowFrame.self) { geo in
            let f = geo.frame(in: .named(space))
            return StoryRowFrame(id: id, top: f.minY, height: f.height, length: length)
        } action: { report($0) }
    }
}

/// 到底以后每 60 毫秒问一次停稳没有；停下来 0.4 秒存一次位置。单独一个视图，免得整页跟着重画。
/// `fresh` 变了就重新开始问，问的永远是最新的状态。
private struct StoryPageTicker: View {
    let model: StoryPageModel, fresh: String
    let ask: () -> Void, save: () -> Void
    var body: some View {
        Color.clear
            .task(id: "\(model.waiting)|\(fresh)") {
                while model.waiting, (try? await Task.sleep(for: .milliseconds(60))) != nil { ask() }
            }
            .task(id: model.moves) {
                guard model.moves > 0, (try? await Task.sleep(for: .milliseconds(400))) != nil else { return }
                save()
            }
    }
}

// MARK: 预览

private struct StoryPagePreview: View {
    var dice = true, stopDone = false
    @State private var number = 1

    private var first: StoryChapter {
        let state: StoryStop.State = stopDone ? .done(.text("收音机")) : .open
        var blocks: [StoryBlock] = [
            StoryBlock(id: "1a", kind: .text("最后一班车走了，柜台的灯还亮着。架子上只剩一只旧收音机，标签上的字被雨水泡开了。")),
            StoryBlock(id: "1i", kind: .image(nil, alt: "柜台上的旧收音机", aspect: 4 / 3)),
            StoryBlock(id: "1s", kind: .stop(StoryStop(id: 1, name: "旧物柜台", state: state))),
            StoryBlock(id: "1b", kind: .text("你拧了一下旋钮，它自己响了起来。")),
        ]
        if dice { blocks.append(StoryBlock(id: "1d", kind: .rollEntry(label: "陪我掷一次"))) }
        return StoryChapter(id: "1", number: 1, name: "失物柜台", blocks: blocks)
    }
    private var second: StoryChapter {
        let side = StorySide(id: "x", name: "看看背面写了什么", lines: ["背面的字是用铅笔写的。"])
        var blocks: [StoryBlock] = [StoryBlock(id: "2a", kind: .text("收音机里夹着一张明信片，地址只写了一半。"))]
        if dice { blocks.append(StoryBlock(id: "2d", kind: .roll(DieResult(shown: 18, need: 16, ok: true, lucky: false)))) }
        blocks.append(StoryBlock(id: "2x", kind: .side(side)))
        return StoryChapter(id: "2", number: 2, name: "没寄出的明信片", blocks: blocks)
    }

    var body: some View {
        StoryPageView(chapter: StoryTrail.visible(number == 1 ? first : second), snapshot: StoryRunSnapshot(vitals: dice ? RunStats(hp: 3, sta: 8, luck: 2) : nil, rollable: dice && stopDone && number == 1 ? .mid : nil)) { event in
            if case .nextChapter = event { number = 2 }
        }
        .storyPage(StoryPageContext(next: number == 1 ? .chapter(number: 2, name: "没寄出的明信片") : .ending, theme: "最后一件失物",
                                    trail: StoryTrail([first, second], current: String(number))))
    }
}

#Preview("站没做完，进不去") { StoryPagePreview() }
#Preview("能接着滑") { StoryPagePreview(stopDone: true) }
#Preview("没有掷骰") { StoryPagePreview(dice: false, stopDone: true) }
#Preview("最大字号") { StoryPagePreview(stopDone: true).environment(\.dynamicTypeSize, .accessibility5) }
#Preview("English") { StoryPagePreview(stopDone: true).environment(\.cheinLang, .en) }
