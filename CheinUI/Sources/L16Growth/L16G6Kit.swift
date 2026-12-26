import SwiftUI
import CheinDesign
import CheinAssets

// G6 parity kit (12-20), lane-private. These follow the approved HTML (direction A, `.r5a` skin in
// proto/pages/bets-passport/00-r5a-kit.js) and are kit requests for U10 / CheinDesign:
// - L16PillTabs     `.r5a .seg` segmented control (36 pt track, raised thumb, equal columns)
// - L16Kicker / L16BigNumber / L16StatGrid   `.g5-kick`, `.g5-big`, `R.stats` (NRC activity-detail hero)
// - L16DotStatus    `.r5-badge` status as a coloured dot + word, inline in a subtitle line
// - L16Ticks        `P.c7.ticks` segmented progress
// - L16Bar          `.g5-bar` 6 pt accent bar
// - L16ListCard     `.r5-list` grouped card (20 pt radius) with 18 pt row inset and hairlines
// - L16GroupTitle   `.r5-gt` small grey group title above a list
// - L16SecHeader    `.r5-sec` 22 pt bold section title with an optional trailing link + chevron
// - L16TintTile     `.r5-im.ic` 44 pt tinted icon tile
// - L16SealTile     `.r5-seal` seal / gold / jade / off variants

enum L16Metric {
    /// `.r5-list`, `.r5-card`, `.group`: one 20 pt radius (the forms file, loaded last, sets it over the 26 of the kit).
    static let listRadius: CGFloat = CheinRadius.card
    /// `.r5-item { padding: 12px 18px }`.
    static let rowInset: CGFloat = CheinSpace.side + CheinRadius.xs / 4
    /// `.r5-item { min-height: 68px }`.
    static let rowHeight: CGFloat = CheinSpace.rowHeight + CheinRadius.xs * 3 / 4
    /// `.r5-im` 44 pt tiles.
    static let tile: CGFloat = CheinHit.minimum
    /// `.r5a .seg` 36 pt track, 2 pt inset, 10 / 8 pt radii.
    static let segHeight: CGFloat = CheinSpace.cta - CheinSpace.side
    static let segInset: CGFloat = CheinRadius.xs / 4
    static let segRadius: CGFloat = CheinRadius.xs + CheinRadius.xs / 4
}

enum L16Ink {
    /// `.r5-seal.gold` (#7A5E0E): the warning token at low light keeps it inside the palette.
    static let gold = CheinColor.warning.opacity(0.55)
    /// `.r5-seal.jade` (#1F6E5A).
    static let jade = CheinColor.success.opacity(0.55)
    /// Leaderboard avatars: letter circles of people, so a white letter on the fixed letter colours of #903
    /// (`L06Lists.groupColors`), like the other letter circles. The letter picks the colour, so a person has the same
    /// circle on the podium and in the list; 「我」 takes the colour messages give "you".
    static let avatarInk = CheinColor.textPrimary
    static let letters: [Color] = CheinLetterColor.all

    static func avatar(_ mark: String, mine: Bool = false) -> Color {
        mine ? letters[5] : letters[mark.unicodeScalars.reduce(0) { $0 + Int($1.value) } % letters.count]
    }
    /// Podium medals 1, 2, 3 in three greys (no gold or bronze); the number keeps at least 4.5:1 on each.
    static func medal(_ rank: Int) -> (fill: Color, ink: Color) {
        switch rank {
        case 1: (CheinPalette.player.warning, CheinPalette.player.primaryText)
        case 2: (CheinPalette.player.switchOn, CheinPalette.player.primaryText)
        default: (CheinColor.swipePin, CheinPalette.player.textPrimary)
        }
    }
}

/// Parts beside each other; at the accessibility sizes under each other, so none is squeezed or broken inside a word.
struct L16StackRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat = CheinSpace.side
    @ViewBuilder var content: () -> Content

    var body: some View {
        (typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))) {
            content()
        }
    }
}

/// `.r5a .seg`: full-width segmented control; the raised thumb slides between equal columns. At the accessibility sizes
/// the segments stand under each other: a third of the width breaks 处理中 / In progress inside a word.
struct L16PillTabs: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    let titles: [CheinCopy]
    @Binding var index: Int
    var inset: CGFloat = CheinSpace.side
    @Namespace private var thumb
    @State private var taps = 0

    private var stacked: Bool { typeSize.isAccessibilitySize }
    private var reach: CGFloat { stacked ? 0 : (CheinHit.minimum - L16Metric.segHeight) / 2 + L16Metric.segInset }
    private var drawnHeight: CGFloat { stacked ? CheinHit.minimum : L16Metric.segHeight - L16Metric.segInset * 2 }

    var body: some View {
        (stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    guard index != i else { return }
                    taps += 1
                    withAnimation(reduceMotion ? nil : CheinMotion.glass) { index = i }
                } label: {
                    Text(titles[i].text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(index == i ? CheinColor.textPrimary : CheinColor.textSecondary)
                        // One line as drawn; at the accessibility sizes the whole title wraps instead of being cut.
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.8)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, CheinRadius.xs / 2)
                        .frame(maxWidth: .infinity, minHeight: drawnHeight)
                        .background {
                            if index == i {
                                RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                                    .fill(CheinColor.strong)
                                    .shadow(color: CheinColor.ground.opacity(0.25), radius: 3, y: 2)
                                    .matchedGeometryEffect(id: "l16-pill-thumb", in: thumb)
                            }
                        }
                        // The drawn segment is 32 pt high; the target reaches 44 pt, upwards and downwards only.
                        .padding(.vertical, reach)
                        .contentShape(Rectangle())
                        .padding(.vertical, -reach)
                }
                .buttonStyle(L16Press())
                .accessibilityAddTraits(index == i ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(L16Metric.segInset)
        .background(CheinColor.textPrimary.opacity(0.08), in: RoundedRectangle(cornerRadius: L16Metric.segRadius, style: .continuous))
        .padding(.horizontal, inset)
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `.g5-kick`: the accent line above a hero (topic · date), optionally a link.
struct L16Kicker: View {
    let text: String
    var action: (() -> Void)?

    var body: some View {
        Group {
            if let action {
                // The drawn line is 20 pt high; the target reaches 44 pt.
                Button(action: action) { label.contentShape(Rectangle().inset(by: -CheinRadius.s)) }
                    .buttonStyle(L16Press())
            } else {
                label
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var label: some View {
        Text(text)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.accent)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: CheinSpace.side + CheinRadius.xs / 2, alignment: .leading)
    }
}

/// `.g5-big`: one huge figure and its unit on the baseline.
struct L16BigNumber: View {
    let value: String
    var unit: String?
    var size: CGFloat = 88

    var body: some View {
        L16StackRow(alignment: .firstTextBaseline, spacing: CheinRadius.xs * 3 / 4) {
            Text(value)
                .font(.cheinNumber(size, relativeTo: .largeTitle, weight: .heavy))
                .monospacedDigit()
                .kerning(-2)
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                // A seven-figure number at the largest text size on a 320 pt screen still shows every digit.
                .minimumScaleFactor(0.3)
                .contentTransition(.numericText())
            if let unit {
                Text(unit)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }
}

struct L16Stat: Identifiable {
    let value: String
    var unit: String?
    let label: String
    var tone: Color = CheinColor.textPrimary
    var id: String { label + value }
}

/// `R.stats`: equal columns of a 30 pt figure (unit small, secondary) over a 13 pt label; no card.
struct L16StatGrid: View {
    let stats: [L16Stat]
    var size: CGFloat = 30
    var action: ((Int) -> Void)?
    /// Which columns open something; the others are plain figures. After `action`, and callers name
    /// `action:`, because Swift 5 gives a trailing closure to the last one.
    var opens: (Int) -> Bool = { _ in true }
    @Environment(\.dynamicTypeSize) private var typeSize
    /// How much the text size grows a `.title` figure and a `.subheadline` unit, so the shared size fits what is drawn.
    @ScaledMetric(relativeTo: .title) private var figureScale: CGFloat = 1
    @ScaledMetric(relativeTo: .subheadline) private var unitScale: CGFloat = 1
    @State private var rowWidth: CGFloat = 0

    /// Pictures 27: one figure size for the whole row. Each column used to shrink alone, so on `growth` 累计距离 stood
    /// smaller and higher and 1,280 ran into the next figure. Four columns start smaller; then the size drops until the
    /// widest figure (with its unit) fits its column, the same size for all.
    private var rowSize: CGFloat {
        let base = stats.count >= 4 ? size * 0.8 : size
        guard rowWidth > 0, !stats.isEmpty else { return base }
        // Stacked at the accessibility sizes: each figure has the whole width.
        let columns = typeSize.isAccessibilitySize ? 1 : stats.count
        let gaps = CheinSpace.side * CGFloat(columns - 1)
        let column = (rowWidth - gaps) / CGFloat(columns)
        var fit = base
        for stat in stats {
            // Bold figures are about 0.64 em wide, separators about half that; a unit about 9 pt a letter.
            let ems = stat.value.reduce(CGFloat(0)) { sum, char in sum + (",.:".contains(char) ? 0.32 : 0.64) }
            guard ems > 0 else { continue }
            let unit = stat.unit.map { CGFloat($0.count) * 9 * unitScale + CheinRadius.xs * 3 / 8 } ?? 0
            fit = min(fit, (column - unit) / (ems * figureScale))
        }
        return max(base * 0.6, fit)
    }

    var body: some View {
        // At the accessibility sizes the columns stack, so no figure or label is squeezed.
        (typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinSpace.side))) {
            ForEach(stats.indices, id: \.self) { i in
                if let action, opens(i) {
                    Button { action(i) } label: { cell(stats[i]).contentShape(Rectangle()) }
                        .buttonStyle(L16Press())
                } else {
                    cell(stats[i])
                }
            }
        }
        // The row's own width, for `rowSize` (before the side padding below).
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
    }

    private func cell(_ stat: L16Stat) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs * 3 / 8) {
                Text(stat.value)
                    .font(.cheinNumber(rowSize, relativeTo: .title))
                    .monospacedDigit()
                    .foregroundStyle(stat.tone)
                    .lineLimit(1)
                    // Only a last guard: `rowSize` already fits the widest figure, so all figures keep one size.
                    .minimumScaleFactor(0.9)
                if let unit = stat.unit {
                    Text(unit)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(1)
                }
            }
            Text(stat.label)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                // Four columns on a 320 pt screen are 60 pt wide: a word gets smaller there instead of breaking.
                .lineLimit(stats.count >= 4 && !typeSize.isAccessibilitySize && !stat.label.contains(" ") ? 1 : nil)
                .minimumScaleFactor(stats.count >= 4 ? 0.7 : 1)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// `.r5-badge`: a 7 pt dot and the status word, then the rest of the subtitle joined by " · ".
struct L16DotStatus: View {
    let word: String
    var tone: Color = CheinColor.success
    var rest: [String] = []
    /// Lines at the usual sizes (two as drawn; one in a list row); none at the accessibility sizes.
    var lines: Int = 2
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: CheinRadius.xs * 5 / 8) {
            Circle().fill(tone)
                .frame(width: CheinRadius.xs - 1, height: CheinRadius.xs - 1)
                .accessibilityHidden(true)
            Text(([word] + rest.filter { !$0.isEmpty }).joined(separator: " · "))
                .font(.chein(.footnote, weight: .medium))
                .foregroundStyle(CheinColor.textSecondary)
                // As drawn at the usual sizes; at the accessibility sizes the whole line wraps.
                .lineLimit(typeSize.isAccessibilitySize ? nil : lines)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// `P.c7.ticks`: one 6 pt capsule per step, lit in the accent.
struct L16Ticks: View {
    let lit: Int
    let total: Int
    var tone: Color = CheinColor.accent

    var body: some View {
        HStack(spacing: CheinRadius.xs / 2) {
            ForEach(0..<max(total, 1), id: \.self) { i in
                Capsule()
                    .fill(i < lit ? tone : CheinColor.textPrimary.opacity(0.1))
                    .frame(height: CheinRadius.xs * 3 / 4)
            }
        }
        .accessibilityElement()
        .accessibilityValue(Text("\(lit) / \(total)"))
    }
}

/// `.g5-bar`: 6 pt track, accent fill.
struct L16Bar: View {
    let fraction: Double
    var tone: Color = CheinColor.accent

    var body: some View {
        Capsule()
            .fill(CheinColor.textPrimary.opacity(0.1))
            .frame(height: CheinRadius.xs * 3 / 4)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(tone)
                    .scaleEffect(x: CGFloat(max(0, min(1, fraction))), anchor: .leading)
            }
            .clipShape(Capsule())
            .accessibilityElement()
            .accessibilityValue(Text("\(Int((max(0, min(1, fraction)) * 100).rounded()))%"))
    }
}

/// `.r5-list`: the grouped card; rows are separated by an 18 pt inset hairline (`L16Hairline`).
struct L16ListCard<Content: View>: View {
    var highlighted = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: L16Metric.listRadius, style: .continuous))
            .overlay {
                if highlighted {
                    RoundedRectangle(cornerRadius: L16Metric.listRadius, style: .continuous)
                        .strokeBorder(CheinColor.accent.opacity(0.45), lineWidth: 1.5)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: L16Metric.listRadius, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L16Hairline: View {
    var leading: CGFloat = L16Metric.rowInset

    var body: some View {
        Rectangle()
            .fill(CheinColor.separator)
            .frame(height: 0.5)
            .padding(.leading, leading)
            .accessibilityHidden(true)
    }
}

/// `.r5-gt`: 13 pt secondary group title above a list.
struct L16GroupTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            // `margin: 30px 36px 8px`: over the rows' text edge.
            .padding(.horizontal, CheinSpace.side * 2 + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.side)
            .accessibilityAddTraits(.isHeader)
    }
}

/// `R.kv`: name and value rows in one card (15 pt, the value medium), hairlines between; a value may take two lines.
struct L16KVCard: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let rows: [(name: String, value: String)]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows.indices, id: \.self) { i in
                if i > 0 { L16Hairline() }
                // At the accessibility sizes name and value stack, so neither is squeezed.
                (typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.s))) {
                    Text(rows[i].name)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                    Text(rows[i].value)
                        .font(.chein(.subhead, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .trailing)
                }
                .padding(.horizontal, L16Metric.rowInset)
                .padding(.vertical, CheinSpace.bannerInset)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: L16Metric.listRadius, style: .continuous))
    }
}

/// `.r5-sec`: 22 pt bold title; the trailing link is secondary with a chevron.
struct L16SecHeader: View {
    let title: String
    var link: String?
    var linkSymbol = "chevron.right"
    var leadingSymbol = false
    var action: (() -> Void)?

    var body: some View {
        L16StackRow(alignment: .firstTextBaseline, spacing: CheinSpace.side + CheinRadius.xs) {
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if let link {
                Button { action?() } label: {
                    HStack(spacing: CheinRadius.xs / 2) {
                        if leadingSymbol {
                            Image(systemName: linkSymbol).font(.chein(.caption, weight: .semibold)).accessibilityHidden(true)
                        }
                        Text(link).font(.chein(.subhead))
                        if !leadingSymbol {
                            Image(systemName: linkSymbol).font(.chein(.caption, weight: .semibold)).accessibilityHidden(true)
                        }
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L16Press())
                .disabled(action == nil)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }
}

/// `.r5-im.ic`: a 44 pt tinted rounded tile with one symbol.
struct L16TintTile: View {
    let symbol: String
    var tint: Color = CheinColor.raised
    var size: CGFloat = L16Metric.tile

    var body: some View {
        Image(systemName: symbol)
            .font(.chein(.body, weight: .semibold))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge) // the tile keeps its size
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: size, height: size)
            .background(tint, in: RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A badge's own picture (`iconURL`, from the server) in the seal's frame, through the kit's remote picture; the glyph
/// seal stands in without a picture, while it loads and when it fails. A locked badge's picture is dimmed.
struct L16BadgeSeal: View {
    let badge: L16Badge
    var size: CGFloat = 72
    var rotation: Double = 0

    var body: some View {
        if let pin = badge.pin {
            // The badge's own pin, as on the badge wall (the mini-program ignores the server's picture for these).
            CheinPicture(pin, mode: .fit)
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else if let url = badge.iconURL.flatMap({ URL(string: $0) }) {
            CheinRemotePicture(url: url, mode: .fit) { _ in seal }
                .frame(width: size, height: size)
                .saturation(badge.locked ? 0 : 1)
                .opacity(badge.locked ? 0.45 : 1)
                .accessibilityHidden(true)
        } else {
            seal
        }
    }

    private var seal: some View {
        L16SealTile(glyph: badge.glyph, kind: .of(badge), size: size, rotation: rotation)
    }
}

/// `.r5-seal`: a square seal with an inner rule and one serif glyph. `.gold` for rare badges, `.off` dashed outline.
struct L16SealTile: View {
    enum Kind: Equatable { case seal, gold, jade, off, medal(Int) }
    let glyph: String
    var kind: Kind = .seal
    var size: CGFloat = 72
    var rotation: Double = 0

    private var fill: Color {
        switch kind {
        case .seal: CheinPaper.seal
        case .gold: L16Ink.gold
        case .jade: L16Ink.jade
        case .off: Color.clear
        case .medal(let rank): L16Ink.medal(rank).fill
        }
    }

    private var ink: Color {
        if case .medal(let rank) = kind { return L16Ink.medal(rank).ink }
        return kind == .off ? CheinColor.textTertiary : CheinColor.textPrimary
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
        Text(glyph)
            .font(.cheinSerif(size * 0.56, relativeTo: .body))
            .dynamicTypeSize(.large)
            .foregroundStyle(ink)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: size, height: size)
            .background {
                if kind == .off {
                    shape.strokeBorder(CheinColor.textPrimary.opacity(0.28), lineWidth: 1.2)
                } else {
                    shape.fill(fill)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .strokeBorder(ink, style: StrokeStyle(lineWidth: 1, dash: kind == .off ? [3, 2] : []))
                    .opacity(kind == .off ? 0.3 : 0.55)
                    .padding(size * 0.08)
            }
            .shadow(color: kind == .off ? .clear : CheinColor.ground.opacity(0.25), radius: 0, y: 1)
            .rotationEffect(.degrees(rotation))
            .accessibilityHidden(true)
    }
}

/// `.r5-cta.two`: two equal bottom-docked buttons (secondary leading, primary trailing) over a fade.
struct L16DockPair: View {
    let secondary: String
    let primary: String
    let onSecondary: () -> Void
    let onPrimary: () -> Void

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            L16ActionButton(title: secondary, kind: .secondary, action: onSecondary)
            L16ActionButton(title: primary, kind: .primary, action: onPrimary)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinRadius.xs)
        // `L16Page` stacks the footer under its scroll view (which ends in 30 pt of padding): the fade lies over it.
        .cheinBottomFade(overlapping: CheinSpace.side, overlaysContent: true)
    }
}

#Preview("G6 kit") {
    @Previewable @State var tab = 0
    ScrollView {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L16PillTabs(titles: [CheinCopy(zh: "全部", en: "All"), CheinCopy(zh: "处理中", en: "In progress"), CheinCopy(zh: "已有结论", en: "Decided")], index: $tab)
            L16Kicker(text: "外滩夜行 · 12月10日")
            L16BigNumber(value: "60", unit: "分")
            L16DotStatus(word: "进行中", tone: CheinColor.accent).padding(.horizontal, CheinSpace.side)
            L16StatGrid(stats: [L16Stat(value: "+20", label: "打卡"), L16Stat(value: "+30", label: "解谜"), L16Stat(value: "+15", label: "任务"), L16Stat(value: "−5", label: "时间")])
            L16SecHeader(title: "成绩流程", link: "完整榜单") {}
            L16ListCard {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    L16Bar(fraction: 0.72)
                    L16Ticks(lit: 3, total: 5)
                }
                .padding(L16Metric.rowInset)
            }
            HStack {
                L16SealTile(glyph: "场")
                L16SealTile(glyph: "夜", kind: .gold)
                L16SealTile(glyph: "十", kind: .off)
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }
    .background(CheinColor.ground)
}

extension L16SealTile.Kind {
    /// `sealOf` in growth.js: locked → dashed outline; rare and above in gold; common in seal red.
    static func of(_ badge: L16Badge) -> Self {
        if badge.locked { return .off }
        return badge.rarity.zh == "普通" ? .seal : .gold
    }
}

/// `R.empty({ seal })`: an outline seal, 22 pt bold title, optional line, one compact secondary capsule.
struct L16SealEmpty: View {
    let glyph: String
    let title: String
    var detail: String?
    var action: String?
    var perform: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            L16SealTile(glyph: glyph, kind: .off, size: CheinHit.minimum + CheinSpace.side + CheinRadius.xs / 2)
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let action, let perform {
                Button(action: perform) {
                    Text(action)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.titleToContent - CheinRadius.xs / 4)
                        .frame(minWidth: CheinHit.minimum * 3 + CheinRadius.xs, minHeight: CheinHit.minimum)
                        .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                        .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5))
                }
                .buttonStyle(L16Press())
                .padding(.top, CheinRadius.xs / 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.vertical, CheinSpace.sectionTop)
    }
}
