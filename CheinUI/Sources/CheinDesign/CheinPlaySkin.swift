import SwiftUI

// Additive kit: the play lane's Direction A parts (proto/integrated-1218 `gameplay/zzzz-r4-1219f.js` seal kit,
// `.r4-list` inset-grouped rows, `.r4-stats` NRC numbers, `.r4-go` capsules). Colours are `CheinPaper` tokens only.

/// `.r4-seal` states: `on` solid grey seal with the inner rule, tilted −2°; `next` dashed accent outline;
/// `todo` an empty square with a hairline ring.
public enum CheinSealState: Sendable {
    case on, next, todo
}

/// `R4.seal(glyph, { size, state })`.
public struct CheinPlaySeal: View {
    private let glyph: String
    private let size: CGFloat
    private let state: CheinSealState

    public init(_ glyph: String, size: CGFloat = 44, state: CheinSealState = .on) {
        self.glyph = glyph
        self.size = size
        self.state = state
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
        Text(glyph)
            .font(.cheinSerif(size * 0.56, relativeTo: .body))
            .dynamicTypeSize(.large)
            .foregroundStyle(ink)
            .frame(width: size, height: size)
            .background {
                switch state {
                case .on:
                    shape.fill(CheinPaper.seal)
                case .next:
                    shape.strokeBorder(CheinPaper.accent, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                case .todo:
                    shape.strokeBorder(CheinPaper.line, lineWidth: 1.5)
                }
            }
            .overlay {
                if state == .on {
                    RoundedRectangle(cornerRadius: size * 0.08, style: .continuous)
                        .strokeBorder(CheinPaper.onSeal.opacity(0.55), lineWidth: max(1, size * 0.035))
                        .padding(size * 0.07)
                }
            }
            .rotationEffect(.degrees(state == .on ? -2 : 0))
            .accessibilityHidden(true)
    }

    private var ink: Color {
        switch state {
        case .on: return CheinPaper.onSeal
        case .next: return CheinPaper.accent
        case .todo: return CheinPaper.ink3
        }
    }
}

/// `.r4-gh` group header (13 pt, ink3, 36 pt inset) above an inset-grouped list.
public struct CheinPaperGroupHeader: View {
    private let title: String

    public init(_ title: String) { self.title = title }

    public var body: some View {
        Text(title)
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaper.ink3)
            .padding(.horizontal, 16)
            .padding(.top, 30)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// `.r4-list`: card ground, 26 pt continuous corners; rows draw their own hairlines.
public struct CheinPlayGroup<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        VStack(spacing: 0) { content }
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

/// The leading mark of a `.r4-row`.
public enum CheinPlayLead {
    case none
    /// 36 pt raised tile with one SF Symbol.
    case icon(String)
    /// 36 pt seal.
    case seal(String, CheinSealState)
}

/// `.r4-row`: ≥ 60 pt (72 tall), 10/18 padding, 14 pt gap; title 17/500, sub 14 ink2, trailing value 15 ink2, chevron.
public struct CheinPaperRowLabel: View {
    private let lead: CheinPlayLead
    private let title: String
    private let subtitle: String?
    private let value: String?
    private let tall: Bool
    private let chevron: Bool
    private let divider: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(lead: CheinPlayLead = .none, title: String, subtitle: String? = nil, value: String? = nil, tall: Bool = false, chevron: Bool = true, divider: Bool = false) {
        self.lead = lead
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.tall = tall
        self.chevron = chevron
        self.divider = divider
    }

    private var hasLead: Bool {
        if case .none = lead { return false }
        return true
    }

    public var body: some View {
        HStack(spacing: 14) {
            switch lead {
            case .none:
                EmptyView()
            case .icon(let symbol):
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .medium))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(CheinPaper.ink)
                    .frame(width: 36, height: 36)
                    .background(CheinPaper.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
            case .seal(let glyph, let state):
                CheinPlaySeal(glyph, size: 36, state: state)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinPaper.ink)
                    .multilineTextAlignment(.leading)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .multilineTextAlignment(.leading)
                }
                // Beside the title there is no room for a value at accessibility sizes.
                if typeSize.isAccessibilitySize { valueText }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize { valueText.fixedSize() }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink.opacity(0.38))
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, minHeight: tall ? 72 : 60, alignment: .leading)
        .overlay(alignment: .top) {
            if divider {
                Rectangle()
                    .fill(CheinPaper.line)
                    .frame(height: 0.5)
                    .padding(.leading, hasLead ? 68 : 18)
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder private var valueText: some View {
        if let value {
            Text(value)
                .font(.chein(.subhead))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink2)
        }
    }
}

/// Pressed `.r4-row` / `button:active`: the `--r4-fill` wash.
public struct CheinPaperRowStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinPaper.fill : Color.clear)
    }
}

/// `.r4-sec`: 22 pt bold section title with an optional trailing 全部 › link.
public struct CheinPlaySection: View {
    private let title: String
    private let link: String?
    private let action: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ title: String, link: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.link = link
        self.action = action
    }

    public var body: some View {
        CheinLargeText.line(typeSize, alignment: .firstTextBaseline, stacked: 0) {
            Text(title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            if let link, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(link)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .accessibilityHidden(true)
                    }
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinPaper.ink2)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 32)
        .padding(.bottom, 12 - 6)
    }
}

/// One `.r4-st` NRC number: value (30 pt, 40 pt big) with a small unit, label 13 pt ink2.
public struct CheinPlayStat: View {
    private let value: String
    private let unit: String?
    private let label: String
    private let big: Bool

    public init(_ value: String, unit: String? = nil, label: String, big: Bool = false) {
        self.value = value
        self.unit = unit
        self.label = label
        self.big = big
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(big ? .largeTitle : .title, design: .default, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                if let unit {
                    Text(unit)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink2)
                }
            }
            Text(label)
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// `.r4-go`: the 36 pt card capsule — `prominent` white on black (继续), otherwise the ink fill (开始).
public struct CheinPaperCapsuleStyle: ButtonStyle {
    private let prominent: Bool

    public init(prominent: Bool) { self.prominent = prominent }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(prominent ? CheinPaper.ground : CheinPaper.ink)
            .padding(.horizontal, 18)
            .frame(minHeight: 36)
            .background(prominent ? CheinPaper.cream : CheinPaper.fill, in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
            .modifier(CheinDisabledLook())
    }
}

/// `.btn.primary` / `.btn.secondary` on the play skin: 52 pt capsules, white prominent or ink-fill secondary.
public struct CheinPaperButtonStyle: ButtonStyle {
    private let prominent: Bool

    public init(prominent: Bool = true) { self.prominent = prominent }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(prominent ? CheinPaper.ground : CheinPaper.ink)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(prominent ? CheinPaper.cream : CheinPaper.fill, in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
            .modifier(CheinDisabledLook())
    }
}
