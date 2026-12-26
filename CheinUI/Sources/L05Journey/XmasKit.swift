import SwiftUI
import CheinDesign
import CheinAssets

private let xmasRed = CheinChristmas.red

// Shared pieces for journey-xmas / journey-xmas-city (prototype lane CSS: §snow §knit §xr §mapwrap §rt-x §rt-start §pill).

/// Spacing derived from the prototype's lane CSS, expressed as token math.
enum L05XmsGap {
    static let hair = CheinRadius.xs / 4                       // 2
    static let three = CheinRadius.s / 4                       // 3
    static let tiny = CheinRadius.xs / 2                       // 4
    static let six = CheinRadius.s / 2                         // 6
    static let ten = (CheinRadius.xs + CheinRadius.s) / 2      // 10
    static let fourteen = CheinRadius.s + CheinRadius.xs / 4   // 14
    static let eighteen = CheinRadius.s + CheinRadius.s / 2    // 18
    static let pill = CheinRadius.l + CheinRadius.xs / 2       // 32 (§pill height, §xsheet radius)
    static let small = CheinRadius.l + CheinRadius.xs          // 36 (.btn.small height)
    static let heroPast = CheinSpace.rowHeight * 3 + CheinRadius.s + CheinRadius.xs / 4 // 200
}

/// The 圣诞寻树 theme of journey-xmas-city (proto roam-journey/_base.js §xsheet §mapwrap §xr, _xmas-data.js `col`).
/// A theme look keeps its colours; the neutral colour guard lists this file for the Christmas drawings.
enum L05XmsTheme {
    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// Route colours A–D: #7CC8FF (the blue of route A), #FF8FB1, #B9A2FF, #7FE3C4.
    static let routes: [Color] = [rgb(0x7CC8FF), rgb(0xFF8FB1), rgb(0xB9A2FF), rgb(0x7FE3C4)]
    /// §xr em: the light-blue fit line.
    static let hint = rgb(0x8FD3FF)
    /// §xsheet: rgba(20,26,44,.86) navy glass (use at 0.86 over the material).
    static let sheet = rgb(0x141A2C)
    /// §mapwrap ground #141b2e.
    static let map = rgb(0x141B2E)
    /// The map's navy wash: rgba(20,40,110,.35), multiplied.
    static let wash = rgb(0x14286E)
}

/// Route ribbon colours, from the theme.
enum L05XmsInk {
    static func base(_ index: Int) -> Color {
        L05XmsTheme.routes[abs(index) % L05XmsTheme.routes.count]
    }

    static func blend(_ index: Int) -> Color {
        Color.clear
    }

    static func lift(_ index: Int) -> Double {
        0
    }
}

struct L05XmsSwatch: View {
    let index: Int

    var body: some View {
        ZStack {
            L05XmsInk.base(index)
            L05XmsInk.blend(index)
            CheinColor.textPrimary.opacity(L05XmsInk.lift(index))
        }
    }
}

struct L05XmsInkStroke<S: Shape>: View {
    let shape: S
    let index: Int
    let style: StrokeStyle

    var body: some View {
        ZStack {
            shape.stroke(L05XmsInk.base(index), style: style)
            shape.stroke(L05XmsInk.blend(index), style: style)
            shape.stroke(CheinColor.textPrimary.opacity(L05XmsInk.lift(index)), style: style)
        }
        .compositingGroup()
    }
}

/// §xr em: the light-blue "fit" line (#8FD3FF).
struct L05XmsHintText: View {
    let copy: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(.caption))
            .foregroundStyle(L05XmsTheme.hint)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// `:active{transform:scale(.96)}` press used by §xc, §pill, .btn.
struct L05XmsPress: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L05XmsTap<Label: View>: View {
    var scale: CGFloat = 0.96
    var haptic: CheinHaptic = .selection
    var action: () -> Void
    @ViewBuilder var label: () -> Label
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }, label: label)
        .buttonStyle(L05XmsPress(scale: scale))
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// `.btn.small` / `.btn.secondary.small`: 36 pt pill, 44 pt hit area.
struct L05XmsSmallButton: View {
    let title: CheinCopy
    var primary: Bool = false
    var haptic: CheinHaptic = .selection
    var action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L05XmsTap(haptic: haptic, action: action) {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: L05XmsGap.small)
                .background {
                    Capsule().fill(primary ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08))
                }
                .overlay {
                    if !primary {
                        Capsule().stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                    }
                }
                .padding(.vertical, (CheinSpace.hit - L05XmsGap.small) / 2)
                .contentShape(Rectangle())
        }
    }
}

/// Lays children out in a row with widths in the given ratios (`flex:1` / `flex:1.6`).
struct L05XmsRatioRow: Layout {
    var ratios: [CGFloat]
    var spacing: CGFloat

    private func widths(_ total: CGFloat, count: Int) -> [CGFloat] {
        guard count > 0 else { return [] }
        let parts = (0..<count).map { $0 < ratios.count ? ratios[$0] : 1 }
        let sum = max(parts.reduce(0, +), 0.0001)
        let free = max(total - spacing * CGFloat(count - 1), 0)
        return parts.map { free * $0 / sum }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let sizes = widths(width, count: subviews.count)
        var height: CGFloat = 0
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(ProposedViewSize(width: sizes[index], height: nil))
            height = max(height, size.height)
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = widths(bounds.width, count: subviews.count)
        var x = bounds.minX
        for (index, subview) in subviews.enumerated() {
            subview.place(
                at: CGPoint(x: x, y: bounds.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: sizes[index], height: bounds.height)
            )
            x += sizes[index] + spacing
        }
    }
}

struct L05XmsHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct L05XmsOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Re-plays `rjup` (translateY(30px) + fade, spring) every time the view gets a new identity.
struct L05XmsRise<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @State private var up = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        content()
            .offset(y: up || reduce ? 0 : CheinSpace.sectionTop)
            .opacity(up || reduce ? 1 : 0)
            .onAppear {
                withAnimation(reduce ? nil : CheinMotion.pop) { up = true }
            }
    }
}

/// `.nav.clear`: dark top gradient + bare chevron (as the prototype draws it); once the hero scrolls past, the nav turns to
/// blurred glass and the title fades in from 6 pt below.
struct L05XmsNav: View {
    let title: CheinCopy
    var past: Bool
    var showsTitle: Bool = true
    let top: CGFloat
    var back: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.l05) private var l05
    @Environment(\.cheinPushedPage) private var cheinPushedPage

    /// Height of the lane's own bar under the safe area. On a pushed page the system bar is already part of the safe
    /// area: counted again, the page started 44 pt too low.
    static func ownBar(systemBack: Bool) -> CGFloat { systemBack ? 0 : CheinSpace.hit }

    /// Top of the 44 pt title row: under the status bar, inside the system bar where there is one.
    private var rowTop: CGFloat {
        let own = Self.ownBar(systemBack: L05Bridge.hasSystemBack(pushed: l05.pushed, cheinPushedPage: cheinPushedPage))
        return max(0, top + own - CheinSpace.hit)
    }

    var body: some View {
        ZStack(alignment: .top) {
            ZStack {
                LinearGradient(
                    colors: [CheinColor.primaryText.opacity(0.45), CheinColor.primaryText.opacity(0)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .opacity(past ? 0 : 1)
                ZStack {
                    Rectangle().fill(.ultraThinMaterial)
                    CheinColor.ground.opacity(0.6)
                }
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: CheinColor.primaryText, location: 0),
                            .init(color: CheinColor.primaryText, location: 0.6),
                            .init(color: CheinColor.primaryText.opacity(0), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .opacity(past ? 1 : 0)
            }
            .frame(height: rowTop + CheinSpace.hit + CheinSpace.sectionTop)
            .allowsHitTesting(false)
            ZStack {
                L05Text(copy: title, style: .body, weight: .semibold, align: .center)
                    .padding(.horizontal, CheinSpace.hit + CheinRadius.s)
                    .opacity(showsTitle && past ? 1 : 0)
                    .offset(y: past ? 0 : L05XmsGap.six)
                    .accessibilityAddTraits(.isHeader)
                HStack {
                    L05Back(overImage: false, action: back)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, CheinRadius.xs)
            .frame(minHeight: CheinSpace.hit)
            .padding(.top, rowTop)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .animation(reduce ? nil : CheinMotion.glass, value: past)
    }
}

/// `.§snow i`: 5 pt flakes from top:-10, falling 900 pt linearly with per-flake duration and negative delay.
struct L05XmsSnow: View {
    var count: Int = 24
    var spread: Int = 41
    var base: Double = 5
    var cycle: Int = 6
    var lag: Double = 0.6
    var fades: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduce)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let flake = (CheinRadius.xs + CheinRadius.s) / 4
                let fall = CheinSpace.sectionTop * 30
                let start = -(CheinRadius.xs + CheinRadius.s) / 2
                for index in 0..<count {
                    let duration = base + Double(index % max(cycle, 1))
                    let moving = (time + Double(index) * lag).truncatingRemainder(dividingBy: duration) / duration
                    let still = Double((index * 37) % 100) / 100 * Double(size.height / fall)
                    let progress = reduce ? still : moving
                    let x = size.width * CGFloat((index * spread) % 100) / 100
                    let y = start + CGFloat(progress) * fall
                    let alpha = fades ? 0.4 + Double(index % 4) / 6 : 0.8
                    let rect = CGRect(x: x, y: y, width: flake, height: flake)
                    context.fill(Path(ellipseIn: rect), with: .color(CheinColor.textPrimary.opacity(alpha)))
                }
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `.§knit`: repeating 45° burgundy sweater stripes (#7a1f2b / #8d2733, 10 px each).
struct L05XmsKnit: View {
    var body: some View {
        Canvas { context, size in
            let whole = Path(CGRect(origin: .zero, size: size))
            context.fill(whole, with: .color(xmasRed))
            context.fill(whole, with: .color(CheinColor.primaryText.opacity(0.52)))
            let band = (CheinRadius.xs + CheinRadius.s) / 2 * CGFloat(2).squareRoot()
            var start = -size.height
            while start < size.width + size.height {
                var path = Path()
                path.move(to: CGPoint(x: start + band, y: 0))
                path.addLine(to: CGPoint(x: start + band * 2, y: 0))
                path.addLine(to: CGPoint(x: start + band * 2 + size.height, y: size.height))
                path.addLine(to: CGPoint(x: start + band + size.height, y: size.height))
                path.closeSubpath()
                context.fill(path, with: .color(CheinColor.textPrimary.opacity(0.06)))
                start += band * 2
            }
        }
        .accessibilityHidden(true)
    }
}

/// The prototype's `cityCover(i)` = `RJ.covers[i % RJ.covers.length]`, `center/cover`.
struct L05XmsCover: View {
    let index: Int

    var body: some View {
        CheinPicture(L05Pic.cover(index))
            .accessibilityHidden(true)
    }
}

/// `.§flip` > `.§flipp.§knit`: the sweater card that unfolds (rotateX -95° → 0, origin bottom, spring).
struct L05XmsFlipCard: View {
    let title: CheinCopy
    let line: CheinCopy
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var open = false

    var body: some View {
        VStack(spacing: L05XmsGap.ten) {
            L05Text(copy: title, style: .title2, weight: .heavy, align: .center)
            L05Text(copy: line, style: .footnote, align: .center)
            Text(CheinCopy(zh: "出发", en: "Go").text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .padding(.horizontal, L05XmsGap.fourteen)
                .frame(minHeight: L05XmsGap.pill)
                .background(CheinColor.primaryFill, in: Capsule())
                .padding(.top, L05XmsGap.eighteen - L05XmsGap.ten)
        }
        .padding(CheinSpace.titleToContent)
        .frame(width: CheinSpace.rowHeight * 4 + CheinSpace.cta, height: CheinSpace.rowHeight * 6 + CheinRadius.xs)
        .background {
            ZStack {
                L05XmsKnit()
                L05XmsSnow(count: 16, spread: 29, base: 3, cycle: 4, lag: 0.4, fades: false)
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .shadow(color: CheinColor.primaryText.opacity(0.6), radius: CheinRadius.sheet, y: CheinSpace.sectionTop)
        .rotation3DEffect(
            .degrees(open || reduce ? 0 : -95),
            axis: (x: 1, y: 0, z: 0),
            anchor: .bottom,
            perspective: 0.5
        )
        .onAppear {
            withAnimation(reduce ? nil : CheinMotion.pop) { open = true }
        }
    }
}

// MARK: - Stylised city map (RJ.map with routes, labels:false)

enum L05XmsGeo {
    static let width: CGFloat = 400
    static let height: CGFloat = 800
    static let columns = 4
    static let rows = 6
    static let street: CGFloat = 5
    static let river: CGFloat = 24
    static let ribbon: CGFloat = 7
    static let start: CGFloat = 12
    static let tile: CGFloat = 14
    /// ROUTES a, b, c, d as [row, column] vertex indices.
    static let paths: [[(Int, Int)]] = [
        [(4, 1), (4, 2), (3, 2), (3, 3), (2, 3)],
        [(2, 2), (2, 3), (3, 3), (4, 3), (4, 2)],
        [(5, 2), (4, 2), (4, 1), (3, 1), (3, 2), (2, 2)],
        [(3, 1), (3, 2), (4, 2)]
    ]

    static func vertex(column: Int, row: Int) -> CGPoint {
        let edge = column == 0 || column == columns || row == 0 || row == rows
        let jx = edge ? 0.0 : Double((column * 37 + row * 91) % 23 - 11) * 2.2
        let jy = edge ? 0.0 : Double((column * 53 + row * 29) % 19 - 9) * 2.4
        let x = Double(column) * Double(width) / Double(columns) + jx
        let y = Double(row) * Double(height) / Double(rows) + jy
        return CGPoint(x: x.rounded(), y: y.rounded())
    }

    /// Scale and origin of the drawing: it fills the screen (aspect fill), and the drawn routes sit in the middle
    /// of the free area between `top` and `bottom`. Routes taller than that area shrink the drawing so the start
    /// pins never stand behind the card.
    static func placement(size: CGSize, routeCount: Int, top: CGFloat, bottom: CGFloat) -> (scale: CGFloat, origin: CGPoint) {
        let fill = max(size.width / width, size.height / height)
        let points = (0..<max(routeCount, 0)).flatMap { route($0) }
        guard let minY = points.map(\.y).min(), let maxY = points.map(\.y).max() else {
            return (fill, CGPoint(x: (size.width - width * fill) / 2, y: (size.height - height * fill) / 2))
        }
        let freeTop = max(top, 0)
        let freeBottom = max(size.height - max(bottom, 0), freeTop + 1)
        let margin = start * 2 * fill
        let span = max(maxY - minY, 1)
        let room = max(freeBottom - freeTop - margin * 2, 1)
        let scale = min(fill, room / span)
        let middle = (freeTop + freeBottom) / 2
        return (scale, CGPoint(x: (size.width - width * scale) / 2, y: middle - (minY + maxY) / 2 * scale))
    }

    static func route(_ index: Int) -> [CGPoint] {
        guard index >= 0, index < paths.count else { return [] }
        return paths[index].map { vertex(column: $0.1, row: $0.0) }
    }
}

struct L05XmsRibbon: Shape {
    var points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }
}

struct L05XmsRibbonHit: Shape {
    var points: [CGPoint]
    var width: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard points.count > 1 else { return path }
        let half = width / 2
        for index in points.indices.dropLast() {
            let start = points[index]
            let end = points[index + 1]
            let dx = end.x - start.x
            let dy = end.y - start.y
            let length = max(hypot(dx, dy), 1)
            let nx = -dy / length * half
            let ny = dx / length * half
            path.move(to: CGPoint(x: start.x + nx, y: start.y + ny))
            path.addLine(to: CGPoint(x: end.x + nx, y: end.y + ny))
            path.addLine(to: CGPoint(x: end.x - nx, y: end.y - ny))
            path.addLine(to: CGPoint(x: start.x - nx, y: start.y - ny))
            path.closeSubpath()
        }
        for point in points {
            path.addEllipse(in: CGRect(x: point.x - half, y: point.y - half, width: width, height: width))
        }
        return path
    }
}

/// Map canvas: streets, district blocks, river (+ dashed line), fog pattern over every district.
struct L05XmsMapCanvas: View {
    let scale: CGFloat
    let origin: CGPoint

    var body: some View {
        Canvas { context, size in
            let whole = Path(CGRect(origin: .zero, size: size))
            context.fill(whole, with: .color(L05XmsTheme.map))
            context.fill(whole, with: .color(CheinColor.textPrimary.opacity(0.07)))
            let blocks = blockPath()
            let streetStyle = StrokeStyle(lineWidth: L05XmsGeo.street * scale, lineJoin: .round)
            context.fill(blocks, with: .color(CheinColor.ground))
            context.stroke(blocks, with: .color(L05XmsTheme.map), style: streetStyle)
            context.stroke(blocks, with: .color(CheinColor.textPrimary.opacity(0.07)), style: streetStyle)
            let river = riverPath()
            context.stroke(river, with: .color(CheinColor.ground), lineWidth: L05XmsGeo.river * scale)
            context.stroke(river, with: .color(L05XmsTheme.hint.opacity(0.2)), lineWidth: L05XmsGeo.river * scale)
            context.stroke(
                river,
                with: .color(L05XmsTheme.hint.opacity(0.35)),
                style: StrokeStyle(lineWidth: L05XmsGeo.street * 0.4 * scale, dash: [6 * scale, 8 * scale])
            )
            var fog = context
            fog.opacity = 0.92
            fog.fill(blocks, with: .color(L05XmsTheme.map))
            var dots = fog
            dots.clip(to: blocks)
            // About 3,400 fog dots in two kinds: each kind is collected into one path and filled once (two fills, not
            // one per dot). The dots never overlap (tile 14, radii 1.1 and 1.4), so the look is the same.
            let tile = L05XmsGeo.tile
            let ra = 1.1 * scale
            let rb = 1.4 * scale
            var small = Path()
            var large = Path()
            var column: CGFloat = 0
            while column < L05XmsGeo.width {
                var row: CGFloat = 0
                while row < L05XmsGeo.height {
                    let a = placed(CGPoint(x: column + 3, y: row + 4))
                    let b = placed(CGPoint(x: column + 10, y: row + 10))
                    small.addEllipse(in: CGRect(x: a.x - ra, y: a.y - ra, width: ra * 2, height: ra * 2))
                    large.addEllipse(in: CGRect(x: b.x - rb, y: b.y - rb, width: rb * 2, height: rb * 2))
                    row += tile
                }
                column += tile
            }
            dots.fill(small, with: .color(CheinColor.textPrimary.opacity(0.15)))
            dots.fill(large, with: .color(CheinColor.textPrimary.opacity(0.11)))
            // `.§fog` stroke #2b2f36 sits clearly lighter than the fog fill, so the street grid reads through the fog.
            fog.stroke(blocks, with: .color(CheinColor.strong), style: streetStyle)
            fog.stroke(blocks, with: .color(CheinColor.textPrimary.opacity(0.04)), style: streetStyle)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func placed(_ point: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + point.x * scale, y: origin.y + point.y * scale)
    }

    private func blockPath() -> Path {
        var path = Path()
        for row in 0..<L05XmsGeo.rows {
            for column in 0..<L05XmsGeo.columns {
                let corners = [
                    L05XmsGeo.vertex(column: column, row: row),
                    L05XmsGeo.vertex(column: column + 1, row: row),
                    L05XmsGeo.vertex(column: column + 1, row: row + 1),
                    L05XmsGeo.vertex(column: column, row: row + 1)
                ].map { placed($0) }
                path.addLines(corners)
                path.closeSubpath()
            }
        }
        return path
    }

    /// M-10 318 C80 300 140 360 210 352 S330 300 410 330
    private func riverPath() -> Path {
        var path = Path()
        path.move(to: placed(CGPoint(x: -10, y: 318)))
        path.addCurve(
            to: placed(CGPoint(x: 210, y: 352)),
            control1: placed(CGPoint(x: 80, y: 300)),
            control2: placed(CGPoint(x: 140, y: 360))
        )
        path.addCurve(
            to: placed(CGPoint(x: 410, y: 330)),
            control1: placed(CGPoint(x: 280, y: 344)),
            control2: placed(CGPoint(x: 330, y: 300))
        )
        return path
    }
}

/// `.§mapwrap` for journey-xmas-city: tappable route ribbons + start letters (`xpick`), dim on the others.
struct L05XmsMap: View {
    let routeCount: Int
    let selected: Int?
    let failed: Bool
    /// The bar above and the card below: the routes are placed in the free area between them.
    var topInset: CGFloat = 0
    var bottomInset: CGFloat = 0
    var pick: (Int) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var taps = 0

    var body: some View {
        GeometryReader { geo in
            let place = L05XmsGeo.placement(size: geo.size, routeCount: routeCount, top: topInset, bottom: bottomInset)
            let scale = place.scale
            let origin = place.origin
            ZStack(alignment: .topLeading) {
                L05XmsTheme.map
                if failed {
                    L05Text(
                        copy: CheinCopy(zh: "地图加载失败，仍可直接选路线出发", en: "Couldn't load the map. You can still pick a route and start."),
                        style: .footnote,
                        color: CheinColor.textSecondary,
                        align: .center
                    )
                    .padding(CheinSpace.side)
                    .frame(width: geo.size.width, height: geo.size.height)
                } else {
                    L05XmsMapCanvas(scale: scale, origin: origin)
                    ForEach(0..<routeCount, id: \.self) { index in
                        ribbon(index, scale: scale, origin: origin, size: geo.size)
                    }
                    ForEach(0..<routeCount, id: \.self) { index in
                        startPin(index, scale: scale, origin: origin)
                    }
                    L05XmsTheme.wash.opacity(0.35)
                        .blendMode(.multiply)
                    .allowsHitTesting(false)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "城市地图", en: "City map").text(lang)))
    }

    private func ribbon(_ index: Int, scale: CGFloat, origin: CGPoint, size: CGSize) -> some View {
        let points = L05XmsGeo.route(index).map { placed($0, scale: scale, origin: origin) }
        let dim = selected != nil && selected != index
        return Button {
            taps += 1
            pick(index)
        } label: {
            L05XmsInkStroke(
                shape: L05XmsRibbon(points: points),
                index: index,
                style: StrokeStyle(lineWidth: L05XmsGeo.ribbon * scale, lineCap: .round, lineJoin: .round)
            )
            .frame(width: size.width, height: size.height)
            .contentShape(L05XmsRibbonHit(points: points, width: CheinSpace.hit))
        }
        .buttonStyle(L05XmsPress())
        .opacity(dim ? 0.25 : 1)
        .animation(reduce ? nil : CheinMotion.glass, value: dim)
        .accessibilityLabel(Text(label(index)))
        // The chosen route is more than the others' dimming for VoiceOver.
        .accessibilityAddTraits(selected == index ? .isSelected : [])
    }

    private func startPin(_ index: Int, scale: CGFloat, origin: CGPoint) -> some View {
        let point = placed(L05XmsGeo.route(index).first ?? .zero, scale: scale, origin: origin)
        let dim = selected != nil && selected != index
        let diameter = L05XmsGeo.start * 2 * scale
        return Button {
            taps += 1
            pick(index)
        } label: {
            Text(letter(index))
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: diameter, height: diameter)
                .background(L05XmsSwatch(index: index).clipShape(Circle()))
                .frame(width: max(CheinSpace.hit, diameter), height: max(CheinSpace.hit, diameter))
                .contentShape(Circle())
        }
        .buttonStyle(L05XmsPress(scale: 0.9))
        .opacity(dim ? 0.25 : 1)
        .animation(reduce ? nil : CheinMotion.glass, value: dim)
        .position(point)
        .accessibilityLabel(Text(label(index)))
        .accessibilityAddTraits(selected == index ? .isSelected : [])
    }

    private func placed(_ point: CGPoint, scale: CGFloat, origin: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + point.x * scale, y: origin.y + point.y * scale)
    }

    private func label(_ index: Int) -> String {
        lang == .en ? "Route \(letter(index))" : "路线 \(letter(index))"
    }

    private func letter(_ index: Int) -> String {
        L05XmsLetter.of(index)
    }
}

enum L05XmsLetter {
    static func of(_ index: Int) -> String {
        guard let scalar = UnicodeScalar(65 + max(index, 0)) else { return "" }
        return String(Character(scalar))
    }
}
