import SwiftUI

private struct TeamOrientBoardAccessKey: EnvironmentKey {
    static let defaultValue: (any TeamOrientBoardAccess)? = nil
}

extension EnvironmentValues {
    var teamOrientBoardAccess: (any TeamOrientBoardAccess)? {
        get { self[TeamOrientBoardAccessKey.self] }
        set { self[TeamOrientBoardAccessKey.self] = newValue }
    }
}

/// Orienteering team progress board (`/api/orient/team/detail`) and session ranking (`/api/orient/team/ranking`)
/// from `pages/team/detail/index.{js,wxml}`. The non-leader 举报队伍 entry is `TeamReportEntryButton`, after 退出 / 解散 (MP order).
@MainActor struct TeamOrientBoardSection: View {
    let detail: TeamDetail
    @Environment(\.teamOrientBoardAccess) private var access
    @State private var board: TeamOrientBoardDetail?
    @State private var ranking: [TeamOrientRankingRow] = []
    /// Mini-program `rankingState`: loading skeleton, inline error with retry, or the card (empty reads "暂无队伍排名").
    @State private var rankingPhase: RankingPhase = .hidden
    private enum RankingPhase: Equatable { case hidden, loading, failed, ready }
    @State private var loading = false
    @State private var loadError = false
    /// MP `_boardFailure`: disabled / not orienteering / not a member hide the whole section; login asks to sign in.
    @State private var notApplicable = false
    @State private var loginRequired = false
    /// MP `_loadBoard`: no valid owner id/type → 队伍关联信息不完整，请重新加载, and the board is not read.
    @State private var ownerIncomplete = false
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if detail.joined == true, !notApplicable {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                if let access, access.enabled {
                    progressCard
                    switch rankingPhase {
                    case .hidden: EmptyView()
                    case .loading:
                        VStack(alignment: .leading, spacing: CYSpacing.sm) {
                            rankingTitle
                            // k60-states #205 (P42): placeholder rows in the ranking's shape, MP 正在加载队伍排名 as the label.
                            CYSkeleton(variant: .row, label: "team.orient.rankingLoading")
                        }
                        .accessibilityIdentifier("team.orient.rankingLoading")
                    case .failed:
                        VStack(alignment: .leading, spacing: CYSpacing.sm) {
                            rankingTitle
                            failureRow("team.orient.rankingFailed")
                        }
                        .accessibilityIdentifier("team.orient.rankingError")
                    case .ready:
                        rankingCard
                    }
                }
            }
            .task(id: detail.team.id) {
                await load()
            }
        }
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            HStack {
                // MP team/detail wxml:115 section title 队伍进度.
                Text("team.orient.progressTitle")
                    .cyText(.sectionTitle)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if loading, board != nil {
                    // A reload keeps the board on screen; only the header shows it is refreshing.
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel(Text("team.orient.progressLoading"))
                }
            }

            if loading && board == nil && !loadError {
                // MP team/detail wxml:116 cy-skeleton loading-label 正在加载队伍进度 (k60-states #205, P42).
                CYSkeleton(variant: .row, label: "team.orient.progressLoading")
                    .accessibilityIdentifier("team.orient.loading")
            } else if ownerIncomplete && board == nil {
                // MP wxml:118 error title is always 队伍进度加载失败 (boardMessage is not painted).
                CYSectionFailure {
                    Text("team.orient.progressFailed")
                } actions: {
                    Button { Task { await load() } } label: { Text("action.retry") }
                }
                .accessibilityIdentifier("team.orient.ownerIncomplete")
            } else if loginRequired && board == nil {
                // MP boardState 'login': 请重新登录后查看定向进度 with 登录.
                CYSectionFailure {
                    G1TJ.text("g1tj.team.boardLogin")
                } actions: {
                    if rootSignIn.isAvailable { Button { rootSignIn() } label: { Text("mp.common.signIn") } }
                }
                .accessibilityIdentifier("team.orient.login")
            } else if loadError && board == nil {
                failureRow("team.orient.progressFailed")
                    .accessibilityIdentifier("team.orient.error")
            } else if let board {
                // mp-states r3 (MP team/detail wxml:120-122): the summary line always, then cy-empty 暂无节点 when empty.
                Text("team.orient.summary \(board.completedCount) \(board.totalTaskCount)")
                .cyText(.bodyCompact)
                .foregroundStyle(.secondary)
                .contentTransition(reduceMotion ? .identity : .numericText())
                .accessibilityLabel(Text("team.orient.summary.a11y \(board.completedCount) \(board.totalTaskCount)"))
                .accessibilityIdentifier("team.orient.summary")

                if board.isEmpty {
                    CYEmptyState(systemImage: "mappin.slash", "team.orient.empty")
                        .accessibilityIdentifier("team.orient.empty")
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                            GridRow {
                                // MP wxml:126 the header name cell is empty.
                                Text(verbatim: "")
                                    .accessibilityHidden(true)
                                ForEach(board.tasks) { task in
                                    Group {
                                        // MP index.js:329 `name || '未命名任务'`.
                                        if task.title.isEmpty { Text("official.untitledTask") }
                                        else { Text(verbatim: task.title) }
                                    }
                                    .cyText(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                }
                            }
                            Divider()
                            ForEach(board.members) { member in
                                GridRow {
                                    Group {
                                        // MP index.js:336 `m.name || '城瘾玩家'`.
                                        if member.name.isEmpty { G1TJ.text("g1tj.team.unnamedPlayer") } else { Text(verbatim: member.name) }
                                    }
                                        .cyText(.meta)
                                    ForEach(board.tasks) { task in
                                        let done = member.hasCompleted(taskID: task.id)
                                        Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                            .font(.body)
                                            .foregroundStyle(done ? AnyShapeStyle(HierarchicalShapeStyle.primary) : AnyShapeStyle(HierarchicalShapeStyle.tertiary))
                                            .accessibilityLabel(Text(LocalizedStringKey(done ? "team.orient.completed" : "team.orient.pending")))
                                    }
                                }
                            }
                            if board.hasTeamFooter {
                                Divider()
                                // MP wxml:130 `.tm-mx-foot`: 全队, then 完成 or completedCount/threshold.required per node.
                                GridRow {
                                    Text("team.orient.team")
                                        .cyText(.meta)
                                    ForEach(board.tasks) { task in
                                        footerCell(board: board, task: task)
                                    }
                                }
                                .accessibilityIdentifier("team.orient.footer")
                            }
                        }
                    }
                    .accessibilityIdentifier("team.orient.matrix")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("team.orient.board")
    }

    @ViewBuilder private func footerCell(board: TeamOrientBoardDetail, task: TeamOrientTask) -> some View {
        if let fraction = board.footerFraction(for: task) {
            Text(verbatim: fraction)
                .cyText(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        } else {
            Text("team.orient.done")
                .cyText(.caption)
                .foregroundStyle(CYColor.successText)
        }
    }

    /// G-039 → ds-consistency r3 run 68: a failed board section is the kit section failure (one look with 首页,
    /// 俱乐部 and 我的 rails): the warning line, then the bordered 重试.
    private func failureRow(_ text: LocalizedStringKey) -> some View {
        CYSectionFailure {
            Text(text)
        } actions: {
            Button { Task { await load() } } label: { Text("action.retry") }
        }
    }

    /// MP wxml:141 `title || '玩家队伍'`, plus ` · 我的队伍` when `mine` (or this page's team id).
    private func rankingName(_ row: TeamOrientRankingRow) -> Text {
        let base: Text = row.teamName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? Text("nearby.untitled")
            : Text(verbatim: row.teamName)
        if row.mine || row.isMyTeam(currentTeamID: detail.team.id) {
            return base + Text(verbatim: " · ") + Text("team.orient.myTeam")
        }
        return base
    }

    private var rankingTitle: some View {
        Text("team.orient.rankingTitle")
            .cyText(.sectionTitle)
            .accessibilityAddTraits(.isHeader)
    }

    private var rankingCard: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            rankingTitle
            if ranking.isEmpty {
                Text("team.orient.rankingEmpty")
                    .cyText(.bodyCompact)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("team.orient.rankingEmpty")
            }

            ForEach(ranking) { row in
                HStack(spacing: 10) {
                    // MP wxml:140 `.tm-rank` shows the bare rank number.
                    Text(verbatim: "\(row.rank)")
                        .cyText(.bodyMedium)
                        .monospacedDigit()
                        .frame(minWidth: 32, alignment: .leading)
                    rankingName(row)
                        .cyText(.bodyMedium)
                    Spacer()
                    // MP wxml:142 `teamDoneCount / (totalTasks || 0)`.
                    Text(verbatim: row.paintedScore)
                        .accessibilityLabel(Text("a11y.value.ofTotalText \(String(describing: row.teamDoneCount ?? row.completedCount)) \(String(describing: row.totalTasks))"))
                        .cyText(.numericBody)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                }
                .padding(.vertical, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : .default, value: ranking.map { $0.paintedScore })
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("team.orient.ranking")
    }

    private func load() async {
        guard let access, access.enabled, detail.joined == true else { return }
        loading = true
        loadError = false
        loginRequired = false
        ownerIncomplete = false
        defer { loading = false }
        guard detail.team.ownerKey != nil else { ownerIncomplete = true; return }
        do {
            board = try await access.loadBoard(teamID: detail.team.id)
            if let key = detail.team.ownerKey {
                rankingPhase = .loading
                do {
                    ranking = try await access.loadRanking(ownerType: key.type, ownerID: key.id)
                    rankingPhase = .ready
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    ranking = []
                    rankingPhase = .failed
                }
            } else {
                ranking = []
                rankingPhase = .hidden
            }
        } catch is CancellationError {
        } catch let refusal as TeamOrientBoardRefusal {
            switch refusal.kind {
            case .notApplicable: notApplicable = true
            case .login: loginRequired = true
            case .error: loadError = true
            }
        } catch APIError.unauthorized {
            loginRequired = true
        } catch {
            loadError = true
        }
    }
}
