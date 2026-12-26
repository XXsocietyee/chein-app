import SwiftUI
import CheinDesign
#if canImport(UIKit)
import UIKit
#endif

/// Prototype `orders.js` · `#xm-od` (scene-member-order-detail) geometry, shared by 订单详情 and 申请退款.
enum L13OD {
    /// `.r2-list` / `.c7-tl.card` (R2 12-19): the card radius on the surface token.
    static let radius: CGFloat = CheinRadius.card
    /// `.xm-od-hero`: 237 pt including the 100 pt it slides under the nav bar.
    static let heroHeight: CGFloat = 237
    /// `.xm-od-row .k`, `.xm-od-tl .tm`: #C7C7C7.
    static let key = CheinColor.textPrimary.opacity(0.78)
    /// `.xm-od-notice .s`, `.xm-od-cmsg`: #A8A8A8.
    static let note = CheinColor.textPrimary.opacity(0.66)
    /// `.xm-od-pair button`, `.xm-od-revisit button`: #2A2A2C.
    static let pairFill = CheinColor.textPrimary.opacity(0.12)
    static let hairline = CheinColor.textPrimary.opacity(0.08)

    /// A tabular-digit system face at a prototype size that still scales with Dynamic Type (`relativeTo`).
    static func number(_ size: CGFloat, weight: Font.Weight = .semibold, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        #if canImport(UIKit)
        let uiWeight: UIFont.Weight
        switch weight {
        case .bold: uiWeight = .bold
        case .heavy: uiWeight = .heavy
        case .medium: uiWeight = .medium
        case .regular: uiWeight = .regular
        default: uiWeight = .semibold
        }
        let base = UIFont.monospacedDigitSystemFont(ofSize: size, weight: uiWeight)
        return Font(UIFontMetrics(forTextStyle: style.l13UIKit).scaledFont(for: base))
        #else
        return Font.system(style).weight(weight).monospacedDigit()
        #endif
    }
}

#if canImport(UIKit)
private extension Font.TextStyle {
    var l13UIKit: UIFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}
#endif

/// `.r2-sec`: 700 22 px, 30 pt above, 12 pt below.
struct L13ODSectionTitle: View {
    let copy: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(.title2, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
    }
}

/// `.xm-od-card`: rows on #1C1C1E, 0 16 padding (`.pad`: 16 all round), 20 pt radius, 12 pt below.
struct L13ODCard<Content: View>: View {
    var padded = false
    let content: Content

    init(padded: Bool = false, @ViewBuilder content: () -> Content) {
        self.padded = padded
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            // `.xm-od-row:first-child` has no rule above it: cover the first row's hairline.
            .overlay(alignment: .top) {
                CheinColor.surface
                    .frame(height: 1)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, padded ? CheinSpace.side : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(L13OD.radius))
            .padding(.bottom, CheinRadius.s)
    }
}

/// `.r2-kv .r2-kvr`: ≥ 52 pt, key 400 17 ink left, value 400 17 ink2 right (tabular), .5 pt rule between rows.
/// `total`: the value in 600 ink. Rows with an action carry the chevron.
struct L13ODRow: View {
    let label: String
    let value: String
    var total = false
    var valueColor: Color = CheinColor.textSecondary
    var tail: String?
    var chevron = false
    var first = false
    /// `R.dot(colour, label)`: a 7 pt status dot before the value.
    var dot: Color?
    var action: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let action {
            Button(action: action) { row }
                .buttonStyle(L13RowPressStyle())
        } else {
            row
        }
    }

    private var row: some View {
        // Largest text: the value goes under the label (`AnyLayout`, as `L13PresentTools`), both wrap.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.s))
        return layout {
            Text(label)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if !stacked {
                Spacer(minLength: CheinRadius.s)
            }
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
                if let dot {
                    Circle()
                        .fill(dot)
                        .frame(width: 7, height: 7)
                        .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                        .accessibilityHidden(true)
                }
                trailing
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: stacked ? .infinity : nil, alignment: .leading)
        .padding(.vertical, 10)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        .overlay(alignment: .top) {
            if !first {
                Rectangle()
                    .fill(CheinColor.separator)
                    .frame(height: 0.5)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var trailing: some View {
        let styled = Text(value).foregroundStyle(total ? CheinColor.textPrimary : valueColor)
        let combined: Text = {
            guard let tail, !tail.isEmpty else { return styled }
            return styled + Text(" " + tail).foregroundStyle(CheinColor.accent)
        }()
        return combined
            .font(.chein(.body, weight: total ? .semibold : .regular))
            .monospacedDigit()
            .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// `c7.timeline` (affectui Workflow Run Timeline) on a card: a 30 pt mark per step — done a filled jade check,
/// run a warning ring with its dot, warn a warning mark, todo a hairline ring — joined by a 2 pt rule in the done
/// colour; title 600 17 left, time 13 ink2 right (the sub line under the title).
struct L13ODTimeline: View {
    let steps: [L13TimelineStep]
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Largest text: a step's time goes under its title (`AnyLayout`, as `L13PresentTools`).
    private var stepLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CheinRadius.s))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                let last = index == steps.count - 1
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    mark(step.phase)
                    stepLayout {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(step.title.text(lang))
                                .font(.chein(.body, weight: step.phase == .todo ? .medium : .semibold))
                                .foregroundStyle(step.phase == .todo ? CheinColor.textSecondary : CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            if let sub = step.sub {
                                Text(sub.text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if !typeSize.isAccessibilitySize {
                            Spacer(minLength: CheinRadius.s)
                        }
                        if let time = step.time {
                            Text(time.text(lang))
                                .font(.chein(.footnote))
                                .monospacedDigit()
                                .foregroundStyle(CheinColor.textSecondary)
                                .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, alignment: .leading)
                }
                .frame(minHeight: 32)
                .padding(.bottom, last ? 0 : 28)
                .background(alignment: .topLeading) {
                    if !last {
                        // `.c7-ts.done:not(.nx-todo)::before`: green only between done steps that lead on.
                        let leadsOn = step.phase == .done && steps[index + 1].phase != .todo
                        Rectangle()
                            .fill(leadsOn ? CheinColor.success : CheinColor.textPrimary.opacity(0.14))
                            .frame(width: 2)
                            .padding(.leading, 15)
                            .padding(.top, 36)
                            .padding(.bottom, 4)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(L13OD.radius))
    }

    @ViewBuilder
    private func mark(_ phase: L13TimelineStep.Phase) -> some View {
        ZStack {
            switch phase {
            case .done:
                Circle().fill(CheinColor.success)
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            case .current:
                // `.c7-tn.run`: a filled mark with a 12 pt spinner ring. The prototype's fill is system blue (#0A84FF),
                // which the standard bans (§2.1); the in-progress tone is the warning token, as the status dot.
                Circle().fill(CheinPaper.seal)
                L13ODSpinner()
            case .todo:
                // `.c7-tn`: the raised fill, no ring.
                Circle().fill(CheinColor.raised)
            }
        }
        .frame(width: 32, height: 32)
        .accessibilityHidden(true)
    }
}

/// `.c7-tn.run::after`: 12 pt, 2 pt ring at 35 % with a solid top arc, spinning every 0.9 s (still under Reduce Motion).
private struct L13ODSpinner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spin = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(CheinColor.textPrimary.opacity(0.35), lineWidth: 2)
            Circle()
                .trim(from: 0, to: 0.25)
                .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(spin ? 360 : 0))
        }
        .frame(width: 12, height: 12)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(Animation.linear(duration: 0.9).repeatForever(autoreverses: false)) { spin = true }
        }
        .accessibilityHidden(true)
    }
}

/// `.xm-od-pair button` / `.xm-od-revisit button`: 32 pt, 12 pt radius, #2A2A2C, 600 12 px (44 pt hit area).
struct L13ODPairButton: View {
    let title: String
    var capsule = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(L13OD.pairFill, in: RoundedRectangle(cornerRadius: capsule ? 16 : CheinRadius.s, style: .continuous))
                .padding(.vertical, 6)
                .contentShape(Rectangle())
                .padding(.vertical, -6)
        }
        .buttonStyle(L13PressButtonStyle())
    }
}

/// `.xm-od-danger`: full width, 32 pt, 1 pt destructive outline, 12 pt radius, 600 12 px; margin 4 0 12.
struct L13ODDangerButton: View {
    let title: String
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 32)
                .overlay {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .strokeBorder(CheinColor.destructive, lineWidth: 1)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
                .padding(.vertical, -6)
        }
        .buttonStyle(L13PressButtonStyle())
        .disabled(!enabled)
        .compositingGroup()
        .opacity(enabled ? 1 : CheinButton.disabledOpacity)
        .padding(.top, 4)
        .padding(.bottom, CheinRadius.s)
    }
}

/// order-detail writes every day one way (ui-3, 12-24): `12.12 19:30 – 21:30` (the list's short form, live and samples)
/// becomes `12月12日 19:30 – 21:30` / `Dec 12, 19:30 – 21:30`, like 可申请退款至 12月11日 19:30 below it. A second
/// equal day in a range is left out. Text that is not in the short form stays as it is.
enum L13PageDate {
    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    static func copy(_ when: CheinCopy) -> CheinCopy {
        CheinCopy(zh: text(when.zh, lang: .zh), en: text(when.en, lang: .en))
    }

    static func text(_ value: String, lang: CheinLang) -> String {
        var lastDay: String?
        let parts: [String] = value.components(separatedBy: " – ").map { (part: String) -> String in
            var words = part.components(separatedBy: " ")
            guard let first = words.first, let day = day(first, lang: lang) else { return part }
            if day == lastDay, words.count > 1 {
                words.removeFirst()
                return words.joined(separator: " ")
            }
            lastDay = day
            words[0] = day
            if lang == .en, words.count > 1 { words[0] += "," }
            return words.joined(separator: " ")
        }
        return parts.joined(separator: " – ")
    }

    /// The start of a range in that language: `12月12日 19:30` / `Dec 12, 19:30`.
    static func start(_ value: String) -> String {
        value.components(separatedBy: " – ").first ?? ""
    }

    /// The day of a range's start, split by the form: zh `12月12日` (before the blank), en `Dec 12` (before the comma,
    /// or the whole start when it has no time).
    static func day(of value: String, lang: CheinLang) -> String {
        let first = start(value)
        if lang == .en {
            return first.components(separatedBy: ",").first ?? first
        }
        return first.components(separatedBy: " ").first ?? first
    }

    /// The end of a range as a stamp: its own day when it has one, else the start's day with the end time
    /// (`12月12日 21:30` / `Dec 12, 21:30`).
    static func endStamp(_ value: String, lang: CheinLang) -> String {
        let parts = value.components(separatedBy: " – ")
        guard parts.count > 1 else { return start(value) }
        let end = parts[1]
        if end.contains(" ") { return end }
        let startDay = day(of: value, lang: lang)
        return lang == .en ? "\(startDay), \(end)" : "\(startDay) \(end)"
    }

    /// The step texts of order-detail's timeline, one per language.
    static func stepStart(_ when: CheinCopy) -> CheinCopy { CheinCopy(zh: start(when.zh), en: start(when.en)) }
    static func stepEnd(_ when: CheinCopy) -> CheinCopy { CheinCopy(zh: endStamp(when.zh, lang: .zh), en: endStamp(when.en, lang: .en)) }
    static func stepDay(_ when: CheinCopy) -> CheinCopy { CheinCopy(zh: day(of: when.zh, lang: .zh), en: day(of: when.en, lang: .en)) }

    /// The day of a `yyyy-MM-dd…` text: `3月24日` / `Mar 24`; nil for anything else.
    static func isoDay(_ value: String?) -> CheinCopy? {
        let bits = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(10).split(separator: "-", omittingEmptySubsequences: false)
        guard bits.count == 3, bits[0].count == 4 else { return nil }
        let token = "\(bits[1]).\(bits[2])"
        guard let zh = day(token, lang: .zh), let en = day(token, lang: .en) else { return nil }
        return CheinCopy(zh: zh, en: en)
    }

    /// `MM.dd` → `M月d日` / `Mon d`; nil for anything else.
    private static func day(_ token: String, lang: CheinLang) -> String? {
        let bits = token.split(separator: ".", omittingEmptySubsequences: false)
        guard bits.count == 2, bits.allSatisfy({ $0.count >= 1 && $0.count <= 2 && $0.allSatisfy(\.isNumber) }),
              let month = Int(bits[0]), let date = Int(bits[1]), (1...12).contains(month), (1...31).contains(date) else { return nil }
        return lang == .en ? "\(months[month - 1]) \(date)" : "\(month)月\(date)日"
    }
}

/// Words of the live explore-completion blocks (MP scene-member-order-detail `toCompletionView`).
enum L13LiveCompletionCopy {
    static func chapter(_ id: Int) -> CheinCopy { CheinCopy(zh: "章节 \(id)", en: "Chapter \(id)") }
    static func progress(_ done: Int, _ all: Int) -> CheinCopy {
        CheinCopy(zh: "已集齐 \(done)/\(all)", en: "Collected \(done)/\(all)")
    }
    static let awardsPending = CheinCopy(zh: "奖励发放中，可稍后在勋章与积分明细里查看",
                                         en: "Rewards are on their way. Check badges and points later")
    static func awardsAfter(_ all: Int) -> CheinCopy {
        CheinCopy(zh: "走完全部 \(all) 家店后发放", en: all == 1 ? "Given after the 1 shop" : "Given after all \(all) shops")
    }
    static let noNextEdition = CheinCopy(zh: "下一期开售后会在这里出现", en: "The next edition shows here once it's on sale")
    static func next(_ value: L13Completion) -> CheinCopy {
        let zhName = value.nextName ?? "下一期"
        let enName = value.nextName ?? "Next edition"
        guard let start = value.nextStart else { return CheinCopy(zh: zhName, en: enName) }
        return CheinCopy(zh: "\(zhName) · \(start) 开场", en: "\(enName) · starts \(start)")
    }
}

/// Live 探店图鉴 and 通关奖励 of a paid explore order, only from `api/registration/explore-completion`: the stamps
/// as the sample grid draws them (one column at the largest sizes), credited awards with the server's figure, else
/// the mini-program's line. Nothing here is a button: the read awards, redeems and joins nothing.
struct L13LiveCompletionBlocks: View {
    let completion: L13Completion
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !completion.stamps.isEmpty {
                L13ODSectionTitle(copy: L13Copy.stamps)
                    .padding(.horizontal, CheinSpace.side)
                LazyVGrid(columns: columns, spacing: CheinSpace.side) {
                    ForEach(completion.stamps, id: \.id) { stamp in
                        stampCell(stamp)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
                if completion.required > 0 {
                    L13Text(copy: L13LiveCompletionCopy.progress(completion.redeemed, completion.required),
                            style: .caption, color: CheinColor.textTertiary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, CheinSpace.side)
                }
            }
            L13ODSectionTitle(copy: L13Copy.rewards)
                .padding(.horizontal, CheinSpace.side)
            L13ODCard {
                if completion.awards.isEmpty {
                    L13ODRow(label: awardsLine.text(lang), value: "", valueColor: CheinColor.textTertiary, first: true)
                } else {
                    ForEach(Array(completion.awards.enumerated()), id: \.offset) { index, award in
                        L13ODRow(label: award.title, value: award.amount.map { "+\($0)" } ?? "",
                                 valueColor: CheinColor.success, first: index == 0)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var columns: [GridItem] {
        let count: Int = typeSize.isAccessibilitySize ? 1 : 3
        return Array(repeating: GridItem(.flexible()), count: count)
    }

    private var awardsLine: CheinCopy {
        completion.completed ? L13LiveCompletionCopy.awardsPending : L13LiveCompletionCopy.awardsAfter(completion.required)
    }

    private func stampCell(_ stamp: L13Completion.Stamp) -> some View {
        let title: String = stamp.title ?? L13LiveCompletionCopy.chapter(stamp.id).text(lang)
        let state: CheinCopy = stamp.collected ? L13Copy.collected : L13Copy.notCollected
        let tint: Color = stamp.collected ? CheinColor.warning : CheinColor.textTertiary
        return VStack(spacing: CheinRadius.xs) {
            Image(systemName: stamp.collected ? "star" : "lock")
                .font(.chein(.body))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(state.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(tint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .padding(CheinRadius.s)
        .background(stamp.collected ? CheinColor.warning.opacity(0.08) : CheinColor.surface,
                    in: CheinRadius.continuous(CheinRadius.s))
        .overlay {
            RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                .stroke(stamp.collected ? CheinColor.warning.opacity(0.5) : CheinColor.textTertiary.opacity(0.35),
                        style: StrokeStyle(lineWidth: 0.5, dash: stamp.collected ? [] : [4, 3]))
        }
        .accessibilityElement(children: .combine)
    }
}
