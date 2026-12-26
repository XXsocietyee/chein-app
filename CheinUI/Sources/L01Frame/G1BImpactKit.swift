import CheinDesign
import SwiftUI

// G1B · direction A (R5 `00-r5a-kit.js`) pieces for impact-month, impact-memory, safety-share and privacy-nearby.
// Prototype geometry: side margin 16 pt (UI standard), cards on `--card` (#231D17), 20 pt card radius as rendered (CheinRadius.card),
// section titles 22 bold with a quiet trailing link, rows 68 pt with 44 pt media, 13 pt grey list foot,
// one sticky white primary docked at the bottom.

enum G1BMetrics {
    /// `.r5-item` min-height.
    static let row: CGFloat = 68
    /// `.r5-im` 44 × 44, 12 radius.
    static let media: CGFloat = 44
    static let hairline: CGFloat = 0.5
    /// `.r5-item + .r5-item::before`: 18 pt in, 74 pt where the row has media.
    static let hairlineInset: CGFloat = 18
    static let hairlineMediaInset: CGFloat = 74
    /// `.r5-sec` 32 above / 12 below.
    static let sectionTop: CGFloat = 32
    /// `.imp-bars` height and grid step.
    static let barsHeight: CGFloat = 84
}

/// `.r5-kick`: 13 semibold accent line under the large title.
struct G1BKicker: View {
    let text: CheinCopy

    var body: some View {
        L01Text(text)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.accent)
            .padding(.horizontal, CheinSpace.side)
    }
}

/// `.r5-sec`: 22 bold title, trailing `.r5-link` (15 ink2 + chevron).
struct G1BSection: View {
    let title: CheinCopy
    var link: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            L01Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            if let link {
                if let action {
                    Button {
                        taps += 1
                        action()
                    } label: { linkLabel(link) }
                        .buttonStyle(L01ImpactFadePress())
                        .cheinHaptic(.selection, trigger: taps)
                } else {
                    L01Text(link)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, G1BMetrics.sectionTop)
        .padding(.bottom, CheinRadius.s)
    }

    private func linkLabel(_ link: CheinCopy) -> some View {
        HStack(spacing: 2) {
            Text(link.text(lang))
            Image(systemName: "chevron.right")
                .font(.chein(.caption, weight: .semibold))
                .opacity(0.6)
        }
        .font(.chein(.subhead))
        .foregroundStyle(CheinColor.textSecondary)
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }
}

/// `.r5-list`: one card, rows separated by hairlines inset past the media.
struct G1BList<Content: View>: View {
    var foot: CheinCopy? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Every row draws the hairline over itself (`G1BRow`); the first one stands above the edge and is cut off.
            VStack(spacing: 0) { content() }
                .padding(.top, -G1BMetrics.hairline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            if let foot {
                L01Text(foot)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side + CheinSpace.side + 4)
                    .padding(.top, CheinRadius.xs)
            }
        }
    }
}

/// `.r5-item`: leading media, 17 semibold title, 14 ink2 subtitle, 15 semibold value, chevron when tappable.
struct G1BRow<Lead: View>: View {
    let title: CheinCopy
    var subtitle: CheinCopy? = nil
    var value: CheinCopy? = nil
    var destructive = false
    var chevron = true
    var action: (() -> Void)? = nil
    @ViewBuilder var lead: () -> Lead
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var taps = 0

    var body: some View {
        if let action {
            Button {
                taps += 1
                action()
            } label: { row(tappable: true) }
                .buttonStyle(L01ImpactRowPress())
                .cheinHaptic(.selection, trigger: taps)
        } else {
            row(tappable: false)
        }
    }

    private func row(tappable: Bool) -> some View {
        HStack(spacing: 14) {
            lead()
            VStack(alignment: .leading, spacing: 3) {
                L01Text(title)
                    .font(.chein(.body, weight: destructive ? .regular : .semibold))
                    .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.textPrimary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                if let subtitle {
                    // `.r5-row .s`: one line, ellipsis (reference); accessibility sizes reflow, whole.
                    L01Text(subtitle)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                }
                // Beside the title the value would leave it a column that breaks its words.
                if typeSize.isAccessibilitySize, let value { valueText(value) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize, let value {
                valueText(value)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: true, vertical: false)
            }
            if tappable && chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.4))
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: G1BMetrics.row, alignment: .leading)
        .contentShape(Rectangle())
        .overlay(alignment: .top) {
            Rectangle()
                .fill(CheinColor.separator)
                .frame(height: G1BMetrics.hairline)
                .padding(.leading, Lead.self == EmptyView.self ? G1BMetrics.hairlineInset : G1BMetrics.hairlineMediaInset)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private func valueText(_ value: CheinCopy) -> some View {
        L01Text(value)
            .font(.chein(.subhead, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(CheinColor.textSecondary)
    }
}

extension G1BRow where Lead == EmptyView {
    init(title: CheinCopy, subtitle: CheinCopy? = nil, value: CheinCopy? = nil, destructive: Bool = false, chevron: Bool = true, action: (() -> Void)? = nil) {
        self.init(title: title, subtitle: subtitle, value: value, destructive: destructive, chevron: chevron, action: action, lead: { EmptyView() })
    }
}

/// `.r5-im.ic`: 44 pt tinted icon tile with a white symbol.
struct G1BIconTile: View {
    let symbol: String
    var tint: Color = CheinColor.raised

    var body: some View {
        Image(systemName: symbol)
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: G1BMetrics.media, height: G1BMetrics.media)
            .background(tint, in: CheinRadius.continuous(CheinRadius.s))
            .accessibilityHidden(true)
    }
}

/// `.r5-stats`: equal columns, 30 bold value, 13 ink2 label, no tiles.
struct G1BStat: Identifiable {
    var id: String { label.zh }
    let value: String
    let label: CheinCopy
    var action: (() -> Void)? = nil
}

struct G1BStats: View {
    let items: [G1BStat]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At accessibility sizes the stats stack, one per line, and the value is never cut (audit 14).
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.s))
        layout {
            ForEach(items) { item in
                if let action = item.action {
                    Button(action: action) { cell(item) }
                        .buttonStyle(L01ImpactFadePress())
                } else {
                    cell(item)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 20)
        .padding(.bottom, 4)
    }

    private func cell(_ item: G1BStat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.value)
                .font(.chein(.title1, weight: .bold))
                .monospacedDigit()
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.6)
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(item.label)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// `.imp-chart`: 每日距离 card — header, rounded accent columns on a 2-line grid, today ringed, date labels.
struct G1BDailyChart: View {
    let title: CheinCopy
    let daily: [Double]
    let days: Int
    let start: CheinCopy
    let end: CheinCopy
    var grown = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    private var walked: Int { daily.filter { $0 > 0 }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                L01Text(title)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Text(CheinCopy(zh: "\(walked) 天", en: "\(walked) \(walked == 1 ? "day" : "days")").text(lang))
                    .font(.chein(.footnote))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .padding(.bottom, CheinRadius.s)
            bars
                .frame(height: G1BMetrics.barsHeight)
                .background(alignment: .top) { grid }
            // At accessibility sizes the date line stacks (audit 14).
            let dates = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                : AnyLayout(HStackLayout())
            dates {
                L01Text(start)
                if !typeSize.isAccessibilitySize { Spacer() }
                L01Text(CheinCopy(zh: "今天", en: "Today"))
                if !typeSize.isAccessibilitySize { Spacer() }
                L01Text(end)
            }
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(CheinColor.textTertiary)
            .padding(.top, CheinRadius.xs)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "走了 \(walked) 天", en: "Walked on \(walked) \(walked == 1 ? "day" : "days")").text(lang)))
    }

    private var grid: some View {
        VStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { _ in
                Rectangle().fill(CheinColor.separator).frame(height: 1)
                Spacer(minLength: 0)
            }
            Rectangle().fill(CheinColor.separator).frame(height: 1)
        }
        .frame(height: G1BMetrics.barsHeight)
    }

    private var bars: some View {
        let maxValue = max(daily.max() ?? 1, 1)
        let today = daily.count - 1
        return HStack(alignment: .bottom, spacing: 3) {
            ForEach(0..<max(days, 1), id: \.self) { day in
                if day >= daily.count {
                    Color.clear.frame(maxWidth: .infinity)
                } else {
                    let value = daily[day]
                    let share = value > 0 ? max(0.08, value / maxValue) : 0
                    UnevenRoundedRectangle(cornerRadii: .init(topLeading: 4, bottomLeading: 1, bottomTrailing: 1, topTrailing: 4), style: .continuous)
                        .fill(value > 0 ? CheinColor.accent : CheinColor.textPrimary.opacity(0.12))
                        .frame(maxWidth: .infinity)
                        .frame(height: value > 0 ? max(3, G1BMetrics.barsHeight * CGFloat(share)) : 3)
                        .overlay {
                            if day == today && value > 0 {
                                UnevenRoundedRectangle(cornerRadii: .init(topLeading: 6, bottomLeading: 3, bottomTrailing: 3, topTrailing: 6), style: .continuous)
                                    .stroke(CheinColor.accent, lineWidth: 1.5)
                                    .padding(-3.5)
                            }
                        }
                        .scaleEffect(x: 1, y: grown || reduce ? 1 : 0.001, anchor: .bottom)
                        .animation(reduce ? nil : CheinMotion.push.delay(Double(day) * L01ImpactTime.barStagger), value: grown)
                }
            }
        }
        .padding(.horizontal, 3.5)
    }
}

/// `.r5-cta`: the one white primary, sticky at the bottom over a fade of the page colour.
struct G1BDockCTA: ViewModifier {
    let title: CheinCopy
    var enabled = true
    let action: () -> Void

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if enabled {
                L01ImpactPill(title: title, kind: .primary, haptic: .medium, action: action)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side)
                    .padding(.bottom, CheinRadius.xs)
                    // The kit fade (`.cta`): no row stays readable beside or below the button.
                    .cheinBottomFade(overlapping: CheinSpace.side)
            }
        }
    }
}

extension View {
    func g1bDockCTA(_ title: CheinCopy, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        modifier(G1BDockCTA(title: title, enabled: enabled, action: action))
    }
}

/// `.imp-dot.me i` / `.imp-tl i`: a player's find as a tiny turned seal square (seal red, on-seal ring);
/// pending finds are hollow with a gold inner ring (`.p`).
struct G1BMemorySeal: View {
    var size: CGFloat = 12
    var pending = false
    var ring = true

    var body: some View {
        CheinRadius.continuous(size * 0.22)
            .fill(pending ? CheinColor.ground : CheinPalette.player.seal)
            .overlay {
                if pending {
                    CheinRadius.continuous(size * 0.22).strokeBorder(G1BTone.gold, lineWidth: 1.5)
                }
            }
            .background {
                if ring && !pending {
                    CheinRadius.continuous(size * 0.3).fill(G1BTone.onSeal).padding(-1.5)
                }
            }
            .frame(width: size, height: size)
            .rotationEffect(.degrees(-6))
            .shadow(color: .black.opacity(ring ? 0.5 : 0), radius: 3, y: 2)
            .accessibilityHidden(true)
    }
}

/// Direction A accents from the kit (`--gold` #D9B54A, `--on-seal` #FFF3EA).
enum G1BTone {
    static let gold = CheinPaper.gold
    static let onSeal = CheinSealTone.onSeal
    static let jadeTile = CheinSealTone.tileJade
    static let goldTile = CheinSealTone.tileGold
    static let stoneTile = CheinSealTone.tileStone
}
