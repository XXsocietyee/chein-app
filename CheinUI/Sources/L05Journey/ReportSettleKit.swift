import SwiftUI
import CheinDesign
import CheinAssets

// Shared motion + controls for journey-report and journey-settle (prototype: roam-journey/_base.js lane CSS,
// proto.css .rise / .seg.cyt-fill / .sk / .btn.busy / .cell:active).

/// `§rise` (rjin .6s spring, 16 pt) and the list `.rise` stagger (14 pt + .985 scale): fade + lift in, delayed by order.
struct L05RptRise: ViewModifier {
    var order: Int
    var step: Double
    var distance: CGFloat
    var scale: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    func body(content: Content) -> some View {
        let visible = shown || reduce
        return content
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : distance)
            .scaleEffect(visible ? 1 : scale)
            .onAppear {
                guard !shown else { return }
                if reduce {
                    shown = true
                    return
                }
                withAnimation(CheinMotion.pop.delay(step * Double(order))) { shown = true }
            }
    }
}

extension View {
    /// `§rise` with `animation-delay: order × 0.1 s`.
    func l05RptRise(_ order: Int) -> some View {
        modifier(L05RptRise(order: order, step: 0.1, distance: CheinSpace.side, scale: 1))
    }

    /// proto.js `stagger()`: top-level cards / groups rise with a 0.04 s step.
    func l05RptStagger(_ order: Int) -> some View {
        modifier(L05RptRise(order: min(order, 9), step: 0.04, distance: CheinSpace.side - CheinRadius.xs / 4, scale: 0.985))
    }
}

/// `.cell:active` — rows highlight instead of shrinking.
struct L05RptRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.06 : 0))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L05RptRow<Label: View>: View {
    var haptic: CheinHaptic = .selection
    var action: () -> Void
    @ViewBuilder var label: () -> Label
    @State private var taps = 0

    var body: some View {
        Button(action: {
            taps += 1
            action()
        }, label: label)
        .buttonStyle(L05RptRowPress())
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// `.seg.cyt-fill`: equal-width tabs, 36 × 3 bar that springs between tabs; panes swap instantly.
struct L05RptTabs: View {
    let titles: [CheinCopy]
    @Binding var index: Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var taps = 0

    private var bar: CGFloat { CheinSpace.titleToContent + CheinRadius.s }
    private var thick: CGFloat { CheinRadius.s / 4 }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(titles.enumerated()), id: \.offset) { item, title in
                Button {
                    index = item
                    taps += 1
                } label: {
                    L05Text(
                        copy: title,
                        style: .subhead,
                        weight: index == item ? .bold : .semibold,
                        color: index == item ? CheinColor.textPrimary : CheinColor.textTertiary,
                        align: .center
                    )
                    .lineLimit(1)
                    // One line each; at the accessibility sizes a tab shrinks to its half instead of losing its end.
                    .minimumScaleFactor(typeSize.isAccessibilitySize ? 0.5 : 1)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L05PressStyle())
                .accessibilityAddTraits(index == item ? [.isSelected, .isButton] : [.isButton])
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.08))
                .frame(height: 1)
        }
        .overlay(alignment: .topLeading) {
            GeometryReader { geo in
                let slot = geo.size.width / CGFloat(max(titles.count, 1))
                Capsule()
                    .fill(CheinColor.textPrimary)
                    .frame(width: bar, height: thick)
                    .offset(x: slot * (CGFloat(index) + 0.5) - bar / 2, y: geo.size.height - thick + 1)
                    .animation(reduce ? nil : CheinMotion.pop, value: index)
            }
            .allowsHitTesting(false)
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `.btn.busy`: label stays, an 18 pt spinner follows it; after 0.9 s the outcome runs with a success haptic.
struct L05RptBusyLink: View {
    let title: CheinCopy
    var color: Color = CheinColor.textPrimary
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var spinning = false
    @State private var taps = 0
    @State private var done = 0

    var body: some View {
        Button {
            guard !spinning else { return }
            taps += 1
            spinning = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                spinning = false
                done += 1
                action()
            }
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(color)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if spinning {
                    ProgressView()
                        .controlSize(.small)
                        .tint(color)
                }
            }
            .padding(.horizontal, CheinRadius.xs)
            .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
            .contentShape(Rectangle())
        }
        .buttonStyle(L05PressStyle())
        .disabled(spinning)
        .cheinHaptic(.medium, trigger: taps)
        .cheinHaptic(.success, trigger: done)
    }
}

/// Primary white pill whose label swaps to a busy title with a spinner (rateSubmit: "正在提交").
struct L05RptPrimary: View {
    let title: CheinCopy
    var busyTitle: CheinCopy? = nil
    var busy: Bool = false
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Text((busy ? (busyTitle ?? title) : title).text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if busy {
                    ProgressView()
                        .controlSize(.small)
                        .tint(CheinColor.primaryText)
                }
            }
            .foregroundStyle(CheinColor.primaryText)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .padding(.horizontal, CheinSpace.side)
            .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(L05PressStyle())
        .allowsHitTesting(!busy)
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// Time-based tween: calls `step` with 0…1 about 60 times a second for `seconds` (one call with 1 when reduced).
enum L05RptTween {
    @MainActor
    static func run(seconds: Double, reduce: Bool, step: @escaping (Double) -> Void) async {
        if reduce {
            step(1)
            return
        }
        let start = Date()
        while !Task.isCancelled {
            let k = min(1, Date().timeIntervalSince(start) / max(seconds, 0.001))
            step(k)
            if k >= 1 { return }
            try? await Task.sleep(nanoseconds: 16_000_000)
        }
    }

    static func easeOutCubic(_ k: Double) -> Double { 1 - pow(1 - k, 3) }
    static func easeInOutQuad(_ k: Double) -> Double { k < 0.5 ? 2 * k * k : 1 - pow(-2 * k + 2, 2) / 2 }
}

/// Paper stock for tickets / share cards (#F4EFE6 / #efe6d2 in the prototype): white warmed by the warning tint.
struct L05RptPaper: View {
    var warmth: Double = 0.1

    var body: some View {
        ZStack {
            CheinColor.primaryFill
            CheinColor.warning.opacity(warmth)
        }
    }
}

/// `.sk` shimmer block: a soft highlight sweeps every 1.2 s; the block fades in after 0.3 s.
struct L05RptShimmer: View {
    var height: CGFloat
    var widthFraction: CGFloat = 1
    var radius: CGFloat = CheinRadius.s
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduce)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let p = reduce ? 0.5 : 1.3 - (t.truncatingRemainder(dividingBy: 1.2) / 1.2) * 1.6
                let base = CheinColor.textPrimary.opacity(0.05)
                let high = CheinColor.textPrimary.opacity(0.1)
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: base, location: min(1, max(0, p - 0.12))),
                                .init(color: high, location: min(1, max(0, p))),
                                .init(color: base, location: min(1, max(0, p + 0.26)))
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: geo.size.width * widthFraction, height: height)
            }
        }
        .frame(height: height)
        .opacity(shown || reduce ? 1 : 0)
        .onAppear {
            guard !reduce else { return }
            withAnimation(CheinMotion.glass.delay(0.3)) { shown = true }
        }
        .accessibilityHidden(true)
    }
}

/// `ui.skeleton('detail')`: a 260 pt hero block, then a title, a subtitle and two 120 pt cards.
struct L05RptDetailSkeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 0) {
            L05RptShimmer(height: CheinSpace.rowHeight * 4 + CheinSpace.side + CheinRadius.xs / 2, radius: 0)
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L05RptShimmer(height: CheinRadius.l, widthFraction: 0.7)
                L05RptShimmer(height: CheinSpace.side, widthFraction: 0.5)
                L05RptShimmer(height: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2)
                L05RptShimmer(height: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "加载中", en: "Loading").text(lang)))
    }
}

/// Letter avatar on a white disc (stands in for the prototype's memoji).
struct L05RptAvatar: View {
    let person: L05Person
    var size: CGFloat
    var ring: Color? = nil

    /// `<img src=RJ.memoji[n]>` on a white disc, 3 pt podium ring.
    var body: some View {
        CheinPicture(person.picture, mode: .fit)
            .frame(width: size, height: size)
            .background(CheinColor.primaryFill, in: Circle())
            .clipShape(Circle())
            .overlay {
                if let ring {
                    Circle()
                        .stroke(ring, lineWidth: CheinRadius.s / 4)
                        .padding(-CheinRadius.s / 8)
                }
            }
            .accessibilityHidden(true)
    }
}

/// `.cta`: sticky bottom bar, 18 pt top / 30 pt bottom breathing room, fading into the ground (gradient to bg at 40 %).
struct L05RptCTA<Content: View>: View {
    var vertical: Bool = true
    @ViewBuilder var content: () -> Content

    var body: some View {
        Group {
            if vertical {
                VStack(spacing: CheinRadius.xs / 2) { content() }
            } else {
                HStack(spacing: CheinRadius.s - 2) { content() }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side + 2)
        .padding(.bottom, CheinRadius.s)
        .frame(maxWidth: .infinity)
        // The kit fade behind a bottom bar (`.cta`); it first covers the bar's own top padding.
        .cheinBottomFade(overlapping: CheinSpace.side + 2)
    }
}

// MARK: - Direction A 朱印 parts (proto `gameplay/zzzz-r4-1219f.js`: R4.moment / sealRow / stats / stampIn)

/// `R4.moment(title, kicker)`: accent kicker (13 semibold) over the 32 pt serif moment title.
struct L05RptMoment: View {
    let title: CheinCopy
    let kicker: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(kicker.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinPaper.accent)
            Text(title.text(lang))
                .font(.cheinSerif(32, relativeTo: .largeTitle))
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
    }
}

/// `R4.stampIn`: a sealed `.on` seal drops in (scale 1.6 → 1, −6° → 0) on the stamp spring, 60 ms apart after 180 ms.
/// Reduce Motion: no motion.
struct L05RptDrop: ViewModifier {
    let index: Int
    let landed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce

    func body(content: Content) -> some View {
        let on = landed || reduce
        content
            .scaleEffect(on ? 1 : 1.6)
            .rotationEffect(.degrees(on ? 0 : -6))
            .opacity(on ? 1 : 0)
            .animation(reduce ? nil : .spring(response: 0.42, dampingFraction: 0.55).delay(0.18 + Double(index) * 0.06), value: landed)
    }
}

/// `.r4-card.r4-stamp` + `R4.sealRow`: the card (22 pt corners, 18 pt padding) with one seal per stop and its name.
struct L05RptSealCard: View {
    let stops: [(glyph: String, name: CheinCopy)]
    let done: Int
    var size: CGFloat = 40
    let landed: Bool
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(Array(stops.enumerated()), id: \.offset) { index, stop in
                VStack(spacing: 6) {
                    CheinPlaySeal(stop.glyph, size: size, state: index < done ? .on : (index == done ? .next : .todo))
                        .modifier(L05RptDrop(index: index, landed: index < done ? landed : true))
                    Text(stop.name.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(lang == .en ? "Stops \(done)/\(stops.count)" : "节点 \(done)/\(stops.count)"))
    }
}

/// One `R4.stats` item.
struct L05RptStatItem {
    let value: String
    var unit: CheinCopy? = nil
    let label: CheinCopy
    var action: (() -> Void)? = nil
}

/// `R4.stats(items, { cols: 3, cls: 'big' })`: three NRC numbers in a row (stacked at accessibility sizes).
struct L05RptBigStats: View {
    let items: [L05RptStatItem]
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinSpace.cardGap))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                if let action = item.action {
                    L05HitButton(action: action) { stat(item) }
                } else {
                    stat(item)
                }
            }
        }
    }

    private func stat(_ item: L05RptStatItem) -> some View {
        CheinPlayStat(item.value, unit: item.unit?.text(lang), label: item.label.text(lang), big: true)
            .contentShape(Rectangle())
    }
}

/// `.r4-row` in an inset `.r4-list`: a button row when it has an action, a plain row otherwise.
struct L05RptPaperRow: View {
    var lead: CheinPlayLead = .none
    let title: CheinCopy
    var subtitle: CheinCopy? = nil
    var value: CheinCopy? = nil
    var divider = false
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let label = CheinPaperRowLabel(
            lead: lead,
            title: title.text(lang),
            subtitle: subtitle?.text(lang),
            value: value?.text(lang),
            chevron: action != nil,
            divider: divider
        )
        if let action {
            L05RptRow(action: action) { label }
        } else {
            label.accessibilityElement(children: .combine)
        }
    }
}
