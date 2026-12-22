#if DEBUG
import SwiftUI
import CheinDesign

/// Local reading exercises. Never use a teammate's clue, an answer, or a location.
struct StudioMemoryPerspective: Equatable {
    let question: String
    let actions: [String]
    let replies: [String]

    static func offer(_ memory: StudioPersonalMemory, game: StudioStory.Game?, field: String?,
                      finished: Bool, now: Date = Date()) -> Self? {
        guard !finished, let expiry = memory.expiresAt, Double(expiry) > now.timeIntervalSince1970 * 1000,
              memory.effects.count == 1, let effect = memory.effects.first, memory.facts.contains(effect)
        else { return nil }
        switch (game, effect) {
        case (.partners, .coop):
            return .init(question: "上次队伍完成过合作题。试着对读这一场，先把自己的线索读一遍。哪部分更值得核对？",
                         actions: ["说清已知的事", "找出缺的一环"],
                         replies: ["换成记录员的口吻，只复述一句能确认的事实。再听搭档怎么读，留意两句话是否指向同一件事。",
                                   "试当采访者，把缺口改写成一个问题。等搭档说完再判断，别替对方补上细节。"])
        case (.fork, .fork):
            return .init(question: "上次队伍走过分岔。先别选路，换一个人的眼光看这两个选项。",
                         actions: ["我是等候的人", "我是赶路的人"],
                         replies: ["想象自己留在原处。两条路分别会让你等来什么消息？想好后再回主线选路。",
                                   "想象只能带走一件东西。沿两条路各走一步，哪一件最舍不得放下？回主线再决定。"])
        case (.field, .archive) where field == "site":
            return .init(question: "上次队伍完成过地点题。试当档案员，留在原处读本场档案，想先查哪条线？",
                         actions: ["倒着读时间线", "追问记录来源"],
                         replies: ["从末句往前找时间词。能分清哪件事先发生吗？没有时间标记的地方先留空。",
                                   "挑一句描述，找出是谁留下的。区分亲眼所见和转述，没写来源就标作未知。"])
        default: return nil
        }
    }
}

struct StudioPersonalMemoryPanelState {
    enum Action: Equatable { case read, remember, clear }
    enum Notice: Equatable { case saved, cleared, unconfirmed, failed }
    struct Request {
        let id = UUID()
        let action: Action
        let previous: UUID?
        let expected: [StudioMemoryFact]
    }

    var request: Request?
    var value: StudioPersonalMemory?
    var notice: Notice?
    var consent = false
    var confirmation: UUID?
    var choice: Int?

    var expanded: Bool { request != nil || value != nil || notice != nil }

    func live(at now: Date) -> StudioPersonalMemory? {
        guard let value else { return nil }
        if let expiry = value.expiresAt {
            return Double(expiry) > now.timeIntervalSince1970 * 1000 ? value : nil
        }
        return value.facts.isEmpty ? value : nil
    }

    mutating func begin(_ action: Action, finished: Bool, clearing: UUID? = nil, now: Date = Date()) {
        guard request == nil else { return }
        let prior = live(at: now)
        switch action {
        case .read: break
        case .remember:
            guard consent, finished, prior?.available.isEmpty == false else { return }
        case .clear:
            guard let clearing, prior?.version == clearing, prior?.facts.isEmpty == false else { return }
        }
        self = Self()
        request = Request(action: action, previous: prior?.version,
                          expected: action == .remember ? prior?.available ?? [] : [])
    }

    mutating func finish(_ id: UUID, receipt: StudioPersonalMemory?, read: StudioPersonalMemory?,
                         now: Date = Date()) {
        guard let pending = request, pending.id == id else { return }
        request = nil
        value = read
        guard let latest = live(at: now) else {
            value = nil
            notice = pending.action == .read ? .failed : .unconfirmed
            return
        }
        guard pending.action != .read else { return }
        guard let receipt, receipt.version != pending.previous, latest.version == receipt.version,
              receipt.facts == pending.expected, latest.facts == receipt.facts,
              latest.expiresAt == receipt.expiresAt else {
            notice = .unconfirmed
            return
        }
        notice = pending.action == .remember ? .saved : .cleared
    }
}

@MainActor struct StudioPersonalMemoryPanel: View {
    let api: StudioRemoteAPI
    let team: Int?
    let room: StudioChannelState?
    let current: () -> Bool
    @ObservedObject private var session: AppSession
    @Environment(\.scenePhase) private var phase
    @State private var state = StudioPersonalMemoryPanelState()
    @State private var viewer: Scope?

    private struct Scope: Equatable {
        let session: ObjectIdentifier
        let user: Int
        let revision: UInt64
        let team: Int?
        let roomID: UUID?
        let turn, scene: Int?
    }

    init(api: StudioRemoteAPI, team: Int?, room: StudioChannelState?, current: @escaping () -> Bool) {
        self.api = api
        self.team = team
        self.room = room
        self.current = current
        self.session = api.session
    }

    private var scope: Scope? {
        guard phase == .active, current(), api.current, session === api.session,
              let user = session.account?.id, user > 0 else { return nil }
        if team != nil || room != nil {
            guard let team, team > 0, let room, room.publication != nil, room.valid else { return nil }
        }
        return Scope(session: ObjectIdentifier(session), user: user, revision: api.revision, team: team,
                     roomID: room?.roomId, turn: room?.revision, scene: room?.scene)
    }

    private var active: Bool { viewer != nil && viewer == scope }

    private func close() {
        state = .init()
        viewer = nil
    }

    var body: some View {
        DisclosureGroup("我的私密记忆 · 功能测试 · 待 UI 设计", isExpanded: Binding(
            get: { active && state.expanded },
            set: { open in
                if open, let scope {
                    viewer = scope
                    state.begin(.read, finished: false)
                } else { close() }
            }
        )) {
            if active && state.expanded {
                VStack(alignment: .leading, spacing: 12) {
                    if state.request != nil { ProgressView() }
                    switch state.notice {
                    case .saved: Text("已回读确认，记忆已保存。")
                    case .cleared: Text("已回读确认，记忆已清除。")
                    case .failed: Text("暂时无法读取，请刷新。")
                    case .unconfirmed: Text("未能确认操作结果，请先刷新核对。")
                    case nil: EmptyView()
                    }
                    if let value = state.live(at: Date()) { details(value) }
                    if state.request == nil {
                        Button("刷新本人记忆") { state.begin(.read, finished: false) }
                    }
                }
                .buttonStyle(.borderless)
            }
        }
        .accessibilityIdentifier("studio.memory")
        .privacySensitive()
        .onChange(of: scope) { _, next in if viewer != next { close() } }
        .onDisappear { close() }
        .task(id: state.request?.id) {
            if let request = state.request { await perform(request) }
        }
        .task(id: state.value?.version) {
            guard let value = state.value, let expiry = value.expiresAt else { return }
            while !Task.isCancelled, state.value?.version == value.version {
                let remaining = Double(expiry) / 1000 - Date().timeIntervalSince1970
                guard remaining > 0 else { close(); return }
                do { try await Task.sleep(for: .seconds(min(remaining, 60))) }
                catch { return }
            }
        }
        .alert("清除我的私密记忆？", isPresented: Binding(
            get: { active && state.confirmation != nil }, set: { if !$0 { state.confirmation = nil } }
        ), presenting: state.confirmation) { version in
            Button("确认清除", role: .destructive) { state.begin(.clear, finished: false, clearing: version) }
            Button("取消", role: .cancel) {}
        }
    }

    @ViewBuilder private func details(_ value: StudioPersonalMemory) -> some View {
        Text("只记队伍达成的类别，不代表你到访过或作过哪种选择。仅本人可见，不发给队伍或 AI，不影响主线。")
            .font(.footnote)
        if let expiry = value.expiresAt {
            Text("我的记忆").font(.headline)
            summary(value.facts)
            LabeledContent("到期时间", value: Date(timeIntervalSince1970: Double(expiry) / 1000).formatted())
            Button("清除本人记忆", role: .destructive) { state.confirmation = value.version }
                .accessibilityIdentifier("studio.memory.clear")
        } else {
            Text("暂无已保存的记忆。")
        }
        if let room, room.finished && !value.available.isEmpty {
            Text("本局可保存的类别").font(.headline)
            summary(value.available)
            Toggle("我同意覆盖本人原有记忆，保存 24 小时", isOn: $state.consent).toggleStyle(.chein)
                .accessibilityIdentifier("studio.memory.consent")
            Button("保存本局记忆") { state.begin(.remember, finished: room.finished) }
                .accessibilityIdentifier("studio.memory.save")
                .disabled(!state.consent)
        } else if let room, let aside = StudioMemoryPerspective.offer(
            value, game: room.kind, field: room.field, finished: room.finished
        ) {
            Text(LocalizedStringKey(aside.question))
            ForEach(aside.actions.indices, id: \.self) { index in
                Button(LocalizedStringKey(aside.actions[index])) { state.choice = index }
                    .accessibilityIdentifier("studio.memory.perspective.\(index)")
            }
            if let choice = state.choice, aside.replies.indices.contains(choice) {
                Text(LocalizedStringKey(aside.replies[choice]))
            }
        }
    }

    @ViewBuilder private func summary(_ facts: [StudioMemoryFact]) -> some View {
        if facts.contains(.coop) { Text("队伍完成合作题") }
        if facts.contains(.fork) { Text("队伍完成分支选择") }
        if facts.contains(.archive) { Text("队伍完成地点题") }
    }

    private func accepts(_ request: StudioPersonalMemoryPanelState.Request) -> Bool {
        active && !Task.isCancelled && state.request?.id == request.id
    }

    private func perform(_ request: StudioPersonalMemoryPanelState.Request) async {
        guard accepts(request) else { return }
        let read: StudioMemoryRoute
        if let team, let room { read = .read(team: team, room: room) }
        else { read = .manage }
        var receipt: StudioPersonalMemory?
        switch request.action {
        case .read: break
        case .remember:
            guard let team, let room, room.finished, let version = request.previous else { return }
            receipt = try? await api.personalMemory(.remember(team: team, room: room,
                                                              expectedVersion: version, consent: true))
        case .clear:
            guard let version = request.previous else { return }
            receipt = try? await api.personalMemory(.clear(expectedVersion: version))
        }
        // A lost acknowledgement can mean the write succeeded. Never retry a write automatically.
        guard accepts(request) else { return }
        let latest = try? await api.personalMemory(read)
        guard accepts(request) else { return }
        state.finish(request.id, receipt: receipt, read: latest)
    }
}
#endif
