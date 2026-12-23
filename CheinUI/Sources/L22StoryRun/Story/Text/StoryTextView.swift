import SRCore
import SRStory
import SwiftUI

/// 跟在最后一个字后面的东西（骰子）。空位写进句子里一起断行，所以压不到字；字写完它才出来。
struct StoryTextTail {
    var count: Int, width: CGFloat
    var view: (Int) -> AnyView
}

/// 一段正文。第一次读到时按主题自己的办法出来，之后就是一段普通的字。
/// `revealed`：外面说它已经演过了，直接完整出现；中途变成 true 就马上全部出来。
/// 段落后面的空由页面排：`StoryTextMetrics.gap`。
public struct StoryTextView: View {
    private let text: String
    private let revealed: Bool
    private let tail: StoryTextTail?

    @Environment(\.storySkin) private var skin
    @Environment(\.storyTextPace) private var pace
    @Environment(\.storyRevealScope) private var scope
    @Environment(\.storyStill) private var storyStill
    @Environment(\.storyGlyphLocator) private var locator
    @Environment(\.storyReading) private var reading
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.legibilityWeight) private var weight
    @ScaledMetric(relativeTo: .body) private var hundred: CGFloat = 100

    @State private var cache = StoryTypeCache()
    @State private var phase = Phase.waiting
    @State private var inSight = false
    @State private var width: CGFloat = 0

    private enum Phase: Equatable {
        case waiting
        case writing(since: Date, StoryTextTimeline)
        case done
    }

    public init(text: String, revealed: Bool) {
        self.init(text: text, revealed: revealed, tail: nil)
    }
    init(text: String, revealed: Bool, tail: StoryTextTail?) {
        self.text = text
        self.revealed = revealed
        self.tail = tail
    }

    private var key: String { scope + "\u{1F}" + text }
    private var still: Bool { reduceMotion || storyStill || voiceOver }
    private var metrics: StoryTextMetrics { StoryTextMetrics(look: skin.look, pal: skin.pal) }
    private var scale: CGFloat { hundred / 100 }

    private var style: StoryTypeStyle {
        let m = metrics, size = m.size * scale
        return StoryTypeStyle(text: text, fontName: skin.bodyFont, size: size, bold: weight == .bold, tracking: m.tracking * size,
                              lineHeight: m.lineHeight(scale: scale), ink: contrast == .increased ? skin.ink : skin.ink.opacity(m.inkOpacity),
                              slots: tail?.count ?? 0, slotWidth: tail?.width ?? 0)
    }

    /// 现在画哪一种。算出来的，所以演过的字第一帧就是完整的，不闪。
    private var shownPhase: Phase {
        if revealed || still { return .done }
        if phase == .waiting, StoryRevealLedger.shared.texts.hasPlayed(key) { return .done }
        return phase
    }

    private var writing: Bool { if case .writing = shownPhase { return true } else { return false } }

    private var words: some View {
        let style = self.style, metrics = self.metrics, cache = self.cache, phase = shownPhase, paused = !writing
        let deep = skin.look == .stardust && !still, parts = StoryTypeLayout.parts(text), read = reading == text
        return StoryTypeLayout(cache: cache, style: style, metrics: metrics, scale: scale) {
            ForEach(0..<parts, id: \.self) { part in
                TimelineView(.animation(paused: paused)) { clock in
                    Canvas { context, size in
                        let bleed = StoryTypeLayout.bleed, width = size.width - bleed * 2
                        guard width > 0, !text.isEmpty else { return }
                        let set = cache.typeset(style, width: width)
                        let rows = StoryTypeLayout.rows(part, of: parts, count: set.plan.lines.count)
                        context.translateBy(x: bleed, y: bleed - CGFloat(rows.lowerBound) * style.lineHeight)
                        let pen = StoryTextPen(set: set, skin: skin, rows: rows)
                        if metrics.ruled { pen.rule(&context, width: width, last: part == parts - 1) }
                        if read { pen.underline(&context, size: style.size) }
                        switch phase {
                        case .waiting: break
                        case .done: pen.whole(&context)
                        case let .writing(since, timeline): pen.draw(&context, timeline, at: clock.date.timeIntervalSince(since))
                        }
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .visualEffect { content, proxy in
            let bounds = deep ? proxy.bounds(of: .scrollView) : nil
            let d = StoryTextFlow.depth(top: Double(-(bounds?.minY ?? 0)), height: Double(proxy.size.height), viewport: Double(bounds?.height ?? 0))
            return content.scaleEffect(d.scale, anchor: .leading).offset(y: d.shift).opacity(d.opacity)
        }
    }

    /// 看什么时候露出来、多宽、在屏幕哪里。
    private var watched: some View {
        let style = self.style, cache = self.cache
        return words
            .simultaneousGesture(TapGesture().onEnded { finish() }, including: writing ? .all : .subviews)
            .onGeometryChange(for: Bool.self) { proxy in
                guard let bounds = proxy.bounds(of: .scrollView) else { return true }
                return StoryTextFlow.appears(top: Double(-bounds.minY), height: Double(proxy.size.height), viewport: Double(bounds.height))
            } action: { seen in
                inSight = seen
                begin()
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { new in
                // 写到一半转屏或改了窗口：行变了，直接写完。
                if width > 0, abs(new - width) > 0.5, writing { finish() }
                width = new
                begin()
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                cache.place = (cache.typeset(style, width: frame.width).plan, frame.origin)
            }
    }

    public var body: some View {
        let cache = self.cache
        watched
        .onChange(of: pace) { begin() }
        .onChange(of: StoryRevealLedger.shared.rush) { if writing { finish() } }
        .onChange(of: style) { if writing { finish() } }
        .task(id: writing) { await waitForEnd() }
        .onAppear { locator?.add(text, owner: cache) { [weak cache] in cache?.place } }
        .onDisappear {
            locator?.remove(text, owner: cache)
            if writing { finish() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
        .accessibilityAddTraits(.isStaticText)
        .accessibilityHidden(text.isEmpty)
        .overlay { if let tail { slots(tail) } }
    }

    private func slots(_ tail: StoryTextTail) -> some View {
        let style = self.style, cache = self.cache, ready = shownPhase == .done
        return GeometryReader { geo in
            let plan = cache.typeset(style, width: geo.size.width).plan
            ForEach(0..<tail.count, id: \.self) { i in
                if let box = plan.box(at: plan.chars.count - tail.count + i) {
                    let hit = StoryTailPlace.hit(slotX: box.x, slotWidth: box.width, lineMidY: box.y + box.height / 2)
                    tail.view(i)
                        .frame(width: hit.w, height: hit.h)
                        .position(x: hit.x + hit.w / 2, y: hit.y + hit.h / 2)
                }
            }
        }
        .opacity(ready ? 1 : 0)
        .animation(still ? nil : .easeOut(duration: 0.4), value: ready)
        .allowsHitTesting(ready)
    }

    private func begin() {
        guard phase == .waiting, inSight, width > 0, pace != .hold else { return }
        let ledger = StoryRevealLedger.shared
        guard !revealed, !still, !text.isEmpty, ledger.texts.play(key) else {
            // 直接完整出现的也算演过：之后关掉减弱动态，不会倒回去重演。
            _ = ledger.texts.play(key)
            phase = .done
            return
        }
        let plan = cache.typeset(style, width: width).plan, now = Date()
        let paper = skin.look == .paper
        let timeline = StoryTextTimeline(look: skin.look, plan: plan, speed: pace.speed(look: skin.look, count: plan.chars.count),
                                         wait: paper ? ledger.texts.wait(now: now.timeIntervalSinceReferenceDate) : 0)
        if paper { ledger.texts.write(until: now.timeIntervalSinceReferenceDate + timeline.total - StoryTextTimeline.dryTime) }
        phase = .writing(since: now, timeline)
    }

    private func finish() {
        if case .writing = phase, skin.look == .paper { StoryRevealLedger.shared.texts.liftPen() }
        if phase != .waiting { phase = .done }
    }

    private func waitForEnd() async {
        guard case let .writing(since, timeline) = phase else { return }
        let left = timeline.total - Date().timeIntervalSince(since)
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
        // 只收自己这一次的尾；已经写完或被点掉的不动。
        if !Task.isCancelled, case .writing = phase { phase = .done }
    }
}

/// 把排好的字画上去。四套主题四种画法。
private struct StoryTextPen {
    let set: StoryTypeset, skin: StorySkin, rows: Range<Int>
    private var plan: StoryTextPlan { self.set.plan }
    /// 透明度和湿度分几档，同一档的字一起画，长段也不卡。
    private static let grades = 8

    func whole(_ context: inout GraphicsContext) {
        layer(&context) { lines(rows, &$0) }
    }

    func draw(_ context: inout GraphicsContext, _ timeline: StoryTextTimeline, at t: Double) {
        if timeline.finished(at: t) { return whole(&context) }
        layer(&context) { ctx in
            switch timeline.look {
            case .stardust:
                for row in rows {
                    let k = timeline.focus(line: row, at: t)
                    guard k > 0 else { continue }
                    var one = ctx
                    one.opacity = k
                    if k < 0.995 { one.addFilter(.blur(radius: StoryTextTimeline.focusBlur * (1 - k))) }
                    one.drawLayer { lines(row...row, &$0) }
                }
            case .paper:
                for row in rows {
                    let reach = timeline.written(line: row, at: t) * plan.lines[row].width
                    guard reach > 0 else { continue }
                    for (wet, area) in groups(row...row, value: { timeline.wet(char: $0, at: t) }) {
                        var one = ctx
                        one.clip(to: Path(CGRect(x: -4, y: -StoryTypeLayout.bleed, width: 4 + reach, height: 1e5)))
                        one.clip(to: area)
                        if wet > 0 {
                            one.addFilter(.shadow(color: skin.ink.opacity(0.32 * wet), radius: 1.25))
                            one.addFilter(.colorMatrix(wetInk(wet)))
                        }
                        one.drawLayer { lines(row...row, &$0) }
                    }
                }
            case .survival:
                let mist = timeline.mist(at: t)
                if mist > 0.05 { ctx.addFilter(.blur(radius: mist)) }
                ctx.drawLayer { inner in
                    for (seen, area) in groups(rows, value: { timeline.shown(char: $0, at: t) }) where seen > 0 {
                        var one = inner
                        one.opacity = seen
                        one.clip(to: area)
                        one.drawLayer { lines(rows, &$0) }
                    }
                }
            case .cyber:
                for (seen, area) in groups(rows, value: { timeline.shown(char: $0, at: t) }) where seen > 0 {
                    var one = ctx
                    one.clip(to: area)
                    one.drawLayer { lines(rows, &$0) }
                }
            }
        }
    }

    /// 红格信笺：每一行字下面一道线，没写到的地方是空格子。
    func rule(_ context: inout GraphicsContext, width: CGFloat, last: Bool) {
        let step = CGFloat(plan.lineHeight)
        var path = Path()
        for row in rows.lowerBound..<(rows.upperBound + (last ? 1 : 0)) { path.addRect(CGRect(x: -6, y: step * CGFloat(row + 1) - 1, width: width + 12, height: 1)) }
        context.fill(path, with: .color(skin.accent.opacity(0.3)))
    }

    /// 正在朗读：每一行字下面一道细线。
    func underline(_ context: inout GraphicsContext, size: CGFloat) {
        let step = CGFloat(plan.lineHeight)
        var path = Path()
        for row in rows { path.addRect(CGRect(x: 0, y: step * (CGFloat(row) + 0.5) + size * 0.38 + 6, width: CGFloat(plan.lines[row].width), height: 1.5)) }
        context.fill(path, with: .color(skin.accent.opacity(0.55)))
    }

    /// 字后面的影子：用底色，压得住背景。纸本是墨，没有影子。
    private func layer(_ context: inout GraphicsContext, _ body: @escaping (inout GraphicsContext) -> Void) {
        var ctx = context
        switch skin.look {
        case .stardust:
            ctx.addFilter(.shadow(color: skin.ground.opacity(0.55), radius: 5, y: 1))
        case .survival:
            ctx.addFilter(.shadow(color: skin.ground.opacity(0.75), radius: 5))
            if !skin.isLight { ctx.addFilter(.shadow(color: skin.ground.opacity(0.85), radius: 1, y: 1)) }
        case .cyber:
            ctx.addFilter(.shadow(color: skin.ground.opacity(0.45), radius: 9))
            ctx.addFilter(.shadow(color: skin.ground.opacity(0.65), radius: 1.5, y: 1))
        case .paper:
            break
        }
        ctx.drawLayer { body(&$0) }
    }

    private func lines<Some: Sequence>(_ some: Some, _ context: inout GraphicsContext) where Some.Element == Int {
        context.withCGContext { cg in
            for row in some { set.draw(line: row, in: cg) }
        }
    }

    /// 值相近的字归成一档，给出那一档的值和占的地方。
    private func groups<Some: Sequence>(_ some: Some, value: (Int) -> Double) -> [(Double, Path)] where Some.Element == Int {
        var paths = [Path?](repeating: nil, count: Self.grades + 1)
        for row in some {
            let line = plan.lines[row]
            for (k, i) in line.range.enumerated() {
                let g = Int((value(i) * Double(Self.grades)).rounded())
                // 行首行尾多让一点，斜出去的笔画不被切掉。
                let x0 = k == 0 ? -4 : line.edges[k], x1 = i == line.range.upperBound - 1 ? line.edges[k + 1] + 4 : line.edges[k + 1]
                guard paths.indices.contains(g), x1 > x0 else { continue }
                let rect = CGRect(x: x0, y: Double(row) * plan.lineHeight, width: x1 - x0, height: plan.lineHeight)
                paths[g] = paths[g] ?? Path()
                paths[g]?.addRect(rect)
            }
        }
        return paths.enumerated().compactMap { g, path in path.map { (Double(g) / Double(Self.grades), $0) } }
    }

    /// 刚落笔的墨：深色墨更深，浅色墨偏暖一点。
    private func wetInk(_ wet: Double) -> ColorMatrix {
        var m = ColorMatrix()
        if skin.isLight {
            let k = Float(1 - 0.45 * wet)
            m.r1 = k; m.g2 = k; m.b3 = k
        } else {
            m.b3 = Float(1 - 0.14 * wet)
        }
        return m
    }
}

#if DEBUG
/// 预览用的虚构文字和四套皮肤；正式颜色由 Skins/ 给。
struct StoryTextSampler: View {
    let look: Look
    var pal: Palette = .standard
    var still = false
    var revealed = false

    private static let lines = [
        "柜台后面的灯还亮着。她把登记本翻到最后一页，上面只写了一行字：“最后一件失物，请当面交还。”",
        "箱子不重。晃一晃，里面有东西轻轻碰了一下；像钥匙，又像一枚很旧的纽扣……",
        "雨停在门口。",
    ]

    var body: some View {
        let light = look == .paper
        let ink = light ? Color.black : Color.white, ground = light ? Color.white : Color.black
        ScrollView {
            VStack(alignment: .leading, spacing: StoryTextMetrics(look: look, pal: pal).gap) {
                ForEach(Self.lines, id: \.self) { StoryTextView(text: $0, revealed: revealed) }
            }
            .padding(30)
            .padding(.vertical, 260)
        }
        .background(ground)
        .storyTapFinishesText()
        .environment(\.storySkin, StorySkin(look: look, pal: pal, ground: ground, ink: ink, inkSoft: ink.opacity(0.6), accent: .red, isLight: light))
        .environment(\.storyStill, still)
        .environment(\.storyRevealScope, "\(look)-\(pal)")
    }
}

#Preview("显字 星尘") { StoryTextSampler(look: .stardust) }
#Preview("显字 纸本") { StoryTextSampler(look: .paper) }
#Preview("显字 纸本红格") { StoryTextSampler(look: .paper, pal: .red) }
#Preview("显字 末世") { StoryTextSampler(look: .survival) }
#Preview("显字 城市") { StoryTextSampler(look: .cyber) }
#Preview("减弱动态") { StoryTextSampler(look: .survival, still: true) }
#Preview("最大字号") { StoryTextSampler(look: .paper).environment(\.dynamicTypeSize, .accessibility5) }
#Preview("最大字号 减弱动态") { StoryTextSampler(look: .stardust, still: true).environment(\.dynamicTypeSize, .accessibility5) }
#endif
