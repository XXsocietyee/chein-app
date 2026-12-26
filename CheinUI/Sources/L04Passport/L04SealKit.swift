import SwiftUI
import CheinDesign
import CheinAssets

/// R4 `.r4-seal` states (owner-1219f direction A): stamped, the next one (dashed, pulsing three times), not yet, gold.
/// Kit request: CheinPaperSeal only draws stamped / dashed; this lane-private copy adds `next` and `gold`.
enum L04SealState {
    case on, next, todo, gold
}

/// `R4.seal(glyph, { size, state })`: a square seal, the glyph in the serif display face. Lit, not yet and next take
/// the `CheinMarkTone` roles (white tile and black glyph / dark tile and grey / dashed white); gold stays light grey.
struct L04BookSeal: View {
    let glyph: String
    var size: CGFloat = 42
    var state: L04SealState = .on
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        let corner = size * 0.14
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        Text(verbatim: glyph)
            .font(.cheinSerif(size * 0.56, relativeTo: .body))
            .dynamicTypeSize(.large)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(ink)
            .frame(width: size, height: size)
            .background {
                switch state {
                case .on: shape.fill(CheinMarkTone.litTile)
                case .gold: shape.fill(CheinPaper.gold)
                case .todo: shape.fill(CheinMarkTone.unlitTile).overlay(shape.strokeBorder(CheinMarkTone.unlitLine, lineWidth: 1.5))
                case .next: shape.strokeBorder(CheinMarkTone.nextLine, style: StrokeStyle(lineWidth: 1.5, dash: CheinMarkTone.nextDash))
                }
            }
            .overlay {
                // `.r4-seal::after`: the inner rule, 7 % in, on stamped seals only.
                if state == .on || state == .gold {
                    RoundedRectangle(cornerRadius: size * 0.08, style: .continuous)
                        .strokeBorder(ink.opacity(state == .gold ? 0.35 : 0.55), lineWidth: max(1, size * 0.035))
                        .padding(size * 0.07)
                }
            }
            .overlay {
                // `.r4-seal.next::before`: a ring 5 pt out that fades as it grows, three times (r4pulse 1.6 s × 3).
                if state == .next && reduceMotion == false {
                    RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
                        .strokeBorder(CheinMarkTone.nextLine, lineWidth: 1.5)
                        .padding(-5)
                        .scaleEffect(pulse ? 1.12 : 0.92)
                        .opacity(pulse ? 0 : 0.8)
                        .allowsHitTesting(false)
                        .onAppear {
                            withAnimation(.easeOut(duration: 1.6).repeatCount(3, autoreverses: false)) { pulse = true }
                        }
                }
            }
            .rotationEffect(.degrees(state == .on || state == .gold ? -2 : 0))
            .accessibilityHidden(true)
    }

    private var ink: Color {
        switch state {
        case .on: CheinMarkTone.litGlyph
        case .gold: CheinPaper.ground
        case .todo: CheinMarkTone.unlitGlyph
        case .next: CheinMarkTone.nextGlyph
        }
    }
}

/// `.r4-list` lead kinds used by this lane: a 44 pt picture on cream, or a 36 pt seal.
enum L04RowLead {
    case picture(String)
    case seal(String, L04SealState)
    case symbol(String)
    case dot(Color)
    case none
}

/// R4 `.r4-row` (≥ 60 pt, 18 pt sides): lead, 17 pt medium title + one 14 pt line, trailing 15 pt value, chevron.
/// Kit request: CheinPaperA1Row is the 72 pt / 56 pt-picture `.a1-row`; R4 rows are 60 pt with 44 pt pictures.
struct L04SealRow: View {
    let lead: L04RowLead
    let title: String
    var sub: String? = nil
    var value: String? = nil
    var divider = false
    var tall = false
    var action: (() -> Void)? = nil
    @State private var taps = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if let action {
                Button {
                    taps += 1
                    action()
                } label: { row }
                .buttonStyle(CheinPaperA1RowPress())
                .cheinHaptic(.selection, trigger: taps)
            } else {
                row.accessibilityElement(children: .combine)
            }
        }
        .overlay(alignment: .top) {
            if divider {
                Rectangle()
                    .fill(CheinPaper.line)
                    .frame(height: 0.5)
                    .padding(.leading, hasLead ? 68 : 18)
                    .accessibilityHidden(true)
            }
        }
    }

    private var hasLead: Bool {
        if case .none = lead { return false }
        if case .dot = lead { return false }
        return true
    }

    private var row: some View {
        HStack(spacing: 14) {
            leadView
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                if let sub, !sub.isEmpty {
                    Text(verbatim: sub)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                }
                // As the kit's `CheinPaperA1Row`: beside the title there is no room for a value at accessibility sizes.
                if typeSize.isAccessibilitySize { valueText }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize { valueText }
            if action != nil {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .opacity(0.8)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, minHeight: tall ? 72 : 60, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var valueText: some View {
        if let value, !value.isEmpty {
            Text(verbatim: value)
                .font(.chein(.subhead))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink2)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .layoutPriority(1)
        }
    }

    @ViewBuilder private var leadView: some View {
        switch lead {
        case .picture(let name):
            // `.r4-ppl .r4-li.img`: cream well, the 3D picture contained at 76 %.
            CheinPicture(name, mode: .fit)
                .padding(5)
                .frame(width: 44, height: 44)
                .background(CheinPaper.cream, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
        case .seal(let glyph, let state):
            L04BookSeal(glyph: glyph, size: 36, state: state)
        case .symbol(let symbol):
            Image(systemName: symbol)
                .font(.chein(.body, weight: .medium))
                .foregroundStyle(CheinPaper.ink)
                .frame(width: 36, height: 36)
                .background(CheinPaper.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
        case .dot(let color):
            Circle().fill(color).frame(width: 8, height: 8).accessibilityHidden(true)
        case .none:
            EmptyView()
        }
    }
}

/// `.r4-list`: the inset card that holds `L04SealRow`s, 20 pt corners as the approved page renders it.
struct L04SealList<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        CheinPaperList(radius: CheinPaperMetric.a1Radius) { content }
    }
}

/// `.r4-list` with one grey line instead of rows (这次没有点亮新地点): 26 pt corners, 20 pt above and below the text.
struct L04SealNote: View {
    let text: String

    var body: some View {
        CheinPaperList(radius: 26) {
            Text(verbatim: text)
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .l04Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.vertical, 20)
        }
    }
}

/// `R4.moment`: accent kicker over a 32 pt serif title.
struct L04Moment: View {
    let title: String
    var kicker: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let kicker {
                Text(verbatim: kicker)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.accent)
                    .l04Wrap()
            }
            Text(verbatim: title)
                .font(.cheinSerif(32, relativeTo: .largeTitle))
                .foregroundStyle(CheinPaper.ink)
                .l04Wrap()
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinPaperMetric.side)
    }
}
