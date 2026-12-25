import CheinDesign
import Foundation
import SwiftUI

/// One date in the custom-date list. A stable id lets a row slide in and out on its own.
struct L09EventOpsDay: Identifiable, Equatable {
    let id: UUID
    var value: String

    init(_ value: String) {
        id = UUID()
        self.value = value
    }
}

/// A removed date waiting out the 4 s undo window.
struct L09EventOpsUndo: Identifiable, Equatable {
    let id = UUID()
    let message: CheinCopy
    let index: Int
    let day: L09EventOpsDay
}

/// `.clubs-b-ins` (fade, drop 8 pt, scale 0.98, spring) and `.clubs-b-out` (fade, slide right 30 pt).
enum L09EventOpsMotion {
    static var insert: AnyTransition {
        AnyTransition.opacity
            .combined(with: .offset(y: -CheinRadius.xs))
            .combined(with: .scale(scale: 0.98, anchor: .top))
    }

    static var leave: AnyTransition {
        AnyTransition.opacity.combined(with: .offset(x: CheinSpace.sectionTop))
    }

    static var row: AnyTransition {
        .asymmetric(insertion: insert, removal: leave)
    }

    static var appear: AnyTransition {
        .asymmetric(insertion: insert, removal: .opacity)
    }
}

/// `.seg button:active { opacity: .62 }`
struct L09EventOpsDimPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.62 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// The prototype's `.stepper`: − | + in one rounded tray. A step past a bound reports why instead of moving.
struct L09EventOpsStepper: View {
    let canDecrease: Bool
    let canIncrease: Bool
    /// Returns true when the value moved.
    let onStep: (Int) -> Bool
    @Environment(\.cheinLang) private var lang
    @State private var ticks = 0

    var body: some View {
        HStack(spacing: 0) {
            step(symbol: "minus", delta: -1, enabled: canDecrease, label: CheinCopy(zh: "减少", en: "Reduce"))
            Divider()
                .frame(maxHeight: CheinSpace.side + CheinRadius.xs)
            step(symbol: "plus", delta: 1, enabled: canIncrease, label: CheinCopy(zh: "增加", en: "Increase"))
        }
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
        .fixedSize()
        .cheinHaptic(.selection, trigger: ticks)
    }

    private func step(symbol: String, delta: Int, enabled: Bool, label: CheinCopy) -> some View {
        Button {
            if onStep(delta) { ticks += 1 }
        } label: {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .opacity(enabled ? 1 : 0.4)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L09EventOpsDimPress())
        .accessibilityLabel(Text(label.text(lang)))
    }
}

/// The prototype's date / time wheel is the native iOS wheel picker.
struct L09EventOpsWheel: View {
    let label: CheinCopy
    let items: [String]
    @Binding var selection: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Picker(label.text(lang), selection: $selection) {
            ForEach(items, id: \.self) { item in
                Text(item)
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
                    .tag(item)
            }
        }
        #if os(iOS)
        .pickerStyle(.wheel)
        #endif
        .labelsHidden()
        .frame(maxWidth: .infinity)
        .clipped()
        .accessibilityLabel(Text(label.text(lang)))
    }
}

/// Bottom bar for a removed date: what happened, and 撤销 for 4 s.
struct L09EventOpsUndoBar: View {
    let undo: L09EventOpsUndo
    let onUndo: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            OfficeText(copy: undo.message, style: .footnote, weight: .semibold)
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
            .buttonStyle(OfficePressStyle())
            .cheinHaptic(.light, trigger: taps)
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.xs)
        .padding(.vertical, CheinRadius.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}

/// `.banner.info` shown while a series is loaded for editing. 退出编辑 is a pill, not a blue link.
struct L09EventOpsEditBanner: View {
    let onExit: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: "pencil")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.accent)
            OfficeText(copy: CheinCopy(zh: "编辑中", en: "Editing"), style: .footnote, weight: .semibold, color: CheinColor.accent)
                .frame(maxWidth: .infinity, alignment: .leading)
            OfficeMiniButton(title: CheinCopy(zh: "退出编辑", en: "Exit editing").text(lang), prominent: false, action: onExit)
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.xs)
        .padding(.vertical, CheinRadius.xs / 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.accent.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
    }
}

/// The mini button while a check-in mark is in flight (`.clubs-b-mini.busy`): same pill, spinner inside.
struct L09EventOpsBusyPill: View {
    let prominent: Bool

    var body: some View {
        ProgressView()
            .tint(prominent ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(minWidth: CheinHit.minimum + CheinSpace.side, minHeight: CheinHit.minimum)
            .background(prominent ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
    }
}

/// The number fields of the schedule form.
enum L09NumberSlot: Hashable {
    case count, capacity, offer
}

/// A number pad has no return key: 完成 over the keyboard closes it (kit gap: no shared keyboard accessory yet).
struct L09NumberPadDone: ViewModifier {
    let shown: Bool
    let done: () -> Void
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        #if os(iOS)
        content.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if shown {
                    Spacer()
                    Button(CheinCopy(zh: "完成", en: "Done").text(lang), action: done)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
        }
        #else
        content
        #endif
    }
}

extension View {
    /// Number pad for the count / capacity / offer fields (`inputmode="numeric"`).
    @ViewBuilder
    func l09EventOpsNumeric() -> some View {
        #if os(iOS)
        self.keyboardType(.numberPad)
        #else
        self
        #endif
    }
}

/// The roster's check-in correction window (`roster.correctionStart` / `correctionEnd`): the note shows `until`, the
/// ⓘ rule alert shows the whole `window`.
struct L09EventOpsCorrection: Equatable {
    let until: CheinCopy
    let window: CheinCopy
}

/// Links and live texts of `club-event-ops`.
enum L09EventOpsLink {
    /// 客户详情 of a roster member; live with the club the roster was read for.
    static func customer(memberID: Int, clubID: Int?) -> String {
        var link: String = "club-customer-detail?memberId=\(memberID)"
        if let clubID { link += "&clubId=\(clubID)" }
        return link
    }

    /// 全部客户, in the same club.
    static func customers(clubID: Int?) -> String {
        guard let clubID else { return "club-customers" }
        return "club-customers?clubId=\(clubID)"
    }

    /// A person without a name is 城瘾玩家 / Chein player.
    static func person(_ name: String?) -> CheinCopy {
        let shown: (zh: String, en: String) = L09OfficeName.person(name)
        return CheinCopy(zh: shown.zh, en: shown.en)
    }

    /// The theme a link names, when it is one of the club's themes.
    static func topicIndex(_ topicID: Int?, in ids: [Int]) -> Int? {
        guard let topicID else { return nil }
        return ids.firstIndex(of: topicID)
    }

    /// The correction window in the HTML's form (`12月15日 22:30` / `Dec 15 22:30`): server time (an offset when it
    /// carries one, else China time), shown in the phone's zone. Nil when either end is not a time.
    static func correction(start: String?, end: String?, zone: TimeZone = .current) -> L09EventOpsCorrection? {
        guard let from = L09OfficeTime.parseInstant(start), let to = L09OfficeTime.parseInstant(end) else { return nil }
        let until: CheinCopy = monthDayTime(to, zone: zone)
        let first: CheinCopy = monthDayTime(from, zone: zone)
        return L09EventOpsCorrection(
            until: until,
            window: CheinCopy(zh: first.zh + " – " + until.zh, en: first.en + " – " + until.en)
        )
    }

    static func monthDayTime(_ instant: Date, zone: TimeZone) -> CheinCopy {
        var calendar: Calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let c: DateComponents = calendar.dateComponents([.month, .day, .hour, .minute], from: instant)
        let month: Int = min(max(c.month ?? 1, 1), 12)
        let day: Int = c.day ?? 1
        let clock: String = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
        let names: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return CheinCopy(zh: "\(month)月\(day)日 \(clock)", en: "\(names[month - 1]) \(day) \(clock)")
    }
}
