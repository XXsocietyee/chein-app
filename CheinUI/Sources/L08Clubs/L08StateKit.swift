import SwiftUI
import CheinDesign

// MARK: - One state look for the whole lane (STATE-SPEC: c7-kit `ui.empty / ui.error / ui.signedOut / ui.noPermission`)
//
// Every lane state box (L08StateBox, L08FmStateBox, L08DtStateBox, L08OpStateBox, L08RsBox) draws through these parts,
// so empty / error / signed-out / no-permission look the same on every club page: no card, a 64 pt icon tile on two
// soft rings, a 20 pt bold title, a 15 pt secondary line and ONE auto-width 44 pt cream capsule.
// Lane-private until the kit has it (kit request: `CheinStateTile`).

enum L08StateMetric {
    static let tile: CGFloat = 64
    static let tileRadius: CGFloat = 20
    static let ringNear: CGFloat = 104
    static let ringFar: CGFloat = 148
    static let tileBottom: CGFloat = 10
    static let titleGap: CGFloat = 8
    static let actionTop: CGFloat = 14
    static let pillSide: CGFloat = 22
    static let padV: CGFloat = 28
    static let padH: CGFloat = 20
    static let topMargin: CGFloat = 28
    /// ~28 CJK characters per line at 15 pt.
    static let detailWidth: CGFloat = 300
}

/// `.state-box .ico`: 64 pt continuous tile (raised → card gradient, 0.5 pt ink 14 % stroke, soft shadow) on two rings.
struct L08StateIcon: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .symbolVariant(.fill)
            .font(.chein(.title3, weight: .semibold))
            .foregroundStyle(CheinPaper.ink)
            .frame(width: L08StateMetric.tile, height: L08StateMetric.tile)
            .background(
                LinearGradient(colors: [CheinPaper.raised, CheinPaper.card], startPoint: .top, endPoint: .bottom),
                in: CheinRadius.continuous(L08StateMetric.tileRadius)
            )
            .overlay(CheinRadius.continuous(L08StateMetric.tileRadius).strokeBorder(CheinPaper.ink.opacity(0.14), lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.4), radius: 12, y: 8)
            // `.ico::before` / `::after`: rings 20 and 42 pt outside the tile; drawn behind, outside layout.
            .background {
                ZStack {
                    Circle()
                        .stroke(CheinPaper.ink.opacity(0.07), lineWidth: 1)
                        .frame(width: L08StateMetric.ringNear, height: L08StateMetric.ringNear)
                    Circle()
                        .stroke(CheinPaper.ink.opacity(0.035), lineWidth: 1)
                        .frame(width: L08StateMetric.ringFar, height: L08StateMetric.ringFar)
                }
                .allowsHitTesting(false)
            }
            .padding(.bottom, L08StateMetric.tileBottom - L08StateMetric.titleGap)
            .accessibilityHidden(true)
    }
}

/// `.btn.primary` inside a state box: cream capsule, dark ink, 44 pt high, 22 pt sides, intrinsic width.
/// `busy` mirrors `data-busy` (spinner in place of the label).
struct L08StatePill: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var busy: Bool = false
    var enabled: Bool = true
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .controlSize(.small)
                        .tint(CheinPaper.onPrimary)
                }
            }
            .foregroundStyle(CheinPaper.onPrimary)
            .padding(.horizontal, L08StateMetric.pillSide)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinPaper.primary, in: Capsule())
            .contentShape(Capsule())
            .opacity(enabled ? 1 : 0.38)
        }
        .buttonStyle(L08PressStyle())
        .disabled(!enabled)
        .animation(CheinMotion.pop, value: busy)
        .cheinHaptic(.light, trigger: taps)
    }
}

/// The c7 `.state-box` layout. `glyph` replaces the icon tile (e.g. a spinner for a "checking" state).
struct L08StateTile<Glyph: View, Action: View>: View {
    let title: CheinCopy
    var detail: CheinCopy?
    private let glyph: Glyph
    private let action: Action?

    init(title: CheinCopy, detail: CheinCopy? = nil, @ViewBuilder glyph: () -> Glyph, @ViewBuilder action: () -> Action) {
        self.title = title
        self.detail = detail
        self.glyph = glyph()
        self.action = action()
    }

    fileprivate init(title: CheinCopy, detail: CheinCopy?, glyphView: Glyph, actionView: Action?) {
        self.title = title
        self.detail = detail
        self.glyph = glyphView
        self.action = actionView
    }

    var body: some View {
        VStack(spacing: L08StateMetric.titleGap) {
            glyph
            L08Text(copy: title, style: .title3, weight: .bold)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                L08Text(copy: detail, style: .subhead, color: CheinPaper.ink2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: L08StateMetric.detailWidth)
            }
            if let action {
                action
                    .padding(.top, L08StateMetric.actionTop - L08StateMetric.titleGap)
            }
        }
        .padding(.vertical, L08StateMetric.padV)
        .padding(.horizontal, L08StateMetric.padH)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, L08StateMetric.topMargin)
        .accessibilityElement(children: .contain)
    }
}

extension L08StateTile where Glyph == L08StateIcon {
    init(symbol: String, title: CheinCopy, detail: CheinCopy? = nil, @ViewBuilder action: () -> Action) {
        self.init(title: title, detail: detail, glyphView: L08StateIcon(symbol: symbol), actionView: action())
    }
}

extension L08StateTile where Glyph == L08StateIcon, Action == L08StatePill {
    /// The common case: icon tile, copy and at most one primary capsule.
    init(symbol: String, title: CheinCopy, detail: CheinCopy? = nil, primary: CheinCopy?, busy: Bool = false, onPrimary: (() -> Void)?) {
        var pill: L08StatePill?
        if let primary, let onPrimary {
            pill = L08StatePill(title: primary, busy: busy, action: onPrimary)
        }
        self.init(title: title, detail: detail, glyphView: L08StateIcon(symbol: symbol), actionView: pill)
    }
}

// MARK: - skeleton (`ui.skeleton(kind)`)

/// `.sk` block fill: the card surface, 12 pt corners. Pulses unless Reduce Motion is on.
struct L08SkeletonPulse: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @State private var dim = false

    func body(content: Content) -> some View {
        content
            .opacity(dim ? 0.55 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.sheet.speed(0.35).repeatForever(autoreverses: true)) { dim = true }
            }
            .accessibilityElement()
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }
}

enum L08SkeletonMetric {
    static let thumbW: CGFloat = 112
    static let thumbH: CGFloat = 70
    static let line1: CGFloat = 16
    static let line2: CGFloat = 12
    static let line1Trail: CGFloat = 49
    static let line2Trail: CGFloat = 110
    static let card: CGFloat = 180
    static let hero: CGFloat = 260
    static let heading: CGFloat = 28
    static let block: CGFloat = 120
}

/// `ui.skeleton('list')`: five rows of a 112 × 70 block plus an 80 % / 55 % line pair, 12 pt apart.
struct L08ListSkeleton: View {
    var rows: Int = 5

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(spacing: CheinRadius.s) {
                    block.frame(width: L08SkeletonMetric.thumbW, height: L08SkeletonMetric.thumbH)
                    // 80 % / 55 % of the ~246 pt text column.
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        line.frame(height: L08SkeletonMetric.line1)
                            .padding(.trailing, L08SkeletonMetric.line1Trail)
                        line.frame(height: L08SkeletonMetric.line2)
                            .padding(.trailing, L08SkeletonMetric.line2Trail)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.top, CheinRadius.s)
        .modifier(L08SkeletonPulse())
    }

    private var block: some View {
        CheinRadius.continuous(CheinRadius.s).fill(CheinPaper.card)
    }

    private var line: some View {
        CheinRadius.continuous(CheinRadius.xs).fill(CheinPaper.card)
    }
}

/// `ui.skeleton('cards')`: three 180 pt blocks, 16 pt sides, 12 pt apart.
struct L08CardsSkeleton: View {
    var rows: Int = 3
    var height: CGFloat = L08SkeletonMetric.card

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<rows, id: \.self) { _ in
                CheinRadius.continuous(CheinRadius.s)
                    .fill(CheinPaper.card)
                    .frame(height: height)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .modifier(L08SkeletonPulse())
    }
}

/// `ui.skeleton('detail')`: a 260 pt full-bleed block, then a 70 % / 50 % title pair and two 120 pt blocks.
struct L08DetailSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Rectangle().fill(CheinPaper.card).frame(height: L08SkeletonMetric.hero)
                .padding(.bottom, CheinSpace.side - CheinRadius.s)
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                CheinRadius.continuous(CheinRadius.s).fill(CheinPaper.card)
                    .containerRelativeFrame(.horizontal) { width, _ in max(0, width - CheinSpace.side * 2) * 0.7 }
                    .frame(height: L08SkeletonMetric.heading)
                CheinRadius.continuous(CheinRadius.s).fill(CheinPaper.card)
                    .containerRelativeFrame(.horizontal) { width, _ in max(0, width - CheinSpace.side * 2) * 0.5 }
                    .frame(height: L08SkeletonMetric.line1)
                CheinRadius.continuous(CheinRadius.s).fill(CheinPaper.card)
                    .frame(height: L08SkeletonMetric.block)
                CheinRadius.continuous(CheinRadius.s).fill(CheinPaper.card)
                    .frame(height: L08SkeletonMetric.block)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
        }
        .modifier(L08SkeletonPulse())
    }
}
