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
    @ScaledMetric(relativeTo: .title2) private var introSize: CGFloat = 24
    @State private var live: String
    @State private var toast: CheinCopy?
    @State private var info = false
    @State private var morph = false
    @State private var opened: String?
    @State private var shown = false
    @State private var retrying = false
    @State private var retried = 0
    @State private var pulse = false
    @State private var toastSeq = 0
    @State private var pushed: L18Route?

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private var showsOrbit: Bool { live == "normal" || live == "failed" }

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
                    rim
                }
                if live == "signed-out" {
                    // State gap (create area): creating a play needs an account; guests see sign-in, not a form they cannot save.
                    VStack(spacing: 0) {
                        nav
                        L18TopicEdStateBox(
                            icon: "person",
                            title: CheinCopy(zh: "登录后查看", en: "Log in to view"),
                            detail: CheinCopy(zh: "登录后创建节点玩法，草稿会保存在你的账号里", en: "Log in to create a node play. Drafts are saved to your account."),
                            button: L18Copy.login
                        ) {
                            opened = CheinLink.to("login")
                            pushed = L18Route("login")
                        }
                        Spacer(minLength: 0)
                    }
                } else if typeSize.isAccessibilitySize {
                    VStack(spacing: 0) {
                        nav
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
                    // Copy rises 10 pt after 0.2 s; the CTA after 0.4 s.
                    copy
                        .padding(.leading, CheinSpace.side)
                        .padding(.trailing, 120)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .opacity(shown || reduceMotion ? 1 : 0)
                        .offset(y: shown || reduceMotion ? 0 : CheinRadius.xs + 2)
                        .animation(reduceMotion ? nil : CheinMotion.push.delay(0.2), value: shown)
                    GeometryReader { geo in
                        VStack(spacing: 0) {
                            nav.padding(.top, -6)
                            stage
                            Spacer(minLength: 0)
                            cta
                                .padding(.bottom, max(0, 34 - geo.safeAreaInsets.bottom))
                                .opacity(shown || reduceMotion ? 1 : 0)
                                .offset(y: shown || reduceMotion ? 0 : CheinRadius.xs + 2)
                                .animation(reduceMotion ? nil : CheinMotion.push.delay(0.4), value: shown)
                        }
                    }
                }
            }
            .scaleEffect(morph ? 1.08 : 1)
            .blur(radius: morph ? 22 : 0)
            // Prototype wash: a radial violet-to-black bloom that fades in with the blur.
            RadialGradient(
                colors: [CheinColor.accent.opacity(0.6), CheinColor.ground.opacity(0.55)],
                center: UnitPoint(x: 0.5, y: 0.4),
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 7
            )
            .ignoresSafeArea()
            .opacity(morph ? 1 : 0)
            .allowsHitTesting(false)
            if info { infoDialog.l18Pop() }
        }
        .overlay(alignment: .bottom) { toastView }
        .animation(CheinMotion.push, value: morph)
        .animation(CheinMotion.pop, value: toast?.zh)
        .animation(CheinMotion.pop, value: info)
        .l18SwipeGuard(!info)
        .onChange(of: state) { _, new in
            live = new
            retrying = false
        }
        .onAppear { shown = true }
        .task {
            // Live: the prototype's signed-out state (guests see sign-in, not a create flow they cannot save).
            guard state == "normal", live == "normal", let data = CheinData.resolve(L18PublishData.self) else { return }
            if !data.l18SignedIn { live = "signed-out" }
        }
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
            if !hasSystemBack { CheinBackButton { leave() } }
            Spacer(minLength: CheinSpace.side)
            L18IconButton(system: "info.circle", label: CheinCopy(zh: "说明", en: "Description"), glass: true) {
                info = true
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var stage: some View {
        if live == "loading" {
            // Prototype stage: three 80 pt shimmer blocks centred in a 300 pt band under the nav.
            VStack(spacing: CheinSpace.cardGap - 4) {
                ForEach(0..<3, id: \.self) { _ in
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.surface)
                        .frame(maxWidth: .infinity)
                        .frame(height: CheinSpace.rowHeight + CheinSpace.side + 2)
                        .opacity(pulse ? 0.55 : 1)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 5)
            .padding(.top, CheinSpace.sectionTop)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.push.repeatForever(autoreverses: true)) { pulse = true }
            }
        } else if live == "error" {
            errorBox(
                title: CheinCopy(zh: "精选示例暂未加载", en: "Featured examples haven’t loaded yet"),
                message: CheinCopy(zh: "精选示例加载失败，请重试", en: "Couldn’t load featured examples. Please try again"),
                busy: retrying,
                action: retryExamples
            )
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 5)
            .padding(.top, CheinSpace.sectionTop)
        } else if live == "empty" {
            EmptyView()
        }
    }

    /// Prototype `.topic-template-pi-err`: red-tinted strip, warning glyph, title + reason, small 重试 on the right.
    private func errorBox(title: CheinCopy, message: CheinCopy, busy: Bool, action: @escaping () -> Void) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.xs + 2) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.chein(.body))
                .foregroundStyle(CheinColor.destructive)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                L18Label(copy: title, style: .subhead, weight: .bold)
                L18Label(copy: message, style: .footnote, color: CheinColor.destructive)
            }
            Spacer(minLength: CheinRadius.xs)
            Button(action: action) {
                HStack(spacing: 6) {
                    Text(L18Copy.retry.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                    if busy {
                        ProgressView()
                            .controlSize(.small)
                            .tint(CheinColor.textPrimary)
                    }
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L18PressStyle())
            .disabled(busy)
            .accessibilityLabel(Text(L18Copy.retry.text(lang)))
        }
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, CheinRadius.s + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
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
                Text(verbatim: preferred).fixedSize()
                Text(verbatim: plain)
            }
            .accessibilityLabel(Text(verbatim: plain))
        } else {
            Text(verbatim: plain)
        }
    }

    private var copy: some View {
        VStack(alignment: .leading, spacing: 4) {
            introLine(CheinCopy(zh: "把你玩过的一段路", en: "Turn a stretch you've\nplayed"))
                .font(.system(size: introSize, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
            introLine(CheinCopy(zh: "做成别人也能走的玩法", en: "Turn it into a game\nothers can play too"))
                .font(.system(size: introSize))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
        }
        .tracking(lang == .en ? 0.4 : 1)
        .lineSpacing(2)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var cta: some View {
        VStack(alignment: .leading, spacing: 10) {
            if live == "failed" {
                errorBox(
                    title: CheinCopy(zh: "创建页面没有打开", en: "Create page didn't open"),
                    message: CheinCopy(zh: "创建页面没有打开，请重试", en: "Couldn't open the create page. Try again."),
                    busy: morph,
                    action: startCreating
                )
            }
            CheinButton(CheinCopy(zh: "开始创建", en: "Start creating").text(lang), action: startCreating)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var orbit: some View {
        CoverOrbit(reduceMotion: reduceMotion) {
            report(CheinCopy(zh: "上下拖动可以推着转", en: "Drag up or down to spin it"), route: nil)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "精选玩法封面", en: "Featured gameplay covers").text(lang)))
        .accessibilityAddTraits(.allowsDirectInteraction)
    }

    /// Prototype rims: 46 pt frosted strips, blue fading to teal on the left and to red on the right.
    private var rim: some View {
        HStack {
            rimStrip(LinearGradient(
                stops: [
                    .init(color: CheinColor.accent.opacity(0.22), location: 0),
                    .init(color: CheinColor.success.opacity(0.08), location: 0.6),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .leading,
                endPoint: .trailing
            ))
            Spacer(minLength: 0)
            rimStrip(LinearGradient(
                stops: [
                    .init(color: CheinColor.accent.opacity(0.22), location: 0),
                    .init(color: CheinColor.sealInk.opacity(0.08), location: 0.6),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .trailing,
                endPoint: .leading
            ))
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func rimStrip(_ ink: LinearGradient) -> some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).opacity(0.35)
            Rectangle().fill(ink)
        }
        .frame(width: CheinHit.minimum + 2)
    }

    private var infoDialog: some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            L18DialogCard(
                title: CheinCopy(zh: "创建节点玩法", en: "Create node game"),
                message: CheinCopy(
                    zh: "把你玩过的一段路，做成别人也能走的玩法。开始创建后直接进入编辑器，名字在编辑器顶部填写。",
                    en: "Turn a stretch you've played into a game others can walk too. After you start creating, you go straight into the editor, where you enter the name at the top."
                ),
                confirm: L18Copy.gotIt,
                cancel: nil,
                danger: false,
                onConfirm: { info = false },
                onCancel: { info = false }
            )
        }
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
