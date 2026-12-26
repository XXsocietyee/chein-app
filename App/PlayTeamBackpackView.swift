import L19Games
import SwiftUI

/// One page's TEAM read and what is open on it.
@MainActor @Observable final class PlayTeamBackpackPage {
    private(set) var read: PlayTeamBackpackRead = .hidden
    private(set) var help: PlayCoopHelpFlow?
    var tradeForm: PlayThemeTradeForm?
    /// The last read failed and the snapshot from before it is still shown.
    private(set) var refreshFailed = false
    /// The server's sentence with that failure, when it sent one.
    private(set) var refreshMessage: String?
    private var ownerID: Int?
    /// The names of the route's stops, set by a host that knows them: a team task and an exchange name only their stop's id.
    @ObservationIgnored var stops: [PlayThemeRouteNodeRef] = []

    init(read: PlayTeamBackpackRead = .hidden) { self.read = read }

    /// True while a TEAM snapshot is shown, so the host hides its personal projection (`scope === 'TEAM'` wins).
    var active: Bool { if case .loaded = read { return true }; return false }

    /// 归零 of the shown snapshot.
    var zero: PlayThemeBackpack.ZeroHP? { if case .loaded(let snapshot) = read { return snapshot.backpack.zeroHP }; return nil }

    func reload(_ gap: PlayRuntimeGapProduction?) async { _ = await reread(gap) }

    /// The snapshot this read brought. Nil when it brought none, also while an older one stays on screen.
    func reread(_ gap: PlayRuntimeGapProduction?) async -> PlayTeamBackpackSnapshot? {
        guard let gap, let activityID = gap.activityID, let client = gap.client() else { return take(.hidden, activityID: 0, ownerID: nil) }
        let owner = gap.ownerID
        let next = await PlayTeamBackpackRead.read(client: client, activityID: activityID)
        guard !Task.isCancelled else { return nil }
        return take(next, activityID: activityID, ownerID: owner)
    }

    /// A failed read keeps the snapshot of the same run and player, and says so above it.
    @discardableResult
    func take(_ next: PlayTeamBackpackRead, activityID: Int, ownerID: Int?) -> PlayTeamBackpackSnapshot? {
        if case .failed(let message) = next, case .loaded(let held) = read, held.activityID == activityID, self.ownerID == ownerID {
            refreshFailed = true; refreshMessage = message
            return nil
        }
        read = next; self.ownerID = ownerID
        refreshFailed = false; refreshMessage = nil
        if case .loaded(let snapshot) = next { return snapshot }
        return nil
    }

    func openHelp(_ flow: PlayCoopHelpFlow) {
        guard help == nil else { return }
        help = flow
        Task { await flow.open() }
    }

    /// Only a use or a skip in flight (`busyLevel`) keeps the sheet; the first read never does. True asks for a new
    /// read: the question was skipped, or its team state had changed.
    func closeHelp() -> Bool {
        guard let flow = help, flow.busyLevel == nil else { return false }
        help = nil
        return flow.finished || flow.issue == .stale
    }
}

/// The read and the sheets of `PlayTeamBackpackSections`, on the page's List itself.
@MainActor struct PlayTeamBackpackHost: ViewModifier {
    @Bindable var page: PlayTeamBackpackPage
    @Environment(\.playRuntimeGap) private var runtimeGap
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .task(id: runtimeGap?.activityID) { await page.reload(runtimeGap) }
            .onChange(of: scenePhase) { _, phase in if phase == .active { Task { await page.reload(runtimeGap) } } }
            // When the recovery time is up the server is asked once; it alone says whether the value is back.
            .task(id: page.zero?.deadlineAt) {
                guard let left = page.zero?.secondsLeft() else { return }
                if left > 0 { try? await Task.sleep(nanoseconds: UInt64(left) * 1_000_000_000) }
                guard !Task.isCancelled else { return }
                await page.reload(runtimeGap)
            }
            .cySheet(item: Binding(get: { page.help.map(HelpSheetID.init) }, set: { if $0 == nil { closeHelp() } })) { _ in
                if let help = page.help {
                    PlayCoopHelpSheet(flow: help) { closeHelp() }
                        .cyDomainSheet(detents: [.half, .full])
                }
            }
            .cySheet(item: Binding(get: { page.tradeForm.map { TradeSheetID(key: $0.tradeKey) } }, set: { if $0 == nil { page.tradeForm = nil } })) { _ in
                if case .loaded(let snapshot) = page.read, let form = page.tradeForm {
                    PlayTeamTradePreviewSheet(form: form, snapshot: snapshot, client: { runtimeGap?.client() },
                                              reload: { await page.reread(runtimeGap) })
                        .cyDomainSheet(detents: [.half, .full])
                }
            }
    }

    private struct HelpSheetID: Identifiable { let id: String; init(_ flow: PlayCoopHelpFlow) { id = flow.questKey } }
    private struct TradeSheetID: Identifiable { let key: String; var id: String { key } }

    private func closeHelp() {
        if page.closeHelp() { Task { await page.reload(runtimeGap) } }
    }
}

/// TEAM theme backpack on a ROUTE team run (`theme-backpack.wxml` with `themeBag.scope === 'TEAM'`).
/// Read from `GET api/game/session/view` (PLAYER perspective) through the G1 production binding.
/// It offers the two non-command player calls the mini-program makes from this sheet: the shared help
/// sheet on a QUEST row (`POST api/play/help/shared`) and the trade preview (`POST api/game/session/shared/preview`).
/// Quest actions and trade open/confirm/cancel are TEAM commands (`api/game/session/command`). The player grant
/// admits only the item commands there (`PlayTeamItemCommandBody.actions`), so no button for them is drawn.
/// Draws rows only. The read and the two sheets live on `PlayTeamBackpackHost`: inside a List a view that draws no row
/// never runs its `.task` (games-1223 #2), so a team run never got its team backpack from here.
@MainActor struct PlayTeamBackpackSections: View {
    let page: PlayTeamBackpackPage
    /// The personal read failed too (the host already shows that one failure with its retry), or the run is not a team's.
    var hidesFailure = false
    /// The play page's picture reader. Nil shows how many pictures a clue has.
    var imageReader: (any RetainedPublicImageReading)? = nil
    var part = Part.all
    @Environment(\.playRuntimeGap) private var runtimeGap
    @Environment(\.locale) private var locale
    /// The live page's way to a stop. Nil (every other host) draws no 打开任务.
    @Environment(\.l19OpenStop) private var openStop

    /// `PlayTeamBackpackView` draws the items itself, with their commands, between the other two parts.
    enum Part { case all, status, tasksAndClues }

    var body: some View {
        switch page.read {
        case .hidden: EmptyView()
        case .failed(let message):
            // mp-states r3 (MP pages/play/theme-backpack.wxml:16 cy-inline-error title + retry): one failure state, retry inside.
            if !hidesFailure, part != .tasksAndClues {
                Section {
                    PlayTeamBackpackFailure(message: PlayServerReason.sentence(message, locale: locale)) { Task { await page.reload(runtimeGap) } }
                }.accessibilityIdentifier("playTeam.failed")
            }
        case .loaded(let snapshot):
            if page.refreshFailed, part == .all || (part == .status && !hidesFailure) {
                Section {
                    CYInlineError(text: Text(verbatim: PlayServerReason.line(page.refreshMessage, own: appLocalized("play.refreshFailed", locale: locale), locale: locale)),
                                  retryTitle: "playx.backpack.retry", retryIdentifier: "playTeam.refreshRetry") { Task { await page.reload(runtimeGap) } }
                }
            }
            if part != .tasksAndClues { status(snapshot) }
            if part == .all { things(snapshot.backpack) }
            if part != .status { tasks(snapshot) }
            if part == .all { tradeSection(snapshot) }
            if part != .status { clues(snapshot.backpack) }
        }
    }

    /// MP theme-player-ops.js `runText` / `exitText`: why nothing can be done now. Nil while the run goes on as usual.
    static func runLine(_ view: PlayWireValue) -> String? {
        let exit = PlayThemePlayerOpsRules.exitText(view)
        if !exit.isEmpty { return exit }
        let state = view["run"]["operationStatus"].text
        guard state == "INTERRUPTED" || state == "CANCELLED" || (state == "PAUSED" && view["run"]["authorityMode"].text == "ONLINE") else { return nil }
        let line = PlayThemePlayerOpsRules.runText(view)
        return line.isEmpty ? nil : line
    }

    @ViewBuilder private func status(_ snapshot: PlayTeamBackpackSnapshot) -> some View {
        let bag = snapshot.backpack
        if let line = Self.runLine(snapshot.view) {
            Section { Text(verbatim: line).accessibilityIdentifier("playTeam.run") }
        }
        Section {
            LabeledContent { Text("playx.backpack.slots \(bag.used) \(bag.capacity)").cyText(.numericBody).accessibilityLabel(Text("playx.backpack.slots.a11y \(bag.used) \(bag.capacity)")) } label: { Text("playTeam.load") }
            ForEach(bag.values, id: \.key) { row in
                LabeledContent {
                    Text(verbatim: row.max.map { "\(row.value) / \($0)" } ?? row.value).cyText(.numericBody)
                        .accessibilityLabel(row.max.map { Text("a11y.value.ofTotalText \(row.value) \($0)") } ?? Text(verbatim: row.value))
                } label: {
                    HStack { valueName(row.name); if row.zero { Text("playx.backpack.zero").foregroundStyle(CYColor.dangerText) } }
                }
            }
            if bag.claimOnly { Text("playx.backpack.claimOnly").cyText(.bodyCompact) }
        } header: { Text("playTeam.title") }
        .accessibilityIdentifier("playTeam.summary")
        if let zero = bag.zeroHP { zeroSection(zero, reason: snapshot.view["zeroHp"]["disabledReason"].text) }
    }

    /// MP theme-backpack.wxml `zeroHpView` for a team: what happened, how far the recovery is and who has to act.
    /// 同步恢复状态 is a team command the player grant does not admit, so no button is drawn; the host reads again when the time is up.
    private func zeroSection(_ zero: PlayThemeBackpack.ZeroHP, reason: String?) -> some View {
        Section {
            Text(LocalizedStringKey("playx.backpack.zeroPolicy." + (zero.policy.flatMap { ["WAIT", "CHALLENGE", "STEPS", "BLOCK_HP_COST", "BLOCK_PAID", "THEME_FAIL"].contains($0) ? $0 : nil } ?? "OTHER")))
                .cyText(.cardTitle)
            if let message = zero.message { Text(verbatim: message) }
            if let progress = zero.progress, let required = zero.required {
                ProgressView(value: Double(max(0, min(progress, required))), total: Double(required)) {
                    LabeledContent {
                        Text(verbatim: "\(progress) / \(required)").accessibilityLabel(Text("a11y.value.ofTotal \(progress) \(required)"))
                    } label: {
                        Text(LocalizedStringKey(zero.policy == "CHALLENGE" ? "playx.backpack.zero.challengeCount" : "playx.backpack.zero.steps"))
                    }
                }
            }
            if zero.deadlineAt != nil {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let left = zero.secondsLeft(now: context.date) ?? 0
                    Group {
                        if left > 0 { Text("playx.backpack.zeroCountdown \(left / 60) \(left % 60)") } else { Text("playx.backpack.zeroDue") }
                    }
                    .foregroundStyle(CYColor.textSecondary)
                    .accessibilityAddTraits(.updatesFrequently)
                }
            }
            if let line = PlayServerReason.sentence(reason, locale: locale) {
                Text(verbatim: line).cyText(.meta).foregroundStyle(CYColor.textSecondary)
            }
        }
        .accessibilityIdentifier("playTeam.zeroHP")
    }

    @ViewBuilder private func things(_ bag: PlayThemeBackpack) -> some View {
        if !bag.pending.isEmpty {
            Section("playx.backpack.pending") {
                ForEach(bag.pending) { row in
                    VStack(alignment: .leading) {
                        if let n = row.name { Text(verbatim: n) } else { Text("playx.backpack.pendingReward") }
                        HStack(spacing: 4) {
                            if let q = row.quantity { Text(verbatim: "×\(q)") }
                            if let slots = row.slots { Text("playx.backpack.takesSlots \(slots)") }
                        }.cyText(.meta)
                    }
                }
            }
        }
        if !bag.items.isEmpty {
            Section("playx.backpack.carried") {
                ForEach(bag.items) { item in
                    HStack {
                        valueName(item.name)
                        Spacer()
                        if let q = item.quantity { Text(verbatim: "×\(q)").cyText(.numericBody) }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// Every task of the team with its state (MP `actionRows`). Starting and settling one are the leader's team commands,
    /// which stay out of this page; a task that is running opens its stop, and a cooperative one offers its shared hints.
    static func tasks(in snapshot: PlayTeamBackpackSnapshot, stops: [PlayThemeRouteNodeRef]) -> [PlayThemeGameplayActionRow] {
        PlayThemeGameplayRules.actionRows(snapshot.view, nodes: stops).filter { $0.kind == "QUEST" }
    }

    /// A reason the app has no words for arrives as the server's code (`PlayThemeGameplayReasons.text`). It is not shown.
    static func isCode(_ text: String) -> Bool { text.range(of: "^[A-Z0-9_]+$", options: .regularExpression) != nil }

    static func offersHints(_ row: PlayThemeGameplayActionRow, in snapshot: PlayTeamBackpackSnapshot) -> Bool {
        snapshot.cooperation.object != nil && PlayCoopHelp.canHelp(snapshot.cooperation, questKey: row.contentId)
    }

    @ViewBuilder private func tasks(_ snapshot: PlayTeamBackpackSnapshot) -> some View {
        let quests = Self.tasks(in: snapshot, stops: page.stops)
        if !quests.isEmpty {
            Section("playTeam.quests") {
                ForEach(quests) { row in
                    PlayItemRow {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: row.title)
                            if !row.statusText.isEmpty, !Self.isCode(row.statusText) { Text(verbatim: row.statusText).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        if let openStop, let stop = row.nodeId, row.enabled, PlayThemeBackpackView.opensStop(row) {
                            Button(row.actionLabel) { openStop(stop) }
                                .buttonStyle(CYPillButtonStyle(style: .secondary, fullWidth: false, compact: true))
                                .accessibilityLabel(Text(verbatim: appJoinedPair(row.actionLabel, row.title, locale: locale)))
                                .accessibilityIdentifier("playTeam.open.\(row.contentId)")
                        }
                        if Self.offersHints(row, in: snapshot) {
                            Button("playTeam.hint") { openHelp(snapshot, questKey: row.contentId) }
                                .buttonStyle(CYPillButtonStyle(style: .secondary, fullWidth: false, compact: true))
                                .disabled(page.help != nil)
                                .accessibilityLabel(Text("playTeam.hint.a11y \(row.title)"))
                                .accessibilityIdentifier("playTeam.hint.\(row.contentId)")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func clues(_ bag: PlayThemeBackpack) -> some View {
        if !bag.clues.isEmpty {
            Section("playx.backpack.tab.clues") {
                ForEach(bag.clues) { clue in
                    VStack(alignment: .leading, spacing: 4) {
                        if let n = clue.name { Text(verbatim: n).cyText(.cardTitle) } else { Text("playx.backpack.clue").cyText(.cardTitle) }
                        switch clue.scope {
                        case .publicAll: Text("playx.backpack.scope.public").cyText(.meta)
                        case .team: Text("playx.backpack.scope.team").cyText(.meta)
                        case .none: EmptyView()
                        }
                        if let content = clue.content { Text(verbatim: content).textSelection(.enabled) }
                        PlayClueBlocks(blocks: clue.blocks, reader: imageReader)
                    }
                }
            }
        }
    }

    @ViewBuilder private func tradeSection(_ snapshot: PlayTeamBackpackSnapshot) -> some View {
        let trade = PlayThemeTradeRules.present(snapshot.view, nodes: page.stops)
        if !trade.tradeTargets.isEmpty || !trade.tradeRows.isEmpty {
            Section("playTeam.trade") {
                LabeledContent("playTeam.trade.locked") { Text(verbatim: trade.tradeLockedText) }
                ForEach(trade.tradeTargets) { target in
                    PlayItemRow {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("playTeam.trade.team \(target.teamId)")
                            if target.completed { Text("playTeam.trade.completed").cyText(.meta) }
                            if !target.stationName.isEmpty { Text("playTeam.trade.station \(target.stationName)").cyText(.meta) }
                            if !target.reason.isEmpty { Text(verbatim: target.reason).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        Button("playTeam.trade.select") { page.tradeForm = PlayTeamTradePreview.form(target: target, snapshot: snapshot) }
                            .buttonStyle(CYPillButtonStyle(style: .secondary, fullWidth: false, compact: true))
                            .disabled(!target.enabled)
                            .accessibilityLabel(Text(verbatim: appJoinedPair(appLocalized("playTeam.trade.select", locale: locale),
                                                                             appLocalized("playTeam.trade.team \(target.teamId)", locale: locale), locale: locale)))
                            .accessibilityIdentifier("playTeam.trade.select.\(target.teamId)")
                    }
                }
                ForEach(trade.tradeRows) { row in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: row.statusText).font(.subheadline)
                        if !row.stationName.isEmpty { Text("playTeam.trade.station \(row.stationName)").cyText(.meta) }
                        LabeledContent("playTeam.trade.give") { Text(verbatim: row.giveText) }.cyText(.meta)
                        LabeledContent("playTeam.trade.take") { Text(verbatim: row.takeText) }.cyText(.meta)
                        if row.confirmed && row.status == "OPEN" { Text("playTeam.trade.confirmedWaiting").cyText(.meta) }
                    }
                        .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func openHelp(_ snapshot: PlayTeamBackpackSnapshot, questKey: String) {
        page.openHelp(PlayCoopHelpFlow(activityID: snapshot.activityID, cooperation: snapshot.cooperation, questKey: questKey,
                                    client: { [runtimeGap] in runtimeGap?.client() }))
    }

    private func valueName(_ value: PlayThemeBackpack.ValueName) -> Text {
        switch value {
        case .server(let text): return Text(verbatim: text)
        case .hp: return Text("playx.themeRecords.hp")
        case .luck: return Text("playx.themeRecords.luck")
        case .actions: return Text("playx.themeRecords.actions")
        case .genericNumber: return Text("playx.backpack.genericNumber")
        case .genericSupply: return Text("playx.backpack.genericSupply")
        }
    }
}

/// `coop-help` popup: free/cost/off rows, the unlocked content, and SKIP behind a confirm.
@MainActor struct PlayCoopHelpSheet: View {
    let flow: PlayCoopHelpFlow
    let close: () -> Void
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Environment(\.locale) private var locale
    /// The list of hints is being read (first time or again). A use or a skip has its own busy button.
    private var reading: Bool { flow.loading || (flow.isBusy && flow.busyLevel == nil) }

    var body: some View {
        NavigationStack {
            List {
                if !flow.freeText.isEmpty { Text(verbatim: flow.freeText).cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary) }
                // round-2: count down once a second until the deadline, then the row disappears
                if let until = flow.cooldownUntil, until > Date() {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let text = flow.cooldownText(at: context.date)
                        if !text.isEmpty { Text(verbatim: text).cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary).accessibilityIdentifier("coopHelp.cooldown") }
                    }
                }
                ForEach(flow.rows) { row in
                    PlayItemRow {
                        Text(verbatim: row.title).frame(maxWidth: .infinity, alignment: .leading)
                        Button {
                            Task {
                                await SessionOfflineSyncModel.shared.performWriteOptIn(
                                    environmentSession: offlineWriteSession.session,
                                    routes: ["/api/play/help/shared"]
                                ) {
                                    await flow.use(level: row.level)
                                }
                            }
                        } label: {
                            CYBusyLabel(busy: flow.busyLevel == row.level) { Text(verbatim: row.actionText) }
                        }
                        .buttonStyle(CYPillButtonStyle(style: row.state == .unlocked ? .tertiary : .secondary, fullWidth: false, compact: true))
                        .disabled(row.state == .off || flow.isBusy)
                        .accessibilityLabel(Text(verbatim: appJoinedPair(row.title, row.actionText, locale: locale)))
                        .accessibilityIdentifier("playTeam.help.level.\(row.level)")
                    }
                }
                if !flow.content.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: flow.content).textSelection(.enabled)
                        if let points = flow.chargedPoints { Text("playTeam.help.charged \(points)").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                    }.accessibilityIdentifier("playTeam.help.content")
                }
                if let skip = flow.skip {
                    PlayItemRow {
                        Group {
                            if skip.usable { Text("playTeam.help.skip") } else { Text(verbatim: skip.reason).foregroundStyle(CYColor.textTertiary) }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        if skip.usable && !flow.skipConfirm {
                            Button("playTeam.help.skipButton") { flow.askSkip() }.buttonStyle(CYPillButtonStyle(style: .tertiary, fullWidth: false, compact: true))
                        }
                    }
                }
                if flow.skipConfirm {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("playTeam.help.skipConsequence")
                        PlayItemRow {
                            Button("playTeam.help.skipCancel") { flow.cancelSkip() }.buttonStyle(CYPillButtonStyle(style: .tertiary, fullWidth: false, compact: true))
                            Button("playTeam.help.skipConfirm", role: .destructive) {
                                Task {
                                    await SessionOfflineSyncModel.shared.performWriteOptIn(
                                        environmentSession: offlineWriteSession.session,
                                        routes: ["/api/play/help/shared"]
                                    ) {
                                        await flow.confirmSkip()
                                    }
                                }
                            }
                                .buttonStyle(CYPillButtonStyle(style: .primary, fullWidth: false, compact: true))
                                .disabled(flow.isBusy)
                        }
                    }
                }
                CYScreenOfflineWriteSection(
                    routes: ["/api/play/help/shared"],
                    session: offlineWriteSession.session
                )
                if let issue = flow.issue { issueText(issue) }
                if reading {
                    if flow.rows.isEmpty && flow.content.isEmpty {
                        CYSkeleton(variant: .row, label: "playTeam.help.loading")
                            .listRowBackground(Color.clear)
                            .accessibilityIdentifier("playTeam.help.loading")
                    } else {
                        ProgressView("playTeam.help.loading")
                    }
                }
            }
            .navigationTitle(Text("playTeam.hint"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("playTeam.close") { close() }.disabled(flow.busyLevel != nil) } }
        }
        .cySheet()
        .interactiveDismissDisabled(flow.busyLevel != nil)
        .onChange(of: flow.finished) { _, done in if done { close() } }
    }

    @ViewBuilder private func issueText(_ issue: PlayCoopHelpFlow.Issue) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            switch issue {
            case .stale: Text("playTeam.help.stale")
            case .viewUnknown:
                if let message = PlayServerReason.sentence(flow.serverMessage, locale: locale) { Text(verbatim: message) }
                Text("playTeam.help.viewUnknown")
            case .writeUnknown:
                if let message = PlayServerReason.sentence(flow.serverMessage, locale: locale) { Text(verbatim: message) }
                Text("playTeam.help.writeUnknown")
            case .rejected(let message):
                Text(verbatim: PlayServerReason.line(message, own: appLocalized("i18nR3.actionFailed", locale: locale), locale: locale))
            }
        }
        .foregroundStyle(issue == .writeUnknown ? CYColor.warningText : CYColor.dangerText)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("playTeam.help.issue")
        // A list that did not load is read again here; a changed question closes, and the page reads the run again.
        switch issue {
        case .viewUnknown:
            Button("playx.backpack.retry") { Task { await flow.open() } }
                .disabled(flow.isBusy)
                .accessibilityIdentifier("playTeam.help.retry")
        case .stale:
            Button("playx.refresh") { close() }.accessibilityIdentifier("playTeam.help.refresh")
        case .writeUnknown, .rejected: EmptyView()
        }
    }
}

/// `themeTradeForm` sheet: quantities, then the server preview of stock and load. Opening the trade is a TEAM command
/// the player grant does not admit (`PlayTeamItemCommandBody.actions`), so the sheet is a preview and says so.
@MainActor struct PlayTeamTradePreviewSheet: View {
    @State var form: PlayThemeTradeForm
    let snapshot: PlayTeamBackpackSnapshot
    let client: () -> PlayRuntimeClient?
    let reload: () async -> PlayTeamBackpackSnapshot?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var preview: PlayTeamTradePreview?
    @State private var error: String?
    @State private var busy = false

    init(form: PlayThemeTradeForm, snapshot: PlayTeamBackpackSnapshot, client: @escaping () -> PlayRuntimeClient?,
         reload: @escaping () async -> PlayTeamBackpackSnapshot?) {
        _form = State(initialValue: form); self.snapshot = snapshot; self.client = client; self.reload = reload
    }

    var body: some View {
        NavigationStack {
            ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                LiquidFormSection {
                    Text("playTeam.trade.with \(form.toTeamId)").cyText(.cardTitle)
                    Text("playTeam.trade.previewOnly").cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("playTeam.trade.previewOnly")
                }
                ForEach($form.items) { $item in
                    LiquidFormSection(item.name) {
                        LabeledContent("playTeam.trade.give") {
                            TextField("0", text: $item.give).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                                .frame(minHeight: CYSpacing.minTouchTarget)
                                .accessibilityLabel(Text(verbatim: appJoinedPair(item.name, appLocalized("playTeam.trade.give", locale: locale), locale: locale)))
                        }
                        LabeledContent("playTeam.trade.take") {
                            TextField("0", text: $item.take).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                                .frame(minHeight: CYSpacing.minTouchTarget)
                                .accessibilityLabel(Text(verbatim: appJoinedPair(item.name, appLocalized("playTeam.trade.take", locale: locale), locale: locale)))
                        }
                    }
                    .onChange(of: item) { _, _ in preview = nil; error = nil }
                    .disabled(busy)
                }
                if let preview {
                    LiquidFormSection("playTeam.trade.preview") {
                        LabeledContent("playTeam.trade.give") { Text(verbatim: preview.giveText) }
                        LabeledContent("playTeam.trade.take") { Text(verbatim: preview.takeText) }
                        LabeledContent("playTeam.trade.ourLoad") { Text(verbatim: "\(preview.fromUsed) / \(preview.capacity)").monospacedDigit() }
                        LabeledContent("playTeam.trade.theirLoad") { Text(verbatim: "\(preview.toUsed) / \(preview.capacity)").monospacedDigit() }
                    }.accessibilityIdentifier("playTeam.trade.previewResult")
                }
                if let error { Text(verbatim: error).foregroundStyle(CYColor.dangerText).accessibilityIdentifier("playTeam.trade.error") }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
            }
            .scrollDismissesKeyboard(.interactively)
            .cyLiquidCanvas()
            .cyBottomCTA {
                Button { Task { await runPreview() } } label: {
                    Text("playTeam.trade.previewButton")
                }
                .buttonStyle(CYDSButtonStyle(kind: .primary, isLoading: busy))
                .disabled(busy)
                .accessibilityIdentifier("playTeam.trade.previewButton")
            }
            .navigationTitle(Text("playTeam.trade.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("playTeam.close") { dismiss() }.disabled(busy) } }
        }
        .interactiveDismissDisabled(busy)
    }

    private func runPreview() async {
        guard !busy else { return }
        let payload: PlayThemeTradePayload
        do { payload = try PlayThemeTradeRules.payload(form) } catch { self.error = error.localizedDescription; return }
        guard let client = client() else { error = appLocalized("playTeam.trade.unconfirmed", locale: locale); return }
        busy = true; error = nil; preview = nil
        defer { busy = false }
        var basis = snapshot
        for attempt in 0..<2 {
            switch await PlayTeamTradePreview.read(client: client, snapshot: basis, payload: payload) {
            case .ready(let value): preview = value; return
            case .unconfirmed(let message): error = PlayServerReason.line(message, own: appLocalized("playTeam.trade.unconfirmed", locale: locale), locale: locale); return
            case .stale:
                // The backpack is re-read once; a preview still ahead of it is not shown.
                guard attempt == 0 else { error = appLocalized("playTeam.trade.stale", locale: locale); return }
                guard let next = await reload() else { error = appLocalized("play.refreshFailed", locale: locale); return }
                basis = next
            }
        }
        error = appLocalized("playTeam.trade.stale", locale: locale)
    }
}

/// TEAM backpack commands. Personal `PlayThemeBackpackView` stays on `api/play/theme/action`.
/// Unknown command results render an em dash and are not a success.
@available(macOS 14.0, *)
@MainActor struct PlayTeamBackpackView: View {
    @Bindable var model: PlayTeamBackpackCoordinator
    /// The run's own team read (live play page): its values, tasks, hints and clues then stand on this page too.
    var page: PlayTeamBackpackPage? = nil
    var imageReader: (any RetainedPublicImageReading)? = nil
    @Environment(\.playRuntimeGap) private var runtimeGap
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    /// The item waiting for the discard question.
    @State private var discarding: PlayTeamBackpackItem?
    /// Rows from the last read stay on screen while the next one runs or fails; their buttons wait for a fresh read.
    private var hasRows: Bool { !model.items.isEmpty || !model.pending.isEmpty }

    /// A command answered by the server moved the run on, so the bag is read again before the next one. An unconfirmed
    /// one is not: the same tap resends the kept request.
    static func rereads(after kind: PlayTeamCommandDisplayKind) -> Bool {
        switch kind {
        case .applied, .failed, .business: return true
        case .blank, .unknown, .refused: return false
        }
    }

    private func perform(_ command: @escaping @MainActor () async -> Void) {
        Task {
            await command()
            if Self.rereads(after: model.receipt.kind) { await readAll() }
        }
    }

    private func readAll() async {
        await model.reload()
        await page?.reload(runtimeGap)
    }

    var body: some View {
        if let page { list.modifier(PlayTeamBackpackHost(page: page)) } else { list }
    }

    private var list: some View {
        List {
            // One failure on the page: that of the items, which has the retry.
            if let page { PlayTeamBackpackSections(page: page, hidesFailure: model.phase == .failed, part: .status) }
            stateRows
            if model.phase != .empty, !model.items.isEmpty { itemRows }
            if model.phase != .empty, !model.pending.isEmpty { pendingRows }
            if model.busy {
                ProgressView("playx.phase.needsReadback").accessibilityIdentifier("play.teamBackpack.busy")
            } else if model.receipt.kind != .blank { receiptRows }
            if let page { PlayTeamBackpackSections(page: page, imageReader: imageReader, part: .tasksAndClues) }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .appNavigationTitle("play.teamBackpack.title")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.reload() }
        // A teammate may have used or taken something meanwhile.
        .onChange(of: scenePhase) { _, phase in if phase == .active, !model.busy { Task { await model.reload() } } }
        .refreshable { await readAll() }
        .confirmationDialog("play.teamBackpack.discardAsk", isPresented: Binding(get: { discarding != nil }, set: { if !$0 { discarding = nil } }),
                            titleVisibility: .visible, presenting: discarding) { item in
            Button("play.teamBackpack.discard", role: .destructive) { perform { await model.discard(item.id) } }
        } message: { item in
            Text(verbatim: itemName(item.name))
        }
        .accessibilityIdentifier("play.teamBackpack")
    }

    @ViewBuilder private var stateRows: some View {
        switch model.phase {
        case .loading:
            if !hasRows {
                CYSkeleton(variant: .row, label: "play.teamBackpack.loading")
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("play.teamBackpack.loading")
            }
        case .empty:
            CYEmptyState(systemImage: "backpack", "play.teamBackpack.empty", messageIdentifier: "play.teamBackpack.empty")
                .listRowBackground(Color.clear)
        case .failed:
            if hasRows {
                CYInlineError(text: Text("play.refreshFailed"), retryTitle: "play.teamBackpack.retry",
                              retryIdentifier: "play.teamBackpack.retry") { Task { await model.reload() } }
            } else {
                CYEmptyState(systemImage: "exclamationmark.triangle", "play.teamBackpack.failed",
                             detail: PlayOfflineLine.detail, messageIdentifier: "play.teamBackpack.failed",
                             actionTitle: "play.teamBackpack.retry", actionIdentifier: "play.teamBackpack.retry",
                             kind: PlayOfflineLine.kind) { Task { await model.reload() } }
                    .listRowBackground(Color.clear)
            }
        case .ready:
            EmptyView()
        }
    }

    @ViewBuilder private var itemRows: some View {
        Section {
            ForEach(model.items) { item in
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    itemTitle(item.name, quantity: item.quantity)
                    CurA11yActions {
                        if model.canUse {
                            commandButton("play.teamBackpack.use", hint: Text("curA11y.playTeam.use.hint", tableName: "CurA11y"), enabled: item.usable, id: "play.teamBackpack.use." + item.id) {
                                perform { await model.use(item.id) }
                            }
                        }
                        if model.canDiscard {
                            commandButton("play.teamBackpack.discard", hint: Text("curA11y.playTeam.discard.hint", tableName: "CurA11y"), enabled: item.discardable, id: "play.teamBackpack.discard." + item.id) {
                                discarding = item
                            }
                        }
                    }
                }
                .accessibilityIdentifier("play.teamBackpack.item." + item.id)
            }
        } header: {
            Text("play.teamBackpack.items")
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    @ViewBuilder private var pendingRows: some View {
        Section {
            ForEach(model.pending) { item in
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    itemTitle(item.name, quantity: item.quantity)
                    if model.canReceive {
                        commandButton("play.teamBackpack.receive", hint: Text("curA11y.playTeam.receive.hint", tableName: "CurA11y"), enabled: true, id: "play.teamBackpack.receive." + item.id) {
                            perform { await model.receive(item.id) }
                        }
                    }
                }
                .accessibilityIdentifier("play.teamBackpack.pending." + item.id)
            }
        } header: {
            Text("play.teamBackpack.pending")
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    @ViewBuilder private var receiptRows: some View {
        Section {
            receiptLabel
            if let message = PlayServerReason.sentence(model.receipt.serverMessage, locale: locale) {
                Text(verbatim: message).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } header: {
            Text("play.teamBackpack.receipt")
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .accessibilityIdentifier("play.teamBackpack.receipt")
    }

    @ViewBuilder private var receiptLabel: some View {
        switch model.receipt.kind {
        case .applied:
            outcome("play.teamBackpack.applied", "play.teamBackpack.applied")
        case .failed:
            outcome("play.teamBackpack.failedOutcome", "play.teamBackpack.failedOutcome")
        case .business:
            outcome("play.teamBackpack.failedOutcome", "play.teamBackpack.failedOutcome")
                .accessibilityIdentifier("play.teamBackpack.business")
        case .unknown:
            outcome("play.teamBackpack.unknown", "play.teamBackpack.unknown")
        case .refused:
            outcome("play.teamBackpack.refused", "play.teamBackpack.refused")
        case .blank:
            EmptyView()
        }
    }

    private func outcome(_ key: LocalizedStringKey, _ identifier: String) -> some View {
        Text(key)
            .cyText(.body)
            .foregroundStyle(CYColor.textPrimary)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: CurA11y.hit, alignment: .leading)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier(identifier)
    }

    private func itemName(_ name: String?) -> String { name ?? appLocalized("playx.backpack.genericSupply", locale: locale) }

    private func itemTitle(_ name: String?, quantity: Int?) -> some View {
        PlayItemRow {
            Text(verbatim: itemName(name)).cyText(.body).foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let quantity { Text(verbatim: "×\(quantity)").cyText(.numericBody).foregroundStyle(CYColor.textSecondary) }
        }
        .accessibilityElement(children: .combine)
    }

    private func commandButton(_ title: LocalizedStringKey, hint: Text, enabled: Bool, id: String, action: @escaping () -> Void) -> some View {
        CurA11yTextButton(title: Text(title), hint: hint, identifier: id, expands: false, action: action)
            .disabled(!enabled || model.busy || model.phase != .ready)
    }
}

/// Team backpack read failure: 本局状态暂未同步 with the server sentence as the description when sent
/// (MP `cy-inline-error title="{{themeBagError}}"`), 重试 inside the one state.
@MainActor private struct PlayTeamBackpackFailure: View {
    let message: String?
    let retry: () -> Void
    var body: some View {
        CYEmptyState(systemImage: "exclamationmark.triangle", "playTeam.failed", detail: PlayOfflineLine.detail, detailVerbatim: message,
                     actionTitle: "playx.backpack.retry", actionIdentifier: "playTeam.retry", kind: PlayOfflineLine.kind, action: retry)
    }
}

/// A failed read while the phone has no network says so (the `CYInlineError` rule, for a whole-page state).
enum PlayOfflineLine {
    static var isOffline: Bool { !SharedNetworkReachabilityState.shared.isOnline }
    static var detail: LocalizedStringKey? { isOffline ? "cy.error.offlineDetail" : nil }
    static var kind: CYStateKind { isOffline ? .offline : .failure }
}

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
