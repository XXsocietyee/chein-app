import SwiftUI

/// MP `play-overlays.wxml` 本局成绩 (`scoreOv`): kicker 本局成绩, 最终名次 / 暂列 第 N 名; tiles 得分 / 用时 / 完成节点;
/// 得分明细; 排行 (top five, 你 / 同行者); 申诉 while the dispute window is open. Loading 正在读取成绩; failure
/// 成绩暂时没有读到 · 重试. Read-only: 申诉 opens the existing score page, where the dispute is written.
@MainActor struct PlayScoreScreenView: View {
    let load: () async -> PlayScoreScreen?
    var disputeDestination: (() -> AnyView)? = nil
    @State private var phase: Phase = .loading
    @Environment(\.dynamicTypeSize) private var typeSize
    /// One ranking row; under each other at accessibility sizes.
    private var boardLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
            : AnyLayout(HStackLayout(spacing: CYSpacing.md))
    }
    private enum Phase: Equatable { case loading, ready(PlayScoreScreen), failed }

    var body: some View {
        List {
            switch phase {
            case .loading:
                CYSkeleton(variant: .detail, label: "playScore.loading")
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("playScore.loading")
            case .failed:
                ContentUnavailableView {
                    Label("playScore.failed", systemImage: "exclamationmark.triangle")
                } actions: { CYStateActions {
                    Button("action.retry") { Task { await reload() } }.buttonStyle(.cy(.secondary, fullWidth: false))
                } }
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("playScore.failed")
            case .ready(let screen):
                content(screen)
            }
        }
        .navigationTitle(Text("playx.finish.sessionScore"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await reload() }
        .refreshable { await reload() }
        .accessibilityIdentifier("playScore.screen")
    }

    private func reload() async {
        if case .ready = phase {} else { phase = .loading }
        phase = await load().map(Phase.ready) ?? .failed
    }

    @ViewBuilder private func content(_ screen: PlayScoreScreen) -> some View {
        if let rank = screen.rank {
            Section {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    Text(LocalizedStringKey(screen.final ? "playScore.final" : "playScore.provisional"))
                        .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    Text("playScore.rank \(rank)").cyText(.data2XL).foregroundStyle(CYColor.textPrimary).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
        }
        Section {
            LabeledContent("playScore.score") { Text(verbatim: screen.total).monospacedDigit() }
            if let elapsed = screen.elapsed {
                LabeledContent("playScore.elapsed") { Text(verbatim: elapsed).monospacedDigit() }
            }
            if let nodes = screen.nodes, nodes > 0 {
                LabeledContent("playScore.nodes") {
                    Text(verbatim: "\(screen.done ?? 0)/\(nodes)").monospacedDigit()
                        .accessibilityLabel(Text("a11y.value.ofTotal \(screen.done ?? 0) \(nodes)"))
                }
            }
        }
        if !screen.rows.isEmpty {
            Section("playScore.breakdown") {
                ForEach(screen.rows) { row in
                    LabeledContent {
                        if let value = row.value { Text(verbatim: value).monospacedDigit() }
                        else { Text("playScore.reviewing").foregroundStyle(CYColor.warningText) }
                    } label: {
                        label(row)
                    }
                }
            }
        }
        if !screen.board.isEmpty {
            Section("playScore.board") {
                ForEach(screen.board) { row in
                    boardLayout {
                        Text(verbatim: String(row.rank)).monospacedDigit().frame(minWidth: 24, alignment: .leading)
                            .foregroundStyle(row.rank == 1 ? CYColor.brand : CYColor.textSecondary)
                        Text(LocalizedStringKey(row.mine ? "playScore.you" : "playScore.companion"))
                            .fontWeight(row.mine ? .semibold : .regular)
                        if !typeSize.isAccessibilitySize { Spacer(minLength: CYSpacing.sm) }
                        if let time = row.time { Text(verbatim: time).cyText(.meta).foregroundStyle(CYColor.textTertiary).monospacedDigit() }
                        Text(verbatim: row.score).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        if screen.canDispute, let disputeDestination {
            Section {
                NavigationLink { disputeDestination() } label: { Text("playScore.dispute") }
                    .accessibilityLabel(Text("playScore.dispute.a11y"))
                    .accessibilityIdentifier("playScore.dispute")
            }
        }
    }

    @ViewBuilder private func label(_ row: PlayScoreScreen.Row) -> some View {
        if row.dimension == "wait" {
            Text("playScore.photos \(row.count)")
        } else if row.count > 1 {
            Text("playScore.dim.TASK.count \(row.count)")
        } else {
            Text(LocalizedStringKey("playScore.dim." + row.dimension))
        }
    }
}
