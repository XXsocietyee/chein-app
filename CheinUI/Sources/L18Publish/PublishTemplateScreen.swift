import SwiftUI
import CheinAssets
import CheinDesign
import CheinRoute

struct PublishTemplateScreen: View {
    @Environment(\.l18HasSystemBack) private var hasSystemBack
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title) private var introSize: CGFloat = 32
    @State private var live: String
    @State private var toast: CheinCopy?
    @State private var morph = false
    @State private var opened: String?
    @State private var shown = false
    @State private var retrying = false
    @State private var retried = 0
    @State private var pulse = false
    @State private var toastSeq = 0
    @State private var pushed: L18Route?
    /// Live: signed out at the gate; back to the intro once someone signs in.
    @State private var signInResume: String?

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    /// Prototype `field`: the covers show in normal, failed and error (the error keeps the covers and adds a status line).
    private var showsOrbit: Bool { live == "normal" || live == "failed" || live == "error" }

    var body: some View {
        ZStack {
            CheinAmbientGround().ignoresSafeArea()
            Group {
                if showsOrbit {
                    // Prototype: the field blooms in (opacity 0 → 1, 0.6 s).
                    orbit
                        .allowsHitTesting(!morph)
                        .opacity(shown || reduceMotion ? 1 : 0)
                        .animation(reduceMotion ? nil : CheinMotion.push, value: shown)
                }
                if live == "empty" {
                    // Prototype `.tb-pi-empty`: no covers, one dashed 玩 seal (72 pt, -6°) at right 40 / top 190, 80 %.
                    CheinPaperSeal("玩", size: 72, angle: -6, stamped: false)
                        .opacity(0.8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(.top, 190)
                        .padding(.trailing, 40)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }
                if live == "signed-out" {
                    // State gap (create area): creating a play needs an account; guests see sign-in, not a form they cannot save.
                    VStack(spacing: 0) {
                        if !hasSystemBack { nav }
                        L18TopicEdStateBox(
                            icon: "person",
                            title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                            detail: CheinCopy(zh: "登录后创建节点玩法，草稿会保存在你的账号里", en: "Sign in to create a stop game. Drafts are saved to your account."),
                            button: L18Copy.login
                        ) {
                            opened = CheinLink.to("login")
                            pushed = L18Route("login")
                        }
                        Spacer(minLength: 0)
                    }
                } else if typeSize.isAccessibilitySize {
                    VStack(spacing: 0) {
                        if !hasSystemBack { nav }
                        ScrollView {
                            VStack(alignment: .leading, spacing: CheinSpace.side) {
                                stage
                                copy.padding(.horizontal, CheinSpace.side)
                                cta
                            }
                            .padding(.vertical, CheinSpace.side)
                        }
                        .background(CheinColor.ground.opacity(0.85))
                    }
                } else {
                    // Copy rises 10 pt after 0.2 s; the CTA after 0.4 s. Prototype `.tb-pi-copy`: left 24, right 118,
                    // centred at 46 % of the screen. Loading shows only the skeleton.
                    copy
                        .opacity(live == "loading" ? 0 : 1)
                        .padding(.leading, CheinSpace.side + CheinRadius.xs)
                        .padding(.trailing, 118)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .offset(y: -CheinSpace.side * 2)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .opacity(shown || reduceMotion ? 1 : 0)
                        .offset(y: shown || reduceMotion ? 0 : CheinRadius.xs + 2)
                        .animation(reduceMotion ? nil : CheinMotion.push.delay(0.2), value: shown)
                    GeometryReader { geo in
                        VStack(spacing: 0) {
                            if !hasSystemBack { nav.padding(.top, -6) }
                            stage
                            Spacer(minLength: 0)
                            if live != "loading" {
                                cta
                                    .padding(.bottom, max(0, 30 - geo.safeAreaInsets.bottom))
                                    .opacity(shown || reduceMotion ? 1 : 0)
                                    .offset(y: shown || reduceMotion ? 0 : CheinRadius.xs + 2)
                                    .animation(reduceMotion ? nil : CheinMotion.push.delay(0.4), value: shown)
                            }
                        }
                    }
                }
            }
            .scaleEffect(morph ? 1.08 : 1)
            .blur(radius: morph ? 22 : 0)
            // Prototype `.tb-pi .topic-template-pi-wash`: a radial seal-red (55 %) to black (60 %) bloom with the blur.
            RadialGradient(
                colors: [CheinPaper.seal.opacity(0.55), Color.black.opacity(0.6)],
                center: UnitPoint(x: 0.5, y: 0.4),
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 7
            )
            .ignoresSafeArea()
            .opacity(morph ? 1 : 0)
            .allowsHitTesting(false)
        }
        .overlay(alignment: .bottom) { toastView }
        .animation(CheinMotion.push, value: morph)
        .animation(CheinMotion.pop, value: toast?.zh)
        .onChange(of: state) { _, new in
            live = new
            retrying = false
            signInResume = nil
        }
        .onAppear { shown = true }
        .task {
            // Live: the prototype's signed-out state (guests see sign-in, not a create flow they cannot save).
            guard state == "normal", live == "normal", let data = CheinData.resolve(L18PublishData.self) else { return }
            if !data.l18SignedIn {
                signInResume = "normal"
                live = "signed-out"
            }
        }
        .cheinResumesAfterSignIn($signInResume) { live = $0 }
        .task(id: toastSeq) {
            // Prototype toast stays 1.6 s.
            guard toast != nil else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(CheinMotion.glass) { toast = nil }
        }
        .cheinHaptic(.success, trigger: retried)
        .accessibilityIdentifier(opened ?? "publish-template")
        .l18Push($pushed)
    }

    private var nav: some View {
        HStack {
            CheinBackButton { leave() }
            Spacer(minLength: CheinSpace.side)
        }
        .frame(minHeight: CheinHit.minimum)
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var stage: some View {
        if live == "loading" {
            // Prototype `.tb-pi-load` + R2 `skeleton('cards')`: two 150 pt cards (14 pt apart, 22 pt corners,
            // 20 pt sides), 110 pt under the nav (reference publish-template@loading).
            VStack(spacing: 14) {
                ForEach(0..<2, id: \.self) { _ in
                    CheinRadius.continuous(22)
                        .fill(CheinColor.surface)
                        .frame(maxWidth: .infinity)
                        .frame(height: 150)
                        .opacity(pulse ? 0.55 : 1)
                }
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .padding(.top, 110)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.push.repeatForever(autoreverses: true)) { pulse = true }
            }
        }
    }

    /// Prototype `status()` (`.tb-st`): one grouped row with a dot + word (15 pt semibold) and the accent action trailing.
    private func statusLine(_ word: CheinCopy, tone: Color, busy: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: CheinRadius.xs + 2) {
            Circle()
                .fill(tone)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            L18Label(copy: word, style: .subhead, weight: .semibold)
            Spacer(minLength: CheinRadius.xs)
            Button(action: action) {
                HStack(spacing: 6) {
                    if busy {
                        ProgressView()
                            .controlSize(.small)
                            .tint(CheinColor.accent)
                    }
                    Text(L18Copy.retry.text(lang))
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinColor.accent)
                }
                .padding(.leading, CheinRadius.xs + 2)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L18PressStyle())
            .disabled(busy)
            .accessibilityLabel(Text(L18Copy.retry.text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: 58)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .contain)
    }

    /// Prototype `data-busy` retry: spinner for 0.9 s, then the page flips to normal with a success tap. No toast; the covers are the outcome.
    private func retryExamples() {
        guard !retrying else { return }
        retrying = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard retrying, live == "error" else { return }
            retrying = false
            retried += 1
            live = "normal"
        }
    }

    // The reference wraps each English phrase once. Let the system reflow narrower widths.
    @ViewBuilder
    private func introLine(_ copy: CheinCopy) -> some View {
        let preferred = copy.text(lang)
        let plain = preferred.replacingOccurrences(of: "\n", with: " ")
        if lang == .en && !typeSize.isAccessibilitySize {
            ViewThatFits(in: .horizontal) {
                introLines(preferred).fixedSize()
                Text(verbatim: plain)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: plain))
        } else if lang == .zh {
            // The reference breaks the Chinese title after 一段路.
            introLines(preferred)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: plain.replacingOccurrences(of: " ", with: "")))
        } else {
            Text(verbatim: plain)
        }
    }

    /// The title's two lines 37 pt apart, as in the reference; the serif's own line is 46 pt high at 32 pt, and
    /// `lineSpacing` can't go below that.
    private func introLines(_ text: String) -> some View {
        let lines: [String] = text.components(separatedBy: "\n")
        return VStack(alignment: .leading, spacing: -introSize * 0.28) {
            ForEach(lines.indices, id: \.self) { (index: Int) in
                Text(verbatim: lines[index])
            }
        }
    }

    /// Prototype `.tb-pi-copy`: kicker (13 pt semibold, secondary), the 32 pt serif moment title on two lines,
    /// then the 17 pt secondary line 12 pt below.
    private var copy: some View {
        VStack(alignment: .leading, spacing: 0) {
            L18Label(copy: CheinCopy(zh: "节点玩法", en: "Stop games"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                .padding(.bottom, CheinRadius.xs)
            introLine(CheinCopy(zh: "把走过的一段路\n做成玩法", en: "Turn a walk you love\ninto a game"))
                .font(L18Serif.font(introSize, relativeTo: .title))
                .foregroundStyle(CheinColor.textPrimary)
                .lineSpacing(4)
                .accessibilityAddTraits(.isHeader)
            L18Label(copy: CheinCopy(zh: "别人也能照着走一遍", en: "so others can walk it too"), style: .body, color: CheinColor.textSecondary)
                .padding(.top, CheinRadius.s)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Prototype `.tb-pi-cta`: optional status line, the primary 开始创建, then the plain accent 导入已有游戏.
    private var cta: some View {
        VStack(spacing: CheinRadius.xs) {
            if live == "error" {
                statusLine(CheinCopy(zh: "精选示例加载失败", en: "Couldn't load examples"), tone: CheinColor.warning, busy: retrying, action: retryExamples)
                    .padding(.bottom, 6)
            } else if live == "failed" {
                statusLine(CheinCopy(zh: "创建页没有打开", en: "Couldn’t open the editor"), tone: CheinColor.destructive, busy: morph, action: startCreating)
                    .padding(.bottom, 6)
            }
            CheinButton(CheinCopy(zh: "开始创建", en: "Start creating").text(lang), action: startCreating)
            // Owner 2026-12-22 (#823): no 导入已有游戏 where the import is hidden (App Store build).
            if CheinSessionPage.gameImportShown { importButton }
        }
        .padding(.horizontal, CheinSpace.side)
        .background(alignment: .bottom) {
            // The covers go out behind 开始创建: none passes behind the words of 导入已有游戏.
            if CheinSessionPage.gameImportShown, showsOrbit {
                let below: CGFloat = CheinSpace.rowHeight * 2
                CheinColor.ground
                    .frame(height: CheinSpace.cta * 1.5 + CheinRadius.xs + below)
                    .padding(.bottom, -below)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private var importButton: some View {
        Button {
            guard pushed == nil else { return }
            opened = CheinLink.to("game-import")
            pushed = L18Route("game-import")
        } label: {
            Label {
                Text(CheinCopy(zh: "导入已有游戏", en: "Import a game").text(lang))
                    .font(.chein(.body, weight: .semibold))
            } icon: {
                Image(systemName: "doc.badge.plus")
                    .font(.chein(.subhead, weight: .semibold))
            }
            .foregroundStyle(CheinColor.accent)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18PressStyle())
    }

    private var orbit: some View {
        // A tap on the orbit only nudges it; it says nothing.
        CoverOrbit(reduceMotion: reduceMotion) {}
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "精选玩法封面", en: "Featured gameplay covers").text(lang)))
        .accessibilityAddTraits(.allowsDirectInteraction)
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast {
            L18Toast(copy: toast)
                .padding(.bottom, CheinSpace.cta)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
    }

    /// Prototype ACTS.create: blur + scale + violet wash for 0.42 s, then `P.nav.push('template-editor')`;
    /// the morph clears 0.5 s after the push so the intro is clean when the editor is popped.
    private func startCreating() {
        guard !morph, pushed == nil else { return }
        // Live: the old entry opened the editor behind the session's sign-in gate, so a signed-out
        // viewer lands on the editor's own signed-out state (deferred sign-in) instead of a blank draft.
        let editorState: String = CheinData.resolve(L18PublishData.self).map { $0.l18SignedIn ? "normal" : "signed-out" } ?? "normal"
        let go = {
            opened = CheinLink.to("template-editor")
            pushed = L18Route("template-editor", state: editorState)
        }
        if reduceMotion {
            go()
            return
        }
        morph = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 420_000_000)
            go()
            try? await Task.sleep(nanoseconds: 500_000_000)
            morph = false
        }
    }

    /// Prototype default nav back: `P.nav.pop()`, no toast.
    private func leave() {
        opened = CheinLink.to("back")
        l18Leave(popAction, dismiss)
    }

    private func report(_ copy: CheinCopy, route: String?) {
        toast = copy
        toastSeq += 1
        if let route { opened = route }
    }
}

/// The intro orbit from the prototype: covers sit on a circle whose center is off the left edge,
/// drift upward, and pulse in size. Each bubble is a featured cover (INTRO_COVERS); a bubble that wraps
/// round to the bottom takes the next cover in the list, like the prototype's `img[i] = next`.
private struct CoverOrbit: View {
    var reduceMotion: Bool
    var onNudge: () -> Void
    @State private var sim = OrbitSim()
    @State private var dragging = false
    @State private var moved = false
    @State private var dragY: CGFloat = 0
    @State private var dragT = Date()

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: reduceMotion ? nil : 1.0 / 30.0, paused: reduceMotion)) { timeline in
                canvas(size: geo.size)
                    .onChange(of: timeline.date) { _, date in
                        guard !reduceMotion else { return }
                        sim.advance(to: date, drag: dragging, size: geo.size)
                    }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let now = Date()
                        if !moved {
                            if abs(value.translation.height) > CheinRadius.xs { moved = true }
                            dragY = value.location.y
                            dragT = now
                        } else {
                            let scale = max(geo.size.width / 390, 0.01)
                            let dy = Double(value.location.y - dragY) / Double(scale)
                            let dts = max(0.008, now.timeIntervalSince(dragT))
                            sim.vel = sim.vel * 0.4 + 0.6 * (-dy / OrbitSim.slot) / dts
                            dragY = value.location.y
                            dragT = now
                            if reduceMotion { sim.advance(to: now, drag: true, size: geo.size) }
                        }
                        dragging = true
                    }
                    .onEnded { _ in
                        if moved {
                            let extra = sim.vel - OrbitSim.drift
                            if extra > 1.5 { sim.spin(extra) }
                            sim.since = 0
                        } else {
                            onNudge()
                        }
                        moved = false
                        dragging = false
                    }
            )
        }
        .ignoresSafeArea()
    }

    private func canvas(size: CGSize) -> some View {
        let layout = OrbitSim.layout(size)
        let placed = sim.places(layout)
        return ZStack {
            ForEach(placed.indices, id: \.self) { index in
                let spot = placed[index]
                let cover = sim.cover(index)
                CheinPicture(L18TplAIntro.covers[cover])
                    .frame(width: spot.diameter, height: spot.diameter)
                    .background(CheinColor.surface)
                    .clipShape(Circle())
                    .shadow(color: CheinColor.ground.opacity(0.35), radius: 9, y: 6)
                    .position(x: spot.x, y: spot.y)
            }
        }
    }
}

private struct OrbitSpot {
    var x: CGFloat
    var y: CGFloat
    var diameter: CGFloat
}

/// Prototype ORB: N even, SLOT 142, R at least 312, drift 38/142, a kick every 2.65s.
private struct OrbitSim {
    static let slot = 142.0
    static let drift = 38.0 / 142.0
    static let tau = 0.2
    static let every = 2.65
    static let rMax = 48.0
    static let levels = [1.0, 0.7, 0.85, 1.0, 1.0, 0.6]

    var n = 8
    var radius = 312.0
    var a0 = 0.0
    var a1 = 0.0
    var p = 0.0
    var vel = drift
    var kick = 0.0
    var kick0 = 1.0
    var kickDist = 1.0
    var since = 1.4
    var level = 0
    var from = 1.0
    var to = 1.0
    var pairs: [Int]?
    var last: Date?
    /// Which INTRO_COVERS entry each bubble shows, the last slot each bubble sat in, and the next cover to hand out.
    var images: [Int] = []
    var lastSlot: [Double] = []
    var nextImage = 0

    struct Layout {
        var scale: CGFloat
        var n: Int
        var radius: Double
        var cx: Double
        var cy: Double
    }

    static func layout(_ size: CGSize) -> Layout {
        let scale = size.width > 1 ? size.width / 390 : 1
        let designH = Double(size.height / scale)
        let copyMid = designH / 2
        let radius = max(312, designH - copyMid + rMax * 2)
        var count = Int((Double.pi * radius / slot).rounded(.up))
        if count % 2 == 1 { count += 1 }
        if count < 2 { count = 2 }
        let cx = 390 + 4 - rMax - radius
        return Layout(scale: scale, n: count, radius: radius, cx: cx, cy: copyMid)
    }

    mutating func adopt(_ layout: Layout) {
        guard n != layout.n || abs(radius - layout.radius) > 0.5 || images.count != layout.n else { return }
        if n != layout.n || images.count != layout.n {
            let count = L18TplAIntro.covers.count
            images = (0..<layout.n).map { $0 % count }
            lastSlot = []
            nextImage = layout.n % count
        }
        n = layout.n
        radius = layout.radius
        let span = Double(n) * Self.slot / radius
        a0 = -span / 2
        a1 = span / 2
    }

    func cover(_ index: Int) -> Int {
        images.indices.contains(index) ? images[index] : index % L18TplAIntro.covers.count
    }

    /// Prototype draw(): a bubble whose slot jumped back by more than half the ring wrapped round, so it takes the next cover.
    mutating func swapWrapped() {
        guard images.count == n else { return }
        let count = L18TplAIntro.covers.count
        var slots: [Double] = []
        slots.reserveCapacity(n)
        for index in 0..<n {
            let u = slotOf(index)
            if lastSlot.indices.contains(index), u < lastSlot[index] - Double(n) / 2 {
                images[index] = nextImage
                nextImage = (nextImage + 1) % count
            }
            slots.append(u)
        }
        lastSlot = slots
    }

    func slotOf(_ index: Int) -> Double {
        let raw = (p + Double(index)).truncatingRemainder(dividingBy: Double(max(n, 1)))
        return raw < 0 ? raw + Double(n) : raw
    }

    mutating func spin(_ amount: Double) {
        pairs = (0..<n).map { Int(floor(slotOf($0) / 2)) }
        from = from + (to - from) * kickDist
        kick = amount
        kick0 = amount == 0 ? 1 : amount
        kickDist = 0
        level = (level + 1) % Self.levels.count
        to = Self.levels[level]
    }

    mutating func step(dt: Double, drag: Bool) {
        since += dt
        if !drag, since > Self.every {
            since = 0
            spin(1 / Self.tau)
        }
        kick *= exp(-dt / Self.tau)
        if !drag { vel = Self.drift + kick }
        p += vel * dt
        let denom = kick0 * Self.tau
        if denom != 0 { kickDist = min(1, kickDist + (kick * dt) / denom) }
    }

    mutating func advance(to date: Date, drag: Bool, size: CGSize) {
        adopt(Self.layout(size))
        let dt = min(0.05, last.map { date.timeIntervalSince($0) } ?? 0)
        last = date
        guard dt > 0 else { return }
        step(dt: dt, drag: drag)
        swapWrapped()
    }

    func places(_ layout: Layout) -> [OrbitSpot] {
        let count = max(layout.n, 1)
        let span = Double(count) * Self.slot / layout.radius
        let start = -span / 2
        let end = span / 2
        return (0..<count).map { index in
            let raw = (p + Double(index)).truncatingRemainder(dividingBy: Double(count))
            let u = raw < 0 ? raw + Double(count) : raw
            let angle = end - (end - start) * (u / Double(count))
            let pair = (pairs?.indices.contains(index) == true ? pairs?[index] : nil) ?? 0
            let lp = max(0, min(1, (kickDist - Double(pair) * 0.17) / 0.49))
            let radius = Self.rMax * (from + (to - from) * lp)
            let scale = Double(layout.scale)
            return OrbitSpot(
                x: CGFloat((layout.cx + layout.radius * cos(angle)) * scale),
                y: CGFloat((layout.cy + layout.radius * sin(angle)) * scale),
                diameter: CGFloat(radius * 2 * scale)
            )
        }
    }
}

/// Prototype INTRO_COVERS: the eight D.games covers, then six more featured game covers.
private enum L18TplAIntro {
    static let covers: [String] = [
        "game-detail-observation", "game-secret-question", "game-secret-code", "game-street-puzzle",
        "game-photo-moment", "game-blind-taste", "game-relay", "game-branch-story",
        "game-city-camera", "game-music-corner", "game-midnight-radio", "game-flavor-stamp",
        "game-table-bingo", "game-coffee-personality"
    ].map { "topic-template/covers/\($0).jpg" }
}

#Preview("publish-template") {
    PublishTemplateScreen(state: "normal")
}

#Preview("publish-template failed") {
    PublishTemplateScreen(state: "failed")
}
