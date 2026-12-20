import CheinAssets
import CheinDesign
import SwiftUI

// .op-wrap and .op-bar, including the 16 pt spacer already supplied by PlayScreen.
extension PlayMeasure {
    static let visitTop: CGFloat = 100 - CheinSpace.cardGap
    static let visitSmallGap: CGFloat = 8
    static let visitInset: CGFloat = 12
    static let visitGap: CGFloat = 14
    static let visitActionsTop: CGFloat = CheinSpace.side + visitInset // 14 gap + 16 margin + 12 padding = 42
    static let visitActionGap: CGFloat = 10
}

struct VisitNotice: View {
    let zh: String
    var en: String?
    let role: Ink
    let system: String

    var body: some View {
        HStack(spacing: PlayMeasure.visitSmallGap) {
            Image(systemName: system)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(role.color)
                .accessibilityHidden(true)
            Txt(zh, en: en, style: .footnote, role: role)
        }
        .padding(.horizontal, PlayMeasure.visitGap)
        .padding(.vertical, PlayMeasure.visitInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(role.color.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
    }
}

/// Prototype `data-busy`: the button stays, a spinner joins its label for 0.9 s,
/// then the follow-up runs with a `success` haptic (proto.js run loop).
struct FidBBusyButton: View {
    @Environment(\.cheinLang) private var lang
    let zh: String
    var kind: CheinButton.Kind = .primary
    var small = false
    let action: () -> Void
    @State private var busy = false
    @State private var done = 0
    @State private var taps = 0

    init(_ zh: String, kind: CheinButton.Kind = .primary, small: Bool = false, action: @escaping () -> Void) {
        self.zh = zh
        self.kind = kind
        self.small = small
        self.action = action
    }

    @ViewBuilder var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            busy = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                busy = false
                done += 1
                action()
            }
        } label: {
            HStack(spacing: CheinSpace.cardGap / 2) {
                Text(L20Copy.s(zh).text(lang))
                    .font(.chein(small ? .subhead : .body, weight: .semibold))
                if busy {
                    FidBSpinner(tint: kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(CheinMotion.pop, value: busy)
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, small ? CheinSpace.side : 0)
            .frame(maxWidth: small ? nil : .infinity, minHeight: small ? CheinHit.minimum : CheinSpace.cta)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(FidBPressStyle())
        .allowsHitTesting(!busy)
        .cheinHaptic(.light, trigger: taps)
        .cheinHaptic(.success, trigger: done)
        .accessibilityValue(Text(busy ? L20Copy.s("处理中").text(lang) : ""))
    }
}

fileprivate struct FidBPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Small 18 pt ring used inside busy buttons (`.btn.busy::after`).
struct FidBSpinner: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    let tint: Color
    @State private var turn = false

    @ViewBuilder var body: some View {
        Circle()
            .trim(from: 0, to: 0.75)
            .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            .frame(width: CheinRadius.m + 2, height: CheinRadius.m + 2)
            .rotationEffect(.degrees(turn && !reduce ? 360 : 0))
            .animation(reduce ? nil : CheinMotion.push.repeatForever(autoreverses: false), value: turn)
            .onAppear { turn = true }
            .accessibilityHidden(true)
    }
}

/// Status tag: tinted capsule like `.op-tag.ok/.warn/.err`.
struct FidBTag: View {
    let zh: String
    let tone: Ink

    @ViewBuilder var body: some View {
        Txt(zh, style: .caption, weight: .semibold, role: tone)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs / 2)
            .background(tone.color.opacity(0.16), in: CheinRadius.continuous(CheinRadius.xs))
    }
}

/// Station map for arrival: dashed/green radius ring, red numbered pin, blue me-dot with an accuracy halo
/// sized from the fix (min(160, max(24, acc × 1.4))). The dot glides between fixes like `.op-me` (1 s ease).
struct FidBArrivalMap: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    let fix: ArrivalFix

    private var halo: CGFloat { min(160, max(24, CGFloat(fix.accuracy) * 1.4)) }
    private var ring: CGFloat { 160 }

    @ViewBuilder var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                ZStack {
                    CheinPicture("gameplay/map-9914601-dark.jpg")
                        .frame(width: geo.size.width, height: geo.size.height)
                    Circle()
                        .fill(fix.highlight ? CheinColor.success.opacity(0.12) : .clear)
                        .overlay {
                            Circle().stroke(
                                fix.highlight ? CheinColor.success : CheinColor.textSecondary,
                                style: StrokeStyle(lineWidth: fix.highlight ? 2 : 1.5, dash: fix.highlight ? [] : [5, 4])
                            )
                        }
                        .overlay {
                            if fix.highlight {
                                Circle().stroke(CheinColor.success.opacity(0.08), lineWidth: 6).padding(-6)
                            }
                        }
                        .frame(width: ring, height: ring)
                        .position(x: geo.size.width / 2, y: geo.size.height * 0.48)
                        .animation(CheinMotion.pop, value: fix.highlight)
                    VStack(spacing: 4) {
                        Text("3")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(CheinColor.collectionInk, in: Circle())
                            .overlay { Circle().stroke(CheinColor.textPrimary, lineWidth: 3) }
                        Txt(Arrivals.station, style: .caption, weight: .semibold)
                            .padding(.horizontal, CheinRadius.xs)
                            .padding(.vertical, 2)
                            .background(CheinColor.ground.opacity(0.6), in: CheinRadius.continuous(CheinRadius.xs))
                    }
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.48 - 34)
                    ZStack {
                        // The reference's own-location puck is the map's location blue, not the accent.
                        Circle()
                            .fill(FidBLocation.puck.opacity(0.18))
                            .overlay { Circle().stroke(FidBLocation.puck.opacity(0.45), lineWidth: 1) }
                            .frame(width: halo, height: halo)
                        Circle()
                            .fill(FidBLocation.puck)
                            .frame(width: CheinSpace.side, height: CheinSpace.side)
                            .overlay { Circle().stroke(CheinColor.textPrimary, lineWidth: 3) }
                    }
                    .position(x: geo.size.width * fix.x, y: geo.size.height * fix.y)
                    .animation(reduce ? nil : CheinMotion.push, value: fix.x)
                    .animation(reduce ? nil : CheinMotion.push, value: fix.y)
                    .animation(reduce ? nil : CheinMotion.push, value: fix.accuracy)
                    LinearGradient(
                        stops: [
                            .init(color: CheinColor.ground.opacity(0.35), location: 0),
                            .init(color: CheinColor.ground.opacity(0), location: 0.3),
                            .init(color: CheinColor.ground.opacity(0), location: 0.65),
                            .init(color: CheinColor.ground, location: 1)
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                }
            }
            .frame(height: 300)
            .frame(maxWidth: .infinity)
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L20Copy.both("站点地图：\(Arrivals.station)，你距离 \(fix.meters) 米", "Map of \(L20Copy.s(Arrivals.station).en), \(fix.meters) m away").text(lang)))
            HStack(spacing: CheinRadius.xs) {
                Circle().fill(fix.tone.color).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                    .accessibilityHidden(true)
                Text(L20Copy.both("距离 \(fix.meters) m · 精度 ±\(fix.accuracy) m · ", "\(fix.meters) m away · accuracy ±\(fix.accuracy) m · ").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                + Text(L20Copy.s(fix.tag).text(lang))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .contentTransition(.numericText())
            .animation(CheinMotion.push, value: fix.meters)
            .padding(.horizontal, CheinRadius.m - 2)
            .frame(minHeight: 36)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
            .overlay { CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5) }
            .padding(.top, PlayMeasure.visitGap - 34)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.updatesFrequently)
        }
    }
}

/// Faint street grid (kept for offline previews of the map tile).
fileprivate struct FidBMapGrid: View {
    @ViewBuilder var body: some View {
        Canvas { ctx, size in
            var path = Path()
            let step: CGFloat = 46
            var x: CGFloat = -size.height
            while x < size.width {
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height * 0.6, y: 0))
                x += step
            }
            var y: CGFloat = 12
            while y < size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y - 18))
                y += step * 1.3
            }
            ctx.stroke(path, with: .color(CheinColor.textTertiary.opacity(0.35)), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

/// Dimmed camera viewfinder backdrop (`.op-cam` with saturate .8 / brightness .7) — no live feed in fixtures.
struct FidBCameraBackdrop: View {
    var torch = false

    @ViewBuilder var body: some View {
        ZStack {
            CheinColor.ground
            CheinPicture("fe-night.jpg")
                .saturation(0.8)
                .overlay(CheinColor.ground.opacity(0.3))
            if torch {
                RadialGradient(colors: [CheinColor.primaryFill.opacity(0.18), .clear], center: UnitPoint(x: 0.5, y: 0.42), startRadius: 0, endRadius: 260)
                    .transition(.opacity)
            }
        }
        .animation(CheinMotion.glass, value: torch)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Reference-score ring that fills in on appear (conic `--v` × 3.6°).
struct FidBScoreRing: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    let score: Int
    let pass: Bool
    @State private var shown: CGFloat = 0

    @ViewBuilder var body: some View {
        ZStack {
            Circle().fill(CheinColor.secondaryFill)
            Circle()
                .trim(from: 0, to: shown)
                .stroke(pass ? CheinColor.success : CheinColor.warning, style: StrokeStyle(lineWidth: 7))
                .rotationEffect(.degrees(-90))
                .padding(3.5)
            Circle().fill(CheinColor.surface).padding(7)
            Text("\(score)")
                .font(.chein(.title2, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
        }
        .frame(width: 86, height: 86)
        .onAppear {
            let target = CGFloat(score) / 100
            if reduce { shown = target } else { withAnimation(CheinMotion.push.delay(0.1)) { shown = target } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L20Copy.both("参考分 \(score) 分，满分 100", "Reference score \(score) out of 100").text(lang)))
    }
}

/// `inputmode="numeric"` on iOS; no-op on macOS test builds.
struct FidBNumberPad: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        return content.keyboardType(.numberPad)
        #else
        return content
        #endif
    }
}

/// Lane-private location colour (kit request K-G8-1: a map location / nav route token in CheinDesign).
enum FidBLocation {
    static let puck = Color(red: 10 / 255, green: 132 / 255, blue: 255 / 255)
}
