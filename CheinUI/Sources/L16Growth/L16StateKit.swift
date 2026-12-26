import SwiftUI
import CheinDesign

/// The lane's one centred state (c7 `.state-box` under the R5 skin, proto pages/core/c7-kit-1219e.js +
/// bets-passport/00-r5a-kit.js): a 64 pt icon tile (20 pt corners, hairline, soft shadow) on two faint rings
/// (+20 / +42 pt), a 22 pt bold title, one 15 pt grey line and one intrinsic-width 44 pt capsule (min 140 pt).
/// Every lane state box (L16Status, L16GrowStateBox, L16BadgeWallStateBox, L16ComplStateBox, L16CharStatus) draws
/// through this. Kit request: `CheinStateTile` in CheinDesign.
enum L16StateMetric {
    /// `.state-box .ico` 64 × 64, 20 pt corners.
    static let tile: CGFloat = CheinHit.minimum + CheinRadius.card
    static let tileRadius: CGFloat = CheinRadius.card
    /// `::before` inset −20 pt and `::after` inset −42 pt.
    static let innerRing: CGFloat = tile + CheinRadius.card * 2
    static let outerRing: CGFloat = tile + (CheinRadius.card + CheinRadius.s + CheinRadius.xs + 2) * 2
    /// `.r5a .state-box .btn` min-width 140.
    static let buttonMin: CGFloat = CheinHit.minimum * 3 + CheinRadius.xs
    /// `.ico` margin-bottom 10 + gap 8; the rings reach 42 pt above the tile.
    static let tileBottom: CGFloat = CheinRadius.s - 2
    static let ringReach: CGFloat = (outerRing - tile) / 2
}

/// The filled SF Symbol nearest each prototype icon (the reference glyphs are solid).
enum L16StateGlyph {
    static func solid(_ symbol: String) -> String {
        switch symbol {
        case "exclamationmark.triangle": return "exclamationmark.triangle.fill"
        case "lock": return "lock.fill"
        case "person": return "person.fill"
        case "star": return "star.fill"
        case "video": return "video.fill"
        case "ticket": return "ticket.fill"
        case "tray": return "tray.fill"
        case "trophy": return "trophy.fill"
        default: return symbol
        }
    }
}

/// `.state-box .ico` with its two rings. `spinning` swaps the glyph for the lane spinner.
struct L16StateTile: View {
    let symbol: String
    var spinning = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        ZStack {
            if spinning {
                L16GrowSpinner(tint: CheinColor.textSecondary)
            } else {
                // 12-21 pairs: the reference glyph spans ~58 % of the 64 pt tile (≈ 36 pt), not a 22 pt icon.
                Image(systemName: L16StateGlyph.solid(symbol))
                    .font(.chein(.largeTitle, weight: .semibold))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge) // the tile keeps its size
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .frame(width: L16StateMetric.tile, height: L16StateMetric.tile)
        .background(
            LinearGradient(colors: [CheinColor.raised, CheinColor.surface], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: CheinRadius.continuous(L16StateMetric.tileRadius)
        )
        .overlay(
            CheinRadius.continuous(L16StateMetric.tileRadius)
                .strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.4), radius: CheinRadius.s, y: CheinRadius.xs)
        .background {
            ZStack {
                Circle()
                    .strokeBorder(CheinColor.textPrimary.opacity(0.07), lineWidth: 1)
                    .frame(width: L16StateMetric.innerRing, height: L16StateMetric.innerRing)
                Circle()
                    .strokeBorder(CheinColor.textPrimary.opacity(0.035), lineWidth: 1)
                    .frame(width: L16StateMetric.outerRing, height: L16StateMetric.outerRing)
            }
        }
        .offset(y: shown || reduceMotion ? 0 : CheinRadius.xs)
        .opacity(shown || reduceMotion ? 1 : 0)
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { shown = true }
        }
        .accessibilityHidden(true)
    }
}

/// The state-box capsule: white primary (重试 / 刷新 / 登录 / 重新加载) or dark secondary (去探索). `busy` behaves like
/// `data-busy`: the label gives way to a spinner for 900 ms, then the action runs with a success haptic.
struct L16StatePill: View {
    let title: String
    var kind: CheinButton.Kind = .primary
    var busy = false
    let action: () -> Void
    @State private var spinning = false
    @State private var taps = 0
    @State private var done = 0

    private var primary: Bool { kind == .primary }

    var body: some View {
        Button {
            guard !spinning else { return }
            taps += 1
            guard busy else {
                action()
                return
            }
            spinning = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: L16GrowMotion.busyNanos)
                spinning = false
                done += 1
                action()
            }
        } label: {
            ZStack {
                Text(title)
                    .font(.chein(.subhead, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(spinning ? 0 : 1)
                if spinning {
                    L16GrowSpinner(tint: primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs - 2)
            .frame(minWidth: L16StateMetric.buttonMin, minHeight: CheinHit.minimum)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .overlay {
                if !primary {
                    Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(L16Press())
        .allowsHitTesting(!spinning)
        .animation(CheinMotion.press, value: spinning)
        .cheinHaptic(primary ? .medium : .selection, trigger: taps)
        .cheinHaptic(.success, trigger: done)
        .accessibilityLabel(Text(title))
        .l16LoadingValue(spinning)
    }
}

extension View {
    /// `.state-box .btn` margin-top 14 on top of the 8 pt gap. Applied by each caller inside its `if`, so a
    /// state without an action adds no space.
    func l16StateActionGap() -> some View {
        padding(.top, CheinRadius.s + 2)
    }
}

/// The centred state: tile on rings (or no tile), title, one line, one action (wrapped in `l16StateActionGap()`).
struct L16StateLayout<Action: View>: View {
    @Environment(\.cheinLang) private var lang
    var symbol: String?
    var spinning = false
    let title: CheinCopy
    var detail: CheinCopy?
    @ViewBuilder var action: () -> Action

    var body: some View {
        VStack(spacing: CheinRadius.xs) {
            if symbol != nil || spinning {
                L16StateTile(symbol: symbol ?? "tray", spinning: spinning)
                    .padding(.bottom, L16StateMetric.tileBottom)
            }
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail, !detail.text(lang).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            action()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side + CheinRadius.card)
        .padding(.top, CheinSpace.titleToContent + L16StateMetric.ringReach - CheinRadius.s)
        .padding(.bottom, CheinSpace.titleToContent + CheinRadius.xs)
        .accessibilityElement(children: .contain)
    }
}

extension L16StateLayout where Action == EmptyView {
    init(symbol: String?, spinning: Bool = false, title: CheinCopy, detail: CheinCopy? = nil) {
        self.init(symbol: symbol, spinning: spinning, title: title, detail: detail) { EmptyView() }
    }
}

/// `ui.skeleton('detail')`: a 260 pt full-bleed block, then a 70 % line, a 50 % line and two 120 pt cards.
struct L16DetailBones: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L16GrowBone(height: CheinSpace.rowHeight * 4 + CheinRadius.s, corner: 0)
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L16GrowBone(height: CheinSpace.titleToContent + 4)
                    .containerRelativeFrame(.horizontal) { width, _ in width * 0.62 }
                L16GrowBone(height: CheinSpace.side)
                    .containerRelativeFrame(.horizontal) { width, _ in width * 0.44 }
                L16GrowBone(height: CheinSpace.rowHeight * 2 - 4, corner: CheinRadius.m)
                L16GrowBone(height: CheinSpace.rowHeight * 2 - 4, corner: CheinRadius.m)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs / 2)
        }
        .accessibilityElement(children: .ignore)
        .l16LoadingLabel()
    }
}

/// `<div class="pad gap12">` of `count` blocks `height` tall (`ui.skeleton('cards')` is 3 × 180).
struct L16BlockBones: View {
    var count = 3
    var height: CGFloat = CheinSpace.rowHeight * 3 - CheinRadius.xs / 2

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<count, id: \.self) { _ in
                L16GrowBone(height: height, corner: CheinRadius.s)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .l16LoadingLabel()
    }
}

/// `R.empty({ icon })` (`.r5-empty`, bets-passport/00-r5a-kit.js): an inline section empty with no tile: a 30 pt ink3
/// glyph, a 22 pt bold title, one 15 pt grey line and a dark secondary capsule (min 140 pt).
struct L16InlineEmpty: View {
    @Environment(\.cheinLang) private var lang
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var busy = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail, !detail.text(lang).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                L16StatePill(title: actionTitle.text(lang), kind: .secondary, busy: busy, action: action)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.vertical, CheinSpace.sectionTop + CheinRadius.s)
        .accessibilityElement(children: .contain)
    }
}
