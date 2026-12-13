import SwiftUI
import CheinDesign
import CheinAssets

// Building blocks for `merchant-intro` (proto: home-search/merchant.js + zz-fix.js).

/// Hairline between inset-grouped rows (proto `.5px solid var(--line)`).
let l02MIHairline: CGFloat = 0.5

/// English for the sample values the prototype fills in (they are stored in Chinese, like the proto's model).
enum L02MIText {
    static let pair: [String: String] = [
        "河畔咖啡": "Riverside Coffee",
        "河畔咖啡（北苏州路店）": "Riverside Coffee (N. Suzhou Rd)",
        "南苏州路 1247 号": "1247 Nan Suzhou Rd",
        "静安区南苏州路 1247 号": "1247 South Suzhou Road, Jing'an District",
        "虹口区北苏州路 400 号": "400 N. Suzhou Rd, Hongkou",
        "上海市静安区南苏州路": "Nan Suzhou Rd, Jing'an, Shanghai",
        "静安区南苏州路 1247 号（四行仓库对面，河边第二个门）": "1247 Nan Suzhou Rd, Jing'an (opposite Sihang Warehouse, second door by the river)",
        "苏州河边的小咖啡馆，二楼能看到整条河湾。玩家到店出示核销码可兑换一杯手冲。": "A small café on Suzhou Creek; the second floor overlooks the whole bend. Show your code in store for a free pour-over.",
        "林野": "Lin Ye"
    ]

    static func value(_ zh: String, _ lang: CheinLang) -> String {
        guard lang == .en, let en = pair[zh] else { return zh }
        return en
    }
}

/// proto `@keyframes rise` — fade + 14 pt lift + .985 scale, spring, optional delay (intro button: .1 s).
struct L02MIRise: ViewModifier {
    var delay: Double = 0
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on ? 0 : CheinRadius.s + CheinRadius.xs / 4)
            .scaleEffect(on ? 1 : 0.985)
            .onAppear { withAnimation(CheinMotion.push.delay(delay)) { on = true } }
    }
}

/// proto `.ring` `@keyframes pop` — scale .4 → 1 with the bouncy spring.
struct L02MIPopIn: ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(on ? 1 : 0.4)
            .opacity(on ? 1 : 0)
            .onAppear { withAnimation(CheinMotion.pop) { on = true } }
    }
}

/// Press feedback for rows / tiles (proto `:active` background + scale).
struct L02MIPress: ButtonStyle {
    var scale: CGFloat = 0.97
    var wash = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(wash && configuration.isPressed ? CheinColor.secondaryFill.opacity(0.4) : Color.clear)
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// proto `.chip.green / .orange / .red`.
struct L02MIStatusChip: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(tint)
            .padding(.horizontal, CheinRadius.xs)
            .padding(.vertical, CheinRadius.xs / 3)
            .background(tint.opacity(0.16), in: Capsule())
            .fixedSize()
    }
}

/// proto `.mi-prog` — four segments; the segment for the step just reached fills in.
struct L02MIProgress: View {
    let step: Int
    @State private var shown = 0

    var body: some View {
        HStack(spacing: CheinRadius.xs * 0.75) {
            ForEach(1...4, id: \.self) { index in
                Capsule()
                    .fill(index <= shown ? CheinColor.primaryFill : CheinColor.secondaryFill)
                    .frame(maxWidth: .infinity)
                    .frame(height: CheinRadius.xs / 2)
            }
        }
        .onAppear {
            shown = max(0, step - 1)
            withAnimation(CheinMotion.push) { shown = step }
        }
        .onChange(of: step) { _, value in
            withAnimation(CheinMotion.push) { shown = value }
        }
    }
}

/// proto `.mi-tl` review timeline: done = green, cur = orange with halo, bad = red, waiting = grey.
struct L02MITimeline: View {
    struct Row {
        let title: CheinCopy
        let detail: CheinCopy
        let kind: String
    }

    let rows: [Row]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                item(row, last: index == rows.count - 1)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private func tint(_ kind: String) -> Color {
        switch kind {
        case "done": return CheinColor.success
        case "cur": return CheinColor.warning
        case "bad": return CheinColor.destructive
        default: return CheinColor.secondaryFill
        }
    }

    private func item(_ row: Row, last: Bool) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            VStack(spacing: 0) {
                Circle()
                    .fill(tint(row.kind))
                    .frame(width: CheinRadius.s, height: CheinRadius.s)
                    .background {
                        if row.kind == "cur" {
                            Circle()
                                .fill(CheinColor.warning.opacity(0.2))
                                .frame(width: CheinRadius.s * 2 / 3 + CheinRadius.s, height: CheinRadius.s * 2 / 3 + CheinRadius.s)
                        }
                    }
                    .padding(.top, CheinRadius.xs / 2)
                if !last {
                    Rectangle()
                        .fill(CheinColor.secondaryFill)
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: CheinRadius.s)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(row.title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(row.detail.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
            .padding(.bottom, last ? 0 : CheinSpace.side + CheinRadius.xs / 4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// proto `.sk` shimmer bar (loading state: three 52 pt bars).
struct L02MISkeleton: View {
    @State private var glow = false

    var body: some View {
        CheinRadius.continuous(CheinRadius.s)
            .fill(CheinColor.surface)
            .opacity(glow ? 1 : 0.55)
            .frame(maxWidth: .infinity)
            .frame(height: CheinSpace.cta)
            .animation(CheinMotion.glass.speed(0.25).repeatForever(autoreverses: true), value: glow)
            .onAppear { glow = true }
            .accessibilityHidden(true)
    }
}

/// proto `ui.error` / `ui.signedOut` `.state-box` (Revolut overrides): hairline card, radius 22, margin 28/16,
/// padding 32/22, gap 14; 56 pt round icon well; 20 pt bold title; 15 pt ink2 detail; a 44 pt auto-width white pill
/// (busy spinner while re-checking).
struct L02MIStateBox: View {
    let symbol: String
    let title: String
    let detail: String
    let actionTitle: String
    var busy = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        VStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.cta + CheinRadius.xs / 2, height: CheinSpace.cta + CheinRadius.xs / 2)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .l02Wrap()
            Text(detail)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .l02Wrap()
            Button {
                guard !busy else { return }
                taps += 1
                action()
            } label: {
                ZStack {
                    Text(actionTitle)
                        .font(.chein(.subhead, weight: .semibold))
                        .opacity(busy ? 0 : 1)
                    if busy {
                        ProgressView()
                            .tint(CheinColor.primaryText)
                    }
                }
                .foregroundStyle(CheinColor.primaryText)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs * 0.75)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.primaryFill, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(L02MIPress(scale: 0.96))
            .padding(.top, CheinRadius.xs / 4)
            .accessibilityLabel(Text(actionTitle))
            .cheinHaptic(.medium, trigger: taps)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs * 0.75)
        .padding(.vertical, CheinSpace.sectionTop + CheinRadius.xs / 4)
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.secondaryFill, lineWidth: l02MIHairline))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent + CheinRadius.xs / 2)
    }
}

/// White primary pill label; `busy` swaps the title for the proto `.btn.busy` spinner.
struct L02MIPillLabel: View {
    let title: String
    var busy = false
    var dim = false

    var body: some View {
        ZStack {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .opacity(busy ? 0 : 1)
            if busy {
                ProgressView()
                    .tint(CheinColor.primaryText)
            }
        }
        .foregroundStyle(CheinColor.primaryText)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
        .background(CheinColor.primaryFill, in: Capsule())
        .opacity(dim ? 0.45 : 1)
        .contentShape(Capsule())
    }
}

/// merchant.js upload samples: brand tile `index` shows `src[index % 6]`; the license is `fe-night.jpg`.
struct L02MIPhoto: View {
    let index: Int
    var license = false

    private var path: String {
        if license { return L02Pic.license }
        let pool = L02Pic.uploadSamples
        return pool[abs(index) % pool.count]
    }

    var body: some View {
        ZStack {
            CheinColor.surface
            CheinPicture(path)
        }
        .accessibilityHidden(true)
    }
}

/// proto `.mi-chipset button` — 40 pt pill, white when on, `:active` scale .94.
struct L02MIChoiceChip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(isOn ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(isOn ? CheinColor.primaryFill : CheinColor.secondaryFill.opacity(0.5), in: Capsule())
                .overlay(Capsule().stroke(isOn ? Color.clear : CheinColor.secondaryFill, lineWidth: l02MIHairline))
                .animation(CheinMotion.glass, value: isOn)
        }
        .buttonStyle(L02MIPress(scale: 0.94))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// House-style illustration from zz-fix.js `P.mInfoIllu`: a street of four shop fronts under striped awnings,
/// a moon, and a dotted player route stamped with three 印 seals. Drawn in the prototype's 402×520 viewBox
/// and scaled to fill (`xMidYMid slice`).
struct L02MIStreet: View {
    private let shops: [(Color, String)] = [
        (CheinColor.sealInk, "咖"),
        (CheinColor.warning, "书"),
        (CheinColor.accent, "茶"),
        (CheinColor.success, "花")
    ]

    var body: some View {
        Canvas { ctx, size in
            let box = CGSize(width: 402, height: 520)
            let scale = max(size.width / box.width, size.height / box.height)
            ctx.translateBy(x: (size.width - box.width * scale) / 2, y: (size.height - box.height * scale) / 2)
            ctx.scaleBy(x: scale, y: scale)
            sky(&ctx, box)
            let base: CGFloat = 380
            ctx.fill(Path(CGRect(x: 0, y: base, width: box.width, height: 140)), with: .color(CheinColor.surface))
            for (index, shop) in shops.enumerated() {
                front(&ctx, x: 22 + CGFloat(index) * 94, base: base, tint: shop.0, glyph: shop.1)
            }
            route(&ctx, base: base)
            for seal in [(CGFloat(70), CGFloat(28)), (180, 40), (290, 30)] {
                stamp(&ctx, at: CGPoint(x: seal.0, y: base + seal.1))
            }
        }
        .background(CheinColor.ground)
    }

    private func sky(_ ctx: inout GraphicsContext, _ box: CGSize) {
        let rect = CGRect(origin: .zero, size: box)
        ctx.fill(Path(rect), with: .color(CheinColor.ground))
        // `#mi-sky`: #3a2d52 → #1a1822 (.6) → #141418 — a dusk violet, mixed from the blue and seal-red tokens.
        let center = CGPoint(x: box.width / 2, y: box.height * 0.2)
        let blue = Gradient(stops: [
            .init(color: CheinColor.accent.opacity(0.24), location: 0),
            .init(color: CheinColor.accent.opacity(0.05), location: 0.6),
            .init(color: CheinColor.accent.opacity(0.02), location: 1)
        ])
        let red = Gradient(stops: [
            .init(color: CheinColor.sealInk.opacity(0.18), location: 0),
            .init(color: CheinColor.sealInk.opacity(0.04), location: 0.6),
            .init(color: CheinColor.sealInk.opacity(0.01), location: 1)
        ])
        ctx.fill(Path(rect), with: .radialGradient(blue, center: center, startRadius: 0, endRadius: box.height * 0.8))
        ctx.fill(Path(rect), with: .radialGradient(red, center: center, startRadius: 0, endRadius: box.height * 0.8))
        // moon: `<circle cx=320 cy=90 r=26 fill=#F6D88A opacity=.9>`
        let moon = Path(ellipseIn: CGRect(x: 294, y: 64, width: 52, height: 52))
        ctx.fill(moon, with: .color(CheinColor.textPrimary.opacity(0.9)))
        ctx.fill(moon, with: .color(CheinColor.warning.opacity(0.35)))
    }

    private func front(_ ctx: inout GraphicsContext, x: CGFloat, base: CGFloat, tint: Color, glyph: String) {
        ctx.fill(Path(roundedRect: CGRect(x: x, y: base - 124, width: 78, height: 124), cornerRadius: 4), with: .color(CheinColor.secondaryFill))
        for k in 0..<6 {
            let stripe = CGRect(x: x + CGFloat(k) * 13, y: base - 150, width: 13, height: 26)
            ctx.fill(Path(stripe), with: .color(k % 2 == 1 ? CheinColor.textPrimary : tint))
        }
        var scallop = Path()
        scallop.move(to: CGPoint(x: x, y: base - 124))
        for k in 0..<6 {
            let start = x + CGFloat(k) * 13
            scallop.addQuadCurve(to: CGPoint(x: start + 13, y: base - 124), control: CGPoint(x: start + 6.5, y: base - 114))
        }
        scallop.closeSubpath()
        ctx.fill(scallop, with: .color(tint))
        // lit window `#F6D88A` at .85: cream with a warm wash
        let window = Path(roundedRect: CGRect(x: x + 12, y: base - 96, width: 54, height: 40), cornerRadius: 3)
        ctx.fill(window, with: .color(CheinColor.textPrimary.opacity(0.85)))
        ctx.fill(window, with: .color(CheinColor.warning.opacity(0.35)))
        ctx.fill(Path(roundedRect: CGRect(x: x + 28, y: base - 48, width: 22, height: 48), cornerRadius: 2), with: .color(CheinColor.ground))
        ctx.fill(Path(ellipseIn: CGRect(x: x + 24, y: base - 183, width: 30, height: 30)), with: .color(CheinColor.textPrimary))
        let mark = ctx.resolve(Text(glyph).font(.system(size: 16, weight: .bold)).foregroundColor(tint))
        ctx.draw(mark, at: CGPoint(x: x + 39, y: base - 168))
    }

    private func route(_ ctx: inout GraphicsContext, base: CGFloat) {
        var path = Path()
        path.move(to: CGPoint(x: 10, y: base + 34))
        path.addCurve(to: CGPoint(x: 240, y: base + 30), control1: CGPoint(x: 90, y: base + 14), control2: CGPoint(x: 160, y: base + 54))
        path.addCurve(to: CGPoint(x: 392, y: base + 38), control1: CGPoint(x: 320, y: base + 6), control2: CGPoint(x: 360, y: base + 18))
        ctx.stroke(path, with: .color(CheinColor.textPrimary.opacity(0.7)), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 9]))
    }

    private func stamp(_ ctx: inout GraphicsContext, at point: CGPoint) {
        var layer = ctx
        layer.translateBy(x: point.x, y: point.y)
        layer.rotate(by: .degrees(-8))
        layer.fill(Path(roundedRect: CGRect(x: -13, y: -13, width: 26, height: 26), cornerRadius: 4), with: .color(CheinColor.sealInk))
        let mark = layer.resolve(Text("印").font(.system(size: 14, weight: .heavy)).foregroundColor(CheinColor.textPrimary))
        layer.draw(mark, at: .zero)
    }
}

/// Scroll offset of the merchant wizard / status scroll view (drives the nav scrim).
struct L02MIScrollKey: PreferenceKey {
    static let space = "l02mi-scroll"
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

/// proto `.screen.scrolled > .nav::before`: blurred glass that fades out 22 pt below the bar; transparent at rest.
struct L02MINavScrim: View {
    let shown: Bool

    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .overlay(
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.ground.opacity(0.72), location: 0),
                        .init(color: CheinColor.ground.opacity(0.5), location: 0.45),
                        .init(color: CheinColor.ground.opacity(0), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.ground, location: 0),
                        .init(color: CheinColor.ground.opacity(0.6), location: 0.75),
                        .init(color: CheinColor.ground.opacity(0), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .padding(.bottom, -(CheinSpace.side + CheinRadius.xs * 0.75))
            .ignoresSafeArea(edges: .top)
            .opacity(shown ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// proto `.glass-btn` (clear nav over a hero): 44 pt round glass back button, `:active` scale .9.
struct L02MIGlassBack: View {
    let label: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: "chevron.left")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(CheinColor.secondaryFill, lineWidth: l02MIHairline))
                .contentShape(Circle())
        }
        .buttonStyle(L02MIPress(scale: 0.9))
        .accessibilityLabel(Text(label))
        .cheinHaptic(.selection, trigger: taps)
    }
}

extension View {
    func l02miRise(_ delay: Double = 0) -> some View { modifier(L02MIRise(delay: delay)) }
    func l02miPopIn() -> some View { modifier(L02MIPopIn()) }

    /// proto `inputmode="tel"` etc. — iOS only (the package also builds for macOS).
    @ViewBuilder
    func l02miPhoneKeyboard(_ on: Bool) -> some View {
        #if os(iOS)
        if on { self.keyboardType(.phonePad) } else { self }
        #else
        self
        #endif
    }
}
