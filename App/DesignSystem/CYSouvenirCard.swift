import SwiftUI

// Per-look souvenir card for the finish (wave 2 parity with the prototype `finale.js` and the mini-program looks lane
// `chapter-flip/card.wxs`): one card per look — 星尘 a star chart, 纸本 a paper keepsake with a seal, 末世 a weather
// pass, 城市 a transit ticket — with the run's facts on the back.
// Tap flips it. A drag turns it under the finger (rotateY / a little rotateX); on release it settles on the nearer face
// with the standard spring (400 / 30), carrying the drag's velocity. A foil highlight follows the finger. No sound: one
// light haptic when a flip lands. Reduce Motion: tap cross-fades between faces, no drag turn. Reduce Transparency:
// no foil.

/// Pure model of the card's turn, so the settle rule can be unit-tested.
struct CYSouvenirCardTurn: Equatable {
    /// Degrees round the vertical axis; 0 = front, 180 = back (any multiple of 360 added).
    var angle: Double = 0

    /// Points of horizontal drag per degree of turn.
    static let pointsPerDegree: Double = 1.1

    /// Showing the back when the turn (mod 360) is past 90°.
    var showsBack: Bool {
        let a = (angle.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        return a > 90 && a < 270
    }

    /// The face to settle on: projected by the release velocity (deg/s × 0.15 s), rounded to the nearest 180°.
    static func settle(from angle: Double, velocity: Double) -> Double {
        let projected = angle + velocity * 0.15
        return (projected / 180).rounded() * 180
    }
}

struct CYSouvenirCard: View {
    let look: CYThemeLook
    let title: String
    var subtitle: String? = nil
    var stats: [CYStoryStat] = []
    var dateText: String = ""
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.locale) private var locale
    @State private var turn = CYSouvenirCardTurn()
    @State private var dragBase: Double?
    @State private var tilt: Double = 0
    @State private var foil = UnitPoint(x: 0.3, y: 0.2)
    @State private var flips = 0

    var body: some View {
        ZStack {
            face(back: false)
                .opacity(turn.showsBack ? 0 : 1)
            face(back: true)
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                .opacity(turn.showsBack ? 1 : 0)
        }
        .aspectRatio(0.66, contentMode: .fit)
        .frame(maxWidth: 300)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : turn.angle), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : tilt), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
        .shadow(color: .black.opacity(0.35), radius: 24, y: 14)
        .contentShape(Rectangle())
        .onTapGesture { flip() }
        .gesture(reduceMotion ? nil : drag)
        .cyFeedback(.snap, trigger: flips)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: accessibilityText))
        .accessibilityHint(Text("souvenir.card.flipHint"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { flip() }
        .accessibilityIdentifier("souvenir.card")
    }

    private var accessibilityText: String {
        LocaleDisplay.list([title, subtitle ?? ""] + stats.compactMap { $0.value }, locale: locale)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                let base = dragBase ?? turn.angle
                if dragBase == nil { dragBase = base }
                // Follows the finger 1:1 (no animation while dragging).
                var transaction = Transaction(); transaction.disablesAnimations = true
                withTransaction(transaction) {
                    turn.angle = base + value.translation.width / CYSouvenirCardTurn.pointsPerDegree
                    tilt = max(-12, min(12, -value.translation.height / 14))
                    foil = UnitPoint(x: max(0, min(1, value.location.x / 300)), y: max(0, min(1, value.location.y / 450)))
                }
            }
            .onEnded { value in
                let velocity = value.velocity.width / CYSouvenirCardTurn.pointsPerDegree
                let target = CYSouvenirCardTurn.settle(from: turn.angle, velocity: velocity)
                let changed = (target / 180).rounded() != ((dragBase ?? 0) / 180).rounded()
                dragBase = nil
                withAnimation(CYMotion.springStandard) { turn.angle = target; tilt = 0 }
                if changed { flips += 1 }
            }
    }

    private func flip() {
        let target = ((turn.angle / 180).rounded() + 1) * 180
        withAnimation(reduceMotion ? CYMotion.fade : CYMotion.springStandard) { turn.angle = target }
        flips += 1
    }

    // MARK: Faces

    @ViewBuilder private func face(back: Bool) -> some View {
        let colors = look.colors
        let shape = RoundedRectangle(cornerRadius: max(6, look.cardRadius), style: .continuous)
        ZStack {
            ground.clipShape(shape)
            if back { backContent } else { frontContent }
            if !reduceTransparency {
                RadialGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0)], center: foil, startRadius: 0, endRadius: 220)
                    .blendMode(.plusLighter)
                    .clipShape(shape)
                    .allowsHitTesting(false)
            }
        }
        .foregroundStyle(colors.ink.swiftUIColor)
    }

    @ViewBuilder private var ground: some View {
        let colors = look.colors
        switch look.style {
        case .paper:
            CYPaperTexture(paper: look.paper ?? .wujin)
        case .cyber:
            ZStack(alignment: .leading) {
                colors.card.swiftUIColor
                // Transit-ticket line stripe down the left edge.
                colors.a.swiftUIColor.frame(width: 14)
            }
        case .survival:
            LinearGradient(colors: [colors.mute.swiftUIColor.opacity(0.7), colors.bg.swiftUIColor], startPoint: .top, endPoint: .bottom)
        case .stardust:
            if look.isXmas {
                CYKnitTexture(yoke: true)
            } else {
                ZStack {
                    LinearGradient(colors: [colors.card.swiftUIColor, colors.bg.swiftUIColor], startPoint: .topLeading, endPoint: .bottomTrailing)
                    CYSouvenirStars(color: colors.a.swiftUIColor)
                }
            }
        }
    }

    private var emblem: String {
        switch look.style {
        case .stardust: return look.isXmas ? "tree" : "sparkles"
        case .paper: return "seal"
        case .survival: return "cloud.bolt"
        case .cyber: return "tram"
        }
    }

    private var frontContent: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            HStack {
                Text("souvenir.card.kicker").cyText(.caption).opacity(0.7)
                Spacer()
                if look.style == .paper {
                    CYGateSeal(text: "城瘾").frame(width: 40, height: 40).rotationEffect(.degrees(-4))
                } else {
                    Image(systemName: emblem).font(.title2).foregroundStyle(look.colors.a.swiftUIColor)
                }
            }
            Spacer(minLength: 0)
            Text(verbatim: title).cyText(.pageTitle).fixedSize(horizontal: false, vertical: true)
            if let subtitle, !subtitle.isEmpty {
                Text(verbatim: subtitle).cyText(.meta).opacity(0.8)
            }
            if !dateText.isEmpty {
                Text(verbatim: dateText).cyText(.caption, monospacedDigit: true).opacity(0.7)
            }
        }
        .padding(CYSpacing.lg)
        .padding(.leading, look.style == .cyber ? 14 : 0)
    }

    private var backContent: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            Text("souvenir.card.back").cyText(.caption).opacity(0.7)
            ForEach(stats.filter { $0.value != nil }) { stat in
                HStack(alignment: .firstTextBaseline) {
                    Text(LocalizedStringKey(stat.key)).cyText(.meta).opacity(0.8)
                    Spacer()
                    Text(verbatim: stat.value ?? "").cyText(.numericTitle, monospacedDigit: true)
                }
            }
            Spacer(minLength: 0)
            Text(verbatim: title).cyText(.caption).opacity(0.7).lineLimit(2)
        }
        .padding(CYSpacing.lg)
        .padding(.leading, look.style == .cyber ? 14 : 0)
    }
}

/// A fixed field of small stars (seeded, so the card looks the same every time).
struct CYSouvenirStars: View {
    let color: Color
    var body: some View {
        Canvas { context, size in
            var seed: UInt64 = 0x5EED
            func next() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 33) / Double(1 << 31) }
            for _ in 0..<48 {
                let point = CGPoint(x: next() * size.width, y: next() * size.height)
                let r = 0.6 + next() * 1.6
                context.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
                             with: .color(color.opacity(0.25 + next() * 0.5)))
            }
        }
        .accessibilityHidden(true)
    }
}
