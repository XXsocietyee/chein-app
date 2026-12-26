import SwiftUI
import CheinDesign
import CheinAssets

// Direction A 朱印 page parts used by the roam-journey rebuilds (proto/pages/gameplay/zzzz-r4-1219f.js `R4.*`):
// seal, grouped-list header, inset list rows, stat row, section head, status dot, kicker.
// Kit request (U10): CheinSealKit has `CheinSeal` (on / dashed off) and `CheinSealList` (20 pt side, 72 pt rows,
// chevron always); the R4 pages need the `todo` / `next` seal states, 16 pt sides, 26 pt group corner,
// 60 / 72 pt rows with an optional value and no chevron, and the stat row. Built here until the kit has them.

/// `R4.seal` states: `on` lit tile (−2°), `next` dashed white outline, `todo` unlit tile (`CheinMarkTone`).
enum L03SealState {
    case on, next, todo
}

/// `.r4-seal`: a square seal with the glyph in the seal face.
struct L03R4Seal: View {
    let glyph: String
    var size: CGFloat = 36
    var state: L03SealState = .on

    var body: some View {
        let corner = size * 0.14
        ZStack {
            switch state {
            case .on:
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(CheinMarkTone.litTile)
                RoundedRectangle(cornerRadius: size * 0.08, style: .continuous)
                    .strokeBorder(CheinMarkTone.litGlyph.opacity(0.55), lineWidth: max(1, size * 0.035))
                    .padding(size * 0.07)
            case .next:
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(CheinMarkTone.nextLine, style: StrokeStyle(lineWidth: 1.5, dash: CheinMarkTone.nextDash))
            case .todo:
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(CheinMarkTone.unlitTile).overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(CheinMarkTone.unlitLine, lineWidth: 1.5))
            }
            Text(verbatim: glyph)
                .font(.cheinSeal(size: size * 0.56))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(state == .on ? -2 : 0))
        .animation(CheinMotion.pop, value: state == .on)
        .accessibilityHidden(true)
    }

    private var ink: Color {
        switch state {
        case .on: CheinMarkTone.litGlyph
        case .next: CheinMarkTone.nextGlyph
        case .todo: CheinMarkTone.unlitGlyph
        }
    }
}

/// `.r4-gh`: the small grey label above a grouped list (13 pt ink3, 30 above, 8 below, inset 16 past the list edge).
struct L03R4Header: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, L03Measure.tight)
            .accessibilityAddTraits(.isHeader)
    }
}

/// `.r4-list`: inset card (surface, 26 pt corner) holding `L03R4Row`s.
struct L03R4Group<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: CheinRadius.continuous(26))
            .clipShape(CheinRadius.continuous(26))
            .padding(.horizontal, CheinSpace.side)
    }
}

/// `.r4-row` leading media.
enum L03R4Lead {
    case seal(String, L03SealState)
    case image(String)
    case symbol(String)
    case none
}

/// `.r4-row`: lead, title (17 medium) over subtitle (ink2, optional status dot), trailing value and chevron.
/// Hairline on top of every row but the first, inset past the lead (68) or the padding (18).
struct L03R4Row: View {
    var lead: L03R4Lead = .none
    let title: String
    var subtitle: String? = nil
    var dot: Color? = nil
    var value: String? = nil
    var chevron = true
    var tall = false
    var divider = false
    /// `.r4-pick` check on the trailing edge (route picker), instead of value / chevron.
    var checked: Bool? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    /// At the accessibility sizes the value stands under the title and no line is cut.
    private var large: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        HStack(spacing: 14) {
            leadView
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(large ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
                if subtitle != nil || dot != nil {
                    HStack(spacing: 6) {
                        if let dot {
                            Circle().fill(dot).frame(width: 8, height: 8).accessibilityHidden(true)
                        }
                        if let subtitle {
                            Text(subtitle)
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textSecondary)
                                .lineLimit(large ? nil : 2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                if large, checked == nil, let value {
                    Text(value)
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let checked {
                Image(systemName: "checkmark")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                    .opacity(checked ? 1 : 0)
                    .scaleEffect(checked ? 1 : 0.5)
                    .animation(CheinMotion.pop, value: checked)
                    .accessibilityHidden(true)
            } else {
                if !large, let value {
                    Text(value)
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(1)
                        .layoutPriority(1)
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.38))
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: tall ? 72 : 60, alignment: .leading)
        .contentShape(Rectangle())
        .overlay(alignment: .top) {
            if divider {
                CheinColor.separator
                    .frame(height: 0.5)
                    .padding(.leading, hasLead ? 68 : 18)
            }
        }
    }

    private var hasLead: Bool {
        if case .none = lead { return false }
        return true
    }

    @ViewBuilder private var leadView: some View {
        switch lead {
        case .seal(let glyph, let state):
            L03R4Seal(glyph: glyph, size: 36, state: state)
        case .image(let path):
            let side: CGFloat = tall ? 52 : 44
            L03Picture(path)
                .frame(width: side, height: side)
                .background(CheinColor.raised)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
                .accessibilityHidden(true)
        case .symbol(let symbol):
            L03Glyph(symbol, .body, weight: .semibold)
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 36, height: 36)
                .background(CheinColor.raised, in: CheinRadius.continuous(10))
                .accessibilityHidden(true)
        case .none:
            EmptyView()
        }
    }
}

/// `button.r4-row:active{background:var(--r4-fill)}`.
struct L03R4RowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinColor.textPrimary.opacity(0.10) : Color.clear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// One `R4.stats` cell: value (30 bold, tabular) with a small unit, label below (13 ink2).
struct L03R4Stat: Identifiable {
    var id: String { label }
    let value: String
    var unit: String? = nil
    let label: String
}

/// `.r4-stats`: equal columns, 16 pt sides.
struct L03R4Stats: View {
    let items: [L03R4Stat]
    var big = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the accessibility sizes the figures stand one under the other instead of in cut columns.
        (typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))) {
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(item.value)
                            .font(.chein(big ? .largeTitle : .title1, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        if let unit = item.unit {
                            Text(unit)
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    Text(item.label)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.r4-sec`: 22 bold section title, 32 above, 12 below, optional trailing text link.
struct L03R4Section: View {
    let title: String
    var more: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: L03Measure.tight)
            if let more, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(more)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                    }
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L03PressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 32)
        .padding(.bottom, CheinRadius.s)
    }
}

/// `R4.dot`: 8 pt status dot and a word (14 → subhead, ink2).
struct L03R4Dot: View {
    let word: String
    let tone: Color

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(tone).frame(width: 8, height: 8).accessibilityHidden(true)
            Text(word)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// `.r4-kick`: 13 semibold accent kicker line.
struct L03R4Kick: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.accent)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// `.r4-cta`: the bottom dock — 14 / 16 padding over a fade from clear to the page ground.
struct L03R4Dock<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 14)
            .padding(.bottom, L03Measure.tight)
            // The kit fade: a band above the bar that may cover its own 14 pt top padding.
            .cheinBottomFade(overlapping: 14)
    }
}
