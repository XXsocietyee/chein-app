import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// 迷雾 Mist v2 settlement (`settleHTML` / `settleRun`): the route fills in with light, then 走完的街 / 全城的街 % /
/// 圈住的街块 count up, the riddle result, the finds, the story. No time or distance (owner ruling).
struct MistSettleView: View {
    let result: MistWalkResult
    @ObservedObject var mist: MistSessionModel
    let canShare: Bool
    let onShare: () -> Void
    let onDone: () -> Void
    @QuestifyReduceMotion private var reduceMotion
    @State private var started: Date?
    @State private var streets = 0
    @State private var city: Double?
    @State private var loops = 0
    @State private var findsShown = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                route
                    .frame(height: 260)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                    .accessibilityHidden(true)
                Text("mist.settle.title").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 0) {
                    number(String(streets), value: Double(streets), label: "mist.settle.streets", id: "streets")
                    number(city.map { String(format: "%.1f%%", $0) } ?? "—", value: city ?? 0, label: "mist.stat.city", id: "city")
                    number(String(loops), value: Double(loops), label: "mist.stat.loops", id: "loops")
                }
                lead
                finds
                HStack(alignment: .top, spacing: CYDS.Space.x3) {
                    Image("mist_cat").resizable().frame(width: 36, height: 36).accessibilityHidden(true)
                    Text(verbatim: mist.story(result)).cyText(.body).foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("roam.mist.settle.story")
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .background(CYDS.Tone.bg)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: CYDS.Space.x2) {
                Button(action: onDone) {
                    Text("mist.settle.home").frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                }
                .buttonStyle(.cy(.primary, .l))
                .accessibilityIdentifier("roam.mist.settle.home")
                Button(action: onShare) {
                    Label("u10.roamFinish.share", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                }
                .buttonStyle(.cy(.secondary, .l))
                .disabled(!canShare)
                .accessibilityIdentifier("roam.mist.settle.share")
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x2)
        }
        .task { await run() }
        .accessibilityIdentifier("roam.mist.settle")
    }

    /// `settleRun`: the numbers start from their old values and land with the reveal curve, each on its own delay.
    private func run() async {
        guard started == nil else { return }
        started = Date()
        city = result.percentBefore
        if reduceMotion {
            streets = result.streets.count; city = result.percentAfter; loops = result.loops.count; findsShown = result.finds.count
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(CYMist.Time.settleStreetsDelay))
            withAnimation(CYMotion.revealOver(CYMist.Time.settleStreets)) { streets = result.streets.count }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(CYMist.Time.settleLoopsDelay))
            withAnimation(CYMotion.revealOver(CYMist.Time.settleLoops)) { loops = result.loops.count }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(CYMist.Time.settleCityDelay))
            withAnimation(CYMotion.revealOver(CYMist.Time.settleCity)) { city = result.percentAfter }
        }
        try? await Task.sleep(for: .seconds(CYMist.Time.settleFindsDelay))
        for i in 0..<result.finds.count {
            guard !Task.isCancelled else { return }
            CYMotion.animate(.celebrate, reduceMotion: reduceMotion) { findsShown = i + 1 }
            try? await Task.sleep(for: .seconds(CYMist.Time.settleFindStep))
        }
    }

    private func number(_ text: String, value: Double, label: LocalizedStringKey, id: String) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            Text(verbatim: text).cyText(.dataXL, monospacedDigit: true).foregroundStyle(CYDS.Tone.text)
                .contentTransition(.numericText(value: value))
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).cyText(.caption).foregroundStyle(CYDS.Tone.text2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(verbatim: text))
        .accessibilityIdentifier("roam.mist.settle.\(id)")
    }

    private var lead: some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
            Image(systemName: result.solved > 0 ? "checkmark" : "questionmark.circle")
                .foregroundStyle(result.solved > 0 ? CYDS.Tone.success : CYDS.Tone.text2)
                .accessibilityHidden(true)
            Group {
                if result.solved > 0 { Text("mist.settle.solved \(result.solved)") } else { Text("mist.settle.unsolved") }
            }
            .cyText(.bodyMedium).foregroundStyle(CYDS.Tone.text)
            if !result.streets.isEmpty {
                Text(verbatim: "· " + result.streets.joined(separator: mist.text("mist.list.separator")))
                    .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
            }
        }
        .padding(CYDS.Space.x3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roam.mist.settle.riddles")
    }

    @ViewBuilder private var finds: some View {
        if result.finds.isEmpty {
            Text("mist.settle.noFinds").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYDS.Space.x2) {
                    ForEach(Array(result.finds.enumerated()), id: \.offset) { i, f in
                        CYMistSticker(glyph: f.glyphAsset, color: CYMist.color(of: f), size: 44)
                            .scaleEffect(i < findsShown ? 1 : 0.2)
                            .opacity(i < findsShown ? 1 : 0)
                            .accessibilityElement()
                            .accessibilityLabel(Text(verbatim: mist.name(of: f)))
                    }
                }
            }
            .accessibilityIdentifier("roam.mist.settle.finds")
        }
    }

    /// The route draws itself over 2.4 s after a 0.25 s pause, three strokes of light; loops fill once it is done.
    private var route: some View {
        let plane = mist.engine?.plane
        let world = mist.engine?.world
        return TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || started == nil)) { context in
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CYDS.Tone.card))
                let track = result.track
                guard track.count > 1, let plane else { return }
                let pts = track.map(plane.point)
                let xs = pts.map(\.x), ys = pts.map(\.y)
                let cx = ((xs.min() ?? 0) + (xs.max() ?? 0)) / 2, cy = ((ys.min() ?? 0) + (ys.max() ?? 0)) / 2
                let half = max(150, ((xs.max() ?? 0) - (xs.min() ?? 0)) / 2 * 1.3, ((ys.max() ?? 0) - (ys.min() ?? 0)) / 2 * 1.6)
                let k = Double(min(size.width, size.height * 1.27)) / 2 / half
                func p(_ q: MistPoint) -> CGPoint { CGPoint(x: Double(size.width) / 2 + (q.x - cx) * k, y: Double(size.height) / 2 + (q.y - cy) * k) }
                let elapsed = started.map { context.date.timeIntervalSince($0) } ?? 0
                let progress = reduceMotion ? 1 : min(1, max(0, (elapsed - CYMist.Time.settleRouteDelay) / CYMist.Time.settleRoute))
                let n = max(1, Int(Double(pts.count) * progress))

                // The streets around, faint (only with street data).
                if let world {
                    var dots = Path()
                    for s in world.samples where abs(s.point.x - cx) < half * 1.3 && abs(s.point.y - cy) < half {
                        let q = p(s.point)
                        dots.addEllipse(in: CGRect(x: q.x - 1, y: q.y - 1, width: 2, height: 2))
                    }
                    ctx.fill(dots, with: .color(CYDS.Tone.raised))
                }
                if progress >= 1 {
                    let fade = reduceMotion ? 1 : min(1, max(0, (elapsed - CYMist.Time.settleRouteDelay - CYMist.Time.settleRoute) / 0.6))
                    for loop in result.loops {
                        var poly = Path()
                        for (i, g) in loop.enumerated() { if i == 0 { poly.move(to: p(plane.point(g))) } else { poly.addLine(to: p(plane.point(g))) } }
                        poly.closeSubpath()
                        ctx.fill(poly, with: .color(CYMist.paper.swiftUIColor.opacity(0.16 * fade)))
                    }
                }
                var line = Path()
                for i in 0..<n { if i == 0 { line.move(to: p(pts[i])) } else { line.addLine(to: p(pts[i])) } }
                for (w, a) in [(22.0, 0.10), (11.0, 0.22), (3.5, 1.0)] {
                    ctx.stroke(line, with: .color(CYMist.paper.swiftUIColor.opacity(a)),
                               style: StrokeStyle(lineWidth: CGFloat(w), lineCap: .round, lineJoin: .round))
                }
                for f in result.finds {
                    let fp = plane.point(f.geo)
                    guard let idx = pts.firstIndex(where: { $0.distance(to: fp) < 60 }), idx < n else { continue }
                    let c = p(fp)
                    let dot = Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10))
                    ctx.fill(dot, with: .color(CYMist.color(of: f).swiftUIColor))
                    ctx.stroke(dot, with: .color(.white), lineWidth: 1.5)
                }
                let head = p(pts[n - 1])
                let headDot = Path(ellipseIn: CGRect(x: head.x - 5.5, y: head.y - 5.5, width: 11, height: 11))
                ctx.fill(headDot, with: .color(CYMist.me.swiftUIColor))
                ctx.stroke(headDot, with: .color(.white), lineWidth: 2)
            }
        }
    }
}
