import SwiftUI

// cloud-1209 gameplay pieces · the opening of a theme run, in three beats (prototype `design/prototype-web`):
//   1. boot line: a white hairline draws across the dark, then opens into a warm light that lifts away;
//   2. cloud descent: the camera falls through clouds onto the route map (`vmap.js:160-200` vmOpening,
//      `games.css:379-388` `.m3cloud`, `:218-219` `.op2__black`);
//   3. chapter cube: a cube spins in and lands on the chapter number (`world.css:163-181` `.cube`).
// Only transform and opacity move. Reduce Motion: each beat is a short cross-fade. No sound, no particles, no glow.

/// Shared timing of the opening (prototype values, seconds).
enum CYGameplayOpeningTiming {
    /// Boot line: the hairline draws in, holds, opens, and the warm light lifts away.
    static let lineDraw: Double = 0.7
    static let lineHold: Double = 0.25
    static let lineOpen: Double = 0.9
    static let glowLift: Double = 0.8
    /// `.op2__black` fade (`games.css:626` shortens it to 1.2 s) and `.m3cloud` (3.2 s, cubic .4,0,.3,1, to scale 2.6).
    static let blackFade: Double = 1.2
    static let cloudFall: Double = 3.2
    static let cloudScale: CGFloat = 2.6
    /// Where the spiral starts turning from (degrees); the camera unwinds to north-up as it lands.
    static let spiralStart: Double = -50
    /// The camera: overview → close (`vmap.js` SP 2400 ms, the spiral turns −1.1π while it descends).
    static let descent: Double = 2.4
    static let routeDraw: Double = CYMotion.Duration.routeDraw
    /// `cubeSpin` 1.6 s (the pose is reached at 75 %), `cubeOut` .6 s ease-in, caption `fadeIn .8s .7s`.
    static let cubeSpin: Double = 1.2
    static let cubeFadeIn: Double = 0.4
    static let cubeHold: Double = 1.2
    static let cubeOut: Double = 0.6
    static let captionDelay: Double = 0.7
    static let captionFade: Double = 0.8
    /// Reduce Motion: one cross-fade per beat.
    static let reducedFade: Double = CYMotion.Duration.quick
    static let reducedHold: Double = 0.9
}

private extension Task where Success == Never, Failure == Never {
    static func cySleep(_ seconds: Double) async {
        guard seconds > 0 else { return }
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}

// MARK: - 1 · Boot line

/// The first frame of a run: a white hairline draws across the dark, opens into a warm light, and the light lifts
/// away to show what is underneath. Put it in an overlay above the play page; it calls `onFinished` once.
struct CYGameplayBootLine: View {
    var onFinished: () -> Void = {}
    @QuestifyReduceMotion private var reduceMotion
    /// 0 dark · 1 line drawn · 2 opened into the warm light · 3 lifted away.
    @State private var phase = 0

    /// The warm star colour of the prototype's star field (`world.js:107` warm [255, 228, 196]).
    private static let warm = CYRGB(hex: 0xFFE4C4)

    var body: some View {
        GeometryReader { geo in
            let tall = max(geo.size.height, 1)
            ZStack {
                Color.black
                    .opacity(phase >= 2 ? 0 : 1)
                // The warm light: a soft band that grows out of the line to the full height, then fades.
                LinearGradient(
                    stops: [
                        .init(color: Self.warm.swiftUIColor.opacity(0), location: 0),
                        .init(color: Self.warm.swiftUIColor.opacity(0.85), location: 0.5),
                        .init(color: Self.warm.swiftUIColor.opacity(0), location: 1)
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: tall)
                .scaleEffect(x: 1, y: phase >= 2 ? 1 : 0.004, anchor: .center)
                .opacity(phase == 2 ? 1 : 0)
                // The hairline.
                Rectangle()
                    .fill(Color.white)
                    .frame(height: 1)
                    .scaleEffect(x: phase >= 1 ? 1 : 0, y: 1, anchor: .center)
                    .opacity(phase >= 2 ? 0 : 1)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .opacity(phase >= 3 ? 0 : 1)
        .allowsHitTesting(phase < 3)
        .accessibilityHidden(true)
        .task { await run() }
    }

    private func run() async {
        let t = CYGameplayOpeningTiming.self
        if reduceMotion {
            phase = 1
            await Task.cySleep(t.reducedHold)
            withAnimation(.easeInOut(duration: t.reducedFade)) { phase = 3 }
            await Task.cySleep(t.reducedFade)
            onFinished()
            return
        }
        withAnimation(.timingCurve(0.65, 0, 0.35, 1, duration: t.lineDraw)) { phase = 1 }
        await Task.cySleep(t.lineDraw + t.lineHold)
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: t.lineOpen)) { phase = 2 }
        await Task.cySleep(t.lineOpen)
        withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: t.glowLift)) { phase = 3 }
        await Task.cySleep(t.glowLift)
        onFinished()
    }
}

// MARK: - 2 · Cloud descent

/// The camera falls through clouds onto the route map. `map` is the route map of the run (MapKit or the route sketch
/// below); this view only moves the camera and the clouds over it. A tap or 跳过 lands at once.
struct CYGameplayCloudDescent<MapContent: View>: View {
    var look: CYThemeLook?
    var onFinished: () -> Void = {}
    @ViewBuilder var map: () -> MapContent
    @QuestifyReduceMotion private var reduceMotion
    @State private var landed = false
    @State private var cleared = false
    @State private var finished = false

    var body: some View {
        ZStack {
            (look?.colors.bg ?? CYThemeLook.legacyColors.bg).swiftUIColor
            map()
                .scaleEffect(landed ? 1 : 0.58)
                .rotationEffect(.degrees(landed ? 0 : CYGameplayOpeningTiming.spiralStart))
                .rotation3DEffect(.degrees(landed ? 0 : 18), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
            CYGameplayClouds(cleared: cleared)
            Color.black
                .opacity(cleared ? 0 : 1)
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
        .overlay(alignment: .topTrailing) {
            if !finished {
                Button("gameplay.opening.skip") { skip() }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .padding(.top, CYSpacing.lg)
                    .padding(.trailing, CYSpacing.lg)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { skip() }
        .accessibilityAction(named: Text("gameplay.opening.skip")) { skip() }
        .task { await run() }
    }

    private func run() async {
        let t = CYGameplayOpeningTiming.self
        if reduceMotion {
            landed = true
            withAnimation(.easeInOut(duration: t.reducedFade)) { cleared = true }
            await Task.cySleep(t.reducedHold)
            finish()
            return
        }
        withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: t.blackFade)) { cleared = true }
        withAnimation(.timingCurve(0.3, 0.1, 0.3, 1, duration: t.descent)) { landed = true }
        await Task.cySleep(max(t.descent, t.cloudFall))
        finish()
    }

    private func skip() {
        guard !finished else { return }
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { landed = true; cleared = true }
        finish()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinished()
    }
}

/// `.m3cloud`: three soft cloud banks the camera falls through; each grows to 2.6× and fades out.
struct CYGameplayClouds: View {
    var cleared: Bool
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .topLeading) {
                bank(width: w * 1.6, height: h * 0.46).offset(x: -w * 0.3, y: h * 0.04)
                bank(width: w * 1.8, height: h * 0.46).offset(x: -w * 0.5, y: h * 0.34)
                bank(width: w * 1.8, height: h * 0.46).offset(x: -w * 0.3, y: h * 0.62)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .scaleEffect(cleared && !reduceMotion ? CYGameplayOpeningTiming.cloudScale : 1)
            .opacity(cleared ? 0 : 0.9)
            .animation(reduceMotion ? .easeInOut(duration: CYGameplayOpeningTiming.reducedFade)
                       : .timingCurve(0.4, 0, 0.3, 1, duration: CYGameplayOpeningTiming.cloudFall), value: cleared)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func bank(width: CGFloat, height: CGFloat) -> some View {
        Ellipse()
            .fill(EllipticalGradient(colors: [Color.white.opacity(0.75), Color.white.opacity(0)],
                                     center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
            .frame(width: width, height: height)
    }
}

/// An offline route map for the opening and the fixtures: the look ground, a faint street grid, the route drawn in
/// the accent, a start dot and a finish flag. Points are in unit space (0…1).
struct CYGameplayRouteSketch: View {
    var look: CYThemeLook?
    var points: [CGPoint]
    var drawn: CGFloat = 1

    var body: some View {
        let colors = look?.colors ?? CYThemeLook.legacyColors
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                colors.bg.swiftUIColor
                Path { path in
                    let step: CGFloat = 46
                    var x: CGFloat = 0
                    while x <= size.width { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)); x += step }
                    var y: CGFloat = 0
                    while y <= size.height { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)); y += step }
                }
                .stroke(colors.ink.swiftUIColor.opacity(0.06), lineWidth: 1)
                route(in: size)
                    .trim(from: 0, to: drawn)
                    .stroke(colors.a.swiftUIColor, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                    Circle()
                        .fill(index == 0 || index == points.count - 1 ? colors.a.swiftUIColor : colors.card.swiftUIColor)
                        .overlay(Circle().stroke(colors.a.swiftUIColor, lineWidth: 2))
                        .frame(width: 14, height: 14)
                        .position(x: point.x * size.width, y: point.y * size.height)
                }
                if let first = points.first {
                    Text("gameplay.opening.route.start")
                        .cyText(.caption)
                        .foregroundStyle(colors.ink.swiftUIColor)
                        .position(x: first.x * size.width, y: first.y * size.height + 20)
                }
                if let last = points.last, points.count > 1 {
                    Text("gameplay.opening.route.finish")
                        .cyText(.caption)
                        .foregroundStyle(colors.ink.swiftUIColor)
                        .position(x: last.x * size.width, y: last.y * size.height - 20)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("gameplay.opening.route.a11y \(max(points.count - 2, 0))"))
    }

    private func route(in size: CGSize) -> Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
            for point in points.dropFirst() {
                path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
            }
        }
    }
}

extension CYGameplayRouteSketch {
    /// The run's stops (latitude, longitude, walking order) as unit points for the sketch: fitted into the middle 76 %
    /// of the frame with the shape kept, centred, north up. Fewer than two stops: none (the sketch draws its grid only).
    static func unitPoints(_ stops: [(latitude: Double, longitude: Double)]) -> [CGPoint] {
        guard stops.count > 1,
              let south = stops.map({ $0.latitude }).min(), let north = stops.map({ $0.latitude }).max(),
              let west = stops.map({ $0.longitude }).min(), let east = stops.map({ $0.longitude }).max() else { return [] }
        let span = max(north - south, east - west, 0.000_001)
        let padX = (1 - (east - west) / span) * 0.38, padY = (1 - (north - south) / span) * 0.38
        return stops.map { stop in
            CGPoint(x: 0.12 + padX + 0.76 * (stop.longitude - west) / span,
                    y: 0.88 - padY - 0.76 * (stop.latitude - south) / span)
        }
    }
}

// MARK: - 3 · Chapter cube

/// The chapter cube: a cube spins in from far away (scale .2, rotateX −60°, rotateY −300°) and settles on the chapter
/// number (rotateX −14°, rotateY −24°); the caption fades in under it; then the cube drops away. Face style per look
/// (`world.css:178-181`), without the glows.
struct CYGameplayChapterCube: View {
    var look: CYThemeLook?
    var chapter: Int
    var title: String
    /// False keeps the cube on screen (fixtures); true drops it away after the hold and calls `onFinished`.
    var leaves = true
    var onFinished: () -> Void = {}

    @QuestifyReduceMotion private var reduceMotion
    @State private var spun = false
    @State private var shown = false
    @State private var captioned = false
    @State private var gone = false
    @ScaledMetric(relativeTo: .largeTitle) private var side: CGFloat = 120

    var body: some View {
        let colors = look?.colors ?? CYThemeLook.legacyColors
        VStack(spacing: CYSpacing.xl) {
            CYGameplayCubeBody(yaw: spun ? -24 : -300, pitch: spun ? -14 : -60, side: side) { index in
                CYGameplayCubeFace(look: look, number: index == 0 ? chapter : nil, side: side)
            }
            .frame(width: side, height: side)
            .scaleEffect(spun ? 1 : 0.2)
            .opacity(shown ? 1 : 0)
            VStack(spacing: CYSpacing.sm) {
                Text("gameplay.cube.kicker \(chapter)")
                    .cyText(.caption)
                    .foregroundStyle(colors.mute.swiftUIColor)
                // `.chh__t`: Chinese in the look's reading face (星尘 Noto Serif SC, 纸本 CY WenKai), Latin in its serif.
                CYCJKText.text(title, look: look, role: .reading, style: .pageTitle)
                    .fontDesign(look?.titleDesign ?? .default)
                    .cyText(.pageTitle)
                    .foregroundStyle(colors.ink.swiftUIColor)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, CYSpacing.xl)
            .opacity(captioned ? 1 : 0)
        }
        .offset(y: gone && !reduceMotion ? 120 : 0)
        .scaleEffect(gone && !reduceMotion ? 0.1 : 1)
        .opacity(gone ? 0 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("gameplay.cube.a11y \(chapter) \(title)"))
        .task { await run() }
    }

    private func run() async {
        let t = CYGameplayOpeningTiming.self
        if reduceMotion {
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) { spun = true }
            withAnimation(.easeInOut(duration: t.reducedFade)) { shown = true; captioned = true }
            guard leaves else { return }
            await Task.cySleep(t.reducedHold)
            withAnimation(.easeInOut(duration: t.reducedFade)) { gone = true }
            await Task.cySleep(t.reducedFade)
            onFinished()
            return
        }
        withAnimation(.timingCurve(0.3, 0.7, 0.2, 1, duration: t.cubeSpin)) { spun = true }
        withAnimation(.easeOut(duration: t.cubeFadeIn)) { shown = true }
        await Task.cySleep(t.captionDelay)
        withAnimation(.easeOut(duration: t.captionFade)) { captioned = true }
        guard leaves else { return }
        await Task.cySleep(t.cubeSpin - t.captionDelay + t.cubeHold)
        withAnimation(.timingCurve(0.42, 0, 1, 1, duration: t.cubeOut)) { gone = true }
        await Task.cySleep(t.cubeOut)
        onFinished()
    }
}

/// Four side faces of a cube turned by `yaw` about the vertical axis and tilted by `pitch`. Animatable, so each face
/// is placed from the interpolated angle on every frame (a face at angle a sits at x = side/2 · sin a and is drawn
/// only while it faces the viewer).
struct CYGameplayCubeBody<Face: View>: View, Animatable {
    var yaw: Double
    var pitch: Double
    var side: CGFloat
    @ViewBuilder var face: (Int) -> Face

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(yaw, pitch) }
        set { yaw = newValue.first; pitch = newValue.second }
    }

    var body: some View {
        ZStack {
            ForEach(0..<4, id: \.self) { index in
                let angle = yaw + Double(index) * 90
                let radians = angle * .pi / 180
                face(index)
                    .frame(width: side, height: side)
                    .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), anchor: .center, perspective: 0.45)
                    .offset(x: side / 2 * CGFloat(sin(radians)))
                    .opacity(cos(radians) > 0.02 ? 1 : 0)
                    .zIndex(cos(radians))
            }
        }
        .rotation3DEffect(.degrees(pitch), axis: (x: 1, y: 0, z: 0), anchor: .center, perspective: 0.45)
    }
}

/// One cube face in the look's style (`world.css:166`, `:178-181`).
struct CYGameplayCubeFace: View {
    var look: CYThemeLook?
    var number: Int?
    var side: CGFloat
    /// `.cube__f` 68 px in the display face, cyber 54 px mono: the 42 pt hero number (`data2XL`) scaled up.
    private static let numberScale: CGFloat = 68 / 42
    private static let cyberNumberScale: CGFloat = 54 / 42

    var body: some View {
        let colors = look?.colors ?? CYThemeLook.legacyColors
        let style = look?.style
        ZStack {
            background(style: style, colors: colors)
            if let number, style == .cyber {
                Text(verbatim: "\(number)")
                    .fontDesign(.monospaced)
                    .cyText(.data2XL, weight: .regular)
                    .foregroundStyle(colors.a.swiftUIColor)
                    .scaleEffect(Self.cyberNumberScale)
            } else if let number {
                Text(verbatim: "\(number)")
                    .fontDesign(displayDesign)
                    .cyText(.data2XL, weight: style == .paper ? .bold : .regular, monospacedDigit: true)
                    .foregroundStyle(colors.a.swiftUIColor)
                    .scaleEffect(Self.numberScale)
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: style == .stardust ? 2 : 0, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: style == .stardust ? 2 : 0, style: .continuous)
                .strokeBorder(border(style: style, colors: colors), lineWidth: style == .survival ? 2 : 1)
        )
    }

    private var displayDesign: Font.Design { look?.titleDesign ?? .serif }

    @ViewBuilder
    private func background(style: CYThemeLook.Style?, colors: CYThemeLookColors) -> some View {
        switch style {
        case .paper?:
            // `#f3ead6` card with the warm inner shade.
            ZStack {
                CYRGB(hex: 0xF3EAD6).swiftUIColor
                RadialGradient(colors: [Color.clear, CYRGB(hex: 0x78501E).swiftUIColor.opacity(0.25)],
                               center: .center, startRadius: side * 0.25, endRadius: side * 0.75)
            }
        case .survival?:
            LinearGradient(colors: [CYRGB(hex: 0x3A3F40).swiftUIColor, CYRGB(hex: 0x1A1E20).swiftUIColor],
                           startPoint: UnitPoint(x: 0.33, y: 0), endPoint: UnitPoint(x: 0.67, y: 1))
        case .cyber?:
            CYRGB(hex: 0x05050A).swiftUIColor.opacity(0.7)
        default:
            // Stardust: `radial-gradient(circle at 30% 30%, rgba(169,184,255,.25), rgba(5,6,15,.6))`.
            ZStack {
                colors.bg.swiftUIColor
                RadialGradient(colors: [CYRGB(hex: 0xA9B8FF).swiftUIColor.opacity(0.25), CYRGB(hex: 0x05060F).swiftUIColor.opacity(0.6)],
                               center: UnitPoint(x: 0.3, y: 0.3), startRadius: 0, endRadius: side)
            }
        }
    }

    private func border(style: CYThemeLook.Style?, colors: CYThemeLookColors) -> Color {
        switch style {
        case .paper?: return Color.black.opacity(0.25)
        case .survival?: return CYRGB(hex: 0x555555).swiftUIColor
        case .cyber?: return colors.b.swiftUIColor
        default: return colors.ink.swiftUIColor.opacity(0.14)
        }
    }
}

// MARK: - The three beats in order

/// Boot line → cloud descent → chapter cube, then `onFinished`. Shown only while `NativeR2Flags.gameplayPieces` is on
/// (`cyGameplayOpening`); a play page attaches it with one line.
struct CYGameplayOpeningSequence<MapContent: View>: View {
    var look: CYThemeLook?
    var chapter: Int
    var chapterTitle: String
    var onFinished: () -> Void
    @ViewBuilder var map: () -> MapContent
    @State private var beat = 0

    var body: some View {
        ZStack {
            if beat == 0 {
                // Under the boot line until it lifts.
                CYGameplayLookGround(look: look)
            }
            if beat == 1 {
                CYGameplayCloudDescent(look: look, onFinished: { beat = max(beat, 2) }, map: map)
            }
            if beat == 2 {
                ZStack {
                    CYGameplayLookGround(look: look)
                    CYGameplayChapterCube(look: look, chapter: chapter, title: chapterTitle, onFinished: {
                        beat = 3
                        onFinished()
                    })
                }
                .transition(.opacity)
            }
            if beat == 0 {
                CYGameplayBootLine(onFinished: { beat = 1 })
            }
        }
        .cyThemeLook(look)
    }
}

extension View {
    /// cloud-1209: covers this view with the opening (boot line → cloud descent → chapter cube) while `isPresented`
    /// and `NativeR2Flags.gameplayPieces` are both true. With the flag off it does nothing.
    func cyGameplayOpening<MapContent: View>(isPresented: Binding<Bool>, look: CYThemeLook?, chapter: Int, chapterTitle: String,
                                             @ViewBuilder map: @escaping () -> MapContent) -> some View {
        overlay {
            if NativeR2Flags.gameplayPieces, isPresented.wrappedValue {
                CYGameplayOpeningSequence(look: look, chapter: chapter, chapterTitle: chapterTitle,
                                          onFinished: { isPresented.wrappedValue = false }, map: map)
            }
        }
    }
}
