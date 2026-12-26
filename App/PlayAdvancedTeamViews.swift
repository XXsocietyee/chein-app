import SwiftUI

@MainActor struct PlayAdvancedTeamControls: View {
    @Bindable var model: PlayAdvancedCoordinator
    let surfaceID: UUID
    @State private var review: PlayAdvancedTeamReview?
    @State private var reviewIssue = false
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
        VStack(alignment: .leading, spacing: 16) {
            if let team = model.teamProjection {
                LabeledContent("advancedTeam.progress") { Text("\(team.completedUnits) / \(team.requiredTurns)").accessibilityLabel(Text("a11y.value.ofTotal \(Int(team.completedUnits)) \(Int(team.requiredTurns))")).monospacedDigit() }
                if let turn = team.turn { PlayAdvancedTurnBlock(turn: turn, isLeader: team.isLeader) }
                else { LabeledContent("advancedTeam.turnIndex") { Text(verbatim: String(team.turnIndex + 1)) } }
                LabeledContent("advancedTeam.myRole") {
                    if let role = team.myRoleDisplay { Text(verbatim: role) }
                    else { Text("advancedTeam.unassigned") }
                }
                LabeledContent { Text(verbatim: team.myTask ?? WP09Copy.unknown) } label: { Text(verbatim: W8Text.t("我的任务", "My task")) }
                LabeledContent { Text(verbatim: team.myEvidence.isEmpty ? WP09Copy.unknown : team.myEvidence.joined(separator: "\n")) } label: {
                    Text(verbatim: W8Text.t("我能贡献的证据", "Evidence I can contribute"))
                }
                LabeledContent { Text(verbatim: team.waitingOn(chinese: W8Text.isChinese)) } label: { Text(verbatim: W8Text.t("当前等谁", "Who is waited on")) }
                LabeledContent { Text(verbatim: team.myPrivateClues.isEmpty ? WP09Copy.unknown : team.myPrivateClues.joined(separator: "\n")) } label: {
                    Text(verbatim: W8Text.t("只属于我的线索", "Clues that are only mine"))
                }
                .privacySensitive()
                Text(team.assignment == "AUTO" ? "advancedTeam.auto" : team.isLeader ? "advancedTeam.leader" : "advancedTeam.leaderOnly").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                ForEach(team.members) { member in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verbatim: member.name).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                        if team.isLeader {
                            if let role = member.roleID { Text(verbatim: team.roleLabel(role)) }
                            else { Text("advancedTeam.unassigned") }
                        }
                        if team.isLeader && team.assignment == "LEADER" {
                            ForEach(team.roles) { role in
                                CYPillButton(verbatim: role.label, style: .secondary, fullWidth: false) { prepare(.assign(memberID: member.id, roleID: role.id)) }
                                    .disabled(!model.canTeamInteract || !team.canAssign(memberID: member.id, roleID: role.id))
                                    .accessibilityIdentifier("advancedTeam.assign.\(member.id).\(role.id)")
                            }
                        }
                    }
                }
                if team.completedUnits >= team.requiredTurns { CYStatusChip("advancedTeam.turnsRecorded", systemImage: "checkmark") }
                else {
                    CYPillButton("advancedTeam.complete") { prepare(.completeUnit) }
                        .disabled(!model.canTeamInteract || !team.canRequestUnit)
                        .accessibilityIdentifier("advancedTeam.complete")
                }
                if let state = model.state, state.remainingSeconds(nowMilliseconds: Int64(Date().timeIntervalSince1970 * 1000)) == 0 {
                    CYStatusChip("advancedTeam.expired", systemImage: "clock.badge.xmark").accessibilityIdentifier("advancedTeam.expired")
                }
            } else { CYEmptyState(systemImage: "person.3", "advancedTeam.unavailable") }
            if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
            if reviewIssue { CYStatusChip("advancedTeam.reviewChanged", systemImage: "exclamationmark.triangle").accessibilityIdentifier("advancedTeam.reviewChanged") }
        }
        }.accessibilityIdentifier("advancedTeam.controls")
        .cySheet(item: $review) { captured in Group {
            PlayAdvancedTeamReviewSheet(model: model, captured: captured) {
                review = nil
                Task { await model.submitTeamReview(captured) }
            } onCancel: {
                review = nil
            }
        }.cySheet(detents: [.large]) }
        .onChange(of: model.state?.version) { _, _ in review = nil }
        .onChange(of: model.isCurrent) { _, current in if !current { review = nil } }
        .onChange(of: scenePhase) { _, phase in if phase != .active { review = nil } }
        .onDisappear { review = nil }
    }
    private func prepare(_ action: PlayAdvancedTeamReview.Action) {
        do { review = try model.reviewTeamAction(action, surfaceID: surfaceID); reviewIssue = false }
        catch { review = nil; reviewIssue = true }
    }
}

/// The team-action review sheet: its own surface, so its confirm is that sheet's one primary (§5).
@MainActor private struct PlayAdvancedTeamReviewSheet: View {
    @Bindable var model: PlayAdvancedCoordinator
    let captured: PlayAdvancedTeamReview
    let onConfirm: () -> Void
    let onCancel: () -> Void
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Text("advancedTeam.review").cyText(.label).foregroundStyle(CYDS.Tone.text2)
                    CYGroupedCard {
                        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                            if let member = captured.memberName { LabeledContent("advancedTeam.member", value: member) }
                            if let role = captured.roleLabel { LabeledContent("advancedTeam.role", value: role) }
                            Text(captured.action == .completeUnit ? "advancedTeam.complete" : "advancedTeam.assign")
                        }
                        .padding(.horizontal, CYDS.Liquid.cardPadding)
                        .padding(.vertical, CYDS.Space.x2)
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .cyLiquidCanvas()
            .cyBottomCTA {
                Button(action: onConfirm) { Text("playkit.confirm") }
                    .buttonStyle(CYDSButtonStyle(kind: .primary))
                    .disabled(!model.canTeamInteract || model.state?.version != captured.version)
                    .accessibilityIdentifier("advancedTeam.confirm")
            }
            .cyPageTitle("advancedTeam.review")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("playkit.cancel", action: onCancel) } }
        }.privacySensitive()
    }
}

@MainActor struct PlayAdvancedLeaderboardView: View {
    @Bindable var model: PlayAdvancedCoordinator
    let surfaceID: UUID
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let metric = model.leaderboardMetric {
                Text(metric == .elapsed ? "advancedBoard.elapsed" : metric == .units ? "advancedBoard.units" : "advancedBoard.score").cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                Text("advancedBoard.scope").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                // mp-states r3 (MP pages/play/components/advanced-game/index.wxml:52-55): the loader says 正在读取排行榜… on screen.
                // mp-journey-b r3 (k60-states row 255, P42): the first read is the row skeleton with the same loading words; a failed read gets its 刷新 beside the message.
                if model.leaderboardPhase == "loading" && model.leaderboard.isEmpty {
                    CYSkeleton(variant: .row, label: "advancedBoard.loading").accessibilityIdentifier("advancedBoard.loading")
                } else if model.leaderboardPhase == "loading" {
                    // mp-journey r3: a re-read keeps the rows on screen; the MP 正在读取排行榜… words stay as a small busy note (no page spinner).
                    CYBusyLabel(busy: true) { Text("advancedBoard.loading").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                        .accessibilityIdentifier("advancedBoard.reloading")
                } else {
                    switch LeaderboardFetchPresentation.resolve(phase: model.leaderboardPhase, rowCount: model.leaderboard.count) {
                    case .error:
                        CYSectionFailure {
                            Text("advancedBoard.failed")
                        } actions: {
                            Button { Task { await model.loadAdvancedLeaderboard(surfaceID: surfaceID) } } label: { Text("playx.refresh") }
                                .accessibilityIdentifier("advancedBoard.retry")
                        }
                        .accessibilityIdentifier("advancedBoard.failed")
                    case .empty:
                        CYEmptyState(systemImage: "list.number", "advancedBoard.empty", messageIdentifier: "advancedBoard.empty")
                    case .ready, .other:
                        EmptyView()
                    }
                }
                ForEach(Array(model.leaderboard.enumerated()), id: \.offset) { _, row in
                    let rankText = row["rank"].integer.map(String.init) ?? "—"
                    // mp-journey r3 (MP advanced-game index.js:542-543 `|| 0`): a row without the metric reads 0 / 0 s, not "—".
                    let metricNumber = row[metric == .elapsed ? "elapsedSeconds" : (metric == .units ? "completedUnits" : "score")].integer ?? 0
                    let rawValue: String = metric == .elapsed ? "\(metricNumber) s" : String(metricNumber)
                    HStack {
                        Group {
                            if row["rank"].integer == nil {
                                Text(verbatim: "—").accessibilityLabel(Text("growth.unknownValue"))
                            } else {
                                Text(verbatim: rankText).accessibilityLabel(Text("playTools.boardRank \(row["rank"].integer ?? 0)"))
                            }
                        }
                        .monospacedDigit()
                        // mp-journey r3 (MP advanced-game index.wxml:53 `displayName || '玩家'`): a nameless row reads Player, not a blank name.
                        Group {
                            if let name = row["displayName"].text, !name.trimmingCharacters(in: .whitespaces).isEmpty {
                                Text(verbatim: name)
                            } else {
                                Text("playx.player.unnamed")
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Text(verbatim: rawValue)
                            .monospacedDigit()
                            .accessibilityLabel(metric == .elapsed
                                ? Text(Duration.seconds(metricNumber), format: .units(allowed: [.hours, .minutes, .seconds], width: .wide))
                                : Text(verbatim: rawValue))
                    }
                    .accessibilityElement(children: .combine)
                }
                if LeaderboardFetchPresentation.resolve(phase: model.leaderboardPhase, rowCount: model.leaderboard.count) != .error {
                    CYPillButton("playx.refresh", style: .secondary, systemImage: "arrow.clockwise") { Task { await model.loadAdvancedLeaderboard(surfaceID: surfaceID) } }
                        .disabled(model.leaderboardPhase == "loading")
                        .accessibilityIdentifier("advancedBoard.refresh")
                }
            } else { CYEmptyState(systemImage: "list.number", "advancedBoard.unavailable") }
        }.privacySensitive().accessibilityIdentifier("advancedBoard.view")
    }
}


/// Inline stories must expose the same shared mechanics, including combinations
/// with no standalone PlayKit kind. Distinct identity fences fallback navigation.
@MainActor struct PlayAdvancedInlineTeamHost: View {
    @Bindable var model: PlayAdvancedCoordinator
    @State private var surfaceID = UUID()
    @State private var surfaceVisible = false
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if model.state?.isMultiplayer == true {
                GroupBox("playx.advanced.roles") { PlayAdvancedTeamControls(model: model, surfaceID: surfaceID) }
            }
            if model.state?.config["leaderboard"]["enabled"].bool == true {
                GroupBox("advancedBoard.title") { PlayAdvancedLeaderboardView(model: model, surfaceID: surfaceID) }
            }
        }.accessibilityIdentifier("advancedTeam.inlineHost")
        .onAppear { surfaceVisible = true; model.beginTeamSurface(id: surfaceID) }
        .task(id: model.state?.version) { await model.loadAdvancedLeaderboard(surfaceID: surfaceID) }
        .onDisappear { surfaceVisible = false; model.endTeamSurface(id: surfaceID) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { model.endTeamSurface(id: surfaceID) }
            else if phase == .active && surfaceVisible { model.beginTeamSurface(id: surfaceID); Task { await model.loadAdvancedLeaderboard(surfaceID: surfaceID) } }
        }
    }
}
