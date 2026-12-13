import SwiftUI
import CheinDesign

// Shared pieces for `search` and `search-results` (proto home-search/search.js + 00-shared.js).

/// Prototype beats: `data-busy` = 900 ms, auto search = 900 ms, load-more = 800 ms,
/// category highlight before push = 180 ms, `.tap-hl` before push = 90 ms.
enum L02SRTime {
    static let busy: UInt64 = 900_000_000
    static let page: UInt64 = 800_000_000
    static let pick: UInt64 = 180_000_000
    static let tap: UInt64 = 90_000_000
}

/// The filter sheet's 搜索 pushes `search-results` with `params.filter`; the results bar then shows the blue chip.
enum L02SRMemo {
    nonisolated(unsafe) static var filterApplied = false

    /// `fgo` label: date part + `¥min-max`, joined by " · ".
    static func label(_ filter: L02Filter, _ lang: CheinLang) -> String {
        var parts: [String] = []
        if filter.date == "1" { parts.append(L02Copy.today.text(lang)) }
        if filter.date == "2" { parts.append(L02Copy.tomorrow.text(lang)) }
        if filter.date == "3" { parts.append(CheinCopy(zh: "自选日期", en: "Choose dates").text(lang)) }
        parts.append("¥\(filter.minPrice)-\(filter.maxPrice)")
        return parts.joined(separator: " · ")
    }
}

enum L02SRTone {
    case warn
    case err

    var ink: Color { self == .warn ? CheinColor.warning : CheinColor.destructive }
}

/// `.sk`: surface block with a sweeping highlight.
struct L02SRSkeleton: View {
    let height: CGFloat
    var radius: CGFloat = CheinRadius.s
    @State private var sweep = false

    var body: some View {
        CheinRadius.continuous(radius)
            .fill(CheinColor.surface)
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
            .overlay {
                GeometryReader { geo in
                    LinearGradient(
                        colors: [CheinColor.surface.opacity(0), CheinColor.secondaryFill, CheinColor.surface.opacity(0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width / 2)
                    .offset(x: sweep ? geo.size.width : -geo.size.width / 2)
                }
            }
            .clipShape(CheinRadius.continuous(radius))
            .onAppear {
                withAnimation(CheinMotion.push.speed(0.3).repeatForever(autoreverses: false)) { sweep = true }
            }
            .accessibilityHidden(true)
    }
}

/// `.btn.busy::after`: the label gives way to a spinner while the action runs.
struct L02SRPill: View {
    let title: String
    var symbol: String?
    var primary = false
    var busy = false
    var wide = false
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                HStack(spacing: CheinSpace.cardGap / 2) {
                    if let symbol {
                        Image(systemName: symbol)
                            .font(.chein(.subhead, weight: .semibold))
                    }
                    Text(title)
                        .font(.chein(wide ? .body : .subhead, weight: .semibold))
                        .l02Wrap()
                        .multilineTextAlignment(.center)
                }
                .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, wide ? CheinSpace.side : CheinSpace.titleToContent + CheinRadius.xs / 2)
            .frame(maxWidth: wide ? .infinity : nil)
            .frame(minHeight: wide ? CheinSpace.cta : CheinHit.minimum)
            .background {
                Capsule().fill(primary ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08))
            }
            .overlay {
                if !primary {
                    Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(L02PressStyle(scale: 0.97))
        .allowsHitTesting(!busy)
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// `.banner` / `.banner.err`: tinted strip with an icon, copy and an optional 44 pt text action (never blue).
struct L02SRBanner: View {
    let symbol: String
    let text: String
    var tone: L02SRTone = .warn
    var actionTitle: String?
    var busy = false
    var action: (() -> Void)?
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap / 2) {
            Image(systemName: symbol)
                .font(.chein(.subhead, weight: .semibold))
                .accessibilityHidden(true)
            Text(text)
                .font(.chein(.footnote))
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button {
                    guard !busy else { return }
                    taps += 1
                    action()
                } label: {
                    ZStack {
                        Text(actionTitle)
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .opacity(busy ? 0 : 1)
                        if busy {
                            ProgressView()
                                .tint(CheinColor.textPrimary)
                                .controlSize(.small)
                        }
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L02PressStyle())
                .allowsHitTesting(!busy)
                .cheinHaptic(.selection, trigger: taps)
            }
        }
        .foregroundStyle(tone.ink)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, actionTitle == nil ? CheinRadius.s : 0)
        .background(tone.ink.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.state-box`: centred card — round icon well, title, detail, one pill.
struct L02SRStateBox: View {
    let symbol: String
    let title: String
    let detail: String
    let actionTitle: String
    var primary = true
    var busy = false
    let action: () -> Void

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum + CheinRadius.s, height: CheinHit.minimum + CheinRadius.s)
                .background(CheinColor.surface, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .l02Wrap()
            Text(detail)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .l02Wrap()
            L02SRPill(title: actionTitle, primary: primary, busy: busy, action: action)
                .padding(.top, CheinRadius.xs)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.vertical, CheinSpace.sectionTop + CheinSpace.cardGap / 8)
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.sectionTop - CheinRadius.xs / 4)
        .l02SRFly(0)
    }
}

/// `.home-search-kw button`: 12 pt-radius tile, hairline edge, `:active` scale .96; `.in` rises on the spring.
struct L02SRKeyChip: View {
    let title: String
    let label: String
    var rise = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.footnote, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side - 2)
                .padding(.vertical, CheinRadius.xs)
                .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.s))
                .overlay {
                    CheinRadius.continuous(CheinRadius.s)
                        .strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                }
                .padding(.vertical, CheinRadius.xs / 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.96))
        .modifier(L02SRRise(on: rise))
        .accessibilityLabel(Text(label))
    }
}

/// `@keyframes home-search-rise` (opacity 0, +18 pt → rest) for one freshly added element.
@MainActor
struct L02SRRise: @preconcurrency ViewModifier {
    let on: Bool
    @State private var settled = false

    func body(content: Content) -> some View {
        content
            .opacity(!on || settled ? 1 : 0)
            .offset(y: !on || settled ? 0 : CheinSpace.side + 2)
            .onAppear {
                guard on else { return }
                withAnimation(CheinMotion.pop) { settled = true }
            }
    }
}

/// `.home-search-fly`: rise + fade, staggered 40 ms per card, capped at 200 ms (i ≥ 5).
@MainActor
struct L02SRFly: @preconcurrency ViewModifier {
    let index: Int
    @State private var settled = false

    func body(content: Content) -> some View {
        content
            .opacity(settled ? 1 : 0)
            .offset(y: settled ? 0 : CheinSpace.side + 2)
            .onAppear {
                let delay = index < 5 ? Double(index) * 0.04 : 0.2
                withAnimation(CheinMotion.push.delay(delay)) { settled = true }
            }
    }
}

extension View {
    func l02SRFly(_ index: Int) -> some View {
        modifier(L02SRFly(index: index))
    }
}

/// `.chip.blue` with the filter glyph — the active filter shown under the results bar.
struct L02SRFilterChip: View {
    let text: String

    var body: some View {
        HStack(spacing: CheinSpace.cardGap / 4) {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.chein(.caption, weight: .semibold))
                .accessibilityHidden(true)
            Text(text)
                .font(.chein(.caption, weight: .medium))
                .l02Wrap()
        }
        .foregroundStyle(CheinColor.accent)
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, CheinRadius.xs / 2)
        .background(CheinColor.accent.opacity(0.18), in: Capsule())
    }
}

/// `.home-search-slider`: one track, two 28 pt thumbs (min / max), step 10, kept 10 apart.
struct L02SRRangeSlider: View {
    @Binding var low: Int
    @Binding var high: Int
    let lowLabel: String
    let highLabel: String
    var upper = 500
    var step = 10
    @State private var lowStart: Int?
    @State private var highStart: Int?

    private var knob: CGFloat { CheinRadius.l }

    var body: some View {
        GeometryReader { geo in
            let track = max(geo.size.width - knob, 1)
            let lowX = CGFloat(low) / CGFloat(upper) * track
            let highX = CGFloat(high) / CGFloat(upper) * track
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(CheinColor.secondaryFill)
                    .frame(height: CheinRadius.xs / 2)
                    .padding(.horizontal, knob / 2)
                Capsule()
                    .fill(CheinColor.accent)
                    .frame(width: max(0, highX - lowX), height: CheinRadius.xs / 2)
                    .offset(x: knob / 2 + lowX)
                thumb
                    .offset(x: lowX)
                    .gesture(drag(low: true, track: track))
                    .accessibilityLabel(Text(lowLabel))
                    .accessibilityValue(Text("¥\(low)"))
                    .accessibilityAdjustableAction { dir in
                        low = clampLow(low + (dir == .increment ? step : -step))
                    }
                thumb
                    .offset(x: highX)
                    .gesture(drag(low: false, track: track))
                    .accessibilityLabel(Text(highLabel))
                    .accessibilityValue(Text("¥\(high)"))
                    .accessibilityAdjustableAction { dir in
                        high = clampHigh(high + (dir == .increment ? step : -step))
                    }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: CheinHit.minimum)
    }

    private var thumb: some View {
        Circle()
            .fill(CheinColor.primaryFill)
            .frame(width: knob, height: knob)
            .shadow(color: CheinColor.ground.opacity(0.35), radius: CheinRadius.xs / 2, y: 2)
            .frame(width: knob, height: CheinHit.minimum)
            .contentShape(Rectangle())
    }

    private func drag(low isLow: Bool, track: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = isLow ? (lowStart ?? low) : (highStart ?? high)
                if isLow, lowStart == nil { lowStart = low }
                if !isLow, highStart == nil { highStart = high }
                let delta = Double(value.translation.width / track) * Double(upper)
                let raw = Double(start) + delta
                let snapped = Int((raw / Double(step)).rounded()) * step
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    if isLow { low = clampLow(snapped) } else { high = clampHigh(snapped) }
                }
            }
            .onEnded { _ in
                lowStart = nil
                highStart = nil
            }
    }

    private func clampLow(_ value: Int) -> Int {
        min(max(0, value), high - step)
    }

    private func clampHigh(_ value: Int) -> Int {
        max(min(upper, value), low + step)
    }
}

/// Cover-photo stand-in (the package carries no image assets): tinted gradient with a line glyph.
struct L02SRArt: View {
    let symbol: String
    var tint: Color = CheinColor.accent

    var body: some View {
        ZStack {
            LinearGradient(colors: [tint.opacity(0.4), CheinColor.surface], startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
        }
        .accessibilityHidden(true)
    }
}
