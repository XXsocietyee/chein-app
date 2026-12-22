#if DEBUG
import SwiftUI
import CheinDesign

extension StudioChannelState {
    var canPollTeam: Bool { !finished && peers?.isEmpty == false }

    // Leave headroom under both 60/min member limits for manual actions and membership checks.
    var teamPollInterval: Duration? {
        guard canPollTeam else { return nil }
        return kind == .partners ? .milliseconds(1500) : .seconds(5)
    }

    /// A passive read can update signals in place. Do not swap the editor out from
    /// underneath the author of an answer. Access changes and site revocation win.
    func defersAdvance(from prior: Self, editing: Bool) -> Bool {
        editing && roomId == prior.roomId && releaseId == prior.releaseId && mySlot == prior.mySlot &&
            revision > prior.revision && scene != prior.scene && prior.visit == nil
    }

    // Both values have already passed transport and station signature checks.
    func confirmsPublicLaunch(_ launch: StudioDirectoryRoute.Launch, team: Int, receipt: Self?) -> Bool {
        guard let receipt, launch.teamId == team, roomId == receipt.roomId,
              receipt.follows(nil, for: .launchPublic(launch)) else { return false }
        return follows(receipt, for: .launchPublic(launch))
    }
}

/// Only created from a channel state that passed StudioRemoteAPI's checkStation.
/// The envelope may rotate during polling. Bind playback to the signed edition and stage.
struct StudioClipStage: Hashable {
    private let identity: MessagingReadIdentity
    private let viewer: UInt64
    private let team, revision, scene, edition, node: Int
    private let room, release, work: UUID
    private let slot: Int?

    init?(verified state: StudioChannelState, team: Int, identity: MessagingReadIdentity, viewer: UInt64) {
        guard team > 0, state.kind == .field, state.field == "clip", !state.finished, !state.waiting,
              let release = state.releaseId, let publication = state.publication, let node = publication.nodeId,
              let pack = state.stationPack, !pack.envelope.isEmpty, !pack.theme.isEmpty, state.valid else { return nil }
        self.team = team
        self.identity = identity
        self.viewer = viewer
        self.release = release
        self.node = node
        room = state.roomId
        revision = state.revision
        scene = state.scene
        slot = state.mySlot
        work = publication.workId
        edition = publication.revision
    }

    func route(offset: Int) -> StudioDirectoryRoute {
        .clip(teamId: team, roomId: room, revision: revision, scene: scene, offset: offset)
    }
}

/// Internal TEST controls. Final player UI is a separate design pass.
@MainActor struct StudioChannelPreviewView: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI
    let source: TeamChannelReference
    let identity: MessagingReadIdentity
    let teamVisit: String
    var crew: StudioCrewState.Binding? = nil

    @Environment(\.scenePhase) private var scenePhase
    @State private var generation = UUID()
    @State private var cooldown: Task<Void, Never>?
    @State private var siteRoute: StudioSitePuzzle.Route?
    @State private var room: StudioChannelState?
    @State private var directorMemory: StudioDirector.Memory?
    @State private var reports: [UUID: StudioSignalReceipt] = [:]
    @State private var copies: [StudioArchive.FrozenCopy] = []
    @State private var selection: StudioArchive.FrozenCopy?
    @State private var invitation = ""
    @State private var leader = false
    @State private var message = ""
    @State private var order: [String] = []
    @State private var siteEntry = ""
    @State private var editingWords = false
    @State private var pulses = 0
    @State private var revealed = false
    @State private var checkpoint = StudioChannelRecovery.Checkpoint()
    @State private var pendingEdit: Task<Void, Never>?
    @State private var storageFailed = false
    @State private var kitRestoreID = UUID()
    @State private var damaged: StudioChannelRecovery.DamagedRecord?
    @State private var discardRequest: StudioChannelRecovery.DamagedRecord?
    @State private var retry: StudioRemoteRoute?
    @State private var retryDiscussion: StudioChannelRecovery.Binding?
    @State private var operation: Task<Void, Never>?

    private var current: Bool {
        session === api.session && api.current && session.teamViewIdentity == teamVisit && session.account?.id == identity.accountID &&
            session.messagingReader.isConfigured && session.messagingReader.identity == identity &&
            (crew.map { $0.matches(source) && $0.expiry > Date() } ?? true)
    }

    private var passiveInterval: Duration? {
        guard scenePhase == .active, current, operation == nil, retry == nil,
              checkpoint.pending == nil, !storageFailed else { return nil }
        return room?.teamPollInterval
    }

    private var activeClip: StudioClipStage? {
        guard current, scenePhase == .active, checkpoint.pending == nil, !storageFailed,
              let room else { return nil }
        return StudioClipStage(verified: room, team: source.teamID, identity: identity, viewer: api.revision)
    }

    var body: some View {
        List {
            if current {
                Section {
                    Button("刷新本队试局") { perform(.state(source.teamID)) }
                        .accessibilityIdentifier("studio.channel.refresh")
                    if operation != nil { ProgressView() }
                    if !message.isEmpty { Text(message) }
                    if let damaged, storageFailed, checkpoint.pending == nil, room != nil {
                        damagedActions(damaged)
                    } else if storageFailed {
                        Text("本机暂不能保护答题记录，请解锁后刷新。未确认的答案不会自动发送。")
                    } else if let pending = checkpoint.pending, room != nil {
                        Text("上次作答尚未确认。请刷新核对，或用原编号重试。")
                        Button("核对并重试原作答") { perform(.answer(pending)) }
                            .accessibilityIdentifier("studio.channel.answer.retry")
                    }
                    if let retry {
                        Button("重试上次请求") { perform(retry) }
                    }
                }
                if let room {
                    let look = room.style?.studioLook
                    if let crew, crew.matches(source), crew.expiry > Date(), room.mySlot != nil {
                        StudioCrewPhrasePanel(api: api, crew: crew, source: source, identity: identity, room: room) {
                            current && self.room?.roomId == room.roomId && self.room?.mySlot == room.mySlot &&
                                self.room?.releaseId == room.releaseId
                        }
                        .id("crew.phrases.\(room.roomId).\(crew.conversationId).\(identity.epoch)")
                    }
                    Section(room.finished ? "本队已完成" : "第 \(room.scene) 场") {
                        if room.releaseId != nil {
                            Text(room.stationPack == nil ? "TEST 未启用签包" : "TEST 当前场景签名已核对")
                        }
                        if let feedback = room.feedback, !feedback.isEmpty {
                            Text(feedback).cyThemeLook(look).listRowBackground(look?.colors.bg.swiftUIColor)
                        }
                        if let recap = room.recap, room.finished {
                            StudioRecapView(recap: recap, remote: true)
                        }
                        if !room.finished {
                            play(room).id("\(room.roomId).\(room.scene).\(room.mySlot ?? 0)")
                                .onPreferenceChange(StudioKitInputKey.self) { editingWords = $0 }
                                .cyThemeLook(look)
                                .listRowBackground(look?.colors.bg.swiftUIColor)
                                .environment(\.studioDirector, StudioDirector.Visit(
                                    scope: .init(room: room.roomId, slot: room.mySlot), scene: room.scene,
                                    confirmed: room.lastRoute, memory: $directorMemory
                                ))
                                .disabled(checkpoint.pending != nil || storageFailed)
                        }
                    }
                    if !room.finished && room.releaseId != nil {
                        StudioJourneyActions(api: api, team: source.teamID, room: room) {
                            current && self.room?.roomId == room.roomId && self.room?.revision == room.revision &&
                            self.room?.scene == room.scene && checkpoint.pending == nil && !storageFailed
                        }
                        .id("\(room.roomId).\(room.revision).\(room.scene)")
                    }
                    if let edition = room.publication, room.stationPack != nil {
                        StudioReleaseReportForm(api: api, work: edition.workId, revision: edition.revision,
                                                team: source.teamID, room: room.roomId) {
                            current && self.room?.roomId == room.roomId && self.room?.publication?.workId == edition.workId &&
                                self.room?.publication?.revision == edition.revision && self.room?.stationPack != nil
                        }
                        .id("\(room.roomId).\(api.revision).report")
                    }
                    if room.finished, let edition = room.publication, room.stationPack != nil {
                        StudioSeasonPanel(api: api, team: source.teamID, room: room) {
                            current && self.room?.roomId == room.roomId && self.room?.revision == room.revision &&
                                self.room?.finished == true && self.room?.publication == edition &&
                                self.room?.stationPack != nil && checkpoint.pending == nil && !storageFailed
                        }
                        .id("\(source.teamID).\(room.roomId).\(room.revision).\(api.revision).season")

                        if room.recap?.valid == true {
                            StudioCompletionSave(api: api, team: source.teamID, room: room) {
                                current && self.room?.roomId == room.roomId && self.room?.revision == room.revision &&
                                    self.room?.finished == true && self.room?.publication == edition &&
                                    self.room?.recap == room.recap && self.room?.stationPack != nil &&
                                    checkpoint.pending == nil && !storageFailed
                            }
                            .id("\(source.teamID).\(room.roomId).\(room.revision).\(api.revision).card")
                        }
                    }

                    if room.publication != nil, room.stationPack != nil,
                       room.finished || room.kind == .partners || room.kind == .fork || (room.kind == .field && room.field == "site") {
                        StudioPersonalMemoryPanel(api: api, team: source.teamID, room: room) {
                            current && self.room?.roomId == room.roomId && self.room?.revision == room.revision &&
                            self.room?.scene == room.scene && checkpoint.pending == nil && !storageFailed
                        }
                        .id("\(room.roomId).\(room.revision).\(room.scene).memory")
                    }
                    StudioCompanionEntry(api: api, team: source.teamID, room: room, current: { current })
                        .id(room.roomId)
                    StudioSignalsPanel(room: room, leader: leader, coolingDown: cooldown != nil, reports: reports) { slot, kind, option in
                        guard let latest = self.room, latest.roomId == room.roomId, latest.revision == room.revision,
                              latest.peers?.contains(where: { $0.slot == slot }) == true,
                              latest.remainingSignals != 0, cooldown == nil else { return }
                        let event = StudioRemoteRoute.Signal(teamId: source.teamID, roomId: room.roomId,
                            revision: room.revision, requestId: UUID(), toSlot: slot, kind: kind, option: option)
                        if option != nil {
                            guard latest.canDiscuss(event, team: source.teamID, leader: leader),
                                  StudioChannelRecovery.Binding(latest) == StudioChannelRecovery.Binding(room) else { return }
                        }
                        perform(.signal(event))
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
                    .id("\(room.roomId).\(room.revision).\(room.scene).signals")
                }
                if leader && retry == nil && room?.finished != false {
                    StudioDirectoryBrowser(session: session, api: api, teamId: source.teamID) {
                        perform(.launchPublic($0))
                    }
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
        }.cheinListSkin()
        .disabled(operation != nil)
        .safeAreaInset(edge: .bottom, alignment: .trailing) {
            if current { StudioPerformanceMeter(scene: StudioPerformanceMeter.label(game: room?.game, field: room?.field)) }
        }
        .navigationTitle("TEST 频道试局")
        .toolbar {
            if current {
                ToolbarItem(placement: .topBarTrailing) {
                    InGameChannelToolbarButton(scope: .team(id: source.teamID),
                                               titleKey: "ingame.channel.team",
                                               accessibilityID: "studio.channel.chat")
                        .environment(\.inGameChannelHost, session.inGameChannelHost)
                        .id(source.conversationID)
                }
            }
        }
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
        .task(id: crew?.expiresAt) {
            guard let crew else { return }
            let remaining = crew.expiry.timeIntervalSinceNow
            if remaining > 0 {
                do { try await Task.sleep(for: .seconds(min(remaining, 7_260))) } catch { return }
            }
            if !Task.isCancelled { invalidate() }
        }
        .task(id: scenePhase) {
            guard scenePhase == .active, current else { return }
            if room == nil && retry == nil && selection == nil { perform(.state(source.teamID)) }
        }
        .task(id: passiveInterval) {
            guard let interval = passiveInterval else { return }
            // Start the next delay after the previous read. Never race a manual command.
            while !Task.isCancelled {
                do { try await Task.sleep(for: interval) } catch { return }
                guard !Task.isCancelled, passiveInterval == interval, let previous = room else { return }
                await reread(previous: previous, generation: generation, note: nil, passive: true)
            }
        }
        .onChange(of: progress) { before, after in
            pendingEdit?.cancel()
            guard current, scenePhase == .active, room != nil, after != checkpoint.progress else { return }
            if after.entry.utf16.count > 8192 {
                siteEntry = before.entry
                message = "输入过长，请缩短后再试。"
                return
            }
            if before.entry != after.entry {
                // Avoid a synchronous Keychain round-trip on every keystroke.
                pendingEdit = Task {
                    do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
                    saveEdits()
                }
            } else { saveEdits() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { saveEdits() }
            if phase == .background { invalidate() }
        }
        .onChange(of: current) { _, valid in
            if !valid { invalidate() }
        }
        .onDisappear { saveEdits(); invalidate() }
    }

    @ViewBuilder private func damagedActions(_ damaged: StudioChannelRecovery.DamagedRecord) -> some View {
        Text("本机答题记录已损坏，无法恢复。可清除这条记录，按本队服务器进度继续。")
        Button("清除损坏的本机记录", role: .destructive) { discardRequest = damaged }
            .accessibilityIdentifier("studio.channel.recovery.discard")
            .confirmationDialog("清除这条本机答题记录？", isPresented: Binding(
                get: { current && discardRequest == damaged },
                set: { if !$0 { discardRequest = nil } }
            ), titleVisibility: .visible, presenting: discardRequest) { evidence in
                Button("核对本队并清除", role: .destructive) {
                    perform(.state(source.teamID), discarding: evidence)
                }
                Button("取消", role: .cancel) {}
            } message: { _ in
                Text("未同步的选择和作答可能丢失。不会重发答案或更改服务器进度。")
            }
    }

    @ViewBuilder private func play(_ room: StudioChannelState) -> some View {
        Text(room.prompt ?? "")
        if let hint = room.hint, !hint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            DisclosureGroup("本场作者提示") { Text(verbatim: hint) }
                .accessibilityIdentifier("studio.channel.authorHint")
        }
        if room.kind == .partners, let clue = room.clue { Text(verbatim: clue) }
        if room.waiting {
            Text("正在等待另一角色作答。")
        } else if let board = room.kit {
            StudioKitPlayer(board: board) { values in
                guard let answer = StudioKitProjection.answer(board, values: values) else {
                    message = "请检查本场互动的输入。"
                    return
                }
                submit(answer, room)
            }
            .environment(\.studioKitSelection, kitSelection(for: room))
            .id(board.challengeId).id(kitRestoreID).buttonStyle(.borderless)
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
                    .buttonStyle(.cheinSecondary)
                    .accessibilityIdentifier("studio.channel.card.\(index)")
                }
            }
        } else if let site = room.site {
            StudioChannelSite(landmark: site.landmark, evidence: site.evidence, visit: room.visit, route: $siteRoute, entry: $siteEntry,
                              verifyVisit: { verifyVisit(room, then: $0) }) { submit($0, room) }
                .id(site.landmark)
        } else if let scene = room.interaction {
            VStack(alignment: .leading, spacing: 12) {
                if scene.items == "clip", let stage = activeClip {
                    StudioClipPlayer(current: { activeClip == stage }) { offset in
                        guard activeClip == stage, !Task.isCancelled else { throw CancellationError() }
                        return try await api.directory(stage.route(offset: offset))
                    }
                    .id(stage)
                }
                StudioFieldView(scene: scene) { submit($0, room) }
            }.buttonStyle(.borderless)
        } else if room.kind == .shake || room.kind == .scratch {
            StudioChannelGesture(room: room, revealed: $revealed, pulses: $pulses) { submit($0, room) }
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
        guard let latest = room, checkpoint.pending == nil, !storageFailed,
              StudioChannelRecovery.Binding(latest) == StudioChannelRecovery.Binding(target),
              !target.finished, !target.waiting else { return }
        guard !value.isEmpty, value.utf16.count <= 8192 else { message = "请检查作答长度。"; return }
        perform(.answer(.init(teamId: source.teamID, roomId: target.roomId, revision: target.revision,
                              requestId: UUID(), answer: value)))
    }

    private func kitSelection(for target: StudioChannelState) -> Binding<StudioKitSelection?> {
        Binding(get: { checkpoint.progress.kit }, set: { value in
            guard current, scenePhase == .active, !storageFailed, checkpoint.pending == nil,
                  checkpoint.progress.kit != value, let latest = room,
                  StudioChannelRecovery.Binding(target) == StudioChannelRecovery.Binding(latest) else { return }
            var draft = progress
            draft.kit = value
            guard draft.fits(latest) else { return }
            save(draft, pending: nil, room: latest)
        })
    }

    private var progress: StudioChannelRecovery.Progress {
        .init(order: order, entry: siteEntry, field: siteRoute.map { $0 == .field },
              pulses: pulses, revealed: revealed, kit: checkpoint.progress.kit)
    }

    private func journal() throws -> StudioChannelRecovery {
        guard current, UIApplication.shared.isProtectedDataAvailable, let scope = session.storageScope,
              let context = session.currentRuntimeDependencyContext,
              context.session.namespace == scope.service, context.session.accountID == identity.accountID
        else { throw ProjectEditError.persistenceUnavailable }
        return try StudioChannelRecovery(namespace: scope.service, host: E2ETestHostOverride.testHost,
            account: identity.accountID, team: source.teamID, conversation: source.conversationID,
            storage: ProjectEditSecureStorage(scope: scope))
    }

    private func saveEdits() {
        pendingEdit?.cancel()
        guard current, !storageFailed, checkpoint.pending == nil, let room,
              !room.finished, !room.waiting, progress != checkpoint.progress else { return }
        save(progress, pending: nil, room: room)
    }

    private func save(_ draft: StudioChannelRecovery.Progress, pending: StudioRemoteRoute.Answer?,
                      room: StudioChannelState) {
        do {
            let generation = try journal().save(draft, pending: pending, for: room, replacing: checkpoint.generation)
            checkpoint = .init(generation: generation, progress: draft, pending: pending)
        } catch { storageFailed = true }
    }

    private func resetDraft() {
        pendingEdit?.cancel()
        editingWords = false
        pendingEdit = nil
        checkpoint = .init()
        storageFailed = false
        damaged = nil
        discardRequest = nil
        order = []
        siteEntry = ""
        siteRoute = nil
        pulses = 0
        revealed = false
    }

    private func restore(_ state: StudioChannelState, readStarted: Date) {
        let retryingStorage = storageFailed
        resetDraft()
        do {
            checkpoint = try journal().recover(state, readStarted: readStarted)
            // The same challenge may still be mounted with an unsaved choice. Restore on appearance.
            if retryingStorage, state.kit != nil { kitRestoreID = UUID() }
            let draft = checkpoint.progress
            order = draft.order
            siteEntry = draft.entry
            // This restores the panel only. Opening Maps still performs a new on-demand visit check.
            siteRoute = draft.field.map { $0 ? .field : .archive }
            pulses = draft.pulses
            revealed = draft.revealed
            switch checkpoint.outcome {
            case .confirmed: message = "服务器已确认上次作答。"
            case .changed: message = "进度或版本已有变化，未重发旧答案。请以当前试局为准。"
            case .restored: message = checkpoint.pending == nil ? "已恢复本机未提交的进度。" : ""
            case .none: break
            }
        } catch let evidence as StudioChannelRecovery.DamagedRecord {
            damaged = evidence
            storageFailed = true
        } catch { storageFailed = true }
    }

    private var invitedVersion: StudioReleaseInvitation? { StudioReleaseInvitation(invitation) }

    private func perform(_ route: StudioRemoteRoute, discarding evidence: StudioChannelRecovery.DamagedRecord? = nil) {
        guard operation == nil, current, scenePhase == .active else { return }
        if let evidence {
            guard case .state(let team) = route, team == source.teamID, storageFailed,
                  checkpoint.pending == nil, damaged == evidence,
                  let room, StudioChannelRecovery.Binding(room) == evidence.binding else { return }
        }
        let retryingAnswer = checkpoint.pending != nil
        if case .answer(let input) = route {
            guard let room, !storageFailed else { return }
            pendingEdit?.cancel()
            if let pending = checkpoint.pending {
                guard input.requestId == pending.requestId, input.answer.utf8.elementsEqual(pending.answer.utf8)
                else { return }
            } else {
                save(progress, pending: input, room: room)
                guard !storageFailed else { return }
            }
        } else { saveEdits() }
        generation = UUID()
        message = ""
        let discussion = retryDiscussion
        retryDiscussion = nil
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
            if let crew {
                // The studio team is deliberately absent from paid activity/team detail APIs.
                guard await verifyCrew(crew) else { if !Task.isCancelled { invalidate() }; return }
                leader = crew.leader
            } else {
                let team = session.makeTeamCoordinator()
                await team.loadDetail(.id(source.teamID), requireMembership: true)
                guard !Task.isCancelled else { return }
                guard current, team.pending == nil, team.readFailure == nil,
                      let detail = team.detail, detail.team.id == source.teamID, detail.joined == true,
                      detail.members.filter({ $0.identified && $0.id == identity.accountID }).count == 1
                else { invalidate(); return }
                leader = detail.leader == true &&
                    (detail.team.leaderMemberID == nil || detail.team.leaderMemberID == identity.accountID)
            }
            if case .launchPublic(let input) = route, input.teamId != source.teamID { return }
            let invited: Bool
            switch route {
            case .launch, .launchDefault, .launchPublic: invited = true
            default: invited = false
            }
            if !leader {
                if invited { invalidate(); return }
                if case .start = route { invalidate(); return }
            }
            var retryRoute = route
            var beforeCommand = previous
            do {
                if case .signal(let event) = route, event.option != nil {
                    let board: StudioChannelState
                    if let previous { board = previous }
                    else {
                        // An unknown result retains only the exact request and a private in-memory
                        // board binding. Do not replay after a room, role, option or revision change.
                        guard let discussion else { return }
                        let readStarted = Date()
                        board = try await api.send(.state(source.teamID))
                        guard current, !Task.isCancelled, scenePhase == .active else { return }
                        guard board.valid else { throw APIError.malformedResponse }
                        beforeCommand = board
                        guard discussion == StudioChannelRecovery.Binding(board),
                              board.canDiscuss(event, team: source.teamID, leader: leader) else {
                            display(board, readStarted: readStarted)
                            message = "场次或队友已有变化，未重发选项讨论。"
                            return
                        }
                    }
                    guard board.canDiscuss(event, team: source.teamID, leader: leader) else { return }
                }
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
                if case .answer(let input) = route, retryingAnswer {
                    // State first even for an explicit retry. Never replay across a teammate's
                    // advance, a new room, changed site evidence or a previously accepted answer.
                    await reread(previous: previous, generation: generation, note: nil)
                    guard current, !Task.isCancelled, !storageFailed, let pending = checkpoint.pending,
                          pending.requestId == input.requestId, pending.teamId == input.teamId,
                          pending.roomId == input.roomId, pending.revision == input.revision,
                          pending.answer.utf8.elementsEqual(input.answer.utf8) else { return }
                }
                let readStarted = Date()
                let updated: StudioChannelState = try await api.send(route)
                guard current, !Task.isCancelled else { return }
                if case .signal(let event) = route, event.option != nil,
                   !updated.canDiscuss(event, team: source.teamID, leader: leader) || !updated.follows(beforeCommand, for: route) {
                    await reread(previous: beforeCommand, generation: generation, note: "未确认选项讨论，请核对本场互动。")
                    return
                }
                guard updated.follows(beforeCommand, for: route) else { throw APIError.malformedResponse }
                if let evidence {
                    guard scenePhase == .active, damaged == evidence, checkpoint.pending == nil else { return }
                    do {
                        try journal().discardDamaged(evidence, verified: updated)
                    } catch {
                        invalidate()
                        message = "无法确认原记录，已停止清除。请刷新本队试局。"
                        return
                    }
                }
                if case .launchPublic(let launch) = route {
                    await reread(previous: updated, generation: generation, note: nil, launch: launch)
                    return
                }
                display(updated, readStarted: readStarted)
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
                if let signing = error as? StudioSigningError {
                    if case .station = signing {
                        saveEdits()
                        invalidate()
                    }
                    message = signing.message
                    return
                }
                if case .answer = route, let previous {
                    switch error {
                    case APIError.businessCode(400), APIError.httpStatus(400),
                         APIError.businessCode(422), APIError.httpStatus(422):
                        save(progress, pending: nil, room: previous)
                        message = "请再核对一下线索。"
                        return
                    case APIError.businessCode(409), APIError.httpStatus(409),
                         APIError.businessCode(404), APIError.httpStatus(404):
                        await reread(previous: previous, generation: generation, note: nil)
                        return
                    case APIError.unauthorized, APIError.businessCode(403), APIError.httpStatus(403):
                        invalidate()
                        return
                    default:
                        invalidate()
                        message = "作答结果待确认，请联网后刷新本队试局。"
                        return
                    }
                }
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
                        resetDraft()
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
                    if case .launchPublic = route {
                        await reread(previous: previous, generation: generation, note: "开局回执未确认，已重新读取本队当前试局。")
                        return
                    }
                    reports = [:]
                    room = nil
                    resetDraft()
                    leader = false
                    switch route {
                    case .state: message = "读取失败，请刷新"
                    case .start, .launch, .launchDefault, .launchPublic:
                        message = "未能确认开局结果，请先刷新本队试局。"
                    default:
                        retry = route
                        if case .signal(let event) = route, event.option != nil {
                            retryDiscussion = previous.map { StudioChannelRecovery.Binding($0) } ?? discussion
                        }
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
              sourceRoom.visit?.expired(at: .now) != true,
              sourceRoom.roomId == room?.roomId, sourceRoom.revision == room?.revision else { return }
        let stamp = UUID()
        generation = stamp
        operation = Task {
            defer { if !Task.isCancelled { operation = nil } }
            await reread(previous: sourceRoom, generation: stamp, note: nil)
            guard current, generation == stamp, !Task.isCancelled, scenePhase == .active,
                  let latest = room, latest.roomId == sourceRoom.roomId, latest.scene == sourceRoom.scene,
                  latest.revision == sourceRoom.revision, latest.visit == sourceRoom.visit,
                  latest.site?.landmark == site.landmark, latest.visit?.expired(at: .now) != true,
                  StudioSitePuzzle.allowsVisit(site.landmark) else { return }
            siteRoute = .field
            action?()
        }
    }

    private func display(_ updated: StudioChannelState, readStarted: Date) {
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
        let prior = room
        room = updated
        if prior.map({ StudioChannelRecovery.Binding($0) }) != StudioChannelRecovery.Binding(updated) ||
            checkpoint.pending != nil || storageFailed {
            restore(updated, readStarted: readStarted)
        }
        if let prior, prior.roomId == updated.roomId, prior.scene == updated.scene,
           prior.visit != updated.visit || prior.site?.landmark != updated.site?.landmark {
            siteRoute = updated.site == nil ? nil : .archive
            message = "现场信息已更新，请先核对档案。"
        }
    }

    private func verifyCrew(_ expected: StudioCrewState.Binding) async -> Bool {
        guard current, !Task.isCancelled, expected.matches(source),
              let latest: StudioCrewState = try? await api.crew(.status(source.teamID)) else { return false }
        return current && !Task.isCancelled && latest.valid(for: source.teamID) && latest.binding == expected
    }

    // A manual action supersedes an in-flight passive read, even at the same revision.
    private func reread(previous: StudioChannelState?, generation stamp: UUID, note: String?,
                        launch: StudioDirectoryRoute.Launch? = nil, passive: Bool = false) async {
        let route = StudioRemoteRoute.state(source.teamID)
        do {
            if let crew {
                guard await verifyCrew(crew) else { throw APIError.malformedResponse }
                guard generation == stamp else { return }
            }
            let readStarted = Date()
            let latest: StudioChannelState = try await api.send(route)
            guard current, !Task.isCancelled, generation == stamp else { return }
            guard latest.follows(previous, for: route) else { throw APIError.malformedResponse }
            if passive, let previous {
                guard scenePhase == .active, operation == nil else { return }
                let editing = editingWords || !siteEntry.isEmpty || !order.isEmpty || checkpoint.progress.kit != nil
                if latest.defersAdvance(from: previous, editing: editing) {
                    message = "队友已推进本场。刷新本队试局将放弃当前输入并同步进度。"
                    return
                }
            }
            if let launch {
                guard latest.confirmsPublicLaunch(launch, team: source.teamID, receipt: previous)
                else { throw APIError.malformedResponse }
            }
            if latest.revision != previous?.revision || latest.waiting != previous?.waiting { message = "" }
            display(latest, readStarted: readStarted)
            if let note { message = note }
        } catch {
            guard current, !Task.isCancelled, generation == stamp else { return }
            saveEdits()
            invalidate()
            message = (error as? StudioSigningError)?.message ?? "无法确认当前试局，请刷新本队试局。"
        }
    }

    private func invalidate() {
        directorMemory = nil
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
        resetDraft()
        retry = nil
        retryDiscussion = nil
        leader = false
        message = "无法确认当前队伍成员身份"
    }
}

@MainActor private struct StudioChannelSite: View {
    let landmark: String
    let evidence: String
    let visit: StudioChannelState.Visit?
    @Binding var route: StudioSitePuzzle.Route?
    @Binding var entry: String
    let verifyVisit: ((() -> Void)?) -> Void
    let submit: (String) -> Void

    var body: some View {
        TimelineView(.explicit([Date.distantPast, visit?.expiry].compactMap { $0 })) { _ in
            let expired = visit?.expired(at: .now) == true
            panel(expired: expired)
                .onChange(of: expired, initial: true) { _, stale in
                    if stale { route = .archive }
                }
        }
    }

    private func panel(expired: Bool) -> some View {
        let canVisit = !expired && StudioSitePuzzle.allowsVisit(landmark)
        return VStack(alignment: .leading, spacing: 12) {
            if expired {
                Text("地点复核已过期，请查档继续。").font(.headline)
            } else {
                Text(verbatim: landmark).font(.headline)
            }
            HStack {
                if canVisit {
                    Button("现场观察") { verifyVisit(nil) }
                }
                Button("闭场或室内查档") { route = .archive }
            }.buttonStyle(.cheinSecondary)
            if let route {
                if route == .field && canVisit {
                    Text("确认开放情况，在安全的公共区域停稳后观察。看不清可切换查档。")
                    if let visit {
                        if let notice = visit.safetyNotice { Text(verbatim: notice).font(.headline) }
                        Text(verbatim: visit.address)
                        Text(verbatim: visit.observation)
                        StudioDirectorObservation(landmark: landmark, verify: { verifyVisit($0) })
                            .id(visit.revision).buttonStyle(.borderless)
                    }
                    StudioSiteSearch(landmark: landmark, reviewedAddress: visit?.address, authorize: { verifyVisit($0) })
                        .id(visit?.revision).buttonStyle(.borderless)
                } else {
                    if let visit, !expired {
                        if let indoor = visit.indoorAlternative { Text(verbatim: indoor) }
                        Text(verbatim: visit.alternative)
                    }
                    Text(verbatim: evidence).accessibilityIdentifier("studio.channel.evidence")
                }
                TextField("输入答案", text: $entry).textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .accessibilityIdentifier("studio.channel.siteAnswer")
                Button("提交答案") { submit(entry) }
                    .buttonStyle(.cheinPrimary)
                    .disabled(entry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onChange(of: route) { old, _ in if old != nil { entry = "" } }
    }
}

@MainActor private struct StudioChannelGesture: View {
    let room: StudioChannelState
    @Binding var revealed: Bool
    @Binding var pulses: Int
    let submit: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        if room.kind == .scratch {
            if revealed {
                Text(verbatim: room.clue ?? "").font(.headline)
            } else {
                CYScratchCard(coverLabel: "线索", onReveal: { _ in revealed = true }) {
                    Text(verbatim: room.clue ?? "").font(.headline)
                }.buttonStyle(.borderless)
            }
            if revealed || reduced {
                Button("已读线索") { submit("reveal:scratch") }.buttonStyle(.cheinSecondary)
            }
        } else {
            Button("点按或轻摇  \(pulses) / 3") { pulse() }
                .buttonStyle(.cheinPrimary)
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
    let leader: Bool
    let coolingDown: Bool
    let reports: [UUID: StudioSignalReceipt]
    let send: (Int, String, Int?) -> Void
    let mute: (Int, Bool) -> Void
    let report: (UUID, StudioRemoteRoute.Report.Reason?) -> Void
    @State private var reporting: StudioChannelState.Interaction?

    private enum SignalKind: String, CaseIterable {
        case thanks
        case help
        case hint
        case ready

        var discussionTitle: String? {
            switch self {
            case .thanks: return nil
            case .ready: return String(localized: "我倾向此项")
            case .help: return String(localized: "我对此项有疑问")
            case .hint: return String(localized: "请帮我核对此项")
            }
        }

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
            ($0.fromSlot == mine || $0.toSlot == mine) &&
                ($0.option == nil || room.discussionText($0, leader: leader) != nil)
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
                            if let board = room.discussionOptions(with: peer.slot, leader: leader) {
                                ForEach(board.indices, id: \.self) { index in
                                    Menu {
                                        ForEach(availableKinds, id: \.rawValue) { kind in
                                            if let title = kind.discussionTitle {
                                                Button { send(peer.slot, kind.rawValue, index + 1) } label: {
                                                    Text("\(title) · 发给 \(peer.slot) 号")
                                                }
                                                .accessibilityIdentifier("studio.channel.discuss.\(peer.slot).\(index + 1).\(kind.rawValue)")
                                            }
                                        }
                                    } label: {
                                        Text("第 \(index + 1) 项 · \(board[index])")
                                    }
                                }
                                Divider()
                            }
                            ForEach(availableKinds, id: \.rawValue) { kind in
                                Button {
                                    guard peer.slot != mine,
                                          !room.finished || kind == .thanks
                                    else { return }
                                    send(peer.slot, kind.rawValue, nil)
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
                if room.kind == .partners && room.discussionEnabled == true {
                    Text("功能测试 · 待 UI 设计。选择另一角色和候选项后发送讨论。双方仍须独立作答，过场后不再显示选项讨论。")
                } else {
                    Text(verbatim: room.finished
                         ? "本局已结束，仅可向队友送感谢星。"
                         : "选择队友发送互动。求助和请提示仅表达请求，不会代替队友作答。")
                }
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
                        let kind = SignalKind(rawValue: signal.kind)
                        let title = (signal.option == nil ? kind?.title : kind?.discussionTitle) ?? "互动"

                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: outgoing
                                 ? "我 → \(otherSlot) 号席位 · \(title)"
                                 : "\(otherSlot) 号席位 → 我 · \(title)")
                            if let number = signal.option, let text = room.discussionText(signal, leader: leader) {
                                Text("第 \(number) 项 · \(text)")
                            }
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
