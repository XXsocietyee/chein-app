import CheinAssets
import CheinDesign
import SwiftUI
#if os(iOS)
import PhotosUI
import UIKit
#endif

// First run (proto/pages/onboarding/onboarding.js): launch → first stamp in ≤ 4 taps.
// onb-hero · onb-location (priming + mock system alert) · onb-stamp (hold-to-seal → 落印 ceremony → passport) · onb-account.

// MARK: - Shared first-run pieces

/// Measured values from onboarding.js CSS, named once so the screens stay readable.
fileprivate enum L01OnbM {
    static let heroInset: CGFloat = 24
    static let pageInset: CGFloat = 20
    static let hold: CGFloat = 176
    static let holdFace: CGFloat = 16
    static let ghost: CGFloat = 84
    static let previewH: CGFloat = 150
    static let alertW: CGFloat = 300
    static let alertMapH: CGFloat = 132
    static let alertBtnH: CGFloat = 48
    static let accuracy: CGFloat = 150
    static let alertArea: CGFloat = 112
    static let alertPin: CGFloat = 14
    static let seal: CGFloat = 168
    static let passInk: CGFloat = 58
    static let badgeInk: CGFloat = 46
    static let whyIcon: CGFloat = 36
    static let liIcon: CGFloat = 22
    static let okIcon: CGFloat = 28
    static let dot: CGFloat = 16
    static let dotSmall: CGFloat = 12
    static let rise: CGFloat = 22
    static let tagH: CGFloat = 28
    static let chipH: CGFloat = 30
    static let locDot: CGFloat = 8
    static let sheetPill: CGFloat = 54
}

/// First-run hand-offs between page states (the prototype's FR object; the rest lives on L01Session).
fileprivate enum L01OnbFlow {
    /// Set when the seal ceremony finishes so the passport page shows the "漫游护照 1 枚" chip once.
    static var justSealed = false
}

fileprivate func l01OnbSleep(_ seconds: Double) async -> Bool {
    do {
        try await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
        return !Task.isCancelled
    } catch {
        return false
    }
}

/// `.onb-rise`: each block rises 22 pt and fades in, staggered 70 ms (+120 ms). Reduce Motion: opacity only.
fileprivate struct L01OnbRise: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduce ? 0 : L01OnbM.rise)
            .onAppear {
                guard !shown else { return }
                let delay = Double(index) * 0.07 + 0.12
                withAnimation((reduce ? CheinMotion.glass : CheinMotion.push).delay(delay)) { shown = true }
            }
    }
}

fileprivate extension View {
    func l01OnbRise(_ index: Int) -> some View { modifier(L01OnbRise(index: index)) }
}

// MARK: Fog (P.mist)

fileprivate struct L01OnbReveal: Identifiable, Equatable {
    let id: Int
    /// Fractional anchor in the host, plus a point offset (ring spokes).
    let fx: CGFloat
    let fy: CGFloat
    var dx: CGFloat = 0
    var dy: CGFloat = 0
    let r: CGFloat
    let t0: Date
    var glow: Bool = false
}

fileprivate enum L01OnbFog {
    static func jitter(_ i: Int) -> CGFloat {
        let n = sin(Double(i) * 127.1 + 311.7) * 43758.5453
        return CGFloat(n - floor(n))
    }

    /// `ring()` in onboarding.js: a soft disc of fog lifts around (fx, fy).
    static func ring(fx: CGFloat, fy: CGFloat, rad: CGFloat, radius: CGFloat, instant: Bool, start: Int, now: Date = Date()) -> [L01OnbReveal] {
        let n = max(6, Int((rad / 9).rounded()))
        var out: [L01OnbReveal] = []
        for k in 0..<n {
            let a = Double(k) / Double(n) * .pi * 2
            out.append(L01OnbReveal(
                id: start + k,
                fx: fx,
                fy: fy,
                dx: CGFloat(cos(a)) * rad * 0.55,
                dy: CGFloat(sin(a)) * rad * 0.55,
                r: radius * (0.85 + 0.3 * jitter(start + k)),
                t0: instant ? .distantPast : now,
                glow: !instant
            ))
        }
        out.append(L01OnbReveal(id: start + n, fx: fx, fy: fy, r: radius, t0: .distantPast))
        return out
    }

    /// The live-preview walk: a short smoothed path with a gentle wiggle (fractions of the card).
    static let walk: [CGPoint] = {
        let pts: [CGPoint] = [
            CGPoint(x: 0.14, y: 0.8), CGPoint(x: 0.28, y: 0.64), CGPoint(x: 0.44, y: 0.6),
            CGPoint(x: 0.55, y: 0.44), CGPoint(x: 0.7, y: 0.38), CGPoint(x: 0.86, y: 0.22)
        ]
        let steps = 11
        var out: [CGPoint] = []
        for s in 0..<(pts.count - 1) {
            let a = pts[s]
            let b = pts[s + 1]
            for k in 0..<steps {
                let t = CGFloat(k) / CGFloat(steps)
                let wiggle = CGFloat(sin(Double(s * steps + k) * 0.6)) * 0.007
                out.append(CGPoint(x: a.x + (b.x - a.x) * t + wiggle, y: a.y + (b.y - a.y) * t))
            }
        }
        return out
    }()

    static func draw(_ ctx: inout GraphicsContext, size: CGSize, now: Date, start: Date, reveals: [L01OnbReveal], drift: Bool) {
        CheinMist.draw(&ctx, size: size, elapsed: drift ? now.timeIntervalSince(start) : 0)
        // zz-mist.js "glowing edges": the mask, blurred 10 px, drawn source-atop at 55 % — the mist darkens into a
        // soft rim around every hole before the hole is cut.
        if !reveals.isEmpty {
            ctx.blendMode = .sourceAtop
            ctx.opacity = 0.55
            ctx.drawLayer { rim in
                rim.addFilter(.blur(radius: 10))
                for r in reveals {
                    let k = min(1, max(0, now.timeIntervalSince(r.t0) / 0.9))
                    let e = 1 - pow(1 - k, 3)
                    guard e > 0 else { continue }
                    let rad = r.r * CGFloat(0.35 + 0.65 * e)
                    let c = CGPoint(x: r.fx * size.width + r.dx, y: r.fy * size.height + r.dy)
                    let g = Gradient(stops: [
                        .init(color: CheinColor.ground.opacity(0.95 * e), location: 0.25),
                        .init(color: CheinColor.ground.opacity(0.6 * e), location: 0.6),
                        .init(color: CheinColor.ground.opacity(0), location: 1)
                    ])
                    rim.fill(
                        Path(ellipseIn: CGRect(x: c.x - rad, y: c.y - rad, width: rad * 2, height: rad * 2)),
                        with: .radialGradient(g, center: c, startRadius: 0, endRadius: rad)
                    )
                }
            }
            ctx.opacity = 1
        }
        // reveal: soft holes that open over ~900 ms
        ctx.blendMode = .destinationOut
        for r in reveals {
            let k = min(1, max(0, now.timeIntervalSince(r.t0) / 0.9))
            let e = 1 - pow(1 - k, 3)
            guard e > 0 else { continue }
            let rad = r.r * CGFloat(0.35 + 0.65 * e)
            let c = CGPoint(x: r.fx * size.width + r.dx, y: r.fy * size.height + r.dy)
            let g = Gradient(stops: [
                .init(color: CheinColor.primaryText.opacity(0.95 * e), location: 0.25),
                .init(color: CheinColor.primaryText.opacity(0.6 * e), location: 0.6),
                .init(color: CheinColor.primaryText.opacity(0), location: 1)
            ])
            ctx.fill(
                Path(ellipseIn: CGRect(x: c.x - rad, y: c.y - rad, width: rad * 2, height: rad * 2)),
                with: .radialGradient(g, center: c, startRadius: 0, endRadius: rad)
            )
        }
        // newly revealed streets glow warm for 1.6 s
        ctx.blendMode = .plusLighter
        for r in reveals where r.glow {
            let k = now.timeIntervalSince(r.t0) / 1.6
            guard k >= 0, k < 1 else { continue }
            let c = CGPoint(x: r.fx * size.width + r.dx, y: r.fy * size.height + r.dy)
            // rgba(255,214,150,a): a pale warm light, not the system orange.
            let warm = Color(red: 1, green: 1, blue: 1)
            let g = Gradient(colors: [warm.opacity(0.32 * (1 - k)), warm.opacity(0)])
            ctx.fill(
                Path(ellipseIn: CGRect(x: c.x - 30, y: c.y - 30, width: 60, height: 60)),
                with: .radialGradient(g, center: c, startRadius: 0, endRadius: 30)
            )
        }
        ctx.blendMode = .normal
    }
}

/// `.onb-mapimg`: the prototype's dark city map (`gameplay/map-9914601-dark.jpg`, center 40 % / cover),
/// brightened like the CSS filter `brightness(1.55) contrast(1.12) saturate(.9)`.
fileprivate struct L01OnbMap: View {
    var body: some View {
        GeometryReader { geo in
            let height = max(geo.size.height, geo.size.width * 606 / 600)
            let gain = 1.55
            CheinPicture(L01Pictures.darkMap)
                .frame(width: geo.size.width, height: height)
                .offset(y: (height - geo.size.height) * (0.5 - 0.4))
                // CSS brightness multiplies RGB. SwiftUI brightness adds, and contrast pivots at 0.5.
                .brightness((gain - 1) / (2 * gain))
                .contrast(gain * 1.12)
                .saturation(0.9)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
        }
        .background(CheinColor.surface)
        .accessibilityHidden(true)
    }
}

fileprivate struct L01OnbMist: View {
    @State private var start = Date()
    let reveals: [L01OnbReveal]
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { timeline in
            Canvas { ctx, size in
                L01OnbFog.draw(&ctx, size: size, now: timeline.date, start: start, reveals: reveals, drift: !reduce)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `.onb-me`: white dot, blue ring, pulsing halo (2.2 s). Reduce Motion: a still halo at 50 %.
fileprivate struct L01OnbDot: View {
    var small = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let d = small ? L01OnbM.dotSmall : L01OnbM.dot
        let ring: CGFloat = small ? 3 : 4
        let halo = d + (small ? 20 : 28)
        return ZStack {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduce)) { timeline in
                let k = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.2) / 2.2
                let e = 1 - pow(1 - k, 3)
                Circle()
                    .fill(CheinPaper.discBlue.opacity(0.28))
                    .frame(width: halo, height: halo)
                    .scaleEffect(reduce ? 1 : 0.4 + 1.2 * e)
                    .opacity(reduce ? 0.5 : 1 - e)
            }
            // Reference: the system "you are here" look — blue dot, white ring.
            Circle()
                .fill(CheinPaper.discBlue)
                .frame(width: d, height: d)
                .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: ring).padding(-ring / 2))
                .shadow(color: CheinColor.ground.opacity(0.5), radius: 5, y: 2)
        }
        .frame(width: halo, height: halo)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `.onb-world`: map + mist + you-are-here dot, with the bottom shade that keeps copy legible.
fileprivate struct L01OnbWorld: View {
    let reveals: [L01OnbReveal]
    var dot: CGPoint? = nil
    var smallDot = false
    var shade = true
    var showsMist = true
    var accuracy: CGPoint? = nil

    var body: some View {
        GeometryReader { geo in
            ZStack {
                L01OnbMap()
                if showsMist { L01OnbMist(reveals: reveals) }
                if let accuracy {
                    Circle()
                        .fill(CheinPaper.discBlue.opacity(0.16))
                        .overlay(Circle().strokeBorder(CheinPaper.discBlue.opacity(0.55), lineWidth: 1.5))
                        .frame(width: L01OnbM.accuracy, height: L01OnbM.accuracy)
                        .position(x: accuracy.x * geo.size.width, y: accuracy.y * geo.size.height)
                }
                if let dot {
                    L01OnbDot(small: smallDot)
                        .position(x: dot.x * geo.size.width, y: dot.y * geo.size.height)
                        .animation(CheinMotion.press, value: dot)
                }
                if shade {
                    LinearGradient(
                        stops: [
                            .init(color: CheinColor.ground.opacity(0.55), location: 0),
                            .init(color: CheinColor.ground.opacity(0), location: 0.18),
                            .init(color: CheinColor.ground.opacity(0), location: 0.42),
                            .init(color: CheinColor.ground.opacity(0.82), location: 0.66),
                            .init(color: CheinColor.ground, location: 0.86)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

// MARK: Controls

fileprivate enum L01OnbPillKind { case primary, apple, secondary, sheetSecondary, ghost }

fileprivate struct L01OnbPillStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduce || !configuration.isPressed ? 1 : 0.97)
            .brightness(configuration.isPressed ? 0.08 : 0)
            .animation(reduce ? nil : CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.btn` / `.rv-btn`: full-width pill. White primary, grey secondary, faint ghost. Busy = dimmed and inert.
fileprivate struct L01OnbPill: View {
    let title: CheinCopy
    var kind: L01OnbPillKind = .primary
    var icon: String? = nil
    var busy = false
    var height: CGFloat = CheinSpace.cta
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    private var fg: Color {
        switch kind {
        case .primary: CheinColor.primaryText
        // Sign in with Apple is black on white (Apple HIG; prototype `.rv-btn.pri`).
        case .apple: Color.black
        case .secondary, .sheetSecondary: CheinColor.textPrimary
        case .ghost: CheinColor.textPrimary
        }
    }

    private var bg: Color {
        switch kind {
        case .primary: CheinColor.primaryFill
        case .apple: Color.white
        case .secondary: CheinColor.textPrimary.opacity(0.08)
        // `.rv-btn.sec` on the warm sheet: ink at 14 % (#46423F over the sheet).
        case .sheetSecondary, .ghost: CheinColor.textPrimary.opacity(0.14)
        }
    }

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if busy {
                    ProgressView().tint(fg)
                } else if let icon {
                    Image(systemName: icon).font(.chein(.body, weight: .semibold))
                }
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(fg)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(bg, in: Capsule())
            .overlay {
                if kind == .secondary {
                    Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(L01OnbPillStyle())
        .opacity(busy ? 0.7 : 1)
        .allowsHitTesting(!busy)
        .accessibilityAddTraits(busy ? .updatesFrequently : [])
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// `.onb-top`: back only — direction A drops the step-pill row (owner-1219f, `.onb-steps{display:none}`).
fileprivate struct L01OnbTopBar: View {
    let step: Int
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinSystemBack) private var systemBack

    var body: some View {
        // FRAME-STACK-29: on a system push the system back sits in this row's place, over a clear bar.
        if !systemBack {
            HStack {
                CheinBackButton { session.back() }
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.16), lineWidth: 0.5))
                Spacer()
            }
            .frame(minHeight: CheinHit.minimum)
            .padding(.horizontal, CheinSpace.side)
        }
    }
}

/// Cream passport paper (#efe6d2 from tokens) with the faint printed dot texture.
fileprivate struct L01OnbPaper: View {
    var radius: CGFloat

    var body: some View {
        ZStack {
            CheinColor.primaryFill
            CheinColor.warning.opacity(0.12)
            Canvas { ctx, size in
                var y: CGFloat = 0
                while y < size.height {
                    var x: CGFloat = 0
                    while x < size.width {
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.4, height: 1.4)), with: .color(CheinColor.primaryText.opacity(0.07)))
                        x += 7
                    }
                    y += 7
                }
                y = 4
                while y < size.height {
                    var x: CGFloat = 3
                    while x < size.width {
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.2, height: 1.2)), with: .color(CheinColor.primaryText.opacity(0.05)))
                        x += 11
                    }
                    y += 11
                }
            }
        }
        .clipShape(CheinRadius.continuous(radius))
        .accessibilityHidden(true)
    }
}

/// The hand-cut, slightly irregular seal outline.
fileprivate func l01OnbInkShape(_ base: CGFloat) -> UnevenRoundedRectangle {
    UnevenRoundedRectangle(
        topLeadingRadius: base,
        bottomLeadingRadius: base * 1.25,
        bottomTrailingRadius: base * 0.92,
        topTrailingRadius: base * 1.17,
        style: .continuous
    )
}

/// A red ink stamp with a glyph: used in the passport slot and the account card badge.
fileprivate struct L01OnbInk: View {
    let glyph: String
    let size: CGFloat
    var paperEdge = true

    var body: some View {
        let shape = l01OnbInkShape(size * 0.21)
        return ZStack {
            shape.fill(CheinPaper.seal)
                .overlay(shape.stroke(CheinColor.primaryText.opacity(0.28), lineWidth: 4).blur(radius: 4).clipShape(shape))
                .padding(paperEdge ? 3 : 0)
            Text(glyph)
                // The kit's seal face (bundled Noto Serif SC Black): the system serif design has no Chinese serif.
                .font(.cheinSeal(size: size > 50 ? 28 : 22))
                .foregroundStyle(CheinColor.primaryFill)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// `.onb-h1` / `.onb-h2`: a headline of `\n`-separated lines that stand `size * lineHeight` apart, as the HTML's CSS
/// line height. The black serif's natural line height is about 1.45 em, so at normal text sizes each line is its own
/// `Text` in a `VStack` with a scaled negative spacing (the glyphs only overlap the next line's empty leading; nothing
/// is clipped). At accessibility sizes the lines wrap as one `Text` and keep the natural distance. VoiceOver reads
/// one header.
struct L01OnbHeadline: View {
    let copy: CheinCopy
    let size: CGFloat
    /// The CSS `line-height` (a factor of the font size).
    let lineHeight: CGFloat
    var tracking: CGFloat = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var scale: CGFloat = 1

    /// The natural line height of the bundled black serif, in em.
    static let natural: CGFloat = 1.45

    var body: some View {
        let text = copy.text(lang)
        let lines = text.components(separatedBy: "\n")
        Group {
            if typeSize.isAccessibilitySize || lines.count < 2 {
                line(text)
            } else {
                VStack(alignment: .leading, spacing: min(0, (lineHeight - Self.natural) * size * scale)) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, part in line(part) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(lines.joined(separator: lang == .en ? " " : "")))
        .accessibilityAddTraits(.isHeader)
    }

    private func line(_ value: String) -> some View {
        Text(value)
            .font(.cheinSerif(size, relativeTo: .largeTitle))
            .tracking(tracking)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - 1 · onb-hero

struct OnbHeroPage: View {
    @Environment(\.cheinLoginHost) private var loginHost
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var reveals: [L01OnbReveal] = []

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            L01OnbWorld(reveals: reveals, dot: CGPoint(x: 0.52, y: 0.38))
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                brand
                    .l01OnbRise(0)
                    .padding(.bottom, 22)
                cityChip
                    .l01OnbRise(1)
                    .padding(.bottom, 14)
                // `.onb-h1`: 800 40 px / 1.12 — larger than the 34 pt large-title token.
                L01OnbHeadline(copy: CheinCopy(zh: "你的城市，\n还在雾里。", en: "Your city is\nstill in the fog."),
                               size: 40, lineHeight: 1.12)
                    .foregroundStyle(CheinColor.textPrimary)
                    .l01OnbRise(2)
                    .padding(.bottom, 12)
                L01Text(CheinCopy(zh: "走到哪里，就在哪里盖一枚印。", en: "Wherever you walk, leave a seal."))
                    .font(.chein(.body))
                    .lineSpacing(4) // a1 `.onb-sub`: 17 px, #D8CFC2
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.86))
                    .l01OnbRise(3)
                    .padding(.bottom, 28)
                L01OnbPill(title: CheinCopy(zh: "开始", en: "Start")) {
                    session.open(CheinLink.to("onb-location"))
                }
                .l01OnbRise(4)
                L01Text(loginHost.isPreview
                    ? CheinCopy(zh: "不用注册，30 秒盖下第一枚印", en: "No sign-up. Your first stamp in 30 seconds.")
                    : CheinCopy(zh: "探索城市，盖下第一枚印", en: "Explore the city and collect your first stamp."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
                    .l01OnbRise(5)
            }
            .padding(.horizontal, L01OnbM.heroInset)
            .padding(.bottom, CheinRadius.xs)
        }
        .overlay(alignment: .topTrailing) { signIn }
        .background(CheinColor.ground.ignoresSafeArea())
        .task {
            // a small promise: the fog thins right where you are
            guard await l01OnbSleep(reduce ? 0 : 1.1) else { return }
            reveals = L01OnbFog.ring(fx: 0.52, fy: 0.38, rad: 44, radius: 40, instant: reduce, start: 0)
        }
    }

    private var brand: some View {
        HStack(alignment: .lastTextBaseline, spacing: 10) {
            // `I('logo', 30)`: the 城瘾 hexagon mark, white, same as the home header.
            L01HomeLogo()
                .fill(CheinColor.textPrimary, style: FillStyle(eoFill: true))
                .frame(width: 30, height: 30)
                .alignmentGuide(.lastTextBaseline) { d in d[.bottom] - 4 }
            Text("城瘾")
                .font(.chein(.title2, weight: .heavy))
                .tracking(2)
            Text("CHEIN")
                .font(.chein(.footnote, weight: .bold))
                .tracking(3)
                .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
        }
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "城瘾", en: "Chein").text(lang)))
    }

    private var cityChip: some View {
        HStack(spacing: 6) {
            L01APin(style: .footnote)
            L01Text(loginHost.isPreview
                ? CheinCopy(zh: "上海 · 316 格迷雾，一格都还没拨开", en: "Shanghai · 316 squares of fog, none cleared yet")
                : CheinCopy(zh: "城市漫游", en: "City walks"))
                .font(.chein(.footnote, weight: .semibold))
        }
        .foregroundStyle(CheinColor.textPrimary)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(minHeight: L01OnbM.chipH)
        .background(.ultraThinMaterial, in: Capsule())
        .background(CheinColor.textPrimary.opacity(0.12), in: Capsule())
    }

    private var signIn: some View {
        Button {
            session.open(CheinLink.to("login"))
        } label: {
            Text(CheinCopy(zh: "已有账号", en: "Sign in").text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L01OnbPillStyle())
        .padding(.trailing, CheinSpace.side)
        .padding(.top, 4)
    }
}

// MARK: - 2 · onb-location

struct OnbLocationPage: View {
    @Environment(\.cheinLoginHost) private var loginHost
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.cheinLang) private var lang
    @State private var reveals: [L01OnbReveal] = []
    @State private var walkDot = L01OnbFog.walk[0]

    /// The precise ask sits over the reduced screen.
    private var bodyState: String { state == "loc-precise" ? "loc-reduced" : state }
    private var modal: Bool { state == "loc-alert" || state == "loc-precise" }
    private var previewMode: String {
        switch bodyState {
        case "loc-denied": "denied"
        case "loc-reduced": "reduced"
        default: "walk"
        }
    }

    var body: some View {
        ZStack {
            background
            // CSS sticky bottom follows short content and pins only when the page overflows.
            ViewThatFits(in: .vertical) {
                VStack(spacing: 0) {
                    explanation
                    actions
                }
                .fixedSize(horizontal: false, vertical: true)
                ScrollView { explanation }
                    .scrollDisabled(modal)
                    .safeAreaInset(edge: .bottom, spacing: 0) { actions }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .accessibilityHidden(modal)
            if modal {
                L01OnbSystemAlert(precise: state == "loc-precise", preciseOn: $session.preciseOn) { grant($0) }
                    .zIndex(10)
            }
        }
        .task(id: previewMode) { await runPreview() }
        .onAppear { maybeAdvance() }
    }

    private var background: some View {
        ZStack {
            CheinColor.ground
            RadialGradient(
                // a1 `.onb-page`: radial-gradient(120% 60% at 50% 0%, #2A1F17, #15110D 62%)
                colors: [CheinColor.raised.opacity(0.9), CheinColor.ground.opacity(0)],
                center: UnitPoint(x: 0.5, y: 0),
                startRadius: 0,
                endRadius: 560
            )
        }
        .ignoresSafeArea()
    }

    // MARK: copy per state

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01OnbTopBar(step: 2)
                .padding(.bottom, 10)
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(.horizontal, L01OnbM.pageInset)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch bodyState {
        case "loc-allowed":
            heading(
                CheinCopy(zh: "雾，开始散了", en: "The fog is lifting"),
                CheinCopy(zh: "在你站的地方，盖第一枚印。", en: "Stamp your first seal where you stand.")
            )
            preview.l01OnbRise(1)
            allowedStatus
                .l01OnbRise(2)
                .padding(.top, 16)
                .padding(.bottom, 22)
        case "loc-reduced":
            heading(
                CheinCopy(zh: "你开启的是大致位置", en: "You chose approximate location"),
                CheinCopy(zh: "照样能玩，少数玩法要精确位置。", en: "You can still play; a few modes need precise location.")
            )
            preview.l01OnbRise(1)
            capabilityList(yes: [
                CheinCopy(zh: "盖下你所在街区的印章", en: "Stamp the neighbourhood you're in"),
                CheinCopy(zh: "按街区粗略点亮迷雾", en: "Clear the fog roughly, block by block"),
                CheinCopy(zh: "浏览附近的主题和活动", en: "Browse themes and events nearby")
            ], no: [
                CheinCopy(zh: "沿着你走过的街道点亮迷雾", en: "Light up the exact streets you walk"),
                CheinCopy(zh: "到站打卡（要知道你走到了门口）", en: "Check in at stops (needs to know you've reached the door)")
            ])
            .l01OnbRise(2)
        case "loc-denied":
            heading(
                CheinCopy(zh: "不开定位，也能玩", en: "You can play without location"),
                CheinCopy(zh: "随时可在设置里打开。", en: "Turn it on in Settings any time.")
            )
            preview.l01OnbRise(1)
            capabilityList(yes: [
                CheinCopy(zh: "选一座城市，在地图上自由漫游", en: "Pick a city and roam the map freely"),
                CheinCopy(zh: "浏览主题、活动和俱乐部", en: "Browse themes, events and clubs"),
                CheinCopy(zh: "选你现在所在的区，盖一枚起点印", en: "Choose the district you're in and stamp a starter seal")
            ], no: [
                CheinCopy(zh: "边走边点亮迷雾、到站打卡", en: "Clear fog as you walk, or check in at stops")
            ])
            .l01OnbRise(2)
        default:
            heading(
                CheinCopy(zh: "让雾跟着你散开", en: "Let the fog follow you"),
                CheinCopy(zh: "用来点亮你走过的街道。", en: "Lights up the streets you walk.")
            )
            preview.l01OnbRise(1)
            why.l01OnbRise(2)
        }
    }

    /// `.onb-acts` is sticky at the bottom with a fade from the page colour.
    private var actions: some View {
        VStack(spacing: 10) {
            switch bodyState {
            case "loc-allowed":
                L01OnbPill(title: CheinCopy(zh: "盖第一枚印", en: "Stamp your first seal")) {
                    session.autoAdvance = false
                    session.open(CheinLink.to("onb-stamp"))
                }
            case "loc-reduced":
                L01OnbPill(title: CheinCopy(zh: "打开精确位置", en: "Turn On Precise Location")) {
                    session.setState("onb-location", "loc-precise")
                }
                L01OnbPill(title: CheinCopy(zh: "先用大致位置继续", en: "Continue with approximate location"), kind: .secondary, haptic: .light) {
                    session.setState("onb-stamp", "stamp-approx")
                    session.open(CheinLink.to("onb-stamp"))
                }
            case "loc-denied":
                L01OnbPill(title: CheinCopy(zh: "选择所在区域", en: "Choose your district")) {
                    session.setState("onb-stamp", "stamp-manual")
                    session.open(CheinLink.to("onb-stamp"))
                }
                if loginHost.isPreview {
                    L01OnbPill(title: CheinCopy(zh: "去设置开启", en: "Turn On in Settings"), kind: .secondary, haptic: .light) {
                        session.toast(CheinCopy(zh: "演示：将打开「设置 › 城瘾 › 位置」", en: "Demo: this would open Settings › Chein › Location"))
                    }
                }
            default:
                L01OnbPill(title: CheinCopy(zh: "继续", en: "Continue")) {
                    session.setState("onb-location", "loc-alert")
                }
                L01OnbPill(title: CheinCopy(zh: "先不开定位", en: "Not now"), kind: .secondary, haptic: .light) {
                    session.setState("onb-location", "loc-denied")
                }
            }
        }
        .padding(.horizontal, L01OnbM.pageInset)
        .padding(.top, 14)
        .padding(.bottom, CheinRadius.xs)
        .background(
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0), location: 0),
                    .init(color: CheinColor.ground, location: 0.28)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
        .l01OnbRise(3)
        .disabled(modal)
    }

    private func heading(_ title: CheinCopy, _ sub: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L01Text(title)
                .font(.cheinSerif(34, relativeTo: .largeTitle))
                .tracking(lang == .en ? (bodyState == "loc-reduced" ? -0.5 : 1.1) : 0.5)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 10)
                .l01OnbRise(0)
            L01Text(sub)
                .font(.chein(.body))
                .lineSpacing(4) // a1 `.onb-sub`: 17 px, #D8CFC2
                .foregroundStyle(CheinColor.textPrimary.opacity(0.86))
                .padding(.bottom, 18)
                .l01OnbRise(1)
        }
    }

    // MARK: live preview

    private var preview: some View {
        ZStack(alignment: .topLeading) {
            L01OnbWorld(
                reveals: reveals,
                dot: previewMode == "denied" ? nil : walkDot,
                smallDot: true,
                shade: false,
                // walkPreview creates its mist canvas only after the first 450 ms.
                showsMist: previewMode != "walk" || reduce || !reveals.isEmpty,
                accuracy: previewMode == "reduced" ? CGPoint(x: 0.52, y: 0.5) : nil
            )
            tag.padding(12)
        }
        .frame(maxWidth: .infinity)
        .frame(height: L01OnbM.previewH)
        .background(CheinColor.surface)
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .overlay(CheinRadius.continuous(CheinRadius.l).strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5))
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel(Text((previewMode == "denied"
            ? CheinCopy(zh: "地图仍在雾中", en: "The map is still under fog")
            : CheinCopy(zh: "预览：你走过的街道上，雾慢慢散开", en: "Preview: the fog slowly lifts from the streets you walk")
        ).text(lang)))
    }

    private var tag: some View {
        let ok = bodyState == "loc-allowed"
        let symbol: String
        let text: CheinCopy
        switch bodyState {
        case "loc-denied":
            symbol = "lock.fill"
            text = CheinCopy(zh: "未开启定位", en: "Location off")
        case "loc-reduced":
            symbol = "mappin"
            text = CheinCopy(zh: "大致位置 · 约 1.6 公里范围", en: "Approximate · within about 1.6 km")
        case "loc-allowed":
            symbol = "checkmark"
            text = CheinCopy(zh: "定位已开启", en: "Location on")
        default:
            symbol = "sparkles"
            text = CheinCopy(zh: "预览：边走边散的雾", en: "Preview: the fog lifts as you walk")
        }
        return HStack(spacing: 6) {
            // The HTML's filled drop pin (the same drawing as the onb-hero chip), not the needle `mappin`.
            if symbol == "mappin" { L01APin(style: .caption) } else { Image(systemName: symbol).font(.chein(.caption, weight: .semibold)) }
            L01Text(text).font(.chein(.caption, weight: .semibold))
        }
        .foregroundStyle(ok ? CheinColor.success : CheinColor.textPrimary)
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .frame(minHeight: L01OnbM.tagH)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.s))
        .background(CheinColor.ground.opacity(0.66), in: CheinRadius.continuous(CheinRadius.s))
    }

    /// walkPreview(): the dot walks a short path and the fog lifts behind it; loops while on screen.
    private func runPreview() async {
        switch previewMode {
        case "denied":
            reveals = []
        case "reduced":
            // district level: one big soft clearing, no street trail
            walkDot = CGPoint(x: 0.52, y: 0.5)
            reveals = []
            guard await l01OnbSleep(reduce ? 0 : 0.3) else { return }
            reveals = L01OnbFog.ring(fx: 0.52, fy: 0.5, rad: 60, radius: 64, instant: reduce, start: 0)
        default:
            let path = L01OnbFog.walk
            if reduce {
                // static: the walked path is already clear
                reveals = path.enumerated().map { i, p in
                    L01OnbReveal(id: i, fx: p.x, fy: p.y, r: 30 * (0.85 + 0.3 * L01OnbFog.jitter(i)), t0: .distantPast)
                }
                walkDot = path[path.count - 1]
                return
            }
            walkDot = path[0]
            guard await l01OnbSleep(0.45) else { return }
            var lap = 0
            while !Task.isCancelled {
                reveals = []
                walkDot = path[0]
                for (i, p) in path.enumerated() {
                    walkDot = p
                    if i % 2 == 0 {
                        let id = lap * 1000 + i
                        reveals.append(L01OnbReveal(id: id, fx: p.x, fy: p.y, r: 30 * (0.85 + 0.3 * L01OnbFog.jitter(id)), t0: Date(), glow: true))
                    }
                    guard await l01OnbSleep(0.08) else { return }
                }
                guard await l01OnbSleep(1.6) else { return }
                lap += 1
            }
        }
    }

    // MARK: blocks

    private var allowedStatus: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "checkmark")
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: L01OnbM.okIcon, height: L01OnbM.okIcon)
                .background(CheinColor.success, in: CheinRadius.continuous(CheinRadius.s))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                L01Text(session.locationOnce
                    ? CheinCopy(zh: "已允许 · 仅这一次", en: "Allowed · just this once")
                    : CheinCopy(zh: "已允许 · 使用 App 期间", en: "Allowed · while using the app"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(session.locationOnce
                    ? CheinCopy(zh: "下次打开城瘾时，系统会再问你一次。", en: "iOS will ask again the next time you open Chein.")
                    : CheinCopy(zh: "精确位置已开启，街道会沿着你的脚步亮起来。", en: "Precise location is on, so streets light up right along your footsteps."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.success.opacity(0.12), in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var why: some View {
        VStack(alignment: .leading, spacing: 10) {
            whyRow("mappin", CheinCopy(zh: "使用 App 期间", en: "While Using the App"), CheinCopy(zh: "推荐", en: "Recommended"), CheinCopy(zh: "点亮街道、到站盖印", en: "Light streets, stamp on arrival"), tint: true)
            whyRow("point.bottomleft.forward.to.point.topright.scurvepath", CheinCopy(zh: "始终", en: "Always"), CheinCopy(zh: "可选", en: "Optional"), CheinCopy(zh: "开启后台漫游记录时才问", en: "Asked only for background roaming"), tint: false)
            whyRow("lock.fill", CheinCopy(zh: "只用来玩", en: "Only for play"), nil, CheinCopy(zh: "不出售、不做广告", en: "Never sold, never used for ads"), tint: false)
        }
        .padding(.top, 14)
        .padding(.bottom, 18)
    }

    private func whyRow(_ symbol: String, _ title: CheinCopy, _ badge: CheinCopy?, _ detail: CheinCopy, tint: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                // The HTML's filled drop pin (the same drawing as the onb-hero chip), not the needle `mappin`.
                if symbol == "mappin" { L01APin(style: .body) } else { Image(systemName: symbol).font(.chein(.body, weight: .semibold)) }
            }
                .foregroundStyle(tint ? CheinColor.accent : CheinColor.textPrimary.opacity(0.72))
                .frame(width: L01OnbM.whyIcon, height: L01OnbM.whyIcon)
                .background(tint ? CheinColor.accent.opacity(0.18) : CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.s))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                let heading = L01Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                if let badge {
                    let tag = L01Text(badge)
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(tint ? CheinColor.accent : CheinColor.textPrimary.opacity(0.85))
                        .padding(.horizontal, CheinRadius.xs)
                        .padding(.vertical, 2)
                        .background(tint ? CheinColor.accent.opacity(0.22) : CheinColor.textPrimary.opacity(0.12), in: CheinRadius.continuous(CheinRadius.xs))
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: CheinRadius.xs) {
                            heading
                            tag
                        }
                        .fixedSize(horizontal: true, vertical: true)
                        VStack(alignment: .leading, spacing: 4) {
                            heading
                            tag
                        }
                    }
                    .frame(minHeight: 21)
                } else {
                    heading.frame(minHeight: 21)
                }
                L01Text(detail)
                    // a1 `.onb-why span`: 15 px #B3A797
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func capabilityList(yes: [CheinCopy], no: [CheinCopy]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            ForEach(yes.indices, id: \.self) { i in labelRow(true, yes[i]) }
            ForEach(no.indices, id: \.self) { i in labelRow(false, no[i]) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card)) // a1 `.onb-list`
        .padding(.top, 16)
        .padding(.bottom, 18)
    }

    private func labelRow(_ ok: Bool, _ text: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: ok ? "checkmark" : "xmark")
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(ok ? CheinColor.success : CheinColor.textPrimary.opacity(0.6))
                .frame(width: L01OnbM.liIcon, height: L01OnbM.liIcon)
                .background(ok ? CheinColor.success.opacity(0.2) : CheinColor.textPrimary.opacity(0.1), in: Circle())
                .accessibilityHidden(true)
            L01Text(text)
                .font(.chein(.subhead))
                .lineSpacing(3)
                .foregroundStyle(ok ? CheinColor.textPrimary : CheinColor.textPrimary.opacity(0.62))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(
            zh: (ok ? "可以：" : "暂时不行：") + text.zh,
            en: (ok ? "Works: " : "Not yet: ") + text.en
        ).text(lang)))
    }

    // MARK: permission flow

    private func grant(_ key: String) {
        switch key {
        case "deny":
            session.setState("onb-location", "loc-denied")
        case "precise-no":
            session.setState("onb-location", "loc-reduced")
        case "precise-once":
            // grant stays whatever was chosen on the first alert
            session.preciseOn = true
            session.autoAdvance = true
            session.setState("onb-location", "loc-allowed")
        case "once":
            session.locationOnce = true
            session.autoAdvance = true
            session.setState("onb-location", session.preciseOn ? "loc-allowed" : "loc-reduced")
        default:
            session.locationOnce = false
            session.autoAdvance = true
            session.setState("onb-location", session.preciseOn ? "loc-allowed" : "loc-reduced")
        }
    }

    /// After a real grant, move on by itself: the 4th tap is the stamp, not another 继续.
    private func maybeAdvance() {
        guard state == "loc-allowed", session.autoAdvance, session.currentID == "onb-location" else { return }
        session.autoAdvance = false
        let delay = reduce ? L01Time.allowAdvanceReduced : L01Time.allowAdvance
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak session] in
            guard let session, session.currentID == "onb-location", session.state(for: "onb-location") == "loc-allowed" else { return }
            session.open(CheinLink.to("onb-stamp"))
        }
    }
}

/// Mock iOS location alert: the one place the native alert look (blue system text) is deliberate.
fileprivate struct L01OnbSystemAlert: View {
    let precise: Bool
    @Binding var preciseOn: Bool
    let onPick: (String) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false
    @State private var toggles = 0
    @State private var picks = 0

    var body: some View {
        ZStack {
            CheinColor.ground.opacity(0.42)
                .ignoresSafeArea()
                .opacity(shown ? 1 : 0)
                .accessibilityHidden(true)
            GeometryReader { proxy in
                ViewThatFits(in: .vertical) {
                    alertCard.fixedSize(horizontal: false, vertical: true)
                        .offset(y: (proxy.safeAreaInsets.bottom - proxy.safeAreaInsets.top) / 2)
                    ScrollView { alertCard.frame(maxWidth: .infinity) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            withAnimation(reduce ? CheinMotion.glass : CheinMotion.pop) { shown = true }
        }
        .cheinHaptic(.light, trigger: toggles)
        .cheinHaptic(.light, trigger: picks)
    }

    private var alertCard: some View {
        VStack(spacing: 0) {
            L01Text(precise
                ? CheinCopy(zh: "“城瘾”想使用你的精确位置", en: "“Chein” Would Like to Use Your Precise Location")
                : CheinCopy(zh: "允许“城瘾”使用你的位置吗？", en: "Allow “Chein” to use your location?"))
                .font(.chein(.body, weight: .semibold))
                .lineSpacing(2)
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 6)
                .padding(.bottom, 6)
            L01Text(precise
                ? CheinCopy(zh: "到站打卡需要知道你已经走到了门口。仅在这次使用 App 期间有效。", en: "Checking in at a stop needs to know you've reached the door. This only applies while you're using the app this time.")
                : CheinCopy(zh: "打开城瘾时，用于点亮你走过的街道，并在你到站时盖印。", en: "While you're using Chein, your location lights up the streets you walk and stamps your passport when you reach a stop."))
                .font(.chein(.footnote))
                .lineSpacing(2)
                .tracking(lang == .en ? 0.25 : 0)
                .foregroundStyle(CheinColor.textPrimary.opacity(0.86))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)
                .padding(.bottom, 14)
            if !precise {
                map.padding(.bottom, 12)
            }
            VStack(spacing: CheinRadius.xs) {
                if precise {
                    sysButton(CheinCopy(zh: "允许一次", en: "Allow Once"), bold: false, key: "precise-once")
                    sysButton(CheinCopy(zh: "不允许", en: "Don't Allow"), bold: false, key: "precise-no")
                } else {
                    sysButton(CheinCopy(zh: "允许一次", en: "Allow Once"), bold: false, key: "once")
                    sysButton(CheinCopy(zh: "使用 App 时允许", en: "Allow While Using App"), bold: true, key: "app")
                    sysButton(CheinCopy(zh: "不允许", en: "Don't Allow"), bold: false, key: "deny")
                }
            }
        }
        .padding(EdgeInsets(top: 22, leading: CheinSpace.side, bottom: CheinSpace.side, trailing: CheinSpace.side))
        .frame(maxWidth: L01OnbM.alertW)
        .background(.regularMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .overlay(CheinRadius.continuous(CheinRadius.sheet).strokeBorder(CheinColor.textPrimary.opacity(0.18), lineWidth: 0.5))
        .shadow(color: CheinColor.ground.opacity(0.5), radius: 30, y: 20)
        .environment(\.colorScheme, .dark)
        .scaleEffect(shown || reduce ? 1 : 1.12)
        .opacity(shown ? 1 : 0)
        .padding(CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var map: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                // `.onb-sys-map`: the plain map (center / cover) under an 8 % black wash
                CheinPicture(L01Pictures.darkMap)
                CheinColor.ground.opacity(0.08)
                Circle()
                    .fill(CheinColor.accent.opacity(0.22))
                    .overlay(Circle().strokeBorder(CheinColor.accent.opacity(0.7), lineWidth: 1.5))
                    .frame(width: L01OnbM.alertArea, height: L01OnbM.alertArea)
                    .scaleEffect(preciseOn ? 0.4 : 1)
                    .opacity(preciseOn ? 0 : 1)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.54)
                Circle()
                    .fill(CheinColor.accent)
                    .frame(width: L01OnbM.alertPin, height: L01OnbM.alertPin)
                    .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: 3).padding(-1.5))
                    .opacity(preciseOn ? 1 : 0)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.54)
                Button {
                    preciseOn.toggle()
                    toggles += 1
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "location.north.fill")
                            .font(.chein(.caption, weight: .semibold))
                            .rotationEffect(.degrees(35))
                            .foregroundStyle(preciseOn ? CheinColor.accent : CheinColor.textPrimary.opacity(0.55))
                        Text((preciseOn ? CheinCopy(zh: "精确：开", en: "Precise: On") : CheinCopy(zh: "精确：关", en: "Precise: Off")).text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .contentTransition(.opacity)
                    }
                    .padding(.leading, CheinRadius.xs)
                    .padding(.trailing, 10)
                    .frame(minHeight: L01OnbM.chipH)
                    .background(.ultraThinMaterial, in: Capsule())
                    .background(CheinColor.ground.opacity(0.7), in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L01OnbPillStyle())
                .padding(.leading, CheinRadius.xs)
                .padding(.top, 1)
                .accessibilityLabel(Text(CheinCopy(zh: "精确位置", en: "Precise location").text(lang)))
                .accessibilityValue(Text((preciseOn ? CheinCopy(zh: "开", en: "On") : CheinCopy(zh: "关", en: "Off")).text(lang)))
                .accessibilityAddTraits(preciseOn ? .isSelected : [])
            }
            .animation(reduce ? nil : CheinMotion.pop, value: preciseOn)
        }
        .frame(height: L01OnbM.alertMapH)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
    }

    private func sysButton(_ title: CheinCopy, bold: Bool, key: String) -> some View {
        Button {
            picks += 1
            onPick(key)
        } label: {
            Text(title.text(lang))
                .font(.chein(.body, weight: bold ? .semibold : .regular))
                .foregroundStyle(CheinColor.accent)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.xs)
                .frame(maxWidth: .infinity, minHeight: L01OnbM.alertBtnH)
                .contentShape(Rectangle())
        }
        .buttonStyle(L01OnbAlertButtonStyle())
    }
}

fileprivate struct L01OnbAlertButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                CheinColor.secondaryFill.opacity(configuration.isPressed ? 1 : 0.9),
                in: CheinRadius.continuous(CheinRadius.card)
            )
            .background(
                CheinColor.textPrimary.opacity(configuration.isPressed ? 0.12 : 0),
                in: CheinRadius.continuous(CheinRadius.card)
            )
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

// MARK: - 3 · onb-stamp

struct OnbStampPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var reveals: [L01OnbReveal] = []
    @State private var ceremony = false
    @State private var thump = 0
    @State private var hint: CheinCopy?
    @State private var nudge = 0
    @State private var picks = 0
    @State private var chip = false
    @Environment(\.cheinLoginHost) private var loginHost
    /// Live app only: the player chose to stamp without a photo (the prototype hold-to-seal).
    @State private var skipPhoto = false
    /// Live app only: the first-stamp photo kept on this phone, shown in the passport's first slot.
    @State private var stampPhoto: Image?

    private var manual: Bool { state == "stamp-manual" }
    /// The real app (not previews or the review host) takes the first stamp with the stamp camera.
    private var photoStep: Bool {
        guard case .host = loginHost else { return false }
        return !skipPhoto
    }
    private var approx: Bool { state == "stamp-approx" }
    private var mistRadius: CGFloat {
        if state == "stamp-done" { return 52 }
        return approx ? 60 : 42
    }

    var body: some View {
        ZStack {
            Group {
                if state == "stamp-done" { done } else if photoStep { camera } else { holdScreen }
            }
            .keyframeAnimator(initialValue: CGFloat(0), trigger: thump) { content, y in
                content.offset(y: y)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(3, duration: 0.08)
                    CubicKeyframe(-1, duration: 0.08)
                    CubicKeyframe(0, duration: 0.1)
                }
            }
            if ceremony {
                L01OnbSealCeremony(
                    glyph: session.district.glyph,
                    title: CheinCopy(zh: "第一枚印", en: "First stamp"),
                    sub: ceremonySub,
                    onContact: { thump += 1 },
                    onDone: {
                        L01OnbFlow.justSealed = true
                        session.setState("onb-stamp", "stamp-done")
                    }
                )
                .zIndex(20)
            }
            if chip {
                passportChip
                    .transition(.opacity.combined(with: .scale(scale: 0.9)).combined(with: .offset(y: 6)))
                    .zIndex(30)
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .cheinHaptic(.selection, trigger: picks)
        .onAppear { startFog() }
        .task { await fogRing() }
    }

    @ViewBuilder
    private var camera: some View {
        #if os(iOS)
        L01OnbStampCamera(
            onSaved: { ceremony = true },
            onSkip: { withAnimation(reduce ? nil : CheinMotion.glass) { skipPhoto = true } }
        )
        #else
        holdScreen
        #endif
    }

    private var ceremonySub: CheinCopy {
        let d = session.district
        return manual
            ? CheinCopy(zh: "\(d.name.zh) · 起点印", en: "\(d.name.en) · starter stamp")
            : CheinCopy(zh: "\(d.name.zh) · \(d.area.zh)", en: "\(d.name.en) · \(d.area.en)")
    }

    private func startFog() {
        if state == "stamp-done" {
            loadStampPhoto()
            reveals = L01OnbFog.ring(fx: 0.5, fy: 0.3, rad: 120, radius: mistRadius, instant: true, start: 0)
            if L01OnbFlow.justSealed {
                L01OnbFlow.justSealed = false
                withAnimation(reduce ? CheinMotion.glass : CheinMotion.pop) { chip = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    withAnimation(CheinMotion.glass) { chip = false }
                }
            }
        }
    }

    private func loadStampPhoto() {
        #if os(iOS)
        guard case .host = loginHost, !skipPhoto,
              let data = OnbStampStore.standard?.load(),
              let image = UIImage(data: data) else { return }
        stampPhoto = Image(uiImage: image)
        #endif
    }

    private func fogRing() async {
        guard state != "stamp-done", !manual else { return }
        guard await l01OnbSleep(reduce ? 0 : 0.5) else { return }
        reveals += L01OnbFog.ring(fx: 0.5, fy: 0.69, rad: approx ? 70 : 46, radius: mistRadius, instant: reduce, start: 100)
    }

    private func sealed() {
        // the fog bursts open around the seal, then the shared 落印 ceremony plays
        reveals += L01OnbFog.ring(fx: 0.5, fy: 0.69, rad: 110, radius: mistRadius, instant: false, start: 300)
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduce ? 0 : 0.16)) {
            ceremony = true
        }
    }

    // MARK: hold screen

    private var holdScreen: some View {
        let d = session.district
        return ZStack {
            L01OnbWorld(reveals: reveals, dot: manual ? nil : CGPoint(x: 0.5, y: 0.69))
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                L01OnbTopBar(step: 3)
                VStack(alignment: .leading, spacing: 0) {
                    location.l01OnbRise(0)
                    // `.onb-h2`: 800 34 px / 1.18.
                    L01OnbHeadline(copy: manual
                        ? CheinCopy(zh: "从这里开始，\n盖下第一枚印", en: "Start here:\nstamp your first seal.")
                        : CheinCopy(zh: "在你站的地方，\n盖下第一枚印", en: "Where you stand,\nstamp your first seal."),
                                   size: 34, lineHeight: 1.18, tracking: 0.5)
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.bottom, 10)
                        .l01OnbRise(1)
                    L01Text(sub)
                        .font(.chein(.subhead))
                        .lineSpacing(4) // `.onb-sub`: 15 px / 1.5
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                        .l01OnbRise(2)
                }
                .padding(.horizontal, L01OnbM.heroInset)
                .padding(.top, CheinSpace.side)
                Spacer(minLength: CheinSpace.side)
                VStack(spacing: CheinSpace.side) {
                    L01OnbHoldSeal(
                        glyph: d.glyph,
                        label: CheinCopy(zh: "按住盖印：\(d.name.zh)", en: "Hold to stamp: \(d.name.en)"),
                        onDone: { sealed() },
                        onShort: {
                            hint = CheinCopy(zh: "再按久一点", en: "Hold a little longer")
                            nudge += 1
                        }
                    )
                    .id(d.id)
                    L01Text(hint ?? CheinCopy(zh: "按住 1 秒，盖下这一枚", en: "Hold for 1 second to stamp"))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.86))
                        .multilineTextAlignment(.center)
                        .frame(minHeight: 20)
                        .accessibilityHidden(true)
                        .keyframeAnimator(initialValue: CGFloat(0), trigger: nudge) { content, x in
                            content.offset(x: x)
                        } keyframes: { _ in
                            KeyframeTrack {
                                CubicKeyframe(-5, duration: 0.12)
                                CubicKeyframe(4, duration: 0.12)
                                SpringKeyframe(0, duration: 0.16)
                            }
                        }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
                .l01OnbRise(3)
            }
        }
    }

    private var sub: CheinCopy {
        switch state {
        case "stamp-manual":
            CheinCopy(zh: "这是一枚起点印，不需要定位。开启定位后，走过的街道会自己亮起来。", en: "This is a starter stamp, no location needed. Turn on location and the streets you walk will light up by themselves.")
        case "stamp-approx":
            CheinCopy(zh: "大致位置就够了：这一枚属于你所在的整个街区。", en: "Approximate is enough: this stamp covers your whole neighbourhood.")
        default:
            CheinCopy(zh: "不用走路。这一枚，属于你此刻所在的街区。", en: "No walking needed. This one belongs to the neighbourhood you're in right now.")
        }
    }

    @ViewBuilder
    private var location: some View {
        let d = session.district
        if manual {
            VStack(alignment: .leading, spacing: 0) {
                locChip(
                    CheinCopy(zh: "\(d.name.zh) · \(d.area.zh)", en: "\(d.name.en) · \(d.area.en)"),
                    CheinCopy(zh: "手动选择", en: "Chosen manually"),
                    CheinColor.textPrimary.opacity(0.6),
                    halo: false
                )
                .padding(.bottom, CheinSpace.side)
                districtChips
                    .padding(.horizontal, -L01OnbM.heroInset)
                    .padding(.bottom, 14)
            }
        } else if approx {
            locChip(
                CheinCopy(zh: "\(d.name.zh)区附近", en: "Near \(d.name.en)"),
                CheinCopy(zh: "大致位置 · 约 1.6 公里", en: "Approximate · about 1.6 km"),
                CheinColor.warning,
                halo: true
            )
            .padding(.bottom, CheinSpace.side)
        } else {
            locChip(
                CheinCopy(zh: "\(d.name.zh) · \(d.area.zh)", en: "\(d.name.en) · \(d.area.en)"),
                CheinCopy(zh: "精确定位 · ±12 米", en: "Precise · ±12 m"),
                CheinColor.success,
                halo: true
            )
            .padding(.bottom, CheinSpace.side)
        }
    }

    private var districtChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.xs) {
                ForEach(L01Fixtures.districts.indices, id: \.self) { i in
                    let on = session.districtIndex == i
                    Button {
                        guard session.districtIndex != i else { return }
                        withAnimation(CheinMotion.glass) { session.districtIndex = i }
                        picks += 1
                    } label: {
                        Text(L01Fixtures.districts[i].name.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary.opacity(0.85))
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.1), in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(L01OnbChipStyle())
                    .accessibilityAddTraits(on ? [.isSelected] : [])
                }
            }
            .padding(.horizontal, L01OnbM.heroInset)
            .padding(.vertical, 2)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "选择你现在所在的区", en: "Choose the district you're in now").text(lang)))
    }

    private func locChip(_ title: CheinCopy, _ detail: CheinCopy, _ color: Color, halo: Bool) -> some View {
        HStack(spacing: CheinRadius.xs) {
            Circle()
                .fill(color)
                .frame(width: L01OnbM.locDot, height: L01OnbM.locDot)
                .background(Circle().fill(color.opacity(halo ? 0.25 : 0)).padding(-3))
                .accessibilityHidden(true)
            L01Text(title)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(detail)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
        }
        .padding(.leading, 10)
        .padding(.trailing, 14)
        .padding(.vertical, 4)
        .frame(minHeight: 36)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
        .background(CheinColor.ground.opacity(0.62), in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .combine)
    }

    private var passportChip: some View {
        VStack {
            HStack(spacing: 6) {
                CheinRadius.continuous(4)
                    .fill(CheinColor.textPrimary)
                    .frame(width: CheinSpace.side, height: CheinSpace.side)
                L01Text(CheinCopy(zh: "漫游护照 1 枚", en: "Roam Passport · 1 stamp"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: L01OnbM.chipH)
            .background(.ultraThinMaterial, in: Capsule())
            .background(CheinColor.ground.opacity(0.82), in: Capsule())
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, CheinSpace.side)
            .padding(.top, CheinSpace.cta)
            Spacer()
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    // MARK: done: passport with 1 stamp

    private var done: some View {
        let d = session.district
        let others: [CheinCopy] = [
            CheinCopy(zh: "黄浦", en: "Huangpu"), CheinCopy(zh: "静安", en: "Jing'an"), CheinCopy(zh: "长宁", en: "Changning"),
            CheinCopy(zh: "虹口", en: "Hongkou"), CheinCopy(zh: "普陀", en: "Putuo"), CheinCopy(zh: "杨浦", en: "Yangpu"),
            CheinCopy(zh: "浦东", en: "Pudong")
        ]
        let rest = Array(others.filter { $0.zh != d.name.zh }.prefix(7))
        return ZStack(alignment: .bottom) {
            L01OnbWorld(reveals: reveals)
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: CheinSpace.side)
                L01OnbPassport(glyph: d.glyph, rest: rest, photo: stampPhoto)
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isImage)
                    .accessibilityLabel(Text(CheinCopy(
                        zh: "漫游护照：1 枚印章，\(d.name.zh)",
                        en: "Roam Passport: 1 stamp, \(d.name.en)"
                    ).text(lang)))
                    .padding(.bottom, 22)
                    .l01OnbRise(0)
                L01Text(CheinCopy(zh: "第一枚，盖好了。", en: "Your first stamp is down."))
                    .font(.cheinSerif(34, relativeTo: .largeTitle))
                    .tracking(0.5)
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 10)
                    .l01OnbRise(1)
                L01Text(CheinCopy(
                    zh: "\(d.name.zh)的雾散开了一小块。",
                    en: "A little of \(d.name.en)'s fog has lifted."
                ))
                .font(.chein(.subhead))
                .lineSpacing(4) // `.onb-sub`: 15 px / 1.5
                .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                .padding(.bottom, 22)
                .l01OnbRise(2)
                VStack(spacing: 10) {
                    L01OnbPill(title: CheinCopy(zh: "去漫游", en: "Go Roam")) {
                        // the passport now belongs to a brand-new player with 1 stamp: land on 漫游 › 漫游护照
                        session.firstPassport = true
                        session.roamTab = 1
                        session.open(CheinLink.to("roam"))
                    }
                    L01OnbPill(title: CheinCopy(zh: "保存到账号", en: "Save to account"), kind: .secondary, haptic: .light) {
                        session.open(CheinLink.to("onb-account"))
                    }
                }
                .l01OnbRise(3)
                L01Text(CheinCopy(zh: "印章先存在这台手机上。稍后注册也可以，换手机不会丢。", en: "Your stamps are saved on this phone for now. Sign up later and they'll follow you to a new phone."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 6)
                    .padding(.top, 14)
                    .l01OnbRise(4)
            }
            .padding(.horizontal, L01OnbM.pageInset)
            .padding(.bottom, CheinRadius.xs)
        }
    }
}

// MARK: - 3b · onb-stamp camera (live app)

#if os(iOS)
/// The first stamp in the real app: the mini-program stamp camera (`subpackageP3/pages/stamp-camera`) laid out by
/// `OnbStampGeometry` — dimmed ground, black 4:5 viewfinder card, ✕ top-left, 62 pt shutter, crop % while pinching.
/// The photo is cut to the frame, kept on this phone (and in Photos when the player turns that on), then the
/// prototype's 落印 ceremony plays and the passport page continues onboarding. No server call.
fileprivate struct L01OnbStampCamera: View {
    /// Saved: the page runs the seal ceremony. Skipped: the page falls back to the prototype hold-to-seal.
    let onSaved: () -> Void
    let onSkip: () -> Void
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var ratio: CGFloat = OnbStampGeometry.defaultRatio
    @State private var pinchBase: CGFloat?
    /// The viewfinder as last laid out: the shutter crops with this frame.
    @State private var lastCard: OnbStampLayout?
    @State private var fault: Fault?
    @State private var camera = false
    @State private var libraryItem: PhotosPickerItem?
    @State private var shot: OnbStampShot?
    @State private var working = false
    @State private var saving = false
    @State private var saveFailed = false
    @State private var alsoPhotos = false
    @State private var flash = 0.0
    @State private var shutterTaps = 0
    @State private var savedTick = 0
    @State private var failTick = 0

    fileprivate enum Fault: Equatable { case denied, unavailable }

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let width = proxy.size.width + insets.leading + insets.trailing
            let height = proxy.size.height + insets.top + insets.bottom
            if let card = OnbStampGeometry.layout(width: width, height: height, statusBarHeight: insets.top, frameRatio: ratio) {
                content(card)
                    .frame(width: width, height: height, alignment: .topLeading)
                    .offset(x: -insets.leading, y: -insets.top)
                    .onAppear { lastCard = card }
                    .onChange(of: card) { _, next in lastCard = next }
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .fullScreenCover(isPresented: $camera) {
            OnbStampCameraPicker { image in
                camera = false
                if let image { took(image) }
            }
            .ignoresSafeArea()
        }
        .onChange(of: libraryItem) { _, item in
            guard let item else { return }
            Task { @MainActor in
                let data = try? await item.loadTransferable(type: Data.self)
                libraryItem = nil
                if let data, let image = UIImage(data: data) { took(image) }
                else { session.toast(CheinCopy(zh: "读取照片失败，请重拍", en: "Couldn't read the photo. Try again.")) }
            }
        }
        .cheinHaptic(.medium, trigger: shutterTaps)
        .cheinHaptic(.success, trigger: savedTick)
        .cheinHaptic(.error, trigger: failTick)
    }

    // MARK: layout

    private func content(_ card: OnbStampLayout) -> some View {
        ZStack(alignment: .topLeading) {
            // `.sc-dim`: rgba(0,0,0,.62) over the ground
            Color.black.opacity(0.62)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            viewfinder(card)
                .frame(width: card.screenW, height: card.screenH)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .shadow(color: .black.opacity(0.7), radius: OnbStampGeometry.cardShadowBlur / 2, y: OnbStampGeometry.cardShadowY)
                .offset(x: card.screenL, y: card.screenT)
            closeButton
                .offset(x: card.backL, y: card.backT)
            if shot == nil, fault == nil {
                shutter(card.shutterS)
                    .offset(x: card.shutterL, y: card.shutterT)
            }
            below
                .frame(width: card.reviewW)
                .offset(x: card.reviewL, y: card.reviewT)
        }
    }

    @ViewBuilder
    private func viewfinder(_ card: OnbStampLayout) -> some View {
        ZStack {
            Color.black
            if let shot {
                Color.clear.overlay {
                    Image(uiImage: shot.image).resizable().aspectRatio(contentMode: .fill)
                }
                .clipped()
                .accessibilityLabel(Text(CheinCopy(zh: "第一枚印的照片", en: "Your first stamp photo").text(lang)))
            } else if let fault {
                faultCard(fault)
            } else {
                VStack(spacing: CheinRadius.xs) {
                    L01Text(CheinCopy(zh: "邮票比例 4 : 5 · 双指缩放", en: "Stamp ratio 4 : 5 · Pinch to zoom"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                        .padding(.top, CheinRadius.s)
                    Spacer(minLength: 0)
                }
                // `cropScaleLabel`: the real crop width while pinching, no frame drawn on the picture
                Text(verbatim: "\(card.cropPercent)%")
                    .font(.chein(.title3, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.9))
                    .accessibilityLabel(Text(CheinCopy(zh: "裁切 \(card.cropPercent)%", en: "Crop \(card.cropPercent)%").text(lang)))
            }
            CheinColor.primaryFill
                .opacity(flash)
                .allowsHitTesting(false)
            if saveFailed {
                saveBanner
            }
        }
        .contentShape(Rectangle())
        .gesture(
            MagnifyGesture()
                .onChanged { value in
                    guard shot == nil, fault == nil else { return }
                    let base = pinchBase ?? ratio
                    if pinchBase == nil { pinchBase = base }
                    ratio = OnbStampGeometry.pinched(base, scale: value.magnification)
                }
                .onEnded { _ in pinchBase = nil }
        )
    }

    private func faultCard(_ fault: Fault) -> some View {
        VStack(spacing: CheinRadius.s) {
            L01Text(fault == .denied
                ? CheinCopy(zh: "相机没有打开", en: "Camera didn’t open")
                : CheinCopy(zh: "相机没能启动", en: "The camera didn't start"))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
            if fault == .denied {
                L01Text(CheinCopy(zh: "需要相机权限才能拍邮票", en: "Camera permission is needed to capture stamps"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                L01OnbPill(title: CheinCopy(zh: "去设置里开启", en: "Turn on in Settings"), height: CheinSpace.hit, haptic: .light) {
                    OnbStampCameraAccess.openSettings()
                    self.fault = nil
                }
            }
            PhotosPicker(selection: $libraryItem, matching: .images) {
                L01Text(CheinCopy(zh: "从相册选一张", en: "Choose from Photos"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                    .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                    .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
            }
            .buttonStyle(.plain)
        }
        .padding(CheinSpace.titleToContent)
    }

    private var saveBanner: some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: 2) {
                L01Text(CheinCopy(zh: "保存失败", en: "Couldn't save"))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.destructive)
                L01Text(CheinCopy(zh: "照片还在，再试一次", en: "Your photo is still here. Try again."))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            L01OnbPill(title: CheinCopy(zh: "重试", en: "Retry"), kind: .secondary, height: CheinSpace.hit, haptic: .light) { save() }
                .fixedSize()
        }
        .padding(CheinRadius.s)
        .background(Color.black.opacity(0.75), in: CheinRadius.continuous(CheinRadius.s))
        .padding(CheinRadius.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .transition(.opacity)
    }

    /// `.sc-x`: 32 pt half-black circle, 44 pt hit area.
    private var closeButton: some View {
        Button {
            session.back()
        } label: {
            Image(systemName: "xmark")
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 32, height: 32)
                .background(Color.black.opacity(0.5), in: Circle())
                .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                .contentShape(Rectangle())
                .offset(x: -6, y: -6)
        }
        .buttonStyle(.plain)
        .disabled(saving)
        .accessibilityLabel(Text(CheinCopy(zh: "关闭取景框", en: "Close viewfinder").text(lang)))
    }

    /// `.sc-shutter`: white circle with a 4 pt 45 % white rim, shadow 0 6 18 rgba(0,0,0,.5).
    private func shutter(_ side: CGFloat) -> some View {
        Button {
            shoot()
        } label: {
            Circle()
                .fill(CheinColor.primaryFill)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.45), lineWidth: 4))
                .frame(width: side, height: side)
                .shadow(color: .black.opacity(0.5), radius: 9, y: 6)
        }
        .buttonStyle(L01OnbPillStyle())
        .disabled(working)
        .accessibilityLabel(Text(CheinCopy(zh: "拍照", en: "Take photo").text(lang)))
    }

    /// Under the card: skip while framing, retake / save and the Photos switch after the shot.
    @ViewBuilder
    private var below: some View {
        if shot != nil {
            VStack(spacing: CheinRadius.s) {
                HStack(spacing: CheinRadius.s) {
                    L01OnbPill(title: CheinCopy(zh: "重拍", en: "Retake"), kind: .secondary, haptic: .selection) {
                        guard !saving else { return }
                        withAnimation(reduce ? nil : CheinMotion.glass) {
                            shot = nil
                            saveFailed = false
                        }
                    }
                    .disabled(saving)
                    L01OnbPill(
                        title: saving ? CheinCopy(zh: "存入中…", en: "Saving…") : CheinCopy(zh: "存到这台手机", en: "Save on this phone"),
                        busy: saving
                    ) { save() }
                }
                Toggle(isOn: $alsoPhotos) {
                    L01Text(CheinCopy(zh: "同时存到系统相册", en: "Also save to Photos"))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.86))
                }
                .toggleStyle(CheinToggleStyle())
                .disabled(saving)
                .padding(.horizontal, CheinRadius.xs)
                L01Text(CheinCopy(zh: "照片只存在这台手机上，不会上传。", en: "The photo stays on this phone. Nothing is uploaded."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .transition(.opacity)
        } else {
            L01OnbPill(title: CheinCopy(zh: "先不拍，直接盖印", en: "Skip the photo and stamp"), kind: .ghost, haptic: .light) {
                onSkip()
            }
            .transition(.opacity)
        }
    }

    // MARK: actions

    private func shoot() {
        guard !working else { return }
        shutterTaps += 1
        switch OnbStampCameraAccess.current {
        case .allowed: camera = true
        case .denied: fault = .denied
        case .unavailable: fault = .unavailable
        }
    }

    /// Cut the photo with the frame the player saw when they pressed the shutter.
    private func took(_ image: UIImage) {
        guard !working else { return }
        working = true
        let frame = lastCard
        Task { @MainActor in
            defer { working = false }
            await Task.yield()
            guard let card = frame,
                  let stamp = OnbStampRender.stamp(from: image, layout: card) else {
                failTick += 1
                session.toast(CheinCopy(zh: "取景框裁切失败，请重拍", en: "Couldn't crop to the frame. Retake it."))
                return
            }
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) { flash = 0.95 }
            withAnimation(reduce ? nil : CheinMotion.glass.speed(0.55)) { flash = 0 }
            withAnimation(reduce ? nil : CheinMotion.glass) {
                fault = nil
                saveFailed = false
                shot = stamp
            }
        }
    }

    /// Keep it on the phone first; Photos only when switched on (add-only access, asked here).
    private func save() {
        guard let shot, !saving else { return }
        saving = true
        withAnimation(reduce ? nil : CheinMotion.glass) { saveFailed = false }
        let addToPhotos = alsoPhotos
        Task { @MainActor in
            do {
                guard let store = OnbStampStore.standard else { throw CocoaError(.fileNoSuchFile) }
                try store.save(shot.jpeg)
            } catch {
                saving = false
                failTick += 1
                withAnimation(reduce ? nil : CheinMotion.glass) { saveFailed = true }
                return
            }
            if addToPhotos {
                switch await OnbStampPhotos.add(shot.jpeg) {
                case .saved:
                    session.toast(CheinCopy(zh: "已存到相册", en: "Saved to Photos"))
                case .denied:
                    session.toast(CheinCopy(zh: "没有相册权限，照片仍保留在本机", en: "No access to Photos. The photo is still on this phone."))
                case .failed:
                    session.toast(CheinCopy(zh: "保存到相册失败，照片仍保留在本机", en: "Couldn't save to Photos. The photo is still on this phone."))
                }
            }
            saving = false
            savedTick += 1
            onSaved()
        }
    }
}
#endif

fileprivate struct L01OnbChipStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduce || !configuration.isPressed ? 1 : 0.95)
            .animation(reduce ? nil : CheinMotion.pop, value: configuration.isPressed)
    }
}

/// `.onb-pass`: cream passport card, 4-column slots, the new stamp lands with an overshoot.
fileprivate struct L01OnbPassport: View {
    let glyph: String
    let rest: [CheinCopy]
    var photo: Image? = nil
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var landed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                L01Text(CheinCopy(zh: "漫游护照", en: "Roam Passport"))
                    .font(.chein(.body, weight: .heavy))
                    .tracking(2)
                Spacer(minLength: CheinRadius.xs)
                Text("SHANGHAI · No.0001")
                    .font(.chein(.caption, weight: .semibold))
                    .tracking(1)
                    .foregroundStyle(CheinColor.primaryText.opacity(0.62))
            }
            .foregroundStyle(CheinColor.primaryText.opacity(0.86))
            .padding(.bottom, 12)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 4), spacing: CheinRadius.xs) {
                firstStamp
                    .rotationEffect(.degrees(landed || reduce ? -4 : -14))
                    .scaleEffect(landed || reduce ? 1 : 1.7)
                    .opacity(landed ? 1 : 0)
                    .frame(maxWidth: .infinity)
                    .aspectRatio(1, contentMode: .fit)
                    .zIndex(1)
                ForEach(rest, id: \.zh) { name in
                    CheinRadius.continuous(CheinRadius.s)
                        .strokeBorder(CheinColor.primaryText.opacity(0.24), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        .aspectRatio(1, contentMode: .fit)
                        .overlay(
                            Text(name.text(lang))
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText.opacity(0.5))
                                .multilineTextAlignment(.center)
                                .minimumScaleFactor(0.8)
                                .padding(2)
                        )
                }
            }
            HStack {
                L01Text(CheinCopy(zh: "1 枚印章", en: "1 stamp"))
                Spacer(minLength: CheinRadius.xs)
                L01Text(CheinCopy(zh: "上海 1 / 16 区", en: "Shanghai 1 / 16 districts"))
                    .multilineTextAlignment(.trailing)
            }
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.primaryText.opacity(0.72))
            .padding(.top, 12)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, 14)
        .background(L01OnbPaper(radius: CheinRadius.card))
        .shadow(color: CheinColor.ground.opacity(0.5), radius: 25, y: 18)
        .rotationEffect(.degrees(-1.2))
        .onAppear {
            withAnimation(reduce ? CheinMotion.glass.delay(0.15) : CheinMotion.pop.delay(0.15)) { landed = true }
        }
    }

    @ViewBuilder
    private var firstStamp: some View {
        if let photo {
            let shape = l01OnbInkShape(L01OnbM.passInk * 0.21)
            photo
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: L01OnbM.passInk - 6, height: L01OnbM.passInk - 6)
                .clipShape(shape)
                .overlay(shape.strokeBorder(CheinPaper.seal, lineWidth: 3))
                .frame(width: L01OnbM.passInk, height: L01OnbM.passInk)
                .accessibilityHidden(true)
        } else {
            L01OnbInk(glyph: glyph, size: L01OnbM.passInk)
        }
    }
}

/// `.onb-hold`: 176 pt press-and-hold seal. The red ring fills in 0.9 s and the dashed ghost inks in;
/// early release springs the ring back and nudges the hint. VoiceOver activates it directly.
fileprivate struct L01OnbHoldSeal: View {
    let glyph: String
    let label: CheinCopy
    let onDone: () -> Void
    let onShort: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var scenePhase
    @GestureState private var pressing = false
    @State private var start: Date?
    @State private var rest: CGFloat = 0
    @State private var done = false
    @State private var pressTick = 0
    @State private var doneTick = 0
    @State private var waiter: Task<Void, Never>?

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { timeline in
            face(progress(at: timeline.date))
        }
        .frame(width: L01OnbM.hold, height: L01OnbM.hold)
        .scaleEffect(start != nil && !reduce ? 0.94 : 1)
        .animation(reduce ? nil : CheinMotion.pop, value: start != nil)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($pressing) { _, active, _ in active = true }
                .onEnded { _ in end() }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityAction { finish() }
        .cheinHaptic(.light, trigger: pressTick)
        .cheinHaptic(.success, trigger: doneTick)
        // GestureState also resets when the system skips onEnded.
        .onChange(of: pressing) { _, active in
            if active { begin() } else { cancelHold() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { cancelHold() }
        }
        .onDisappear { cancelHold() }
    }

    private func progress(at now: Date) -> CGFloat {
        if done { return 1 }
        guard let start else { return rest }
        return min(1, CGFloat(now.timeIntervalSince(start) / L01Time.stampHold))
    }

    private func face(_ p: CGFloat) -> some View {
        let ghost = l01OnbInkShape(18)
        return ZStack {
            Circle()
                .stroke(CheinColor.textPrimary.opacity(0.16), lineWidth: 3)
                .padding(5)
            Circle()
                .trim(from: 0, to: p)
                .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(5)
            Circle()
                .fill(.ultraThinMaterial)
                .overlay(Circle().fill(CheinColor.primaryFill.opacity(0.1)))
                .overlay(Circle().strokeBorder(CheinColor.primaryFill.opacity(0.35), lineWidth: 1.5))
                .padding(L01OnbM.holdFace)
            ZStack {
                ghost.fill(CheinPaper.seal.opacity(0.85 * Double(p)))
                ghost.stroke(CheinColor.textPrimary.opacity(0.75), style: StrokeStyle(lineWidth: 2.5, dash: [6, 4]))
                    .padding(1.25)
                Text(glyph)
                    .font(.cheinSeal(size: 34)) // the kit's seal face, as the HTML's heavy serif
                    .foregroundStyle(CheinColor.primaryFill.opacity(0.82))
                    .scaleEffect(1.25)
            }
            .frame(width: L01OnbM.ghost, height: L01OnbM.ghost)
        }
    }

    private func cancelHold() {
        guard start != nil else { return }
        waiter?.cancel()
        waiter = nil
        start = nil
        rest = 0
    }

    private func begin() {
        guard scenePhase == .active, !done, start == nil else { return }
        start = Date()
        pressTick += 1
        waiter?.cancel()
        waiter = Task { @MainActor in
            guard await l01OnbSleep(L01Time.stampHold) else { return }
            guard !Task.isCancelled, pressing, start != nil else { return }
            finish()
        }
    }

    private func end() {
        guard !done, let began = start else { return }
        waiter?.cancel()
        waiter = nil
        let held = min(1, CGFloat(Date().timeIntervalSince(began) / L01Time.stampHold))
        if held >= 1 {
            finish()
            return
        }
        rest = held
        start = nil
        if held > 0.04 { onShort() }
        // the ring springs back
        withAnimation(reduce ? CheinMotion.glass : CheinMotion.swipeBackCancel) { rest = 0 }
    }

    private func finish() {
        guard scenePhase == .active, !done else { return }
        waiter?.cancel()
        waiter = nil
        done = true
        start = nil
        rest = 1
        doneTick += 1
        onDone()
    }
}

// MARK: 落印 ceremony (P.seal)

fileprivate struct L01OnbSealFrame {
    var scale: CGFloat = 1.4
    var angle: Double = -8
    var x: CGFloat = 0
    var y: CGFloat = 0
    var opacity: Double = 0
}

fileprivate struct L01OnbBleed {
    var scale: CGFloat = 0.6
    var opacity: Double = 0
}

/// The inked seal face: red block, glyph, 城瘾 label.
fileprivate struct L01OnbSealFace: View {
    let glyph: String

    var body: some View {
        let ink = l01OnbInkShape(22)
        return ZStack {
            ink.fill(CheinPaper.seal)
                .overlay(ink.stroke(CheinColor.primaryText.opacity(0.3), lineWidth: 8).blur(radius: 8).clipShape(ink))
                .padding(5)
            Text(glyph)
                .font(.cheinSeal(size: 34)) // the kit's seal face, as the HTML's heavy serif
                .foregroundStyle(CheinColor.primaryFill)
                .scaleEffect(1.8)
                .offset(y: -6)
            VStack {
                Spacer()
                Text("城瘾")
                    .font(.chein(.caption, weight: .bold))
                    .tracking(2.4)
                    .foregroundStyle(CheinColor.primaryFill.opacity(0.9))
                    .padding(.bottom, 12)
            }
        }
        .frame(width: L01OnbM.seal, height: L01OnbM.seal)
    }
}

fileprivate struct L01OnbSealPaper: View {
    var body: some View {
        L01OnbPaper(radius: CheinRadius.l)
            .padding(-26)
            .rotationEffect(.degrees(-3))
            .shadow(color: CheinColor.ground.opacity(0.45), radius: 25, y: 18)
    }
}

fileprivate struct L01OnbSealBleed: View {
    var body: some View {
        Circle()
            .fill(RadialGradient(
                colors: [CheinPaper.seal.opacity(0.13), CheinPaper.seal.opacity(0)],
                center: .center,
                startRadius: 0,
                endRadius: L01OnbM.seal * 0.6
            ))
            .padding(-10)
    }
}

/// Drop (1.4 → 0.96 → 1, 320 ms) · ink bleed + screen thump + heavy haptic at contact · hold ·
/// arc flight to the passport (620 ms). Reduce Motion: a crossfade.
fileprivate struct L01OnbSealCeremony: View {
    let glyph: String
    let title: CheinCopy
    let sub: CheinCopy
    let onContact: () -> Void
    let onDone: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var go = false
    @State private var on = false
    @State private var heavy = 0
    @State private var fadeOut = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(CheinColor.ground.opacity(0.62))
                    .opacity(on ? 1 : 0)
                seal(dx: geo.size.width / 2 - 40, dy: 80 - geo.size.height * 0.46)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.46)
                VStack(spacing: 2) {
                    L01Text(title)
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(sub)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinSpace.side)
                .opacity(on ? 1 : 0)
                .offset(y: on || reduce ? 0 : 8)
                .position(x: geo.size.width / 2, y: geo.size.height * 0.46 + 120 + CheinSpace.side)
            }
            .opacity(fadeOut ? 0 : 1)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityLabel(Text("\(title.text(lang))，\(sub.text(lang))"))
        .cheinHaptic(.heavy, trigger: heavy)
        .task { await run() }
    }

    @ViewBuilder
    private func seal(dx: CGFloat, dy: CGFloat) -> some View {
        if reduce {
            ZStack {
                L01OnbSealPaper()
                L01OnbSealFace(glyph: glyph)
            }
            .rotationEffect(.degrees(-2))
            .opacity(go ? 1 : 0)
        } else {
            ZStack {
                L01OnbSealPaper()
                    .keyframeAnimator(initialValue: 0.0, trigger: go) { content, v in
                        content.opacity(v)
                    } keyframes: { _ in
                        KeyframeTrack {
                            LinearKeyframe(1, duration: 0.18)
                            LinearKeyframe(1, duration: 1.07)
                            LinearKeyframe(0, duration: 0.2)
                        }
                    }
                L01OnbSealBleed()
                    .keyframeAnimator(initialValue: L01OnbBleed(), trigger: go) { content, b in
                        content.scaleEffect(b.scale).opacity(b.opacity)
                    } keyframes: { _ in
                        KeyframeTrack(\.opacity) {
                            LinearKeyframe(0, duration: 0.3)
                            LinearKeyframe(0.9, duration: 0.01)
                            CubicKeyframe(0, duration: 0.7)
                        }
                        KeyframeTrack(\.scale) {
                            LinearKeyframe(0.6, duration: 0.3)
                            LinearKeyframe(0.7, duration: 0.01)
                            CubicKeyframe(1.6, duration: 0.7)
                        }
                    }
                L01OnbSealFace(glyph: glyph)
            }
            .frame(width: L01OnbM.seal, height: L01OnbM.seal)
            .keyframeAnimator(initialValue: L01OnbSealFrame(), trigger: go) { content, f in
                content
                    .scaleEffect(f.scale)
                    .rotationEffect(.degrees(f.angle))
                    .offset(x: f.x, y: f.y)
                    .opacity(f.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    LinearKeyframe(1.4, duration: 0.026)
                    CubicKeyframe(0.96, duration: 0.2)
                    CubicKeyframe(1, duration: 0.094)
                    LinearKeyframe(1, duration: 0.93)
                    CubicKeyframe(0.62, duration: 0.28)
                    CubicKeyframe(0.16, duration: 0.34)
                }
                KeyframeTrack(\.angle) {
                    LinearKeyframe(-8, duration: 0.026)
                    CubicKeyframe(-2, duration: 0.2)
                    LinearKeyframe(-2, duration: 1.024)
                    CubicKeyframe(6, duration: 0.28)
                    CubicKeyframe(14, duration: 0.34)
                }
                KeyframeTrack(\.x) {
                    LinearKeyframe(0, duration: 1.25)
                    CubicKeyframe(dx * 0.35, duration: 0.28)
                    CubicKeyframe(dx, duration: 0.34)
                }
                KeyframeTrack(\.y) {
                    LinearKeyframe(0, duration: 1.25)
                    CubicKeyframe(dy * 0.15 - 90, duration: 0.28)
                    CubicKeyframe(dy, duration: 0.34)
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(1, duration: 0.026)
                    LinearKeyframe(1, duration: 1.5)
                    LinearKeyframe(0.9, duration: 0.344)
                }
            }
        }
    }

    private func run() async {
        guard await l01OnbSleep(0.01) else { return }
        if reduce {
            withAnimation(CheinMotion.glass) {
                go = true
                on = true
            }
            guard await l01OnbSleep(1.1) else { return }
            withAnimation(CheinMotion.glass) { fadeOut = true }
            guard await l01OnbSleep(0.26) else { return }
            onDone()
            return
        }
        go = true
        withAnimation(CheinMotion.glass) { on = true }
        guard await l01OnbSleep(0.3) else { return }
        onContact()
        guard await l01OnbSleep(0.12) else { return }
        heavy += 1   // seal contact: CheinHaptic.heavy
        guard await l01OnbSleep(0.83) else { return }
        withAnimation(CheinMotion.glass) { on = false }
        guard await l01OnbSleep(0.62) else { return }
        onDone()
    }
}

// MARK: - 4 · onb-account (deferred login)

struct OnbAccountPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private var key: String {
        state == "normal" ? "save" : String(state.replacingOccurrences(of: "acct-", with: ""))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    CheinBackButton { session.back() }
                    Spacer()
                }
                .padding(.horizontal, 10)
                VStack(alignment: .leading, spacing: 0) {
                    L01Text(CheinCopy(zh: "保存你的印章", en: "Save your stamps"))
                        .font(.cheinSerif(34, relativeTo: .largeTitle))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 6)
                        .padding(.bottom, 12)
                    L01Text(CheinCopy(zh: "登录后存进账号，换手机不丢。", en: "Sign in to keep them on any phone."))
                        .font(.chein(.body))
                        .lineSpacing(4) // a1 `.onb-sub`: 17 px, #D8CFC2
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.86))
                    VStack(spacing: 10) {
                        L01OnbPill(title: CheinCopy(zh: "登录并保存", en: "Sign in and save")) { open("save") }
                        L01OnbPill(title: CheinCopy(zh: "以后再说", en: "Not now"), kind: .secondary, haptic: .light) { session.back() }
                    }
                    .padding(.top, 20)
                }
                .padding(.horizontal, L01OnbM.pageInset)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background { CheinAmbientGround() }
        .accessibilityHidden(session.sheet != nil)
        .task {
            // A deep link may have already presented the card during boot. Respect an early dismissal.
            guard session.sheet == nil else { return }
            guard await l01OnbSleep(L01Time.statusHold) else { return }
            guard session.currentID == "onb-account", session.sheet == nil else { return }
            open(key)
        }
    }

    private func open(_ k: String) {
        let next = L01Sheet.account(k)
        if session.sheet == next { return }
        if session.sheet != nil { session.closeSheets() }
        session.presentSheet(next)
    }
}

/// P.requireAccount: the Revolut-style "保存你的印章" card. Apple / WeChat sign in after a short busy beat
/// and resume the action that asked; phone number goes to the full login page.
struct AccountSheet: View {
    let trigger: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l01Dismiss) private var l01Dismiss
    @State private var busy: String?
    @State private var opened = 0
    @State private var signedTick = 0

    // zz-seal.js seeds the review player with 12 stamps. The first-stamp flow starts at one.
    private var badge: CheinCopy {
        if session.stack.contains("onb-stamp") || session.firstPassport {
            return CheinCopy(zh: "这台手机上有 1 枚印章\n还没有备份", en: "1 stamp on this phone\nNot backed up yet")
        }
        return CheinCopy(zh: "这台手机上有 12 枚印章\n还没有备份", en: "12 stamps on this phone\nNot backed up yet")
    }

    private var actionName: CheinCopy {
        switch trigger {
        case "post": CheinCopy(zh: "发布帖文", en: "publish your post")
        case "buy": CheinCopy(zh: "购买门票", en: "buy your tickets")
        default: CheinCopy(zh: "保存印章", en: "save your stamps")
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                // direction A: the 朱砂 seal (`--seal` #B8281F, on-seal ink, serif glyph)
                l01OnbInkShape(10)
                    .fill(CheinPalette.player.seal)
                    .padding(3)
                    .frame(width: L01OnbM.badgeInk, height: L01OnbM.badgeInk)
                    .overlay {
                        Text(session.district.glyph)
                            .font(.cheinSeal(size: 24))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    .rotationEffect(.degrees(-6))
                    .accessibilityHidden(true)
                L01Text(badge)
                    .font(.chein(.footnote, weight: .semibold))
                    .lineSpacing(2)
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                    .multilineTextAlignment(.leading)
            }
            .accessibilityElement(children: .combine)
            .padding(.bottom, 12)
            L01Text(CheinCopy(zh: "保存你的印章", en: "Save your stamps"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 4)
                .frame(minHeight: 25)
                .padding(.bottom, CheinRadius.xs)
            L01Text(CheinCopy(
                zh: "登录后接着\(actionName.zh)，印章存进账号。",
                en: "Sign in to \(actionName.en); your stamps move to your account."
            ))
            .font(.chein(.subhead))
            .tracking(0.55)
            .lineSpacing(3.5)
            .padding(.vertical, 2)
            .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 6)
            .padding(.bottom, CheinRadius.xs)
            // `.legal-pin` sits above the actions (prototype onboarding.js requireAccount), links open 用户协议 / 隐私政策.
            Text(CheinLegalLine.underliningLinks((try? AttributedString(markdown: CheinCopy(
                zh: "继续即表示同意城瘾的 [用户协议](chein-legal://terms) 和 [隐私政策](chein-legal://privacy)",
                en: "By continuing you agree to Chein's [Terms of Service](chein-legal://terms) and [Privacy Policy](chein-legal://privacy)"
            ).text(lang))) ?? AttributedString("")))
                .font(.chein(.caption))
                .lineSpacing(3)
                .foregroundStyle(CheinColor.textSecondary)
                .tint(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 4)
                .padding(.bottom, 14)
                .environment(\.openURL, OpenURLAction { _ in
                    close()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak session] in
                        session?.open(CheinLink.to("legal"))
                    }
                    return .handled
                })
            VStack(spacing: 10) {
                L01OnbPill(title: CheinCopy(zh: "通过 Apple 继续", en: "Continue with Apple"), kind: .apple, icon: "apple.logo", busy: busy == "apple", height: L01OnbM.sheetPill, haptic: .light) {
                    sign("apple")
                }
                L01OnbPill(title: CheinCopy(zh: "微信登录", en: "Sign in with WeChat"), kind: .sheetSecondary, busy: busy == "wechat", height: L01OnbM.sheetPill, haptic: .light) {
                    sign("wechat")
                }
                L01OnbPill(title: CheinCopy(zh: "手机号登录", en: "Sign in with phone number"), kind: .sheetSecondary, height: L01OnbM.sheetPill, haptic: .light) {
                    close()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak session] in
                        session?.open(CheinLink.to("login"))
                    }
                }
                L01OnbPill(title: CheinCopy(zh: "以后再说", en: "Not now"), kind: .ghost, height: L01OnbM.sheetPill, haptic: .light) {
                    close()
                }
            }
            .disabled(busy != nil)
            .padding(.top, CheinRadius.xs)
        }
        .frame(maxWidth: .infinity)
        .onAppear { opened += 1 }
        .cheinHaptic(.light, trigger: opened)
        .cheinHaptic(.success, trigger: signedTick)
    }

    private func close() {
        l01Dismiss()
        session.dismissSheet()
    }

    private func sign(_ provider: String) {
        guard busy == nil else { return }
        busy = provider
        let login = provider == "apple"
            ? CheinCopy(zh: "已通过 Apple 登录 · 印章已保存", en: "Signed in with Apple · stamps saved")
            : CheinCopy(zh: "已通过微信登录 · 印章已保存", en: "Signed in with WeChat · stamps saved")
        let pending = followUp
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak session] in
            signedTick += 1
            close()
            session?.toast(login)
            // resumePending(): the action that asked for an account carries on
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak session] in
                session?.toast(pending)
            }
        }
    }

    private var followUp: CheinCopy {
        switch trigger {
        case "post": CheinCopy(zh: "帖文已发布", en: "Post published")
        case "buy": CheinCopy(zh: "已进入下单", en: "On to checkout")
        default: CheinCopy(zh: "印章已保存到账号", en: "Stamps saved to your account")
        }
    }
}
