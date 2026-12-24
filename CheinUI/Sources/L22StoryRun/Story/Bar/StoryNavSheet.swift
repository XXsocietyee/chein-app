import CheinDesign
import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 故事页拿着的：导航卡开没开、从哪长出来、现在是哪一站。
struct StoryNavDoor {
    /// 想不想让它开着。写成 false 就是关：先收回去，收完 `isMounted` 才变，地图跟着拆掉。
    var isOpen = false
    private(set) var isMounted = false
    /// 打开时雷达那个圆，整个屏幕的坐标。
    private(set) var origin: CGRect?
    private(set) var stop: Int?
    /// 玩家自己关掉过几次，旁白的焦点跟着它回雷达。
    private(set) var returns = 0

    mutating func open(_ stop: Int, from circle: CGRect) {
        self.stop = stop; origin = circle.width > 1 ? circle : nil
        isMounted = true; isOpen = true
    }
    /// 换了一站；这一章没有下一站了，就关。
    mutating func moved(to stop: Int?) { if let stop { self.stop = stop } else { isOpen = false } }
    /// 屏幕换了大小，原来那个圆不作数了。
    mutating func resized() { origin = nil }
    mutating func gone(returning: Bool) {
        isOpen = false; isMounted = false
        if returning { returns += 1 }
    }
}

/// 点小雷达打开的那张卡：「导航 · 第几站」。盖在故事页上面，从雷达那个圆长出来，关上时收回去。
/// 位置和字都来自主机，这里不定位、不请求路线、不模拟走路。
struct StoryNavSheet: View {
    let number: Int
    let origin: CGRect?
    @Binding var isOpen: Bool
    /// 都在这里面问：玩家走动时只重画这张卡。
    let guide: () -> StoryNavGuide, spot: () -> StoryRadarSpot?
    let onMap: () -> Void, onTap: () -> Void, onGone: () -> Void

    /// 0 是雷达那个圆，1 是整张卡；宽和高各一根弹簧。
    @State private var growX = 0.0
    @State private var growY = 0.0
    @State private var dim = 0.0
    @State private var isTold = false
    @State private var pull = 0.0
    @State private var turn = 0
    @State private var mode = StoryNavMode.follow
    /// 坐标刚没了、卡正在收的那一会儿，还画原来的。
    @State private var last: StoryRadarSpot?
    @State private var shown: (number: Int, words: StoryNavWords, at: Date)?
    /// 中间那一段有多高；第一帧还没量到，先按网页的。
    @State private var inner = 542.0
    @State private var tag = 0.0
    @ScaledMetric(relativeTo: .body) private var unit = 1.0
    @AccessibilityFocusState private var isTitleFocused: Bool

    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var still

    private var paint: StoryNavPaint { StoryNavPaint(skin) }
    private var isEnglish: Bool { lang == .en }

    var body: some View {
        let now = spot(), isReady = now?.isReady == true
        let live = StoryNavWords(guide(), english: isEnglish)
        GeometryReader { geo in
            let from = isReady && !still ? origin.map { $0.offsetBy(dx: -geo.frame(in: .global).minX, dy: -geo.frame(in: .global).minY) } : nil
            ZStack(alignment: .bottom) {
                StoryPaint.dark.opacity(0.45 * dim * StoryNavDrag.shade(pull: pull))
                    .contentShape(Rectangle())
                    .onTapGesture { close() }  // 验收放行 S11：铺满整屏
                    .accessibilityHidden(true)
                card(isReady ? now : last, live, width: geo.size.width)
                    .modifier(StoryNavGrow(from: from, x: from == nil ? 1 : growX, y: from == nil ? 1 : growY, height: geo.size.height, ground: Color(paint.ground)))
                    // 卡有多高算多高，最高到离页顶 100；外形照卡自己的大小画，所以这一句在它后面
                    .frame(maxHeight: max(200, geo.size.height - StoryNavLayout.above), alignment: .bottom)
                    .padding(.horizontal, StoryNavLayout.edge)
                    .padding(.bottom, StoryNavLayout.edge)
                    .opacity(still ? growY : 1)
                    .offset(y: pull + (from == nil && !still ? (1 - growY) * (geo.size.height - StoryNavLayout.above + 40) : 0))
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .ignoresSafeArea()
        .allowsHitTesting(isOpen)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
        .accessibilityIdentifier("story.nav")
        .onAppear { enter() }
        .onChange(of: isOpen) { _, now in if now { enter() } else { leave() } }
        .onChange(of: isReady) { _, now in if !now { isOpen = false } }
        .onChange(of: now, initial: true) { _, now in if now?.isReady == true { last = now } }
        .task(id: live) { await tell(live) }
        .task(id: isOpen) {
            guard isOpen, (try? await Task.sleep(for: .milliseconds(350))) != nil else { return }
            isTitleFocused = true
        }
    }

    // MARK: 开关

    private func close() {
        guard isOpen else { return }
        onTap()
        isOpen = false
    }

    private func spring(_ s: StoryNavLayout.Spring) -> Animation { .interpolatingSpring(stiffness: s.stiffness, damping: s.damping) }

    /// 雷达还在、没开减弱动态，才从那个圆里长。
    private var isGrowing: Bool { origin != nil && !still && spot()?.isReady == true }

    private func enter() {
        turn += 1
        let now = turn, grows = isGrowing
        // 先在雷达那里画一帧（地图也在这一帧建好），再长出来
        Task { @MainActor in
            guard turn == now else { return }
            withAnimation(.easeOut(duration: still ? 0.2 : 0.35)) { dim = 1 }
            if still {
                isTold = true; growX = 1
                withAnimation(.easeOut(duration: 0.2)) { growY = 1; pull = 0 }
            } else if grows {
                withAnimation(spring(StoryNavLayout.open)) { growX = 1; pull = 0 }
                withAnimation(spring(StoryNavLayout.open.tall)) { growY = 1 }
                // 形状长开一点，字才清楚
                try? await Task.sleep(for: .milliseconds(120))
                if turn == now { isTold = true }
            } else {
                isTold = true; growX = 1
                withAnimation(spring(StoryNavLayout.rise)) { growY = 1; pull = 0 }
            }
        }
    }

    private func leave() {
        turn += 1
        let now = turn, grows = isGrowing
        withAnimation(.easeOut(duration: still ? 0.2 : 0.3)) { dim = 0 }
        if grows { isTold = false }
        if grows { withAnimation(spring(StoryNavLayout.close)) { growX = 0 } }
        let motion: Animation = still ? .easeOut(duration: 0.2) : spring(grows ? StoryNavLayout.close.tall : StoryNavLayout.sink)
        withAnimation(motion, completionCriteria: .logicallyComplete) {
            growY = 0
            if grows { pull = 0 }
        } completion: {
            // 正收着又点开了，就不拆
            if turn == now { onGone() }
        }
    }

    /// 数字最多 0.3 秒换一次；最后那个数一定会到。换站不等。
    private func tell(_ live: StoryNavWords) async {
        if let shown, shown.number == number {
            guard shown.words != live else { return }
            let wait = StoryNavPace.wait(ago: Date.now.timeIntervalSince(shown.at))
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
        }
        shown = (number, live, .now)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                guard isOpen, pull != 0 || abs(value.translation.height) > abs(value.translation.width) else { return }
                pull = StoryNavDrag.pull(value.translation.height)
            }
            .onEnded { value in
                guard isOpen, pull != 0 else { return }
                if StoryNavDrag.closes(pull: pull, speed: value.velocity.height) { close() } else { withAnimation(settle) { pull = 0 } }
            }
    }
    private var settle: Animation { still ? .easeOut(duration: 0.2) : spring(StoryNavLayout.back) }

    // MARK: 卡

    private func card(_ spot: StoryRadarSpot?, _ live: StoryNavWords, width: Double) -> some View {
        let words = shown.flatMap { $0.number == number ? $0.words : nil } ?? live
        let mapWidth = max(1, width - StoryNavLayout.edge * 2 - StoryNavLayout.side * 2)
        return VStack(spacing: 0) {
            top.gesture(drag)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // 字很大时这一行占满半张卡，留给滚动
                    next(words).gesture(drag, including: typeSize.isAccessibilitySize ? .subviews : .all)
                    if let spot {
                        map(spot, width: mapWidth)
                            .padding(.top, 4)
                            .padding(.bottom, 12)
                    }
                    if words.left != nil || words.rest != nil { foot(words).modifier(StoryNavClear(isClear: isTold)) }
                }
                .padding(.top, 2)
                .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { inner = $0 }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: inner)
            .padding(.horizontal, StoryNavLayout.side)
            .accessibilitySortPriority(2)
            buttons
        }
        .frame(maxWidth: .infinity)
        .foregroundStyle(Color(paint.ink))
        .environment(\.colorScheme, skin.isLight ? .light : .dark)
    }

    /// 上面那道短杠、标题、关闭钮。不跟着滚。
    private var top: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: skin.look == .paper ? 0 : 3)
                .fill(Color(paint.ink).opacity(0.18))
                .frame(width: skin.look == .paper ? 46 : 36, height: skin.look == .paper ? 2 : 5)
                .padding(.top, 8)
                .accessibilityHidden(true)
            HStack(spacing: 8) {
                Text(StoryNavWords.heading(number, english: isEnglish))
                    .font(paint.kicker(unit * 12))
                    .tracking(unit * 12 * paint.kickerSpace)
                    .foregroundStyle(Color(skin.look == .cyber ? paint.ink : paint.mute))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($isTitleFocused)
                    .accessibilitySortPriority(3)
                    .accessibilityIdentifier("story.nav.title")
                Button { close() } label: {
                    StoryNavCross()
                        .stroke(Color(paint.cross), style: StrokeStyle(lineWidth: 2 * 14 / 24, lineCap: .round))
                        .frame(width: 14, height: 14)
                        .frame(width: 30, height: 30)
                        .background(Color(paint.crossGround), in: RoundedRectangle(cornerRadius: skin.look == .cyber ? 10 : 15))
                        .overlay { if skin.look == .stardust { StoryNavRim(radius: 15, alpha: 0.6) } }
                        .frame(width: StoryBarLayout.hit, height: StoryBarLayout.hit)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StoryNavPress())
                .padding(-7)
                .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                .accessibilitySortPriority(-1)
                .accessibilityIdentifier("story.nav.close")
            }
            .frame(minHeight: 30)
            .padding(.horizontal, StoryNavLayout.side)
            .padding(.top, 16)
            .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .modifier(StoryNavClear(isClear: isTold))
    }

    private func next(_ words: StoryNavWords) -> some View {
        HStack(spacing: 14) {
            StoryNavArrow(way: words.way)
            VStack(alignment: .leading, spacing: 0) {
                Text(words.title).font(.system(size: unit * 22, weight: .bold).monospacedDigit())
                if let detail = words.detail {
                    Text(detail).font(.system(size: unit * 14, weight: .medium)).foregroundStyle(Color(paint.mute))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, 12)
        .contentShape(Rectangle())
        .modifier(StoryNavClear(isClear: isTold))
        .accessibilityElement(children: .combine)
        .accessibilitySortPriority(2)
        .accessibilityIdentifier("story.nav.turn")
    }

    private func foot(_ words: StoryNavWords) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let left = words.left { Text(left).font(.system(size: unit * 17, weight: .bold).monospacedDigit()).layoutPriority(1) }
            if let rest = words.rest { Text(rest).font(.system(size: unit * 13, weight: .medium)).foregroundStyle(Color(paint.mute)) }
            Spacer(minLength: 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("story.nav.left")
    }

    /// 站在哪儿不知道，就不出「导航去这里」。
    private var hasStop: Bool { (spot() ?? last)?.hasStop == true }

    /// 两颗按钮在滚动外面，字再大也够得到。并排放不下就上下排。
    private var buttons: some View {
        let go = CheinCopy(zh: "导航去这里", en: "Navigate here").text(lang), ok = CheinCopy(zh: "好的", en: "OK").text(lang)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { if hasStop { button(go, isMain: true, navigate) }; button(ok, isMain: false, close) }
            VStack(spacing: 10) { if hasStop { button(go, isMain: true, navigate) }; button(ok, isMain: false, close) }
        }
        .padding(.horizontal, StoryNavLayout.side)
        .padding(.top, 18)
        .padding(.bottom, 30)
        .modifier(StoryNavClear(isClear: isTold))
    }

    private func button(_ name: String, isMain: Bool, _ act: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: paint.radius)
        return Button(action: act) {
            Text(name)
                .font(paint.label(unit * 15.5))
                .tracking(unit * 15.5 * paint.space)
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(Color(isMain ? paint.mainInk : paint.plainInk))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background { shape.fill(Color(isMain ? paint.main : paint.plain)).shadow(color: StoryPaint.dark.opacity(isMain ? paint.lift : 0), radius: 10, y: 8) }
                .overlay { if paint.hasRim, !isMain || skin.look == .stardust { StoryNavRim(radius: paint.radius, alpha: 0.5) } }
                .contentShape(shape)
        }
        .buttonStyle(StoryNavPress())
        .accessibilityIdentifier(isMain ? "story.nav.go" : "story.nav.ok")
    }

    /// 先收卡，再开 App 现有的地图：回来时还是故事，也不会两张地图叠着。
    private func navigate() {
        guard isOpen else { return }
        close()
        onMap()
    }

    // MARK: 图

    private func map(_ spot: StoryRadarSpot, width: Double) -> some View {
        let height = StoryNavLayout.map, frame = StoryNavFrame(spot, mode: mode, width: width, height: height)
        let ink = StoryRadarPaint.of(isLight: skin.isLight)
        return Button {  // 验收放行 S11：宽到卡边、高 440
            guard isOpen else { return }
            onTap()
            mode = mode.other
        } label: {
            ZStack {
                Color(ink.ground)
                if let frame {
                    #if canImport(UIKit)
                    StoryRadarMap(place: StoryRadarPlace(centre: frame.centre, scale: frame.scale, heading: frame.heading, width: width, height: height,
                                                         insetX: StoryNavLayout.creditX, insetY: StoryNavLayout.creditY),
                                  isLight: skin.isLight, isPaused: false) {}
                    #endif
                    marks(frame, ink, width: width, height: height)
                        .frame(width: width, height: height)
                        // 左下角留给苹果的标志和「法律信息」，路和针画到那里就断开
                        .mask { StoryNavCredit().fill(style: FillStyle(eoFill: true)) }
                }
            }
            .frame(width: width, height: height)
            .overlay(alignment: .topTrailing) { sign.padding(10) }
            .clipShape(RoundedRectangle(cornerRadius: StoryNavLayout.mapRadius))
            .contentShape(Rectangle())
        }
        .buttonStyle(StoryNavStill())
        .opacity(isTold ? 1 : 0)
        .animation(still ? nil : .easeOut(duration: 0.22), value: isTold)
        .accessibilityLabel(Text(CheinCopy(zh: "地图，\(mode.text(english: false))", en: "Map, \(mode.text(english: true))").text(lang)))
        .accessibilityHint(Text(CheinCopy(zh: "换成\(mode.other.text(english: false))", en: "Switch to \(mode.other.text(english: true))").text(lang)))
        .accessibilityIdentifier("story.nav.map")
    }

    private var sign: some View {
        Text(mode.text(english: isEnglish))
            .font(.system(size: 12, weight: .semibold))  // 验收放行 S10：图上的小牌，照网页固定大小，旁白念得出
            .foregroundStyle(Color(RGBA(0x111111)))
            .fixedSize()
            .padding(.horizontal, 11)
            .frame(height: 28)
            .background(StoryPaint.light.opacity(0.92), in: Capsule())
            .shadow(color: StoryPaint.dark.opacity(0.15), radius: 4, y: 2)
    }

    /// 和小雷达同一套路、针、蓝点。位置和图同一轮换，都一下到位。
    private func marks(_ frame: StoryNavFrame, _ ink: StoryRadarPaint, width: Double, height: Double) -> some View {
        ZStack {
            StoryRadarRoad(points: frame.line, pen: frame.pen, paint: ink)
            if frame.showsStop(width: width, height: height) {
                StoryRadarPin(number: number, color: Color(ink.pin), isStill: still, isPaused: !isOpen)
                    .offset(x: frame.stop.x, y: frame.stop.y)
                if mode == .whole, let name = guide().name, !name.isEmpty {
                    Text(String(name.prefix(StoryNavLayout.tagLetters)))
                        .font(.system(size: 12.5, weight: .bold))  // 验收放行 S10：图上的站名，照网页固定大小，下面那行还有
                        .foregroundStyle(skin.isLight ? Color(RGBA(0x111111)) : StoryPaint.light)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background { Capsule().fill(Color(RGBA(skin.isLight ? 0xFFFFFF : 0x2C2C2E))).shadow(color: StoryPaint.dark.opacity(0.18), radius: 5) }
                        .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { tag = $0 }
                        .offset(x: frame.tagX(tag, width: width), y: frame.stop.y - StoryNavLayout.tagRise)
                }
            }
            StoryRadarPlayer(facing: frame.facing, paint: ink)
                .offset(x: frame.player.x, y: frame.player.y)
        }
        .animation(nil, value: frame)
    }
}

/// 只有外形在长：从那个圆到整张卡，里面的东西不缩放，露多少算多少。
private struct StoryNavGrow: ViewModifier {
    let from: CGRect?, x: Double, y: Double, height: Double, ground: Color
    func body(content: Content) -> some View {
        let shape = StoryNavShape(from: from, x: x, y: y, height: height)
        content
            .clipShape(shape)
            .background { shape.fill(ground).shadow(color: StoryPaint.dark.opacity(0.5), radius: 40, y: 30) }
    }
}

private struct StoryNavShape: Shape {
    let from: CGRect?
    var x: Double, y: Double
    /// 整页多高。卡贴着页底，由它算出那个圆在卡的哪里。
    let height: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(x, y) }
        set { x = newValue.first; y = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        guard let from else { return Path(roundedRect: rect, cornerRadius: StoryNavLayout.radius, style: .circular) }
        let start = from.offsetBy(dx: rect.minX - StoryNavLayout.edge, dy: rect.minY - (height - StoryNavLayout.edge - rect.height))
        func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
        let left = mix(start.minX, rect.minX, x), right = mix(start.maxX, rect.maxX, x)
        let top = mix(start.minY, rect.minY, y), bottom = mix(start.maxY, rect.maxY, y)
        let box = CGRect(x: left, y: top, width: max(1, right - left), height: max(1, bottom - top))
        let round = mix(min(start.width, start.height) / 2, StoryNavLayout.radius, x)
        return Path(roundedRect: box, cornerRadius: max(0, min(round, min(box.width, box.height) / 2)), style: .circular)
    }
}

/// 形状长开了，字才从糊到清楚。地图不糊，只淡。
private struct StoryNavClear: ViewModifier {
    let isClear: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content
            .blur(radius: isClear || still ? 0 : 6)
            .animation(still ? nil : .easeOut(duration: 0.32), value: isClear)
            .opacity(isClear ? 1 : 0)
            .animation(still ? nil : .easeOut(duration: 0.22), value: isClear)
    }
}

/// 整块图，挖掉左下角放标志的那一格。
private struct StoryNavCredit: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path(rect)
        p.addRect(CGRect(x: rect.minX, y: rect.maxY - StoryNavLayout.creditHeight, width: StoryNavLayout.creditWidth, height: StoryNavLayout.creditHeight))
        return p
    }
}

/// 52 的方块：蓝底白箭头；到达是红底白点。
private struct StoryNavArrow: View {
    let way: StoryNavTurn.Way
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let isEnd = way == .arrive
        ZStack {
            RoundedRectangle(cornerRadius: 14).fill(Color(RGBA(isEnd ? 0xFF3B30 : 0x1D7BF5)))
            if isEnd {
                Circle().fill(StoryPaint.light).frame(width: 14, height: 14)
            } else {
                StoryNavCorner()
                    .stroke(StoryPaint.light, style: StrokeStyle(lineWidth: 5, lineCap: .butt, lineJoin: .miter))
                    .frame(width: 18, height: 18)
                    .rotationEffect(.degrees(way == .left ? -45 : way == .right ? 135 : 45))
                    .offset(x: way == .left ? 3 : way == .right ? -3 : 0, y: way == .straight ? 3 : 0)
            }
        }
        .frame(width: StoryNavLayout.arrow, height: StoryNavLayout.arrow)
        .animation(still ? nil : .timingCurve(0.25, 0.1, 0.25, 1, duration: 0.3), value: way)
        .accessibilityHidden(true)
    }
}

/// 网页的左上两条边，18 的格子，粗 5，画在里面。
private struct StoryNavCorner: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in p.addLines([CGPoint(x: rect.minX + 2.5, y: rect.maxY), CGPoint(x: rect.minX + 2.5, y: rect.minY + 2.5), CGPoint(x: rect.maxX, y: rect.minY + 2.5)]) }
    }
}

private struct StoryNavCross: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 6, y: 6)); p.addLine(to: CGPoint(x: 18, y: 18))
        p.move(to: CGPoint(x: 18, y: 6)); p.addLine(to: CGPoint(x: 6, y: 18))
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 24, y: rect.height / 24))
    }
}

/// 星尘、末世按钮边上那一线：左上青，右下橙。
private struct StoryNavRim: View {
    let radius: Double, alpha: Double
    var body: some View {
        RoundedRectangle(cornerRadius: radius)
            .strokeBorder(LinearGradient(colors: [Color(RGBA(0x00D6FF, alpha)), Color(RGBA(0x00D6FF, 0)), Color(RGBA(0xFF6E46, 0)), Color(RGBA(0xFF6E46, alpha))],
                                         startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            .allowsHitTesting(false)
    }
}

private struct StoryNavPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var still
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed && still ? 0.7 : 1)
            .scaleEffect(configuration.isPressed && !still ? 0.97 : 1)
            .animation(still ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// 图按下去不变样。
private struct StoryNavStill: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

/// 卡的颜色。四个主题同一张中性的卡，只分亮暗；标题的字、关闭钮、两颗按钮跟主题。
private struct StoryNavPaint {
    let ground: RGBA, ink: RGBA, mute: RGBA, cross: RGBA, crossGround: RGBA
    let main: RGBA, mainInk: RGBA, plain: RGBA, plainInk: RGBA
    /// 按钮的圆角、字距（几成字号）、影子多深；标题的字距。
    let radius: Double, space: Double, lift: Double, kickerSpace: Double
    let hasRim: Bool
    private let look: Look, face: String?

    init(_ skin: StorySkin) {
        let isLight = skin.isLight, tone: UInt32 = isLight ? 0x111111 : skin.look == .survival ? 0xF2F5F4 : 0xFFFFFF
        look = skin.look; face = skin.bodyFont
        ground = RGBA(isLight ? 0xF2F2F7 : 0x1C1C1E); ink = RGBA(tone)
        mute = isLight ? RGBA(0x6E6E73) : skin.look == .survival ? RGBA(tone, 0.66) : RGBA(0x8E8E93)
        switch skin.look {
        case .stardust:
            // 网页白配色的叉是白的，压在浅底上看不见，这里用深色
            cross = ink; crossGround = isLight ? RGBA(tone, 0.08) : RGBA(0xFFFFFF, 0.1)
            main = RGBA(0xFFFFFF); mainInk = RGBA(0x0B0B10); plain = RGBA(0xFFFFFF, 0.1); plainInk = isLight ? RGBA(0x0B0B0C) : RGBA(0xFFFFFF)
            radius = 25; space = 0; lift = 0.28; kickerSpace = 0.16; hasRim = true
        case .paper:
            // 网页深色纸上主按钮白底白字，看不见，这里用它本来要给的深字
            cross = ink; crossGround = RGBA(tone, 0.08)
            main = RGBA(0xFFFFFF); mainInk = RGBA(isLight ? 0x0B0B0C : 0x1C1A18); plain = RGBA(tone, 0.09); plainInk = ink
            radius = 2; space = 0.24; lift = 0; kickerSpace = 0.3; hasRim = false
        case .cyber:
            cross = RGBA(0xF4F5F7); crossGround = RGBA(0x262830)
            main = RGBA(0xFFFFFF); mainInk = RGBA(0x0B0C0F); plain = RGBA(0x262830); plainInk = RGBA(0xF4F5F7)
            radius = 10; space = 0.04; lift = 0; kickerSpace = 0.12; hasRim = false
        case .survival:
            cross = ink; crossGround = RGBA(tone, 0.16)
            main = RGBA(isLight ? 0x1B1F24 : 0xFFFFFF); mainInk = RGBA(isLight ? 0xFFFFFF : 0x14202B); plain = RGBA(tone, 0.15); plainInk = ink
            radius = 25; space = 0; lift = 0.2; kickerSpace = 0.16; hasRim = true
        }
    }

    /// 传进来的字号已经按系统字号放大过。
    func kicker(_ size: Double) -> Font {
        if let face { return .custom(face, fixedSize: size).weight(.semibold) }  // 验收放行 S10：传进来的字号已经按系统字号放大过
        return .system(size: size, weight: .semibold, design: look == .cyber ? .monospaced : .default)  // 验收放行 S10：传进来的字号已经按系统字号放大过
    }
    func label(_ size: Double) -> Font {
        if let face { return .custom(face, fixedSize: size).weight(.bold) }  // 验收放行 S10：传进来的字号已经按系统字号放大过
        return .system(size: size, weight: .semibold)  // 验收放行 S10：传进来的字号已经按系统字号放大过
    }
}

#if DEBUG
private struct StoryNavSample: View {
    var look = Look.stardust, pal = Palette.standard, guide = StoryNavGuide(turn: StoryNavTurn(.left, metres: 80, street: "渡口街"), metres: 140, minutes: 2, name: "旧物柜台")
    var heading: Double?, spot: StoryRadarSpot? = .sample()
    @State private var door = StoryNavDoor()
    private let circle = CGRect(x: 16, y: 106, width: 132, height: 132)

    var body: some View {
        ZStack(alignment: .topLeading) {
            StorySkin(look, pal).ground.ignoresSafeArea()
            Button { door.open(3, from: circle) } label: { Circle().fill(.gray).frame(width: 132, height: 132) }
                .position(x: circle.midX, y: circle.midY).ignoresSafeArea()
            if door.isMounted {
                StoryNavSheet(number: 3, origin: door.origin, isOpen: $door.isOpen, guide: { guide }, spot: { heading.map { .sample(heading: $0) } ?? spot }, onMap: {}, onTap: {}) { door.gone(returning: true) }
            }
        }
        .environment(\.storySkin, StorySkin(look, pal))
        .onAppear { door.open(3, from: circle) }
    }
}

#Preview("星尘 左转") { StoryNavSample() }
#Preview("纸本 朝东") { StoryNavSample(look: .paper, heading: 90) }
#Preview("城市 没有转弯") { StoryNavSample(look: .cyber, guide: StoryNavGuide(metres: 140, name: "旧物柜台")) }
#Preview("末世白 什么都没有") { StoryNavSample(look: .survival, pal: .white, guide: StoryNavGuide(name: "旧物柜台")) }
#Preview("没有坐标") { StoryNavSample(guide: StoryNavGuide(name: "旧物柜台"), spot: nil) }
#Preview("最大字号") { StoryNavSample().environment(\.dynamicTypeSize, .accessibility5) }
#endif
