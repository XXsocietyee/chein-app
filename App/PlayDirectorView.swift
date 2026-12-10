import SwiftUI
import UIKit

@MainActor struct PlayDirectorView: View {
    @Bindable var model: PlayDirectorCoordinator
    @Environment(\.locale) private var locale
    @Environment(\.popupCloseActions) private var popupCloseActions
    @State private var editor: PlayDirectorAction?
    @State private var showingTeams = false
    @State private var showingIncidents = false
    @State private var showingPlanFallbackSheet = false
    @State private var planFallbackReason = ""
    @State private var planFallbackStatus: PlayPlanFallbackStatus?
    @State private var showingPlanFallbackConfirm = false
    @State private var planFallbackBusy = false
    @State private var toastMessage: String?
    var body: some View {
        List {
            Section {
                LabeledContent("playx.state") { PlayRuntimePhaseText(phase: model.phase) }
                Button {
                    Task { await model.load() }
                } label: {
                    Label("playx.refresh", systemImage: "arrow.clockwise")
                }
                .disabled(model.phase == "submitting")
                if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
                if model.phase == "unknown" {
                    Text("playx.unknown.body")
                        .foregroundStyle(CYDS.Tone.text2)
                    Button("playx.reconcile") { Task { await model.recover() } }
                    Button("playx.retryExact") { Task { await model.retryExact() } }
                }
            }
            if model.projection == nil, model.phase == "loading" {
                CYSkeleton(variant: .detail, label: "playx.loading")
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("playx.director.loading")
            }
            if let projection = model.projection {
                projectionSections(projection)
            }
        }.cyGroupedSurface().privacySensitive().cyPageTitle("playx.director.title").accessibilityIdentifier("playx.director.view")
            .task {
                await model.load()
                #if DEBUG
                let args = ProcessInfo.processInfo.arguments
                if let idx = args.firstIndex(of: "--uitesting-director-sheet"), args.indices.contains(idx + 1) {
                    switch args[idx + 1] {
                    case "unlock": editor = .unlock
                    case "teams": showingTeams = true
                    case "assign": editor = .assign
                    case "incidents": showingIncidents = true
                    case "broadcast": editor = .broadcast
                    default: break
                    }
                }
                #endif
            }
            // v3 §10.1: the director editors switch audience / incident type with a segmented control, so they
            // open as a floating card (expandable to a page) instead of a detented sheet.
            .cyCardSheet(isPresented: Binding(get: { editor != nil }, set: { if !$0 { editor = nil } }), expandable: true) {
                if let projection = model.projection, let action = editor {
                    CYFloatingCard {
                        NavigationStack { PlayDirectorCommandEditor(projection: projection, action: action) { command in editor = nil; Task { await model.submit(command) } } }
                    } footer: {
                        EmptyView()
                    }
                }
            }
            .cySheet(isPresented: $showingTeams) {
                if let projection = model.projection {
                    ClubDirectorTeamSheet(
                        teams: ClubDirectorTeamSheetRows.teams(projection),
                        broadcasts: ClubDirectorTeamSheetRows.broadcasts(projection)
                    )
                    .presentationDragIndicator(.visible)
                }
            }
            .cyCardSheet(isPresented: $showingIncidents, expandable: true) { incidentSheet }
            .cySheet(isPresented: $showingPlanFallbackSheet) {
                if let projection = model.projection {
                    NavigationStack {
                        ScrollView {
                            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                                if planFallbackStatus?.available == false {
                                    CYGroupedCard {
                                        Text(verbatim: PlayCloseCopy.text("当前暂无待处理的 Plan Fallback", "No active Plan Fallback state.", locale))
                                            .cyText(.caption)
                                            .foregroundStyle(CYDS.Tone.text2)
                                    }
                                }
                                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                    Text(verbatim: PlayCloseCopy.text("收尾原因", "Fallback reason", locale))
                                        .cyText(.label).foregroundStyle(CYDS.Tone.text2)
                                    CYGroupedCard {
                                        TextField(
                                            PlayCloseCopy.text("说明默认结局收尾原因（最多 500 字）", "Reason (up to 500 chars)", locale),
                                            text: $planFallbackReason,
                                            axis: .vertical
                                        )
                                        .lineLimit(3...8)
                                        .onChange(of: planFallbackReason) { _, newValue in
                                            if newValue.count > 500 { planFallbackReason = String(newValue.prefix(500)) }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, CYDS.Space.pageX)
                            .padding(.vertical, CYDS.Space.x4)
                        }
                        .scrollDismissesKeyboard(.interactively)
                        .cyLiquidCanvas()
                        .cyBottomCTA {
                            Button {
                                guard (try? PlayPlanFallbackStatus.validatedReason(planFallbackReason)) != nil else {
                                    toastMessage = PlayCloseCopy.text("请填写 1–500 字收尾原因", "Enter 1–500 chars reason", locale)
                                    return
                                }
                                showingPlanFallbackSheet = false
                                showingPlanFallbackConfirm = true
                            } label: {
                                Text(verbatim: PlayCloseCopy.text("提交默认结局收尾", "Submit default wrap-up", locale))
                            }
                            .buttonStyle(CYDSButtonStyle(kind: .primary))
                        }
                        .cyPageTitle(verbatim: PlayCloseCopy.text("默认结局收尾", "Default Ending Fallback", locale))
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("playx.cancel") { showingPlanFallbackSheet = false }
                            }
                        }
                    }
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
                }
            }
            .cyModalOverlay(isPresented: showingPlanFallbackConfirm) {
                if let projection = model.projection {
                    PlayDirectorPlanFallbackConfirmModal(
                        reason: planFallbackReason,
                        busy: planFallbackBusy,
                        onCancel: { showingPlanFallbackConfirm = false },
                        onConfirm: {
                            guard let submit = popupCloseActions.submitPlanFallback else {
                                showingPlanFallbackConfirm = false
                                toastMessage = PlayCloseCopy.text("当前账号暂无权执行默认收尾", "No permission to submit fallback", locale)
                                return
                            }
                            planFallbackBusy = true
                            Task {
                                defer { planFallbackBusy = false; showingPlanFallbackConfirm = false }
                                switch await submit(projection.activityID, projection.revision, planFallbackReason) {
                                case .success:
                                    planFallbackReason = ""
                                    toastMessage = PlayCloseCopy.text("已确认默认结局收尾", "Default wrap-up submitted", locale)
                                    await model.load()
                                case .failure:
                                    toastMessage = PlayCloseCopy.text("默认结局收尾未成功", "Default wrap-up failed", locale)
                                }
                            }
                        }
                    )
                }
            }
            .cyToast(verbatimMessage: $toastMessage)
        .cyDomainScreen(.game)
    }

    /// MP topic-detail wxml:414-422: 现场事件 is one sheet for station pause / resume and submission reject.
    @ViewBuilder private var incidentSheet: some View {
        if let projection = model.projection {
            CYFloatingCard {
                NavigationStack {
                    PlayDirectorIncidentEditor(projection: projection) { command in
                        showingIncidents = false
                        Task { await model.submit(command) }
                    }
                }
            } footer: {
                EmptyView()
            }
        }
    }

    @ViewBuilder
    private func projectionSections(_ projection: PlayDirectorProjection) -> some View {
        Section("playx.director.readiness") {
            LabeledContent("playx.state") { Text(verbatim: projection.status) }
            LabeledContent("playx.advanced.version") { Text(verbatim: String(projection.revision)) }
            let readiness = projection.club["readiness"]
            if let ready = readiness["readyStations"].integer, let required = readiness["requiredStations"].integer {
                LabeledContent("playx.director.stationProgress") { Text(verbatim: "\(ready) / \(required)").monospacedDigit().accessibilityLabel(Text("a11y.value.ofTotal \(ready) \(required)")) }
            } else { Text("playx.director.unknownCounts") }
            ForEach(Array((readiness["blockers"].array ?? []).enumerated()), id: \.offset) { _, blocker in if let text = blocker.text { Text(verbatim: text) } }
        }
        if projection.playMode == "ROUTE" {
            SharedRunControlSection(activityID: projection.activityID, expectedRevision: projection.revision)
        }
        directorActionsSection(projection)
        directorStationsAndTeamsSections(projection)
        directorBroadcastsAndSubmissionsSections(projection)
        directorRecapSection(projection)
    }

    /// a11y-dt r3 run 58: a missing name shows "—" but VoiceOver says "Unknown" / "未知", never "dash".
    static func nameText(_ name: String?) -> Text {
        guard let name, !name.isEmpty else { return Text(verbatim: "—").accessibilityLabel(Text("growth.unknownValue")) }
        return Text(verbatim: name)
    }

    /// MP D6 merges 角色接管 into the 角色分配 sheet, so TAKEOVER_ROLE has no own entry while ASSIGN_ROLES is offered.
    static func listsAction(_ action: PlayDirectorAction, projection: PlayDirectorProjection, hidden: [PlayDirectorAction]) -> Bool {
        let available = projection.availableActions
        guard available.contains(action.rawValue), !hidden.contains(action) else { return false }
        if action == .takeover, available.contains(PlayDirectorAction.assign.rawValue) { return false }
        return true
    }

    @ViewBuilder
    private func directorActionsSection(_ projection: PlayDirectorProjection) -> some View {
        let incidentActions: [PlayDirectorAction] = [.pause, .resume, .reject]
        let coreActions: Set<PlayDirectorAction> = [.unlock, .assign, .takeover]
        let otherActions: [PlayDirectorAction] = PlayDirectorAction.allCases.filter {
            Self.listsAction($0, projection: projection, hidden: incidentActions) && !coreActions.contains($0)
        }
        let canUnlock = Self.listsAction(.unlock, projection: projection, hidden: []) && !projection.chapterOptions.isEmpty
        let hasTeams = !projection.teams.isEmpty
        let canAssign = Self.listsAction(.assign, projection: projection, hidden: []) && !projection.roles.isEmpty
        let incidentRows = PlayDirectorIncidents.rows(projection)
        let hasIncidents = !incidentRows.isEmpty && incidentActions.contains { projection.availableActions.contains($0.rawValue) }
        let isReady = model.phase == "ready"

        if canUnlock || hasTeams || canAssign || hasIncidents {
            Section("club.director.tools") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: CYDS.Space.x3), GridItem(.flexible(), spacing: CYDS.Space.x3)], spacing: CYDS.Space.x3) {
                    if canUnlock {
                        directorToolTile(
                            title: LocalizedStringKey("club.director.tool.chapterRelease"),
                            subtitle: PlayCloseCopy.text("\(projection.chapterOptions.count) 章可放行", "\(projection.chapterOptions.count) chapters", locale),
                            systemImage: "lock.open.fill",
                            tint: CYDS.Tone.accent,
                            disabled: !isReady,
                            id: "playx.director.action.\(PlayDirectorAction.unlock.rawValue)"
                        ) { editor = .unlock }
                    }
                    if hasTeams {
                        directorToolTile(
                            title: LocalizedStringKey("club.director.tool.teamProgress"),
                            subtitle: PlayCloseCopy.text("\(projection.teams.count) 支队伍", "\(projection.teams.count) teams", locale),
                            systemImage: "flag.2.crossed.fill",
                            tint: CYDS.Tone.text,
                            disabled: false,
                            id: "playx.director.action.teams"
                        ) { showingTeams = true }
                    }
                    if canAssign {
                        directorToolTile(
                            title: LocalizedStringKey("club.director.tool.roleAssignment"),
                            subtitle: PlayCloseCopy.text("\(projection.roles.count) 名成员", "\(projection.roles.count) members", locale),
                            systemImage: "person.2.badge.gearshape.fill",
                            tint: CYDS.Tone.text,
                            disabled: !isReady,
                            id: "playx.director.action.\(PlayDirectorAction.assign.rawValue)"
                        ) { editor = .assign }
                    }
                    if hasIncidents {
                        directorToolTile(
                            title: LocalizedStringKey("playx.director.incident.title"),
                            subtitle: PlayCloseCopy.text("\(incidentRows.count) 条待处理", "\(incidentRows.count) active", locale),
                            systemImage: "bolt.badge.clock.fill",
                            tint: CYDS.Tone.warning,
                            disabled: !isReady,
                            id: "playx.director.action.incidents"
                        ) { showingIncidents = true }
                    }
                }
                .listRowInsets(EdgeInsets(top: CYDS.Space.x2, leading: 0, bottom: CYDS.Space.x2, trailing: 0))
                .listRowBackground(Color.clear)
            }
        }

        Section("playx.director.actions") {
            ForEach(otherActions) { action in
                Button {
                    editor = action
                } label: {
                    HStack(spacing: CYDS.Space.x3) {
                        Image(systemName: directorActionSymbol(action))
                            .font(.body.weight(.semibold))
                            .foregroundStyle(action == .finish ? CYDS.Tone.danger : CYDS.Tone.text)
                            .frame(width: 24)
                        Text(LocalizedStringKey("playx.director.action." + action.rawValue))
                            .foregroundStyle(action == .finish ? CYDS.Tone.danger : CYDS.Tone.text)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!isReady || (action == .start && !projection.canStart))
                .accessibilityIdentifier("playx.director.action.\(action.rawValue)")
            }
            Button {
                showingPlanFallbackSheet = true
                Task {
                    if let load = popupCloseActions.loadPlanFallback {
                        planFallbackStatus = await load(projection.activityID, projection.revision)
                    }
                }
            } label: {
                HStack(spacing: CYDS.Space.x3) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(CYDS.Tone.text2)
                        .frame(width: 24)
                    Text(verbatim: PlayCloseCopy.text("默认结局收尾（Plan Fallback）", "Default ending fallback", locale))
                        .foregroundStyle(CYDS.Tone.text)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                }
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!isReady)
            .accessibilityIdentifier("playx.director.action.planFallback")
        }
    }

    private func directorToolTile(
        title: LocalizedStringKey,
        subtitle: String,
        systemImage: String,
        tint: Color,
        disabled: Bool,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                HStack {
                    Image(systemName: systemImage)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(tint)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)
                    Text(verbatim: subtitle)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
            .padding(CYDS.Space.x3)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .strokeBorder(CYDS.Tone.hairline, lineWidth: 1)
            )
            .opacity(disabled ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityIdentifier(id)
    }

    private func directorActionSymbol(_ action: PlayDirectorAction) -> String {
        switch action {
        case .broadcast: return "megaphone.fill"
        case .prepare: return "checklist"
        case .start: return "play.fill"
        case .finish: return "flag.checkered"
        case .visibility: return "list.number"
        default: return "slider.horizontal.3"
        }
    }

    @ViewBuilder
    private func directorStationsAndTeamsSections(_ projection: PlayDirectorProjection) -> some View {
        Section("playx.director.stations") {
            ForEach(Array(projection.stations.enumerated()), id: \.offset) { _, station in
                VStack(alignment: .leading, spacing: 5) {
                    Self.nameText(station["nodeName"].text ?? station["stationName"].text ?? station["name"].text).cyText(.cardTitle)
                    if let status = station["status"].text { Text(verbatim: status) }
                    if let reason = station["pauseReason"].text ?? station["blockedReason"].text ?? station["issue"].text { Text(verbatim: reason) }
                    if let eta = station["resumeEta"].text { LabeledContent("playx.player.resumeETA") { Text(verbatim: eta) } }
                    if let count = station["pendingVerificationCount"].integer { LabeledContent("playx.director.pendingCount") { Text(verbatim: String(count)) } }
                }
                .accessibilityElement(children: .combine)
            }
        }
        Section("playx.director.teams") {
            ForEach(Array(projection.teams.enumerated()), id: \.offset) { _, team in
                VStack(alignment: .leading) {
                    Self.nameText(team["name"].text ?? team["teamName"].text).cyText(.cardTitle)
                    if let completed = team["completedNodes"].integer, let total = team["totalNodes"].integer { Text(verbatim: "\(completed) / \(total)").monospacedDigit().accessibilityLabel(Text("a11y.value.ofTotal \(completed) \(total)")) }
                    if let stuck = team["blockedReason"].text ?? team["issue"].text { Text(verbatim: stuck) }
                    if let event = team["recentEvent"]["action"].text { Text(verbatim: event).cyText(.meta) }
                }
                .accessibilityElement(children: .combine)
            }
        }
        Section("playx.director.roles") {
            ForEach(Array(projection.roles.enumerated()), id: \.offset) { _, role in
                LabeledContent { Self.nameText(role["roleName"].text ?? role["roleLabel"].text) } label: { Self.nameText(role["memberName"].text ?? role["name"].text) }
            }
        }
    }

    @ViewBuilder
    private func directorBroadcastsAndSubmissionsSections(_ projection: PlayDirectorProjection) -> some View {
        Section("playx.director.broadcasts") {
            ForEach(Array((projection.club["broadcasts"].array ?? []).enumerated()), id: \.offset) { _, broadcast in
                VStack(alignment: .leading) {
                    if let content = broadcast["content"].text { Text(verbatim: content) }
                    if let status = broadcast["receiptStatus"].text ?? broadcast["status"].text { Text(verbatim: status).cyText(.meta) }
                    if let count = broadcast["recipientCount"].integer { LabeledContent("playx.director.recipients") { Text(verbatim: String(count)) } }
                }
                .accessibilityElement(children: .combine)
            }
        }
        Section("playx.director.submissions") {
            Text("playx.director.noEvidence").cyText(.bodyCompact)
            ForEach(Array(projection.submissions.enumerated()), id: \.offset) { _, submission in
                VStack(alignment: .leading) {
                    Self.nameText(submission["nodeName"].text)
                    if let status = submission["status"].text { Text(verbatim: status) }
                    if let reason = submission["decisionReason"].text { Text(verbatim: reason) }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder
    private func directorRecapSection(_ projection: PlayDirectorProjection) -> some View {
        Section("playx.director.recap") {
            if let recap = try? PlayDirectorRecap.normalize(projection.club["recap"]) {
                if let generated = recap["generatedAt"].text { Text(verbatim: generated) }
                ForEach(Array((recap["metrics"].array ?? []).enumerated()), id: \.offset) { _, metric in
                    if let label = metric["label"].text, let value = metric["value"].integer {
                        LabeledContent { Text(verbatim: "\(value) \(metric["unit"].text ?? "")") } label: { Text(verbatim: label) }
                    }
                }
                if recap["exportAvailable"].bool == true {
                    Button("playx.director.copyRecap") {
                        Task {
                            if let export = await model.exportRecap() {
                                LocalPasteboard.copy(export)
                                toastMessage = PlayCloseCopy.text("已复制复盘", "Recap copied", locale)
                            }
                        }
                    }
                        .disabled(model.phase != "ready").accessibilityIdentifier("playx.director.copyRecap")
                }
            } else { Text("playx.director.recapPending") }
        }
    }
}
@MainActor struct PlayDirectorCommandEditor: View {
    let projection: PlayDirectorProjection
    let action: PlayDirectorAction
    let submit: (PlayDirectorCommand) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var teamID = 0
    @State private var memberID = 0
    @State private var sourceMemberID = 0
    @State private var roleCode = ""
    @State private var takeoverSource = ""
    @State private var takeoverTarget = 0
    @State private var nodeID = 0
    @State private var chapterID = 0
    @State private var submissionID = 0
    @State private var targetType = "ALL"
    @State private var content = ""
    @State private var reason = ""
    @State private var resumeETA = ""
    @State private var planCode = ""
    @State private var visible = false
    @State private var draft: PlayDirectorCommand?
    @State private var confirm = false
    @State private var invalid = false
    var body: some View {
        Form {
            if action == .broadcast {
                broadcastBody
            } else if action == .unlock {
                chapterBody
            } else if action == .assign || action == .takeover {
                roleBody
            } else {
                commandBody
            }
        }.scrollContentBackground(.hidden).cyLiquidCanvas()
            .cyBottomCTA {
                // One white primary for every editor kind (v3 §5); its title and readiness follow the action.
                Button { primaryTap() } label: {
                    primaryTitle
                }
                .buttonStyle(.cy(.primary, fullWidth: true))
                .disabled(!primaryReady)
                .accessibilityIdentifier("playx.director.review")
            }
            .cyPageTitle(verbatim: editorTitle)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("playx.cancel") { dismiss() }.accessibilityIdentifier("playx.director.cancelEditor") } }
            .cyModalOverlay(isPresented: confirm) {
                CYModal(
                    title: PlayCloseCopy.text("确认指令", "Confirm command", locale),
                    message: directorLocalized(noticeKey),
                    cancelTitle: PlayCloseCopy.cancel(locale),
                    confirmTitle: PlayCloseCopy.confirm(locale),
                    onCancel: { confirm = false },
                    onConfirm: {
                        confirm = false
                        if let draft { submit(draft) }
                    }
                )
            }
    }
    /// MP club-director-broadcast-sheet: 发给 → 范围 → rows → 内容 → 发送给 N 人 (one primary).
    @ViewBuilder private var broadcastBody: some View {
        PlayDirectorBroadcastSections(projection: projection, targetType: $targetType, teamID: $teamID, roleCode: $roleCode, content: $content)
        if invalid {
            Section { Text("playx.director.invalid").foregroundStyle(CYDS.Tone.danger) }
        }
    }
    /// MP club-director-chapter-sheet: chapter rows → 现场原因（选填） → 放行 (one primary).
    @ViewBuilder private var chapterBody: some View {
        PlayDirectorChapterSections(projection: projection, chapterID: $chapterID, reason: $reason)
        if invalid {
            Section { Text("playx.director.invalid").foregroundStyle(CYDS.Tone.danger) }
        }
    }
    /// MP club-director-role-sheet: 选择成员 → 分配角色 → 角色接管 → 确认分配 (or 确认接管 while a takeover is open).
    @ViewBuilder private var roleBody: some View {
        PlayDirectorRoleSections(projection: projection,
                                 canTakeover: projection.availableActions.contains(PlayDirectorAction.takeover.rawValue),
                                 teamID: $teamID, memberID: $memberID, roleCode: $roleCode,
                                 takeoverSource: $takeoverSource, takeoverTarget: $takeoverTarget, reason: $reason)
        if invalid {
            Section { Text("playx.director.invalid").foregroundStyle(CYDS.Tone.danger) }
        }
    }
    /// The pinned primary: MP 发送给 N 人 / 放行 / 确认分配 (确认接管) / 预览指令, by editor kind.
    @ViewBuilder private var primaryTitle: some View {
        switch action {
        case .broadcast: broadcastSendTitle
        case .unlock: Text("playx.director.chapter.confirm")
        case .assign, .takeover: roleConfirmTitle
        default: Text("playx.review")
        }
    }
    private var primaryReady: Bool {
        switch action {
        case .broadcast: return broadcastReady
        case .unlock: return chapterID > 0
        case .assign, .takeover: return roleReady
        default: return true
        }
    }
    private func primaryTap() {
        switch action {
        case .assign, .takeover: prepareRole()
        default: prepare()
        }
    }
    @ViewBuilder private var roleConfirmTitle: some View {
        if takeoverSource.isEmpty { Text("playx.director.role.confirm") } else { Text("playx.director.role.confirmTakeover") }
    }
    private var roleTakeoverMember: PlayDirectorRoles.Member? {
        PlayDirectorRoles.takeoverSources(projection).first { $0.id == takeoverSource }
    }
    private var roleReady: Bool {
        if let source = roleTakeoverMember {
            return PlayDirectorRoles.takeoverPayload(projection, source: source, targetMemberID: takeoverTarget, reason: reason) != nil
        }
        return PlayDirectorRoles.assignPayload(teamID: teamID, memberID: memberID, roleCode: roleCode) != nil
    }
    private func prepareRole() {
        var roleAction = PlayDirectorAction.assign
        var payload: [String: PlayWireValue]?
        if let source = roleTakeoverMember {
            roleAction = .takeover
            payload = PlayDirectorRoles.takeoverPayload(projection, source: source, targetMemberID: takeoverTarget, reason: reason)
        } else {
            payload = PlayDirectorRoles.assignPayload(teamID: teamID, memberID: memberID, roleCode: roleCode)
        }
        guard let payload else { invalid = true; return }
        do {
            let command = try PlayDirectorCommand(activityID: projection.activityID, nodeID: nil,
                expectedRevision: projection.revision, action: roleAction, payload: payload)
            guard projection.allows(command) else { throw PlayExperienceError.invalidAction }
            draft = command; confirm = true; invalid = false
        } catch { invalid = true }
    }
    /// MP wxml:376: 角色分配 · 成员名 once a member is picked.
    private var roleTitle: String {
        let member = PlayDirectorRoles.members(projection, teamID: teamID).first { $0.memberID == memberID }
        if let name = member?.name { return directorLocalized("playx.director.role.titleMember \(name)") }
        return directorLocalized("playx.director.role.title")
    }
    private var editorTitle: String {
        switch action {
        case .assign, .takeover: return roleTitle
        case .broadcast: return directorLocalized("club.topic.broadcast")
        case .unlock: return PlayDirectorChapterRelease.title(projection, locale: locale)
        default: return directorLocalized("playx.director.title")
        }
    }
    private var broadcastRecipients: Int? {
        let selected = targetType == "TEAM" ? String(teamID) : (targetType == "ROLE" ? roleCode : "")
        return PlayDirectorBroadcastAudience.recipientCount(targetType, selectedID: selected, projection: projection)
    }
    /// director.js:409 confirm-disabled: no confirmed recipients or no text.
    private var broadcastReady: Bool {
        (broadcastRecipients ?? 0) > 0 && !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    @ViewBuilder private var broadcastSendTitle: some View {
        if let count = broadcastRecipients, count > 0 {
            Text("playx.director.broadcast.sendTo \(count)")
        } else {
            Text("playx.director.broadcast.send")
        }
    }
    @ViewBuilder private var commandBody: some View {
            Section {
                Text(LocalizedStringKey("playx.director.action." + action.rawValue)).cyText(.cardTitle)
                Text("playx.director.commandNotice").cyText(.bodyCompact)
                if action == .assign || action == .takeover {
                    idPicker("playx.director.team", rows: projection.teams, idKey: "teamId", labelKeys: ["name", "teamName"], selection: $teamID)
                }
                if action == .assign {
                    Picker("playx.director.role", selection: $roleCode) {
                        Text("playx.choose").tag("")
                        ForEach(Array(projection.roleOptions.enumerated()), id: \.offset) { _, role in
                            if let code = PlayDirectorProjection.roleCode(role) { Text(verbatim: role["roleName"].text ?? role["label"].text ?? code).tag(code) }
                        }
                    }
                }
                if action == .assign || action == .takeover {
                    let members = projection.roles.filter { $0["teamId"].integer == teamID }
                    if action == .takeover {
                        idPicker("playx.director.sourceMember", rows: members.filter { ($0["confirmationStatus"].text ?? $0["status"].text) == "CONFIRMED" }, idKey: "memberId", labelKeys: ["memberName", "name"], selection: $sourceMemberID)
                    }
                    idPicker("playx.director.member", rows: action == .takeover ? members.filter { (PlayDirectorProjection.roleCode($0) ?? "").isEmpty } : members, idKey: "memberId", labelKeys: ["memberName", "name"], selection: $memberID)
                }
                if action == .pause || action == .resume {
                    idPicker("playx.director.station", rows: projection.stations, idKey: "nodeId", labelKeys: ["nodeName", "stationName", "name"], selection: $nodeID)
                }
                if action == .unlock { idPicker("playx.director.chapter", rows: projection.chapterOptions, idKey: "chapterId", labelKeys: ["title"], selection: $chapterID) }
                if action == .reject { idPicker("playx.director.submission", rows: projection.submissions.filter { $0["status"].text == "PENDING" }, idKey: "submissionId", labelKeys: ["nodeName"], selection: $submissionID) }
                if [.takeover, .unlock, .pause, .reject].contains(action) { TextField("playx.director.reason", text: $reason, axis: .vertical) }
                if action == .pause {
                    TextField("playx.player.resumeETA", text: $resumeETA)
                    let plans = projection.stations.first { $0["nodeId"].integer == nodeID }?["fallbackPlanOptions"].array ?? []
                    Picker("playx.director.fallback", selection: $planCode) {
                        Text("playx.director.noFallback").tag("")
                        ForEach(Array(plans.enumerated()), id: \.offset) { _, plan in if let code = plan["planCode"].text { Text(verbatim: code).tag(code) } }
                    }
                }
                if action == .visibility { Toggle("playx.director.showLeaderboard", isOn: $visible) }
            }
            if invalid {
                Section { Text("playx.director.invalid").foregroundStyle(CYColor.dangerText) }
            }
    }
    private var noticeKey: String.LocalizationValue {
        switch action {
        case .finish: return "playx.director.finishNotice"
        case .broadcast: return "playx.director.broadcastNotice"
        case .unlock: return "playx.director.chapter.caption"
        default: return "playx.director.commandNotice"
        }
    }
    private func directorLocalized(_ key: String.LocalizationValue) -> String {
        appLocalized(key, locale: locale)
    }
    private func idPicker(_ key: String, rows: [PlayWireValue], idKey: String, labelKeys: [String], selection: Binding<Int>) -> some View {
        Picker(LocalizedStringKey(key), selection: selection) {
            Text("playx.choose").tag(0)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                if let id = row[idKey].integer { Text(verbatim: labelKeys.compactMap { row[$0].text }.first ?? "#\(id)").tag(id) }
            }
        }
    }
    private func prepare() {
        var payload: [String: PlayWireValue] = [:]
        switch action {
        case .prepare, .start, .finish, .resume: break
        case .assign: payload = ["teamId": .int(teamID), "assignments": .array([.object(["memberId": .int(memberID), "roleCode": .string(roleCode)])])]
        case .takeover: payload = ["teamId": .int(teamID), "sourceMemberId": .int(sourceMemberID), "targetMemberId": .int(memberID), "reason": .string(reason)]
        case .broadcast:
            payload = ["targetType": .string(targetType), "content": .string(content.trimmingCharacters(in: .whitespacesAndNewlines))]
            if targetType == "TEAM" { payload["targetId"] = .int(teamID) }
            if targetType == "ROLE" { payload["roleCode"] = .string(roleCode) }
        case .unlock: payload = PlayDirectorChapterRelease.payload(chapterID: chapterID, reason: reason)
        case .visibility: payload = ["visible": .bool(visible)]
        case .pause:
            payload = ["reasonCode": .string("ONSITE"), "reason": .string(reason), "resumeEta": .string(resumeETA)]
            if !planCode.isEmpty, let plan = projection.stations.first(where: { $0["nodeId"].integer == nodeID })?["fallbackPlanOptions"].array?.first(where: { $0["planCode"].text == planCode }) {
                payload["fallbackPlanCode"] = .string(planCode); payload["fallbackPlanVersion"] = plan["version"]
            }
        case .reject: payload = ["submissionId": .int(submissionID), "reasonCode": .string("ONSITE_REJECT"), "reason": .string(reason)]
        }
        do {
            let command = try PlayDirectorCommand(activityID: projection.activityID, nodeID: [.pause, .resume].contains(action) ? nodeID : nil,
                expectedRevision: projection.revision, action: action, payload: payload)
            guard projection.allows(command) else { throw PlayExperienceError.invalidAction }; draft = command; confirm = true; invalid = false
        } catch { invalid = true }
    }
}
