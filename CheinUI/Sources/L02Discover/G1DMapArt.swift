import SwiftUI
import CheinDesign

// search-map art per the approved reference (handoff/parity-ref-1220/all/search-map.jpg, proto H.mapSvg +
// zzz-a1-1219f.js `.mk span{background:#B8281F;color:#FFF3EA;border-radius:6px}`): the cool night base with blue
// water, red seal diamonds for every marker and the blue "me" dot with its white ring. Colours are built from the
// kit tokens (seal, onSeal, discBlue, success, ink) so no literal colours live here.

enum G1DMapInk {
    /// `#16181d` base: the player ground with a faint cool cast.
    static let base = CheinPaper.discBlue.opacity(0.035)
    /// `#1d3550` creek + river.
    static let water = CheinPaper.discBlue.opacity(0.22)
    /// `#1c2d22` parks.
    static let park = CheinColor.success.opacity(0.12)
    /// `#2a2d34` street grid / `#3a3e47` arterials (neutral greys laid over the ground).
    static let street = Color.white.opacity(0.075)
    static let arterial = Color.white.opacity(0.14)
    /// `#6d717b` street names.
    static let label = Color.white.opacity(0.4)
}

/// The prototype's fake map (H.mapSvg): river, creek, two parks, a street grid, two arterials and street names.
struct G1DBaseMap: View {
    let lang: CheinLang

    private static let box = CGSize(width: 560, height: 1050)

    var body: some View {
        Canvas { ctx, size in
            let box = Self.box
            let scale = max(size.width / box.width, size.height / box.height)
            ctx.translateBy(x: (size.width - box.width * scale) / 2, y: (size.height - box.height * scale) / 2)
            ctx.scaleBy(x: scale, y: scale)
            let all = Path(CGRect(origin: .zero, size: box))
            ctx.fill(all, with: .color(CheinColor.ground))
            ctx.fill(all, with: .color(G1DMapInk.base))
            ctx.fill(Self.creek, with: .color(G1DMapInk.water))
            ctx.fill(Self.river, with: .color(G1DMapInk.water))
            ctx.fill(Path(ellipseIn: CGRect(x: 100, y: 572, width: 140, height: 96)), with: .color(G1DMapInk.park))
            ctx.fill(Path(ellipseIn: CGRect(x: 298, y: 784, width: 104, height: 72)), with: .color(G1DMapInk.park))
            ctx.stroke(Self.streets, with: .color(G1DMapInk.street), style: StrokeStyle(lineWidth: 10, lineCap: .round))
            ctx.stroke(Self.arterials, with: .color(G1DMapInk.arterial), style: StrokeStyle(lineWidth: 16, lineCap: .round))
            for label in Self.labels {
                let text = Text(label.0.l02(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(G1DMapInk.label)
                var layer = ctx
                layer.translateBy(x: label.1.x, y: label.1.y)
                if label.2 != 0 { layer.rotate(by: .degrees(label.2)) }
                layer.draw(text, at: .zero, anchor: .bottomLeading)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private static let labels: [(CheinCopy, CGPoint, Double)] = [
        (CheinCopy(zh: "苏州河", en: "Suzhou Creek"), CGPoint(x: 300, y: 320), 0),
        (CheinCopy(zh: "黄浦江", en: "Huangpu River"), CGPoint(x: 440, y: 470), 80),
        (CheinCopy(zh: "复兴公园", en: "Fuxing Park"), CGPoint(x: 130, y: 660), 0),
        (CheinCopy(zh: "延安中路", en: "Yan'an Middle Road"), CGPoint(x: 40, y: 550), 0),
        (CheinCopy(zh: "北京西路", en: "West Beijing Road"), CGPoint(x: 270, y: 150), 0),
        (CheinCopy(zh: "人民路", en: "Renmin Road"), CGPoint(x: 390, y: 690), 0),
        (CheinCopy(zh: "淮海中路", en: "Huaihai Middle Road"), CGPoint(x: 128, y: 890), 0)
    ]

    private static var creek: Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 330))
        p.addCurve(to: CGPoint(x: 300, y: 330), control1: CGPoint(x: 120, y: 300), control2: CGPoint(x: 210, y: 360))
        p.addCurve(to: CGPoint(x: 560, y: 300), control1: CGPoint(x: 390, y: 300), control2: CGPoint(x: 470, y: 260))
        p.addLine(to: CGPoint(x: 560, y: 340))
        p.addCurve(to: CGPoint(x: 300, y: 372), control1: CGPoint(x: 470, y: 300), control2: CGPoint(x: 400, y: 380))
        p.addCurve(to: CGPoint(x: 0, y: 372), control1: CGPoint(x: 200, y: 364), control2: CGPoint(x: 120, y: 340))
        p.closeSubpath()
        return p
    }

    private static var river: Path {
        var p = Path()
        p.move(to: CGPoint(x: 410, y: 0))
        p.addCurve(to: CGPoint(x: 470, y: 520), control1: CGPoint(x: 400, y: 160), control2: CGPoint(x: 430, y: 330))
        p.addCurve(to: CGPoint(x: 500, y: 1050), control1: CGPoint(x: 510, y: 710), control2: CGPoint(x: 520, y: 860))
        p.addLine(to: CGPoint(x: 540, y: 1050))
        p.addCurve(to: CGPoint(x: 500, y: 520), control1: CGPoint(x: 560, y: 860), control2: CGPoint(x: 510, y: 680))
        p.addCurve(to: CGPoint(x: 450, y: 0), control1: CGPoint(x: 490, y: 360), control2: CGPoint(x: 440, y: 160))
        p.closeSubpath()
        return p
    }

    private static var streets: Path {
        var p = Path()
        for y in [160.0, 480, 700, 900] {
            p.move(to: CGPoint(x: 0, y: y))
            p.addLine(to: CGPoint(x: 560, y: y))
        }
        for x in [120.0, 260, 380] {
            p.move(to: CGPoint(x: x, y: 0))
            p.addLine(to: CGPoint(x: x, y: 1050))
        }
        p.move(to: CGPoint(x: 0, y: 260))
        p.addLine(to: CGPoint(x: 560, y: 600))
        p.move(to: CGPoint(x: 60, y: 1050))
        p.addLine(to: CGPoint(x: 520, y: 0))
        return p
    }

    private static var arterials: Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 560))
        p.addCurve(to: CGPoint(x: 560, y: 520), control1: CGPoint(x: 180, y: 540), control2: CGPoint(x: 300, y: 600))
        p.move(to: CGPoint(x: 200, y: 0))
        p.addCurve(to: CGPoint(x: 240, y: 1050), control1: CGPoint(x: 220, y: 300), control2: CGPoint(x: 180, y: 700))
        return p
    }
}

/// `.me`: 18 pt blue dot, 3 pt white ring, 2 s pulse (box-shadow 0 → 22 pt over 70 % of the cycle).
struct G1DMeDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let period = CheinUndo.window / 2
            let phase = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
            let grow = reduceMotion ? 0 : CGFloat(min(1, phase / 0.7))
            ZStack {
                Circle()
                    .fill(CheinPaper.discBlue.opacity(0.5 * Double(1 - grow)))
                    .frame(width: L02MCMetric.dot + L02MCMetric.ring * 2 * grow, height: L02MCMetric.dot + L02MCMetric.ring * 2 * grow)
                Circle()
                    .fill(CheinPaper.discBlue)
                    .frame(width: L02MCMetric.dot, height: L02MCMetric.dot)
                    .overlay(Circle().stroke(Color.white, lineWidth: 3))
            }
            .frame(width: L02MCMetric.dot + L02MCMetric.ring * 2, height: L02MCMetric.dot + L02MCMetric.ring * 2)
        }
        .allowsHitTesting(false)
    }
}

/// `.mk span` on the A1 search map: a 38 pt square with 6 pt corners turned 45° (a seal-red diamond), the
/// cream glyph upright, with the prototype's drop shadow. Events and merchants share the colour; the glyph differs.
struct G1DMapDiamond: View {
    let symbol: String

    var body: some View {
        L02Glyph(symbol, .subhead, weight: .bold)
            .foregroundStyle(CheinPaper.onSeal)
            .frame(width: L02MCMetric.pin, height: L02MCMetric.pin)
            // u3-allin-1226: the glyph of a fixed 38 pt diamond caps at .xxxLarge, so AX5 keeps it inside the pin.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(CheinPaper.seal)
                    .rotationEffect(.degrees(45))
                    .shadow(color: CheinColor.ground.opacity(0.45), radius: 7, y: 6)
            }
            .accessibilityHidden(true)
    }
}

/// Map marker (`.mk`): drops in with the spring (staggered 80 ms, 60 ms after 搜索这片区域); the selected marker
/// grows to 1.25× on the spring. Same behaviour as L02MCPin, A1 diamond body.
struct G1DMapPin: View {
    let merchant: Bool
    let selected: Bool
    let index: Int
    let stagger: UInt64
    let token: Int
    let label: String
    /// The glyph; nil: the shop or the event flag.
    var symbol: String? = nil
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            G1DMapDiamond(symbol: symbol ?? (merchant ? "storefront.fill" : "flag.fill"))
                .frame(width: CheinHit.minimum + 8, height: CheinHit.minimum + 8)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.9))
        .scaleEffect(selected ? 1.25 : 1)
        .animation(reduceMotion ? nil : CheinMotion.pop, value: selected)
        .offset(y: landed ? 0 : -L02MCMetric.pin * 0.6)
        .opacity(landed ? 1 : 0)
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .task(id: token) {
            var tx = Transaction()
            tx.disablesAnimations = true
            // Reduce Motion: the marker is simply there, without the drop.
            if reduceMotion {
                withTransaction(tx) { landed = true }
                return
            }
            withTransaction(tx) { landed = false }
            try? await Task.sleep(nanoseconds: UInt64(index) * stagger)
            withAnimation(CheinMotion.pop) { landed = true }
        }
    }
}
