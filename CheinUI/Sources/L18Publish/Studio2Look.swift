import CheinDesign
import SwiftUI

// One look for the studio2 author pages (editor, versions, results, invite, site, public). The approved HTML
// (proto `pages/studio2/zz-studio2-*.js`) is the visual spec: light author side, 16 pt page sides, white cards at the
// card radius on the grey ground, bold left titles, one black capsule per sheet. Every colour comes from
// `@Environment(\.cheinPalette)`; the page root is `.cheinMerchantSide()` (via `studio2AuthorSide()`).
// Lane-private on purpose: these are compositions of kit parts, not new kit parts. What the kit lacks is listed in
// the pull request under "Needs from the kit".

extension View {
    /// The studio2 page root: the light author side (`.cheinMerchantSide()`) on the palette ground.
    func studio2AuthorSide() -> some View {
        modifier(Studio2AuthorGround())
            .cheinMerchantSide()
    }

    /// A studio2 sheet: palette surface, sheet corner, grabber, and the kit sheet depth so kit fields inside take
    /// the one-step-up `raised` fill. Detents stay with the caller (behaviour).
    func studio2Sheet() -> some View {
        modifier(Studio2SheetSurface())
    }
}

private struct Studio2AuthorGround: ViewModifier {
    @Environment(\.cheinPalette) private var palette

    func body(content: Content) -> some View {
        content.background(palette.ground.ignoresSafeArea())
    }
}

private struct Studio2SheetSurface: ViewModifier {
    @Environment(\.cheinPalette) private var palette

    func body(content: Content) -> some View {
        content
            .environment(\.cheinSheetDepth, 1)
            .presentationCornerRadius(CheinRadius.sheet)
            .presentationDragIndicator(.visible)
            .presentationBackground(palette.surface)
    }
}

/// `.card` / `.group`: one white card at `CheinRadius.card` on the grey ground; rows inside draw `Studio2Hairline`.
struct Studio2Card<Content: View>: View {
    @Environment(\.cheinPalette) private var palette
    private let padded: Bool
    private let content: Content

    /// `padded` gives the card the 16 pt inner margin (text cards); rows that draw their own padding pass `false`.
    init(padded: Bool = false, @ViewBuilder content: () -> Content) {
        self.padded = padded
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(padded ? CheinSpace.side : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surface, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
    }
}

/// The 0.5 pt row hairline in the palette separator, from `inset` to the trailing edge.
struct Studio2Hairline: View {
    @Environment(\.cheinPalette) private var palette
    var inset: CGFloat = CheinSpace.side

    var body: some View {
        Rectangle()
            .fill(palette.separator)
            .frame(height: 0.5)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

/// One card row: title, optional secondary line, a trailing view; 56 pt minimum (`CheinFormMetrics.rowHeight`),
/// 16 pt sides. With an action it is a button with the row press wash.
struct Studio2Row<Trailing: View>: View {
    @Environment(\.cheinPalette) private var palette
    private let title: String
    private let subtitle: String?
    private let separator: Bool
    private let action: (() -> Void)?
    private let trailing: Trailing

    init(
        _ title: String,
        subtitle: String? = nil,
        separator: Bool = false,
        action: (() -> Void)? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.separator = separator
        self.action = action
        self.trailing = trailing()
    }

    private var rowBody: some View {
        HStack(spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.chein(.body))
                    .foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.chein(.footnote))
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinFormMetrics.rowHeight, alignment: .leading)
        .overlay(alignment: .top) {
            if separator { Studio2Hairline() }
        }
        .contentShape(Rectangle())
    }

    var body: some View {
        if let action {
            Button(action: action) { rowBody }
                .buttonStyle(Studio2RowPress())
        } else {
            rowBody
        }
    }
}

extension Studio2Row where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil, separator: Bool = false, action: (() -> Void)? = nil) {
        self.init(title, subtitle: subtitle, separator: separator, action: action) { EmptyView() }
    }
}

/// Pressed card row: the palette `systemFill` wash, no scale (the merchant twin of `CheinPaperRowPress`).
struct Studio2RowPress: ButtonStyle {
    @Environment(\.cheinPalette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? palette.systemFill : Color.clear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// The sheet header every studio2 sheet shares (proto `.sh-hd`): bold title leading, optional grey line under it.
/// The sheet keeps its own close control (toolbar `cheinSheetClose` or the system grabber), never a hand-drawn ×.
struct Studio2SheetHeader: View {
    @Environment(\.cheinPalette) private var palette
    private let title: String
    private let subtitle: String?

    init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.chein(.subhead))
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
