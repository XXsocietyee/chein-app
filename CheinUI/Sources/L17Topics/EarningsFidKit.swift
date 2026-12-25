import SwiftUI
import CheinDesign

/// Timings the earnings prototype runs on timers rather than springs
/// (proto/pages/topic-template/projects.js and proto.css). Motion itself always uses CheinMotion.
enum L17EarnPace {
    /// `countUp` in projects.js: 1300 ms, ease-in-out cubic.
    static let countUp: Double = 1.3
    /// `.sk` shimmer cycle in proto.css.
    static let shimmer: Double = 1.2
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
    /// `.r2a-big b`: 700 56px.
    @ScaledMetric(relativeTo: .largeTitle) private var amountSize: CGFloat = 56
    var animated: Bool = true
    /// `¥` before the figure (主办分润 `¥231.60`); the hero balance has none.
    var prefix: String = ""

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
        .accessibilityLabel(Text(verbatim: prefix + L17Data.money(target)))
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
        Text(verbatim: prefix + L17Data.money(value))
            .font(.system(size: amountSize, weight: .bold))
            .tracking(-1)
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
    /// `.seg.cyt-fill`: the strip sits on the card fill (收益明细, 分析).
    var filled: Bool = false

    @Namespace private var thumb
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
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
        .background(filled ? CheinColor.surface : Color.clear)
        .accessibilityElement(children: .contain)
        .cheinHaptic(.selection, trigger: taps)
    }

    private func tab(_ index: Int) -> some View {
        let on = selection == index
        return Button(action: { pick(index) }) {
            Text(titles[index].text(lang))
                .font(.chein(style, weight: on ? .bold : .semibold))
                .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                // Four tabs have no room for the largest sizes.
                .dynamicTypeSize(...(titles.count > 3 ? DynamicTypeSize.accessibility1 : .accessibility5))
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
        .accessibilityAddTraits(on ? .isSelected : [])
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
            .l17SwitchedOff(!isComplete)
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
        kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary
    }

    private var fill: Color {
        kind == .primary ? CheinColor.primaryFill : CheinColor.secondaryFill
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

// MARK: - R2 ledger kit (zzz-r2-1219f-a.js earnings / income-detail / earnings-analysis on the 16 pt margin)

/// Sizes of the R2 ledger parts that have no CheinSpace token.
enum L17EarnMetric {
    /// `.r2-lead.ic`: the 40 pt tinted square (CheinPaperLeadIcon's default size).
    static let lead: CGFloat = 40
    /// `.r2a-acts button>span`: the 56 pt action circle.
    static let action: CGFloat = 56
    /// `.r2-row` gap between the lead, the text and the trailing value.
    static let gap: CGFloat = 14
    /// `.r2a-bars button i { max-width: 34px }`.
    static let barMax: CGFloat = 34
    /// `.r2a-bars { gap: 10px }`.
    static let barGap: CGFloat = 10
    /// `.r2a-bars button i { border-radius: 8px 8px 3px 3px; min-height: 4px }`.
    static let barFoot: CGFloat = 3
    static let barMin: CGFloat = 4
    /// `.r2a-chart { padding: 20px 16px 14px }` and `.r2a-chart-k { margin-bottom: 18px }`.
    static let chartTop: CGFloat = 20
    static let chartBottom: CGFloat = 14
    static let chartKey: CGFloat = 18
    /// `.r2-dot`: 7 pt dot, 6 pt gap.
    static let dot: CGFloat = 7
    static let dotGap: CGFloat = 6
    /// `R.bar` meter track height.
    static let meter: CGFloat = 6
}

/// `.r2-sec` on the 16 pt margin: 22 pt bold title, an optional accent link (15 medium), 30 pt above, 12 below.
struct L17EarnSection: View {
    let title: CheinCopy
    var link: CheinCopy?
    var top: CGFloat = CheinSpace.sectionTop
    var action: (() -> Void)?

    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .center, spacing: L17Metric.stack) {
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: L17Metric.stack)
            if let link, let action {
                Button(action: action) {
                    Text(link.text(lang))
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinColor.accent)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, link == nil ? top : top - L17Metric.stack)
        .padding(.bottom, link == nil ? L17Metric.stack : 0)
    }
}

/// `.r2-list`: the card fill with the 22 pt corner on the 16 pt page margin. Rows draw their own hairline.
struct L17EarnList<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
            .padding(.horizontal, L17Metric.inset)
    }
}

/// `.r2-row` of the ledger: 40 pt tinted lead square, one-line 17 semibold title, one 15 pt line (optional status dot
/// + word, then the meta), the trailing amount and the chevron. Pressed rows take the 6 % ink wash (no scale).
struct L17EarnLedgerRow: View {
    let symbol: String
    var tint: Color = CheinColor.success
    let title: CheinCopy
    var status: CheinCopy?
    var statusColor: Color = CheinColor.success
    var sub: CheinCopy?
    var value: String?
    var valueColor: Color = CheinColor.textPrimary
    var valueWeight: Font.Weight = .semibold
    var separator: Bool = false
    var chevron: Bool = true
    let action: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: L17EarnMetric.gap) {
                CheinPaperLeadIcon(symbol, tint: tint, size: L17EarnMetric.lead)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(title.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .truncationMode(.tail)
                    subline
                    // At accessibility sizes the amount goes under the title instead of squeezing it.
                    if typeSize.isAccessibilitySize, let value { valueText(value) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !typeSize.isAccessibilitySize, let value {
                    valueText(value)
                        .fixedSize()
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, L17Metric.stack)
            .padding(.horizontal, L17Metric.inset)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .overlay(alignment: .top) {
                if separator { CheinPaperHairline(inset: L17Metric.inset + L17EarnMetric.lead + L17EarnMetric.gap) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .accessibilityElement(children: .combine)
    }

    private func valueText(_ value: String) -> some View {
        Text(verbatim: value)
            .font(.chein(.body, weight: valueWeight))
            .monospacedDigit()
            .foregroundStyle(valueColor)
            .lineLimit(1)
    }

    @ViewBuilder
    private var subline: some View {
        if status != nil || sub != nil {
            HStack(spacing: L17EarnMetric.dotGap) {
                if let status {
                    Circle()
                        .fill(statusColor)
                        .frame(width: L17EarnMetric.dot, height: L17EarnMetric.dot)
                        .accessibilityHidden(true)
                    Text(status.text(lang))
                        .font(.chein(.subhead, weight: .medium))
                }
                if status != nil && sub != nil {
                    Text(verbatim: "·")
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                if let sub {
                    Text(sub.text(lang))
                }
            }
            .font(.chein(.subhead))
            .foregroundStyle(CheinColor.textSecondary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        }
    }
}

/// `.r2a-chart`: 近 6 个月 bars on the card. The key row reads the selected month (`12月收入 ¥262.80`); the current
/// month's bar is the accent, the others 16 % ink; bars grow in from 3 % with the shared 0.04 s stagger. A tap selects
/// a month (selected trait, `.selection` haptic).
struct L17EarnBarCard: View {
    let months: [CheinCopy]
    let values: [Double]
    var withdraw: Bool = false
    /// The figures' currency code (nil reads as CNY).
    var currency: String? = nil
    @Binding var selection: Int

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var grown = false
    @State private var taps = 0

    /// `.r2a-bars { height: 150px }` less the month label: the nearest token multiple is half the hero (124 pt).
    private var track: CGFloat { L17Metric.hero / 2 }

    private var picked: Int {
        values.indices.contains(selection) ? selection : Swift.max(values.count - 1, 0)
    }

    private var peak: Double { Swift.max(values.max() ?? 0, 0.01) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // At accessibility sizes the month label sits over the amount instead of being cut beside it.
            let keyLayout: AnyLayout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: L17Metric.tight))
            keyLayout {
                Text(key(picked).text(lang))
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinColor.textSecondary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                if !typeSize.isAccessibilitySize { Spacer(minLength: L17Metric.tight) }
                Text(verbatim: "\(L17Currency.sign(currency))\(L17Data.money(amount(picked)))")
                    .font(.chein(.title1, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText(value: amount(picked)))
            }
            .padding(.bottom, L17EarnMetric.chartKey)
            .accessibilityElement(children: .combine)
            HStack(alignment: .bottom, spacing: L17EarnMetric.barGap) {
                ForEach(values.indices, id: \.self) { index in
                    bar(index)
                }
            }
        }
        .padding(.top, L17EarnMetric.chartTop)
        .padding(.horizontal, L17Metric.inset)
        .padding(.bottom, L17EarnMetric.chartBottom)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
        .padding(.horizontal, L17Metric.inset)
        .cheinHaptic(.selection, trigger: taps)
        .onAppear { if !grown { grown = true } }
    }

    private func month(_ index: Int) -> CheinCopy {
        months.indices.contains(index) ? months[index] : L17Copy("", "")
    }

    private func amount(_ index: Int) -> Double {
        values.indices.contains(index) ? values[index] : 0
    }

    private func key(_ index: Int) -> CheinCopy {
        let m = month(index)
        return withdraw
            ? L17Copy("\(m.zh)提现", "\(m.en) withdrawn")
            : L17Copy("\(m.zh)收入", "\(m.en) income")
    }

    private func height(_ value: Double) -> CGFloat {
        guard grown else { return L17EarnMetric.barMin }
        return Swift.max(L17EarnMetric.barMin, track * Swift.max(0.03, CGFloat(value / peak)))
    }

    private func bar(_ index: Int) -> some View {
        let on = picked == index
        return Button(action: { pick(index) }) {
            VStack(spacing: L17Metric.tight) {
                ZStack(alignment: .bottom) {
                    Color.clear.frame(height: track)
                    UnevenRoundedRectangle(
                        topLeadingRadius: CheinRadius.xs,
                        bottomLeadingRadius: L17EarnMetric.barFoot,
                        bottomTrailingRadius: L17EarnMetric.barFoot,
                        topTrailingRadius: CheinRadius.xs,
                        style: .continuous
                    )
                    .fill(on ? CheinColor.accent : CheinColor.textPrimary.opacity(0.16))
                    .frame(maxWidth: L17EarnMetric.barMax)
                    .frame(height: height(amount(index)))
                    .animation(reduceMotion ? nil : CheinMotion.push.delay(L17EarnPace.stagger * Double(index)), value: grown)
                    .animation(reduceMotion ? nil : CheinMotion.push, value: values)
                    .animation(reduceMotion ? nil : CheinMotion.glass, value: on)
                }
                Text(month(index).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    // Six labels share the row; the picked month is also written in full size above the bars.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(L17Copy("\(month(index).zh) \(L17Data.money(amount(index))) \(L17Currency.spoken(currency).zh)",
                                         "\(month(index).en) \(L17Data.money(amount(index))) \(L17Currency.spoken(currency).en)").text(lang)))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func pick(_ index: Int) {
        taps += 1
        guard index != selection else { return }
        if reduceMotion {
            selection = index
        } else {
            withAnimation(CheinMotion.push) { selection = index }
        }
    }
}

/// `R.bar`: the 6 pt share meter under a source row (accent on the 10 % ink track).
struct L17EarnMeter: View {
    let share: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinPaper.fill)
                Capsule()
                    .fill(CheinColor.accent)
                    .frame(width: Swift.max(L17EarnMetric.meter, geo.size.width * CGFloat(Swift.min(Swift.max(share, 0), 1))))
            }
        }
        .frame(height: L17EarnMetric.meter)
        .accessibilityHidden(true)
    }
}

/// The currency an amount came with. A code the server did not send reads as CNY (the ledger's only currency before
/// the US launch); any other code keeps its own sign, so a dollar amount never reads as yuan.
enum L17Currency {
    static func code(_ raw: String?) -> String {
        let value = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return value.isEmpty || value == "RMB" ? "CNY" : value
    }

    static func isYuan(_ raw: String?) -> Bool { code(raw) == "CNY" }

    /// The sign before a figure: `¥`, `$`, or the code and a space.
    static func sign(_ raw: String?) -> String {
        switch code(raw) {
        case "CNY": return "¥"
        case "USD": return "$"
        case let other: return "\(other) "
        }
    }

    /// The unit after a label, `账户收益（元）` / `Balance (¥)`.
    static func unit(_ raw: String?) -> CheinCopy {
        switch code(raw) {
        case "CNY": return L17Copy("元", "¥")
        case "USD": return L17Copy("美元", "US$")
        case let other: return L17Copy(other, other)
        }
    }

    /// The unit VoiceOver reads after a figure.
    static func spoken(_ raw: String?) -> CheinCopy {
        switch code(raw) {
        case "CNY": return L17Copy("元", "CNY")
        case "USD": return L17Copy("美元", "USD")
        case let other: return L17Copy(other, other)
        }
    }

    /// A ledger row's figure, `+23.40`; a row in another currency adds its sign (`+$23.40`). Nil without an amount.
    static func signed(_ amount: String, income: Bool, currency: String?) -> String? {
        guard !amount.isEmpty else { return nil }
        let mark = income ? "+" : "−"
        return isYuan(currency) ? "\(mark)\(amount)" : "\(mark)\(sign(currency))\(amount)"
    }
}
