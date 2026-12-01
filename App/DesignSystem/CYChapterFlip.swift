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
    @QuestifyReduceMotion private var reduceMotion
    @State private var entered = false
    @State private var leaving = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [CYNight.ink0, CYNight.indigo], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Spacer(minLength: 0)
                Text(verbatim: number == 0 ? "00" : String(format: "%02d", number))
                    .font(.system(size: 120, weight: .heavy, design: .rounded)).monospacedDigit()
                    .foregroundStyle(.white.opacity(0.92))
                    .offset(y: entered || reduceMotion ? 0 : -24)
                    .accessibilityHidden(true)
                Group {
                    if number == 0 { Text("chapterFlip.prologue") }
                    else { Text("chapterFlip.meta \(number) \(max(total, 1))") }
                }
                .cyText(.caption)
                .foregroundStyle(.white.opacity(0.6))
                if let title, !title.isEmpty {
                    Text(verbatim: title).cyText(.pageTitle).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let subtitle, !subtitle.isEmpty {
                    Text(verbatim: subtitle).cyText(.body).foregroundStyle(.white.opacity(0.72))
                        .lineLimit(4).fixedSize(horizontal: false, vertical: true)
                }
                if number > 0, total > 1 {
                    HStack(spacing: CYSpacing.xs) {
                        ForEach(Array(1...total), id: \.self) { index in
                            Capsule()
                                .fill(index < number ? Color.white.opacity(0.55) : index == number ? CYNight.lantern : Color.white.opacity(0.14))
                                .frame(height: 4)
                        }
                    }.frame(maxWidth: 280).accessibilityHidden(true)
                }
                Spacer(minLength: 0)
                Text("chapterFlip.tapToContinue").cyText(.meta).foregroundStyle(.white.opacity(0.5))
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, CYSpacing.xxl).padding(.bottom, CYSpacing.xxl)
            .opacity(entered && !leaving ? 1 : 0)
        }
        .preferredColorScheme(.dark)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("chapterFlip.tapToContinue"))
        .accessibilityAction { finish() }
        .accessibilityIdentifier("chapterFlip.gate")
        .onAppear { withAnimation(reduceMotion ? CYMotion.fade : CYMotion.enter) { entered = true } }
        .task {
            guard let autoAdvanceAfter else { return }
            try? await Task.sleep(for: autoAdvanceAfter)
            if !Task.isCancelled { finish() }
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
    static func candidates(_ face: Face) -> [String] {
        switch face {
        case .hand: return ["LongCang-Regular"]
        case .song: return ["Songti SC", "STSongti-SC-Regular", "STSong"]
        case .kai: return ["Kaiti SC", "STKaitiSC-Regular", "STKaiti"]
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
    private static let table: [String: UInt32] = [
        "规矩": 0xB9A7FF, "窗外": 0x5CD6C8, "心": 0xFF9F80, "精密": 0x7EB6FF, "咔哒": 0xFF6B6B,
        "进程": 0xB9A7FF, "传感器": 0x5CD6C8,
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
