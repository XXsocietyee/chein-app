import SwiftUI

/// CLB-G13 (MP topic-detail wxml:160-500): the director block that the MP folds into the topic detail when it is opened
/// with an `activityId` (2026-09-03: the director page was merged into the activity detail).
///
/// The host is injected through the environment and defaults to nil, so the block stays hidden (gate default off) until
/// the composition that owns `AppSession` sets `.environment(\.clubTopicDirectorHost, session.clubTopicDirectorHost)`.
/// It reuses the existing `PlayDirectorCoordinator` (`AppSession.playDirector(activityID:)`) as its summary feed and
/// opens the full `SessionPlayRuntimeView(.director)` for every tool; nothing here adds a new request.
struct ClubTopicDirectorHost {
    var coordinator: @MainActor (_ activityID: Int) -> PlayDirectorCoordinator?
    var destination: @MainActor (_ activityID: Int) -> AnyView
}

private struct ClubTopicDirectorHostKey: EnvironmentKey {
    static let defaultValue: ClubTopicDirectorHost? = nil
}

extension EnvironmentValues {
    var clubTopicDirectorHost: ClubTopicDirectorHost? {
        get { self[ClubTopicDirectorHostKey.self] }
        set { self[ClubTopicDirectorHostKey.self] = newValue }
    }
}

@MainActor extension AppSession {
    /// The director host for club topic detail. Nil when the play runtime is not configured.
    var clubTopicDirectorHost: ClubTopicDirectorHost {
        .init(coordinator: { [weak self] in self?.playDirector(activityID: $0) },
              destination: { [weak self] activityID in
                  guard let self else { return AnyView(CYEmptyState(systemImage: "gamecontroller", "playx.disabled")) }
                  return AnyView(SessionPlayRuntimeView(session: self, destination: .director(activityID)))
              })
    }
}

/// Mounts `ClubGapTopicDirectorEmbeddedSection` for one activity once the director projection has loaded.
@MainActor struct ClubTopicDirectorEmbeddedMount: View {
    let activityID: Int
    /// CLB-G13c: 联系商家 opens this topic's sent cooperation list (MP `goStationMerchants`).
    var topicID: Int? = nil
    /// r17 L15: the club that owns the activity, for the team imposter takeover (server checks EVENT_OPERATE).
    var clubID: Int? = nil
    @Environment(\.clubTopicDirectorHost) private var host
    @Environment(\.locale) private var locale
    @Environment(\.playerGapService) private var gapService
    @State private var openingTool = false
    /// r17 L15 director takeover rows, read here because the team section only exists once it has rows.
    @State private var directorTeams: [TeamSocialDirectorTeam] = []
    @State private var directorTeamsKey: String?

    var body: some View {
        if let host, let model = host.coordinator(activityID) {
            content(model, host: host)
                .task(id: activityID) {
                    if model.projection == nil { await model.load() }
                    await loadDirectorTeams()
                }
                .navigationDestination(isPresented: $openingTool) { host.destination(activityID) }
        }
    }

    /// Once per club and activity: this task runs for every row the director block draws.
    private func loadDirectorTeams() async {
        guard let clubID, clubID > 0 else { return }
        let key = "\(clubID):\(activityID)"
        guard directorTeamsKey != key else { return }
        directorTeamsKey = key
        directorTeams = await TeamSocialDirectorSection.load(service: gapService, clubID: clubID, activityID: activityID)
    }

    @ViewBuilder private func content(_ model: PlayDirectorCoordinator, host: ClubTopicDirectorHost) -> some View {
        if let projection = model.projection {
            ClubTopicGenericOpsSection(activityID: activityID, revision: projection.revision,
                                       writeLocked: model.phase != "ready",
                                       onOpenAction: { _ in openingTool = true },
                                       onSubmitted: { Task { await model.load() } })
            if let clubID, clubID > 0, !directorTeams.isEmpty {
                TeamSocialDirectorSection(clubID: clubID, activityID: activityID, teams: $directorTeams)
            }
            ClubTopicPlanFallbackSection(activityID: activityID, revision: projection.revision) { Task { await model.load() } }
            ClubTopicDirectorReadySection(projection: projection, topicID: topicID)
            // CLB-G13d (MP topic-detail wxml:172-198, 262-295): MP copy for the write states, capability-gated tools,
            // the stations note, and 排行榜 rows with 暂无榜单记录.
            ClubTopicDirectorToolsSection(projection: projection, phase: model.phase,
                                          unknownWriteLabel: Self.summary(projection, model: model, locale: locale).unknownWriteLabel,
                                          onConfirmUnknownWrite: { Task { await model.recover() } },
                                          onRetryUnknownWrite: { Task { await model.retryExact() } },
                                          onOpenTool: { openingTool = true },
                                          onSubmitCommand: { command in Task { await model.submit(command) } },
                                          onToggleLeaderboard: { toggleLeaderboard(model) },
                                          onExportRecap: { Task { if let text = await model.exportRecap() { LocalPasteboard.copy(text) } } })
        } else if model.phase == "loading" {
            Section {
                CYSkeleton(variant: .card, label: "club.topic.director.loading")
                    .accessibilityIdentifier("club.topic.director.loading")
            }
        } else if let state = Self.loadState(phase: model.phase, issue: model.issue) {
            // CLB-r3-director-states (MP topic-detail wxml:163-171, director.js:378-385 classifyLoadError):
            // NOT_FOUND → 还没有可管理的活动局; transport → 网络连接失败 + 重新连接; any other refusal → 导演台读取失败
            // with the server sentence + 重新加载. A refused read used to render nothing.
            Section {
                switch state {
                case .empty(let message):
                    ContentUnavailableView {
                        Label("club.topic.director.empty", systemImage: "flag.checkered")
                    } description: {
                        if let message { Text(verbatim: message) } else { Text("club.topic.director.emptySub") }
                    }
                    .accessibilityIdentifier("club.topic.director.empty")
                case .network:
                    ContentUnavailableView {
                        Label("club.topic.director.network", systemImage: "wifi.exclamationmark")
                    } actions: { CYStateActions {
                        Button("club.topic.director.reconnect") { Task { await model.load() } }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("club.topic.director.retry")
                    } }
                case .failed(let message):
                    ContentUnavailableView {
                        Label("club.topic.director.failed", systemImage: "exclamationmark.triangle")
                    } description: {
                        if let message { Text(verbatim: message) } else { Text("club.topic.director.failedSub") }
                    } actions: { CYStateActions {
                        Button("action.reload") { Task { await model.load() } }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("club.topic.director.retry")
                    } }
                }
            }
        }
    }

    enum LoadState: Equatable {
        case empty(String?)
        case network
        case failed(String?)
    }

    /// MP `classifyLoadError` on the native coordinator: only reached while there is no projection.
    static func loadState(phase: String, issue: PlayExperienceError?) -> LoadState? {
        switch phase {
        case "rejected":
            if case .rejected(let code, let message)? = issue {
                let text = message.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
                return code == 404 ? .empty(text) : .failed(text)
            }
            return .failed(nil)
        case "failed":
            return issue == .unknownResult ? .network : .failed(nil)
        default:
            return nil
        }
    }

    private func toggleLeaderboard(_ model: PlayDirectorCoordinator) {
        guard let projection = model.projection, let visible = projection.leaderboardVisible,
              let command = try? PlayDirectorCommand(activityID: activityID, nodeID: nil, expectedRevision: projection.revision,
                                                     action: .visibility, payload: ["visible": .bool(!visible)]) else {
            openingTool = true; return
        }
        Task { await model.submit(command) }
    }

    /// 准备总览 numbers straight from the CLUB projection: readiness.readyStations / requiredStations (or the station
    /// count), the team count, and the first readiness blocker as the caption. A missing number reads 0, never an invented value.
    static func summary(_ projection: PlayDirectorProjection, model: PlayDirectorCoordinator, locale: Locale) -> ClubTopicDirectorSummary {
        let readiness = projection.club["readiness"]
        let total = readiness["requiredStations"].integer ?? projection.stations.count
        // The director page's own action names (`playx.director.action.*`, all eleven are in the catalog).
        let pendingTitle = model.pending.map { appLocalized(String.LocalizationValue(stringLiteral: "playx.director.action." + $0.action.rawValue), locale: locale) }
        // The first server blocker sentence, as the director page lists them under readiness; none → no caption.
        let blocker = (readiness["blockers"].array ?? []).compactMap { $0.text }.first
        return ClubTopicDirectorSummary(
            readyStations: readiness["readyStations"].integer ?? 0,
            totalStations: total,
            activeTeams: projection.teams.count,
            caption: blocker,
            leaderboardHidden: projection.leaderboardVisible == false,
            hasUnknownWrite: model.phase == "unknown",
            unknownWriteLabel: pendingTitle)
    }
}

/// CLB-G12: one reviewed MP route opened from the topic 更多 menu.
struct ClubTopicMoreRoute: Hashable {
    let page: String
    let query: [String: String]
}

/// CLB-G13c (MP topic-detail wxml:244-261, director.js:35-110, 855-877): 准备总览 only while the session is preparing
/// (projection PREPARING / READY), with 节点状态 (「N/M 站就绪」 + each station) and 队伍进度 (the session status + each
/// team's 「done/total 节点」). The caption is 「还不能开始：」 + the server blockers. 联系商家 shows while a blocker
/// names the merchant (待商家接受 / 合作单) and opens the topic's sent cooperation list.
/// A missing name / count shows "—" but VoiceOver says "Unknown" / "未知", not "dash".
@MainActor @ViewBuilder func clubDirectorName(_ name: String?, prefix: String = "") -> some View {
    if let name, !name.isEmpty {
        Text(verbatim: prefix + name)
    } else {
        Text(verbatim: prefix + "—")
            .accessibilityLabel(Text(verbatim: prefix) + Text("growth.unknownValue"))
    }
}

@MainActor struct ClubTopicDirectorReadySection: View {
    let projection: PlayDirectorProjection
    let topicID: Int?

    private static let stationCodes: Set<String> = ["INVITED", "ACCEPTED", "READY", "ACTIVE", "PAUSED", "CLOSED"]
    private static let teamCodes: Set<String> = ["PREPARING", "RUNNING", "COMPLETED", "BLOCKED", "PAUSED", "ERROR"]
    private static let sessionCodes: Set<String> = ["NOT_PREPARED", "DRAFT", "PREPARING", "READY", "RUNNING", "FINISHED", "CANCELLED"]

    private var preparing: Bool { ["PREPARING", "READY"].contains(projection.status.uppercased()) }
    private var readiness: PlayWireValue { projection.club["readiness"] }
    private var blockers: [String] {
        (readiness["blockers"].array ?? []).compactMap { $0.text?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
    /// MP `merchantHoldBlocked`: not running and a blocker mentions 待商家接受 or 合作单.
    private var merchantHoldBlocked: Bool {
        projection.status.uppercased() != "RUNNING" && blockers.contains { $0.contains("待商家接受") || $0.contains("合作单") }
    }

    var body: some View {
        if preparing {
            Section {
                LabeledContent {
                    readinessText
                } label: {
                    Text("club.director.ready.stations")
                }
                ForEach(Array(projection.stations.enumerated()), id: \.offset) { _, station in
                    LabeledContent {
                        Text(Self.key("club.director.stationStatus.", station["status"].text, known: Self.stationCodes))
                    } label: {
                        clubDirectorName(Self.firstText(station, ["name", "stationName", "nodeName"]))
                        if let issue = Self.firstText(station, ["issue", "blockedReason", "pauseReason", "exception"]) {
                            Text(verbatim: issue)
                        }
                    }
                }
                LabeledContent {
                    Text(Self.key("club.director.sessionStatus.", projection.status, known: Self.sessionCodes))
                } label: {
                    Text("club.director.ready.teams")
                }
                ForEach(Array(projection.teams.enumerated()), id: \.offset) { _, team in
                    LabeledContent {
                        teamProgress(team)
                    } label: {
                        clubDirectorName(Self.firstText(team, ["name", "teamName"]))
                        Text(Self.key("club.director.teamStatus.", team["status"].text, known: Self.teamCodes))
                    }
                }
            } header: {
                Text("club.director.ready.title")
            } footer: {
                if !blockers.isEmpty {
                    Label {
                        Text("club.director.ready.blocked \(blockers.joined(separator: "；"))")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle")
                    }
                }
            }
            .accessibilityIdentifier("club.topic.director.ready")
            if PlayerLaunch.merchantCenterEnabled, merchantHoldBlocked, let topicID { // Lane G: 联系商家 (coop list) hidden in Release
                Section {
                    NavigationLink {
                        MPReviewedPageScreen(page: "pages/coop/list/index", query: ["tab": "sent", "topicId": String(topicID)])
                    } label: {
                        Label("club.director.ready.contactMerchant", systemImage: "storefront")
                    }
                    .accessibilityIdentifier("club.topic.director.contactMerchant")
                }
            }
        }
    }

    /// MP `readinessText`: 「ready/required 站就绪」, or — when either number is missing.
    @ViewBuilder private var readinessText: some View {
        if let ready = readiness["readyStations"].integer, let required = readiness["requiredStations"].integer {
            Text("club.director.ready.readiness \(ready) \(required)")
                .monospacedDigit()
                .accessibilityLabel(Text("a11y.value.ofTotal \(ready) \(required)"))
        } else {
            clubDirectorName(nil)
        }
    }

    /// MP `teamView.progressText`: 「completed/total 节点」, or —.
    @ViewBuilder private func teamProgress(_ team: PlayWireValue) -> some View {
        if let done = team["completedNodes"].integer, let total = team["totalNodes"].integer {
            Text("club.director.ready.progress \(done) \(total)")
                .monospacedDigit()
                .accessibilityLabel(Text("a11y.value.ofTotal \(done) \(total)"))
        } else {
            clubDirectorName(nil)
        }
    }

    private static func firstText(_ value: PlayWireValue, _ keys: [String]) -> String? {
        for key in keys {
            if let text = value[key].text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty { return text }
        }
        return nil
    }

    /// Status codes stay out of the UI (MP C-26): a known code maps to its label, anything else reads 待确认.
    private static func key(_ prefix: String, _ code: String?, known: Set<String>) -> LocalizedStringKey {
        let upper = (code ?? "").uppercased()
        return LocalizedStringKey(prefix + (known.contains(upper) ? upper : "unknown"))
    }
}

/// CLB-G13d (MP topic-detail wxml:172-198, 262-295; director.js:855-905): the director block below 准备总览.
/// - write state: 操作处理中 while a command is in flight; 结果待确认 with 确认结果 / 重试原操作 when the outcome is unknown;
/// - 开始准备后显示节点状态 when the projection has no stations yet;
/// - tools only where the projection offers them: 章节放行 (UNLOCK_CHAPTER with a releasable chapter), 队伍进度 (teams),
///   角色分配 (ASSIGN_ROLES with roles), 现场事件 (a paused station or a pending submission); each opens the director page;
/// - 排行榜 while the session has not finished: the toggle only with SET_LEADERBOARD_VISIBILITY, the rows, or 暂无榜单记录.
@MainActor struct ClubTopicDirectorToolsSection: View {
    let projection: PlayDirectorProjection
    let phase: String
    let unknownWriteLabel: String?
    let onConfirmUnknownWrite: () -> Void
    let onRetryUnknownWrite: () -> Void
    let onOpenTool: () -> Void
    var onSubmitCommand: ((PlayDirectorCommand) -> Void)? = nil
    let onToggleLeaderboard: () -> Void
    /// CLB-r11-topic-detail-03 (MP director.js:1440-1466 copyRecap): copies the privacy-filtered recap export.
    var onExportRecap: () -> Void = {}
    @Environment(\.locale) private var locale

    private var actions: Set<String> { projection.availableActions }
    private var canUnlockChapter: Bool { actions.contains("UNLOCK_CHAPTER") && !projection.chapterOptions.isEmpty }
    private var hasTeams: Bool { !projection.teams.isEmpty }
    private var canAssignRoles: Bool { actions.contains("ASSIGN_ROLES") && !projection.roleOptions.isEmpty && !projection.roles.isEmpty }
    private var canBroadcast: Bool { actions.contains("BROADCAST") }
    private var incidentRows: [PlayDirectorIncidents.Row] { PlayDirectorIncidents.rows(projection) }
    private var hasIncidents: Bool {
        !incidentRows.isEmpty || projection.stations.contains { ($0["status"].text ?? "").uppercased() == "PAUSED" } || !projection.submissions.isEmpty
    }
    @State private var showingTeams = false
    @State private var showingIncidents = false
    @State private var activeEditor: PlayDirectorAction?
    /// The editor on the card; kept through the card's exit so its content does not vanish mid-animation.
    @State private var cardEditor: PlayDirectorAction?
    private var editorShown: Binding<Bool> {
        Binding(get: { activeEditor != nil }, set: { if !$0 { activeEditor = nil } })
    }
    private var leaderboard: PlayWireValue { projection.club["leaderboard"] }
    private var leaderboardRows: [PlayWireValue] { leaderboard["rows"].array ?? [] }
    private var finished: Bool { ["FINISHED", "CANCELLED"].contains(projection.status.uppercased()) }
    private var ended: Bool { projection.status.uppercased() == "FINISHED" }
    /// MP director.js:829-831: `projection.recap`, normalized through the same allowlist the director page uses.
    private var recap: PlayWireValue? { try? PlayDirectorRecap.normalize(projection.club["recap"]) }

    var body: some View {
        if phase == "submitting" || phase == "unknown" {
            Section {
                if phase == "submitting" {
                    Label { Text("club.director.processing") } icon: { ProgressView() }
                } else {
                    Label {
                        VStack(alignment: .leading) {
                            Text("club.director.unknownTitle").font(.headline)
                            if let unknownWriteLabel { Text(verbatim: unknownWriteLabel).font(.subheadline).foregroundStyle(.secondary) }
                        }
                    } icon: {
                        Image(systemName: "questionmark.circle").foregroundStyle(CYColor.warningText)
                    }
                    Button("club.director.confirmResult", action: onConfirmUnknownWrite)
                        .accessibilityIdentifier("club.topic.director.confirmResult")
                    Button("club.director.retryOriginal", action: onRetryUnknownWrite)
                        .accessibilityIdentifier("club.topic.director.retryOriginal")
                }
            }
        }
        if projection.stations.isEmpty {
            Section {
                Text("club.director.stationsAfterPrepare").foregroundStyle(.secondary)
            }
        }
        if canUnlockChapter || hasTeams || canAssignRoles || hasIncidents || canBroadcast {
            let isReady = phase == "ready"
            Section {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: CYDS.Space.x3), GridItem(.flexible(), spacing: CYDS.Space.x3)], spacing: CYDS.Space.x3) {
                    if canUnlockChapter {
                        directorEmbeddedTile(
                            key: "club.director.tool.chapterRelease",
                            symbol: "lock.open.fill",
                            tint: CYDS.Tone.accent,
                            disabled: !isReady,
                            id: "chapterRelease"
                        ) {
                            if onSubmitCommand != nil { activeEditor = .unlock } else { onOpenTool() }
                        }
                    }
                    if hasTeams {
                        // MP D5 (topic-detail wxml:277, 366-370): 队伍进度 opens its own read-only half sheet.
                        directorEmbeddedTile(
                            key: "club.director.tool.teamProgress",
                            symbol: "flag.2.crossed.fill",
                            tint: CYDS.Tone.text,
                            disabled: false,
                            id: "teamProgress"
                        ) { showingTeams = true }
                    }
                    if canAssignRoles {
                        // MP D6 (topic-detail wxml:356-382): 角色分配 + 角色接管 half sheet.
                        directorEmbeddedTile(
                            key: "club.director.tool.roleAssignment",
                            symbol: "person.2.badge.gearshape.fill",
                            tint: CYDS.Tone.text,
                            disabled: !isReady,
                            id: "roleAssignment"
                        ) {
                            if onSubmitCommand != nil { activeEditor = .assign } else { onOpenTool() }
                        }
                    }
                    if hasIncidents {
                        // MP D8 (topic-detail wxml:397-404): 现场事件 half sheet.
                        directorEmbeddedTile(
                            key: "club.director.tool.liveEvents",
                            symbol: "bolt.badge.clock.fill",
                            tint: CYDS.Tone.warning,
                            disabled: !isReady,
                            id: "liveEvents"
                        ) {
                            if onSubmitCommand != nil { showingIncidents = true } else { onOpenTool() }
                        }
                    }
                }
                .listRowInsets(EdgeInsets(top: CYDS.Space.x2, leading: 0, bottom: CYDS.Space.x2, trailing: 0))
                .listRowBackground(Color.clear)
                if canBroadcast {
                    Button {
                        if onSubmitCommand != nil { activeEditor = .broadcast } else { onOpenTool() }
                    } label: {
                        Label("club.topic.broadcast", systemImage: "megaphone.fill")
                    }
                    .disabled(!isReady)
                    .accessibilityIdentifier("club.topic.director.tool.broadcast")
                }
            } header: {
                Text("club.director.tools")
            } footer: {
                if canUnlockChapter { Text("club.director.unlockNote") }
            }
            .cySheet(isPresented: $showingTeams) {
                ClubDirectorTeamSheet(teams: ClubDirectorTeamSheetRows.teams(projection),
                                      broadcasts: ClubDirectorTeamSheetRows.broadcasts(projection))
                    .presentationDragIndicator(.visible)
            }
            // std-refs §7 / v3 §10.1: the editors switch scope / mode with a segmented control, so they ride a
            // floating card (drag up to grow to a full page, drag down or tap the backdrop to close).
            .cyCardSheet(isPresented: editorShown, expandable: true) {
                if let action = activeEditor ?? cardEditor {
                    ClubDirectorEditorCard {
                        PlayDirectorCommandEditor(projection: projection, action: action) { command in
                            activeEditor = nil
                            onSubmitCommand?(command)
                        }
                    }
                }
            }
            .cyCardSheet(isPresented: $showingIncidents, expandable: true) {
                ClubDirectorEditorCard {
                    PlayDirectorIncidentEditor(projection: projection) { command in
                        showingIncidents = false
                        onSubmitCommand?(command)
                    }
                }
            }
            .onChange(of: activeEditor) { _, action in
                if let action { cardEditor = action }
            }
        }
        if let visible = projection.leaderboardVisible, !finished {
            Section {
                if leaderboardRows.isEmpty {
                    Text("club.director.leaderboardEmpty").foregroundStyle(.secondary)
                } else {
                    ForEach(Array(leaderboardRows.enumerated()), id: \.offset) { index, row in
                        LabeledContent {
                            if let value = Self.firstText(row, ["value", "scoreText", "score"]) { Text(verbatim: value).monospacedDigit() }
                        } label: {
                            clubDirectorName(Self.firstText(row, ["title", "teamName", "nickname", "name"]), prefix: "\(index + 1). ")
                            if let sub = Self.firstText(row, ["subtitle", "progressText"]) { Text(verbatim: sub) }
                        }
                    }
                }
                if actions.contains("SET_LEADERBOARD_VISIBILITY") {
                    Button(action: onToggleLeaderboard) {
                        Label(visible ? LocalizedStringKey("club.director.hideLeaderboard") : LocalizedStringKey("club.director.showLeaderboard"),
                              systemImage: visible ? "eye.slash" : "eye")
                    }
                    .accessibilityIdentifier("club.topic.director.toggleLeaderboard")
                }
            } header: {
                Text("club.director.leaderboard")
            }
        }
        if ended { recapSections }
    }

    /// CLB-r11-topic-detail-03 (MP topic-detail wxml:296-312; director.js:280-305, 829-905): once the session has
    /// FINISHED, 活动复盘 shows the recap metrics (first three, then 完成情况), 节点完成 per station and the 榜单 rows,
    /// with 显示/隐藏榜单 and 复制复盘数据 where the projection offers them; without a recap it reads 复盘尚未生成.
    @ViewBuilder private var recapSections: some View {
        if let recap {
            let metrics = Self.recapMetrics(recap)
            let stations = recap["stations"].array ?? []
            Section {
                if !metrics.isEmpty {
                    ClubDirectorRecapTiles(metrics: Array(metrics.prefix(3)))
                }
                if projection.leaderboardVisible != nil, actions.contains("SET_LEADERBOARD_VISIBILITY") {
                    let visible = projection.leaderboardVisible == true
                    Button(action: onToggleLeaderboard) {
                        Label(visible ? LocalizedStringKey("club.director.hideLeaderboard") : LocalizedStringKey("club.director.showLeaderboard"),
                              systemImage: visible ? "eye.slash" : "eye")
                    }
                    .disabled(phase != "ready")
                    .accessibilityIdentifier("club.topic.director.recap.toggleLeaderboard")
                }
                if recap["exportAvailable"].bool == true {
                    Button(action: onExportRecap) { Label("club.director.recap.copy", systemImage: "doc.on.doc") }
                        .disabled(phase != "ready")
                        .accessibilityIdentifier("club.topic.director.recap.copy")
                }
            } header: {
                Text("club.director.recap.title")
            }
            if metrics.count > 3 {
                Section {
                    ForEach(Array(metrics.dropFirst(3).enumerated()), id: \.offset) { _, metric in metricRow(metric) }
                } header: {
                    Text("club.director.recap.completion")
                }
            }
            Section {
                if leaderboardRows.isEmpty {
                    Text("club.director.leaderboardEmpty").foregroundStyle(.secondary)
                } else {
                    ForEach(Array(leaderboardRows.enumerated()), id: \.offset) { index, row in
                        LabeledContent {
                            if let value = Self.firstText(row, ["value", "scoreText", "score"]) { Text(verbatim: value).monospacedDigit() }
                        } label: {
                            clubDirectorName(Self.firstText(row, ["title", "teamName", "nickname", "name"]), prefix: "\(index + 1). ")
                        }
                    }
                }
            } header: {
                Text("club.director.recap.leaderboard")
            }
            if !stations.isEmpty {
                Section {
                    ForEach(Array(stations.enumerated()), id: \.offset) { _, station in
                        VStack(alignment: .leading, spacing: 2) {
                            clubDirectorName(station["nodeName"].text)
                            let subtitle = stationSubtitle(station)
                            if !subtitle.isEmpty { Text(verbatim: subtitle).font(.subheadline).foregroundStyle(.secondary) }
                        }
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("club.director.recap.stations")
                }
            }
        } else {
            Section {
                Text("club.director.recap.pending").foregroundStyle(.secondary)
            } header: {
                Text("club.director.recap.title")
            }
        }
    }

    /// MP director.js:280-286 `recapMetricView`: label from label / name / key, the value as text; an item without
    /// a label or a value is dropped (never shown as 「—」).
    static func recapMetrics(_ recap: PlayWireValue) -> [ClubDirectorRecapMetric] {
        let items = recap["metrics"].array ?? []
        var result: [ClubDirectorRecapMetric] = []
        for item in items {
            let label = firstText(item, ["label", "name", "key"]) ?? ""
            let raw = item["value"]
            var value: String? = raw.text
            if value == nil, let whole = raw.integer { value = String(whole) }
            if value == nil, let fraction = raw.double { value = String(fraction) }
            guard !label.isEmpty, let value else { continue }
            result.append(ClubDirectorRecapMetric(label: label, value: value, unit: item["unit"].text ?? ""))
        }
        return result
    }

    private func metricRow(_ metric: ClubDirectorRecapMetric) -> some View {
        LabeledContent {
            Text(verbatim: metric.unit.isEmpty ? metric.value : metric.value + " " + metric.unit).monospacedDigit()
        } label: {
            Text(verbatim: metric.label)
        }
    }

    /// MP director.js:295-305 recapStationRow: 到达 N 人 · 完成 N · 兜底 N · 打回 N.
    private func stationSubtitle(_ station: PlayWireValue) -> String {
        var parts: [String] = []
        if let arrived = station["arrivedPlayers"].integer { parts.append(appLocalized("club.director.recap.arrived \(arrived)", locale: locale)) }
        if let done = station["normalCompletedCount"].integer { parts.append(appLocalized("club.director.recap.completed \(done)", locale: locale)) }
        if let fallback = station["fallbackCompletedCount"].integer, fallback > 0 { parts.append(appLocalized("club.director.recap.fallback \(fallback)", locale: locale)) }
        if let rejected = station["rejectedCount"].integer, rejected > 0 { parts.append(appLocalized("club.director.recap.rejected \(rejected)", locale: locale)) }
        return parts.joined(separator: " · ")
    }

    private func directorEmbeddedTile(
        key: LocalizedStringKey,
        symbol: String,
        tint: Color,
        disabled: Bool,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: symbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(tint)
                Text(key)
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x2)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .strokeBorder(CYDS.Tone.hairline, lineWidth: 1)
            )
            .opacity(disabled ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityIdentifier("club.topic.director.tool." + id)
    }

    private func tool(_ key: LocalizedStringKey, _ symbol: String, id: String) -> some View {
        Button(action: onOpenTool) { Label(key, systemImage: symbol) }
            .accessibilityIdentifier("club.topic.director.tool." + id)
    }

    private static func firstText(_ value: PlayWireValue, _ keys: [String]) -> String? {
        for key in keys {
            if let text = value[key].text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty { return text }
            if let number = value[key].integer { return String(number) }
        }
        return nil
    }
}

/// One 活动复盘 number (MP `recapMetricView`).
struct ClubDirectorRecapMetric: Equatable {
    let label: String
    let value: String
    let unit: String
}

/// MP topic-detail D9 (Figma 289:523, `cdrecap__metrics`): the first three recap numbers as big tiles, value with a
/// small unit over the label. Side by side when they fit; stacked at large Dynamic Type.
struct ClubDirectorRecapTiles: View {
    let metrics: [ClubDirectorRecapMetric]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: CYSpacing.md) { tiles }
            VStack(alignment: .leading, spacing: CYSpacing.sm) { tiles }
        }
        .padding(.vertical, CYSpacing.xs)
        .accessibilityIdentifier("club.topic.director.recap.tiles")
    }

    @ViewBuilder private var tiles: some View {
        ForEach(Array(metrics.enumerated()), id: \.offset) { _, metric in
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(verbatim: metric.value)
                        .cyText(.numericTitle, weight: .semibold, monospacedDigit: true)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    if !metric.unit.isEmpty {
                        Text(verbatim: metric.unit).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Text(verbatim: metric.label)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

/// Floating-card frame for the director editors (`PlayDirectorCommandEditor` / `PlayDirectorIncidentEditor` are
/// scrolling pages): a resting height so the card has room, the card grows to a full page on an upward drag.
private struct ClubDirectorEditorCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        CYFloatingCard {
            content
                .frame(minHeight: 480)
        } footer: {
            EmptyView()
        }
        .themeDomain(.player)
    }
}
