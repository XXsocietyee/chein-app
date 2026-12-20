#if DEBUG
import SwiftUI

/// Internal TEST controls. Final player UI is a separate design pass.
@MainActor struct StudioChannelPreviewView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let source: TeamChannelReference
    let identity: MessagingReadIdentity
    let teamVisit: String

    @Environment(\.scenePhase) private var scenePhase
    @State private var generation = UUID()
    @State private var cooldown: Task<Void, Never>?
    @State private var siteRoute: StudioSitePuzzle.Route?
    @State private var room: StudioChannelState?
    @State private var reports: [UUID: StudioSignalReceipt] = [:]
    @State private var copies: [StudioArchive.FrozenCopy] = []
    @State private var selection: StudioArchive.FrozenCopy?
    @State private var invitation = ""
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
                        Button("重试上次请求") { perform(retry) }
                    }
                }
                if let room {
                    Section(room.finished ? "本队已完成" : "第 \(room.scene) 场") {
                        if room.releaseId != nil {
                            Text(room.stationPack == nil ? "TEST 未启用签包" : "TEST 当前场景签名已核对")
                        }
                        if let feedback = room.feedback, !feedback.isEmpty { Text(feedback) }
                        if !room.finished {
                            play(room).id("\(room.roomId).\(room.scene)")
                        }
                    }
                    StudioSignalsPanel(room: room, coolingDown: cooldown != nil, reports: reports) { slot, kind in
                        guard self.room?.roomId == room.roomId, self.room?.revision == room.revision,
                              self.room?.peers?.contains(where: { $0.slot == slot }) == true,
                              self.room?.remainingSignals != 0, cooldown == nil else { return }
                        perform(.signal(.init(teamId: source.teamID, roomId: room.roomId,
                                              revision: room.revision, requestId: UUID(),
                                              toSlot: slot, kind: kind)))
                    } mute: { slot, muted in
                        guard let revision = room.muteRevision, let latest = self.room,
                              latest.roomId == room.roomId, latest.muteRevision == revision,
                              latest.peers?.contains(where: { $0.slot == slot }) == true,
                              latest.mutedSlots?.contains(slot) == !muted else { return }
                        perform(.mute(.init(teamId: source.teamID, roomId: room.roomId, slot: slot, muted: muted,
                                            expectedRevision: revision, requestId: UUID())))
                    } report: { signal, reason in
                        guard let latest = self.room, latest.roomId == room.roomId, latest.received(signal) else { return }
                        if let reason {
                            perform(.report(.init(teamId: source.teamID, roomId: room.roomId, signalId: signal,
                                                  reason: reason, requestId: UUID())))
                        } else {
                            perform(.signalReport(source.teamID, room.roomId, signal))
                        }
                    }
                    .id(room.roomId)
                }
                if leader && retry == nil && room?.finished != false {
                    Section("已审核版本 · TEST 邀请") {
                        TextField("本版或项目默认邀请码", text: $invitation)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("studio.channel.invitation")
                        if case .project? = invitedVersion {
                            Text("默认码按开局时作者指定的版本进入。开局后锁定本队版本。")
                        } else if !invitation.isEmpty && invitedVersion == nil {
                            Text("请粘贴完整邀请码，保留默认码前缀。")
                        }
                        Button("用邀请码为本队开局") {
                            guard let code = invitedVersion else { return }
                            perform(code.launch(teamId: source.teamID))
                        }
                        .disabled(invitedVersion == nil)
                        .accessibilityIdentifier("studio.channel.launch")
                    }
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
        .privacySensitive()
        .opacity(scenePhase == .active ? 1 : 0)
        .task(id: scenePhase) {
            guard scenePhase == .active, current else { return }
            if room == nil && retry == nil && selection == nil { perform(.state(source.teamID)) }
            // During a shared puzzle a teammate can leave without changing the answer revision.
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                guard current, !Task.isCancelled else { return }
                guard operation == nil, let previous = room,
                      previous.kind == .partners || siteRoute == .field else { continue }
                await reread(previous: previous, generation: generation, note: nil)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { invalidate() }
        }
        .onChange(of: current) { _, valid in
            if !valid { invalidate() }
        }
        .onDisappear { invalidate() }
    }

    @ViewBuilder private func play(_ room: StudioChannelState) -> some View {
        Text(room.prompt ?? "")
        if room.kind == .partners, let clue = room.clue { Text(verbatim: clue) }
        if room.waiting {
            Text("正在等待另一角色作答。")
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
            StudioChannelSite(landmark: site.landmark, evidence: site.evidence, visit: room.visit, route: $siteRoute,
                              verifyVisit: { verifyVisit(room, then: $0) }) { submit($0, room) }
                .id(site.landmark)
        } else if let scene = room.interaction {
            VStack(alignment: .leading, spacing: 12) {
                StudioFieldView(scene: scene) { submit("field:" + scene.items, room) }
            }.buttonStyle(.borderless)
        } else if room.kind == .shake || room.kind == .scratch {
            StudioChannelGesture(room: room) { submit($0, room) }
        } else {
            if room.kind == .fork, room.clue == StudioStory.Scene.directedFork,
               let options = room.options, options.count == 2 {
                StudioDirectionView(person: options[0], evidence: options[1], recommending: true)
                    .buttonStyle(.borderless)
            }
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

    private var invitedVersion: StudioReleaseInvitation? { StudioReleaseInvitation(invitation) }

    private func perform(_ route: StudioRemoteRoute) {
        guard operation == nil, current, scenePhase == .active else { return }
        generation = UUID()
        message = ""
        retry = nil
        let previous = room
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            // A conversation is only a navigation reference. Check both the real conversation
            // and the member projection again before any upload or answer.
            let conversations = try? await session.messagingReader.messagingConversations()
            guard !Task.isCancelled else { return }
            guard current, let rows = conversations,
                  TeamChannelReference.lookup(source.conversationID, in: rows) == source
            else { invalidate(); return }
            let team = session.makeTeamCoordinator()
            await team.loadDetail(.id(source.teamID), requireMembership: true)
            guard !Task.isCancelled else { return }
            guard current, team.pending == nil, team.readFailure == nil,
                  let detail = team.detail, detail.team.id == source.teamID, detail.joined == true,
                  detail.members.filter({ $0.identified && $0.id == identity.accountID }).count == 1
            else { invalidate(); return }
            leader = detail.leader == true &&
                (detail.team.leaderMemberID == nil || detail.team.leaderMemberID == identity.accountID)
            let invited: Bool
            switch route {
            case .launch, .launchDefault: invited = true
            default: invited = false
            }
            if !leader {
                if invited { invalidate(); return }
                if case .start = route { invalidate(); return }
            }
            var retryRoute = route
            do {
                if let target = route.reportTarget {
                    guard target.teamId == source.teamID, previous?.roomId == target.roomId,
                          previous?.received(target.signalId) == true else { return }
                    var prior = reports[target.signalId]
                    if case .report = route {
                        let ack: StudioSignalReceipt = try await api.send(route)
                        guard current, !Task.isCancelled else { return }
                        guard ack.matches(route, after: prior) else { throw APIError.malformedResponse }
                        prior = ack
                        retryRoute = .signalReport(target.teamId, target.roomId, target.signalId)
                    }
                    let receipt: StudioSignalReceipt = try await api.send(retryRoute)
                    guard current, !Task.isCancelled, room?.roomId == target.roomId,
                          room?.received(target.signalId) == true else { return }
                    guard receipt.matches(retryRoute, after: prior) else { throw APIError.malformedResponse }
                    reports[receipt.signalId] = receipt
                    message = "已回读本条互动的举报状态。"
                    return
                }
                let updated: StudioChannelState = try await api.send(route)
                guard current, !Task.isCancelled else { return }
                guard updated.follows(previous, for: route) else { throw APIError.malformedResponse }
                display(updated)
                if invited { invitation = "" }
                if case .signal = route { message = "互动已送出" }
                if case .mute(let input) = route {
                    await reread(previous: updated, generation: generation, note: nil)
                    guard current, !Task.isCancelled, let latest = room, latest.roomId == input.roomId else { return }
                    if latest.peers?.contains(where: { $0.slot == input.slot }) == true,
                       latest.mutedSlots?.contains(input.slot) == input.muted {
                        message = input.muted ? "本局已开启免打扰。" : "本局已解除免打扰。"
                    } else { message = "队友或免打扰设置有变化，请核对最新状态。" }
                }
            } catch {
                guard current, !Task.isCancelled else { return }
                switch error {
                case APIError.businessCode(429), APIError.httpStatus(429):
                    if case .signal = route {
                        cooldown?.cancel()
                        cooldown = Task {
                            do { try await Task.sleep(for: .seconds(4)) } catch { return }
                            cooldown = nil
                        }
                        await reread(previous: previous, generation: generation, note: "互动过于频繁，请稍后再试")
                        if room?.remainingSignals == 0 { message = "本局互动次数已用完，仍可继续答题。" }
                    } else {
                        if route.reportTarget != nil { retry = retryRoute }
                        message = "操作过于频繁，请稍后再试"
                    }
                case APIError.businessCode(422):
                    message = "请再核对一下线索"
                case APIError.businessCode(404), APIError.httpStatus(404),
                     APIError.businessCode(409), APIError.httpStatus(409):
                    if let target = route.reportTarget {
                        reports[target.signalId] = nil
                        await reread(previous: previous, generation: generation,
                                     note: "未查到可用记录，或互动已有变化，请核对后再查。")
                    } else if case .state = route {
                        reports = [:]
                        room = nil
                        order = []
                        message = "暂无可进入的试局"
                    } else {
                        let note: String
                        if invited { note = "邀请码、试局或队伍资格已有变化，请重新确认" }
                        else { note = "试局或队员有变化，请核对最新状态" }
                        await reread(previous: previous, generation: generation, note: note)
                    }
                case APIError.businessCode(400), APIError.httpStatus(400):
                    message = route.reportTarget == nil ? "请先检查剧本或提交内容" : "请刷新后重新选择这条互动。"
                case APIError.unauthorized, APIError.businessCode(403), APIError.httpStatus(403):
                    invalidate()
                    return
                default:
                    if route.reportTarget != nil {
                        retry = retryRoute
                        message = "未能核实举报状态，请重试。"
                        return
                    }
                    reports = [:]
                    room = nil
                    order = []
                    leader = false
                    if case .state = route {
                        message = "读取失败，请刷新"
                    } else {
                        // A lost response never creates a new command or starts another room.
                        retry = route
                        message = "未能确认提交结果，请刷新或重试"
                    }
                }
            }
            guard current, !Task.isCancelled else { return }
            if leader && room?.finished != false {
                do { copies = try StudioArchive.frozenCopies() }
                catch { copies = []; message = "无法读取本机冻结版" }
            } else {
                copies = []
            }
        }
    }

    private func verifyVisit(_ sourceRoom: StudioChannelState, then action: (() -> Void)?) {
        guard operation == nil, current, scenePhase == .active, let site = sourceRoom.site,
              sourceRoom.roomId == room?.roomId, sourceRoom.revision == room?.revision else { return }
        let stamp = UUID()
        generation = stamp
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            await reread(previous: sourceRoom, generation: stamp, note: nil)
            guard current, generation == stamp, !Task.isCancelled, scenePhase == .active,
                  let latest = room, latest.roomId == sourceRoom.roomId, latest.scene == sourceRoom.scene,
                  latest.revision == sourceRoom.revision, latest.visit == sourceRoom.visit,
                  latest.site?.landmark == site.landmark,
                  StudioSitePuzzle.allowsVisit(site.landmark) else { return }
            siteRoute = .field
            action?()
        }
    }

    private func display(_ updated: StudioChannelState) {
        reports = reports.filter { $0.value.roomId == updated.roomId && updated.received($0.key) }
        if let target = retry?.reportTarget, target.roomId != updated.roomId || !updated.received(target.signalId) {
            retry = nil
        }
        if room?.roomId != updated.roomId {
            cooldown?.cancel()
            cooldown = nil
            selection = nil
            invitation = ""
            retry = nil
            copies = []
            message = ""
        }
        if room?.roomId != updated.roomId || room?.scene != updated.scene {
            order = []
            siteRoute = nil
        } else if room?.visit != updated.visit || room?.site?.landmark != updated.site?.landmark {
            siteRoute = .archive
            message = "现场信息已更新，请先核对档案。"
        }
        room = updated
    }

    // A manual action supersedes an in-flight passive read, even at the same revision.
    private func reread(previous: StudioChannelState?, generation stamp: UUID, note: String?) async {
        let route = StudioRemoteRoute.state(source.teamID)
        do {
            let latest: StudioChannelState = try await api.send(route)
            guard current, !Task.isCancelled, generation == stamp else { return }
            guard latest.follows(previous, for: route) else { throw APIError.malformedResponse }
            display(latest)
            if let note { message = note }
            else if latest.revision != previous?.revision || latest.waiting != previous?.waiting { message = "" }
        } catch {
            guard current, !Task.isCancelled, generation == stamp else { return }
            invalidate()
            message = "无法确认当前试局，请刷新本队试局。"
        }
    }

    private func invalidate() {
        generation = UUID()
        operation?.cancel()
        operation = nil
        cooldown?.cancel()
        cooldown = nil
        invitation = ""
        selection = nil
        siteRoute = nil
        reports = [:]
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
    let visit: StudioChannelState.Visit?
    @Binding var route: StudioSitePuzzle.Route?
    let verifyVisit: ((() -> Void)?) -> Void
    let submit: (String) -> Void
    @State private var entry = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: landmark).font(.headline)
            HStack {
                if StudioSitePuzzle.allowsVisit(landmark) {
                    Button("现场观察") { verifyVisit(nil) }
                }
                Button("闭场或室内查档") { route = .archive }
            }.buttonStyle(.bordered)
            if let route {
                if route == .field && StudioSitePuzzle.allowsVisit(landmark) {
                    Text("确认开放情况，在安全的公共区域停稳后观察。看不清可切换查档。")
                    if let visit {
                        Text(verbatim: visit.address)
                        Text(verbatim: visit.observation)
                    }
                    StudioSiteSearch(landmark: landmark, reviewedAddress: visit?.address, authorize: { verifyVisit($0) })
                        .id(visit?.revision).buttonStyle(.borderless)
                } else {
                    if let visit { Text(verbatim: visit.alternative) }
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
        .onChange(of: route) { _, _ in entry = "" }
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
    let coolingDown: Bool
    let reports: [UUID: StudioSignalReceipt]
    let send: (Int, String) -> Void
    let mute: (Int, Bool) -> Void
    let report: (UUID, StudioRemoteRoute.Report.Reason?) -> Void
    @State private var reporting: StudioChannelState.Interaction?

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

                if room.remainingSignals == 0 {
                    Text("本局互动次数已用完")
                } else if recipients.isEmpty {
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
                        .disabled(coolingDown)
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

            if let muted = room.mutedSlots, !recipients.isEmpty {
                Section {
                    ForEach(recipients, id: \.slot) { peer in
                        let quiet = muted.contains(peer.slot)
                        Button(quiet ? "解除对 \(peer.slot) 号的免打扰" : "对 \(peer.slot) 号免打扰") {
                            mute(peer.slot, !quiet)
                        }
                        .accessibilityIdentifier("studio.channel.mute.\(peer.slot)")
                    }
                } header: { Text("本局免打扰") }
                footer: { Text("只隐藏对方发给你的互动。解除后恢复之前的记录，期间收到的互动不补发。合作答题不受影响。") }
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
                        if !outgoing, room.received(signal.id), room.muteRevision != nil {
                            reportActions(signal)
                        }
                    }
                }
            } header: {
                Text(verbatim: "我的互动记录")
            } footer: {
                Text(verbatim: "仅显示本局与我有关的最近 24 条互动。感谢星不能消费或兑换。")
            }
            .confirmationDialog("提交本条互动举报？", isPresented: Binding(
                get: { reporting.map { room.received($0.id) } ?? false },
                set: { if !$0 { reporting = nil } }
            ), titleVisibility: .visible, presenting: reporting) { event in
                ForEach(StudioRemoteRoute.Report.Reason.allCases, id: \.rawValue) { reason in
                    Button(reason.label, role: .destructive) { report(event.id, reason) }
                }
                Button("取消", role: .cancel) {}
            } message: { event in
                Text("将 \(event.fromSlot) 号发来的这条互动提交审核。每条限一次，选择原因即提交。")
            }
        }
    }

    @ViewBuilder private func reportActions(_ signal: StudioChannelState.Interaction) -> some View {
        if let receipt = reports[signal.id], receipt.roomId == room.roomId {
            Text("举报 · \(receipt.reason.label) · \(receipt.status.label)")
        } else {
            Button("举报这条互动") { reporting = signal }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("studio.channel.report.\(signal.id)")
        }
        Button("查举报进度") { report(signal.id, nil) }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("studio.channel.report.read.\(signal.id)")
    }
}

private extension StudioRemoteRoute.Report.Reason {
    var label: String {
        switch self {
        case .spam: "刷屏"
        case .harassment: "骚扰"
        case .inappropriate: "不当互动"
        }
    }
}

private extension StudioSignalReceipt.Status {
    var label: String {
        switch self {
        case .pending: "待处理"
        case .upheld: "举报成立"
        case .dismissed: "举报未成立"
        }
    }
}
#endif
