import CheinDesign
import CheinRoute
import SwiftUI

/// A group poll as the page draws it, under the message that announces it (`api/im/poll/{create,vote,close,result}`).
struct U3ChannelChatPoll: Identifiable, Equatable {
    struct Option: Identifiable, Equatable {
        let id: Int
        let title: CheinCopy
        var votes: Int
    }

    /// Server limits (handoff/u3b/chats.md §2).
    static let minOptions = 2
    static let maxOptions = 10
    static let questionLimit = 200
    static let optionLimit = 100

    let id: String
    let author: String
    let question: CheinCopy
    var options: [Option]
    var mine: Int?
    var after: String?
    /// Server field `deadlineAt`; nil = 不限.
    var deadline: Date? = nil
    /// Ended by the creator (`api/im/poll/close`).
    var closed = false

    var total: Int { options.reduce(0) { $0 + $1.votes } }

    /// Closed by the creator, or past its deadline.
    func isClosed(at now: Date = .now) -> Bool {
        closed || (deadline.map { $0 <= now } ?? false)
    }

    /// The option(s) with the most votes; a closed poll paints them white.
    var leaders: Set<Int> {
        let top = options.map(\.votes).max() ?? 0
        guard top > 0 else { return [] }
        return Set(options.indices.filter { options[$0].votes == top })
    }

    func share(_ index: Int) -> CGFloat {
        guard total > 0, options.indices.contains(index) else { return 0 }
        return CGFloat(options[index].votes) / CGFloat(total)
    }
}

/// 什么时候截止 in the poll form: 不限 / 1 小时后 / 今晚 22:00 / 自己选 (system date picker, must be in the future).
enum U3ChannelChatPollDeadline: Hashable {
    case none, hour, tonight, custom

    static let all: [U3ChannelChatPollDeadline] = [.none, .hour, .tonight, .custom]

    /// 今晚 22:00 turns into 明晚 22:00 once it has passed.
    static func tonight(after now: Date = .now) -> Date {
        let calendar = Calendar.current
        let today = calendar.date(bySettingHour: 22, minute: 0, second: 0, of: now) ?? now
        return today > now ? today : (calendar.date(byAdding: .day, value: 1, to: today) ?? today)
    }

    func title(now: Date = .now) -> CheinCopy {
        switch self {
        case .none: CheinCopy(zh: "不限", en: "No limit")
        case .hour: CheinCopy(zh: "1 小时后", en: "In 1 hour")
        case .tonight:
            Calendar.current.isDate(Self.tonight(after: now), inSameDayAs: now)
                ? CheinCopy(zh: "今晚 22:00", en: "Tonight 22:00")
                : CheinCopy(zh: "明晚 22:00", en: "Tomorrow 22:00")
        case .custom: CheinCopy(zh: "自己选", en: "Pick")
        }
    }

    /// The `deadlineAt` to send, or nil for 不限. `custom` uses the picked date.
    func date(custom: Date, now: Date = .now) -> Date? {
        switch self {
        case .none: nil
        case .hour: now.addingTimeInterval(3600)
        case .tonight: Self.tonight(after: now)
        case .custom: custom
        }
    }
}

/// A poll in a channel row, in the frame of the approved embeds (grey tile, 4 pt bar). One tap votes; a tap on another
/// option moves the vote. Counts show once this person voted or the poll ended.
struct L06ChatPollEmbed: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let poll: U3ChannelChatPoll
    var busy = false
    let vote: (Int) -> Void
    /// 结束投票, for the person who started it.
    var end: (() -> Void)?

    private var closed: Bool { poll.isClosed() }
    private var counted: Bool { poll.mine != nil || closed }
    /// While open: my choice is white. Closed: the top option is white and the rest grey.
    private func lit(_ index: Int) -> Bool { closed ? poll.leaders.contains(index) : poll.mine == index }

    private var footer: CheinCopy? {
        let count = CheinCopy(zh: "\(poll.total) 人投票", en: "\(poll.total) votes")
        if closed { return CheinCopy(zh: "已截止 · " + count.zh, en: "Closed · " + count.en) }
        var parts: [CheinCopy] = counted ? [count] : []
        if let deadline = poll.deadline {
            let style: Date.FormatStyle = Calendar.current.isDateInToday(deadline) ? .dateTime.hour().minute() : .dateTime.month().day().hour().minute()
            let time = deadline.formatted(style)
            parts.append(CheinCopy(zh: "\(time) 截止", en: "Closes \(time)"))
        }
        guard !parts.isEmpty else { return nil }
        return CheinCopy(zh: parts.map(\.zh).joined(separator: " · "), en: parts.map(\.en).joined(separator: " · "))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            L06Label(CheinCopy(zh: "投票", en: "Poll"), style: .caption, color: L06ChatInk.muted)
            L06Label(poll.question, style: .subhead, weight: .semibold)
                .padding(.bottom, 2)
            ForEach(Array(poll.options.enumerated()), id: \.element.id) { index, option in
                choice(option, index: index)
            }
            if footer != nil || end != nil {
                HStack(spacing: CheinRadius.xs) {
                    if let footer { L06Label(footer, style: .caption, color: L06ChatInk.muted) }
                    Spacer(minLength: 0)
                    if let end, !closed {
                        Button(action: end) {
                            L06Label(CheinCopy(zh: "结束投票", en: "End poll"), style: .caption, weight: .semibold)
                                .frame(minHeight: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.leading, CheinRadius.s + 4)
        .padding(.trailing, CheinRadius.s)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: 280, alignment: .leading)
        .background(CheinColor.secondaryFill.opacity(0.5))
        .overlay(alignment: .leading) {
            Rectangle().fill(CheinColor.textPrimary).frame(width: 4)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.xs))
        .padding(.top, 6)
    }

    private func choice(_ option: U3ChannelChatPoll.Option, index: Int) -> some View {
        let shape = CheinRadius.continuous(CheinRadius.xs)
        return Button { vote(index) } label: {
            HStack {
                L06Label(option.title, style: .footnote, color: lit(index) ? CheinColor.primaryText : CheinColor.textPrimary)
                Spacer(minLength: CheinRadius.xs)
                Text(verbatim: "\(option.votes)")
                    .font(.chein(.footnote))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(lit(index) && poll.share(index) > 0.9 ? CheinColor.primaryText : CheinColor.textPrimary)
                    .opacity(counted ? 1 : 0)
            }
            .padding(.horizontal, CheinRadius.s)
            .frame(minHeight: CheinHit.minimum)
            .background(alignment: .leading) {
                ZStack(alignment: .leading) {
                    shape.fill(CheinColor.raised)
                    shape.fill(lit(index) ? CheinColor.primaryFill : CheinColor.strong)
                        .scaleEffect(x: counted ? max(poll.share(index), 0.001) : 0.001, y: 1, anchor: .leading)
                        .animation(reduceMotion ? nil : CheinMotion.sheet, value: poll.options)
                }
            }
            .clipShape(shape)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Not `.disabled`, so the white top option keeps its colour.
        .allowsHitTesting(!closed && !busy)
        .accessibilityRemoveTraits(closed ? .isButton : [])
        .accessibilityLabel(Text(option.title.text(lang)))
        .accessibilityValue(Text(counted ? CheinCopy(zh: "\(option.votes) 票", en: "\(option.votes) votes").text(lang) : ""))
        .accessibilityAddTraits(poll.mine == index ? .isSelected : [])
    }
}

/// 投票: question, 2 to 10 options and when it closes.
struct L06ChatPollForm: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    let close: () -> Void
    let send: (_ question: String, _ options: [String], _ deadline: Date?) -> Void

    @State private var question = ""
    @State private var options: [String] = ["", ""]
    @State private var deadline: U3ChannelChatPollDeadline = .none
    @State private var customDate = Date.now.addingTimeInterval(2 * 3600)
    @FocusState private var focusedOption: Int?

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        CheinNavigationRoot {
            form
                .navigationTitle(t("投票", "Poll"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(t("取消", "Cancel"), action: close)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(t("发送", "Send"), action: submit).disabled(!ready)
                    }
                }
        }
        .cheinPresentation(.tall)
    }

    private var form: some View {
        List {
            Section {
                TextField(t("问题", "Question"), text: $question, axis: .vertical)
                    .font(.chein(.title2, weight: .bold))
                    .lineLimit(1...4)
                    .onChange(of: question) { _, new in
                        if new.count > U3ChannelChatPoll.questionLimit { question = String(new.prefix(U3ChannelChatPoll.questionLimit)) }
                    }
            }
            Section {
                ForEach(options.indices, id: \.self) { index in
                    TextField(t("选项 \(index + 1)", "Option \(index + 1)"), text: optionBinding(index))
                        .font(.chein(.body))
                        .focused($focusedOption, equals: index)
                        .deleteDisabled(options.count <= U3ChannelChatPoll.minOptions)
                }
                .onDelete { offsets in
                    guard options.count - offsets.count >= U3ChannelChatPoll.minOptions else { return }
                    options.remove(atOffsets: offsets)
                }
                if options.count < U3ChannelChatPoll.maxOptions {
                    Button {
                        options.append("")
                        focusedOption = options.count - 1
                    } label: {
                        Label(t("加一个选项", "Add an option"), systemImage: "plus")
                    }
                    .buttonStyle(CheinButtonStyle(.text))
                }
            }
            Section {
                // The kit's segmented choice as drawn; a menu picker at accessibility sizes so the four labels never truncate.
                if typeSize.isAccessibilitySize {
                    deadlinePicker.pickerStyle(.menu)
                } else {
                    CheinSegmentedChoice(t("什么时候截止", "Closes"), selection: $deadline, options: U3ChannelChatPollDeadline.all.map { ($0, session.text($0.title())) })
                }
                if deadline == .custom {
                    DatePicker(t("截止时间", "Closing time"), selection: $customDate, in: Date.now.addingTimeInterval(60)..., displayedComponents: [.date, .hourAndMinute])
                }
            } header: {
                Text(t("什么时候截止", "When it closes"))
            }
        }
        .cheinListSkin()
    }

    private var deadlinePicker: some View {
        Picker(t("什么时候截止", "Closes"), selection: $deadline) {
            ForEach(U3ChannelChatPollDeadline.all, id: \.self) { choice in
                Text(session.text(choice.title())).tag(choice)
            }
        }
    }

    private var filledOptions: [String] { options.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }

    /// 2 to 10 different options, a question, and a deadline in the future.
    private var ready: Bool {
        !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && filledOptions.count >= U3ChannelChatPoll.minOptions
            && Set(filledOptions).count == filledOptions.count
            && (deadline != .custom || customDate > .now)
    }

    private func optionBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: { options.indices.contains(index) ? options[index] : "" },
            set: { if options.indices.contains(index) { options[index] = String($0.prefix(U3ChannelChatPoll.optionLimit)) } }
        )
    }

    private func submit() {
        guard ready else { return }
        send(question.trimmingCharacters(in: .whitespacesAndNewlines), filledOptions, deadline.date(custom: customDate))
    }
}
