#if DEBUG
import SwiftUI

/// Internal TEST controls. Final player UI is a separate design pass.
@MainActor struct StudioChannelPreviewView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let source: TeamChannelReference
    let identity: MessagingReadIdentity
    let teamVisit: String

    @State private var room: StudioChannelState?
    @State private var copies: [StudioArchive.FrozenCopy] = []
    @State private var selection: StudioArchive.FrozenCopy?
    @State private var leader = false
    @State private var message = ""
    @State private var order: [String] = []
    @State private var retry: StudioRemoteRoute?
    @State private var operation: Task<Void, Never>?

    private var current: Bool {
        api.current && session.teamViewIdentity == teamVisit && session.account?.id == identity.accountID &&
            session.messagingReader.isConfigured && session.messagingReader.identity == identity
    }

    var body: some View {
        List {
            if current {
                Section {
                    Button("刷新本队试局") { perform(.state(source.teamID)) }
                        .accessibilityIdentifier("studio.channel.refresh")
                    if operation != nil { ProgressView() }
                    if !message.isEmpty { Text(message) }
                    if let retry {
                        Button("重试上次已确认的提交") { perform(retry) }
                    }
                }
                if let room {
                    Section(room.finished ? "本队已完成" : "第 \(room.scene) 场") {
                        if let feedback = room.feedback, !feedback.isEmpty { Text(feedback) }
                        if !room.finished {
                            play(room).id("\(room.roomId).\(room.scene)")
                        }
                    }
                    StudioSignalsPanel(room: room) { slot, kind in
                        perform(.signal(.init(teamId: source.teamID, roomId: room.roomId,
                                              revision: room.revision, requestId: UUID(),
                                              toSlot: slot, kind: kind)))
                    }
                }
                if leader && retry == nil && room?.finished != false {
                    Section("选择本机冻结版") {
                        if copies.isEmpty { Text("没有可用的冻结版") }
                        ForEach(copies) { copy in
                            Button("\(copy.story.title) · 第 \(copy.version) 版") { selection = copy }
                        }
                    }
                }
            } else { Text("测试会话已失效") }
        }
        .disabled(operation != nil)
        .navigationTitle("TEST 频道试局")
        .alert("上传完整剧本并开局？", isPresented: Binding(
            get: { current && selection != nil }, set: { if !$0 { selection = nil } }
        ), presenting: selection) { copy in
            Button("同意上传并开局") { perform(.start(source.teamID, UUID(), copy.story)) }
            Button("取消", role: .cancel) {}
        } message: { copy in
            Text("《\(copy.story.title)》第 \(copy.version) 版将连同答案和提示上传至 TEST 服务器。队员可查看各自题面和进度。请勿上传个人信息。")
        }
        .onAppear { perform(.state(source.teamID)) }
        .onChange(of: current) { _, valid in
            if !valid { operation?.cancel(); invalidate() }
        }
        .onDisappear { operation?.cancel() }
    }

    @ViewBuilder private func play(_ room: StudioChannelState) -> some View {
        Text(room.prompt ?? "")
        if room.kind == .partners, let clue = room.clue { Text(verbatim: clue) }
        if room.waiting {
            Text("等待持另一份线索的队友作答，完成后请刷新。")
        } else if room.kind == .order {
            Text(order.joined(separator: " → "))
            ForEach(room.options ?? [], id: \.self) { option in
                Button(option) { order.append(option) }.disabled(order.contains(option))
            }
            Button("重新排序") { order = [] }
            Button("提交顺序") { submit(order.joined(separator: "\n"), room) }
                .disabled(order.count != room.options?.count)
        } else if room.kind == .find, let options = room.options {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
                ForEach(options.indices, id: \.self) { index in
                    Button { submit(options[index], room) } label: {
                        Text(verbatim: options[index]).frame(maxWidth: .infinity, minHeight: 58)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("studio.channel.card.\(index)")
                }
            }
        } else if let site = room.site {
            StudioChannelSite(landmark: site.landmark, evidence: site.evidence) { submit($0, room) }
        } else if let scene = room.interaction {
            VStack(alignment: .leading, spacing: 12) {
                StudioFieldView(scene: scene) { submit("field:" + scene.items, room) }
            }.buttonStyle(.borderless)
        } else if room.kind == .shake || room.kind == .scratch {
            StudioChannelGesture(room: room) { submit($0, room) }
        } else {
            ForEach(room.options ?? [], id: \.self) { option in
                Button(option) { submit(option, room) }
            }
        }
    }

    private func submit(_ value: String, _ target: StudioChannelState) {
        guard room?.roomId == target.roomId, room?.revision == target.revision,
              !target.finished, !target.waiting else { return }
        perform(.answer(.init(teamId: source.teamID, roomId: target.roomId, revision: target.revision,
                              requestId: UUID(), answer: value)))
    }

    private func perform(_ route: StudioRemoteRoute) {
        guard operation == nil, current else { return }
        message = ""
        retry = nil
        let previous = room
        operation = Task {
            defer { operation = nil }
            // A conversation is only a navigation reference. Check both the real conversation
            // and the member projection again before any upload or answer.
            guard let rows = try? await session.messagingReader.messagingConversations(),
                  TeamChannelReference.lookup(source.conversationID, in: rows) == source,
                  current, !Task.isCancelled else { invalidate(); return }
            let team = session.makeTeamCoordinator()
            await team.loadDetail(.id(source.teamID), requireMembership: true)
            guard current, !Task.isCancelled, team.pending == nil, team.readFailure == nil,
                  let detail = team.detail, detail.team.id == source.teamID, detail.joined == true,
                  detail.members.filter({ $0.identified && $0.id == identity.accountID }).count == 1
            else { invalidate(); return }
            leader = detail.leader == true &&
                (detail.team.leaderMemberID == nil || detail.team.leaderMemberID == identity.accountID)
            if case .start = route, !leader { invalidate(); return }
            do {
                let updated: StudioChannelState = try await api.send(route)
                guard current, !Task.isCancelled else { invalidate(); return }
                guard updated.follows(previous, for: route) else { throw APIError.malformedResponse }
                room = updated
                if case .signal = route, previous?.revision == updated.revision {
                    message = "互动已送达"
                } else { order = [] }
            } catch APIError.businessCode(429), APIError.httpStatus(429) {
                message = "发送太频繁或已达本局上限，请稍后再试"
            } catch APIError.businessCode(422) {
                message = "请再核对一下线索"
            } catch APIError.businessCode(404) {
                room = nil
                message = "暂无可进入的试局"
            } catch APIError.businessCode(409) {
                room = nil
                leader = false
                message = "请刷新试局并确认合作队员已加入"
            } catch APIError.businessCode(400) {
                message = "请先检查剧本或提交内容"
            } catch {
                guard current, !Task.isCancelled else { return }
                room = nil
                leader = false
                if case .state = route {
                    message = "读取失败，请刷新"
                } else {
                    // Lost acknowledgement: retry the identical UUID and revision, never
                    // manufacture a fresh answer or start a second room automatically.
                    retry = route
                    message = "未能确认提交结果，请刷新或重试"
                }
            }
            guard current, !Task.isCancelled else { invalidate(); return }
            if leader && room?.finished != false {
                do { copies = try StudioArchive.frozenCopies() }
                catch { copies = []; message = "无法读取本机冻结版" }
            } else {
                copies = []
            }
        }
    }

    private func invalidate() {
        selection = nil
        room = nil
        copies = []
        order = []
        retry = nil
        leader = false
        message = "无法确认当前队伍成员身份"
    }
}

@MainActor private struct StudioChannelSite: View {
    let landmark: String
    let evidence: String
    let submit: (String) -> Void
    @State private var route: StudioSitePuzzle.Route?
    @State private var entry = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: landmark).font(.headline)
            HStack {
                if StudioSitePuzzle.allowsVisit(landmark) {
                    Button("现场观察") { select(.field) }
                }
                Button("闭场或室内查档") { select(.archive) }
            }.buttonStyle(.bordered)
            if let route {
                if route == .field {
                    Text("确认开放情况，在安全的公共区域停稳后观察。看不清可切换查档。")
                    StudioSiteSearch(landmark: landmark).buttonStyle(.borderless)
                } else {
                    Text(verbatim: evidence).accessibilityIdentifier("studio.channel.evidence")
                }
                TextField("输入答案", text: $entry).textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .accessibilityIdentifier("studio.channel.siteAnswer")
                Button("提交答案") { submit(entry) }
                    .buttonStyle(.borderedProminent)
                    .disabled(entry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func select(_ choice: StudioSitePuzzle.Route) {
        guard route != choice else { return }
        entry = ""
        route = choice
    }
}

@MainActor private struct StudioChannelGesture: View {
    let room: StudioChannelState
    let submit: (String) -> Void
    @State private var revealed = false
    @State private var pulses = 0
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        if room.kind == .scratch {
            CYScratchCard(coverLabel: "线索", onReveal: { _ in revealed = true }) {
                Text(verbatim: room.clue ?? "").font(.headline)
            }.buttonStyle(.borderless)
            if revealed || reduced {
                Button("已读线索") { submit("reveal:scratch") }.buttonStyle(.bordered)
            }
        } else {
            Button("点按或轻摇  \(pulses) / 3") { pulse() }
                .buttonStyle(.borderedProminent)
                .cyOnShake(enabled: enabled && !reduced) { pulse() }
        }
    }

    private func pulse() {
        pulses += 1
        if pulses == 3 { pulses = 0; submit("continue") }
    }
}

/// P2 本局队友互动。仅供 TEST 试局使用，正式 UI 待设计。
@MainActor private struct StudioSignalsPanel: View {
    let room: StudioChannelState
    let send: (Int, String) -> Void

    private enum SignalKind: String, CaseIterable {
        case thanks
        case help
        case hint
        case ready

        var title: String {
            switch self {
            case .thanks: return "送感谢星"
            case .help: return "求助"
            case .hint: return "请提示"
            case .ready: return "准备好"
            }
        }
    }

    private var availableKinds: [SignalKind] {
        room.finished ? [.thanks] : SignalKind.allCases
    }

    private var recipients: [StudioChannelState.Peer] {
        guard let mine = room.mySlot else { return [] }
        return (room.peers ?? [])
            .filter { $0.slot != mine }
            .sorted { $0.slot < $1.slot }
    }

    private var visibleSignals: [StudioChannelState.Interaction] {
        guard let mine = room.mySlot else { return [] }
        return (room.signals ?? []).filter {
            $0.fromSlot == mine || $0.toSlot == mine
        }
    }

    var body: some View {
        if let mine = room.mySlot {
            Section {
                Text(verbatim: "我的席位 \(mine) 号")

                if recipients.isEmpty {
                    Text(verbatim: "暂无可互动的队友")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(recipients, id: \.slot) { peer in
                        Menu {
                            ForEach(availableKinds, id: \.rawValue) { kind in
                                Button {
                                    guard peer.slot != mine,
                                          !room.finished || kind == .thanks
                                    else { return }
                                    send(peer.slot, kind.rawValue)
                                } label: {
                                    Text(verbatim: kind.title)
                                }
                                .accessibilityIdentifier(
                                    "studio.channel.signal.\(peer.slot).\(kind.rawValue)"
                                )
                            }
                        } label: {
                            HStack {
                                Text(verbatim: "\(peer.slot) 号席位 · \(peer.role) 角")
                                Spacer()
                                Text(verbatim: room.finished ? "送感谢星" : "发送互动")
                                Image(systemName: "chevron.down")
                                    .font(.caption)
                            }
                        }
                        .accessibilityIdentifier(
                            "studio.channel.signal.menu.\(peer.slot)"
                        )
                    }
                }
            } header: {
                Text(verbatim: "本局队友互动")
            } footer: {
                Text(verbatim: room.finished
                     ? "本局已结束，仅可向队友送感谢星。"
                     : "选择队友发送互动。求助和请提示仅表达请求，不会代替队友作答。")
            }

            Section {
                if visibleSignals.isEmpty {
                    Text(verbatim: "暂无收发记录")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(visibleSignals, id: \.id) { signal in
                        let outgoing = signal.fromSlot == mine
                        let otherSlot = outgoing ? signal.toSlot : signal.fromSlot
                        let title = SignalKind(rawValue: signal.kind)?.title ?? "互动"

                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: outgoing
                                 ? "我 → \(otherSlot) 号席位 · \(title)"
                                 : "\(otherSlot) 号席位 → 我 · \(title)")
                            Text(verbatim: signal.scene == 0 ? "结束后" : "第 \(signal.scene) 场")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier(
                            "studio.channel.signal.record.\(signal.id.uuidString)"
                        )
                    }
                }
            } header: {
                Text(verbatim: "我的互动记录")
            } footer: {
                Text(verbatim: "仅显示本局与我有关的最近 24 条互动。感谢星不能消费或兑换。")
            }
        }
    }
}
#endif
