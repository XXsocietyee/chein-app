import CheinDesign
import SwiftUI

/// Prototype press feedback for tappable rows and cards (proto.css `:active` → scale .97 + brightness 1.12).
/// `OfficePressStyle` only scales, so the check-in and customer-detail cards use this one.
struct L09CheckinPressStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .brightness(configuration.isPressed ? 0.06 : 0)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

enum L09CheckinSkeletonKind {
    case cards
    case profile
}

/// Prototype `ui.skeleton('cards' | 'profile')` + the `clubs-b-hint` status line, with the shimmering `.sk` blocks.
struct L09CheckinSkeleton: View {
    let label: CheinCopy
    var kind: L09CheckinSkeletonKind = .cards
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            switch kind {
            case .cards:
                ForEach(0..<3, id: \.self) { _ in
                    block(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.fieldHeight - CheinRadius.xs)
                }
            case .profile:
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    L09CheckinShimmer {
                        Circle().fill(CheinColor.surface)
                    }
                    .frame(width: CheinSpace.fieldHeight + CheinSpace.side, height: CheinSpace.fieldHeight + CheinSpace.side)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        GeometryReader { geo in
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                block(height: CheinSpace.titleToContent - CheinRadius.xs / 4)
                                    .frame(width: geo.size.width * 0.6)
                                block(height: CheinSpace.side - CheinRadius.xs / 4)
                                    .frame(width: geo.size.width * 0.4)
                            }
                        }
                        .frame(height: CheinSpace.titleToContent + CheinSpace.side + CheinRadius.xs)
                    }
                    .frame(maxWidth: .infinity)
                }
                block(height: CheinSpace.cta)
                block(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.side)
            }
            OfficeText(copy: label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinRadius.xs)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func block(height: CGFloat) -> some View {
        return L09CheckinShimmer {
            CheinRadius.continuous(CheinRadius.s).fill(CheinColor.surface)
        }
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
    }
}

/// The `.sk` shimmer: a soft highlight that sweeps across the block (1.4 s loop in the prototype).
/// Reduce Motion keeps the block static.
struct L09CheckinShimmer<Block: View>: View {
    @ViewBuilder var shape: () -> Block
    @State private var sweep = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        shape()
            .overlay {
                GeometryReader { geo in
                    LinearGradient(
                        colors: [CheinColor.textPrimary.opacity(0), CheinColor.textPrimary.opacity(0.05), CheinColor.textPrimary.opacity(0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.6)
                    .offset(x: sweep ? geo.size.width : -geo.size.width * 0.6)
                }
                .mask { shape() }
                .allowsHitTesting(false)
                .opacity(reduceMotion ? 0 : 1)
            }
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.push.speed(0.3).repeatForever(autoreverses: false)) {
                    sweep = true
                }
            }
    }
}

/// Prototype `P.undoToast`: label + 撤销 for 4 s (CheinUndo.window). Destructive taps on these pages use it.
struct L09CheckinUndoBar: View {
    let label: CheinCopy
    let onUndo: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            OfficeText(copy: label, style: .footnote, weight: .semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                taps += 1
                onUndo()
            } label: {
                Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L09CheckinPressStyle(pressedScale: 0.94))
            .cheinHaptic(.light, trigger: taps)
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.xs)
        .padding(.vertical, CheinRadius.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.sectionTop)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - r3 / c7 kit pieces used by the check-in, customer and settlement pages

/// `P.r3.dot(tone, word)`: a 7 pt dot in the status tone, then the word in 14 pt medium secondary ink.
struct L09Dot: View {
    let tone: Color
    let word: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs * 3 / 4) {
            Circle()
                .fill(tone)
                .frame(width: 7, height: 7)
            Text(word.text(lang))
                .font(.chein(.footnote, weight: .medium))
                .foregroundStyle(CheinColor.textSecondary)
                .lineLimit(1)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// One `P.r3.kv` row: key left in secondary ink, value right in 16 pt medium.
struct L09KVItem {
    let key: CheinCopy
    let value: String
    var valueColor: Color = CheinColor.textPrimary
    var strike: Bool = false
    var strong: Bool = false
}

/// `P.r3.kv`: a 20 pt card of ≥52 pt key-value rows with inset hairlines.
struct L09KVCard: View {
    let rows: [L09KVItem]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    Text(row.key.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize()
                    Spacer(minLength: 0)
                    Text(row.value)
                        .font(.chein(.body, weight: row.strong ? .bold : .medium))
                        .foregroundStyle(row.valueColor)
                        .strikethrough(row.strike)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .overlay(alignment: .top) {
                    if index > 0 {
                        Rectangle()
                            .fill(CheinColor.separator)
                            .frame(height: 0.5)
                            .padding(.leading, CheinSpace.side)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `P.c7.steps(labels, cur)`: 22 pt discs on a 2 pt rail — done steps green with a check, the current one in the
/// accent with a halo, the rest unlit; the rail fills green up to the current step.
struct L09Steps: View {
    let labels: [CheinCopy]
    /// Index of the current step (`labels.count` = all done).
    let current: Int
    @Environment(\.cheinLang) private var lang

    private var disc: CGFloat { 22 }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                let done = index < current
                let isCurrent = index == current
                VStack(spacing: CheinRadius.xs) {
                    ZStack {
                        if isCurrent {
                            Circle()
                                .fill(CheinColor.accent.opacity(0.3))
                                .frame(width: disc + 14, height: disc + 14)
                            Circle()
                                .fill(CheinColor.surface)
                                .frame(width: disc + 8, height: disc + 8)
                        }
                        Circle()
                            .fill(done ? CheinColor.success : (isCurrent ? CheinColor.accent : CheinColor.raised))
                            .frame(width: disc, height: disc)
                        if done {
                            Image(systemName: "checkmark")
                                .font(.chein(.caption, weight: .bold))
                                .imageScale(.small)
                                .foregroundStyle(CheinColor.ground)
                        }
                    }
                    .frame(width: disc, height: disc)
                    .frame(maxWidth: .infinity)
                    .background {
                        HStack(spacing: 0) {
                            Rectangle()
                                .fill(index <= current ? CheinColor.success : CheinColor.raised)
                                .opacity(index == 0 ? 0 : 1)
                            Rectangle()
                                .fill(index < current ? CheinColor.success : CheinColor.raised)
                                .opacity(index == labels.count - 1 ? 0 : 1)
                        }
                        .frame(height: 2)
                    }
                    Text(label.text(lang))
                        .font(.chein(.footnote, weight: isCurrent ? .semibold : .regular))
                        .foregroundStyle(done || isCurrent ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken))
    }

    private var spoken: String {
        var parts: [String] = []
        for (index, label) in labels.enumerated() {
            let mark: CheinCopy
            if index < current {
                mark = CheinCopy(zh: "已完成", en: "done")
            } else if index == current {
                mark = CheinCopy(zh: "当前", en: "current")
            } else {
                mark = CheinCopy(zh: "未开始", en: "not yet")
            }
            parts.append(label.text(lang) + " " + mark.text(lang))
        }
        return parts.joined(separator: "，")
    }
}

/// `B.hero(value, label, '¥')`: one big 56 pt figure (the currency sign at 26 pt), the label under it.
/// A value that starts with ¥ (a server amount text) is split the same way; the text itself is never recomputed.
struct L09Hero: View {
    let value: String
    let label: CheinCopy
    var currency: String? = nil
    @Environment(\.cheinLang) private var lang

    private var parts: (String?, String) {
        if let currency { return (currency, value) }
        if value.hasPrefix("¥") { return ("¥", String(value.dropFirst())) }
        return (nil, value)
    }

    var body: some View {
        let split = parts
        return VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                if let sign = split.0 {
                    Text(sign)
                        .font(.cheinFigure(26, weight: .bold, relativeTo: .title))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                Text(split.1)
                    .font(.cheinFigure(56, weight: .heavy, relativeTo: .largeTitle))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
            }
            Text(label.text(lang))
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label.text(lang) + " " + value))
    }
}

/// One `P.c7.stat` item: a 34 pt figure over a 13 pt faint label with an optional status dot.
struct L09StatItem {
    let value: String
    let label: CheinCopy
    var dot: Color? = nil
}

/// `P.c7.stat(items)`: equal columns (gap 12), no tiles.
struct L09Stats: View {
    let items: [L09StatItem]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: CheinRadius.xs * 3 / 4) {
                    Text(item.value)
                        .font(.cheinFigure(34, weight: .bold, relativeTo: .title))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                    HStack(alignment: .center, spacing: CheinRadius.xs * 3 / 4) {
                        if let dot = item.dot {
                            Circle().fill(dot).frame(width: 7, height: 7)
                        }
                        Text(item.label.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(item.label.text(lang) + " " + item.value))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}
