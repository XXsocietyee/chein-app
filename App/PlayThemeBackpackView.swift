import SwiftUI
import UIKit

/// Personal backpack keeps the existing read projection and adds explicit native review.
/// TEAM, trade, plans and chapter actions remain outside this page. ZEROHP-r11-1: the SOLO ZERO_HP_SYNC is here.
@MainActor struct PlayThemeBackpackView: View {
    @Bindable var model: PlayThemeBackpackCoordinator
    var gameplay: PlayThemeGameplayCoordinator? = nil
    var externalGameStore: ExternalGameStore? = nil
    /// Imported sandboxed games stay hidden unless the caller passes `externalGames`.
    /// `PlayExperienceView` passes `ExternalGameSessionRead.externalGamesOpen(baseURL:)`. Callers that do not pass it get no import UI.
    var externalGamesEnabled: Bool = false
    /// G8 tools_popups #33 (MP theme-backpack.wxml:32 查看本局结果 when `themeBag.result`): the run's result page. Nil hides it.
    var resultDestination: (() -> AnyView)? = nil
    /// Opens a stop on the play page (its `selectedNode`). Nil draws no 打开任务 button.
    var openStop: ((Int) -> Void)? = nil
    /// The play page's picture reader (approved hosts only). Nil shows how many pictures a clue has.
    var imageReader: (any RetainedPublicImageReading)? = nil
    @State var tab = Tab.items
    var title: String.LocalizationValue = "playx.backpack.title"
    @State private var defaultExternalGameStore = ExternalGameStore()
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var zeroSyncPhase: CYSubmitPhase = .idle
    @State private var selection: ActionSelection?
    @State private var discardQuantities: [String: Int] = [:]
    @State private var actionError: String?
    @Environment(\.playRuntimeGap) private var runtimeGap
    /// Personal gameplay rows from the last theme-state read when the host passed no coordinator.
    @State private var liveGameplay: PlayThemeGameplayCoordinator?
    @State private var gameplayFlow = PlayThemeGameplayFlow()
    @State private var inspectedItem: PlayThemeBackpack.Item?
    @State private var backpackToastMessage: String?
    /// A ROUTE team run shows the TEAM backpack instead of the personal projection.
    @State private var team = PlayTeamBackpackPage()
    @State private var liveTasks = LiveTasks.loading
    /// ZEROHP-r11-1: the kept ZERO_HP_SYNC command (resent as is after an unknown result), busy flag and error.
    @State private var zeroSyncCommand: [String: PlayWireValue]?
    @State private var zeroSyncBusy = false
    @State private var zeroSyncError: String?
    private struct ActionSelection: Identifiable {
        let id = UUID()
        let operation: PlayThemeBackpackOperation
        let contentID: String
        let name: String
        let sessionID: Int
        let version: Int
    }
    /// The tasks tab's own read of the theme state. `team`: the run's tasks belong to the team page.
    /// `unavailable`: nobody is signed in or the run is not bound, so a retry could not succeed.
    private enum LiveTasks: Equatable { case loading, loaded, team, unavailable, failed(String?) }
    enum Tab: String, CaseIterable { case items, clues, game }

    var body: some View {
        List {
            switch model.phase {
            case .unavailable:
                CYEmptyStateView(systemImage: "backpack", title: "playx.backpack.unavailable")
                    .listRowBackground(Color.clear)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("playx.backpack.unavailable")
            case .failed(let message):
                if !team.active {
                    failureState(message)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            case .loading where model.backpack == nil:
                CYSkeleton(variant: .row, label: "playx.loading")
                    .listRowBackground(Color.clear)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("playx.backpack.loading")
            default: EmptyView()
            }
            if !team.active, let actions = model.actions { actionStatus(actions) }
            if !team.active, let bag = model.displayedBackpack { content(bag) }
            PlayTeamBackpackSections(page: team, hidesFailure: personalFailed || model.displayedBackpack?.isTeam != true, imageReader: imageReader)
        }.cyGroupedSurface()
        .modifier(PlayTeamBackpackHost(page: team))
        .cyMotion(.smooth, value: model.phase)
        .cyMotion(.smooth, value: tab)
        .cyHaptic(.selection, trigger: tab)
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .cyPageTitle(title)
        .accessibilityIdentifier("playx.backpack")
        .refreshable { await reloadAll() }
        .task {
            model.actions?.activate()
            if model.actions != nil || model.backpack == nil { await model.refresh() }
            await syncLiveGameplay()
        }
        // The binding can arrive after the page: the tasks are read then, with no tap.
        .onChange(of: runtimeGap.map { ObjectIdentifier($0) }) { _, id in if id != nil { Task { await syncLiveGameplay() } } }
        .onDisappear {
            selection = nil; discardQuantities = [:]; actionError = nil
            model.actions?.suspend()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.actions?.activate()
                Task { await model.refresh() }
            } else {
                selection = nil; discardQuantities = [:]; actionError = nil
                model.actions?.suspend()
            }
        }
        .cySheet(item: $selection, onDismiss: { discardQuantities = [:]; actionError = nil }) { choice in
            actionReview(choice)
                .cyDomainSheet(detents: [.half, .full])
        }
        .cySheet(item: taskChoice) { choice in
            PlayThemeTaskChoiceSheet(choice: choice, offered: (gameplay ?? liveGameplay)?.actionRows.contains(choice.row) == true) { confirmChoice($0) }
                .cyDomainSheet(detents: [.half, .full])
        }
        .cySheet(item: $inspectedItem) { item in
            CYSheet(verbatim: itemName(item.name)) {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    // G8 tools_popups #35 (MP theme-backpack.wxml:64-65): claim-only line, then 占格 / 效果 / 持有数量.
                    if model.displayedBackpack?.claimOnly == true {
                        Text("playx.backpack.item.claimOnly").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    }
                    LabeledContent("playx.backpack.item.slots") {
                        if let cost = item.slotCost { Text("playx.backpack.item.slotsValue \(cost)").monospacedDigit() }
                        else { Text(verbatim: "—") }
                    }
                    LabeledContent("playx.backpack.item.effect") { effect(item.effect) }
                    if let q = item.quantity {
                        Text(verbatim: copy("持有数量：\(q)", "Owned: \(q)"))
                            .cyText(.meta)
                    }
                }
            }
        }
        .cyToast(verbatimMessage: $backpackToastMessage)
        // MP theme-backpack.js:160: a newly arrived event in the same session toasts its name or 获得新线索.
        .onChange(of: model.displayedBackpack) { old, new in
            if let message = PlayThemeBackpack.newEventToast(previous: old, next: new) { backpackToastMessage = message }
        }
    }

    private var personalFailed: Bool { if case .failed = model.phase { return true }; return false }

    private func reloadAll() async {
        await model.refresh()
        await team.reload(runtimeGap)
        await syncLiveGameplay()
    }

    @ViewBuilder private func content(_ bag: PlayThemeBackpack) -> some View {
        Section {
            LabeledContent {
                Text("playx.backpack.slots \(bag.used) \(bag.capacity)")
                    .cyText(.numericBody)
                    .cyNumericRoll(Double(bag.used))
                    .accessibilityLabel(Text("playx.backpack.slots.a11y \(bag.used) \(bag.capacity)"))
            } label: { Text("playx.backpack.load") }
                .accessibilityIdentifier("playx.backpack.load")
            ForEach(bag.values, id: \.key) { row in
                LabeledContent {
                    Text(verbatim: row.max.map { "\(row.value) / \($0)" } ?? row.value)
                        .cyText(.numericBody)
                        .cyNumericRoll(Double(row.value) ?? 0)
                        .accessibilityLabel(row.max.map { Text("a11y.value.ofTotalText \(row.value) \($0)") } ?? Text(verbatim: row.value))
                } label: {
                    HStack { name(row.name); if row.zero { Text("playx.backpack.zero").foregroundStyle(CYColor.dangerText) } }
                }
                .accessibilityIdentifier("playx.backpack.value.\(row.key)")
            }
        }
        if let zero = bag.zeroHP { zeroSection(zero, hp: bag.values.first { $0.key == "hp" }?.name ?? .hp, hasResult: bag.hasResult) }
        Picker("playx.backpack.tabs", selection: $tab) {
            Text("playx.backpack.tab.items").tag(Tab.items)
            Text("playx.backpack.tab.clues").tag(Tab.clues)
            Text("playx.backpack.tab.game").tag(Tab.game)
        }
        .cyAdaptiveSegmented().accessibilityIdentifier("playx.backpack.tabs")
        if bag.claimOnly { Text("playx.backpack.claimOnly").cyText(.bodyCompact) }
        switch tab {
        case .items:
            if !bag.pending.isEmpty {
                Section("playx.backpack.pending") {
                    ForEach(bag.pending) { row in
                        VStack(alignment: .leading) {
                            if let n = row.name { Text(verbatim: n) } else { Text("playx.backpack.pendingReward") }
                            HStack(spacing: 4) {
                                if let q = row.quantity { Text(verbatim: "×\(q)") }
                                if let slots = row.slots { Text("playx.backpack.takesSlots \(slots)") }
                            }.cyText(.meta)
                            if let actions = model.actions {
                                Button(copy("领取", "Receive")) {
                                    openReview(.receive, id: row.id, name: row.name ?? copy("待领奖励", "Pending reward"), actions: actions)
                                }
                                .disabled(!canSelect(.receive, id: row.id, actions: actions))
                                .accessibilityIdentifier("playx.backpack.receive.\(row.id)")
                                if actions.facts?.status == "ACTIVE", actions.facts?.hasRoomForPending(row.id) == false {
                                    Text(copy("背包已满或容量信息未确认，请先确认库存。", "The backpack is full or capacity is unconfirmed. Check your inventory first."))
                                        .cyText(.bodyCompact)
                                }
                            }
                        }
                    }
                }
            }
            if !bag.items.isEmpty {
                Section("playx.backpack.carried") {
                    ForEach(bag.items) { item in
                        // a11y-dt: quantity / slots go under the name at accessibility sizes.
                        let itemLayout = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
                            : AnyLayout(HStackLayout())
                        itemLayout {
                            VStack(alignment: .leading) { name(item.name); effect(item.effect).cyText(.meta).foregroundStyle(.secondary) }
                            if !typeSize.isAccessibilitySize { Spacer() }
                            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing) {
                                if let q = item.quantity { Text(verbatim: "×\(q)").cyText(.numericBody) }
                                if let cost = item.slotCost { Text("playx.backpack.perItemSlots \(cost)").cyText(.meta) }
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("playx.backpack.item.\(item.id)")
                        if let actions = model.actions {
                            HStack {
                                Button(copy("使用", "Use")) { openReview(.use, id: item.id, name: itemName(item.name), actions: actions) }
                                    .buttonStyle(.cy(.secondary))
                                    .disabled(!canSelect(.use, id: item.id, actions: actions))
                                    .accessibilityIdentifier("playx.backpack.use.\(item.id)")
                                Button(copy("丢弃", "Discard"), role: .destructive) { openReview(.discard, id: item.id, name: itemName(item.name), actions: actions) }
                                    .buttonStyle(.cy(.destructive))
                                    .disabled(!canSelect(.discard, id: item.id, actions: actions))
                                    .accessibilityIdentifier("playx.backpack.discard.\(item.id)")
                            }
                        }
                    }
                }
            }
            if bag.items.isEmpty, bag.pending.isEmpty {
                CYEmptyStateView(systemImage: "backpack", title: "playx.backpack.noItems")
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("playx.backpack.noItems")
            }
        case .clues:
            if bag.clues.isEmpty {
                CYEmptyStateView(systemImage: "magnifyingglass", title: "playx.backpack.noClues")
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("playx.backpack.noClues")
            }
            ForEach(bag.clues) { clue in
                VStack(alignment: .leading, spacing: 4) {
                    if let n = clue.name { Text(verbatim: n).cyText(.cardTitle) } else { Text("playx.backpack.clue").cyText(.cardTitle) }
                    switch clue.scope {
                    case .publicAll: Text("playx.backpack.scope.public").cyText(.meta)
                    case .team: Text("playx.backpack.scope.team").cyText(.meta)
                    case .none: EmptyView()
                    }
                    if let content = clue.content { Text(verbatim: content).textSelection(.enabled) }
                    // MP theme-backpack.js:58: a clue with neither text nor images reads 暂无可显示的内容.
                    if clue.content == nil, !clue.blocks.contains(where: { $0.text != nil || $0.imageCount > 0 }) {
                        Text(copy("暂无可显示的内容", "Nothing to show yet")).cyText(.meta).foregroundStyle(.secondary)
                    }
                    PlayClueBlocks(blocks: clue.blocks, reader: imageReader)
                }
                .accessibilityIdentifier("playx.backpack.clue")
            }
        case .game:
            if let gameplay = gameplay ?? liveGameplay {
                gameTabContent(gameplay)
            } else {
                liveTasksState
            }
            if externalGamesEnabled {
                Section {
                    ExternalGameLibrarySection(store: externalGameStore ?? defaultExternalGameStore)
                }
            }
        }
    }

    /// The tasks tab before its read answered, after it failed, and on a team run.
    @ViewBuilder private var liveTasksState: some View {
        switch liveTasks {
        case .loading, .loaded:
            CYSkeleton(variant: .row, label: "playx.loading")
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("playx.backpack.game.loading")
        case .team:
            CYEmptyStateView(systemImage: "checklist", title: "playx.backpack.noTasks")
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("playx.backpack.noTasks")
        case .unavailable:
            CYEmptyStateView(systemImage: "checklist", title: "playx.backpack.tasksUnavailable")
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("playx.backpack.tasksUnavailable")
        case .failed(let message):
            CYInlineError(text: Text(verbatim: PlayServerReason.line(message, own: appLocalized("playx.backpack.gameUnavailable", locale: locale), locale: locale)), retryTitle: "playx.backpack.retry",
                          retryIdentifier: "playx.backpack.game.retry") { Task { liveTasks = .loading; await syncLiveGameplay() } }
        }
    }

    /// A row whose action only opens the task's stop. It is never sent to the server.
    static func opensStop(_ row: PlayThemeGameplayActionRow) -> Bool { ["OPEN_QUEST", "OPEN_OPERATION"].contains(row.operation) }

    /// The task actions this page can carry out. A stop opens only when the host passed `openStop` and the row names one.
    static func runsHere(_ row: PlayThemeGameplayActionRow, opensStops: Bool) -> Bool {
        opensStop(row) ? opensStops && row.nodeId != nil : true
    }

    private var taskChoice: Binding<PlayThemeTaskChoice?> {
        Binding(get: { (gameplay ?? liveGameplay).flatMap { PlayThemeTaskChoice(waitingOn: $0) } }, set: { value in
            guard value == nil, let gameplay = gameplay ?? liveGameplay else { return }
            gameplay.questChoice = nil; gameplay.costChoice = nil
        })
    }

    private func tapTask(_ row: PlayThemeGameplayActionRow, index: Int, gameplay: PlayThemeGameplayCoordinator) {
        if Self.opensStop(row) {
            if let nodeID = row.nodeId { openStop?(nodeID) }
            return
        }
        // An unconfirmed command is sent again as it was, so no new choice is asked for.
        guard gameplayFlow.pendingCommand == nil else {
            Task { await gameplayFlow.retry(client: runtimeGap?.client()) { await taskApplied($0, gameplay: gameplay) } }
            return
        }
        let tap = gameplay.tapGameplayAction(index: index)
        guard let operation = tap.immediateOperation, let content = tap.contentId else { return }
        startTask(.init(operation: operation, contentID: content, costOption: tap.costOption, choiceKey: tap.choiceKey), gameplay: gameplay)
    }

    private func confirmChoice(_ key: String) {
        guard let gameplay = gameplay ?? liveGameplay, let command = PlayThemeTaskChoice.confirm(key, on: gameplay) else { return }
        startTask(command, gameplay: gameplay)
    }

    private func startTask(_ command: PlayThemeTaskChoice.Command, gameplay: PlayThemeGameplayCoordinator) {
        Task {
            await gameplayFlow.start(operation: command.operation, contentID: command.contentID, costOption: command.costOption,
                                     choiceKey: command.choiceKey, view: gameplay.rawView, client: runtimeGap?.client(),
                                     applied: { await taskApplied($0, gameplay: gameplay) })
        }
    }

    private func taskApplied(_ receipt: PlayWireValue, gameplay: PlayThemeGameplayCoordinator) async {
        gameplay.applyView(receipt)
        await model.refresh()
        await syncLiveGameplay()
    }

    @ViewBuilder private func gameTabContent(_ gameplay: PlayThemeGameplayCoordinator) -> some View {
        if !gameplay.playerRunText.isEmpty || !gameplay.playerExitText.isEmpty {
            Section {
                Text(verbatim: [gameplay.playerRunText, gameplay.playerExitText].filter { !$0.isEmpty }.joined(separator: " · "))
                    .cyText(.bodyCompact)
                    .foregroundStyle(.secondary)
            }
        }
        if gameplay.challenge.awaitingChallenge {
            Section(copy("归零挑战", "Zero-HP Challenge")) {
                if !gameplay.challenge.challengeProgressText.isEmpty {
                    LabeledContent(gameplay.challenge.challengeProgressLabel, value: gameplay.challenge.challengeProgressText)
                }
                Text(verbatim: gameplay.challenge.challengeRestoreText)
                Text(verbatim: gameplay.challenge.challengeRetryText).cyText(.meta).foregroundStyle(.secondary)
                // Names only, and only the ones the route gave; a stop opens from the route page.
                ForEach(gameplay.challenge.challengeNodes.filter { node in gameplay.nodes.contains { $0.nodeId == node.nodeId } }, id: \.nodeId) { node in
                    Text(verbatim: node.name)
                }
            }
        }
        // MP theme-backpack.wxml:45-46: the latest recovery and task receipt lines above the task rows.
        if !gameplay.recoveryText.isEmpty || !gameplay.questReceiptText.isEmpty {
            Section {
                if !gameplay.recoveryText.isEmpty { Text(verbatim: gameplay.recoveryText).cyText(.meta) }
                if !gameplay.questReceiptText.isEmpty { Text(verbatim: gameplay.questReceiptText).cyText(.meta) }
            }
            .accessibilityIdentifier("playx.backpack.receipt")
        }
        if !gameplay.actionRows.isEmpty {
            // G8 tools_popups #36 (MP theme-backpack.wxml:47-48): the task rows carry no section title.
            Section {
                ForEach(Array(gameplay.actionRows.enumerated()), id: \.element.id) { idx, row in
                    VStack(alignment: .leading, spacing: 4) {
                        PlayItemRow {
                            Text(verbatim: row.title).cyText(.bodyMedium).frame(maxWidth: .infinity, alignment: .leading)
                            Text(verbatim: row.statusText).cyText(.meta).foregroundStyle(.secondary)
                        }
                        if !row.costText.isEmpty {
                            Text(verbatim: row.costText).cyText(.caption).foregroundStyle(.secondary)
                        }
                        if !row.proofText.isEmpty { Text(verbatim: row.proofText).cyText(.caption).foregroundStyle(.secondary) }
                        if !row.chargeNote.isEmpty { Text(verbatim: row.chargeNote).cyText(.caption).foregroundStyle(.secondary) }
                        if Self.runsHere(row, opensStops: openStop != nil) {
                            Button(row.actionLabel) { tapTask(row, index: idx, gameplay: gameplay) }
                            .frame(minHeight: CYSpacing.minTouchTarget)
                            .accessibilityIdentifier("playx.backpack.task.\(row.id)")
                            .disabled(!row.enabled || gameplayFlow.busy)
                            .accessibilityLabel(Text(verbatim: appJoinedPair(row.actionLabel, row.title, locale: locale)))
                        }
                    }
                }
            }
        } else if gameplay.plans.isEmpty && !gameplay.challenge.awaitingChallenge {
            // G8 tools_popups #36 (MP theme-backpack.wxml:49): 当前没有可用任务.
            CYEmptyStateView(systemImage: "checklist", title: "playx.backpack.noTasks")
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("playx.backpack.noTasks")
        }
        PlayThemeGameplayFlowSection(flow: gameplayFlow, view: gameplay.rawView, client: { runtimeGap?.client() },
                                     applied: { await taskApplied($0, gameplay: gameplay) })
        if !gameplay.plans.isEmpty {
            Section(copy("共同计划", "Shared Plans")) {
                ForEach(gameplay.plans) { plan in
                    VStack(alignment: .leading, spacing: 4) {
                        PlayItemRow {
                            Text(verbatim: plan.title).cyText(.bodyMedium).frame(maxWidth: .infinity, alignment: .leading)
                            Text(verbatim: plan.phaseText).cyText(.meta)
                        }
                        Text(verbatim: plan.teamCountText).cyText(.caption).foregroundStyle(.secondary)
                    }
                        .accessibilityElement(children: .combine)
                }
            }
        }
        if !gameplay.playerOperationRows.isEmpty {
            Section(copy("现场与队伍操作", "Player Operations")) {
                ForEach(gameplay.playerOperationRows) { op in
                    Button {
                        gameplay.openPlayerOperation(op.action)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: op.title).cyText(.bodyMedium)
                            Text(verbatim: op.caption).cyText(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    /// Personal (SOLO) theme state only: TEAM commands are not offered on this page.
    private func syncLiveGameplay() async {
        guard gameplay == nil else { return }
        guard let gap = runtimeGap, let client = gap.client() else { liveTasks = .unavailable; return }
        let read = await PlayThemeTasksRead.read(client: client, topicID: gap.topicID, activityID: gap.activityID)
        guard !Task.isCancelled else { return }
        guard case .loaded(let raw) = read else {
            if case .failed(let message) = read { liveTasks = .failed(message) }
            return
        }
        guard raw["scope"].text != "TEAM" else { liveTasks = .team; return }
        liveTasks = .loaded
        if let liveGameplay { liveGameplay.applyView(raw) } else { liveGameplay = PlayThemeGameplayCoordinator(rawView: raw) }
    }

    private func copy(_ chinese: String, _ english: String) -> String {
        locale.language.languageCode?.identifier == "zh" ? chinese : english
    }
    private func itemName(_ value: PlayThemeBackpack.ValueName) -> String {
        switch value {
        case .server(let text): return text
        case .hp: return copy("生命值", "Health")
        case .luck: return copy("幸运值", "Luck")
        case .actions: return copy("行动次数", "Actions")
        case .genericNumber: return copy("数值", "Value")
        case .genericSupply: return copy("物资", "Supply")
        }
    }
    private func operationName(_ value: PlayThemeBackpackOperation) -> String {
        switch value { case .use: return copy("使用", "Use"); case .discard: return copy("丢弃", "Discard"); case .receive: return copy("领取", "Receive") }
    }
    private func canSelect(_ operation: PlayThemeBackpackOperation, id: String, actions: PlayThemeBackpackActions) -> Bool {
        actions.canStart && actions.facts?.allows(operation, contentID: id, completedReceiveAccepted: actions.completedReceiveAccepted) == true
    }
    private func openReview(_ operation: PlayThemeBackpackOperation, id: String, name: String, actions: PlayThemeBackpackActions) {
        guard canSelect(operation, id: id, actions: actions), let facts = actions.facts else { return }
        discardQuantities = [:]; actionError = nil
        selection = .init(operation: operation, contentID: id, name: name, sessionID: facts.sessionID, version: facts.version)
    }
    private func reviewIsCurrent(_ choice: ActionSelection, actions: PlayThemeBackpackActions) -> Bool {
        canSelect(choice.operation, id: choice.contentID, actions: actions) &&
            actions.facts?.sessionID == choice.sessionID && actions.facts?.version == choice.version
    }
    /// MP cy-inline-error + 确认重试: one system state with its own retry, the reason as the description.
    @ViewBuilder private func failureState(_ message: String?) -> some View {
        ContentUnavailableView {
            Label("mp.common.loadFailed", systemImage: PlayOfflineLine.isOffline ? "wifi.slash" : "exclamationmark.triangle")
                .accessibilityIdentifier("playx.backpack.failed")
        } description: {
            if let detail = PlayOfflineLine.detail { Text(detail) }
            else if let message = PlayServerReason.sentence(message, locale: locale) { Text(verbatim: message) }
        } actions: { CYStateActions {
            Button("playx.backpack.retry") { Task { await reloadAll() } }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("playx.backpack.retry")
        } }
        .listRowBackground(Color.clear)
    }
    @ViewBuilder private func actionStatus(_ actions: PlayThemeBackpackActions) -> some View {
        Section {
            if !actions.isCurrent {
                Text(copy("账号或游玩状态已变化，请返回后重新进入。", "Your account or play session changed. Go back and open this page again."))
                    .accessibilityIdentifier("playx.backpack.action.stale")
            } else {
            switch actions.phase {
            case .idle, .ready, .reviewing: EmptyView()
            case .loading:
                CYSkeleton(variant: .row, labelText: Text(verbatim: copy("背包加载中", "Loading backpack")))
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("playx.backpack.action.loading")
            case .sending: ProgressView(copy("正在确认操作结果", "Confirming the result"))
            case .active:
                // MP theme-backpack.js:120/243/473.
                Text(copy("请先确认上一条操作", "Confirm the previous action first"))
                    .accessibilityIdentifier("playx.backpack.action.active")
            case .unknown:
                Text(copy("上一次操作待确认", "Your last action isn’t confirmed yet"))
                    .accessibilityIdentifier("playx.backpack.action.unknown")
                Text(copy("重新提交只会完成这一次操作，不会重复执行。", "Submitting again only completes this action. It won’t run twice."))
                    .cyText(.bodyCompact)
                Button(copy("重新提交", "Submit again")) { Task { await actions.recover() } }
                    .disabled(!actions.canRecover).accessibilityIdentifier("playx.backpack.action.recover")
            case .storageUnavailable:
                Text(copy("无法安全保存操作，暂不能提交。请稍后刷新。", "The action cannot be saved safely. Submission is unavailable. Try refreshing later."))
                    .accessibilityIdentifier("playx.backpack.action.storageUnavailable")
            case .unavailable:
                Text(copy("背包操作暂不可用，请稍后再试。", "Backpack actions aren’t available right now. Try again later."))
                    .accessibilityIdentifier("playx.backpack.action.unavailable")
            case .stale:
                Text(copy("账号或游玩状态已变化，请返回后重新进入。", "Your account or play session changed. Go back and open this page again."))
                    .accessibilityIdentifier("playx.backpack.action.stale")
            case .failed(let message):
                Text(verbatim: PlayServerReason.line(message, own: copy("背包暂未加载，点击重试", "Backpack unavailable. Refresh to try again."), locale: locale))
                    .accessibilityIdentifier("playx.backpack.action.failed")
            }
            if let command = actions.pendingCommand, actions.isCurrent {
                Text(verbatim: operationName(command.operation))
                    .cyText(.bodyCompact).accessibilityIdentifier("playx.backpack.action.original")
            }
            if actions.lastConfirmedOperation == .receive, actions.isCurrent {
                Text(copy("待领奖励已领取", "Pending reward received")).accessibilityIdentifier("playx.backpack.action.received")
            } else if actions.lastConfirmedOperation != nil, actions.isCurrent {
                Text(copy("操作已确认", "Action confirmed")).accessibilityIdentifier("playx.backpack.action.confirmed")
            }
            if actions.facts?.hasReservedSupplies == true {
                Text(copy("当前任务已预留物资，请先完成或取消任务", "The current task has reserved supplies. Complete or cancel it first."))
                    .accessibilityIdentifier("playx.backpack.action.reserved")
            }
            if actions.facts?.status == "COMPLETED", !actions.completedReceiveAccepted {
                Text(copy("本局待领奖励现在不能领取。", "Rewards from this run can’t be claimed right now."))
                    .accessibilityIdentifier("playx.backpack.action.completedUnavailable")
            }
            Button(copy("刷新背包", "Refresh backpack")) { Task { await model.refresh() } }
                .disabled(actions.phase == .sending || actions.phase == .loading)
                .accessibilityIdentifier("playx.backpack.action.refresh")
            }
        }
    }
    private func actionReview(_ choice: ActionSelection) -> some View {
        NavigationStack {
            ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                LiquidFormSection {
                    if model.actions?.isCurrent == true {
                        Text(verbatim: choice.name)
                        Text(verbatim: operationName(choice.operation))
                    }
                    if choice.operation == .discard {
                        Text(copy("将丢弃 1 件持有物资，请确认后继续。", "This discards one held item. Confirm to continue."))
                    }
                    if let error = actionError {
                        Text(verbatim: error).foregroundStyle(CYColor.dangerText)
                            .cyErrorShake(trigger: error)
                    }
                }
                if let actions = model.actions, actions.isCurrent {
                    if actions.facts?.status == "COMPLETED", choice.operation == .receive,
                       let bag = actions.facts?.backpack {
                        // G8 tools_popups #37 (MP theme-backpack.wxml:88-89): 领取待领奖励 sheet copy.
                        Text("playx.backpack.claim.ended")
                        LiquidFormSection {
                            Text("playx.backpack.claim.recheck").cyText(.meta).foregroundStyle(.secondary)
                        }
                        LiquidFormSection("playx.backpack.claim.discardSection") {
                            ForEach(bag.items) { item in
                                if let quantity = item.quantity, quantity > 0 {
                                    Stepper(value: Binding(get: { discardQuantities[item.id] ?? 0 }, set: { discardQuantities[item.id] = $0 }), in: 0...quantity) {
                                        Text(verbatim: itemName(item.name) + " · " + String(discardQuantities[item.id] ?? 0) + " / " + String(quantity))
                                            .cyNumericRoll(Double(discardQuantities[item.id] ?? 0))
                                    }
                                    .disabled(actions.facts?.canDiscardOwned != true || !reviewIsCurrent(choice, actions: actions))
                                    .accessibilityLabel(Text(verbatim: itemName(item.name)))
                                    .accessibilityValue(Text("a11y.value.ofTotal \(discardQuantities[item.id] ?? 0) \(quantity)"))
                                    .accessibilityIdentifier("playx.backpack.claim.discard.\(item.id)")
                                }
                            }
                        }
                    }
                    if !reviewIsCurrent(choice, actions: actions) {
                        Text(copy("状态已变化，请关闭后重新确认。", "The state changed. Close this review and confirm again."))
                            .accessibilityIdentifier("playx.backpack.action.reviewStale")
                    }
                    Button(isPendingClaim(choice) ? appLocalized("playx.backpack.claim.confirm", locale: locale) : copy("确认", "Confirm"),
                           role: choice.operation == .discard ? .destructive : nil) {
                        guard reviewIsCurrent(choice, actions: actions) else { return }
                        do {
                            let discarded: [PlayThemeBackpackDiscard]? = actions.facts?.status == "COMPLETED" && choice.operation == .receive
                                ? (actions.facts?.backpack.items ?? []).compactMap { item in
                                    let quantity = discardQuantities[item.id] ?? 0
                                    return quantity > 0 ? PlayThemeBackpackDiscard(itemID: item.id, quantity: quantity) : nil
                                } : nil
                            try actions.begin(choice.operation, contentID: choice.contentID, discardOwned: discarded)
                            selection = nil
                            Task { await actions.confirm() }
                        } catch { actionError = copy("状态已变化，请关闭后重新确认。", "The state changed. Close this review and confirm again.") }
                    }
                    .buttonStyle(CYDSButtonStyle(kind: choice.operation == .discard ? .destructive : .primary, isLoading: actions.phase == .sending))
                    .disabled(!reviewIsCurrent(choice, actions: actions))
                    .accessibilityIdentifier("playx.backpack.action.confirm")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
            }
            .cyLiquidCanvas()
            .navigationTitle(isPendingClaim(choice) ? appLocalized("playx.backpack.claim.title", locale: locale) : copy("确认操作", "Confirm action"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(copy("取消", "Cancel")) { selection = nil }.accessibilityIdentifier("playx.backpack.action.cancel")
                }
            }
        }
    }

    /// MP 领取待领奖励 (`themePendingClaim`): a pending reward claimed after the run ended.
    private func isPendingClaim(_ choice: ActionSelection) -> Bool {
        choice.operation == .receive && model.actions?.facts?.status == "COMPLETED"
    }

    @ViewBuilder private func zeroSection(_ zero: PlayThemeBackpack.ZeroHP, hp: PlayThemeBackpack.ValueName, hasResult: Bool = false) -> some View {
        Section {
            Text(LocalizedStringKey("playx.backpack.zeroPolicy." + (zero.policy.flatMap { ["WAIT", "CHALLENGE", "STEPS", "BLOCK_HP_COST", "BLOCK_PAID", "THEME_FAIL"].contains($0) ? $0 : nil } ?? "OTHER")))
                .cyText(.cardTitle)
            HStack { name(hp); Text("playx.backpack.zero") }
            if let message = zero.message { Text(verbatim: message) }
            if let progress = zero.progress, let required = zero.required {
                // MP theme-backpack.wxml:20: 完整挑战次数 (CHALLENGE) or 恢复步数, then N / M and the meter.
                ProgressView(value: Double(min(progress, required)), total: Double(required)) {
                    LabeledContent {
                        Text(verbatim: "\(progress) / \(required)")
                            .cyNumericRoll(Double(progress))
                            .accessibilityLabel(Text("a11y.value.ofTotal \(progress) \(required)"))
                    } label: {
                        Text(LocalizedStringKey(zero.policy == "CHALLENGE" ? "playx.backpack.zero.challengeCount" : "playx.backpack.zero.steps"))
                    }
                }
            }
            zeroRecovery(zero)
            // MP :31 刷新 / 等待同步 when no sync is offered and there is no result yet (WeChat Run rows are N/A on iOS).
            if !zero.canSync && !hasResult {
                Button { Task { await model.refresh() } } label: { Text("playx.backpack.zero.refresh") }
                    .accessibilityIdentifier("playx.backpack.zero.refresh")
            }
            if hasResult, let resultDestination {
                NavigationLink { resultDestination() } label: { Text("playx.backpack.zero.result") }
                    .accessibilityIdentifier("playx.backpack.zero.result")
            }
        }
        .accessibilityIdentifier("playx.backpack.zeroHP")
        // ZEROHP-r11-1: at the deadline the state is re-synced once; the server still decides (MP theme-backpack.js:103-110).
        .task(id: zero.deadlineAt) {
            guard zero.canSync, let left = zero.secondsLeft() else { return }
            if left > 0 { try? await Task.sleep(nanoseconds: UInt64(left) * 1_000_000_000) }
            guard !Task.isCancelled else { return }
            await syncZeroHP()
        }
    }

    /// ZEROHP-r11-1: countdown (an estimate) and 同步恢复状态. MP pages/play/theme-backpack.wxml:17-30,
    /// utils/theme-backpack.js:100-115. STEPS recovery (WeRun) is WeChat-only, so only its policy text shows here.
    @ViewBuilder private func zeroRecovery(_ zero: PlayThemeBackpack.ZeroHP) -> some View {
        if zero.deadlineAt != nil {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let left = zero.secondsLeft(now: context.date) ?? 0
                Group {
                    if left > 0 { Text("playx.backpack.zeroCountdown \(left / 60) \(left % 60)") }
                    else { Text("playx.backpack.zeroDue") }
                }
                .cyNumericRoll(Double(left))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.updatesFrequently)
            }
            .accessibilityIdentifier("playx.backpack.zeroCountdown")
        }
        if zero.canSync {
            CYSubmitButton("playx.backpack.zeroSync", doneTitle: "playx.backpack.zeroSync", phase: zeroSyncPhase) {
                Task { await syncZeroHP() }
            }
            .disabled(zeroSyncBusy)
            .accessibilityLabel(Text("playx.backpack.zeroSync"))
            .accessibilityIdentifier("playx.backpack.zeroSync")
        }
        if let zeroSyncError { Text(verbatim: zeroSyncError).foregroundStyle(CYColor.dangerText) }
    }

    /// `ZERO_HP_SYNC` on `api/play/theme/gameplay-action` (SOLO). An unknown result keeps the command for an exact resend.
    private func syncZeroHP() async {
        guard !zeroSyncBusy else { return }
        guard let gap = runtimeGap, let client = gap.client() else { zeroSyncNotSent(); return }
        var command = zeroSyncCommand
        if command == nil {
            var raw = (gameplay ?? liveGameplay)?.rawView
            if raw?["sessionId"].playPositiveID == nil { raw = await gap.themeState() }
            guard let raw else { zeroSyncNotSent(); return }
            command = PlayThemeGameplayExchange.zeroHPSyncCommand(view: raw, actionID: PlayThemeGameplayExchange.newActionID())
        }
        guard let command else { zeroSyncNotSent(); return }
        zeroSyncCommand = command
        zeroSyncBusy = true
        zeroSyncPhase = .working
        zeroSyncError = nil
        let outcome = await PlayThemeGameplayExchange.action(client: client, command: command)
        zeroSyncBusy = false
        switch outcome {
        case .applied(let receipt):
            zeroSyncCommand = nil
            zeroSyncPhase = .done
            (gameplay ?? liveGameplay)?.applyView(receipt)
            await model.refresh()
            await syncLiveGameplay()
        case .rejected(let message):
            zeroSyncCommand = nil
            zeroSyncPhase = .failed
            zeroSyncError = PlayServerReason.line(message, own: appLocalized("i18nR3.actionFailed", locale: locale), locale: locale)
            await model.refresh()
        case .notedUnknown(let message):
            zeroSyncPhase = .failed
            zeroSyncError = PlayServerReason.line(message, own: appLocalized("playx.backpack.zeroUnknown", locale: locale), locale: locale)
        case .unknown:
            zeroSyncPhase = .failed
            zeroSyncError = appLocalized("playx.backpack.zeroUnknown", locale: locale)
        }
    }

    /// Nothing went out (signed out, or the run could not be read): the button says so instead of doing nothing.
    private func zeroSyncNotSent() {
        zeroSyncPhase = .failed
        zeroSyncError = appLocalized("i18nR3.actionFailed", locale: locale)
    }

    private func name(_ value: PlayThemeBackpack.ValueName) -> Text {
        switch value {
        case .server(let text): return Text(verbatim: text)
        case .hp: return Text("playx.themeRecords.hp")
        case .luck: return Text("playx.themeRecords.luck")
        case .actions: return Text("playx.themeRecords.actions")
        case .genericNumber: return Text("playx.backpack.genericNumber")
        case .genericSupply: return Text("playx.backpack.genericSupply")
        }
    }
    private func effect(_ effect: PlayThemeBackpack.Item.Effect) -> Text {
        switch effect {
        case .stat(let stat, let delta): return name(stat) + Text(verbatim: delta > 0 ? " +\(delta)" : " \(delta)")
        case .text(let text): return Text(verbatim: text)
        case .carried: return Text("playx.backpack.carriedSupply")
        }
    }
}

/// The tasks tab's read of the personal theme state. A refusal keeps the server's sentence.
enum PlayThemeTasksRead: Equatable {
    case failed(String?)
    case loaded(PlayWireValue)

    static func read(client: PlayRuntimeClient, topicID: Int, activityID: Int?) async -> PlayThemeTasksRead {
        var query = ["topicId": String(topicID)]
        if let activityID { query["activityId"] = String(activityID) }
        guard let response = try? await client.get("api/play/theme/state", query: query) else { return .failed(nil) }
        guard response.ok, response.data.object != nil else { return .failed(response.msg) }
        return .loaded(response.data)
    }
}

/// A task that waits for the player's choice of outcome (`questChoice`) or cost (`costChoice`), as the server sent them.
struct PlayThemeTaskChoice: Identifiable, Equatable {
    struct Option: Identifiable, Equatable {
        let id: Int
        let key: String
        let title: String
        let details: [String]
        let enabled: Bool
    }
    struct Command: Equatable {
        let operation: String
        let contentID: String
        let costOption: Int?
        let choiceKey: String?
    }
    let row: PlayThemeGameplayActionRow
    let options: [Option]
    let selected: String
    let isOutcome: Bool
    var id: String { row.id }

    @MainActor init?(waitingOn gameplay: PlayThemeGameplayCoordinator) {
        if let quest = gameplay.questChoice {
            row = quest.row; selected = quest.selected; isOutcome = true
            options = quest.row.choices.enumerated().map { index, item in
                Option(id: index, key: item.choiceKey, title: item.label, details: [item.description, item.costText].filter { !$0.isEmpty },
                       enabled: item.enabled && !item.choiceKey.isEmpty)
            }
        } else if let cost = gameplay.costChoice {
            row = cost.row; selected = String(cost.selected); isOutcome = false
            options = cost.row.costOptions.map { item in
                Option(id: item.index, key: String(item.index), title: item.label,
                       details: [item.amountText, item.affordable ? "" : item.shortfallText].filter { !$0.isEmpty }, enabled: item.affordable)
            }
        } else { return nil }
    }

    /// Takes the waiting choice off the coordinator once: a second tap finds nothing to send.
    @MainActor static func confirm(_ key: String, on gameplay: PlayThemeGameplayCoordinator) -> Command? {
        guard let choice = PlayThemeTaskChoice(waitingOn: gameplay), gameplay.actionRows.contains(choice.row),
              choice.options.contains(where: { $0.key == key && $0.enabled }) else { return nil }
        if choice.isOutcome {
            gameplay.selectQuestChoice(key)
            return gameplay.confirmQuestChoice().map { Command(operation: $0.operation, contentID: $0.contentId, costOption: nil, choiceKey: $0.choiceKey) }
        }
        guard let index = Int(key) else { return nil }
        gameplay.selectCostOption(index)
        return gameplay.confirmCostChoice().map { Command(operation: $0.operation, contentID: $0.contentId, costOption: $0.costOption, choiceKey: nil) }
    }
}

@MainActor private struct PlayThemeTaskChoiceSheet: View {
    let choice: PlayThemeTaskChoice
    /// False once a newer read changed the task under the open sheet.
    let offered: Bool
    let confirm: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var selected: String

    init(choice: PlayThemeTaskChoice, offered: Bool, confirm: @escaping (String) -> Void) {
        self.choice = choice; self.offered = offered; self.confirm = confirm
        _selected = State(initialValue: choice.selected)
    }

    private var canConfirm: Bool { offered && choice.options.contains { $0.key == selected && $0.enabled } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.section) {
                    Text(verbatim: choice.row.title).cyText(.cardTitle).accessibilityAddTraits(.isHeader)
                    LiquidFormSection { ForEach(choice.options) { optionRow($0) } }
                    if !offered {
                        Text("playx.backpack.choice.changed").foregroundStyle(CYColor.dangerText)
                            .accessibilityIdentifier("playx.backpack.choice.changed")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .cyLiquidCanvas()
            .cyBottomCTA {
                Button("playx.backpack.choice.confirm") { confirm(selected) }
                    .buttonStyle(CYDSButtonStyle(kind: .primary))
                    .disabled(!canConfirm)
                    .accessibilityIdentifier("playx.backpack.choice.confirm")
            }
            .navigationTitle(Text(choice.isOutcome ? "playx.backpack.choice.outcome" : "playx.backpack.choice.cost"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.cancel") { dismiss() }.accessibilityIdentifier("playx.backpack.choice.cancel")
                }
            }
        }
    }

    private func optionRow(_ option: PlayThemeTaskChoice.Option) -> some View {
        let isSelected = option.enabled && option.key == selected
        return Button { selected = option.key } label: {
            HStack(spacing: CYSpacing.sm) {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    Text(verbatim: option.title).cyText(.bodyMedium)
                    ForEach(Array(option.details.enumerated()), id: \.offset) { _, line in
                        Text(verbatim: line).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle").accessibilityHidden(true)
            }
            .foregroundStyle(option.enabled ? CYColor.textPrimary : CYColor.textTertiary)
            .frame(minHeight: CYSpacing.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!option.enabled || !offered)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("playx.backpack.choice.\(option.id)")
    }
}

/// The texts and pictures of a clue, on the personal and the team backpack.
@MainActor struct PlayClueBlocks: View {
    let blocks: [PlayThemeBackpack.Clue.Block]
    let reader: (any RetainedPublicImageReading)?
    var body: some View {
        ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
            if let source = block.source { Text(verbatim: source).cyText(.meta).foregroundStyle(.secondary) }
            if let text = block.text { Text(verbatim: text).textSelection(.enabled) }
            if !block.images.isEmpty {
                if let reader, reader.enabled { PlayCluePictures(sources: block.images, reader: reader) }
                else { Text("playx.backpack.clueImages \(block.imageCount)").cyText(.meta) }
            }
        }
    }
}

@MainActor private struct PlayCluePictures: View {
    let sources: [String]
    let reader: any RetainedPublicImageReading
    @State private var opened: Opened?
    private struct Opened: Identifiable { let id: Int }
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: CYSpacing.sm)], spacing: CYSpacing.sm) {
            ForEach(Array(sources.enumerated()), id: \.offset) { index, raw in
                PlayCluePicture(raw: raw, position: Text("carousel.position \(index + 1) \(sources.count)"), reader: reader) { opened = Opened(id: index) }
            }
        }
        .cyFullScreenCover(item: $opened) { picture in
            NativeMediaGallery(snapshot: .init(sources: sources, selectedIndex: picture.id), titleKey: "playx.backpack.tab.clues", reader: reader)
        }
    }
}

@MainActor private struct PlayCluePicture: View {
    let raw: String
    let position: Text
    let reader: any RetainedPublicImageReading
    let open: () -> Void
    @State private var image: UIImage?
    @State private var loadedRaw: String?
    @State private var failed = false
    /// The host is not approved: a plain placeholder, without a Retry that cannot work.
    @State private var refused = false
    @State private var attempt = 0
    private struct Request: Hashable { let raw: String; let attempt: Int }
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous).fill(CYColor.bgElevated)
            if let image, loadedRaw == raw {
                Button(action: open) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxWidth: .infinity, minHeight: 96, maxHeight: 160).contentShape(Rectangle())
                }
                .accessibilityLabel(Text("media.destination.openImage"))
                .accessibilityValue(position)
                .accessibilityIdentifier("playx.backpack.cluePicture")
            } else if refused {
                Image(systemName: "photo").foregroundStyle(CYColor.textSecondary)
                    .accessibilityLabel(Text("media.destination.failed")).accessibilityValue(position)
                    .accessibilityIdentifier("playx.backpack.cluePicture.refused")
            } else if failed {
                Button { attempt += 1 } label: {
                    VStack(spacing: CYSpacing.xs) {
                        Image(systemName: "photo").accessibilityHidden(true)
                        Text("media.destination.failed")
                        Text("action.retry").underline()
                    }
                    .cyText(.meta).foregroundStyle(CYColor.textSecondary).multilineTextAlignment(.center)
                    .padding(CYSpacing.xs)
                    .frame(maxWidth: .infinity, minHeight: 96).contentShape(Rectangle())
                }
                .accessibilityValue(position)
                .accessibilityIdentifier("playx.backpack.cluePicture.retry")
            } else {
                ProgressView().accessibilityLabel(Text("square.imageLoading"))
            }
        }
        // Each picture takes its own tap; a List would give the whole row to the first button.
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, minHeight: 96)
        .clipShape(RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
        .task(id: Request(raw: raw, attempt: attempt)) { await load() }
    }

    private func load() async {
        if image != nil, loadedRaw == raw { return }
        image = nil; failed = false; refused = false
        guard let url = URL(string: raw) else { refused = true; return }
        do {
            let clean = try RetainedImageSanitizer.sanitize(try await reader.image(url: url))
            try Task.checkCancellation()
            guard let decoded = UIImage(data: clean.jpeg) else { failed = true; return }
            loadedRaw = raw; image = decoded
        } catch RetainedImageFailure.disabled {
            refused = true
        } catch { if !Task.isCancelled { failed = true } }
    }
}

#if DEBUG
#Preview("Backpack · dark (player)") { PlayThemeBackpackFixtureHost().preferredColorScheme(.dark) }
#Preview("Backpack · light sanity") { PlayThemeBackpackFixtureHost().preferredColorScheme(.light) }
#endif

/// Liquid Dark stand-in for a `Form` `Section`: optional 13 pt text2 header, one `CYGroupedCard`, optional meta footer (std-refs §6).
private struct LiquidFormSection<Header: View, Content: View, Footer: View>: View {
    private let header: Header
    private let content: Content
    private let footer: Footer
    init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header, @ViewBuilder footer: () -> Footer) {
        self.header = header(); self.content = content(); self.footer = footer()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            header.cyText(.label).foregroundStyle(CYDS.Tone.text2)
            CYGroupedCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            footer.cyText(.meta).foregroundStyle(CYDS.Tone.text2)
        }
    }
}

extension LiquidFormSection where Header == EmptyView, Footer == EmptyView {
    init(@ViewBuilder content: () -> Content) { self.init(content: content, header: { EmptyView() }, footer: { EmptyView() }) }
}

extension LiquidFormSection where Header == Text, Footer == EmptyView {
    init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { Text(titleKey) }, footer: { EmptyView() })
    }
    @_disfavoredOverload
    init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { Text(title) }, footer: { EmptyView() })
    }
}

extension LiquidFormSection where Header == EmptyView {
    init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(content: content, header: { EmptyView() }, footer: footer)
    }
}

extension LiquidFormSection where Footer == EmptyView {
    init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header) {
        self.init(content: content, header: header, footer: { EmptyView() })
    }
}
