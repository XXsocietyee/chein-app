import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// mp-journey r3: MP `pages/play/index` 同行者榜 (升级3, opened from 游玩工具 `openBoardFromTools`). Pushed inside the
/// 游玩工具 sheet, the way 队伍位置 is.
/// Loading skeleton · error + 重试 (a failure is never shown as an empty board) · 这一场还没人上榜，你走一关就是第一名 ·
/// rows (rank, nickname or 同行者, N 关; a star on the first) · my row (rank or —, 我, N 关).
/// MP `openBoard`: a city-orientation round (mode 1) with an orient session reads the orient-scoring board
/// (`/api/orient/scoring/session/{id}/leaderboard`, rows 我 / 同行者 · points or 已到 / 未到结局 · mm:ss or 用时待确认);
/// only `ORIENT_SCORING_DISABLED` / `NOT_APPLICABLE` fall back to the play board, any other failure is the error state.
struct PlayCompanionBoardView: View {
    let model: PlayExperienceCoordinator
    var orientSessionID: Int? = nil
    var orientRead: ((Int) async throws -> OrientSessionLeaderboard)? = nil
    @State private var board: PlayCompanionLeaderboard?
    @State private var orientBoard: OrientSessionLeaderboard?
    @State private var failure: PlayCompanionBoardFailure?
    @State private var loading = true
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            content
        }
        .navigationTitle(Text("playx.leaderboard"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private var content: some View {
        if loading && board == nil && orientBoard == nil {
            // MP play/index.wxml:2029 board__loading 正在加载同行者榜.
            Section {
                CYSkeleton(variant: .row, label: "playx.board.loadingLabel")
                    .listRowBackground(Color.clear)
            }
            .accessibilityIdentifier("playx.board.loading")
        } else if let failure {
            // MP :2031 board.error + 重试 (index.js:3816-3823): the server's own line, else 网络不太好，榜单没拉到 /
            // 榜单结果不完整，请重新读取本局榜单 / 榜单加载失败. One state, retry inside.
            Section {
                if let message = failure.serverLine(chinese: ChannelCopy.isChinese(locale)) {
                    ContentUnavailableView {
                        Label { Text(verbatim: message) } icon: { Image(systemName: "exclamationmark.triangle") }
                    } description: {
                        EmptyView()
                    } actions: {
                        CYStateActionButton(style: .secondary, action: { Task { await load() } }) { Text("action.retry") }
                            .accessibilityIdentifier("playx.board.retry")
                    }
                } else {
                    CYEmptyState(systemImage: "exclamationmark.triangle", failure.titleKey,
                                 actionTitle: "action.retry", actionIdentifier: "playx.board.retry", kind: .failure) { Task { await load() } }
                }
            }
        } else if let orientBoard {
            orientContent(PlayOrientBoardRow.rows(orientBoard))
        } else if let board {
            Section {
                if board.entries.isEmpty {
                    CYEmptyState(systemImage: "flag.checkered", "playx.board.empty", messageIdentifier: "playx.board.empty")
                }
                ForEach(Array(board.entries.enumerated()), id: \.element.id) { index, row in
                    boardRow(rank: row.rank, name: row.name, score: row.score, first: index == 0, avatar: row.avatar)
                }
            }
            Section {
                LabeledContent {
                    Text("playx.board.score \(board.me.score)").monospacedDigit()
                } label: {
                    HStack(spacing: 12) {
                        rankText(board.me.rank)
                        Text("playx.board.me")
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("playx.board.me")
            }
        }
    }

    /// The bare number on screen; VoiceOver hears it as a place.
    private func rankText(_ rank: Int?) -> some View {
        Text(verbatim: rank.map(String.init) ?? "—").font(.headline).monospacedDigit()
            .accessibilityLabel(rank.map { Text("playTools.boardRank \($0)") } ?? Text("growth.unknownValue"))
    }

    private func boardRow(rank: Int?, name: String?, score: Int, first: Bool, avatar: String? = nil) -> some View {
        LabeledContent {
            HStack(spacing: 6) {
                Text("playx.board.score \(score)").monospacedDigit()
                if first { Image(systemName: "star.fill").foregroundStyle(CYColor.medalGold).accessibilityHidden(true) }
            }
        } label: {
            HStack(spacing: 12) {
                rankText(rank)
                boardAvatar(avatar)
                if let name, !name.isEmpty { Text(verbatim: name) } else { Text("playx.board.anonymous") }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// MP `board__ava`: the avatar image, else a grey circle.
    private func boardAvatar(_ avatar: String?) -> some View {
        ZStack {
            Circle().fill(.fill.tertiary)
            if let avatar, let url = URL(string: avatar) {
                CYAsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.clear
                }
            }
        }
        .frame(width: 28, height: 28)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    @ViewBuilder private func orientContent(_ rows: (list: [PlayOrientBoardRow], me: PlayOrientBoardRow?)) -> some View {
        Section {
            if rows.list.isEmpty {
                CYEmptyState(systemImage: "flag.checkered", "playx.board.empty", messageIdentifier: "playx.board.empty")
            }
            ForEach(rows.list) { row in orientRow(row) }
        }
        if let me = rows.me {
            Section { orientRow(me) }
                .accessibilityIdentifier("playx.board.me")
        }
    }

    private func orientRow(_ row: PlayOrientBoardRow) -> some View {
        LabeledContent {
            VStack(alignment: .trailing, spacing: 2) {
                if let score = row.scoreText {
                    Text(verbatim: score).monospacedDigit()
                } else {
                    Text(row.reachedEnding ? LocalizedStringKey("playBoard.reached") : LocalizedStringKey("playBoard.notReached")) // MP play-board-view.js:29
                }
                if let elapsed = row.elapsed {
                    Text(verbatim: elapsed).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                } else {
                    Text("orientScore.board.elapsedUnknown").font(.caption).foregroundStyle(.secondary)
                }
            }
        } label: {
            HStack(spacing: 12) {
                rankText(row.rank)
                Text(row.mine ? LocalizedStringKey("playx.board.me") : LocalizedStringKey("playx.board.anonymous"))
                if row.mine { Image(systemName: "person.fill").foregroundStyle(.tint).accessibilityHidden(true) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func load() async {
        loading = true
        if let orientSessionID, orientSessionID > 0, let orientRead {
            do {
                orientBoard = try await orientRead(orientSessionID)
                failure = nil
                loading = false
                return
            } catch {
                if Self.wasCancelled(error) { loading = false; return }
                if !PlayToolsSessionStats.hidesRows(for: error) {
                    failure = PlayCompanionBoardFailure(error)
                    loading = false
                    return
                }
                orientBoard = nil
            }
        }
        do {
            board = try await model.readLeaderboard()
            failure = nil
        } catch {
            if !Self.wasCancelled(error) { failure = PlayCompanionBoardFailure(error) }
        }
        loading = false
    }

    /// A pull that the system cancelled is not a network failure; the rows on screen stay.
    static func wasCancelled(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }
}

/// G8 tools_popups #22 (MP index.js:3816-3823 `openBoard` catch): which line the 同行者榜 error shows.
enum PlayCompanionBoardFailure: Equatable {
    /// The server's own message (`r.msg`), shown as is.
    case server(String)
    /// No answer from the network: 网络不太好，榜单没拉到.
    case network
    /// The answer did not decode: 榜单结果不完整，请重新读取本局榜单.
    case incomplete
    /// Anything else: 榜单加载失败.
    case generic

    init(_ error: Error) {
        switch error {
        case PlayExperienceError.rejected(_, let message?) where !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
            self = .server(message)
        case PlayExperienceError.malformed, APIError.malformedResponse, is DecodingError:
            self = .incomplete
        case is URLError:
            self = .network
        default:
            self = .generic
        }
    }

    /// The server's reason in Chinese when it is a sentence for players; nil shows our own line.
    func serverLine(chinese: Bool) -> String? {
        guard chinese, case .server(let message) = self else { return nil }
        return PlayerSafeMessage.display(message)
    }

    var titleKey: LocalizedStringKey {
        switch self {
        case .network: return "playx.board.network"
        case .incomplete: return "playx.board.incomplete"
        case .server, .generic: return "playx.board.failed"
        }
    }
}
