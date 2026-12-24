import CheinDesign
import SwiftUI

/// 回放 (`proto/pages/gameplay/zz-replay.js`). The walked route draws itself over the dark city map in 4.2 s with a
/// moving head while the map plane tilts (up to 38°) and zooms (up to 1.18); stops pop in as seals; the four stats count
/// up in 0.9 s; then the share card settles with a small pop. 「隐藏起终点」 (on by default) clips the first and last
/// 150 m. Reduce Motion draws everything at once.
/// Timings are the prototype's; CheinDesign has springs, not durations, so the replay runs on a TimelineView clock.
enum FidDReplayClock {
    static let draw: Double = 4.2
    static let count: Double = 0.9
    static let pop: Double = 0.36
    static let start: Double = 0.35
    static let settle: Double = 0.15
}

struct FidDReplayRecord {
    let title: String
    let when: String
    let km: Double
    let mins: Int
    let stamps: Int
    let pct: Double
    let glyph: String
}

fileprivate enum FidDRoute {
    static let points: [CGPoint] = [
        CGPoint(x: 40, y: 250), CGPoint(x: 70, y: 214), CGPoint(x: 96, y: 196),
        CGPoint(x: 120, y: 160), CGPoint(x: 150, y: 150), CGPoint(x: 182, y: 128),
        CGPoint(x: 210, y: 132), CGPoint(x: 238, y: 104), CGPoint(x: 262, y: 96),
        CGPoint(x: 292, y: 120), CGPoint(x: 318, y: 112), CGPoint(x: 340, y: 84),
        CGPoint(x: 362, y: 60)
    ]
    static let stops: [CGFloat] = [0.12, 0.33, 0.52, 0.70, 0.88]
    static let glyphs = ["印", "游", "定", "点", "章"]

    static func fitted(_ size: CGSize) -> [CGPoint] {
        points.map { CGPoint(x: $0.x / 400 * size.width, y: $0.y / 300 * size.height) }
    }

    static func point(_ pts: [CGPoint], at fraction: CGFloat) -> CGPoint {
        var acc: [CGFloat] = [0]
        var total: CGFloat = 0
        for index in 1..<pts.count {
            total += hypot(pts[index].x - pts[index - 1].x, pts[index].y - pts[index - 1].y)
            acc.append(total)
        }
        let target = min(max(fraction, 0), 1) * max(total, 1)
        for index in 1..<pts.count where acc[index] >= target {
            let span = acc[index] - acc[index - 1]
            let t = span == 0 ? 0 : (target - acc[index - 1]) / span
            return CGPoint(
                x: pts[index - 1].x + (pts[index].x - pts[index - 1].x) * t,
                y: pts[index - 1].y + (pts[index].y - pts[index - 1].y) * t
            )
        }
        return pts.last ?? .zero
    }

    static func path(_ pts: [CGPoint], from start: CGFloat, to end: CGFloat) -> Path {
        var line = Path()
        guard end > start else { return line }
        let steps = 48
        for step in 0...steps {
            let fraction = start + (end - start) * CGFloat(step) / CGFloat(steps)
            let spot = point(pts, at: fraction)
            if step == 0 { line.move(to: spot) } else { line.addLine(to: spot) }
        }
        return line
    }

    /// easeInOutQuad, the prototype's draw curve.
    static func ease(_ k: Double) -> Double {
        k < 0.5 ? 2 * k * k : 1 - pow(-2 * k + 2, 2) / 2
    }

    /// Inverse of `ease`, so each stop knows the moment the head passes it.
    static func uneased(_ e: Double) -> Double {
        let v = min(max(e, 0), 1)
        return v < 0.5 ? sqrt(v / 2) : 1 - sqrt(2 * (1 - v)) / 2
    }

    /// Stop pop: scale 1.8 → 0.9 (70 %) → 1, opacity 0 → 1, 360 ms.
    static func pop(_ t: Double) -> (CGFloat, Double) {
        if t <= 0 { return (1.8, 0) }
        if t >= 1 { return (1, 1) }
        if t < 0.7 {
            let u = t / 0.7
            return (CGFloat(1.8 - 0.9 * (1 - pow(1 - u, 3))), u)
        }
        let u = (t - 0.7) / 0.3
        return (CGFloat(0.9 + 0.1 * u), 1)
    }
}

/// The whole replay block on play-recap: stage, counters, privacy switch, share card and its two actions.
struct FidDReplay: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @EnvironmentObject private var session: L20Session
    let record: FidDReplayRecord

    @State private var startedAt: Date?
    @State private var run = 0
    @State private var landed = false
    @State private var cardScale: CGFloat = 1
    @State private var toggles = 0

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            stage
            stats
                .padding(.top, CheinRadius.s + CheinRadius.xs / 4)
            privacy
                .padding(.top, CheinRadius.s)
            card
                .padding(.top, CheinSpace.side)
            actions
                .padding(.top, CheinRadius.s + CheinRadius.xs / 4)
        }
        .task(id: run) { await play() }
    }

    // MARK: clock

    private var drawTime: Double { reduce ? 0.001 : FidDReplayClock.draw }
    private var countTime: Double { reduce ? 0.001 : FidDReplayClock.count }

    private func elapsed(_ now: Date) -> Double {
        guard let startedAt else { return 0 }
        return max(0, now.timeIntervalSince(startedAt))
    }

    private var clip: CGFloat {
        session.hideEnds ? min(CGFloat(0.2), CGFloat(0.15) / CGFloat(max(record.km, 0.1))) : 0
    }

    @MainActor private func play() async {
        landed = false
        startedAt = nil
        try? await Task.sleep(nanoseconds: UInt64((reduce ? 0 : FidDReplayClock.start) * 1_000_000_000))
        if Task.isCancelled { return }
        startedAt = Date()
        try? await Task.sleep(nanoseconds: UInt64((drawTime + FidDReplayClock.settle) * 1_000_000_000))
        if Task.isCancelled { return }
        landed = true
        guard !reduce else { return }
        cardScale = 0.97
        withAnimation(CheinMotion.pop) { cardScale = 1 }
    }

    // MARK: stage

    private var stage: some View {
        TimelineView(.animation(minimumInterval: nil, paused: landed)) { context in
            let t = landed ? drawTime : elapsed(context.date)
            let k = min(1, t / drawTime)
            let e = landed ? 1 : FidDRoute.ease(k)
            let wave: CGFloat = reduce || landed ? 0 : CGFloat(sin(min(1, k * 1.15) * Double.pi))
            ZStack(alignment: .bottomLeading) {
                plane(progress: CGFloat(e), elapsed: t)
                    .rotation3DEffect(.degrees(Double(38 * wave)), axis: (x: 1, y: 0, z: 0), anchor: UnitPoint(x: 0.5, y: 0.6), perspective: 0.45)
                    .scaleEffect(1 + 0.18 * wave, anchor: UnitPoint(x: 0.5, y: 0.6))
                    .offset(y: -38 * wave * 0.6)
                LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground], startPoint: .top, endPoint: .bottom)
                    .frame(height: CheinSpace.rowHeight + CheinSpace.sectionTop - CheinRadius.xs / 4)
                    .allowsHitTesting(false)
                meta
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: CheinSpace.rowHeight * 5 + CheinSpace.side + CheinRadius.xs / 2)
        .background(CheinColor.ground)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: CheinRadius.l, bottomTrailingRadius: CheinRadius.l, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private func plane(progress: CGFloat, elapsed: Double) -> some View {
        GeometryReader { geo in
            let box = CGSize(width: geo.size.width - CheinSpace.side * 2, height: geo.size.height - CheinSpace.sectionTop * 2)
            ZStack {
                FidDPhoto(name: "map-9914601-dark")
                    .frame(width: geo.size.width * 1.24, height: geo.size.height * 1.2)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                RadialGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground.opacity(0.7)], center: UnitPoint(x: 0.5, y: 0.45), startRadius: 0, endRadius: geo.size.width * 0.7)
                FidDRouteLayer(size: box, progress: progress, clip: clip, hideEnds: session.hideEnds, elapsed: elapsed, drawTime: drawTime, showHead: progress < 1)
                    .frame(width: box.width, height: box.height)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L20Copy.both(
            "\(record.title) 路线回放：\(String(format: "%.1f", record.km)) 公里，\(record.stamps) 枚印章",
            "\(L20Copy.s(record.title).en) route replay: \(String(format: "%.1f", record.km)) km, \(record.stamps) \(record.stamps == 1 ? "stamp" : "stamps")"
        ).text(lang)))
        .accessibilityAddTraits(.isImage)
    }

    private var meta: some View {
        HStack(alignment: .bottom, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Txt("回放 · \(record.when)", en: "Replay · \(L20Copy.s(record.when).en)", style: .caption, role: .secondary)
                Txt(record.title, style: .title3, weight: .heavy)
            }
            Spacer(minLength: 0)
            Tap(action: { run += 1 }, haptic: .selection) {
                HStack(spacing: CheinRadius.xs / 2 + 1) {
                    Image(systemName: "play.fill").font(.chein(.caption, weight: .bold))
                    Text(L20Copy.s("重播").text(lang)).font(.chein(.footnote, weight: .semibold))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: CheinSpace.hit - CheinRadius.xs - CheinRadius.xs / 4)
                .background(.ultraThinMaterial, in: Capsule())
                .frame(minHeight: CheinSpace.hit)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(L20Copy.s("重新回放").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
    }

    // MARK: counters

    private var stats: some View {
        TimelineView(.animation(minimumInterval: nil, paused: landed)) { context in
            let kc = landed ? 1 : min(1, elapsed(context.date) / countTime)
            let ec = 1 - pow(1 - kc, 3)
            HStack(spacing: 0) {
                counter(String(format: "%.1f", record.km * ec), "公里")
                hairline
                counter("\(Int((Double(record.mins) * ec).rounded()))", "分钟")
                hairline
                let shownStamps = Int((Double(record.stamps) * ec).rounded())
                counter("\(shownStamps)", "枚印章", en: shownStamps == 1 ? "stamp" : "stamps")
                hairline
                counter(String(format: "%.1f", record.pct * ec), "城市 %")
            }
        }
        .background(CheinColor.surface.opacity(0.6), in: CheinRadius.continuous(CheinRadius.m))
        .overlay { CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.secondaryFill.opacity(0.4), lineWidth: 0.5) }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private var hairline: some View {
        CheinColor.secondaryFill.opacity(0.4).frame(width: 0.5).padding(.vertical, CheinRadius.xs)
    }

    private func counter(_ value: String, _ label: String, en: String? = nil) -> some View {
        VStack(spacing: CheinRadius.xs / 4) {
            Text(verbatim: value)
                .font(.chein(.title3, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .contentTransition(.numericText())
            Txt(label, en: en, style: .caption, role: .tertiary, align: .center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinRadius.s)
    }

    // MARK: privacy

    private var privacy: some View {
        HStack(spacing: CheinRadius.s) {
            Txt("隐藏起终点 · 前后 150 米不显示", style: .footnote, role: .secondary)
            Spacer(minLength: 0)
            Toggle(isOn: Binding(
                get: { session.hideEnds },
                set: { on in
                    session.hideEnds = on
                    toggles += 1
                    session.report(on ? "已隐藏起终点 · 前后 150 米" : "显示完整路线")
                }
            )) {
                Text(L20Copy.s("隐藏起终点").text(lang))
            }
            .labelsHidden()
            .toggleStyle(CheinToggleStyle())
            .frame(minHeight: CheinSpace.hit)
            .accessibilityLabel(Text(L20Copy.s("隐藏起终点").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: toggles)
    }

    // MARK: share card

    private var card: some View {
        let ink = CheinColor.primaryText
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(L20Copy.s("城瘾 · CITY SEAL").text(lang))
                        .font(.chein(.caption, weight: .bold))
                        .tracking(lang == .en ? 0.7 : 2.2)
                        .foregroundStyle(ink.opacity(0.5))
                    Text(L20Copy.s(record.title).text(lang))
                        .font(.chein(.title3, weight: .heavy))
                        .fontDesign(.serif)
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CheinRadius.s)
                FidDSealChip(glyph: record.glyph)
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
            .padding(.top, CheinSpace.side + CheinRadius.xs / 4)
            .padding(.bottom, CheinRadius.xs)
            ZStack {
                FidDPhoto(name: "map-9914601-light")
                GeometryReader { geo in
                    let inner = CGSize(width: geo.size.width * 0.88, height: geo.size.height * 0.88)
                    FidDRouteLayer(size: inner, progress: 1, clip: clip, hideEnds: session.hideEnds, elapsed: landed ? 99 : 0, drawTime: 0.001, showHead: false, stopsOn: landed)
                        .frame(width: inner.width, height: inner.height)
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                }
            }
            .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + 2)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
            .padding(.vertical, CheinRadius.xs / 2)
            HStack(spacing: 0) {
                cell(String(format: "%.1f", record.km), "公里")
                cell("\(record.mins)", "分钟")
                cell("\(record.stamps)", "印章")
                cell(String(format: "%.1f%%", record.pct), "城市")
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.xs - 2)
            HStack {
                Txt("\(record.when) · 上海", en: "\(L20Copy.s(record.when).en) · Shanghai", style: .caption, role: .inverse)
                    .opacity(0.55)
                Spacer(minLength: 0)
                Text(verbatim: session.shareLink.flatMap { URL(string: $0)?.host } ?? "").font(.chein(.caption)).foregroundStyle(ink.opacity(0.55))
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.side)
        }
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
        .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinSpace.titleToContent, y: CheinSpace.titleToContent - CheinRadius.xs / 2)
        .scaleEffect(cardScale)
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(L20Copy.s("分享卡片").text(lang)))
    }

    private func cell(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            Text(verbatim: value)
                .font(.chein(.body, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.primaryText)
            Txt(label, style: .caption, role: .inverse).opacity(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actions: some View {
        HStack(spacing: CheinRadius.s - 2) {
            PButton("保存图片", kind: .secondary, haptic: .light) { L20ShareSave.card(session, lang: lang) }
            PButton("分享") { session.sheet = .share }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.xs / 2)
    }
}

/// The red square seal on the share card. Glyph is never localised (zzz-fix).
fileprivate struct FidDSealChip: View {
    let glyph: String

    @ViewBuilder var body: some View {
        let side = CheinSpace.hit + 2
        Text(verbatim: glyph)
            .font(.chein(.title3, weight: .black))
            .fontDesign(.serif)
            .foregroundStyle(CheinColor.primaryFill)
            .frame(width: side, height: side)
            .background(CheinPaper.seal, in: CheinRadius.continuous(CheinRadius.xs + 1))
            .overlay {
                CheinRadius.continuous(CheinRadius.xs - 2)
                    .inset(by: 3)
                    .stroke(CheinColor.primaryFill, lineWidth: 2)
            }
            .rotationEffect(.degrees(-6))
            .accessibilityLabel(Text(verbatim: glyph))
    }
}

/// Ghost route, walked route with glow, privacy end rings, popping seal stops and the moving head.
fileprivate struct FidDRouteLayer: View {
    let size: CGSize
    let progress: CGFloat
    let clip: CGFloat
    let hideEnds: Bool
    let elapsed: Double
    let drawTime: Double
    let showHead: Bool
    var stopsOn: Bool? = nil

    @ViewBuilder var body: some View {
        let pts = FidDRoute.fitted(size)
        let upto = clip + (1 - clip * 2) * progress
        ZStack {
            Canvas { context, _ in
                context.stroke(
                    FidDRoute.path(pts, from: hideEnds ? clip : 0, to: 1),
                    with: .color(CheinColor.textTertiary.opacity(0.6)),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 6])
                )
                var glow = context
                glow.addFilter(.shadow(color: CheinColor.success.opacity(0.8), radius: 6))
                glow.stroke(
                    FidDRoute.path(pts, from: clip, to: upto),
                    with: .color(CheinColor.success),
                    style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                )
                if hideEnds {
                    for fraction in [clip, 1 - clip] {
                        let p = FidDRoute.point(pts, at: fraction)
                        let ring = Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10))
                        context.stroke(ring, with: .color(CheinColor.textSecondary), style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
                    }
                }
            }
            ForEach(Array(FidDRoute.stops.enumerated()), id: \.offset) { index, fraction in
                let inside = fraction >= clip && fraction <= 1 - clip
                let crossing = FidDRoute.uneased(Double((fraction - clip) / max(1 - clip * 2, 0.01))) * drawTime
                let local = stopsOn.map { $0 ? 1.0 : 0.0 } ?? ((elapsed - crossing) / FidDReplayClock.pop)
                let popped = FidDRoute.pop(local)
                if inside && popped.1 > 0 {
                    Text(verbatim: FidDRoute.glyphs[index])
                        .font(.chein(.caption, weight: .black))
                        .fontDesign(.serif)
                        .foregroundStyle(CheinColor.primaryFill)
                        .frame(width: CheinSpace.titleToContent - 2, height: CheinSpace.titleToContent - 2)
                        .background(CheinPaper.seal, in: CheinRadius.continuous(CheinRadius.xs - 3))
                        .overlay { CheinRadius.continuous(CheinRadius.xs - 3).stroke(CheinColor.primaryFill, lineWidth: 2) }
                        .rotationEffect(.degrees(-6))
                        .scaleEffect(popped.0)
                        .opacity(popped.1)
                        .position(FidDRoute.point(pts, at: fraction))
                        .accessibilityHidden(true)
                }
            }
            if showHead {
                let head = FidDRoute.point(pts, at: upto)
                ZStack {
                    Circle().fill(CheinColor.success.opacity(0.3)).frame(width: 22, height: 22)
                    Circle().fill(CheinColor.textPrimary).frame(width: 12, height: 12)
                        .overlay { Circle().stroke(CheinColor.success, lineWidth: 3) }
                }
                .position(head)
                .accessibilityHidden(true)
            }
        }
    }
}
