import CheinDesign
import SwiftUI

// Lane-private pieces of the r2 朱印 page skin (proto ticketing-a/00-r2-1219f.js: `.lt`, `.r2-sec`, `.r2-list`,
// `.r2-row`, `R.kv`, `R.stats`, `R.hero`, `.r2-cta`), drawn at the 16 pt page margin of UI-STANDARD §5.
// The CheinPaper* kit versions bake a 20 pt margin, so these wrap the kit rows instead (kit request in the PR).

enum L12Paper {
    /// One side margin on every page (owner 12-20 symmetry rule).
    static let side = CheinSpace.side
    /// `.r2-list` corner.
    static let radius: CGFloat = 22
    /// `.r2-hero .r2-stamp.big`: the stamp sits 6 pt inside the margin so the seal can overhang it.
    static let heroInset: CGFloat = CheinSpace.side + 6
}

/// `.lt`: the large leading page title (34 bold, ink).
struct L12PaperTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.largeTitle, weight: .bold))
            .foregroundStyle(CheinPaper.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, L12Paper.side)
            .padding(.bottom, 16)
            .accessibilityAddTraits(.isHeader)
    }
}

/// `.r2-sec`: 22 pt bold section title, optional trailing count, 30 pt above and 12 below.
struct L12PaperSection: View {
    let title: String
    var trailing: String?
    var top: CGFloat = 30

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            if let trailing {
                Text(trailing)
                    .font(.chein(.subhead, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink3)
            }
        }
        .padding(.horizontal, L12Paper.side)
        .padding(.top, top)
        .padding(.bottom, 12)
    }
}

/// `.r2-list`: the card that holds rows (22 pt corners, card fill, 16 pt margin). Rows draw their own hairline.
struct L12PaperList<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: L12Paper.radius, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: L12Paper.radius, style: .continuous))
            .padding(.horizontal, L12Paper.side)
    }
}

/// `R.kv` row: label (ink) on the leading edge, value (ink2) trailing, chevron when it acts.
struct L12KVRow: View {
    let label: String
    let value: String
    var divider = false
    var action: (() -> Void)?

    var body: some View {
        CheinPaperA1Row(title: label, dense: true, chevron: action != nil, divider: divider, action: action) {
            Text(value)
                .font(.chein(.body))
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// `R.stats`: equal columns of a 28 pt figure over a 13 pt label, leading aligned, on the page margin.
struct L12PaperStats: View {
    let items: [CheinPaperStat]
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Largest text: the tiles stack, each value whole (no line limit, no scaling).
    private var stacked: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
            ForEach(items) { item in
                cell(item).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, L12Paper.side)
    }

    @ViewBuilder
    private func cell(_ item: CheinPaperStat) -> some View {
        let content = VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(item.value)
                    .font(.cheinNumber(28, relativeTo: .title))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(stacked ? nil : 1)
                    .minimumScaleFactor(stacked ? 1 : 0.7)
                    .fixedSize(horizontal: false, vertical: stacked)
                if let unit = item.unit, !unit.isEmpty {
                    Text(unit)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink2)
                }
            }
            Text(item.label)
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(item.label) \(item.value)\(item.unit ?? "")"))
        if let action = item.action {
            Button(action: action) { content }
                .buttonStyle(L12TabDimStyle())
                .accessibilityAddTraits(.isButton)
        } else {
            content
        }
    }
}

/// `R.hero`: the perforated stamp cover (3:2) with the vermilion seal overhanging its corner, then the kicker
/// line, the serif title and one ink2 line. `art` fills the stamp window.
struct L12PaperHero<Art: View, Kicker: View>: View {
    let title: String
    var sub: String?
    var seal: String?
    var sealStamped = true
    /// Width over height of the stamp window (3:2 covers; the membership key stage is 5:4).
    var aspect: CGFloat = 3 / 2
    @ViewBuilder var art: () -> Art
    @ViewBuilder var kicker: () -> Kicker

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperStamp(border: 9, hole: 3.6, pitch: 10) {
                Color.clear
                    .aspectRatio(aspect, contentMode: .fit)
                    .overlay { art() }
                    .clipped()
            }
            .overlay(alignment: .bottomTrailing) {
                if let seal {
                    CheinPaperSeal(seal, size: 54, angle: -6, stamped: sealStamped)
                        .shadow(color: .black.opacity(0.3), radius: 6, y: 4)
                        .offset(x: 4, y: 14)
                }
            }
            .padding(.horizontal, L12Paper.heroInset - L12Paper.side)
            .padding(.top, 8)
            VStack(alignment: .leading, spacing: 8) {
                kicker()
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinPaper.ink2)
                Text(title)
                    .font(.cheinSerif(30, relativeTo: .title))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let sub, !sub.isEmpty {
                    Text(sub)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 28)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, L12Paper.side)
    }
}

/// `.r2ta-kdot`: "word · word" kicker with an optional leading status dot.
struct L12Kicker: View {
    var dot: Color?
    var parts: [String]

    var body: some View {
        HStack(spacing: 6) {
            if let dot {
                Circle().fill(dot).frame(width: 7, height: 7).accessibilityHidden(true)
            }
            // English state words are long ("Human after-sales support · City Orienteering"): wrap, never "…".
            Text(parts.filter { !$0.isEmpty }.joined(separator: " · "))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// `.r2-cta`: the bottom dock — primary (and secondary) capsules full width on the margin, over a fade to ground.
struct L12PaperDock<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 10) { content() }
            .padding(.horizontal, L12Paper.side)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            // K3 (market-pass): the own gradient was clear over the top 35% of the bar, so rows could be read beside
            // and above the buttons. The kit fade is clear over 36 pt only, solid below.
            .cheinBottomFade(overlapping: 12)
    }
}

/// `.r2ta-note`: grey legal / rules line with an info glyph (pinned under a list or above the dock).
struct L12PaperNote: View {
    let text: String
    var action: (() -> Void)?

    var body: some View {
        let line = HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.chein(.footnote))
                .accessibilityHidden(true)
            Text(text)
                .font(.chein(.subhead))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(CheinPaper.ink2)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .padding(.horizontal, L12Paper.side + 4)
        .contentShape(Rectangle())
        if let action {
            Button(action: action) { line }
                .buttonStyle(L12TabDimStyle())
        } else {
            line
        }
    }
}

/// `R2.skeleton`: `.list` is one inset card of five rows (44 pt square, a 62 % and a 40 % line), `.detail` a 260 pt
/// hero block, a 60 % title line, a short line and a three-row card, `.cards` two 150 pt cards. Blocks are ink at
/// 8 % and pulse (held still with Reduce Motion).
struct L12PaperSkeleton: View {
    enum Kind { case list, detail, cards }

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var kind: Kind = .list
    @State private var dim = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch kind {
            case .list:
                rows(5)
            case .detail:
                block(radius: 4)
                    .frame(height: 260)
                    .padding(.horizontal, L12Paper.heroInset)
                    .padding(.bottom, 22)
                line(0.6, height: 30)
                    .padding(.horizontal, L12Paper.side)
                    .padding(.bottom, 12)
                line(0.4, height: 12)
                    .padding(.horizontal, L12Paper.side)
                    .padding(.bottom, 14)
                rows(3)
            case .cards:
                ForEach(0..<2, id: \.self) { _ in
                    block(radius: L12Paper.radius)
                        .frame(height: 150)
                        .padding(.horizontal, L12Paper.side)
                        .padding(.bottom, 14)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L12Copy.processing.text(lang))
    }

    private func rows(_ count: Int) -> some View {
        L12PaperList {
            ForEach(0..<count, id: \.self) { _ in
                HStack(alignment: .center, spacing: 14) {
                    block(radius: 10).frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 8) {
                        line(0.62, height: 14)
                        line(0.4, height: 12)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 14)
                .padding(.horizontal, 16)
            }
        }
    }

    private func line(_ fraction: CGFloat, height: CGFloat) -> some View {
        let layout = L12Fraction(fraction: fraction)
        return layout {
            block().frame(height: height)
        }
    }

    private func block(radius: CGFloat = 8) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(CheinPaper.ink.opacity(0.08))
            .opacity(dim && !reduceMotion ? 0.45 : 1)
    }
}

/// Lays its one child out at a fraction of the offered width, leading aligned (skeleton lines).
struct L12Fraction: Layout {
    var fraction: CGFloat

    init(fraction: CGFloat) {
        self.fraction = fraction
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let height = subviews.first?.sizeThatFits(.unspecified).height ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin,
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width * fraction, height: bounds.height)
        )
    }
}

/// `R2.empty` (`.r2-cuv`), the one shape for every empty / error / signed-out / no-access state on these pages:
/// a centred column 72 pt under the content top, a 44 pt ink3 symbol (or a dim 56 pt seal), the 22 pt bold title,
/// an optional 15 pt ink2 line (280 pt wide at most) and at most one tinted capsule action.
struct L12Unavailable: View {
    @Environment(\.cheinLang) private var lang
    private let symbol: String
    private let seal: String?
    private let title: String
    private let detail: String?
    private let actionTitle: String?
    private let busy: Bool
    private let action: (() -> Void)?

    init(
        symbol: String = "info.circle",
        seal: String? = nil,
        title: String,
        detail: String? = nil,
        actionTitle: String? = nil,
        busy: Bool = false,
        action: (() -> Void)? = nil
    ) {
        self.symbol = symbol
        self.seal = seal
        self.title = title
        self.detail = detail
        self.actionTitle = actionTitle
        self.busy = busy
        self.action = action
    }

    var body: some View {
        VStack(spacing: 8) {
            lead
                .padding(.bottom, 8)
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 280)
            }
            if let actionTitle, let action {
                Button(action: action) {
                    ZStack {
                        Text(actionTitle)
                            .opacity(busy ? 0 : 1)
                        if busy {
                            ProgressView()
                                .tint(CheinPaper.accent)
                        }
                    }
                }
                .buttonStyle(L12TintedPillStyle())
                .disabled(busy)
                .accessibilityLabel(busy ? L12Copy.processing.text(lang) : actionTitle)
                .padding(.top, 14)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 72)
        .padding(.horizontal, 32)
        .padding(.bottom, 40)
    }

    @ViewBuilder
    private var lead: some View {
        if let seal {
            CheinPaperSeal(seal, size: 56, stamped: false)
        } else {
            Image(systemName: symbol)
                .font(.cheinNumber(44, relativeTo: .largeTitle, weight: .regular))
                .foregroundStyle(CheinPaper.ink3)
        }
    }
}

/// `.r2-btn.tinted`: accent at 16 % behind accent text, 44 pt tall, 15 pt semibold, 20 pt sides.
/// Largest text (as the kit's `CheinDockLines`): no line limit, centred, never "…".
struct L12TintedPillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinPaper.accent)
            .modifier(L12TintedPillLines())
            .padding(.horizontal, 20)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinPaper.accent.opacity(0.16), in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// One line at normal sizes; at accessibility sizes the whole label wraps, centred, with room above and below.
private struct L12TintedPillLines: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        if typeSize.isAccessibilitySize {
            content
                .lineLimit(nil)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 8)
        } else {
            content.lineLimit(1)
        }
    }
}

/// A cover picture that fills a square / wide row lead (`.r2-lead.img`).
struct L12LeadPicture: View {
    let path: String

    var body: some View {
        Color.clear
            .overlay { L12Cover(path: path) }
            .clipped()
    }
}
