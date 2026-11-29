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
    @Environment(\.locale) private var locale
    @State private var board: TeamOrientBoardDetail?
    @State private var ranking: [TeamOrientRankingRow] = []
    /// Mini-program `rankingState`: loading skeleton, inline error with retry, or the card (empty reads "暂无队伍排名").
    @State private var rankingPhase: RankingPhase = .hidden
    private enum RankingPhase: Equatable { case hidden, loading, failed, ready }
    @State private var loading = false
    @State private var loadError = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var c: CoreLoopCopy { CoreLoopCopy(locale: locale) }

    var body: some View {
        if detail.joined == true {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                if let access, access.enabled {
                    progressCard
                    switch rankingPhase {
                    case .hidden: EmptyView()
                    case .loading:
                        VStack(alignment: .leading, spacing: CYSpacing.sm) {
                            rankingTitle
                            // G-039 (design P1): the system spinner, not a drawn skeleton.
                            ProgressView { Text(verbatim: c.t("正在加载队伍排名", "Loading team ranking")) }
                                .frame(maxWidth: .infinity)
                        }
                        .accessibilityIdentifier("team.orient.rankingLoading")
                    case .failed:
                        VStack(alignment: .leading, spacing: CYSpacing.sm) {
                            rankingTitle
                            failureRow(c.t("队伍排名加载失败", "Couldn’t load the team ranking"))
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
                Text(c.t("队伍进度", "Team progress"))
                    .cyText(.sectionTitle)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if loading {
                    // MP team/detail wxml:116 cy-skeleton loading-label 正在加载队伍进度 — words on screen.
                    ProgressView { Text(verbatim: c.t("正在加载队伍进度", "Loading team progress")) }
                        .controlSize(.small)
                }
            }

            if loadError && board == nil {
                failureRow(c.t("队伍进度加载失败", "Couldn’t load team progress"))
                    .accessibilityIdentifier("team.orient.error")
            } else if let board {
                // mp-states r3 (MP team/detail wxml:120-122): the summary line always, then cy-empty 暂无节点 when empty.
                Text(c.t("全队已完成 \(board.completedCount) / \(board.totalTaskCount) 个节点",
                         "Team completed \(board.completedCount) / \(board.totalTaskCount) nodes"))
                .cyText(.bodyCompact)
                .foregroundStyle(.secondary)
                .contentTransition(reduceMotion ? .identity : .numericText())
                .accessibilityIdentifier("team.orient.summary")

                if board.isEmpty {
                    CYEmptyState(systemImage: "mappin.slash", verbatimTitle: c.t("暂无节点", "No nodes yet"))
                        .accessibilityIdentifier("team.orient.empty")
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                            GridRow {
                                Text(c.t("队员", "Member"))
                                    .cyText(.caption)
                                    .foregroundStyle(.secondary)
                                ForEach(board.tasks) { task in
                                    Text(verbatim: task.title)
                                        .cyText(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                            Divider()
                            ForEach(board.members) { member in
                                GridRow {
                                    Text(verbatim: member.name.isEmpty ? c.t("队员", "Member") : member.name)
                                        .cyText(.meta)
                                    ForEach(board.tasks) { task in
                                        let done = member.hasCompleted(taskID: task.id)
                                        Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                            .font(.body)
                                            .foregroundStyle(done ? AnyShapeStyle(Color.green) : AnyShapeStyle(HierarchicalShapeStyle.tertiary))
                                            .accessibilityLabel(
                                                done ? c.t("已完成", "Completed") : c.t("未完成", "Pending")
                                            )
                                    }
                                }
                            }
                            if board.hasTeamFooter {
                                Divider()
                                // MP wxml:130 `.tm-mx-foot`: 全队, then 完成 or completedCount/threshold.required per node.
                                GridRow {
                                    Text(verbatim: c.t("全队", "Team"))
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
            Text(verbatim: c.t("完成", "Done"))
                .cyText(.caption)
                .foregroundStyle(CYColor.successText)
        }
    }

    /// G-039: an inline failure as Settings shows one: a red SF Symbol label and a bordered 重试 button.
    private func failureRow(_ text: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                failureLabel(text)
                Spacer()
                retryButton
            }
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                failureLabel(text)
                retryButton
            }
        }
    }

    private func failureLabel(_ text: String) -> some View {
        Label { Text(verbatim: text) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(CYColor.dangerText) }
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var retryButton: some View {
        Button { Task { await load() } } label: { Text(verbatim: c.t("重试", "Retry")) }
            .buttonStyle(.bordered)
    }

    private var rankingTitle: some View {
        Text(c.t("本场队伍排名", "Session team ranking"))
            .cyText(.sectionTitle)
            .accessibilityAddTraits(.isHeader)
    }

    private var rankingCard: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            rankingTitle
            if ranking.isEmpty {
                Text(c.t("暂无队伍排名", "No team ranking yet"))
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
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(verbatim: row.teamName.isEmpty ? "#\(row.teamID)" : row.teamName)
                                .cyText(.bodyMedium)
                            if row.isMyTeam(currentTeamID: detail.team.id) {
                                Label { Text(verbatim: c.t("我的队伍", "My team")) } icon: { Image(systemName: "person.fill") }
                                    .labelStyle(.titleAndIcon)
                                    .font(.caption)
                                    .foregroundStyle(.tint)
                            }
                        }
                        if let duration = row.durationText {
                            Text(verbatim: duration)
                                .cyText(.meta)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text(verbatim: "\(row.completedCount) / \(row.totalTasks)")
                        .accessibilityLabel(Text("a11y.value.ofTotalText \(String(describing: row.completedCount)) \(String(describing: row.totalTasks))"))
                        .cyText(.numericBody)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                }
                .padding(.vertical, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : .default, value: ranking.map(\.completedCount))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("team.orient.ranking")
    }

    private func load() async {
        guard let access, access.enabled, detail.joined == true else { return }
        loading = true
        loadError = false
        defer { loading = false }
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
        } catch {
            loadError = true
        }
    }
}
