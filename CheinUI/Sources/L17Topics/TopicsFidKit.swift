import CheinAssets
import SwiftUI
import CheinDesign

// Fidelity helpers for topic-detail and topic-tickets (proto topic.js, flip.js, native.js, zz-opt.js, aa-poster.js).

// MARK: - geometry

/// Frames of the cards that can lift into the 3D chapter flip, in `L17TdSpace.name`.
struct L17TdFrameKey: PreferenceKey {
    static let defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

/// Top of the topic-detail scroll content, for the clear → glass nav bar.
struct L17TdScrollKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

enum L17TdSpace {
    static let name = "l17td"
    static let scroll = "l17td-scroll"
    /// Fan front card on the 剧情 tab; chapter cards use their index.
    static let fanKey = 100
}

extension View {
    func l17TdFrame(_ key: Int) -> some View {
        background {
            GeometryReader { geo in
                Color.clear.preference(key: L17TdFrameKey.self, value: [key: geo.frame(in: .named(L17TdSpace.name))])
            }
        }
    }
}

extension AnyTransition {
    /// proto `.topic-template-insert` (rise 10, scale .97) and `.topic-template-out` (slide left 24, fade).
    static var l17TdInsert: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: CheinRadius.s)).combined(with: .scale(scale: 0.97)),
            removal: .opacity.combined(with: .offset(x: -CheinSpace.titleToContent))
        )
    }
}

/// Holds card frames without re-rendering the page on every scroll frame.
final class L17TdFrameBox {
    var frames: [Int: CGRect] = [:]
}

struct L17TdFlipRequest: Identifiable, Equatable {
    let id: Int
    let index: Int
    let rect: CGRect
}

/// Photo the review photo sheet shows (the sheet enum cannot carry it).
@MainActor
final class L17TdPhotoStore: ObservableObject {
    static let shared = L17TdPhotoStore()
    /// Picture path (`assets/…`) of the photo being viewed; proto default `C('topic-old-movie')`.
    @Published var symbol: String = L17Pic.cover("topic-old-movie")
}

// MARK: - small pieces

struct L17TdDash: Shape {
    var vertical = true

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if vertical {
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        } else {
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
        return path
    }
}

/// Full-bleed art: the prototype picture (aspect-fill, clipped), or a symbol over the secondary fill
/// when that picture is not bundled.
struct L17TdArt: View {
    let symbol: String
    var style: CheinTextStyle = .largeTitle
    var picture: String? = nil
    /// Off where the art is a thin strip under text (folded tickets): the placeholder icon would sit on the title.
    var showsSymbol = true

    var body: some View {
        ZStack {
            CheinColor.secondaryFill
            if let picture, picture.hasPrefix("https://"), let url = URL(string: picture) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else if case .failure = phase, showsSymbol {
                        L17Icon(name: symbol, style: style, color: CheinColor.textSecondary)
                    }
                }
            } else if let path = L17Pic.usable(picture) {
                CheinPicture(path)
            } else if showsSymbol {
                L17Icon(name: symbol, style: style, color: CheinColor.textSecondary)
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// proto `tt.stepper`: − value +, selection haptic per step, value rolls with a numeric transition.
struct L17TdStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var label: CheinCopy = L17Copy("数量", "Quantity")

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            step(-1, "minus", L17Copy("减少", "Decrease"))
            Text("\(value)")
                .font(.chein(.body, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .contentTransition(.numericText(value: Double(value)))
                .frame(minWidth: CheinSpace.sectionTop)
            step(1, "plus", L17Copy("增加", "Increase"))
        }
        .background(CheinColor.secondaryFill, in: Capsule())
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityValue(Text("\(value)"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: change(1)
            case .decrement: change(-1)
            @unknown default: break
            }
        }
    }

    private func step(_ delta: Int, _ symbol: String, _ title: CheinCopy) -> some View {
        let ok = range.contains(value + delta)
        return Button(action: { change(delta) }) {
            L17Icon(name: symbol, color: ok ? CheinColor.textPrimary : CheinColor.textTertiary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(title.text(lang)))
    }

    private func change(_ delta: Int) {
        let next = value + delta
        guard range.contains(next) else { return }
        taps += 1
        withAnimation(CheinMotion.push) { value = next }
    }
}

/// White primary pill that can show a spinner (proto `.btn.busy`). Dim until complete; an early tap still reports.
struct L17TdBusyPill: View {
    let title: CheinCopy
    var isComplete = true
    var busy = false
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button(action: {
            guard !busy else { return }
            taps += 1
            action()
        }) {
            ZStack {
                if busy {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                        .transition(.opacity)
                } else {
                    Text(title.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(isComplete ? CheinColor.primaryText : CheinColor.textSecondary)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(isComplete ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L17PressStyle())
        .animation(CheinMotion.glass, value: busy)
        .animation(CheinMotion.glass, value: isComplete)
        .cheinHaptic(isComplete ? .medium : .warning, trigger: taps)
        .accessibilityLabel(Text(busy ? L17Copy("处理中", "Working").text(lang) : title.text(lang)))
    }
}

/// proto `.topic-template-tpd-spoil`: blurred text under a 含剧透 veil; tap reveals.
struct L17TdSpoiler: View {
    let text: CheinCopy
    let onReveal: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: onReveal) {
            L17Text(text, style: .footnote, color: CheinColor.textSecondary)
                .padding(L17Metric.tight)
                .frame(maxWidth: .infinity, alignment: .leading)
                .blur(radius: CheinRadius.xs * 0.75)
                .overlay {
                    ZStack {
                        CheinColor.ground.opacity(0.35)
                        L17Text(L17Copy("含剧透 · 点击展开", "Contains spoilers · Tap to show"), style: .footnote, weight: .semibold, alignment: .center)
                    }
                }
                .clipShape(CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(L17Copy("含剧透评价，点此展开查看", "Review with spoilers. Tap to read it").text(lang)))
    }
}

/// proto `.topic-template-tpd-hticket`: white ticket, perforation, price, holo sweep.
struct L17TdHoloTicket: View {
    let symbol: String
    var picture: String? = nil
    let title: CheinCopy
    let price: String
    let option: CheinCopy

    @State private var sweep = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ZStack {
                CheinColor.secondaryFill
                if let path = L17Pic.usable(picture) {
                    CheinPicture(path)
                } else {
                    L17Icon(name: symbol, style: .title1, color: CheinColor.primaryText)
                }
            }
            .frame(width: CheinSpace.rowHeight * 2)
            .clipped()
            L17TdDash()
                .stroke(CheinColor.primaryText.opacity(0.25), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                .frame(width: 2)
            VStack(alignment: .leading, spacing: 2) {
                L17Text(L17Copy("城瘾 · 主题门票", "Chein · Theme ticket"), style: .caption, color: CheinColor.primaryText.opacity(0.55))
                L17Text(title, style: .body, weight: .bold, color: CheinColor.primaryText)
                Spacer(minLength: L17Metric.tight)
                Text(price)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .contentTransition(.numericText())
                L17Text(option, style: .caption, color: CheinColor.primaryText.opacity(0.65))
            }
            .padding(L17Metric.stack)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent)
        .background(CheinColor.primaryFill)
        .overlay {
            GeometryReader { geo in
                LinearGradient(
                    colors: [CheinColor.primaryFill.opacity(0), CheinColor.primaryFill.opacity(0.55), CheinColor.primaryFill.opacity(0)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: geo.size.width * 0.5)
                .offset(x: sweep ? geo.size.width : -geo.size.width * 0.5)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(CheinMotion.sheet.speed(0.1).repeatForever(autoreverses: false)) { sweep = true }
        }
        .accessibilityElement(children: .combine)
    }
}

/// proto `.topic-template-tpd-map` SVG: street grid, route polyline, lit stops.
struct L17TdRouteMap: View {
    let lit: Int

    private static let points: [CGPoint] = [
        CGPoint(x: 30, y: 150), CGPoint(x: 90, y: 110), CGPoint(x: 150, y: 125),
        CGPoint(x: 215, y: 70), CGPoint(x: 280, y: 95), CGPoint(x: 340, y: 40)
    ]

    var body: some View {
        let done = lit
        let route = Self.points
        return Canvas { context, size in
            let sx = size.width / 370
            let sy = size.height / 190
            var grid = Path()
            for i in 0..<9 {
                grid.move(to: CGPoint(x: CGFloat(i) * 46 * sx, y: 0))
                grid.addLine(to: CGPoint(x: (CGFloat(i) * 46 - 30) * sx, y: size.height))
            }
            for i in 0..<5 {
                grid.move(to: CGPoint(x: 0, y: (CGFloat(i) * 45 + 10) * sy))
                grid.addLine(to: CGPoint(x: size.width, y: (CGFloat(i) * 45 + 25) * sy))
            }
            context.stroke(grid, with: .color(CheinColor.textPrimary.opacity(0.08)), lineWidth: 1)
            let scaled = route.map { CGPoint(x: $0.x * sx, y: $0.y * sy) }
            var line = Path()
            line.addLines(scaled)
            context.stroke(line, with: .color(CheinColor.warning), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            for (index, point) in scaled.enumerated() {
                let dot = Path(ellipseIn: CGRect(x: point.x - 8, y: point.y - 8, width: 16, height: 16))
                context.fill(dot, with: .color(index < done ? CheinColor.warning : CheinColor.surface))
                context.stroke(dot, with: .color(CheinColor.textPrimary), lineWidth: 2.5)
            }
        }
        .background(CheinTopic.mapGround)
        .accessibilityHidden(true)
    }
}

/// Deterministic pseudo-QR from the topic code (aa-poster.js `qr`).
struct L17TdQR: View {
    let code: String
    let ink: Color

    var body: some View {
        let seed = code
        let color = ink
        return Canvas { context, size in
            let n = 21
            let cell = size.width / CGFloat(n)
            var h: UInt32 = 0
            for unit in seed.unicodeScalars { h = h &* 31 &+ unit.value }
            for y in 0..<n {
                for x in 0..<n {
                    let finder = (x < 7 && y < 7) || (x >= n - 7 && y < 7) || (x < 7 && y >= n - 7)
                    var on = false
                    if finder {
                        let fx = x >= n - 7 ? x - (n - 7) : x
                        let fy = y >= n - 7 ? y - (n - 7) : y
                        on = fx == 0 || fy == 0 || fx == 6 || fy == 6 || (fx >= 2 && fx <= 4 && fy >= 2 && fy <= 4)
                    } else {
                        h = h &* 1_103_515_245 &+ 12_345
                        on = (h >> 16) & 1 == 1
                    }
                    if on {
                        context.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell * 1.02, height: cell * 1.02)), with: .color(color))
                    }
                }
            }
        }
        .accessibilityLabel(Text("QR \(code)"))
    }
}

/// The dotted route strip on the topic poster.
struct L17TdPosterRoute: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 300
        let sy = rect.height / 60
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var path = Path()
        path.move(to: p(8, 48))
        path.addCurve(to: p(130, 28), control1: p(50, 10), control2: p(90, 52))
        path.addCurve(to: p(250, 34), control1: p(170, 4), control2: p(210, 8))
        path.addCurve(to: p(292, 14), control1: p(290, 60), control2: p(285, 40))
        return path
    }
}

// MARK: - welcome chapter deck (native.js `tt.welcome` + `deckGo`)

struct L17TdWelcomeDeck: View {
    let chapters: [L17Chapter]
    @Binding var index: Int

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var outgoing: Int?

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            ZStack {
                ForEach(Array(chapters.enumerated()), id: \.element.id) { offset, chapter in
                    let count = max(chapters.count, 1)
                    let depth = (offset - index + count) % count
                    let out = outgoing == offset
                    card(chapter)
                        .scaleEffect(out ? 0.94 : scale(depth), anchor: .top)
                        .rotation3DEffect(.degrees(out ? -18 : 0), axis: (x: 1, y: 0, z: 0), anchor: .top)
                        .offset(y: out ? CheinSpace.cta + CheinSpace.side + 2 : lift(depth))
                        .opacity(out ? 0 : fade(depth))
                        .brightness(out ? 0 : dim(depth))
                        .zIndex(out ? 10 : Double(5 - min(depth, 3)))
                }
            }
            .frame(width: L17Metric.hero - CheinSpace.titleToContent, height: L17Metric.hero + CheinSpace.cta)
            .contentShape(Rectangle())
            .onTapGesture { advance(to: index + 1) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(currentLabel))
            .accessibilityHint(Text(L17Copy("章节卡，点按切换", "Chapter cards. Tap to switch").text(lang)))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { advance(to: index + 1) }
            HStack(spacing: 0) {
                ForEach(chapters.indices, id: \.self) { dot in
                    Button(action: { advance(to: dot) }) {
                        Capsule()
                            .fill(dot == index ? CheinColor.textPrimary : CheinColor.textPrimary.opacity(0.35))
                            .frame(width: dot == index ? 20 : 7, height: 7)
                            .frame(minWidth: CheinSpace.titleToContent, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(parts(chapters[dot].title).0.text(lang)))
                    .accessibilityAddTraits(dot == index ? .isSelected : [])
                }
            }
            .animation(CheinMotion.pop, value: index)
        }
    }

    private var currentLabel: String {
        guard chapters.indices.contains(index) else { return "" }
        let p = parts(chapters[index].title)
        return p.0.text(lang) + " " + p.1.text(lang)
    }

    private func scale(_ depth: Int) -> CGFloat {
        switch depth {
        case 0: return 1
        case 1: return 0.92
        case 2: return 0.84
        default: return 0.78
        }
    }

    private func lift(_ depth: Int) -> CGFloat {
        switch depth {
        case 0: return 0
        case 1: return -20
        case 2: return -38
        default: return -50
        }
    }

    private func fade(_ depth: Int) -> Double {
        switch depth {
        case 0: return 1
        case 1: return 0.85
        case 2: return 0.6
        default: return 0
        }
    }

    private func dim(_ depth: Int) -> Double {
        switch depth {
        case 0: return 0
        case 1: return -0.28
        case 2: return -0.45
        default: return -0.45
        }
    }

    private func advance(to raw: Int) {
        let count = chapters.count
        guard count > 1, outgoing == nil else { return }
        let next = ((raw % count) + count) % count
        guard next != index else { return }
        if reduceMotion {
            index = next
            return
        }
        withAnimation(CheinMotion.glass) { outgoing = index }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 200_000_000)
            withAnimation(CheinMotion.pop) {
                index = next
                outgoing = nil
            }
        }
    }

    private func card(_ chapter: L17Chapter) -> some View {
        let p = parts(chapter.title)
        let mins = chapter.minutes
        return ZStack {
            L17TdArt(symbol: chapter.nodes.first?.symbol ?? "book.closed", picture: chapter.cover)
            VStack(spacing: 4) {
                L17Text(p.0, style: .caption, weight: .semibold, color: CheinColor.textSecondary, alignment: .center)
                L17Text(p.1, style: .title3, weight: .bold, alignment: .center)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [CheinColor.ground.opacity(0.45), CheinColor.ground.opacity(0)], startPoint: .top, endPoint: .bottom))
            .frame(maxHeight: .infinity, alignment: .top)
            Rectangle()
                .fill(.ultraThinMaterial)
                .mask(LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground], startPoint: .top, endPoint: .bottom))
                .frame(height: (L17Metric.hero + CheinSpace.cta) * 0.46)
                .frame(maxHeight: .infinity, alignment: .bottom)
            HStack {
                L17Text(L17Copy("约 \(mins) 分钟 · \(chapter.nodes.count) 个节点", "About \(mins) min · \(chapter.nodes.count) stops"), style: .caption, weight: .medium)
                Spacer(minLength: L17Metric.tight)
                L17Icon(name: "chevron.right", style: .caption)
                    .frame(width: CheinRadius.l - 2, height: CheinRadius.l - 2)
                    .background(CheinColor.textPrimary.opacity(0.22), in: Circle())
            }
            .padding(.horizontal, CheinRadius.s + 2)
            .padding(.bottom, CheinRadius.s)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .overlay(CheinRadius.continuous(CheinRadius.l).stroke(CheinColor.textPrimary.opacity(0.18), lineWidth: 0.5))
        .shadow(color: CheinColor.ground.opacity(0.55), radius: CheinSpace.titleToContent, y: CheinSpace.titleToContent)
    }

    private func parts(_ title: CheinCopy) -> (CheinCopy, CheinCopy) {
        L17TdSplit.title(title)
    }
}

enum L17TdSplit {
    static func title(_ title: CheinCopy) -> (CheinCopy, CheinCopy) {
        func pair(_ text: String) -> (String, String) {
            let bits = text.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
            if bits.count >= 2 { return (bits[0], bits[1]) }
            return (text, text)
        }
        let zh = pair(title.zh)
        let en = pair(title.en)
        return (L17Copy(zh.0, en.0), L17Copy(zh.1, en.1))
    }
}

// MARK: - chapter lift + 3D flip (flip.js)

/// The tapped card lifts from its own frame, flips 180° in 3D while it grows to a near-full-screen card; the back shows
/// the chapter. ✕ or the scrim flips it back down into the spot it came from. Reduce Motion cross-fades instead.
struct L17TdChapterFlip: View {
    let index: Int
    let source: CGRect
    let onClose: () -> Void
    let onStart: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false
    @State private var angle: Double = 0
    @State private var back = false
    @State private var settled = false
    @State private var closing = false
    @State private var fade: Double = 1

    private var chapter: L17Chapter { L17Data.chapters[min(max(index, 0), L17Data.chapters.count - 1)] }

    var body: some View {
        GeometryReader { geo in
            let target = CGRect(
                x: CheinRadius.s,
                y: CheinHit.minimum + CheinSpace.side,
                width: max(geo.size.width - CheinRadius.s * 2, 1),
                height: max(geo.size.height - CheinHit.minimum - CheinSpace.side - CheinSpace.titleToContent - CheinSpace.side, 1)
            )
            let start = source.width > 0 ? source : target.insetBy(dx: target.width * 0.3, dy: target.height * 0.3)
            let rect = grown ? target : start
            ZStack(alignment: .topLeading) {
                ZStack {
                    Rectangle().fill(.ultraThinMaterial)
                    CheinColor.ground.opacity(0.5)
                }
                .opacity(grown ? 1 : 0)
                .ignoresSafeArea()
                .onTapGesture(perform: close)
                .accessibilityHidden(true)
                ZStack {
                    front
                        .opacity(back ? 0 : 1)
                    backFace
                        .rotation3DEffect(.degrees(reduceMotion ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                        .opacity(back ? 1 : 0)
                }
                .frame(width: rect.width, height: rect.height)
                .shadow(color: CheinColor.ground.opacity(0.6), radius: CheinSpace.sectionTop, y: CheinSpace.sectionTop)
                .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .position(x: rect.midX, y: rect.midY)
            }
        }
        .opacity(fade)
        .onAppear(perform: open)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityLabel(Text(chapter.title.text(lang)))
        .accessibilityAction(.escape) { close() }
    }

    private var front: some View {
        let p = L17TdSplit.title(chapter.title)
        return ZStack(alignment: .bottomLeading) {
            L17TdArt(symbol: chapter.nodes.first?.symbol ?? "book.closed", picture: chapter.cover)
            LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground.opacity(0.8)], startPoint: .center, endPoint: .bottom)
            L17Text(p.0, style: .subhead, weight: .semibold)
                .padding(CheinRadius.s + 2)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.card))
    }

    private var backFace: some View {
        let p = L17TdSplit.title(chapter.title)
        let mins = chapter.minutes
        return VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                L17TdArt(symbol: chapter.nodes.first?.symbol ?? "book.closed", picture: chapter.cover)
                LinearGradient(colors: [CheinColor.surface.opacity(0.1), CheinColor.surface.opacity(0.95)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 4) {
                    L17Text(p.0, style: .caption, weight: .semibold, color: CheinColor.warning)
                    L17Text(p.1, style: .title2, weight: .bold)
                }
                .padding(.horizontal, CheinSpace.side + 2)
                .padding(.bottom, CheinRadius.s + 2)
            }
            .frame(height: CheinSpace.rowHeight * 3 + CheinRadius.s)
            .overlay(alignment: .topTrailing) {
                CheinGlassClose(action: close)
                    .padding(CheinRadius.s)
                    .accessibilityLabel(Text(L17Copy("收起章节卡", "Close the chapter card").text(lang)))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    stagger(0) {
                        L17Text(L17Copy("\(chapter.nodes.count) 个节点 · 约 \(mins) 分钟", "\(chapter.nodes.count) stops · about \(mins) min"), style: .footnote, color: CheinColor.textTertiary)
                            .padding(.bottom, L17Metric.stack)
                    }
                    stagger(1) {
                        L17Text(chapter.story, style: .body, color: CheinColor.textSecondary)
                            .padding(.bottom, CheinSpace.side + 2)
                    }
                    stagger(2) {
                        L17Text(L17Copy("人物", "People"), style: .footnote, weight: .semibold, color: CheinColor.textTertiary)
                            .padding(.bottom, L17Metric.stack)
                    }
                    stagger(3) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: CheinRadius.s + 2) {
                                ForEach(L17Cast.all) { person in
                                    VStack(spacing: 4) {
                                        L17Mark(symbol: person.symbol, picture: person.face)
                                            .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                            .clipShape(Circle())
                                        L17Text(person.name, style: .caption, color: CheinColor.textSecondary, alignment: .center)
                                    }
                                    .frame(width: CheinSpace.rowHeight + 2)
                                }
                            }
                        }
                        .padding(.bottom, CheinSpace.side + 2)
                    }
                    stagger(4) {
                        L17Text(L17Copy("站点", "Stops"), style: .footnote, weight: .semibold, color: CheinColor.textTertiary)
                            .padding(.bottom, L17Metric.tight)
                    }
                    ForEach(Array(chapter.nodes.enumerated()), id: \.element.id) { offset, node in
                        stagger(5 + offset) {
                            VStack(spacing: 0) {
                                Rectangle().fill(CheinColor.textPrimary.opacity(0.08)).frame(height: 0.5)
                                HStack(alignment: .center, spacing: L17Metric.stack) {
                                    L17Text(L17Copy("\(offset + 1)", "\(offset + 1)"), style: .caption, weight: .heavy, color: CheinColor.primaryText, alignment: .center)
                                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                        .background(CheinColor.warning, in: Circle())
                                    VStack(alignment: .leading, spacing: 2) {
                                        L17Text(node.name, style: .body, weight: .semibold)
                                        L17Text(L17Copy("\(node.address.zh) · 约 \(node.minutes) 分钟 · \(node.game.zh)", "\(node.address.en) · about \(node.minutes) min · \(node.game.en)"), style: .caption, color: CheinColor.textTertiary)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.vertical, L17Metric.stack - 2)
                            }
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side + 2)
                .padding(.top, CheinRadius.s + 2)
                .padding(.bottom, CheinSpace.side + 2)
            }
            CheinButton(L17Copy("开始这一章", "Start this chapter").text(lang), action: start)
                .padding(.horizontal, CheinSpace.side + 2)
                .padding(.bottom, CheinSpace.side + 2)
        }
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                CheinColor.surface.opacity(0.9)
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
    }

    private func stagger<Content: View>(_ order: Int, @ViewBuilder _ content: () -> Content) -> some View {
        content()
            .opacity(settled ? 1 : 0)
            .offset(y: settled ? 0 : CheinRadius.s - 2)
            .animation(reduceMotion ? nil : CheinMotion.pop.delay(Double(order) * 0.04), value: settled)
    }

    private func open() {
        if reduceMotion {
            grown = true
            angle = 0
            withAnimation(CheinMotion.glass) { back = true } completion: { settled = true }
            return
        }
        withAnimation(CheinMotion.push) { grown = true }
        withAnimation(CheinMotion.glass) { angle = 90 } completion: {
            back = true
            withAnimation(CheinMotion.pop) { angle = 180 } completion: {
                settled = true
            }
        }
    }

    private func close() {
        guard !closing else { return }
        closing = true
        settled = false
        if reduceMotion {
            withAnimation(CheinMotion.glass) { fade = 0 } completion: { onClose() }
            return
        }
        withAnimation(CheinMotion.push) { grown = false }
        withAnimation(CheinMotion.glass) { angle = 90 } completion: {
            back = false
            withAnimation(CheinMotion.pop) { angle = 0 } completion: { onClose() }
        }
    }

    private func start() {
        close()
        let go = onStart
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            go()
        }
    }
}

// MARK: - share poster (aa-poster.js `P.poster`, topic kind)

struct L17TdPoster: View {
    let title: CheinCopy
    let sub: CheinCopy
    let symbol: String
    var picture: String? = nil
    let code: String
    /// A live topic: the code is not a scannable link and the invite offer is a sample, so the QR row is hidden.
    var live: Bool = false
    let onClose: () -> Void
    let onShareTo: () -> Void
    let onPost: () -> Void
    let onSaved: (Bool) -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var style = 0
    @State private var shown = false
    @State private var art = false
    @State private var saving = false
    @State private var styleTaps = 0
    @State private var drag: CGFloat = 0

    private let styles = [L17Copy("纸本", "On paper"), L17Copy("夜色", "Dusk"), L17Copy("印章", "Stamps")]

    var body: some View {
        ZStack(alignment: .top) {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                CheinColor.ground.opacity(0.6)
            }
            .ignoresSafeArea()
            ScrollView {
                VStack(spacing: CheinSpace.side) {
                    L17Text(L17Copy("分享海报", "Share poster"), style: .body, weight: .bold, alignment: .center)
                        .padding(.top, L17Metric.tight)
                    poster
                        .scaleEffect(art ? 1 : 0.94)
                        .offset(y: art ? 0 : CheinSpace.titleToContent)
                        .opacity(art ? 1 : 0)
                    HStack(spacing: L17Metric.tight) {
                        ForEach(styles.indices, id: \.self) { index in
                            Button(action: { pick(index) }) {
                                L17Text(styles[index], style: .footnote, weight: .semibold, color: style == index ? CheinColor.primaryText : CheinColor.textPrimary)
                                    .padding(.horizontal, CheinSpace.side)
                                    .frame(minHeight: CheinHit.minimum)
                                    .background(style == index ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                            }
                            .buttonStyle(L17PressStyle())
                            .accessibilityAddTraits(style == index ? .isSelected : [])
                        }
                    }
                    .cheinHaptic(.selection, trigger: styleTaps)
                    HStack(spacing: L17Metric.tight) {
                        action("arrow.down.to.line", L17Copy("保存到相册", "Save to Photos"), busy: saving, run: save)
                        action("square.and.arrow.up", L17Copy("分享到…", "Share to…"), busy: false, run: onShareTo)
                        action("square.and.pencil", L17Copy("发到帖文", "Post to Posts"), busy: false, run: dismissThenPost)
                    }
                }
                .padding(.horizontal, CheinSpace.side + 2)
                .padding(.top, CheinHit.minimum + L17Metric.tight)
                .padding(.bottom, CheinSpace.sectionTop)
            }
            HStack {
                CheinGlassClose(action: dismiss)
                Spacer()
            }
            .padding(.horizontal, L17Metric.stack)
            .padding(.top, L17Metric.tight)
        }
        .offset(y: shown ? max(0, drag) : CheinSpace.rowHeight * 14)
        .gesture(
            DragGesture(minimumDistance: CheinRadius.s)
                .onChanged { value in
                    if value.translation.height > 0 { drag = value.translation.height }
                }
                .onEnded { value in
                    if value.predictedEndTranslation.height > CheinSpace.rowHeight * 4 {
                        dismiss()
                    } else {
                        withAnimation(CheinMotion.sheet) { drag = 0 }
                    }
                }
        )
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.sheet) { shown = true }
            withAnimation(reduceMotion ? nil : CheinMotion.pop.delay(0.08)) { art = true }
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { dismiss() }
    }

    private var paper: Color { style == 1 ? CheinColor.surface : CheinColor.primaryFill }
    private var ink: Color { style == 1 ? CheinColor.primaryFill : CheinColor.primaryText }

    private var poster: some View {
        VStack(alignment: .leading, spacing: 0) {
            L17TdArt(symbol: symbol, picture: picture)
                .frame(height: CheinSpace.rowHeight * 3 + 4)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    L17Text(L17Copy("主题", "Theme"), style: .caption, weight: .semibold, color: CheinColor.textPrimary)
                        .padding(.horizontal, L17Metric.tight)
                        .padding(.vertical, 3)
                        .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.xs))
                    Spacer()
                    L17Text(L17Copy("城瘾 · CITY SEAL", "Chein · CITY SEAL"), style: .caption, weight: .semibold, color: ink.opacity(0.55))
                }
                Text(title.text(lang))
                    .font(.chein(.title2, weight: .heavy))
                    .fontDesign(.serif)
                    .foregroundStyle(ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, L17Metric.tight)
                L17Text(sub, style: .footnote, color: ink.opacity(0.7))
                L17TdPosterRoute()
                    .stroke(CheinColor.sealInk, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [1, 7]))
                    .frame(height: CheinSpace.rowHeight - 2)
                    .padding(.top, L17Metric.tight)
                    .accessibilityHidden(true)
                if !live {
                    HStack(alignment: .center, spacing: L17Metric.tight + 2) {
                        L17TdQR(code: code, ink: style == 1 ? CheinColor.primaryFill : CheinColor.primaryText)
                            .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
                            .padding(4)
                            .background(style == 1 ? CheinColor.surface : CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(code)
                                .font(.chein(.subhead, weight: .bold))
                                .fontDesign(.monospaced)
                                .foregroundStyle(ink)
                            L17Text(L17Copy("扫码查看主题，一起走一趟", "Scan to see the theme and walk it together"), style: .caption, color: ink.opacity(0.8))
                            L17Text(L17Copy("探索者 邀请你 · 新人首单立减 10 元", "Explorer invited you · ¥10 off your first order"), style: .caption, color: ink.opacity(0.55))
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.top, CheinRadius.s)
                    .overlay(alignment: .bottomTrailing) {
                        Text("印")
                            .font(.chein(.title2, weight: .black))
                            .fontDesign(.serif)
                            .foregroundStyle(CheinColor.sealInk)
                            .frame(width: CheinSpace.titleToContent + CheinSpace.side, height: CheinSpace.titleToContent + CheinSpace.side)
                            .overlay(CheinRadius.continuous(CheinRadius.xs).stroke(CheinColor.sealInk, lineWidth: 2))
                            .rotationEffect(.degrees(-12))
                            .opacity(0.85)
                            .offset(x: 4, y: 4)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.vertical, CheinSpace.side)
        }
        .frame(maxWidth: L17Metric.hero + CheinSpace.cta)
        .background(paper)
        .overlay {
            if style == 2 {
                CheinRadius.continuous(CheinRadius.s)
                    .stroke(CheinColor.sealInk, lineWidth: 3)
                    .padding(CheinRadius.xs + 2)
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .shadow(color: CheinColor.ground.opacity(0.5), radius: CheinSpace.sectionTop, y: CheinSpace.titleToContent)
        .accessibilityElement(children: .combine)
    }

    private func action(_ symbol: String, _ label: CheinCopy, busy: Bool, run: @escaping () -> Void) -> some View {
        Button(action: { if !busy { run() } }) {
            VStack(spacing: 4) {
                if busy {
                    ProgressView().tint(CheinColor.textPrimary)
                } else {
                    L17Icon(name: symbol, style: .title3)
                }
                L17Text(label, style: .caption, weight: .semibold, alignment: .center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + 2)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            .opacity(busy ? 0.5 : 1)
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    private func pick(_ index: Int) {
        guard index != style else { return }
        styleTaps += 1
        style = index
        art = false
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { art = true }
    }

    private func save() {
        saving = true
        Task { @MainActor in
            let saved = await CheinPhotoSave.save(poster.environment(\.cheinLang, lang).frame(width: L17Metric.hero + CheinSpace.cta))
            saving = false
            onSaved(saved)
        }
    }

    private func dismiss() {
        withAnimation(reduceMotion ? nil : CheinMotion.sheet) {
            shown = false
            drag = 0
        } completion: {
            onClose()
        }
    }

    private func dismissThenPost() {
        let post = onPost
        withAnimation(reduceMotion ? nil : CheinMotion.sheet) { shown = false } completion: {
            onClose()
            post()
        }
    }
}
