#if DEBUG
import SwiftUI
import CheinDesign

@MainActor struct StudioChannelEntryView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let source: TeamChannelReference
    let identity: MessagingReadIdentity
    let teamVisit: String

    private enum Destination {
        case checking, failed
        case preview(StudioCrewState.Binding?)
    }

    @Environment(\.scenePhase) private var phase
    @State private var destination: Destination = .checking
    @State private var generation = UUID()

    private var current: Bool {
        session === api.session && api.current && session.teamViewIdentity == teamVisit &&
            identity.accountID > 0 && session.account?.id == identity.accountID &&
            session.messagingReader.isConfigured && session.messagingReader.identity == identity
    }

    var body: some View {
        Group {
            if current {
                switch destination {
                case .checking:
                    ProgressView("正在核对队伍…")
                        .task(id: phase) { await resolve() }
                        .onDisappear { generation = UUID() }
                case .failed:
                    VStack(spacing: 16) {
                        Text("暂时无法核对队伍，请重试。")
                        Button("重试") { destination = .checking }
                            .accessibilityIdentifier("studio.channel.entry.retry")
                    }
                case .preview(let crew):
                    StudioChannelPreviewView(session: session, api: api, source: source,
                                             identity: identity, teamVisit: teamVisit, crew: crew)
                }
            } else {
                ContentUnavailableView("队伍信息已变化", systemImage: "person.2")
            }
        }
        .onChange(of: current) {
            if !current { destination = .failed }
        }
    }

    private func resolve() async {
        guard phase == .active, current, !Task.isCancelled else { return }
        let stamp = UUID()
        generation = stamp
        func canFinish() -> Bool {
            !Task.isCancelled && current && phase == .active && generation == stamp
        }
        do {
            let crew = try await StudioCrewState.channelBinding(
                for: source,
                status: { try await api.crew(.status($0)) },
                conversations: { try await session.messagingReader.messagingConversations() },
                isCurrent: { canFinish() }
            )
            guard canFinish() else { return }
            destination = .preview(crew)
        } catch {
            if canFinish() { destination = .failed }
        }
    }
}

/// The signed-in member can recover only their own TEST crew. There are no local team or code defaults.
@MainActor struct StudioCrewView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let identity: MessagingReadIdentity
    let teamVisit: String
    @Environment(\.scenePhase) private var phase
    @State private var active = false
    @State private var empty = false
    @State private var ready: Ready?
    @State private var code: String?
    @State private var input = ""
    @State private var message = ""
    @State private var confirming = false
    @State private var retryCreation: UUID?
    @State private var leaving: StudioCrewState.Binding?
    @State private var task: Task<Void, Never>?
    @State private var generation = UUID()

    private struct Ready {
        let binding: StudioCrewState.Binding
        let source: TeamChannelReference? // nil allows only an explicitly confirmed exit.
        let count: Int
    }

    private var current: Bool {
        session === api.session && api.current && session.teamViewIdentity == teamVisit &&
            identity.accountID > 0 && session.account?.id == identity.accountID &&
            session.messagingReader.isConfigured && session.messagingReader.identity == identity
    }

    var body: some View {
        Form {
            if current {
                Section {
                    Button("恢复或刷新我的测试队") { perform(.status(0)) }
                        .accessibilityIdentifier("studio.crew.refresh")
                    if task != nil { ProgressView() }
                    if !message.isEmpty { Text(verbatim: message) }
                } header: { Text("免费组队 · TEST 功能测试") }
                footer: { Text("每人同时可加入一支测试队，最多 4 人，创建后两小时到期。不占用付费场次名额。") }
                if let ready { details(ready) }
                else if empty {
                    Section {
                        Button(retryCreation == nil ? "创建免费测试队" : "用原请求重试创建") {
                            perform(.create(retryCreation ?? UUID()))
                        }.accessibilityIdentifier("studio.crew.create")
                    }
                    Section("加入已有测试队") {
                        SecureField("队长提供的 10 位短码", text: $input)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("studio.crew.code")
                        Button("凭短码加入") {
                            guard let code = StudioCrewRoute.normalized(input) else { return }
                            perform(.join(code))
                        }
                        .disabled(StudioCrewRoute.normalized(input) == nil)
                        .accessibilityIdentifier("studio.crew.join")
                    }
                }
            } else { Text("登录会话已变化，请重新打开。") }
        }.cheinListSkin()
        .privacySensitive()
        .opacity(phase == .active ? 1 : 0)
        .disabled(task != nil)
        .navigationTitle("工作室测试队")
        .onAppear { active = true; perform(.status(0)) }
        .onDisappear { active = false; cancel() }
        .onChange(of: phase) { _, phase in
            guard active else { return }
            if phase == .active { perform(.status(0)) }
            else { cancel(); ready = nil; empty = false }
        }
        .onChange(of: current) { _, value in
            if !value {
                cancel()
                ready = nil
                empty = false
                leaving = nil
                retryCreation = nil
            }
        }
        .task(id: code != nil) {
            guard code != nil else { return }
            do { try await Task.sleep(for: .seconds(30)) } catch { return }
            if !Task.isCancelled { code = nil }
        }
        .task(id: ready?.binding.expiresAt) {
            guard let binding = ready?.binding else { return }
            let delay = binding.expiry.timeIntervalSinceNow
            if delay > 0 {
                do { try await Task.sleep(for: .seconds(min(delay, 7_260))) } catch { return }
            }
            guard !Task.isCancelled, active, ready?.binding == binding else { return }
            code = nil
            ready = nil
            message = "测试队已到期，请刷新核对。"
        }
        .confirmationDialog(ready?.binding.leader == true ? "解散全队并关闭测试频道？" : "退出后不能凭原短码重新加入该队。",
                            isPresented: $confirming, titleVisibility: .visible, presenting: ready) { selected in
            Button(selected.binding.leader ? "确认解散全队" : "确认退出", role: .destructive) {
                guard ready?.binding == selected.binding, ready?.source == selected.source else { return }
                perform(.leave(selected.binding.teamId))
            }
            Button("取消", role: .cancel) {}
        }
    }

    @ViewBuilder private func details(_ ready: Ready) -> some View {
        Section(ready.binding.leader ? "我创建的测试队" : "我加入的测试队") {
            LabeledContent("队员", value: "\(ready.count) / 4")
            LabeledContent("到期", value: ready.binding.expiry.formatted(date: .abbreviated, time: .shortened))
            if ready.source != nil && ready.binding.leader {
                if let code {
                    Text(verbatim: code).font(.title3.monospaced()).textSelection(.disabled)
                        .accessibilityIdentifier("studio.crew.privateCode")
                    Button("隐藏短码") { self.code = nil }
                } else {
                    Button("查看私密短码") { perform(.status(ready.binding.teamId), reveal: true) }
                        .accessibilityIdentifier("studio.crew.showCode")
                }
            }
            if let source = ready.source {
                NavigationLink {
                    StudioChannelPreviewView(session: session, api: api, source: source, identity: identity,
                                             teamVisit: teamVisit, crew: ready.binding)
                } label: { Text("进入本队 TEST 频道试局") }
                .accessibilityIdentifier("studio.crew.open")
            } else {
                Text("队聊未出现在消息列表中。已核对你仍在本队。")
                    .accessibilityIdentifier("studio.crew.exitOnly")
            }
            Button(ready.binding.leader ? "解散测试队" : "退出测试队", role: .destructive) {
                confirming = true
            }.accessibilityIdentifier("studio.crew.leave")
        }
    }

    private func cancel() {
        generation = UUID()
        task?.cancel()
        task = nil
        code = nil
        input = ""
        confirming = false
    }

    private func check(_ stamp: UUID) throws {
        guard active, current, phase == .active, !Task.isCancelled, generation == stamp else { throw CancellationError() }
    }

    private func status(_ team: Int, _ stamp: UUID) async throws -> StudioCrewState? {
        try check(stamp)
        do {
            let result: StudioCrewState = try await api.crew(.status(team))
            try check(stamp)
            guard result.valid(for: team) else { throw APIError.malformedResponse }
            return result
        } catch APIError.businessCode(404) {
            try check(stamp)
            return nil
        }
    }

    private func verified(_ result: StudioCrewState, _ expected: StudioCrewState.Binding?, _ stamp: UUID) async throws -> Ready {
        try check(stamp)
        let rows = try await session.messagingReader.messagingConversations()
        try check(stamp)
        if let reference = result.confirmed(in: rows, expected: expected) {
            return Ready(binding: result.binding, source: reference, count: result.count)
        }
        guard expected == nil || expected == result.binding, result.binding.absent(from: rows),
              let second = try await status(result.teamId, stamp),
              second.permitsExitOnly(after: result, in: rows) else { throw APIError.malformedResponse }
        return Ready(binding: second.binding, source: nil, count: second.count)
    }

    private func perform(_ route: StudioCrewRoute, reveal: Bool = false) {
        guard active, current, phase == .active, task == nil else { return }
        let previous = ready?.binding
        let previousSource = ready?.source
        let stamp = UUID()
        generation = stamp
        input = ""
        code = nil
        empty = false
        ready = nil
        message = ""
        task = Task { @MainActor in
            defer { if stamp == generation { task = nil } }
            var target = 0
            var expected: StudioCrewState.Binding?
            var acknowledgedLeave = false
            do {
                try check(stamp)
                switch route {
                case .status(let id):
                    target = id
                    if id != 0 { expected = previous }
                case .leave(let id):
                    guard let previous, previous.teamId == id,
                          let fresh = try await status(id, stamp) else { throw APIError.malformedResponse }
                    let checked = try await verified(fresh, previous, stamp)
                    guard checked.source == previousSource else { throw APIError.malformedResponse }
                    try check(stamp)
                    leaving = previous
                    let result: StudioCrewRoute.Left? = try? await api.crew(route)
                    acknowledgedLeave = result?.left == true
                case .create, .join:
                    if case .create(let id) = route { retryCreation = id }
                    do {
                        let ack: StudioCrewState = try await api.crew(route)
                        try check(stamp)
                        guard ack.valid(for: 0) else { throw APIError.malformedResponse }
                        if case .create = route, !ack.leader { throw APIError.malformedResponse }
                        target = ack.teamId
                        expected = ack.binding
                    } catch {
                        try check(stamp)
                        switch error {
                        case APIError.businessCode(400), APIError.businessCode(404), APIError.businessCode(409):
                            retryCreation = nil
                            message = "队伍或短码不可用、已满或已加入其他队。已重新查询本人队伍。"
                        default:
                            message = "操作回执未确认，请以重新读取的队伍为准。"
                        }
                    }
                }

                // A network error never signals departure. Require both a business absence and loss of the exact IM row.
                if let pending = leaving {
                    if let stillJoined = try await status(pending.teamId, stamp) {
                        let confirmed = try await verified(stillJoined, pending, stamp)
                        try check(stamp)
                        ready = confirmed
                        leaving = nil
                        message = "回读显示仍在队中，未确认离队。"
                        return
                    }
                    let rows = try await session.messagingReader.messagingConversations()
                    try check(stamp)
                    guard pending.absent(from: rows) else { throw APIError.malformedResponse }
                    leaving = nil
                    message = acknowledgedLeave ? "已核对离队和频道状态。" : "原测试队及其频道已不可用。"
                }

                let result = try await status(target, stamp)
                try check(stamp)
                guard let result else {
                    if target > 0 {
                        message = "未查到刚才的队伍，请重新恢复当前测试队。"
                    } else { empty = true }
                    return
                }
                let confirmed = try await verified(result, expected, stamp)
                try check(stamp)
                ready = confirmed
                retryCreation = nil
                if reveal, confirmed.source != nil, previous == result.binding { code = result.code }
            } catch {
                guard generation == stamp, !Task.isCancelled else { return }
                ready = nil
                code = nil
                message = "尚未确认本人的队伍和频道状态。请联网后刷新，不会自动重发操作。"
            }
        }
    }
}
#endif
