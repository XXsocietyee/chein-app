import CheinDesign
import SwiftUI

// Worker E (fe-play, free-explore) helpers.
// Prototype sources: zz-seal.js (P.seal ceremony + passport chip), proto.js `data-busy` (0.9 s spinner, then
// success haptic), zz-platform.js (.fe-rays burst, .fe-tile.flip / .just stamp).

/// Prototype `data-busy`: the button keeps its label, a spinner joins it for 0.9 s, then the result runs
/// with the `success` haptic. A second tap while busy is ignored.
struct FidEBusyButton: View {
    @Environment(\.cheinLang) private var lang
    let zh: String
    var en: String?
    var kind: CheinButton.Kind = .primary
    var small = false
    var enabled = true
    var reason: String?
    let action: () -> Void
    @State private var busy = false
    @State private var taps = 0
    @State private var done = 0

    init(_ zh: String, en: String? = nil, kind: CheinButton.Kind = .primary, small: Bool = false, enabled: Bool = true, reason: String? = nil, action: @escaping () -> Void) {
        self.zh = zh
        self.en = en
        self.kind = kind
        self.small = small
        self.enabled = enabled
        self.reason = reason
        self.action = action
    }

    private var copy: CheinCopy { en == nil ? L20Copy.s(zh) : L20Copy.both(zh, en ?? zh) }

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            Button {
                guard !busy else { return }
                taps += 1
                busy = true
                Task {
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    busy = false
                    done += 1
                    action()
                }
            } label: {
                HStack(spacing: CheinRadius.xs) {
                    if busy {
                        ProgressView()
                            .tint(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                            .transition(.scale.combined(with: .opacity))
                    }
                    Text(copy.text(lang))
                        .font(.chein(small ? .subhead : .body, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, small ? CheinSpace.side : CheinSpace.cardGap)
                .frame(maxWidth: small ? nil : .infinity, minHeight: small ? CheinHit.minimum : CheinSpace.cta)
                .background(kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                // The kit's disabled look: capsule and title dimmed as one layer; busy keeps the press dim.
                .compositingGroup()
                .opacity(CheinButton.capsuleOpacity(isEnabled: enabled, isPressed: busy))
                .animation(CheinMotion.press, value: busy)
            }
            .buttonStyle(LanePressStyle())
            .disabled(!enabled)
            .cheinHaptic(.light, trigger: taps)
            .cheinHaptic(.success, trigger: done)
            .accessibilityValue(Text(busy ? L20Copy.both("处理中", "Working").text(lang) : ""))
            if !enabled, let reason, !reason.isEmpty {
                Txt(reason, style: .footnote, role: .secondary)
            }
        }
    }
}

/// Ink rays that shoot out when the card pack bursts (`.fe-rays i`, 14 rays, 0.6 s, staggered by 30 ms).
struct FidEPackRays: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var grow = false

    @ViewBuilder var body: some View {
        ZStack {
            ForEach(0..<14, id: \.self) { index in
                Capsule()
                    .fill(LinearGradient(colors: [CheinColor.primaryFill, CheinColor.primaryFill.opacity(0)], startPoint: .bottom, endPoint: .top))
                    .frame(width: 6, height: grow ? 240 : 0)
                    .opacity(grow ? 0 : 1)
                    .offset(y: grow ? -120 : 0)
                    .rotationEffect(.degrees(Double(index) * (360.0 / 14.0)))
                    .animation(CheinMotion.sheet.delay(Double(index % 3) * 0.03), value: grow)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            guard !reduce else { return }
            grow = true
        }
    }
}

/// P.seal — the shared check-in ceremony. Paper fades in, the seal drops (1.4 → 0.96 → 1, −8° → −2°), the ink
/// bleeds and the screen thumps at contact (success at 0.3 s, heavy at 0.42 s), then it arcs into the passport
/// (top-right) and shrinks to 0.16. Reduce Motion crossfades instead.
struct FidESealLayer: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    let glyph: String
    let title: String
    let titleEn: String
    let sub: String
    let subEn: String
    var label = "城瘾"
    var onImpact: () -> Void = {}
    let onDone: () -> Void

    @State private var wash = false
    @State private var paper = false
    @State private var ink = false
    @State private var dropped = false
    @State private var bleed = false
    @State private var fly = 0
    @State private var gone = false
    @State private var success = 0
    @State private var heavy = 0

    private var mark: String { String(glyph.prefix(2)) }

    @ViewBuilder var body: some View {
        GeometryReader { geo in
            let dx = geo.size.width - 40 - geo.size.width / 2
            let dy = 80 - geo.size.height * 0.46
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(CheinColor.ground.opacity(0.62))
                    .ignoresSafeArea()
                    .opacity(wash ? 1 : 0)
                ZStack {
                    CheinRadius.continuous(CheinRadius.l)
                        .fill(CheinColor.primaryFill)
                        .frame(width: 220, height: 220)
                        .rotationEffect(.degrees(-3))
                        .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinSpace.sectionTop, y: CheinSpace.side + 2)
                        .opacity(paper ? 1 : 0)
                    Circle()
                        .fill(RadialGradient(colors: [CheinColor.textPrimary.opacity(0.13), CheinColor.textPrimary.opacity(0)], center: .center, startRadius: 0, endRadius: 94))
                        .frame(width: 188, height: 188)
                        .scaleEffect(bleed ? 1.6 : 0.7)
                        .opacity(bleed ? 0 : (ink && dropped ? 0.9 : 0))
                    face
                        .scaleEffect(reduce ? 1 : (dropped ? 1 : 1.4))
                        .rotationEffect(.degrees(reduce ? 0 : (dropped ? -2 : -8)))
                        .opacity(ink ? 1 : 0)
                }
                .scaleEffect(fly == 0 ? 1 : (fly == 1 ? 0.62 : 0.16))
                .rotationEffect(.degrees(fly == 0 ? 0 : (fly == 1 ? 6 : 14)))
                .offset(
                    x: fly == 0 ? 0 : (fly == 1 ? dx * 0.35 : dx),
                    y: fly == 0 ? 0 : (fly == 1 ? dy * 0.15 - 90 : dy)
                )
                .opacity(gone ? 0 : (fly == 2 ? 0.9 : 1))
                .position(x: geo.size.width / 2, y: geo.size.height * 0.46)
                VStack(spacing: CheinRadius.xs / 2) {
                    Txt(title, en: titleEn, weight: .bold, align: .center)
                    if !sub.isEmpty {
                        Txt(sub, en: subEn, style: .footnote, role: .secondary, align: .center)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(maxWidth: .infinity)
                .position(x: geo.size.width / 2, y: geo.size.height * 0.46 + 140)
                .opacity(wash ? 1 : 0)
                .offset(y: wash ? 0 : CheinRadius.xs)
            }
        }
        .contentShape(Rectangle())
        .cheinHaptic(.success, trigger: success)
        .cheinHaptic(.heavy, trigger: heavy)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityLabel(Text(L20Copy.both(
            sub.isEmpty ? title : "\(title)，\(sub)",
            subEn.isEmpty ? titleEn : "\(titleEn), \(subEn)"
        ).text(lang)))
        .onAppear(perform: run)
    }

    private var face: some View {
        ZStack {
            CheinRadius.continuous(CheinRadius.card)
                .fill(CheinPaper.seal)
            CheinRadius.continuous(CheinRadius.card)
                .inset(by: 2.5)
                .stroke(CheinColor.primaryFill, lineWidth: 5)
            CheinRadius.continuous(CheinRadius.m)
                .inset(by: 7)
                .stroke(CheinPaper.seal, lineWidth: 4)
            VStack(spacing: 0) {
                ForEach(Array(mark.enumerated()), id: \.offset) { _, char in
                    Text(String(char))
                }
            }
            .font(.chein(.largeTitle, weight: .black))
            .scaleEffect(mark.count > 1 ? 1.2 : 1.7)
            .foregroundStyle(CheinColor.primaryFill)
            Text(L20Copy.s(label).text(lang))
                .font(.chein(.caption, weight: .bold))
                .kerning(2.4)
                .foregroundStyle(CheinColor.primaryFill.opacity(0.9))
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, CheinRadius.s)
        }
        .frame(width: 168, height: 168)
        .accessibilityHidden(true)
    }

    private func run() {
        if reduce {
            withAnimation(CheinMotion.glass) {
                wash = true
                paper = true
                ink = true
                dropped = true
            }
            success += 1
            Task {
                try? await Task.sleep(nanoseconds: 420_000_000)
                heavy += 1
                try? await Task.sleep(nanoseconds: 680_000_000)
                withAnimation(CheinMotion.glass) {
                    wash = false
                    paper = false
                    gone = true
                }
                try? await Task.sleep(nanoseconds: 260_000_000)
                onDone()
            }
            return
        }
        withAnimation(CheinMotion.glass) {
            wash = true
            paper = true
        }
        withAnimation(CheinMotion.press) { ink = true }
        withAnimation(CheinMotion.pop) { dropped = true }
        Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            withAnimation(CheinMotion.sheet) { bleed = true }
            success += 1
            onImpact()
            try? await Task.sleep(nanoseconds: 120_000_000)
            heavy += 1
            try? await Task.sleep(nanoseconds: 830_000_000)
            withAnimation(CheinMotion.glass) {
                wash = false
                paper = false
            }
            withAnimation(CheinMotion.push) { fly = 1 }
            try? await Task.sleep(nanoseconds: 280_000_000)
            withAnimation(CheinMotion.push) { fly = 2 }
            try? await Task.sleep(nanoseconds: 340_000_000)
            gone = true
            onDone()
        }
    }
}

/// `.gp-seal-chip` — after the seal lands, "漫游护照 N 枚" shows top-left for 1.5 s.
struct FidEPassportChip: View {
    @Environment(\.cheinLang) private var lang
    let count: Int

    @ViewBuilder var body: some View {
        HStack(spacing: 6) {
            CheinRadius.continuous(4)
                .fill(CheinColor.textPrimary)
                .frame(width: 16, height: 16)
            Text(L20Copy.both("漫游护照 \(count) 枚", "Roam passport · \(count) \(count == 1 ? "stamp" : "stamps")").text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
        }
        .padding(.horizontal, CheinRadius.s)
        .frame(minHeight: 30)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
        .background(CheinColor.surface.opacity(0.82), in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// `.fe-stamp` on a tile that was just finished: drops from 2.2× and settles (`feStamp`, 0.55 s).
struct FidETileStamp: View {
    @ScaledMetric(relativeTo: .caption) private var diameter: CGFloat = 46
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    let fresh: Bool
    @State private var landed = false

    @ViewBuilder var body: some View {
        let violet = CheinColor.textPrimary
        Text(L20Copy.s("已体验").text(lang))
            .font(.chein(.caption, weight: .heavy))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: diameter, height: diameter)
            .background(violet.opacity(0.04), in: Circle())
            .overlay { Circle().strokeBorder(violet, lineWidth: 2) }
            .rotationEffect(.degrees(-14))
            .scaleEffect(fresh && !landed ? 2.2 : 1)
            .opacity(fresh && !landed ? 0 : 1)
            .onAppear {
                guard fresh else { return }
                if reduce {
                    landed = true
                    return
                }
                withAnimation(CheinMotion.pop) { landed = true }
            }
    }
}

/// `.feh-in` — hero detail rows rise 18 pt and fade in after the card lands, 60 ms apart from 0.42 s.
struct FidERise: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduce
    let index: Int
    let on: Bool

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on || reduce ? 0 : 18)
            .animation(reduce ? nil : CheinMotion.push.delay(0.42 + Double(index) * 0.06), value: on)
    }
}

/// `.gameplay-rise` — a card that appears in place rises 18 pt and fades in once.
struct FidERiseOnAppear: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduce ? 1 : 0)
            .offset(y: shown || reduce ? 0 : 18)
            .onAppear {
                guard !reduce else { return }
                withAnimation(CheinMotion.push) { shown = true }
            }
    }
}
