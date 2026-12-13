import SwiftUI
import CheinDesign

extension View {
    /// English copy wraps onto the next line instead of clipping a word.
    func l03Fit() -> some View {
        fixedSize(horizontal: false, vertical: true)
    }
}

struct L03Ambient: View {
    var body: some View {
        ZStack {
            CheinColor.ground
            RadialGradient(
                colors: [CheinColor.accent.opacity(0.30), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 7
            )
            RadialGradient(
                colors: [CheinColor.warning.opacity(0.22), .clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 6
            )
        }
        .ignoresSafeArea()
    }
}

struct L03Viewport {
    var x: Double = 0
    var y: Double = 0
    var w: Double = 1
    var h: Double = 1
    static let full = L03Viewport()
}

struct L03Map: View {
    var lit: Set<String> = []
    var showFog = true
    var showLabels = true
    var showRoute = false
    var routeProgress: Double = 0
    var pins: [L03POI] = []
    var showPins = true
    var pinLabels = false
    var done: Set<String> = []
    var dot: (Double, Double)?
    var dimDot = false
    var runners: [L03Runner] = []
    var teams: [L03Team] = []
    var clusters: [L03Cluster] = []
    var viewport = L03Viewport.full
    /// The POI the walker just reached: its pin pulses until checked in (prototype `.pin.arrive`).
    var arriving: String? = nil
    var onPin: (L03POI) -> Void = { _ in }
    var onRunner: (L03Runner) -> Void = { _ in }
    var onTeam: (L03Team) -> Void = { _ in }
    var onCluster: (L03Cluster) -> Void = { _ in }
    @Environment(\.cheinLang) private var lang

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                Canvas { context, canvasSize in
                    draw(context: &context, size: canvasSize)
                }
                .accessibilityHidden(true)
                if showLabels {
                    ForEach(L03Data.districts) { district in
                        let on = !showFog || lit.contains(district.id)
                        Text(district.name.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(on ? CheinColor.warning : CheinColor.textTertiary)
                            .multilineTextAlignment(.center)
                            .l03Fit()
                            .frame(maxWidth: CheinSpace.rowHeight)
                            .position(point(district.x, district.y, size))
                            .allowsHitTesting(false)
                    }
                }
                if clusters.isEmpty, showPins {
                    ForEach(pins) { poi in
                        Button { onPin(poi) } label: {
                            pinFace(poi)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                .background { if arriving == poi.id { L03ArrivePulse() } }
                        }
                        .buttonStyle(L03L03MapPressStyle())
                        .position(point(poi.x, poi.y, size))
                        .accessibilityLabel(poi.name.text(lang) + (done.contains(poi.id) ? L03Text.checkedSuffix.text(lang) : ""))
                    }
                }
                ForEach(clusters) { cluster in
                    Button { onCluster(cluster) } label: {
                        Text("\(cluster.count)")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, L03Measure.tight)
                            .background(CheinColor.accent, in: Capsule())
                            .overlay(Capsule().stroke(CheinColor.textPrimary, lineWidth: L03Measure.tight / 2))
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .position(point(cluster.x, cluster.y, size))
                    .accessibilityLabel(clusterLabel(cluster))
                }
                ForEach(runners) { runner in
                    Button { onRunner(runner) } label: {
                        Text(runner.mark)
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                            .background(runner.sameTeam ? CheinColor.success : CheinColor.accent, in: Circle())
                            .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: L03Measure.tight / 4))
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .position(point(runner.x, runner.y, size))
                    .accessibilityLabel(runner.name.text(lang))
                }
                ForEach(teams) { team in
                    Button { onTeam(team) } label: {
                        ZStack {
                            Circle()
                                .fill(CheinColor.accent.opacity(0.25))
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            Text("\(team.faces)")
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                                .background(CheinColor.accent, in: Circle())
                                .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: L03Measure.tight / 4))
                        }
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .position(point(team.x, team.y, size))
                    .accessibilityLabel(team.name.text(lang))
                }
                if let dot {
                    ZStack {
                        Circle()
                            .fill(CheinColor.accent.opacity(0.25))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        Circle()
                            .fill(CheinColor.accent)
                            .frame(width: CheinRadius.m, height: CheinRadius.m)
                            .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: L03Measure.tight / 4))
                    }
                    .opacity(dimDot ? 0.2 : 1)
                    .animation(CheinMotion.press, value: dimDot)
                    .position(point(dot.0, dot.1, size))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
        }
        .background(CheinColor.surface)
    }

    private func clusterLabel(_ cluster: L03Cluster) -> String {
        if lang == .en {
            return "\(cluster.name.text(lang)), \(cluster.count) stops, tap to enlarge"
        }
        return "\(cluster.name.text(lang))，\(cluster.count) 个据点，点开放大"
    }

    private func point(_ x: Double, _ y: Double, _ size: CGSize) -> CGPoint {
        CGPoint(
            x: (x - viewport.x) / viewport.w * size.width,
            y: (y - viewport.y) / viewport.h * size.height
        )
    }

    private func pinFace(_ poi: L03POI) -> some View {
        VStack(spacing: 0) {
            if pinLabels {
                Text(poi.name.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .l03Fit()
                    .shadow(color: CheinColor.ground, radius: 0, x: 0, y: 1)
                    .shadow(color: CheinColor.ground, radius: 1)
                    .frame(maxWidth: CheinSpace.rowHeight * 2)
            }
            ZStack {
                Circle()
                    .fill(CheinColor.primaryFill.opacity(0.18))
                    .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinSpace.titleToContent + CheinRadius.s)
                Circle()
                    .fill(done.contains(poi.id) ? CheinColor.warning : L03Paint.color(poi.tone))
                    .frame(width: CheinRadius.card, height: CheinRadius.card)
                    .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: L03Measure.tight / 4))
                if done.contains(poi.id) {
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                } else {
                    Circle()
                        .fill(CheinColor.primaryFill)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                }
            }
        }
    }

    private func draw(context: inout GraphicsContext, size: CGSize) {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CheinColor.surface))
        let cellW = size.width / viewport.w / 4 * 0.78
        let cellH = size.height / viewport.h / 6 * 0.72
        for district in L03Data.districts {
            let on = !showFog || lit.contains(district.id)
            let origin = point(district.x, district.y, size)
            let rect = CGRect(x: origin.x - cellW / 2, y: origin.y - cellH / 2, width: cellW, height: cellH)
            let path = Path(roundedRect: rect, cornerRadius: CheinRadius.s)
            if on {
                context.fill(path, with: .color(CheinColor.warning.opacity(0.28)))
            } else {
                context.fill(path, with: .color(CheinColor.ground))
                context.fill(path, with: .color(CheinColor.surface.opacity(0.55)))
            }
        }
        var river = Path()
        river.move(to: point(0, 0.40, size))
        river.addQuadCurve(to: point(1, 0.42, size), control: point(0.5, 0.36, size))
        context.stroke(river, with: .color(CheinColor.accent.opacity(0.55)), lineWidth: CheinRadius.s)
        context.stroke(river, with: .color(CheinColor.accent.opacity(0.9)), style: StrokeStyle(lineWidth: L03Measure.tight / 4, dash: [CheinRadius.xs, CheinRadius.s]))
        guard showRoute else { return }
        let pts = L03Data.liveRoute.map { point($0.0, $0.1, size) }
        stroke(pts, through: 1, color: CheinColor.textTertiary, width: L03Measure.tight / 2, context: &context, dashed: true)
        stroke(pts, through: routeProgress, color: CheinColor.warning, width: CheinRadius.xs / 2, context: &context, dashed: false)
    }

    private func stroke(_ pts: [CGPoint], through progress: Double, color: Color, width: CGFloat, context: inout GraphicsContext, dashed: Bool) {
        guard pts.count > 1 else { return }
        var lengths: [CGFloat] = [0]
        for index in 1..<pts.count {
            let dx = pts[index].x - pts[index - 1].x
            let dy = pts[index].y - pts[index - 1].y
            lengths.append(lengths[index - 1] + (dx * dx + dy * dy).squareRoot())
        }
        let total = lengths.last ?? 1
        let limit = total * CGFloat(max(0, min(1, progress)))
        var path = Path()
        path.move(to: pts[0])
        if limit <= 0 { return }
        for index in 1..<pts.count {
            if lengths[index] <= limit {
                path.addLine(to: pts[index])
            } else {
                let span = lengths[index] - lengths[index - 1]
                let t = span == 0 ? 0 : (limit - lengths[index - 1]) / span
                let x = pts[index - 1].x + (pts[index].x - pts[index - 1].x) * t
                let y = pts[index - 1].y + (pts[index].y - pts[index - 1].y) * t
                path.addLine(to: CGPoint(x: x, y: y))
                break
            }
        }
        let style = dashed
            ? StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: [L03Measure.tight / 4, CheinRadius.s])
            : StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        context.stroke(path, with: .color(color), style: style)
    }
}

struct L03HexBadge: View {
    var symbol: String
    var gold = false

    var body: some View {
        ZStack {
            L03HexShape().fill(gold ? CheinColor.warning : CheinColor.secondaryFill)
            Image(systemName: symbol)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(gold ? CheinColor.primaryText : CheinColor.textPrimary)
        }
        .frame(width: CheinSpace.sectionTop, height: CheinSpace.titleToContent + CheinRadius.s)
        .accessibilityHidden(true)
    }
}

struct L03HexShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: w * 0.5, y: 0))
        path.addLine(to: CGPoint(x: w, y: h * 0.25))
        path.addLine(to: CGPoint(x: w, y: h * 0.75))
        path.addLine(to: CGPoint(x: w * 0.5, y: h))
        path.addLine(to: CGPoint(x: 0, y: h * 0.75))
        path.addLine(to: CGPoint(x: 0, y: h * 0.25))
        path.closeSubpath()
        return path
    }
}

/// The app-wide pin sheet (`rjpoi`): spot page, maps, and a city fortune.
struct L03RoamPinSheet: View {
    let poi: L03POI
    var onClose: () -> Void
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var castTaps = 0
    @State private var menu: L03Menu?

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: poi.name.text(lang), close: onClose)
                .l03HeaderDrag()
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                Text(poi.kind.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(L03Paint.color(poi.tone))
                    .l03Fit()
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                Text(poi.sub.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                CheinButton(L03Text.spot.text(lang), kind: .secondary) {
                    onClose()
                    chrome.go(CheinLink.to("poi-detail"))
                }
                CheinButton(L03Text.navigate.text(lang)) {
                    menu = L03Menu(
                        title: CheinCopy(zh: "导航到\(poi.name.zh)", en: "Navigate to \(poi.name.en)"),
                        items: [
                            .init(title: L03Text.apple, destructive: false) { onClose(); chrome.say(L03Text.openApple, lang) },
                            .init(title: L03Text.amap, destructive: false) { onClose(); chrome.say(L03Text.openAmap, lang) },
                            .init(title: L03Text.tencent, destructive: false) { onClose(); chrome.say(L03Text.openTencent, lang) }
                        ]
                    )
                }
            }
            Button {
                castTaps += 1
                onClose()
                chrome.go(CheinLink.to("city-stamp"))
            } label: {
                HStack(spacing: L03Measure.tight) {
                    Image(systemName: "camera")
                    Text(L03Text.cast.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .l03Fit()
                }
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L03L03MapPressStyle())
            .cheinHaptic(.medium, trigger: castTaps)
        }
        .padding(CheinSpace.side)
        .overlay {
            if let menu {
                L03PopMenuBox(menu: menu) { self.menu = nil }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

/// Prototype share sheet. A tap reports the outcome, never the button name.
struct L03ShareSheet: View {
    var onClose: () -> Void
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang

    private var actions: [(CheinCopy, String, CheinCopy)] {
        [
            (CheinCopy(zh: "微信好友", en: "WeChat friends"), "bubble.left", CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")),
            (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles", CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
            (CheinCopy(zh: "复制链接", en: "Copy link"), "link", CheinCopy(zh: "已复制链接", en: "Link copied")),
            (CheinCopy(zh: "生成海报", en: "Create poster"), "camera", CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Press and hold to save.")),
            (CheinCopy(zh: "保存图片", en: "Save image"), "arrow.down", L03Text.savedAlbum)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: L03Text.share.text(lang), close: onClose)
                .l03HeaderDrag()
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    ForEach(Array(actions.enumerated()), id: \.offset) { _, action in
                        Button {
                            onClose()
                            chrome.say(action.2, lang)
                        } label: {
                            VStack(spacing: L03Measure.tight) {
                                Image(systemName: action.1)
                                    .font(.chein(.body, weight: .semibold))
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                                Text(action.0.text(lang))
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .multilineTextAlignment(.center)
                                    .l03Fit()
                                    .frame(width: CheinSpace.rowHeight)
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L03L03MapPressStyle())
                        .foregroundStyle(CheinColor.textPrimary)
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

struct L03MapList: View {
    var pois: [L03POI]
    var status: (L03POI) -> String
    var done: Set<String>
    var runners: [L03Runner]
    var lit: Set<String>
    var onPOI: (L03POI) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(L03Text.pins.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
            ForEach(pois) { poi in
                Button { onPOI(poi) } label: {
                    HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                        Circle().fill(L03Paint.color(poi.tone)).frame(width: CheinRadius.s, height: CheinRadius.s)
                        VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                            Text(poi.name.text(lang))
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l03Fit()
                            Text(poi.kind.text(lang) + " · " + status(poi))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .l03Fit()
                        }
                        Spacer(minLength: L03Measure.tight)
                        if done.contains(poi.id) {
                            Image(systemName: "checkmark")
                                .foregroundStyle(CheinColor.success)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L03L03MapPressStyle())
                .accessibilityLabel(poi.name.text(lang))
            }
            Text(L03Text.people.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
                .padding(.top, CheinSpace.side)
            ForEach(runners) { runner in
                HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                    Text(runner.mark)
                        .font(.chein(.footnote, weight: .bold))
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(CheinColor.secondaryFill, in: Circle())
                        .foregroundStyle(CheinColor.textPrimary)
                    VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                        Text(runner.name.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l03Fit()
                        Text(runnerLine(runner))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l03Fit()
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: CheinHit.minimum)
            }
            Text(L03Text.blocksLit.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
                .padding(.top, CheinSpace.side)
            Text(litText)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
        }
    }

    private func runnerLine(_ runner: L03Runner) -> String {
        let meters = L03Data.approxMeters(runnerXPercent: runner.x * 100)
        let about = CheinCopy(zh: "约 ", en: "About ").text(lang)
        return "\(about)\(meters)\(L03Text.metersUnit.text(lang)) · \(runner.note.text(lang))"
    }

    private var litText: String {
        let names = L03Data.names(in: lit, lang: lang)
        if names.isEmpty { return L03Text.noneYet.text(lang) }
        return names.joined(separator: lang == .en ? ", " : "、")
    }
}

/// Touch-down. The scale follows CheinPressStyle; the timing is CheinMotion.press.
struct L03L03MapPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L03DragActions {
    var changed: (CGFloat) -> Void = { _ in }
    var ended: (CGFloat) -> Void = { _ in }
}

private struct L03MapDragKey: EnvironmentKey {
    static let defaultValue = L03DragActions()
}

extension EnvironmentValues {
    var l03Drag: L03DragActions {
        get { self[L03MapDragKey.self] }
        set { self[L03MapDragKey.self] = newValue }
    }
}

extension View {
    /// The sheet header follows the finger, same as the grabber.
    func l03HeaderDrag() -> some View {
        modifier(L03HeaderDrag())
    }

    /// Glass materialises with CheinMotion.glass.
    func l03GlassIn() -> some View {
        modifier(L03MapGlassIn())
    }

    /// A card settles with CheinMotion.push. `stagger` is the prototype delay in seconds.
    func l03Settle(stagger: Double = 0) -> some View {
        modifier(L03SettleModifier(stagger: stagger))
    }

    /// Edge swipe pops with swipeBackFinish, or returns with swipeBackCancel.
    func l03EdgeBack(enabled: Bool) -> some View {
        modifier(L03EdgeBack(enabled: enabled))
    }
}

private struct L03HeaderDrag: ViewModifier {
    @Environment(\.l03Drag) private var drag

    func body(content: Content) -> some View {
        content.gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { drag.changed($0.translation.height) }
                .onEnded { drag.ended($0.predictedEndTranslation.height) }
        )
    }
}

private struct L03SettleModifier: ViewModifier {
    var stagger: Double
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(shown ? 1 : 0.86)
            .opacity(shown ? 1 : 0)
            .onAppear { shown = true }
            .animation(CheinMotion.push.delay(stagger), value: shown)
    }
}

private struct L03MapGlassIn: ViewModifier {
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0.6)
            .scaleEffect(shown ? 1 : 0.92)
            .onAppear { shown = true }
            .animation(CheinMotion.glass, value: shown)
    }
}

private struct L03EdgeBack: ViewModifier {
    var enabled: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: enabled ? max(0, drag) : 0)
            .animation(edgeAnimation, value: drag)
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { width = geo.size.width }
                        .onChange(of: geo.size.width) { _, next in width = next }
                        .allowsHitTesting(false)
                }
            )
            .overlay(alignment: .leading) {
                if enabled {
                    Color.clear
                        .frame(width: CheinSpace.titleToContent)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 8)
                                .onChanged { value in
                                    dragging = true
                                    drag = max(0, value.translation.width)
                                }
                                .onEnded { value in
                                    dragging = false
                                    let limit = width * 0.5
                                    if value.predictedEndTranslation.width > limit, width > 0 {
                                        drag = width
                                        chrome.pop()
                                    } else {
                                        drag = 0
                                    }
                                }
                        )
                }
            }
    }

    private var edgeAnimation: Animation? {
        guard enabled, !dragging else { return nil }
        return drag > width * 0.5 ? CheinMotion.swipeBackFinish : CheinMotion.swipeBackCancel
    }
}

/// A prototype sheet: CheinMotion.sheet, finger-following grabber and header, scrim fades with the drag.
struct L03DragSheet<Content: View>: View {
    var tall: Bool
    var covered: Bool
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var presented = false
    @State private var height: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            let sheetHeight = geo.size.height * (tall ? 0.92 : 0.62)
            ZStack(alignment: .bottom) {
                CheinColor.ground
                    .opacity(scrim(sheetHeight))
                    .ignoresSafeArea()
                    .onTapGesture { finish(sheetHeight, sheetHeight) }
                VStack(spacing: 0) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.sectionTop, height: L03Measure.tight / 2)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .accessibilityLabel(CheinCopy(zh: "调整高度", en: "Adjust height").text(lang))
                        .gesture(finger)
                    content()
                }
                .frame(maxWidth: .infinity, maxHeight: sheetHeight, alignment: .top)
                .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
                .offset(y: presented ? drag : sheetHeight)
                .scaleEffect(covered ? 0.92 : 1, anchor: .bottom)
                .offset(y: covered ? L03Measure.tight : 0)
            }
            .onAppear {
                height = sheetHeight
                presented = true
            }
            .animation(dragging ? nil : CheinMotion.sheet, value: drag)
            .animation(dragging ? nil : CheinMotion.sheet, value: presented)
            .animation(CheinMotion.sheet, value: covered)
            .environment(\.l03Drag, L03DragActions(
                changed: { next in
                    guard !covered else { return }
                    dragging = true
                    drag = next
                },
                ended: { predicted in
                    guard !covered else { return }
                    finish(predicted, sheetHeight)
                }
            ))
            .allowsHitTesting(!covered)
        }
    }

    @Environment(\.cheinLang) private var lang

    private var finger: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                guard !covered else { return }
                dragging = true
                drag = value.translation.height
            }
            .onEnded { value in
                guard !covered else { return }
                finish(value.predictedEndTranslation.height, height)
            }
    }

    private func scrim(_ sheetHeight: CGFloat) -> Double {
        guard presented else { return 0 }
        let travel = max(sheetHeight, 1)
        let progress = max(CGFloat(0), CGFloat(1) - max(0, drag) / travel)
        return Double(progress) * 0.5
    }

    private func finish(_ predicted: CGFloat, _ sheetHeight: CGFloat) {
        dragging = false
        if predicted > sheetHeight * 0.5 {
            drag = sheetHeight
            Task {
                try? await Task.sleep(for: .milliseconds(330))
                onDismiss()
            }
        } else {
            drag = 0
        }
    }
}

struct L03SheetStack<Item: Identifiable, Content: View>: View {
    var items: [Item]
    var tall: (Item) -> Bool
    var onPop: () -> Void
    @ViewBuilder var content: (Item) -> Content

    var body: some View {
        ZStack {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                L03DragSheet(tall: tall(item), covered: index < items.count - 1, onDismiss: onPop) {
                    content(item)
                }
                .zIndex(Double(index))
            }
        }
    }
}

/// A small menu grows with CheinMotion.pop.
struct L03PopMenuBox: View {
    let menu: L03Menu
    var onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var open = false

    var body: some View {
        ZStack {
            CheinColor.ground.opacity(open ? 0.08 : 0)
                .ignoresSafeArea()
                .onTapGesture { shut() }
            VStack(alignment: .leading, spacing: 0) {
                if let title = menu.title {
                    Text(title.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: CheinHit.minimum)
                }
                ForEach(menu.items) { item in
                    Button {
                        shut()
                        item.action()
                    } label: {
                        Text(item.title.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                            .l03Fit()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                }
                Button {
                    shut()
                } label: {
                    Text(L03Text.cancel.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L03L03MapPressStyle())
            }
            .frame(maxWidth: CheinSpace.fieldHeight * 4)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .scaleEffect(open ? 1 : 0.3, anchor: .top)
            .opacity(open ? 1 : 0)
        }
        .onAppear { open = true }
        .animation(CheinMotion.pop, value: open)
    }

    private func shut() {
        open = false
        Task {
            try? await Task.sleep(for: .milliseconds(360))
            onClose()
        }
    }
}

struct L03Confirm: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy?
    let confirm: CheinCopy
    let destructive: Bool
    let action: () -> Void
}

/// A dialog settles with CheinMotion.pop. Confirm and cancel are real buttons.
struct L03ConfirmBox: View {
    let confirm: L03Confirm
    var onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var open = false
    @State private var taps = 0

    var body: some View {
        ZStack {
            CheinColor.ground.opacity(open ? 0.5 : 0)
                .ignoresSafeArea()
                .onTapGesture { shut(run: false) }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(confirm.title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                if let message = confirm.message {
                    Text(message.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                }
                Button {
                    taps += 1
                    shut(run: true)
                } label: {
                    Text(confirm.confirm.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(confirm.destructive ? CheinColor.destructive : CheinColor.primaryFill, in: Capsule())
                        .foregroundStyle(confirm.destructive ? CheinColor.textPrimary : CheinColor.primaryText)
                }
                .buttonStyle(L03L03MapPressStyle())
                .cheinHaptic(confirm.destructive ? .warning : .success, trigger: taps)
                Button {
                    shut(run: false)
                } label: {
                    Text(L03Text.cancel.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L03L03MapPressStyle())
            }
            .padding(CheinSpace.side)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
            .padding(CheinSpace.side)
            .scaleEffect(open ? 1 : 1.08)
            .opacity(open ? 1 : 0)
        }
        .onAppear { open = true }
        .animation(CheinMotion.pop, value: open)
    }

    private func shut(run: Bool) {
        open = false
        let action = confirm.action
        Task {
            try? await Task.sleep(for: .milliseconds(360))
            onClose()
            if run { action() }
        }
    }
}

struct L03LiveGlass: View {
    let symbol: String
    let label: String
    var badge: String?
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .overlay(alignment: .topTrailing) {
                    if let badge {
                        Text(badge)
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, L03Measure.tight)
                            .background(CheinColor.accent, in: Capsule())
                    }
                }
        }
        .buttonStyle(L03L03MapPressStyle())
        .foregroundStyle(CheinColor.textPrimary)
        .background(.ultraThinMaterial, in: Circle())
        .l03GlassIn()
        .accessibilityLabel(label)
        .cheinHaptic(.light, trigger: taps)
    }
}

/// Expanding ring under an arrived pin, repeating until the check-in lands.
struct L03ArrivePulse: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var out = false

    var body: some View {
        Circle()
            .stroke(CheinColor.warning, lineWidth: 3)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .scaleEffect(out ? 1.5 : 0.7)
            .opacity(out ? 0 : 0.9)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.sheet.repeatForever(autoreverses: false)) { out = true }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
