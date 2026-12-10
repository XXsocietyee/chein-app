import SwiftUI
import UIKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Chapter opening gate (mini-program `publish/components/chapter-gate` + `play/components/chapter-flip` gate mode):
/// big chapter number, "Chapter N of T", title, optional line, progress bars, "Tap to continue".
/// The gate also continues by itself after a short pause (owner: the gate need not be tapped every chapter).
/// Reduce Motion: no number drop, no auto-advance timer animation, plain cross-fade.
struct CYChapterGate: View {
    /// 0 = prologue.
    let number: Int
    let total: Int
    let title: String?
    var subtitle: String? = nil
    var autoAdvanceAfter: Duration? = .seconds(3)
    let onContinue: () -> Void
    /// The theme look; nil reads it from the environment. 圣诞 (STARDUST + XMAS) opens on a knitted panel; the other
    /// looks open on their own gate (`CYChapterGateVariant`: 星尘 pyramid, 城市 board, 纸本 brush + seal, 末世 fog).
    var look: CYThemeLook? = nil
    /// Chapter images for the 星尘 pyramid faces (remote URLs, in chapter order). Empty draws look-coloured faces.
    var images: [String] = []
    @Environment(\.cyThemeLook) private var environmentLook
    @QuestifyReduceMotion private var reduceMotion
    @State private var entered = false
    @State private var leaving = false
    /// The gate's moving part (knit panel, pyramid face, board dots, seal, fog) has landed: one haptic.
    @State private var landed = false

    private var resolvedLook: CYThemeLook? { look ?? environmentLook }
    /// 纸本 sets the gate title and line in its reading face (prototype `[data-look=paper] .gate__t, .gate__d`:
    /// CY WenKai, then Noto Serif SC); the other looks keep the system face (`.gate__c` is `--ui`).
    private var gateTextLook: CYThemeLook? { resolvedLook?.style == .paper ? resolvedLook : nil }
    private var isXmas: Bool { resolvedLook?.isXmas == true }
    private var variant: CYChapterGateVariant { CYChapterGateVariant.variant(for: resolvedLook) }
    /// Looks with their own gate paint in the look's ink; the numeral gate and the knit keep white on dark.
    private var lookInk: Color? {
        guard let resolvedLook, variant != .dots, variant != .knit else { return nil }
        return resolvedLook.colors.ink.swiftUIColor
    }
    private var ink: Color { lookInk ?? .white }
    private var isLightGround: Bool {
        guard let resolvedLook, lookInk != nil else { return false }
        let bg = resolvedLook.colors.bg
        return 0.2126 * bg.r + 0.7152 * bg.g + 0.0722 * bg.b > 0.55
    }

    var body: some View {
        ZStack {
            if let resolvedLook, lookInk != nil {
                gateGround(resolvedLook)
            } else if isXmas {
                // Prototype `xmFlipUp`: a knitted sweater panel flips up from the bottom edge on the standard spring
                // (400 / 30) and lands with one light haptic. Reduce Motion: it is simply there.
                CYKnitTexture(yoke: true)
                    .ignoresSafeArea()
                    .rotation3DEffect(.degrees(landed || reduceMotion ? 0 : -88), axis: (x: 1, y: 0, z: 0),
                                      anchor: .bottom, perspective: 0.55)
                    .background(CYRGB(hex: 0x0D1430).swiftUIColor.ignoresSafeArea())
                    .accessibilityHidden(true)
            } else {
                LinearGradient(colors: [CYNight.ink0, CYNight.indigo], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            }
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Spacer(minLength: 0)
                if let resolvedLook, lookInk != nil {
                    CYChapterGateArt(variant: variant, look: resolvedLook, number: number, images: images, landed: $landed)
                        .frame(maxWidth: .infinity)
                        .frame(height: variant == .pyramid ? 240 : variant == .board ? 150 : variant == .brush ? 96 : 150)
                } else {
                    Text(verbatim: number == 0 ? "00" : String(format: "%02d", number))
                        .font(.system(size: 120, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(.white.opacity(0.92))
                        .offset(y: entered || reduceMotion ? 0 : -24)
                        .accessibilityHidden(true)
                }
                Group {
                    if number == 0 { Text("chapterFlip.prologue") }
                    else { Text("chapterFlip.meta \(number) \(max(total, 1))") }
                }
                .cyText(.caption)
                .foregroundStyle(ink.opacity(0.66))
                if let title, !title.isEmpty {
                    CYCJKText.text(title, look: gateTextLook, role: .reading, style: .pageTitle)
                        .fontDesign(gateTextLook?.titleDesign ?? .default)
                        .cyText(.pageTitle).foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let subtitle, !subtitle.isEmpty {
                    CYCJKText.text(subtitle, look: gateTextLook, role: .reading, style: .body)
                        .fontDesign(gateTextLook?.titleDesign ?? .default)
                        .cyText(.body).foregroundStyle(ink.opacity(0.78))
                        .lineLimit(4).fixedSize(horizontal: false, vertical: true)
                }
                if number > 0, total > 1 {
                    HStack(spacing: CYSpacing.xs) {
                        ForEach(Array(1...total), id: \.self) { index in
                            Capsule()
                                .fill(index < number ? ink.opacity(0.55) : index == number ? (resolvedLook.map { lookInk == nil ? CYNight.lantern : $0.colors.a.swiftUIColor } ?? CYNight.lantern) : ink.opacity(0.14))
                                .frame(height: 4)
                        }
                    }.frame(maxWidth: 280).accessibilityHidden(true)
                }
                Spacer(minLength: 0)
                Text("chapterFlip.tapToContinue").cyText(.meta).foregroundStyle(ink.opacity(0.6))
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, CYSpacing.xxl).padding(.bottom, CYSpacing.xxl)
            .opacity(entered && !leaving ? 1 : 0)
        }
        .preferredColorScheme(isLightGround ? .light : .dark)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("chapterFlip.tapToContinue"))
        .accessibilityAction { finish() }
        .accessibilityIdentifier("chapterFlip.gate")
        .onAppear {
            withAnimation(reduceMotion ? CYMotion.fade : CYMotion.enter) { entered = true }
            if isXmas {
                if reduceMotion { landed = true } else {
                    withAnimation(CYMotion.springStandard) { landed = true }
                }
            }
        }
        .cyFeedback(.snap, trigger: landed, where: { old, new in !old && new })
        .task {
            guard let autoAdvanceAfter else { return }
            try? await Task.sleep(for: autoAdvanceAfter)
            if !Task.isCancelled { finish() }
        }
    }

    /// The ground of a look's own gate: 星尘 deep sky, 城市 the board's dark panel, 纸本 the paper, 末世 the sky.
    @ViewBuilder private func gateGround(_ look: CYThemeLook) -> some View {
        switch variant {
        case .brush:
            CYPaperTexture(paper: look.paper ?? .wujin).ignoresSafeArea()
        case .fog:
            CYGateSky(look: look).ignoresSafeArea()
        case .pyramid:
            RadialGradient(colors: [look.colors.card.swiftUIColor, look.colors.bg.swiftUIColor], center: .center,
                           startRadius: 0, endRadius: 520).ignoresSafeArea()
        default:
            look.colors.bg.swiftUIColor.ignoresSafeArea()
        }
    }

    private func finish() {
        guard !leaving else { return }
        withAnimation(CYMotion.token(.exit, reduceMotion: reduceMotion)) { leaving = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 120 : 220))
            onContinue()
        }
    }
}

/// One figure on a chapter-end or finish screen. `value == nil` renders an em dash.
struct CYStoryStat: Identifiable, Equatable {
    var id: String { key }
    let key: String
    let value: String?
    var systemImage: String? = nil
}

/// Chapter complete (mini-program chapter-flip end card): success mark over the chapter cover tint,
/// "Chapter N complete", chapter name, up to three stats, then "Next stop: …" or Continue.
struct CYChapterEndCard: View {
    let number: Int
    let title: String?
    let stats: [CYStoryStat]
    let nextTitle: String?
    /// D-82 chapter reward (MP chapter-flip-data.js:57); nil hides the row.
    var reward: String? = nil
    let onContinue: () -> Void
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var shown = false

    var body: some View {
        VStack(spacing: CYSpacing.lg) {
            ZStack {
                Circle().fill(CYNight.glow(radius: 48)).frame(width: 156, height: 156)
                Image(systemName: "seal.fill").font(.system(size: 72)).foregroundStyle(CYNight.lantern)
                Image(systemName: "checkmark").font(.system(size: 30, weight: .bold)).foregroundStyle(CYNight.ink0)
            }
            // P39: one burst over the seal. Overlay keeps the seal's size. CYBurst draws nothing under Reduce Motion or Low Power.
            .overlay {
                if shown && !reduceMotion {
                    CYBurst(origin: .center, count: 36, duration: 1.2, style: .confetti, reach: 140)
                }
            }
            .scaleEffect(shown || reduceMotion ? 1 : 0.6)
            .accessibilityHidden(true)
            VStack(spacing: CYSpacing.xs) {
                Text("chapterFlip.complete \(number)").cyText(.caption)
                    .foregroundStyle(.white.opacity(0.66))
                if let title, !title.isEmpty {
                    Text(verbatim: title).cyText(.sectionTitle).foregroundStyle(.white)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
            }
            if !stats.isEmpty {
                // Three columns at the default size. At an accessibility size they stack so a label is not cut to two glyphs.
                if typeSize.isAccessibilitySize {
                    statStrip(axis: .vertical, labelLines: 3)
                } else {
                    statStrip(axis: .horizontal, labelLines: 2)
                }
            }
            if let reward, !reward.isEmpty {
                Label { Text("chapterFlip.reward \(reward)") } icon: { Image(systemName: "gift") }
                    .cyText(.body).foregroundStyle(.white)
                    .accessibilityIdentifier("chapterFlip.end.reward")
            }
            Group {
                if let nextTitle, !nextTitle.isEmpty {
                    CYPillButton(verbatim: appLocalized("chapterFlip.nextStop \(nextTitle)", locale: locale), action: onContinue)
                } else {
                    CYPillButton("chapterFlip.continue", action: onContinue)
                }
            }.accessibilityIdentifier("chapterFlip.end.continue")
        }
        .padding(CYSpacing.xl)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [CYNight.ink2, CYNight.indigo], startPoint: .top, endPoint: .bottom),
            in: RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).strokeBorder(CYNight.glassEdgeTop, lineWidth: 1))
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("chapterFlip.end")
        .onAppear { withAnimation(reduceMotion ? CYMotion.fade : CYMotion.enter.delay(0.1)) { shown = true } }
        .cyHaptic(.success, trigger: shown)
    }

    private enum StatAxis { case horizontal, vertical }

    private func statCell(_ stat: CYStoryStat, axis: StatAxis, labelLines: Int) -> some View {
        VStack(spacing: CYSpacing.xxs) {
            Text(verbatim: stat.value ?? "—").cyText(.dataXL).monospacedDigit()
                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
            Text(LocalizedStringKey(stat.key)).cyText(.micro).foregroundStyle(.white.opacity(0.6))
                .lineLimit(labelLines).multilineTextAlignment(axis == .horizontal ? .center : .leading)
        }
        .frame(maxWidth: .infinity, alignment: axis == .horizontal ? .center : .leading)
        .padding(.vertical, CYSpacing.md)
        .background(CYNight.glassFill, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func statStrip(axis: StatAxis, labelLines: Int) -> some View {
        let shown = Array(stats.prefix(3))
        if axis == .horizontal {
            HStack(spacing: CYSpacing.sm) {
                ForEach(shown) { stat in statCell(stat, axis: axis, labelLines: labelLines) }
            }
        } else {
            VStack(spacing: CYSpacing.sm) {
                ForEach(shown) { stat in statCell(stat, axis: axis, labelLines: labelLines) }
            }
        }
    }
}

/// MP story-scene.js: slow particles behind the reading column that cross-fade (≈1.5 s) to the current scene.
/// Reduce Motion (system or the play setting) draws a still field at the target scene; nothing moves.
@MainActor struct NR2StorySceneLayer: View {
    let scene: PlayStoryScene
    var reduceMotion = false
    @Environment(\.colorScheme) private var colorScheme
    @State private var from = PlayStoryScene.city.params
    @State private var changedAt = Date.distantPast

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            Canvas { canvas, size in
                let elapsed = reduceMotion ? 1 : context.date.timeIntervalSince(changedAt) / 1.5
                let p = PlayStoryScene.blend(from, scene.params, elapsed)
                let count = Int(p.density * 70)
                let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
                // Light mode darkens the same hue so the motes stay visible on a light page.
                let shade = colorScheme == .dark ? 1.0 : 0.55
                let tint = Color(red: p.red / 255 * shade, green: p.green / 255 * shade, blue: p.blue / 255 * shade)
                for index in 0..<count {
                    // Deterministic seeds per particle: stable positions, drift by the scene's velocity.
                    let seedX = Double((index &* 7919) % 1000) / 1000, seedY = Double((index &* 104_729) % 1000) / 1000
                    var x = (seedX + p.vx * time * 0.02).truncatingRemainder(dividingBy: 1)
                    var y = (seedY + p.vy * time * 0.02).truncatingRemainder(dividingBy: 1)
                    if x < 0 { x += 1 }; if y < 0 { y += 1 }
                    let radius = (1 + Double(index % 3)) * p.size
                    let rect = CGRect(x: x * size.width, y: y * size.height, width: radius * 2, height: radius * 2)
                    let alpha = p.alpha * (0.4 + 0.6 * Double((index &* 31) % 10) / 10) * (colorScheme == .dark ? 1 : 0.55)
                    canvas.fill(Path(ellipseIn: rect), with: .color(tint.opacity(alpha)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: scene) { old, _ in
            from = PlayStoryScene.blend(from, old.params, reduceMotion ? 1 : Date().timeIntervalSince(changedAt) / 1.5)
            changedAt = Date()
        }
        .onAppear { from = scene.params }
    }
}

/// MP pages/play/utils/pack-detail.js (S4): the closed card pack's live details — a diagonal sheen sweeping left to
/// right every 3 s, a ±6 pt float on a 3 s round trip, and a press squash (0.96 → 1.04 → 1). Off under Reduce Motion
/// and once the pack is opening; the pack's own tear animation is untouched.
struct CYPackLiveDetail: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !active)) { context in
            let t = active ? context.date.timeIntervalSinceReferenceDate : 0
            let sweep = (t.truncatingRemainder(dividingBy: 3)) / 3          // 0…1 every 3 s
            let float = active ? sin(t / 3 * 2 * .pi) * 6 : 0               // ±6 pt, 3 s round trip
            content
                .overlay {
                    if active {
                        GeometryReader { proxy in
                            LinearGradient(colors: [.clear, .white.opacity(0.45), .clear], startPoint: .leading, endPoint: .trailing)
                                .frame(width: proxy.size.width * 0.35)
                                .rotationEffect(.degrees(18))
                                .offset(x: -proxy.size.width * 0.4 + sweep * proxy.size.width * 1.4)
                                .blendMode(.plusLighter)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: CYRadius.xl, style: .continuous))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
                .offset(y: float)
        }
    }
}

/// The pack's press squash: 0.96 while held, a 1.04 overshoot on release, then 1. Reduce Motion keeps it still.
struct CYPackSquashButtonStyle: ButtonStyle {
    let enabled: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(enabled && configuration.isPressed ? 0.96 : 1)
            .animation(enabled ? CYMotion.press : nil, value: configuration.isPressed)
    }
}

/// MP index.js:2132-2200 「门店分身」 figure: opaque grey faces (28…114) so overlaps leave no seams, a breathing float
/// (±5 pt, ~8.8 s cycle) and a drag to turn ±38°. Reduce Motion draws it still; the drag still turns it.
struct CYNPCFigure: View {
    var reduceMotion = false
    @State private var turn: Double = 0
    @State private var dragStart: Double?
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            Canvas { canvas, size in
                let lift = reduceMotion ? 0 : sin(context.date.timeIntervalSinceReferenceDate / 1.4) * 5
                for face in PlayNPCFigure.faces(degrees: turn, width: size.width, height: size.height, lift: lift) {
                    var path = Path()
                    // Grow each triangle 0.4 pt from its centroid to cover anti-aliasing hairlines.
                    let mx = face.points.map { $0.x }.reduce(0, +) / 3, my = face.points.map { $0.y }.reduce(0, +) / 3
                    for (index, point) in face.points.enumerated() {
                        let dx = point.x - mx, dy = point.y - my, length = max(1, (dx * dx + dy * dy).squareRoot())
                        let p = CGPoint(x: point.x + dx / length * 0.4, y: point.y + dy / length * 0.4)
                        if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                    path.closeSubpath()
                    let grey = (28 + face.shade * 86) / 255
                    canvas.fill(path, with: .color(Color(white: grey)))
                }
            }
        }
        .gesture(DragGesture(minimumDistance: 2)
            .onChanged { value in
                let start = dragStart ?? turn
                dragStart = start
                turn = max(-38, min(38, start + value.translation.width * 0.35))
            }
            .onEnded { _ in dragStart = nil })
        .accessibilityHidden(true)
    }
}

/// MP components/look-transition (theme-look.js TRANSITIONS) and docs/design-ref/game-proto/look.js `tx`:
/// cover → swap → uncover. `coverage` 0…1 is how much of the page is covered; `uncovering` is the second half, where
/// the page turn and the gust leave on the far side. Timing and the driver are in `CYThemeMotion`. Each kind is drawn
/// natively; under Reduce Motion the driver uses the plain fade layer ("FADE").
struct CYLookTransition: View {
    let kind: String
    let coverage: Double
    var uncovering: Bool = false
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size, p = max(0, min(1, coverage))
            let fill = CYColor.bgPage
            ZStack(alignment: .leading) {
                switch kind {
                case "IRIS", "INK":
                    let diameter = (size.width * size.width + size.height * size.height).squareRoot() * p
                    Circle().fill(fill).frame(width: diameter, height: diameter)
                        .blur(radius: kind == "INK" ? 18 * (1 - p) : 0)
                        .position(x: size.width / 2, y: size.height / 2)
                case "WIPE":
                    Rectangle().fill(fill).frame(width: size.width * p)
                case "GUST":
                    // look.js `lt--gust`: the panel blows in from the leading side and leaves on the trailing side.
                    let travel = size.width * 1.3 * (1 - p)
                    Rectangle().fill(fill).frame(width: size.width * 1.3, height: size.height * 1.2)
                        .rotationEffect(.degrees(uncovering ? 6 : -6))
                        .offset(x: -size.width * 0.15 + (uncovering ? travel : -travel), y: -size.height * 0.1)
                case "CURTAIN":
                    HStack(spacing: 0) {
                        Rectangle().fill(fill).frame(width: size.width / 2 * p)
                        Spacer(minLength: 0)
                        Rectangle().fill(fill).frame(width: size.width / 2 * p)
                    }
                case "SHUTTER":
                    VStack(spacing: 0) {
                        ForEach(0..<8, id: \.self) { _ in
                            Rectangle().fill(fill).frame(height: size.height / 8 * p).frame(maxHeight: size.height / 8, alignment: .top)
                        }
                    }
                case "PIXEL":
                    let columns = 6, rows = 8
                    ForEach(0..<(columns * rows), id: \.self) { index in
                        let threshold = Double((index * 37) % (columns * rows)) / Double(columns * rows)
                        Rectangle().fill(fill)
                            .frame(width: size.width / Double(columns) + 1, height: size.height / Double(rows) + 1)
                            .position(x: (Double(index % columns) + 0.5) * size.width / Double(columns),
                                      y: (Double(index / columns) + 0.5) * size.height / Double(rows))
                            .opacity(p > threshold ? 1 : 0)
                    }
                case "SURGE":
                    // look.js `lt--surge`: the panel flashes in while a bolt line runs down the screen.
                    Rectangle().fill(fill).opacity(p)
                    Rectangle().fill(CYDS.Tone.text).frame(width: size.width, height: 3)
                        .shadow(color: CYDS.Tone.text, radius: 9)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .offset(y: size.height * (uncovering ? 1 : p))
                        .opacity(uncovering ? 0 : 1)
                case "STATIC", "GLITCH":
                    VStack(spacing: 0) {
                        ForEach(0..<6, id: \.self) { band in
                            let lag = Double((band * 5) % 6) / 12
                            Rectangle().fill(fill).frame(width: size.width * max(0, min(1, (p - lag) / (1 - lag))))
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: band.isMultiple(of: 2) ? .leading : .trailing)
                        }
                    }
                case "PAGE":
                    // look.js `lt--page`: turns in around the trailing edge, turns away around the leading edge.
                    Rectangle().fill(fill)
                        .rotation3DEffect(.degrees((1 - p) * (uncovering ? -90 : 90)), axis: (x: 0, y: 1, z: 0),
                                          anchor: uncovering ? .leading : .trailing)
                case "ZOOM", "WARP":
                    Rectangle().fill(fill).opacity(p).scaleEffect(1 + (1 - p) * 0.3)
                default:
                    Rectangle().fill(fill).opacity(p)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .leading)
        }
        .allowsHitTesting(coverage > 0.5)
        .accessibilityHidden(true)
    }
}

/// MP look-tokens / theme-look.js STORY_FONTS and story-font.js: the story paragraph font.
/// `[手写]` notes always use the hand face (Long Cang, `CyStoryHand`); otherwise the route's `storyFont`
/// (HAND / SONG / KAI / HEI / BOLD, default HAND). A face that is not installed falls back to the system body font,
/// exactly as the MP does when its font file fails to load. Size and line spacing stay the body text's.
enum CYStoryFont {
    /// MP theme-look.js:45-47 STORY_FONTS. HAND is also the fixed face of a 「[手写]」 paragraph (`.cy-story-note`).
    enum Face: String, Equatable, CaseIterable { case hand = "HAND", song = "SONG", kai = "KAI", hei = "HEI", bold = "BOLD" }

    /// MP normalizeLook: an unknown or missing `storyFont` is HAND; a 「[手写]」 paragraph never follows the route font.
    static func face(storyFont: String?, hand: Bool) -> Face {
        if hand { return .hand }
        let raw = storyFont?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
        return Face(rawValue: raw) ?? .hand
    }

    /// Font names tried in order (MP index.wxss:1878-1941 font-family lists). HEI and BOLD are the system face.
    /// iOS has none of the Chinese system faces, so each list ends on a bundled face (`CYCJKFace`, prototype
    /// `--story-font` / `games.css:812`): CY WenKai for the hand and Kai, Noto Serif SC for Song.
    static func candidates(_ face: Face) -> [String] {
        switch face {
        case .hand: return ["LongCang-Regular", CYCJKFace.wenKai]
        case .song: return ["Songti SC", "STSongti-SC-Regular", "STSong", CYCJKFace.serifRegular]
        case .kai: return ["Kaiti SC", "STKaitiSC-Regular", "STKaiti", CYCJKFace.wenKai]
        case .hei, .bold: return []
        }
    }

    static func isInstalled(_ name: String) -> Bool { UIFont(name: name, size: 17) != nil }

    /// The first candidate this device has, or nil (then `font` falls back like the MP font-family list does).
    static func installedName(_ face: Face, available: (String) -> Bool = CYStoryFont.isInstalled) -> String? {
        candidates(face).first(where: available)
    }

    static func font(storyFont: String?, hand: Bool) -> Font {
        font(face(storyFont: storyFont, hand: hand))
    }

    static func font(_ face: Face) -> Font {
        if let name = installedName(face) { return .custom(name, size: 17, relativeTo: .body) }
        switch face {
        // MP: Song / Kai fall back to a serif; the hand face falls back to the system face.
        case .song, .kai: return .system(.body, design: .serif)
        case .bold: return .system(.body, design: .default).weight(.black).italic()
        case .hand, .hei: return .system(.body, design: .default)
        }
    }
}

/// MP pages/play/index.js:194-195 `STORY_VOICE_COLORS`: each inner voice of the story flow has its own colour (the dot
/// and name of a `voice` block). The alternate names 进程 / 传感器 (`STORY_VOICE_ALT`) keep their voice's colour.
enum CYStoryVoiceColor {
    /// Keys are speaker names matched against story content (data, never displayed), escaped so the l10n gate does not
    /// read them as UI copy: 规矩 · 窗外 · 心 · 精密 · 咔哒 · 进程 · 传感器.
    private static let table: [String: UInt32] = [
        "\u{89C4}\u{77E9}": 0xB9A7FF, // 规矩
        "\u{7A97}\u{5916}": 0x5CD6C8, // 窗外
        "\u{5FC3}": 0xFF9F80, // 心
        "\u{7CBE}\u{5BC6}": 0x7EB6FF, // 精密
        "\u{5494}\u{54D2}": 0xFF6B6B, // 咔哒
        "\u{8FDB}\u{7A0B}": 0xB9A7FF, // 进程
        "\u{4F20}\u{611F}\u{5668}": 0x5CD6C8, // 传感器
    ]
    static func color(for speaker: String) -> Color? {
        table[speaker.trimmingCharacters(in: .whitespacesAndNewlines)].map { CYRGB(hex: $0).swiftUIColor }
    }
}

/// MP chapter-flip finale (components/chapter-flip/index.wxml:42-45, utils/chapter-flip-data.js:76-88; index.js:10514):
/// when the whole topic is done, 全部完成 over the topic title and the run's stats (站 / 用时 / 解谜分), then 继续 and
/// 保存通关卡. Saving draws the card face as one image for the share sheet (存储图像); nothing is sent anywhere.
@MainActor struct CYFinaleCard: View {
    let title: String
    let stats: [CYStoryStat]
    let onContinue: () -> Void
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @State private var shown = false
    @State private var card: Image?

    var body: some View {
        ZStack {
            LinearGradient(colors: [CYNight.ink2, CYNight.indigo], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: CYSpacing.xl) {
                Spacer(minLength: 0)
                face
                    .scaleEffect(shown || reduceMotion ? 1 : 0.92)
                    .opacity(shown || reduceMotion ? 1 : 0)
                Spacer(minLength: 0)
                VStack(spacing: CYSpacing.sm) {
                    CYPillButton("chapterFlip.continue", action: onContinue)
                        .accessibilityIdentifier("finale.continue")
                    if let card {
                        ShareLink(item: card, preview: SharePreview(Text(verbatim: title), image: card)) {
                            Label("chapterFlip.finale.saveCard", systemImage: "square.and.arrow.down")
                                .cyText(.bodyMedium).frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                                .foregroundStyle(.white)
                        }
                        .accessibilityIdentifier("finale.saveCard")
                    }
                }
                .frame(maxWidth: 480)
            }
            .padding(CYSpacing.xl)
        }
        .environment(\.colorScheme, .dark)
        .accessibilityIdentifier("finale")
        .onAppear { withAnimation(reduceMotion ? CYMotion.fade : CYMotion.enter) { shown = true } }
        .cyHaptic(.success, trigger: shown)
        .task { renderCard() }
    }

    private var face: some View {
        VStack(spacing: CYSpacing.lg) {
            ZStack {
                Circle().fill(CYNight.glow(radius: 48)).frame(width: 156, height: 156)
                Image(systemName: "seal.fill").resizable().scaledToFit().frame(width: 88, height: 88).foregroundStyle(CYNight.lantern)
                Image(systemName: "flag.checkered").resizable().scaledToFit().frame(width: 30, height: 30).foregroundStyle(CYNight.ink0)
            }
            .accessibilityHidden(true)
            VStack(spacing: CYSpacing.xs) {
                Text("nativeR2.freeExplore.map.allDone").cyText(.caption).foregroundStyle(.white.opacity(0.66))
                Text(verbatim: title).cyText(.pageTitle).foregroundStyle(.white)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            if !stats.isEmpty {
                HStack(spacing: CYSpacing.sm) {
                    ForEach(Array(stats.prefix(3))) { stat in
                        VStack(spacing: CYSpacing.xxs) {
                            Text(verbatim: stat.value ?? "—").cyText(.dataXL).monospacedDigit()
                                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                            Text(LocalizedStringKey(stat.key)).cyText(.micro).foregroundStyle(.white.opacity(0.6)).lineLimit(2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CYSpacing.md)
                        .background(CYNight.glassFill, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .frame(maxWidth: 480)
        .accessibilityElement(children: .contain)
    }

    private func renderCard() {
        let content = face
            .padding(CYSpacing.xl)
            .frame(width: 375)
            .background(LinearGradient(colors: [CYNight.ink2, CYNight.indigo], startPoint: .top, endPoint: .bottom))
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: content)
        renderer.scale = displayScale
        card = renderer.uiImage.map { Image(uiImage: $0) }
    }
}

/// MP opening 「开机」 (pages/play/index.wxml:612, index.wxss:1810-1816, index.js:4870-4877): a black field, a white line that
/// sweeps open and thins away, a soft white light, then the layer fades to reveal the reader. Decorative; never hit-tested.
/// The caller plays it once per run and never under Reduce Motion.
struct CYBootSweep: View {
    enum Stage: Int { case on, line, open, fade }
    let stage: Stage
    var body: some View {
        ZStack {
            Color.black
            RadialGradient(colors: [Color.white.opacity(0.32), Color.white.opacity(0)], center: .center, startRadius: 0, endRadius: 280)
                .opacity(stage.rawValue >= Stage.open.rawValue ? 1 : 0)
            Rectangle().fill(Color.white).frame(height: 2)
                .scaleEffect(x: stage.rawValue >= Stage.line.rawValue ? 1 : 0, y: stage.rawValue >= Stage.open.rawValue ? 0.2 : 1)
                .opacity(stage.rawValue >= Stage.open.rawValue ? 0 : 1)
        }
        .opacity(stage == .fade ? 0 : 1)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Design System v2: full-screen reading atmosphere for every route look (STARDUST 3-layer snow, PAPER aged parchment
/// fibres, SURVIVAL brushed slate & wind dust, CYBER micro-grid & rising data motes; nil falls back to legacy scene).
@MainActor struct CYStoryAtmosphereBackground: View {
    let look: CYThemeLook?
    let scene: PlayStoryScene
    var reduceMotion = false

    var body: some View {
        Group {
            if let look {
                ZStack {
                    switch look.style {
                    case .stardust where look.isXmas:
                        // 圣诞: the knitted sweater (plain navy under the words, reading wash on).
                        CYKnitTexture()
                    case .stardust:
                        CYStardustAtmosphereView(look: look, reduceMotion: reduceMotion)
                    case .paper:
                        CYPaperAtmosphereView(look: look)
                    case .survival:
                        CYSurvivalAtmosphereView(look: look, reduceMotion: reduceMotion)
                    case .cyber:
                        CYCyberAtmosphereView(look: look, reduceMotion: reduceMotion)
                    }
                    // 末世 sky (palette → weather) and 圣诞 calm snow; particles only with Reduce Motion off.
                    // The in-app motion toggle also stops it (the system setting is read inside CYWeatherScene).
                    if let weather = look.weatherScene, !reduceMotion {
                        CYWeatherScene(spec: weather, strength: 0.5)
                    }
                }
            } else {
                NR2StorySceneLayer(scene: scene, reduceMotion: reduceMotion)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Deterministic unit hash in [0, 1) for procedural particles, fibres and speckles.
private func cyAtmosphereHash(_ seed: Int) -> Double {
    var x = UInt64(bitPattern: Int64(seed &* 747_796_405 &+ 2_891_336_453))
    x = ((x >> ((x >> 28) &+ 4)) ^ x) &* 277_803_737
    x = (x >> 22) ^ x
    return Double(x % 10_000) / 10_000.0
}

private func cyWrapUnit(_ value: Double) -> Double {
    let r = value.truncatingRemainder(dividingBy: 1.0)
    return r < 0 ? r + 1.0 : r
}

/// STARDUST (宇宙): deep midnight cosmic nebula + 3 depth layers of snow-like floating stardust particles.
@MainActor private struct CYStardustAtmosphereView: View {
    let look: CYThemeLook
    let reduceMotion: Bool

    var body: some View {
        let isLight = look.colorScheme == .light
        let bg = look.colors.bg.swiftUIColor
        let accent = look.colors.a.swiftUIColor
        let ink = look.colors.ink.swiftUIColor
        ZStack {
            if isLight {
                LinearGradient(
                    colors: [bg, CYRGB(hex: 0xEAECEF).swiftUIColor, bg],
                    startPoint: .top,
                    endPoint: .bottom
                )
                RadialGradient(
                    colors: [CYRGB(hex: 0xD8DFEE).swiftUIColor.opacity(0.45), .clear],
                    center: UnitPoint(x: 0.8, y: 0.16),
                    startRadius: 10,
                    endRadius: 360
                )
            } else {
                LinearGradient(
                    colors: [CYRGB(hex: 0x060710).swiftUIColor, bg, CYRGB(hex: 0x080A14).swiftUIColor],
                    startPoint: .top,
                    endPoint: .bottom
                )
                RadialGradient(
                    colors: [CYRGB(hex: 0x281F4E).swiftUIColor.opacity(0.42), .clear],
                    center: UnitPoint(x: 0.82, y: 0.14),
                    startRadius: 12,
                    endRadius: 380
                )
                RadialGradient(
                    colors: [CYRGB(hex: 0x142648).swiftUIColor.opacity(0.32), .clear],
                    center: UnitPoint(x: 0.16, y: 0.78),
                    startRadius: 16,
                    endRadius: 420
                )
                RadialGradient(
                    colors: [accent.opacity(0.08), .clear],
                    center: UnitPoint(x: 0.48, y: 0.24),
                    startRadius: 8,
                    endRadius: 280
                )
            }
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
                let time = reduceMotion ? 0.0 : context.date.timeIntervalSinceReferenceDate
                Canvas { canvas, size in
                    drawStardustLayers(canvas: &canvas, size: size, time: time,
                                       isLight: isLight, accent: accent, ink: ink)
                }
            }
        }
    }

    private func drawStardustLayers(
        canvas: inout GraphicsContext,
        size: CGSize,
        time: Double,
        isLight: Bool,
        accent: Color,
        ink: Color
    ) {
        let starBase = isLight ? ink : Color.white
        let warmBase = isLight ? look.colors.mute.swiftUIColor : accent

        // Layer 1 (Far): 45 tiny crisp starlight dots, slow drift, subtle twinkle.
        for i in 0..<45 {
            let sx = cyAtmosphereHash(i &* 17 &+ 11)
            let sy = cyAtmosphereHash(i &* 31 &+ 23)
            let h1 = cyAtmosphereHash(i &* 53 &+ 7)
            let h2 = cyAtmosphereHash(i &* 71 &+ 3)
            let vy = 0.004 + h1 * 0.0045
            let vx = (h2 - 0.5) * 0.0022
            let x = cyWrapUnit(sx + vx * time) * size.width
            let y = cyWrapUnit(sy + vy * time) * size.height
            let radius = 0.7 + h2 * 0.75
            let twinkle = reduceMotion
                ? (0.4 + 0.5 * h1)
                : (0.32 + 0.68 * (0.5 + 0.5 * sin(time * (1.1 + h1 * 1.5) + h2 * 6.283)))
            let alpha = twinkle * (isLight ? 0.34 : 0.72)
            let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
            canvas.fill(Path(ellipseIn: rect), with: .color(starBase.opacity(alpha)))
        }

        // Layer 2 (Mid): 22 soft glowing particles, gentle downward snow-like drift + sinusoidal sway.
        for i in 0..<22 {
            let seed = 200 + i
            let sx = cyAtmosphereHash(seed &* 19 &+ 5)
            let sy = cyAtmosphereHash(seed &* 37 &+ 13)
            let h1 = cyAtmosphereHash(seed &* 59 &+ 17)
            let h2 = cyAtmosphereHash(seed &* 83 &+ 29)
            let vy = 0.013 + h1 * 0.011
            let sway = reduceMotion ? 0.0 : sin(time * (0.42 + h2 * 0.3) + h1 * 6.283) * 0.026
            let x = cyWrapUnit(sx + sway) * size.width
            let y = cyWrapUnit(sy + vy * time) * size.height
            let coreR = 1.6 + h2 * 1.15
            let haloR = coreR * 2.5
            let tint = i.isMultiple(of: 3) ? warmBase : starBase
            let haloRect = CGRect(x: x - haloR, y: y - haloR, width: haloR * 2, height: haloR * 2)
            let coreRect = CGRect(x: x - coreR, y: y - coreR, width: coreR * 2, height: coreR * 2)
            canvas.fill(Path(ellipseIn: haloRect), with: .color(tint.opacity(isLight ? 0.09 : 0.16)))
            canvas.fill(Path(ellipseIn: coreRect), with: .color(tint.opacity(isLight ? 0.28 : 0.56)))
        }

        // Layer 3 (Near): 10 larger soft-halo snow bokeh motes, slightly faster drift + soft opacity.
        for i in 0..<10 {
            let seed = 500 + i
            let sx = cyAtmosphereHash(seed &* 23 &+ 3)
            let sy = cyAtmosphereHash(seed &* 41 &+ 19)
            let h1 = cyAtmosphereHash(seed &* 67 &+ 11)
            let h2 = cyAtmosphereHash(seed &* 97 &+ 31)
            let vy = 0.026 + h1 * 0.018
            let sway = reduceMotion ? 0.0 : sin(time * (0.3 + h2 * 0.22) + h1 * 6.283) * 0.036
            let x = cyWrapUnit(sx + sway) * size.width
            let y = cyWrapUnit(sy + vy * time) * size.height
            let outerR = 7.5 + h2 * 5.5
            let midR = outerR * 0.54
            let innerR = outerR * 0.24
            let tint = i.isMultiple(of: 2) ? warmBase : starBase
            let scale = isLight ? 0.55 : 1.0
            canvas.fill(Path(ellipseIn: CGRect(x: x - outerR, y: y - outerR, width: outerR * 2, height: outerR * 2)),
                        with: .color(tint.opacity(0.075 * scale)))
            canvas.fill(Path(ellipseIn: CGRect(x: x - midR, y: y - midR, width: midR * 2, height: midR * 2)),
                        with: .color(tint.opacity(0.15 * scale)))
            canvas.fill(Path(ellipseIn: CGRect(x: x - innerR, y: y - innerR, width: innerR * 2, height: innerR * 2)),
                        with: .color(tint.opacity(0.32 * scale)))
        }
    }
}

/// PAPER (纸本): the palette's own real paper (owner decision 1, prototype `paper.js`): 乌金笺 / 牛皮纸 / 红格信笺 / 旧纸 / 宣纸.
/// Flat, quiet sheet; no vignette over the writing area (legible text, no pattern behind it).
@MainActor private struct CYPaperAtmosphereView: View {
    let look: CYThemeLook

    var body: some View {
        CYPaperTexture(paper: look.paper ?? .xuan)
    }
}

/// SURVIVAL (荒野): deep slate brushed-metal/stone gradient + horizontal grain + drifting diagonal dust/wind + dark vignette.
@MainActor private struct CYSurvivalAtmosphereView: View {
    let look: CYThemeLook
    let reduceMotion: Bool

    var body: some View {
        let isLight = look.colorScheme == .light
        let bg = look.colors.bg.swiftUIColor
        let accent = look.colors.a.swiftUIColor
        let mute = look.colors.mute.swiftUIColor
        ZStack {
            LinearGradient(
                colors: isLight
                    ? [CYRGB(hex: 0xEDF1F4).swiftUIColor, bg, CYRGB(hex: 0xCBD3DA).swiftUIColor]
                    : [CYRGB(hex: 0x1A1E22).swiftUIColor.opacity(0.85), bg, CYRGB(hex: 0x070809).swiftUIColor],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [CYRGB(hex: isLight ? 0xFFFFFF : 0x3D4952).swiftUIColor.opacity(isLight ? 0.35 : 0.22), .clear],
                center: UnitPoint(x: 0.18, y: 0.12),
                startRadius: 12,
                endRadius: 340
            )
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
                let time = reduceMotion ? 0.0 : context.date.timeIntervalSinceReferenceDate
                Canvas { canvas, size in
                    drawSurvivalLayer(canvas: &canvas, size: size, time: time,
                                      isLight: isLight, mute: mute, accent: accent)
                }
            }
            RadialGradient(
                colors: [.clear, Color.black.opacity(isLight ? 0.14 : 0.44)],
                center: .center,
                startRadius: 120,
                endRadius: 500
            )
        }
    }

    private func drawSurvivalLayer(
        canvas: inout GraphicsContext,
        size: CGSize,
        time: Double,
        isLight: Bool,
        mute: Color,
        accent: Color
    ) {
        let grainColor = isLight ? look.colors.ink.swiftUIColor : Color.white
        // Subtle horizontal brushed-metal / weathered stone grain.
        for i in 0..<84 {
            let x = cyAtmosphereHash(i &* 19 &+ 7) * size.width
            let y = cyAtmosphereHash(i &* 31 &+ 13) * size.height
            let len = 28.0 + cyAtmosphereHash(i &* 47 &+ 3) * 96.0
            let alpha = 0.025 + cyAtmosphereHash(i &* 67 &+ 11) * 0.035
            var stroke = Path()
            stroke.move(to: CGPoint(x: x, y: y))
            stroke.addLine(to: CGPoint(x: x + len, y: y))
            canvas.stroke(stroke, with: .color(grainColor.opacity(alpha)), lineWidth: 0.6)
        }

        // Drifting diagonal wind streaks.
        for i in 0..<12 {
            let seed = 300 + i
            let sx = cyAtmosphereHash(seed &* 23 &+ 5)
            let sy = cyAtmosphereHash(seed &* 41 &+ 17)
            let h = cyAtmosphereHash(seed &* 61 &+ 9)
            let x = cyWrapUnit(sx + (0.06 + h * 0.035) * time) * size.width
            let y = cyWrapUnit(sy + (0.016 + h * 0.012) * time) * size.height
            let len = 22.0 + h * 34.0
            var streak = Path()
            streak.move(to: CGPoint(x: x, y: y))
            streak.addLine(to: CGPoint(x: x + len, y: y + len * 0.28))
            canvas.stroke(streak, with: .color(mute.opacity(isLight ? 0.14 : 0.16)), lineWidth: 0.8)
        }

        // Drifting diagonal dust / ember motes.
        for i in 0..<34 {
            let seed = 600 + i
            let sx = cyAtmosphereHash(seed &* 17 &+ 11)
            let sy = cyAtmosphereHash(seed &* 37 &+ 23)
            let h1 = cyAtmosphereHash(seed &* 53 &+ 3)
            let h2 = cyAtmosphereHash(seed &* 79 &+ 19)
            let x = cyWrapUnit(sx + (0.032 + h1 * 0.034) * time) * size.width
            let y = cyWrapUnit(sy + (0.012 + h2 * 0.016) * time) * size.height
            let r = 0.9 + h2 * 1.6
            let tint = i.isMultiple(of: 7) ? accent : mute
            let alpha = (isLight ? 0.22 : 0.34) * (0.45 + 0.55 * h1)
            canvas.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                        with: .color(tint.opacity(alpha)))
        }
    }
}

/// CYBER (赛博): deep midnight cyan-black + ultra-fine neon micro-grid / scanlines + top cyan/magenta glow + rising data motes.
@MainActor private struct CYCyberAtmosphereView: View {
    let look: CYThemeLook
    let reduceMotion: Bool

    var body: some View {
        let isLight = look.colorScheme == .light
        let bg = look.colors.bg.swiftUIColor
        let neonA = look.colors.a.swiftUIColor
        let neonB = look.colors.b.swiftUIColor
        ZStack {
            LinearGradient(
                colors: isLight
                    ? [bg, CYRGB(hex: 0xDCDEE4).swiftUIColor, bg]
                    : [CYRGB(hex: 0x050C12).swiftUIColor, bg, CYRGB(hex: 0x06060B).swiftUIColor],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [neonB.opacity(isLight ? 0.1 : 0.16), .clear],
                center: UnitPoint(x: 0.16, y: 0.06),
                startRadius: 8,
                endRadius: 320
            )
            RadialGradient(
                colors: [CYRGB(hex: 0xFF2E88).swiftUIColor.opacity(isLight ? 0.06 : 0.11), .clear],
                center: UnitPoint(x: 0.86, y: 0.08),
                startRadius: 8,
                endRadius: 290
            )
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
                let time = reduceMotion ? 0.0 : context.date.timeIntervalSinceReferenceDate
                Canvas { canvas, size in
                    drawCyberLayer(canvas: &canvas, size: size, time: time,
                                   isLight: isLight, neonA: neonA, neonB: neonB)
                }
            }
        }
    }

    private func drawCyberLayer(
        canvas: inout GraphicsContext,
        size: CGSize,
        time: Double,
        isLight: Bool,
        neonA: Color,
        neonB: Color
    ) {
        // Ultra-fine neon micro-grid.
        let gridStep: CGFloat = 28
        var grid = Path()
        var gx: CGFloat = 0
        while gx <= size.width {
            grid.move(to: CGPoint(x: gx, y: 0))
            grid.addLine(to: CGPoint(x: gx, y: size.height))
            gx += gridStep
        }
        var gy: CGFloat = 0
        while gy <= size.height {
            grid.move(to: CGPoint(x: 0, y: gy))
            grid.addLine(to: CGPoint(x: size.width, y: gy))
            gy += gridStep
        }
        canvas.stroke(grid, with: .color(neonB.opacity(isLight ? 0.06 : 0.055)), lineWidth: 0.5)

        // Subtle horizontal scanlines.
        var scan = Path()
        var sy: CGFloat = 0
        while sy <= size.height {
            scan.move(to: CGPoint(x: 0, y: sy))
            scan.addLine(to: CGPoint(x: size.width, y: sy))
            sy += 5
        }
        let scanColor = isLight ? look.colors.ink.swiftUIColor.opacity(0.03) : Color.black.opacity(0.12)
        canvas.stroke(scan, with: .color(scanColor), lineWidth: 0.5)

        // Slowly rising luminous data motes.
        for i in 0..<28 {
            let seed = 800 + i
            let sx = cyAtmosphereHash(seed &* 19 &+ 3)
            let sy0 = cyAtmosphereHash(seed &* 43 &+ 17)
            let h1 = cyAtmosphereHash(seed &* 67 &+ 11)
            let h2 = cyAtmosphereHash(seed &* 89 &+ 29)
            let vy = -(0.014 + h1 * 0.022)
            let x = sx * size.width
            let y = cyWrapUnit(sy0 + vy * time) * size.height
            let tint = i.isMultiple(of: 3) ? neonA : neonB
            let alpha = (isLight ? 0.34 : 0.52) * (0.45 + 0.55 * h2)
            let tailLen = 8.0 + h1 * 14.0
            var tail = Path()
            tail.move(to: CGPoint(x: x, y: y))
            tail.addLine(to: CGPoint(x: x, y: y + tailLen))
            canvas.stroke(tail, with: .color(tint.opacity(alpha * 0.35)), lineWidth: 1)
            let dot = CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4)
            canvas.fill(Path(dot), with: .color(tint.opacity(alpha)))
        }
    }
}

/// Moonly-inspired subtle glowing story divider that adapts to the current `CYThemeLook`.
struct CYStoryGlowDivider: View {
    @Environment(\.cyThemeLook) private var look

    var body: some View {
        let style = look?.style
        let accent = look?.colors.a.swiftUIColor ?? Color.white
        let lineColor: Color = {
            guard let look else { return Color(uiColor: .separator) }
            switch look.style {
            case .stardust: return look.colors.a.swiftUIColor.opacity(0.45)
            case .paper: return look.colors.ink.swiftUIColor.opacity(0.24)
            case .survival: return look.colors.mute.swiftUIColor.opacity(0.36)
            case .cyber: return look.colors.b.swiftUIColor.opacity(0.55)
            }
        }()
        let ornamentColor: Color = {
            guard let look else { return Color.white.opacity(0.45) }
            switch look.style {
            case .stardust: return accent.opacity(0.85)
            case .paper: return accent.opacity(0.55)
            case .survival: return accent.opacity(0.6)
            case .cyber: return look.colors.b.swiftUIColor.opacity(0.9)
            }
        }()
        let hasGlow = style == .stardust || style == .cyber

        HStack(spacing: CYSpacing.sm) {
            LinearGradient(colors: [.clear, lineColor], startPoint: .leading, endPoint: .trailing)
                .frame(height: 1)
            Group {
                if style == .cyber || style == .survival {
                    Rectangle().fill(ornamentColor).frame(width: 4, height: 4)
                } else {
                    Rectangle().fill(ornamentColor).frame(width: 4.5, height: 4.5).rotationEffect(.degrees(45))
                }
            }
            .shadow(color: hasGlow ? ornamentColor.opacity(0.65) : .clear, radius: hasGlow ? 5 : 0)
            LinearGradient(colors: [lineColor, .clear], startPoint: .leading, endPoint: .trailing)
                .frame(height: 1)
        }
        .frame(maxWidth: 220)
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYSpacing.md)
        .accessibilityHidden(true)
    }
}
