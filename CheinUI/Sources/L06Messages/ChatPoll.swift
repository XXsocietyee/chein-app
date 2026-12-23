import CheinDesign
import CheinRoute
import SwiftUI

/// A group poll as the page draws it, in the row of the message that announces it (`api/im/poll/{create,vote,close,result}`).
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
    let question: CheinCopy
    var options: [Option]
    var mine: Int?
    /// Server field `deadlineAt`; nil = 不限.
    var deadline: Date? = nil
    /// Ended by the creator (`api/im/poll/close`).
    var closed = false
    /// The server takes this person's vote now: open, a member, no vote yet. One vote each, never changed.
    var canVote = true
    /// The server sent the counts; without them none are drawn, not even after the poll ended.
    var hasCounts = true

    var total: Int { options.reduce(0) { $0 + $1.votes } }

    /// Closed by the creator, or past its deadline.
    func isClosed(at now: Date = .now) -> Bool {
        closed || (deadline.map { $0 <= now } ?? false)
    }

    /// Whether a tap on an option votes now. The same rule draws the empty circles: a voted, ended or read-only card
    /// has none, only the own check before the count.
    func takesVotes(at now: Date = .now, interactive: Bool = true) -> Bool {
        !isClosed(at: now) && canVote && mine == nil && interactive
    }

    /// The option(s) with the most votes, bold once the poll has ended.
    var leaders: Set<Int> {
        let top = options.map(\.votes).max() ?? 0
        guard top > 0 else { return [] }
        return Set(options.indices.filter { options[$0].votes == top })
    }

    func share(_ index: Int) -> CGFloat {
        guard total > 0, options.indices.contains(index) else { return 0 }
        return CGFloat(options[index].votes) / CGFloat(total)
    }

    /// Under the question: 12 人投票 · 今天 22:00 截止, or 已截止 · 12 人投票. The count waits for this person's vote.
    func line(at now: Date = .now) -> CheinCopy? {
        let count = CheinCopy(zh: "\(total) 人投票", en: total == 1 ? "1 vote" : "\(total) votes")
        if isClosed(at: now) { return CheinCopy(zh: "已截止 · " + count.zh, en: "Closed · " + count.en) }
        var parts: [CheinCopy] = mine == nil ? [] : [count]
        if let deadline {
            let time = Self.closingLabel(deadline, now: now)
            parts.append(CheinCopy(zh: "\(time.zh) 截止", en: "Closes \(time.en)"))
        }
        guard !parts.isEmpty else { return nil }
        return CheinCopy(zh: parts.map(\.zh).joined(separator: " · "), en: parts.map(\.en).joined(separator: " · "))
    }

    /// 今天 22:00 · 明天 12:00 · 12月25日 12:00, each language with its own words.
    static func closingLabel(_ date: Date, now: Date = .now) -> CheinCopy {
        let day = U3ChatLiveStore.timeLabel(date, now: now)
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now), Calendar.current.isDate(date, inSameDayAs: tomorrow) else {
            return Calendar.current.isDate(date, inSameDayAs: now) ? CheinCopy(zh: day.zh, en: day.en.replacingOccurrences(of: "Today", with: "today")) : day
        }
        let clock = String(day.zh.split(separator: " ").last ?? "")
        return CheinCopy(zh: "明天 \(clock)", en: "tomorrow \(clock)")
    }
}

/// 截止时间 in the poll form: 不限 / 1 小时后 / 今晚 22:00 / 自选时间 (system date picker, must be in the future).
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
        case .custom: CheinCopy(zh: "自选时间", en: "Pick a time")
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

/// A poll in a channel row (`chat-poll` in the HTML), built like the approved embeds: 4 pt bar, type line, title, options,
/// action under a line. One tap votes; the server takes one vote each and no change, so after voting the options rest.
/// Counts show once this person voted or the poll ended. The chosen option has a filled check and an outline; the text
/// stays white on every bar. A closing time that passes while the card is on screen ends it here, for this card only.
struct L06ChatPollEmbed: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .subheadline) private var check: CGFloat = 20
    let poll: U3ChannelChatPoll
    var busy = false
    /// False in a chat this person can only read (read only, banned, left): the card shows, the options rest.
    var interactive = true
    let vote: (Int) -> Void
    /// 结束投票, for the person who started it.
    var end: (() -> Void)?
    /// The closing time passed while on screen: read the poll again for its final counts.
    var expired: (() -> Void)?
    /// The message's menu (复制, 举报): a long press opens it with the card's frame; VoiceOver lists the same actions.
    var actions: [L06ChatMenuItem] = []
    var act: ((String) -> Void)?
    var hold: ((CGRect) -> Void)?
    /// The message's menu is open for this card.
    var menuOpen = false

    /// Moves only when the closing time passes, so nothing redraws on a clock.
    @State private var now = Date.now
    @State private var frame = CGRect.zero
    /// A long press just opened the menu: the tap that ends it is not a vote.
    @State private var held = false

    private var closed: Bool { poll.isClosed(at: now) }
    private var counted: Bool { poll.hasCounts && (poll.mine != nil || closed) }
    private var active: Bool { poll.takesVotes(at: now, interactive: interactive) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L06Label(CheinCopy(zh: "投票", en: "Poll"), style: .caption, color: L06ChatInk.muted)
                .padding(.bottom, 6)
            L06Label(poll.question, style: .subhead, weight: .semibold)
                .modifier(L06ChatPollActions(actions: actions, act: act))
            if let line = poll.line(at: now) {
                L06Label(line, style: .caption, color: L06ChatInk.muted)
                    .padding(.top, 2)
            }
            ForEach(Array(poll.options.enumerated()), id: \.element.id) { index, option in
                choice(option, index: index)
                    .padding(.top, CheinRadius.xs)
            }
            if let end, !closed, interactive {
                Rectangle().fill(CheinColor.secondaryFill)
                    .frame(height: 0.5)
                    .padding(.horizontal, -CheinRadius.s)
                    .padding(.top, CheinRadius.s)
                Button { if held { held = false } else if !busy { end() } } label: {
                    L06Label(CheinCopy(zh: "结束投票", en: "End poll"), style: .footnote, color: L06ChatInk.secondary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .allowsHitTesting(!busy)
                .padding(.bottom, -CheinRadius.s)
            }
        }
        .padding(.leading, CheinRadius.s + 4)
        .padding(.trailing, CheinRadius.s)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 280, alignment: .leading)
        .background(CheinColor.secondaryFill.opacity(0.5))
        .overlay(alignment: .leading) {
            Rectangle().fill(CheinColor.primaryFill).frame(width: 4)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.xs))
        .padding(.top, 6)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(L06ChatSpace.name)) } action: { frame = $0 }
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.48, maximumDistance: CheinRadius.xs).onEnded { _ in
                guard let hold, !actions.isEmpty else { return }
                held = true
                hold(frame)
            }
        )
        .onChange(of: menuOpen) { _, open in if !open { held = false } }
        .accessibilityElement(children: .contain)
        .task(id: poll.deadline) { await waitForDeadline() }
    }

    /// One sleep until the closing time, then this card alone draws itself ended.
    private func waitForDeadline() async {
        now = .now
        guard !poll.closed, let deadline = poll.deadline, deadline > now else { return }
        try? await Task.sleep(for: .seconds(deadline.timeIntervalSince(now)))
        guard !Task.isCancelled else { return }
        now = .now
        if closed { expired?() }
    }

    private func choice(_ option: U3ChannelChatPoll.Option, index: Int) -> some View {
        let shape = CheinRadius.continuous(CheinRadius.xs)
        let mine = poll.mine == index
        let top = closed && poll.leaders.contains(index)
        // Circles only where a tap votes; a voted, ended or read-only card keeps only the own check before the count.
        let circles = active
        return Button { tapped(index) } label: {
            HStack(spacing: 10) {
                if circles { mark(mine) }
                L06Label(option.title, style: .subhead, weight: top ? .semibold : .regular)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !circles, mine { mark(true) }
                Text(verbatim: "\(option.votes)")
                    .font(.chein(.subhead, weight: top ? .semibold : .regular))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(mine || top ? CheinColor.textPrimary : L06ChatInk.secondary)
                    .fixedSize()
                    .opacity(counted ? 1 : 0)
            }
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs)
            .frame(minHeight: CheinHit.minimum)
            .background(alignment: .leading) {
                ZStack(alignment: .leading) {
                    shape.fill(CheinColor.textPrimary.opacity(0.07))
                    Rectangle().fill(CheinColor.textPrimary.opacity(top ? 0.26 : 0.12))
                        .scaleEffect(x: counted ? poll.share(index) : 0, y: 1, anchor: .leading)
                }
            }
            .clipShape(shape)
            .overlay { if mine { shape.strokeBorder(CheinColor.primaryFill, lineWidth: 1.5) } }
            .contentShape(Rectangle())
            .animation(reduceMotion ? nil : CheinMotion.sheet, value: poll)
        }
        .buttonStyle(L06PressStyle())
        // Not `.disabled`: a resting card keeps its colours.
        .allowsHitTesting(active && !busy)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(option.title.text(lang)))
        .accessibilityValue(Text(spoken(option, mine: mine).text(lang)))
        .accessibilityAddTraits(active ? .isButton : [])
        .accessibilityRemoveTraits(active ? [] : .isButton)
        .modifier(L06ChatPollActions(actions: actions, act: act))
    }

    /// A normal tap votes; the release of a long press does not.
    private func tapped(_ index: Int) {
        guard !held else {
            held = false
            return
        }
        guard active, !busy else { return }
        vote(index)
    }

    /// 我的选择，3 票 · 3 票 · nothing before the counts show.
    private func spoken(_ option: U3ChannelChatPoll.Option, mine: Bool) -> CheinCopy {
        let votes = CheinCopy(zh: "\(option.votes) 票", en: option.votes == 1 ? "1 vote" : "\(option.votes) votes")
        switch (mine, counted) {
        case (true, true): return CheinCopy(zh: "我的选择，" + votes.zh, en: "Your vote, " + votes.en)
        case (true, false): return CheinCopy(zh: "我的选择", en: "Your vote")
        case (false, true): return votes
        case (false, false): return CheinCopy(zh: "", en: "")
        }
    }

    private func mark(_ on: Bool) -> some View {
        Image(systemName: on ? "checkmark.circle.fill" : "circle")
            .resizable()
            .symbolRenderingMode(.palette)
            .foregroundStyle(on ? CheinColor.primaryText : L06ChatInk.muted, CheinColor.primaryFill)
            .frame(width: check, height: check)
            .accessibilityHidden(true)
    }
}

/// The message menu's items as VoiceOver actions, on the question and on each option.
private struct L06ChatPollActions: ViewModifier {
    @Environment(\.cheinLang) private var lang
    let actions: [L06ChatMenuItem]
    let act: ((String) -> Void)?

    func body(content: Content) -> some View {
        content.accessibilityActions {
            ForEach(actions) { item in
                Button(item.title.text(lang)) { act?(item.id) }
            }
        }
    }
}

/// What a send from the poll form came to: the form goes (the poll is up, or its answer is still open), or it stays
/// with what was typed and the server's sentence, if it gave one.
enum L06ChatPollSent: Equatable {
    case gone
    case stays(String?)
}

/// Which poll form ＋ › 投票 opened, taken once at the tap: a new poll, or the one whose create got no answer.
struct L06ChatPollSheet: Identifiable {
    let id = UUID()
    let pending: U3ChatLivePendingPoll?
}

/// 投票: a question, 2 to 10 options and when it closes. The sheet stays open until the server has the poll, so nothing
/// typed is lost when it could not be sent; closing it with text in it asks first.
struct L06ChatPollForm: View {
    let close: () -> Void
    let send: (_ question: String, _ options: [String], _ deadline: Date?) async -> L06ChatPollSent
    /// The poll whose create got no answer: shown as it was sent, nothing can change, 重新发送 sends it identical.
    let resend: Bool
    @State private var draft: U3ChannelChatPollDraft

    init(draft: U3ChannelChatPollDraft = U3ChannelChatPollDraft(), resend: Bool = false, close: @escaping () -> Void,
         send: @escaping (_ question: String, _ options: [String], _ deadline: Date?) async -> L06ChatPollSent) {
        self.close = close
        self.send = send
        self.resend = resend
        _draft = State(initialValue: draft)
    }

    var body: some View {
        CheinSheetRoot { L06ChatPollFields(draft: $draft, resend: resend, close: close, send: send) }
            // A poll waiting to be sent again holds nothing typed here, so closing it asks nothing.
            .cheinDirtyGuard(Binding(get: { !resend && !draft.isEmpty }, set: { if !$0 && !resend { draft = U3ChannelChatPollDraft() } }))
            .cheinPresentation(.tall)
    }
}

/// What the form holds, with the server's limits.
struct U3ChannelChatPollDraft: Equatable {
    struct Option: Identifiable, Equatable {
        let id = UUID()
        var title = ""
    }

    var question = ""
    var options = [Option(), Option()]
    var deadline: U3ChannelChatPollDeadline = .none
    var customDate = Date.now.addingTimeInterval(2 * 3600)

    var isEmpty: Bool { question.isEmpty && options.allSatisfy(\.title.isEmpty) }

    /// The form for a poll whose create got no answer, as it was sent.
    init(pending: U3ChatLivePendingPoll) {
        question = pending.question
        options = pending.options.map { Option(title: $0) }
        if let deadline = pending.deadline {
            self.deadline = .custom
            customDate = deadline
        }
    }

    init(question: String = "", options: [Option] = [Option(), Option()], deadline: U3ChannelChatPollDeadline = .none,
         customDate: Date = Date.now.addingTimeInterval(2 * 3600)) {
        self.question = question
        self.options = options
        self.deadline = deadline
        self.customDate = customDate
    }
    var sentQuestion: String { question.trimmingCharacters(in: .whitespacesAndNewlines) }
    var filled: [String] { options.map { $0.title.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty } }
    var canAdd: Bool { options.count < U3ChannelChatPoll.maxOptions }
    var canRemove: Bool { options.count > U3ChannelChatPoll.minOptions }

    /// A question, 2 to 10 different options, and a closing time in the future.
    func isReady(at now: Date = .now) -> Bool {
        !sentQuestion.isEmpty && filled.count >= U3ChannelChatPoll.minOptions && Set(filled).count == filled.count
            && (deadline != .custom || customDate > now)
    }

    mutating func clip() {
        if question.count > U3ChannelChatPoll.questionLimit { question = String(question.prefix(U3ChannelChatPoll.questionLimit)) }
        for index in options.indices where options[index].title.count > U3ChannelChatPoll.optionLimit {
            options[index].title = String(options[index].title.prefix(U3ChannelChatPoll.optionLimit))
        }
    }
}

private struct L06ChatPollFields: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinRequestDismiss) private var requestDismiss
    @Binding var draft: U3ChannelChatPollDraft
    let resend: Bool
    let close: () -> Void
    let send: (_ question: String, _ options: [String], _ deadline: Date?) async -> L06ChatPollSent

    @State private var sending = false
    @State private var failed = false
    /// The server's sentence for the refusal, shown once instead of the general line.
    @State private var refusal: String?
    /// The option just added takes the keyboard.
    @State private var added: UUID?

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
            CheinTextField(t("问题", "Question"), text: $draft.question, multiline: true)
                .disabled(resend)
            ForEach($draft.options) { $option in
                let number = (draft.options.firstIndex { $0.id == option.id } ?? 0) + 1
                L06ChatPollOptionField(label: t("选项 \(number)", "Option \(number)"), text: $option.title, takesFocus: added == option.id,
                                       remove: draft.canRemove && !resend ? { remove(option.id) } : nil)
                    .disabled(resend)
            }
            if draft.canAdd && !resend {
                Button(action: add) {
                    Label(t("添加选项", "Add option"), systemImage: "plus")
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(CheinButtonStyle(.text))
            }
            closing
                .disabled(resend)
            if failed {
                CheinFieldFooter(error: refusal ?? t("投票没有发起，请重试", "The poll wasn't started. Try again."))
            } else if resend {
                CheinFieldFooter(helper: t("上次未确认，可重新发送", "Not confirmed. Send again."))
            }
            CheinCapsuleButton(resend ? t("重新发送", "Send again") : t("发送", "Send"), isLoading: sending, action: submit)
                .disabled(!draft.isReady())
        }
        .padding(CheinSpace.side)
        .disabled(sending)
        .animation(CheinMotion.sheet, value: draft.options.map(\.id))
        .animation(CheinMotion.sheet, value: draft.deadline)
        .onChange(of: draft) { draft.clip(); failed = false; refusal = nil }
        .cheinSheetBody()
        // While the poll is on its way ✕ waits: its answer decides whether the text is still needed.
        .cheinSheetBar(t("投票", "Poll"), close: { if !sending { (requestDismiss ?? close)() } })
    }

    /// The closing time as one field: a system menu, and the system date picker for 自选时间.
    private var closing: some View {
        VStack(spacing: CheinFormMetrics.fieldGap) {
            field(t("截止时间", "Closes")) {
                Picker(t("截止时间", "Closes"), selection: $draft.deadline) {
                    ForEach(U3ChannelChatPollDeadline.all, id: \.self) { Text($0.title().text(lang)).tag($0) }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(CheinColor.textSecondary)
            }
            if draft.deadline == .custom {
                field(t("时间", "Time")) {
                    DatePicker(t("时间", "Time"), selection: $draft.customDate, in: Date.now.addingTimeInterval(60)..., displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                        .environment(\.locale, Locale(identifier: lang == .en ? "en" : "zh-Hans"))
                }
                .transition(.opacity)
            }
        }
    }

    /// The shape of the kit's switch row: name leading, control trailing; the control moves under the name when both
    /// no longer fit.
    private func field(_ title: String, @ViewBuilder control: () -> some View) -> some View {
        let value = control()
        return ViewThatFits(in: .horizontal) {
            HStack {
                Text(title).font(.chein(.body)).fixedSize()
                Spacer(minLength: CheinRadius.s)
                value.fixedSize()
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(title).font(.chein(.body))
                value
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(CheinColor.textPrimary)
        .padding(.leading, CheinFormMetrics.fieldInset)
        .padding(.trailing, CheinRadius.s)
        .padding(.vertical, CheinRadius.xs)
        .frame(minHeight: CheinFormMetrics.fieldHeight)
        .cheinFieldBackground(CheinRadius.continuous(CheinFormMetrics.fieldHeight / 2))
    }

    private func add() {
        guard draft.canAdd else { return }
        let option = U3ChannelChatPollDraft.Option()
        added = option.id
        draft.options.append(option)
    }

    private func remove(_ id: UUID) {
        guard draft.canRemove else { return }
        draft.options.removeAll { $0.id == id }
    }

    private func submit() {
        guard draft.isReady(), !sending else { return }
        sending = true
        failed = false
        refusal = nil
        Task { @MainActor in
            let sent = await send(draft.sentQuestion, draft.filled, draft.deadline.date(custom: draft.customDate))
            sending = false
            switch sent {
            case .gone: close()
            case .stays(let sentence):
                refusal = sentence
                failed = true
            }
        }
    }
}

private struct L06ChatPollOptionField: View {
    @Environment(\.cheinLang) private var lang
    let label: String
    @Binding var text: String
    let takesFocus: Bool
    let remove: (() -> Void)?
    @FocusState private var focused: Bool

    var body: some View {
        CheinTextField(label, text: $text, focus: $focused) {
            if let remove {
                Button(action: remove) {
                    Image(systemName: "trash")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -CheinRadius.s)
                .accessibilityLabel(Text(CheinCopy(zh: "删除\(label)", en: "Delete \(label)").text(lang)))
            }
        }
        .onAppear { if takesFocus { focused = true } }
    }
}
