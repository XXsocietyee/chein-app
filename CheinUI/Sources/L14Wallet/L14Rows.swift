import CheinDesign
import SwiftUI

// Lane-private pieces for the r2 wallet pages (proto ticketing-b/zzz-r2-1219f.js on the ticketing-a R2 kit):
// `R.sec` heading, `R.row` / `R.list` rows, `vcol` value column, `big` figure, `R.stats`, `c7.timeline`, `R.note`.
// Margins use the 16 pt page side (UI standard §5) where the prototype draws 20.

/// `R.sec`: 22 pt bold section title, optional trailing control (accent text or a count), 30 above, 12 below.
struct L14Heading<Trailing: View>: View {
    let text: String
    var top: CGFloat = CheinSpace.sectionTop
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            Text(text)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, top)
        .padding(.bottom, CheinRadius.s)
    }
}

extension L14Heading where Trailing == EmptyView {
    init(_ text: String, top: CGFloat = CheinSpace.sectionTop) {
        self.init(text: text, top: top, trailing: { EmptyView() })
    }
}

/// `R.sec` trailing link (`.r2-sec-r`): 15 pt medium accent text with a 44 pt hit area.
struct L14HeadingLink: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinColor.accent)
                .fixedSize(horizontal: true, vertical: true)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
        // Keeps the 44 pt hit area without making the 22 pt heading row taller (ref: card 12 pt under the name).
        .padding(.vertical, -CheinRadius.xs)
    }
}

/// `.tb2-mh`: 13 pt semibold month / group label above a list, 4 pt in from the card edge.
struct L14MonthHeader: View {
    let text: String
    var top: CGFloat = 28

    var body: some View {
        Text(text)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.top, top)
            .padding(.bottom, CheinRadius.xs)
            .accessibilityAddTraits(.isHeader)
    }
}

/// `.tb2-foot`: 13 pt note under a list (ink3, or destructive for an error).
struct L14ListFoot: View {
    let text: String
    var error = false

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(error ? CheinColor.destructive : CheinColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.top, CheinRadius.xs)
    }
}

/// Leading icon well of an r2 row: symbol and tint.
struct L14Lead: Equatable {
    let symbol: String
    let tint: Color

    /// `tb-doc` in `--r2-gold` (单位) or `--r2-jade` (个人).
    static func title(company: Bool) -> L14Lead {
        L14Lead(symbol: "doc.text.fill", tint: company ? CheinPaper.gold : CheinColor.success)
    }

    /// `ta-wechat`: the glyph in the text colour on its 16 % well. `discGreen` is the grey `strong` of the app's
    /// palette, which left the glyph almost invisible on the dark card (withdraw-apply / withdraw-history, picture 20).
    static let weChat = L14Lead(symbol: "bubble.left.and.bubble.right.fill", tint: CheinColor.textPrimary)
}

/// `.r2-lead.ic`: 40 pt well, 12 pt corners, tint at 16 % with a 13 pt symbol in the tint.
struct L14Tile: View {
    let lead: L14Lead

    var body: some View {
        Image(systemName: lead.symbol)
            .font(.chein(.footnote, weight: .semibold))
            // The tile keeps its size, so its symbol stops growing before the tile's edge.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(lead.tint)
            .frame(width: 40, height: 40)
            .background(lead.tint.opacity(0.16), in: CheinRadius.continuous(CheinRadius.s))
            .accessibilityHidden(true)
    }
}

/// `.r2-row`: 68 pt row in an inset card — optional tile, 17 pt title, 15 pt line, trailing value, chevron when it
/// opens something. Hairlines start under the text (70 pt with a tile, 16 pt without).
struct L14Row<Value: View>: View {
    let lead: L14Lead?
    let title: String
    let sub: String?
    let titleColor: Color
    let chevron: Bool
    let divider: Bool
    let dimmed: Bool
    let action: (() -> Void)?
    let value: Value
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var taps = 0

    init(
        lead: L14Lead? = nil,
        title: String,
        sub: String? = nil,
        titleColor: Color = CheinColor.textPrimary,
        chevron: Bool = true,
        divider: Bool = false,
        dimmed: Bool = false,
        action: (() -> Void)? = nil,
        @ViewBuilder value: () -> Value
    ) {
        self.lead = lead
        self.title = title
        self.sub = sub
        self.titleColor = titleColor
        self.chevron = chevron
        self.divider = divider
        self.dimmed = dimmed
        self.action = action
        self.value = value()
    }

    var body: some View {
        VStack(spacing: 0) {
            if divider { L14Rule(inset: lead == nil ? CheinSpace.side : CheinSpace.side + 40 + 14) }
            if let action {
                Button {
                    taps += 1
                    action()
                } label: { row }
                .buttonStyle(CheinPaperA1RowPress())
                .cheinHaptic(.selection, trigger: taps)
            } else {
                row.accessibilityElement(children: .combine)
            }
        }
    }

    private var row: some View {
        // Largest text: the value (amount, status) goes under the title at full width (as `L14Stats`).
        let stacked = typeSize.isAccessibilitySize
        let text = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        return HStack(alignment: .center, spacing: 14) {
            if let lead { L14Tile(lead: lead) }
            text {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(titleColor)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                    if let sub, !sub.isEmpty {
                        Text(sub)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                value
                    .layoutPriority(1)
            }
            if chevron, action != nil {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .opacity(dimmed ? 0.45 : 1)
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .contentShape(Rectangle())
    }
}

extension L14Row where Value == EmptyView {
    init(
        lead: L14Lead? = nil,
        title: String,
        sub: String? = nil,
        titleColor: Color = CheinColor.textPrimary,
        chevron: Bool = true,
        divider: Bool = false,
        dimmed: Bool = false,
        action: (() -> Void)? = nil
    ) {
        self.init(lead: lead, title: title, sub: sub, titleColor: titleColor, chevron: chevron, divider: divider,
                  dimmed: dimmed, action: action, value: { EmptyView() })
    }
}

/// `vcol`: amount (17 pt semibold) over a status dot, trailing aligned.
struct L14ValueColumn: View {
    var amount: String?
    var amountColor = CheinColor.textPrimary
    var word: String?
    var tone: L14Tone = .mute
    /// A caption instead of a dot (积分 `余额 1240`).
    var caption: String?

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Under the title at accessibility sizes (`L14Row`), so leading there.
        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 4) {
            if let amount {
                Text(amount)
                    .font(.chein(.body, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(amountColor)
                    .fixedSize(horizontal: true, vertical: true)
            }
            if let word {
                // Largest text: a long status (未成功 · 已退回) wraps, or it pushes the page past both edges.
                CheinStatusDot(word, tone: tone.dot)
                    .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
            }
            if let caption {
                Text(caption)
                    .font(.chein(.footnote))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
            }
        }
    }
}

extension L14Tone {
    var dot: CheinStatusDot.Tone {
        switch self {
        case .ok: .ok
        case .warn: .warn
        case .err: .red
        case .mute: .off
        }
    }
}

/// `.tb2-big`: 44 pt display figure over a 15 pt label (4 above, 22 below).
struct L14Big: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(value)
                .font(.cheinNumber(44, relativeTo: .largeTitle))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Text(label)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 4)
        .padding(.bottom, 22)
        .accessibilityElement(children: .combine)
    }
}

/// `R.stats` with `cols: 2`: 30 pt bold values over 13 pt labels, equal columns (stacked at accessibility sizes).
struct L14Stats: View {
    let items: [(value: String, label: String)]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.s))
        layout {
            ForEach(items.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 4) {
                    Text(items[index].value)
                        .font(.cheinNumber(30, relativeTo: .title))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(items[index].label)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, 6)
    }
}

/// One `c7.timeline` step.
struct L14Step {
    enum State { case done, run, todo, fail, warn }
    let state: State
    let title: String
    var sub: String?
    var meta: String?
}

/// `c7.timeline` in a card: 32 pt nodes on a 2 pt rail (green between finished steps), 60 pt rows.
/// The running node uses the warning token (the prototype's blue is system blue, which the app never shows).
struct L14Timeline: View {
    let steps: [L14Step]
    /// Withdrawal steps show 1 · 2 · 3 in the waiting nodes.
    var numbers = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 0) {
            ForEach(steps.indices, id: \.self) { index in
                row(index)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func row(_ index: Int) -> some View {
        let step = steps[index]
        let waiting = step.state == .todo
        return HStack(alignment: .center, spacing: 14) {
            node(step, index: index)
            VStack(alignment: .leading, spacing: 3) {
                Text(step.title)
                    .font(.chein(.body, weight: waiting ? .medium : .semibold))
                    .foregroundStyle(waiting ? CheinColor.textSecondary : CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let sub = step.sub {
                    Text(sub)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // AX sizes: the time moves under the title instead of squeezing it.
                if typeSize.isAccessibilitySize, let meta = step.meta {
                    metaText(meta)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize, let meta = step.meta {
                metaText(meta)
                    .fixedSize(horizontal: true, vertical: true)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .background(alignment: .leading) {
            VStack(spacing: 0) {
                Rectangle().fill(index == 0 ? Color.clear : rail(from: index - 1))
                Rectangle().fill(index == steps.count - 1 ? Color.clear : rail(from: index))
            }
            .frame(width: 2)
            .padding(.leading, CheinSpace.side + 15)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        // The node is hidden, so VoiceOver hears the step's state here.
        .accessibilityValue(Text(stateWord(step.state).text(lang)))
    }

    private func metaText(_ meta: String) -> some View {
        Text(meta)
            .font(.chein(.footnote, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(CheinColor.textTertiary)
    }

    private func stateWord(_ state: L14Step.State) -> CheinCopy {
        switch state {
        case .done: return CheinCopy(zh: "已完成", en: "Done")
        case .run: return CheinCopy(zh: "进行中", en: "In progress")
        case .todo: return CheinCopy(zh: "未开始", en: "Not started")
        case .fail: return CheinCopy(zh: "未通过", en: "Not passed")
        case .warn: return CheinCopy(zh: "需处理", en: "Needs attention")
        }
    }

    /// The rail below step `index`: green from a finished step into one that started, grey otherwise.
    private func rail(from index: Int) -> Color {
        guard index + 1 < steps.count else { return Color.clear }
        let next = steps[index + 1].state
        return steps[index].state == .done && next != .todo && next != .fail ? CheinColor.success : CheinColor.strong
    }

    @ViewBuilder
    private func node(_ step: L14Step, index: Int) -> some View {
        ZStack {
            Circle().fill(fill(step.state))
            switch step.state {
            case .done:
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.ground)
            case .fail:
                Image(systemName: "xmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            case .warn:
                Text(verbatim: "!")
                    .font(.chein(.footnote, weight: .heavy))
                    .foregroundStyle(CheinColor.ground)
            case .run:
                ProgressView()
                    .controlSize(.mini)
                    .tint(CheinColor.ground)
            case .todo:
                if numbers {
                    Text(verbatim: "\(index + 1)")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
        }
        .frame(width: 32, height: 32)
        .accessibilityHidden(true)
    }

    private func fill(_ state: L14Step.State) -> Color {
        switch state {
        case .done: CheinColor.success
        case .run, .warn: CheinColor.warning
        case .fail: CheinColor.destructive
        case .todo: CheinColor.raised
        }
    }
}

/// `R.note`: ⓘ + 15 pt label that opens an info sheet.
struct L14NoteLink: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "info.circle")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minHeight: CheinHit.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.top, CheinRadius.xs)
    }
}

/// `.r2-btn.plain`: 44 pt accent text button (加载更多).
struct L14PlainButton: View {
    let title: String
    var busy = false
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                if busy {
                    ProgressView()
                        .tint(CheinColor.accent)
                }
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
        .frame(maxWidth: .infinity)
        .padding(.top, CheinRadius.s)
        .cheinHaptic(.selection, trigger: taps)
    }
}
