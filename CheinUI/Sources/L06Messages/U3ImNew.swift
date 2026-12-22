import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// u3 · 新消息 (im-new) — a large sheet over 消息, not a page (handoff/u3/im-new.md, prototype pages/zzzzzz-u3/im-new.js).
// Close ✕ leading (.cancellationAction), title, system search field (not focused on open), 常聊 (≤ 8, by last chat),
// then members by club / team. While typing: 朋友 and club members first, then 其他人 with 发请求. No match:
// 没有找到「…」. 发请求 pushes a one-text composer inside the sheet (system back). After sending, the sheet closes and
// the chat opens in im-requests' waiting state. Strangers and member search sit behind `U3ImRequestsCapability`.
// Kept from the old page (People.swift L06NewMessages): live recent chats with loading / error + 重试 / empty,
// 没有找到「…」, clear search, scan (now in the toolbar), 找俱乐部 → clubs tab. Dropped by the spec: 新建群聊.

/// What the sheet hands back to whoever presents it.
struct U3ImNewActions {
    var close: () -> Void
    var openChat: (U3ImNewPerson) -> Void
    var sent: (U3ImRequestsSent) -> Void
    var scan: () -> Void
    var findClub: () -> Void
}

extension View {
    /// 消息's compose button presents this: a system sheet at the large detent with its own navigation stack.
    /// `onDismiss` runs once the sheet is gone (the place to open the chosen chat: one sheet at a time).
    func u3ImNewSheet(isPresented: Binding<Bool>, state: String = "normal", actions: U3ImNewActions,
                      onDismiss: (() -> Void)? = nil) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) {
            CheinNavigationRoot {
                U3ImNewSheet(state: state, actions: actions)
            }
            .cheinOwnsNavigation()
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .preferredColorScheme(.dark)
        }
    }
}

extension U3ImNewActions {
    /// The live steps after a choice, shared by the route page `im-new` and the sheet over 消息.
    /// `leave` gets the step to run once 新消息 is gone; the sheet calls ✕ before a chat, so the last step given wins.
    /// `leavesForScan` false: the route page opens the scanner over itself (as before).
    @MainActor
    static func live(session: L06Session, rootTab: (@MainActor @Sendable (String, String?, CheinCopy?) -> Void)?,
                     leavesForScan: Bool = true, leave: @escaping (@escaping () -> Void) -> Void) -> U3ImNewActions {
        let scan: () -> Void = { session.go(CheinLink.to("scan-entry"), outcome: CheinCopy(zh: "打开扫码", en: "Open scanner")) }
        return U3ImNewActions(
            close: { leave {} },
            openChat: { person in
                leave {
                    if let conversation = person.conversation {
                        session.go("im-chat", context: ["conversation": String(conversation)])
                    } else {
                        session.go("im-chat", context: ["peer": person.id, "name": person.name.zh])
                    }
                }
            },
            sent: { sent in leave { session.go("im-requests", state: "waiting", context: sent.params) } },
            scan: { if leavesForScan { leave(scan) } else { scan() } },
            findClub: { leave { if let rootTab { rootTab("clubs", nil, nil) } else { session.go("clubs") } } }
        )
    }
}

/// Goes back from the route page once, even when ✕ and a chat both ask (the old page went back twice).
@MainActor
final class U3ImNewLeave {
    private var left = false
    func leave(_ session: L06Session, then step: () -> Void) {
        if !left {
            left = true
            session.back()
        }
        step()
    }
}

/// The catalog route `im-new` (deep links, the review catalog): the same content inside the lane's own stack.
@MainActor
struct U3ImNewPage: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinRootTab) private var rootTab
    @State private var leaving = U3ImNewLeave()
    let state: String

    var body: some View {
        U3ImNewSheet(state: state, actions: .live(session: session, rootTab: rootTab, leavesForScan: false) { step in
            leaving.leave(session, then: step)
        })
    }
}

@MainActor
struct U3ImNewSheet: View {
    let state: String
    let actions: U3ImNewActions

    @Environment(\.cheinLang) private var lang
    /// Pushed inside the lane (message list, safety contacts, roam): the system back is the way out, so no ✕.
    @Environment(\.cheinPushedPage) private var pushed
    @State private var query: String
    @State private var composing: U3ImNewPerson?
    @State private var pickTick = 0
    /// Live: the people the player already has a direct chat with. nil while loading.
    @State private var liveContacts: [U3ImNewPerson]?
    @State private var liveFailed = false
    /// Sample error state: 重试 shows the list again.
    @State private var retried = false
    private let live: Bool

    init(state: String = "normal", actions: U3ImNewActions) {
        self.state = state
        self.actions = actions
        // The other states are drawings: without samples (Release, a live session) every state reads the real list.
        live = (state == "normal" || !CheinData.samplesAllowed) && L06Live.data != nil
        _query = State(initialValue: U3ImNewSamples.query(for: state))
        _composing = State(initialValue: ["compose-request", "sending", "sent"].contains(state) ? U3ImNewSamples.strangers.first : nil)
    }

    /// Strangers are listed only while message requests are switched on (state no-requests shows it off).
    private var strangersOn: Bool { U3ImRequestsCapability.messageRequests && U3ImRequestsCapability.peopleSearch && state != "no-requests" }

    private var often: [U3ImNewPerson] {
        if live { return Array((liveContacts ?? []).prefix(U3ImRequestsRules.oftenLimit)) }
        return state == "empty" ? [] : Array(U3ImNewSamples.often.prefix(U3ImRequestsRules.oftenLimit))
    }

    private var groups: [U3ImNewGroup] {
        // Members by club / team need a member search endpoint; live shows the player's own chats only.
        live || state == "empty" ? [] : U3ImNewSamples.groups
    }

    private var phase: String {
        if live { return liveFailed ? "error" : liveContacts == nil ? "loading" : (liveContacts ?? []).isEmpty ? "empty" : "normal" }
        // No live list and no samples: nobody to show, never a blank sheet.
        if !CheinData.samplesAllowed { return "empty" }
        if retried { return "normal" }
        return ["loading", "error", "empty"].contains(state) ? state : "normal"
    }

    var body: some View {
        content
            .background(CheinColor.sheet)
            .navigationTitle(CheinCopy(zh: "新消息", en: "New message").text(lang))
            .l06TitleMode(large: false)
            .toolbar {
                if !pushed {
                    ToolbarItem(placement: .cancellationAction) { closeButton }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(action: actions.scan) {
                        Image(systemName: "qrcode.viewfinder")
                    }
                    .accessibilityLabel(Text(CheinCopy(zh: "扫码添加", en: "Scan to add").text(lang)))
                }
            }
            .modifier(U3ImNewSearch(query: $query, enabled: phase != "loading", prompt: searchPrompt.text(lang)))
            .navigationDestination(item: $composing) { person in
                U3ImNewCompose(person: person, startPhase: U3ImNewCompose.Phase(state: state)) { sent in
                    actions.sent(sent)
                }
            }
            .cheinHaptic(.light, trigger: pickTick)
            .task {
                guard live else { return }
                await loadLive()
            }
    }

    /// The field promises only what it searches: club members only while member search is on (never in live mode yet).
    private var searchPrompt: CheinCopy {
        U3ImRequestsCapability.peopleSearch && !live
            ? CheinCopy(zh: "搜索朋友或俱乐部成员", en: "Search friends or club members")
            : CheinCopy(zh: "搜索朋友", en: "Search friends")
    }

    @ViewBuilder private var closeButton: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(role: .close, action: actions.close)
        } else {
            Button(CheinCopy(zh: "关闭", en: "Close").text(lang), action: actions.close)
        }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case "loading":
            U3ImNewSkeleton()
        case "error":
            ContentUnavailableView {
                Label(CheinCopy(zh: "联系人没能加载", en: "Couldn't load contacts").text(lang), systemImage: "exclamationmark.triangle")
            } actions: {
                Button(CheinCopy(zh: "重试", en: "Retry").text(lang)) {
                    if live { Task { await loadLive() } } else { retried = true }
                }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
        case "empty":
            ContentUnavailableView {
                Label(CheinCopy(zh: "还没有朋友", en: "No friends yet").text(lang), systemImage: "person.2")
            } actions: {
                Button(CheinCopy(zh: "找俱乐部", en: "Find a club").text(lang)) {
                    actions.close()
                    actions.findClub()
                }
                .buttonStyle(CheinButtonStyle(.primary))
            }
        default:
            list
        }
    }

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var list: some View {
        List {
            if trimmedQuery.isEmpty {
                if !often.isEmpty {
                    U3ImNewOftenRail(people: often, pick: pick)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(CheinColor.sheet)
                }
                ForEach(groups) { group in
                    section(group.title, people: group.people)
                }
            } else {
                results
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    @ViewBuilder private var results: some View {
        let friends = (live ? liveContacts ?? [] : U3ImNewSamples.often).filter { $0.matches(trimmedQuery, lang: lang) }
        let members = groups.map { U3ImNewGroup(id: $0.id, title: $0.title, people: $0.people.filter { $0.matches(trimmedQuery, lang: lang) }) }.filter { !$0.people.isEmpty }
        let others = strangersOn && !live ? U3ImNewSamples.strangers.filter { $0.matches(trimmedQuery, lang: lang) } : []
        if friends.isEmpty && members.isEmpty && others.isEmpty {
            L06Label(CheinCopy(zh: "没有找到「\(trimmedQuery)」", en: "No match for “\(trimmedQuery)”"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinSpace.sectionTop * 2)
                .listRowSeparator(.hidden)
                .listRowBackground(CheinColor.sheet)
                .accessibilityAddTraits(.updatesFrequently)
        } else {
            if !friends.isEmpty { section(CheinCopy(zh: "朋友", en: "Friends"), people: friends, offset: 0) }
            ForEach(Array(members.enumerated()), id: \.element.id) { index, group in
                section(group.title, people: group.people, offset: friends.count + members.prefix(index).reduce(0) { $0 + $1.people.count })
            }
            if !others.isEmpty {
                Section {
                    ForEach(Array(others.enumerated()), id: \.element.id) { index, person in
                        U3ImNewStrangerRow(person: person) { composing = person }
                            .modifier(U3ImNewFadeIn(index: friends.count + members.reduce(0) { $0 + $1.people.count } + index))
                            .listRowBackground(CheinColor.sheet)
                            .listRowSeparatorTint(CheinColor.separator)
                    }
                } header: {
                    U3ImNewHeader(title: CheinCopy(zh: "其他人", en: "Others"))
                }
            }
        }
    }

    private func section(_ title: CheinCopy, people: [U3ImNewPerson], offset: Int? = nil) -> some View {
        Section {
            ForEach(Array(people.enumerated()), id: \.element.id) { index, person in
                U3ImNewRow(person: person) { pick(person) }
                    .modifier(U3ImNewFadeIn(index: offset.map { $0 + index }))
                    .listRowBackground(CheinColor.sheet)
                    .listRowSeparatorTint(CheinColor.separator)
            }
        } header: {
            U3ImNewHeader(title: title)
        }
    }

    private func pick(_ person: U3ImNewPerson) {
        pickTick += 1
        actions.close()
        actions.openChat(person)
    }

    /// The counterparts of the player's direct chats (requests stay under 私信请求), most recent first.
    private func loadLive() async {
        guard let data = L06Live.data else { return }
        liveFailed = false
        liveContacts = nil
        switch await data.conversations() {
        case .loaded(let list):
            var seen: Set<Int> = []
            var rows: [U3ImNewPerson] = []
            let sorted = list.sorted { ($0.lastAt ?? .distantPast) > ($1.lastAt ?? .distantPast) }
            for conversation in sorted where conversation.kind == .direct && !conversation.isRequest {
                guard let peer = conversation.peerID, peer > 0, seen.insert(peer).inserted else { continue }
                let trimmed = conversation.title.trimmingCharacters(in: .whitespacesAndNewlines)
                let name = trimmed.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: trimmed, en: trimmed)
                rows.append(U3ImNewPerson(id: "dm\(conversation.id)", name: name, detail: CheinCopy(zh: "私信", en: "Direct message"),
                                          letter: String(name.zh.prefix(1)), conversation: conversation.id))
            }
            liveContacts = rows
        case .empty, .loading:
            liveContacts = []
        case .failed:
            liveFailed = true
        }
    }
}

// MARK: - pieces

private struct U3ImNewSearch: ViewModifier {
    @Binding var query: String
    let enabled: Bool
    let prompt: String

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            #if os(iOS)
            content.searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(prompt))
            #else
            content.searchable(text: $query, prompt: Text(prompt))
            #endif
        } else {
            content
        }
    }
}

/// Grey letter disc or the person's picture (README rule 1: no coloured letter avatars).
struct U3ImNewAvatar: View {
    let letter: String
    var picture: String? = nil
    let size: CGFloat
    var fill: Color = CheinColor.raised

    var body: some View {
        ZStack {
            Circle().fill(fill)
            if let picture {
                CheinPicture(picture).clipShape(Circle())
            } else {
                Text(letter)
                    .font(.chein(.title2, weight: .semibold))
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(size * 0.2)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct U3ImNewHeader: View {
    let title: CheinCopy

    var body: some View {
        L06Label(title, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .padding(.top, CheinRadius.xs)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 常聊: 64 pt pictures in a row, at most eight, by last chat.
private struct U3ImNewOftenRail: View {
    let people: [U3ImNewPerson]
    let pick: (U3ImNewPerson) -> Void

    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 64

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: CheinRadius.m) {
                ForEach(people) { person in
                    Button { pick(person) } label: {
                        VStack(spacing: CheinRadius.xs - 1) {
                            U3ImNewAvatar(letter: person.letter, picture: person.picture, size: size)
                            L06Label(person.name, style: .caption, alignment: .center)
                        }
                        .frame(minWidth: size)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L06PressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "给\(person.name.zh)发消息", en: "Message \(person.name.en)").text(lang)))
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.top, CheinSpace.side + 2)
            .padding(.bottom, CheinRadius.xs - 2)
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .accessibilityLabel(Text(CheinCopy(zh: "常聊", en: "Frequent").text(lang)))
    }
}

private struct U3ImNewRow: View {
    let person: U3ImNewPerson
    let pick: () -> Void

    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 44

    var body: some View {
        Button(action: pick) {
            HStack(spacing: CheinRadius.s) {
                U3ImNewAvatar(letter: person.letter, picture: person.picture, size: size)
                VStack(alignment: .leading, spacing: 1) {
                    L06Label(person.name, weight: .semibold)
                    L06Label(person.detail, style: .subhead, color: CheinColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "给\(person.name.zh)发消息，\(person.detail.zh)", en: "Message \(person.name.en), \(person.detail.en)").text(lang)))
    }
}

/// 其他人: name, city, and 发请求 (the only way to reach a stranger).
private struct U3ImNewStrangerRow: View {
    let person: U3ImNewPerson
    let request: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 44

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs)) : AnyLayout(HStackLayout(spacing: CheinRadius.s))
        layout {
            HStack(spacing: CheinRadius.s) {
                U3ImNewAvatar(letter: person.letter, picture: person.picture, size: size)
                VStack(alignment: .leading, spacing: 1) {
                    L06Label(person.name, weight: .semibold)
                    L06Label(person.detail, style: .footnote, color: CheinColor.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Button(CheinCopy(zh: "发请求", en: "Send request").text(lang), action: request)
                .buttonStyle(CheinButtonStyle(.secondary))
                .frame(minHeight: CheinHit.minimum)
                .accessibilityLabel(Text(CheinCopy(zh: "给\(person.name.zh)发请求", en: "Send \(person.name.en) a request").text(lang)))
        }
    }
}

/// Result rows fade in, 20 ms apart, at most six (a fade, so Reduce Motion keeps it).
private struct U3ImNewFadeIn: ViewModifier {
    let index: Int?
    @State private var shown = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if let index {
            content
                .opacity(shown ? 1 : 0)
                .onAppear {
                    withAnimation(.easeOut(duration: 0.2).delay(Double(min(index, 5)) * 0.02)) { shown = true }
                }
        } else {
            content
        }
    }
}

/// Loading: the layout of the list with placeholder text (R10).
private struct U3ImNewSkeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        List {
            U3ImNewOftenRail(people: U3ImNewFiller.people(5), pick: { _ in })
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(CheinColor.sheet)
            ForEach(U3ImNewFiller.people(3)) { person in
                U3ImNewRow(person: person) {}
                    .listRowBackground(CheinColor.sheet)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .redacted(reason: .placeholder)
        .disabled(true)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }
}

// MARK: - 发请求: one text, ≤ 200 characters, no pictures or links

@MainActor
struct U3ImNewCompose: View {
    enum Phase: Equatable {
        case edit, sending, sent

        init(state: String) {
            switch state {
            case "sending": self = .sending
            case "sent": self = .sent
            default: self = .edit
            }
        }
    }

    let person: U3ImNewPerson
    let startPhase: Phase
    let onSent: (U3ImRequestsSent) -> Void

    @Environment(\.cheinLang) private var lang
    @State private var text: String
    @State private var phase: Phase
    @FocusState private var focused: Bool
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 64

    init(person: U3ImNewPerson, startPhase: Phase, onSent: @escaping (U3ImRequestsSent) -> Void) {
        self.person = person
        self.startPhase = startPhase
        self.onSent = onSent
        _phase = State(initialValue: startPhase)
        _text = State(initialValue: startPhase == .edit ? "" : U3ImNewSamples.draft)
    }

    private var hasLink: Bool { U3ImRequestsRules.hasLink(text) }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                U3ImNewAvatar(letter: person.letter, picture: person.picture, size: size)
                L06Label(person.name, style: .title3, weight: .bold, alignment: .center)
                    .padding(.top, CheinRadius.s)
                L06Label(person.detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                VStack(alignment: .leading, spacing: CheinRadius.xs - 2) {
                    TextField(CheinCopy(zh: "说点什么", en: "Say something").text(lang), text: $text, axis: .vertical)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(4...10)
                        .focused($focused)
                        .disabled(phase != .edit)
                        .accessibilityLabel(Text(CheinCopy(zh: "给\(person.name.zh)的请求", en: "Request to \(person.name.en)").text(lang)))
                    HStack {
                        if hasLink {
                            L06Label(CheinCopy(zh: "不能带链接", en: "No links"), style: .footnote, color: CheinColor.destructive)
                        }
                        Spacer(minLength: 0)
                        Text("\(text.count)/\(U3ImRequestsRules.maxLength)")
                            .font(.chein(.footnote))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textSecondary)
                            .accessibilityLabel(Text(CheinCopy(zh: "还能输入\(U3ImRequestsRules.maxLength - text.count)字", en: "\(U3ImRequestsRules.maxLength - text.count) characters left").text(lang)))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s)
                .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.top, CheinSpace.titleToContent)
                Button(action: send) {
                    Group {
                        switch phase {
                        case .edit: Text(CheinCopy(zh: "发送请求", en: "Send request").text(lang))
                        case .sending: ProgressView().tint(CheinColor.primaryText)
                        case .sent: Label(CheinCopy(zh: "已发送", en: "Sent").text(lang), systemImage: "checkmark")
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(phase == .edit && !U3ImRequestsRules.canSend(text))
                .allowsHitTesting(phase == .edit)
                .padding(.top, CheinSpace.side + 2)
                .accessibilityLabel(Text(phase == .sending ? CheinCopy(zh: "正在发送", en: "Sending").text(lang) : phase == .sent ? CheinCopy(zh: "已发送", en: "Sent").text(lang) : CheinCopy(zh: "发送请求", en: "Send request").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + 6)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CheinColor.sheet)
        .navigationTitle(CheinCopy(zh: "发请求", en: "Send request").text(lang))
        .l06TitleMode(large: false)
        .onChange(of: text) { _, value in
            if value.count > U3ImRequestsRules.maxLength { text = U3ImRequestsRules.trimmed(value) }
        }
        .cheinHaptic(.success, trigger: phase == .sent)
        .task {
            guard startPhase == .edit else { return }
            try? await Task.sleep(for: .milliseconds(450))
            focused = true
        }
    }

    /// Sample send (samples only, `CheinData.samplesAllowed`: strangers are listed only while the capability is on). The app needs the send-request
    /// endpoint; until then this composer is unreachable in release.
    private func send() {
        guard phase == .edit, U3ImRequestsRules.canSend(text) else { return }
        focused = false
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        withAnimation(CheinMotion.glass) { phase = .sending }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            withAnimation(CheinMotion.glass) { phase = .sent }
            try? await Task.sleep(for: .milliseconds(520))
            let time = Date.now.formatted(date: .omitted, time: .shortened)
            onSent(U3ImRequestsSent(person: person, text: value, time: time))
        }
    }
}

// MARK: - previews (one per state)

private extension U3ImNewActions {
    static var preview: U3ImNewActions { U3ImNewActions(close: {}, openChat: { _ in }, sent: { _ in }, scan: {}, findClub: {}) }
}

private struct U3ImNewPreview: View {
    let state: String
    var body: some View {
        Color.black
            .u3ImNewSheet(isPresented: .constant(true), state: state, actions: .preview)
            .preferredColorScheme(.dark)
    }
}

#Preview("新消息 · normal") { U3ImNewPreview(state: "normal") }
#Preview("新消息 · searching") { U3ImNewPreview(state: "searching") }
#Preview("新消息 · no-result") { U3ImNewPreview(state: "no-result") }
#Preview("新消息 · stranger") { U3ImNewPreview(state: "stranger") }
#Preview("新消息 · compose-request") { U3ImNewPreview(state: "compose-request") }
#Preview("新消息 · sending") { U3ImNewPreview(state: "sending") }
#Preview("新消息 · sent") { U3ImNewPreview(state: "sent") }
#Preview("新消息 · empty") { U3ImNewPreview(state: "empty") }
#Preview("新消息 · loading") { U3ImNewPreview(state: "loading") }
#Preview("新消息 · error") { U3ImNewPreview(state: "error") }
#Preview("新消息 · no-requests") { U3ImNewPreview(state: "no-requests") }
