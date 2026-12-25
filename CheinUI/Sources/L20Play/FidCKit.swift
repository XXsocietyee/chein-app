import CheinDesign
import SwiftUI

// Worker C helpers for play-lead, play-sensor and play-merchant.
// Busy: prototype `data-busy` shows a spinner for 0.9 s, then runs, then plays `success`.
// Seal: prototype `P.seal` — wash, paper, drop 1.4 → 1, ink bleed + thump, hold, arc flight into the passport, chip.

enum FidCTiming {
    static let busy: UInt64 = 900_000_000
}

@MainActor
enum FidCPassport {
    /// Prototype `P.data.sealCount` starts at 12 and ticks once per ceremony.
    static var count = 12
}

enum FidCPillKind {
    case primary, secondary, warning
}

struct FidCPressStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(configuration.isPressed ? CheinMotion.press : CheinMotion.pop, value: configuration.isPressed)
    }
}

/// Pill that runs its action after the prototype's 0.9 s busy spinner, then plays `success`.
struct FidCBusyPill: View {
    @Environment(\.cheinLang) private var lang
    let zh: String
    var en: String?
    var kind: FidCPillKind = .primary
    var compact = false
    var busy = true
    var haptic: CheinHaptic = .light
    let action: () -> Void
    @State private var working = false
    @State private var taps = 0
    @State private var finished = 0

    @ViewBuilder var body: some View {
        Button {
            guard !working else { return }
            taps += 1
            if busy {
                working = true
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: FidCTiming.busy)
                    working = false
                    finished += 1
                    action()
                }
            } else {
                action()
            }
        } label: {
            ZStack {
                Text((en == nil ? L20Copy.s(zh) : L20Copy.both(zh, en ?? zh)).text(lang))
                    .font(.chein(compact ? .subhead : .body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(working ? 0 : 1)
                if working {
                    ProgressView().tint(ink)
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, CheinSpace.side)
            .frame(minWidth: compact ? CheinSpace.rowHeight + CheinSpace.side : nil, maxWidth: compact ? nil : .infinity, minHeight: compact ? CheinHit.minimum : CheinSpace.cta)
            .background(fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(FidCPressStyle())
        .cheinHaptic(haptic, trigger: taps)
        .cheinHaptic(.success, trigger: finished)
        .accessibilityLabel(Text(L20Copy.s(zh).text(lang)))
        .accessibilityValue(Text(working ? L20Copy.s("正在处理").text(lang) : ""))
    }

    private var ink: Color {
        switch kind {
        case .primary: return CheinColor.primaryText
        case .secondary: return CheinColor.textPrimary
        case .warning: return CheinColor.warning
        }
    }

    private var fill: Color {
        switch kind {
        case .primary: return CheinColor.primaryFill
        case .secondary: return CheinColor.secondaryFill
        case .warning: return CheinColor.warning.opacity(0.18)
        }
    }
}

/// `P.seal` — the shared check-in ceremony, ported for the lane screens that own their own overlay.
struct FidCSealCeremony: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    let glyph: String
    let title: String
    let sub: String
    var label = "城瘾"
    var onImpact: () -> Void = {}
    let done: () -> Void

    @State private var wash = false
    @State private var paper = false
    @State private var shown = false
    @State private var scale: CGFloat = 1.4
    @State private var turn: Double = -8
    @State private var bleedScale: CGFloat = 0.6
    @State private var bleedOpacity: Double = 0
    @State private var caption = false
    @State private var flight: CGSize = .zero
    @State private var layerOpacity: Double = 1
    @State private var heavy = 0
    @State private var success = 0

    private var side: CGFloat { CheinSpace.rowHeight * 2 + CheinHit.minimum }

    @ViewBuilder var body: some View {
        GeometryReader { geo in
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(CheinColor.ground.opacity(0.62))
                    .ignoresSafeArea()
                    .opacity(wash ? 1 : 0)
                seal
                    .scaleEffect(scale)
                    .rotationEffect(.degrees(turn))
                    .offset(flight)
                    .opacity(shown ? 1 : 0)
                VStack(spacing: CheinSpace.cardGap / 4) {
                    Txt(title, style: .title3, weight: .bold, align: .center)
                    if !sub.isEmpty {
                        Txt(sub, style: .footnote, role: .secondary, align: .center)
                    }
                }
                .frame(maxWidth: .infinity)
                .offset(y: side / 2 + CheinSpace.rowHeight + (caption ? 0 : CheinRadius.xs))
                .opacity(caption ? 1 : 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .opacity(layerOpacity)
            .task { await run(in: geo.size) }
        }
        .contentShape(Rectangle())
        .cheinHaptic(.heavy, trigger: heavy)
        .cheinHaptic(.success, trigger: success)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(sub.isEmpty ? L20Copy.s(title).text(lang) : "\(L20Copy.s(title).text(lang))\(lang == .en ? ", " : "，")\(L20Copy.s(sub).text(lang))"))
        .accessibilityAddTraits(.isModal)
    }

    private var seal: some View {
        ZStack {
            CheinRadius.continuous(CheinRadius.l)
                .fill(CheinColor.primaryFill)
                .frame(width: side + CheinRadius.l * 2 - CheinRadius.xs, height: side + CheinRadius.l * 2 - CheinRadius.xs)
                .rotationEffect(.degrees(-3))
                .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinSpace.sectionTop, y: CheinSpace.side)
                .opacity(paper ? 1 : 0)
            Circle()
                .fill(RadialGradient(colors: [CheinColor.textPrimary.opacity(0.13), .clear], center: .center, startRadius: 0, endRadius: side * 0.7))
                .frame(width: side + CheinSpace.side, height: side + CheinSpace.side)
                .scaleEffect(bleedScale)
                .opacity(bleedOpacity)
            ZStack {
                CheinRadius.continuous(CheinRadius.card)
                    .fill(CheinPaper.seal)
                CheinRadius.continuous(CheinRadius.card)
                    .inset(by: 5)
                    .stroke(CheinColor.primaryFill, lineWidth: 4)
                Text(String(glyph.prefix(2)))
                    .font(.chein(.largeTitle, weight: .black))
                    .fontDesign(.serif)
                    .foregroundStyle(CheinColor.primaryFill)
                    .scaleEffect(glyph.count > 1 ? 1.3 : 1.8)
                VStack {
                    Spacer(minLength: 0)
                    Text(L20Copy.s(label).text(lang))
                        .font(.chein(.caption, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(CheinColor.primaryFill.opacity(0.9))
                        .padding(.bottom, CheinSpace.cardGap - 4)
                }
            }
            .frame(width: side, height: side)
        }
    }

    @MainActor
    private func run(in size: CGSize) async {
        if reduce {
            scale = 1
            turn = 0
            paper = true
            withAnimation(CheinMotion.glass) {
                wash = true
                shown = true
                caption = true
            }
            heavy += 1
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            withAnimation(CheinMotion.glass) { layerOpacity = 0 }
            try? await Task.sleep(nanoseconds: 260_000_000)
            finish()
            return
        }
        withAnimation(CheinMotion.glass) {
            wash = true
            paper = true
            caption = true
        }
        shown = true
        withAnimation(CheinMotion.pop) {
            scale = 1
            turn = -2
        }
        try? await Task.sleep(nanoseconds: 300_000_000)
        bleedOpacity = 0.9
        bleedScale = 0.7
        withAnimation(CheinMotion.push) {
            bleedOpacity = 0
            bleedScale = 1.6
        }
        success += 1
        onImpact()
        try? await Task.sleep(nanoseconds: 120_000_000)
        heavy += 1
        try? await Task.sleep(nanoseconds: 830_000_000)
        let dx = size.width / 2 - CheinSpace.sectionTop - CheinSpace.side
        let dy = -(size.height * 0.46 - CheinSpace.sectionTop * 2)
        withAnimation(CheinMotion.glass) {
            wash = false
            paper = false
            caption = false
        }
        withAnimation(CheinMotion.push) {
            flight = CGSize(width: dx * 0.35, height: dy * 0.15 - CheinSpace.rowHeight - CheinSpace.sectionTop)
            scale = 0.62
            turn = 6
        }
        try? await Task.sleep(nanoseconds: 280_000_000)
        withAnimation(CheinMotion.push) {
            flight = CGSize(width: dx, height: dy)
            scale = 0.16
            turn = 14
        }
        try? await Task.sleep(nanoseconds: 340_000_000)
        finish()
    }

    @MainActor
    private func finish() {
        FidCPassport.count += 1
        done()
    }
}

/// `.gp-seal-chip` — "漫游护照 N 枚" for 1.5 s after a seal lands.
struct FidCPassportChip: View {
    @Environment(\.cheinLang) private var lang
    let count: Int

    @ViewBuilder var body: some View {
        HStack(spacing: CheinSpace.cardGap / 2 - 2) {
            CheinRadius.continuous(4)
                .fill(CheinColor.textPrimary)
                .frame(width: CheinSpace.side, height: CheinSpace.side)
            Text(L20Copy.both("漫游护照 \(count) 枚", "Roam passport · \(count) \(count == 1 ? "stamp" : "stamps")").text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinSpace.cardGap - 4)
        .frame(minHeight: CheinSpace.sectionTop)
        .background(.ultraThinMaterial, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// Counts up like the prototype's 0.5 s requestAnimationFrame tween.
struct FidCCount: View, Animatable {
    var value: Double
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    @ViewBuilder var body: some View {
        Text("\(Int(value.rounded()))")
            .font(.chein(.largeTitle, weight: .heavy))
            .monospacedDigit()
            .foregroundStyle(CheinColor.textPrimary)
            .scaleEffect(1.6)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.side)
    }
}
