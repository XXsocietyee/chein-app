#if DEBUG
import SwiftUI

/// A composer for the existing team conversation. Never builds a second timeline.
@MainActor struct StudioCrewPhrasePanel: View {
    let api: StudioRemoteAPI
    let crew: StudioCrewState.Binding
    let source: TeamChannelReference
    let identity: MessagingReadIdentity
    let room: StudioChannelState
    let current: () -> Bool

    private struct Action: Identifiable {
        let id = UUID()
        let text: String
        let phrase: StudioCrewPhrase?
    }

    @Environment(\.scenePhase) private var phase
    @State private var expanded = false
    @State private var input = ""
    @State private var items = [StudioCrewPhrase]()
    @State private var confirm: Action?
    @State private var retry: Action?
    @State private var status = ""
    @State private var operation: Task<Void, Never>?
    @State private var generation = UUID()

    private var active: Bool {
        phase == .active && current() && api.current && crew.matches(source) && crew.expiry > Date() &&
            api.session.messagingReader.identity == identity && api.session.account?.id == identity.accountID
    }

    var body: some View {
        DisclosureGroup("本队短句 · TEST 功能测试，待 UI 设计", isExpanded: $expanded) {
            if active {
                VStack(alignment: .leading, spacing: 12) {
                    if !status.isEmpty { Text(status) }
                    if operation != nil { ProgressView() }
                    if let retry {
                        Button(retry.phrase == nil ? "核对并重试原申请" : "核对并重试原发送") { confirm = retry }
                            .accessibilityIdentifier("studio.crew.phrase.retry")
                        Button("放弃重试") { self.retry = nil; status = "" }
                    } else {
                        Button("刷新本人短句与审核结果") { perform(nil) }
                            .accessibilityIdentifier("studio.crew.phrase.refresh")
                        ForEach(items) { item in
                            if item.sendable {
                                Button { confirm = Action(text: item.text, phrase: item) } label: {
                                    Text(verbatim: (item.status == .builtin ? "内置 · " : "已通过 · ") + item.text)
                                }
                            } else {
                                Text(verbatim: (item.status == .pending ? "待审核 · " : "未通过 · ") + item.text)
                            }
                        }
                        TextField("新短句，最多 40 字", text: $input)
                            .autocorrectionDisabled().textInputAutocapitalization(.never)
                            .accessibilityIdentifier("studio.crew.phrase.input")
                        Text("仅限中英文、数字和常用标点。请勿写个人信息、队码或谜底。自由聊天仍需微信身份审核。")
                        Button("申请审核新短句") {
                            guard let text = StudioCrewPhrase.normalized(input) else { return }
                            confirm = Action(text: text, phrase: nil)
                        }
                        .disabled(StudioCrewPhrase.normalized(input) == nil)
                        .accessibilityIdentifier("studio.crew.phrase.suggest")
                    }
                }
                .buttonStyle(.borderless)
                .disabled(operation != nil)
            }
        }
        .privacySensitive()
        .onChange(of: expanded) { _, open in
            if open && retry == nil && items.isEmpty { perform(nil) }
        }
        .onChange(of: active) { _, valid in if !valid { clear() } }
        .onDisappear { clear() }
        .alert(confirm?.phrase == nil ? "提交给 TEST 审核员？" : "发到当前试玩队群聊？",
               isPresented: Binding(get: { active && confirm != nil }, set: { if !$0 { confirm = nil } }),
               presenting: confirm) { action in
            Button(action.phrase == nil ? "确认送审" : "确认发送") { perform(action) }
            Button("取消", role: .cancel) {}
        } message: { action in
            Text(verbatim: action.text + "\n" + (action.phrase == nil
                ? "通过后仍需另行确认发送。" : "本队成员可在现有队聊中阅读。"))
        }
    }

    private func clear() {
        generation = UUID()
        operation?.cancel()
        operation = nil
        expanded = false
        confirm = nil
        retry = nil
        input = ""
        status = ""
        items = []
    }

    private func check(_ stamp: UUID) throws {
        guard !Task.isCancelled, generation == stamp, active else { throw CancellationError() }
    }

    private func verify(_ stamp: UUID, suggestion: String?) async throws {
        try check(stamp)
        let team: StudioCrewState = try await api.crew(.status(crew.teamId))
        try check(stamp)
        if let code = team.code, let suggestion, suggestion.uppercased().contains(code) {
            throw APIError.invalidRequest
        }
        let rows = try await api.session.messagingReader.messagingConversations()
        try check(stamp)
        guard team.confirmed(in: rows, expected: crew) == source else { throw APIError.unauthorized }
        let route = StudioRemoteRoute.state(crew.teamId)
        let latest: StudioChannelState = try await api.send(route)
        try check(stamp)
        guard latest.roomId == room.roomId, latest.mySlot == room.mySlot, latest.follows(room, for: route)
        else { throw APIError.unauthorized }
    }

    private func catalog(_ stamp: UUID) async throws -> StudioCrewPhrase.Catalog {
        let list: StudioCrewPhrase.Catalog = try await api.crewPhrase(.list)
        try check(stamp)
        guard list.valid else { throw APIError.malformedResponse }
        items = list.items
        return list
    }

    private func perform(_ action: Action?) {
        guard operation == nil, active, retry == nil || retry?.id == action?.id else { return }
        let stamp = UUID()
        generation = stamp
        status = ""
        operation = Task {
            defer { if generation == stamp { operation = nil } }
            do {
                try await verify(stamp, suggestion: action?.phrase == nil ? action?.text : nil)
                guard let action else { _ = try await catalog(stamp); return }
                if let phrase = action.phrase {
                    let latest = try await catalog(stamp)
                    guard latest.confirms(phrase),
                          let body = StudioCrewPhraseRoute.Delivery(crew: crew, phrase: phrase, requestId: action.id)
                    else { retry = nil; status = "短句状态已变化，未发送。"; return }
                    try check(stamp)
                    retry = action
                    let ack: StudioCrewPhrase.Receipt = try await api.crewPhrase(.send(body))
                    try check(stamp)
                    guard ack.messageId > 0 else { throw APIError.malformedResponse }
                    retry = nil
                    let page = try? await api.session.messagingReader.messagingMessages(
                        conversationID: crew.conversationId, cursor: 0)
                    try check(stamp)
                    if let page, ack.appears(in: page, conversation: crew.conversationId,
                                             viewer: identity.accountID, phrase: phrase) {
                        status = "已在本队聊天中核对这条消息。"
                    } else {
                        status = "已收到发送回执，暂未从队聊核实，请打开队聊查看。"
                    }
                } else {
                    retry = action
                    let list: StudioCrewPhrase.Catalog = try await api.crewPhrase(.suggest(.init(
                        text: action.text, requestId: action.id)))
                    try check(stamp)
                    guard list.valid, list.items.contains(where: { $0.status != .builtin && $0.text == action.text })
                    else { throw APIError.malformedResponse }
                    retry = nil
                    items = list.items
                    input = ""
                    status = "已收到审核状态。短句未发到队聊。"
                }
            } catch {
                guard generation == stamp, !Task.isCancelled else { return }
                guard active else { clear(); return }
                switch error {
                case APIError.unauthorized, APIError.httpStatus(401), APIError.httpStatus(403), APIError.httpStatus(404),
                     APIError.businessCode(401), APIError.businessCode(403), APIError.businessCode(404):
                    clear()
                case APIError.invalidRequest, APIError.businessCode(400), APIError.businessCode(409), APIError.businessCode(422),
                     APIError.httpStatus(400), APIError.httpStatus(409), APIError.httpStatus(422):
                    retry = nil
                    items = []
                    status = "申请内容、短句状态或队伍不符合要求，请刷新后核对。"
                case APIError.businessCode(429), APIError.httpStatus(429):
                    status = "操作较快，请稍后重试。"
                default:
                    status = retry == nil ? "暂时无法核对本队和短句，请刷新。" : "结果待核实，请先核对队聊或使用原编号重试。"
                }
            }
        }
    }
}
#endif
