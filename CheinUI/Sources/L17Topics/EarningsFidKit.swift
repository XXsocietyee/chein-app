import SwiftUI
import CheinDesign

/// Timings the earnings prototype runs on timers rather than springs
/// (proto/pages/topic-template/projects.js and proto.css). Motion itself always uses CheinMotion.
enum L17EarnPace {
    /// `countUp` in projects.js: 1300 ms, ease-in-out cubic.
    static let countUp: Double = 1.3
    /// `.sk` shimmer cycle in proto.css.
    static let shimmer: Double = 1.2
    /// `.btn.busy` before the withdraw request resolves.
    static let submit: Double = 0.9
    /// `.btn.busy` before 加载更多 inserts the next page.
    static let loadMore: Double = 0.8
    /// Stagger step of the shared `.rise` entrance (0.04 s × index, first 10 items).
    static let stagger: Double = 0.04
    /// The prototype's ease-in-out cubic used by countUp.
    static func easeInOutCubic(_ k: Double) -> Double {
        if k < 0.5 { return 4 * k * k * k }
        return 1 - pow(-2 * k + 2, 3) / 2
    }
}

/// The hero balance: counts up from 0 on the normal state, as the prototype's `countUp` does.
struct L17EarnCountUp: View {
    let target: Double
    var animated: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start: Date?
    @State private var finished = false

    var body: some View {
        Group {
            if animated && !reduceMotion && !finished {
                TimelineView(.animation) { context in
                    figure(value(at: context.date))
                }
            } else {
                figure(target)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Data.money(target)))
        .task {
            guard animated, !reduceMotion, start == nil else { return }
            start = Date()
            try? await Task.sleep(for: .seconds(L17EarnPace.countUp))
            finished = true
        }
    }

    private func value(at date: Date) -> Double {
        guard let start else { return 0 }
        let k = min(1, max(0, date.timeIntervalSince(start) / L17EarnPace.countUp))
        return target * L17EarnPace.easeInOutCubic(k)
    }

    private func figure(_ value: Double) -> some View {
        Text(L17Data.money(value))
            .font(.chein(.largeTitle, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(CheinColor.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

/// The `.sk` shimmer sweep over skeleton blocks. Off with Reduce Motion.
struct L17EarnShimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay {
            if !reduceMotion {
                TimelineView(.animation) { context in
                    let cycle = context.date.timeIntervalSinceReferenceDate
                        .truncatingRemainder(dividingBy: L17EarnPace.shimmer) / L17EarnPace.shimmer
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [Color.clear, CheinColor.secondaryFill, Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width / 2)
                        .offset(x: CGFloat(cycle) * geo.size.width * 1.5 - geo.size.width / 2)
                    }
                }
                .mask { content }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }
}

/// The shared `.rise` entrance (translateY 14 → 0, scale .985 → 1, fade), staggered by index.
struct L17EarnRise: ViewModifier {
    let index: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : L17Metric.stack)
            .scaleEffect(shown ? 1 : 0.985)
            .onAppear {
                guard !shown else { return }
                if reduceMotion {
                    shown = true
                } else {
                    withAnimation(CheinMotion.pop.delay(L17EarnPace.stagger * Double(min(index, 9)))) { shown = true }
                }
            }
    }
}

extension View {
    func l17EarnRise(_ index: Int) -> some View {
        modifier(L17EarnRise(index: index))
    }

    func l17EarnShimmer() -> some View {
        modifier(L17EarnShimmer())
    }
}

extension AnyTransition {
    /// `.topic-template-insert`: rows and result panels arrive from 10 pt below at 97 %.
    static var l17EarnInsert: AnyTransition {
        .asymmetric(
            insertion: .opacity
                .combined(with: .offset(y: L17Metric.tight))
                .combined(with: .scale(scale: 0.97)),
            removal: .opacity
        )
    }
}

/// List rows: the prototype highlights the row (`:active` background) instead of scaling it.
struct L17EarnRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .background(configuration.isPressed ? CheinColor.secondaryFill : Color.clear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// The four round hero actions: the circle springs to 92 % on touch-down.
struct L17EarnCirclePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(CheinMotion.pop, value: configuration.isPressed)
    }
}

/// `ui.seg(items, sel, pane)` → the `cyt-fill` tabs (owner review 12-11: pane tabs follow the
/// mini-program's cy-tabs, not a segmented pill). 44 pt row, hairline underneath, a 36 × 3 pt ink
/// bar centred under the selection that springs across (`left .42s cubic-bezier(.3,1.35,.5,1)`).
/// zh: equal widths; en: labels keep their width, spread edge to edge (`justify-content:space-between`).
struct L17EarnSegment: View {
    let titles: [CheinCopy]
    @Binding var selection: Int
    var style: CheinTextStyle = .subhead

    @Namespace private var thumb
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                if lang == .en && index > 0 { Spacer(minLength: 0) }
                tab(index)
            }
        }
        .padding(.horizontal, lang == .en ? CheinRadius.xs * 3 / 4 : 0)
        .background(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.secondaryFill)
                .frame(height: 1)
        }
        .accessibilityElement(children: .contain)
        .cheinHaptic(.selection, trigger: taps)
    }

    private func tab(_ index: Int) -> some View {
        let on = selection == index
        return Button(action: { pick(index) }) {
            Text(titles[index].text(lang))
                .font(.chein(style, weight: on ? .bold : .semibold))
                .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                .lineLimit(1)
                .padding(.horizontal, lang == .en ? L17Metric.tight : CheinRadius.xs / 4)
                .frame(maxWidth: lang == .en ? nil : .infinity, minHeight: CheinHit.minimum)
                .overlay(alignment: .bottom) {
                    if on {
                        Capsule()
                            .fill(CheinColor.textPrimary)
                            .frame(width: L17Metric.block + L17Metric.stack, height: CheinRadius.xs * 3 / 8)
                            .matchedGeometryEffect(id: "thumb", in: thumb)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }

    private func pick(_ index: Int) {
        taps += 1
        guard index != selection else { return }
        if reduceMotion {
            selection = index
        } else {
            withAnimation(CheinMotion.pop) { selection = index }
        }
    }
}

/// A pill that can show the prototype's `.btn.busy` spinner. Primary is the white pill.
/// While incomplete it stays dim and a tap reports what is missing (warning haptic).
struct L17EarnPill: View {
    let title: CheinCopy
    var kind: CheinButton.Kind = .primary
    var isComplete: Bool = true
    var busy: Bool = false
    var compact: Bool = false
    var reason: CheinCopy?
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var taps = 0
    @State private var refusals = 0

    var body: some View {
        VStack(spacing: L17Metric.tight) {
            Button(action: tap) {
                HStack(spacing: L17Metric.tight) {
                    if busy {
                        ProgressView()
                            .tint(ink)
                            .accessibilityHidden(true)
                    }
                    Text(title.text(lang))
                        .font(.chein(compact ? .footnote : .body, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(ink)
                .padding(.horizontal, compact ? L17Metric.inset : L17Metric.tight)
                .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? CheinHit.minimum : CheinSpace.cta)
                .background(fill, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(L17PressStyle())
            .allowsHitTesting(!busy)
            .accessibilityValue(Text(busy ? L17Copy("处理中", "Working").text(lang) : ""))
            .cheinHaptic(.medium, trigger: taps)
            .cheinHaptic(.warning, trigger: refusals)
            if !isComplete, let reason {
                L17Text(reason, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var ink: Color {
        if !isComplete { return CheinColor.textTertiary }
        return kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary
    }

    private var fill: Color {
        if !isComplete { return CheinColor.secondaryFill }
        return kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill
    }

    private func tap() {
        guard !busy else { return }
        if isComplete { taps += 1 } else { refusals += 1 }
        action()
    }
}

/// A hairline between rows inside an earnings card (`border-top: .5px solid var(--line)`).
struct L17EarnHairline: View {
    var leading: CGFloat = 0

    var body: some View {
        Divider()
            .overlay(CheinColor.secondaryFill)
            .padding(.leading, leading)
            .accessibilityHidden(true)
    }
}
