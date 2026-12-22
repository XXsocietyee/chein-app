import SwiftUI
import UIKit

// Mini-program `subpackageJourney/pages/report` (P7 battle report + P8 run memory + P9 board sheet),
// `pages/settle` (wave2 four steps: overview -> rate -> share -> board) and `components/rank-board`.
// Read-only: opening a report never finishes a run, grants rewards or creates a run. Unknown values are an em dash.

// MARK: - Shared facts

enum JourneyResult: String, Equatable {
    case legitimate = "LEGITIMATE_COMPLETION", assisted = "ASSISTED_COMPLETION", ended = "ENDED"
    case inProgress = "IN_PROGRESS", notStarted = "NOT_STARTED"
    var label: LocalizedStringKey {
        switch self {
        case .legitimate: "mp.report.result.legit"
        case .assisted: "mp.report.result.assisted"
        case .ended: "mp.report.result.ended"
        case .inProgress: "mp.report.result.inProgress"
        case .notStarted: "mp.report.result.notStarted"
        }
    }
    var win: Bool { self == .legitimate }
}

struct JourneyNodeRow: Identifiable, Equatable {
    enum Mode: Equatable { case skipped, revealed }
    let id: String
    let name: String?
    let mode: Mode?
    /// Nil when the node is not scored ("not scored"), never 0.
    let score: Int?
    /// Player photo (`PostGameRunReport.Node.photoURL`). Empty stays nil. The viewer mounts only for https.
    var photoURL: String? = nil
}

struct JourneyNodePhoto: Identifiable, Equatable {
    let url: URL
    var id: String { url.absoluteString }
    static func url(_ raw: String?) -> URL? {
        guard let raw, let url = URL(string: raw), url.scheme == "https" else { return nil }
        return url
    }
}

struct JourneyReport: Equatable {
    var legacy: Bool
    var result: JourneyResult?
    var dateLabel: String?
    /// "3/5" completed nodes; nil renders an em dash.
    var nodesText: String?
    var elapsedText: String?
    /// Nil: this run is not scored.
    var score: Int?
    var rank: Int?
    /// Rank basis "completed nodes N".
    var rankBasisCount: Int?
    var penaltyText: String?
    var rewardItems: Int?
    var runID: String?
    var topicID: String?
    var activityID: String?
    var coverURL: String?
    var nodes: [JourneyNodeRow]
    var finished: Bool
    var inProgress: Bool
    /// Nodes finished SKIPPED or REVEALED. The settle cell shows only when this is above 0.
    var assistedCount: Int = 0
    /// 桌面完成 / 替代站开局. Nil hides the start-mode cell.
    var startModeText: String? = nil
    /// wave2 settle hero: the 3D finish medal (`medalImg || finishMedalImg`, https only). Nil keeps the seal.
    var medalImageURL: String? = nil
    /// `medalName || finishMedalName`; the ticket badge (sliced to 16).
    var medalName: String? = nil
    /// `endingQuote || quote`; the ticket quote (whitespace collapsed, sliced to 44).
    var endingQuote: String? = nil
    /// r17 L12 finish loop from the same report (completed runs only).
    var finishLoop: PostGameFinishLoop? = nil
    /// r17-L18: `PostGameRunReport.flawless` (零提示 · 全站满分).
    var flawless: Bool = false
    var showsAssistedCount: Bool { assistedCount > 0 }
    var showsStartMode: Bool { startModeText != nil }
}

struct JourneyMoment: Identifiable, Equatable {
    let id: String
    /// Day label, set only when the day changes.
    let dayText: String?
    let name: String?
    let timeText: String?
    let text: String?
    let pictureURL: URL?
}

struct JourneyMemory: Equatable {
    var participants: Int?
    var moments: [JourneyMoment]
    /// No consent fact from the server: other members' private photos are not shown.
    var peerPhotosHidden: Bool
    var hasPhotos: Bool { moments.contains { $0.pictureURL != nil } }
}

enum JourneyMemoryPhase: Equatable {
    case idle
    case loading
    case failed(String?)
    case empty
    case ready(JourneyMemory)
}

// MARK: - Rank board (components/rank-board)

struct JourneyRankScope: Identifiable, Hashable {
    enum Kind: String { case team, quest, teams, city, country, world, club }
    let kind: Kind
    /// `JourneyRankBoardContract.Tab.scopeID`. Empty for world and for the team-to-team board.
    var scopeID: String = ""
    var id: String { kind.rawValue }

    init(kind: Kind, scopeID: String = "") {
        self.kind = kind
        self.scopeID = scopeID
    }

    init(_ tab: JourneyRankBoardContract.Tab) {
        switch tab.kind {
        case .quest: self.init(kind: .quest, scopeID: tab.scopeID)
        case .city: self.init(kind: .city, scopeID: tab.scopeID)
        case .country: self.init(kind: .country, scopeID: tab.scopeID)
        case .world: self.init(kind: .world, scopeID: tab.scopeID)
        case .club: self.init(kind: .club, scopeID: tab.scopeID)
        case .team: self.init(kind: .team, scopeID: tab.scopeID)
        }
    }
    var label: LocalizedStringKey {
        switch kind {
        case .team: "mp.rank.scope.team"
        case .quest: "mp.rank.scope.quest"
        case .teams: "mp.rank.scope.teams"
        case .city: "mp.rank.scope.city"
        case .country: "mp.rank.scope.country"
        case .world: "mp.rank.scope.world"
        case .club: "mp.rank.scope.club"
        }
    }
}

enum JourneyRankPeriod: String, CaseIterable, Identifiable, Hashable { case all, week; var id: String { rawValue } }

struct JourneyRankEntry: Identifiable, Equatable {
    let id: String
    let rank: Int?
    let name: String?
    let avatarURL: URL?
    let scoreText: String
    let mine: Bool
}

struct JourneyRankStat: Identifiable, Equatable {
    enum Kind: String { case teamDone, activeMembers }
    let kind: Kind
    let value: String
    var id: String { kind.rawValue }
}

struct JourneyRankBoard: Equatable {
    var entries: [JourneyRankEntry]
    enum Basis: Equatable {
        case completedNodes, completedTasks, wholeTeam
        var label: LocalizedStringKey {
            switch self {
            case .completedNodes: "mp.rank.basis.nodes"
            case .completedTasks: "mp.rank.basis.tasks"
            case .wholeTeam: "mp.rank.basis.team"
            }
        }
    }
    /// Nil hides the header.
    var basis: Basis?
    var windowText: String?
    var unattributedRuns: Int?
    /// Runs with completions but no valid paid registration or pass; the server leaves them unranked.
    var unverifiedRuns: Int?
    var stats: [JourneyRankStat]
    /// Hero: my rank and "top N%" (only when the server gave the total and there are 5+ ranked players).
    var heroRank: Int?
    var topPercent: Int?
}

enum JourneyRankPhase: Equatable {
    case loading
    case refreshing(JourneyRankBoard)
    case failed(String?)
    case empty
    case ready(JourneyRankBoard)
}

struct JourneyRankState: Equatable {
    var tabs: [JourneyRankScope] = []
    var more: [JourneyRankScope] = []
    var scope: JourneyRankScope?
    var period: JourneyRankPeriod = .all
    var phase: JourneyRankPhase = .loading
}

struct JourneyRankBoardView: View {
    let state: JourneyRankState
    let onScope: (JourneyRankScope) -> Void
    let onPeriod: (JourneyRankPeriod) -> Void
    let onRetry: () -> Void
    @State private var moreShown = false
    @State private var heroOn = false
    @QuestifyReduceMotion private var reduceMotion

    private var board: JourneyRankBoard? {
        switch state.phase {
        case .ready(let board), .refreshing(let board): board
        default: nil
        }
    }

    private var scopeInMore: Bool { state.scope.map { state.more.contains($0) } ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.lg) {
            HStack(spacing: CYSpacing.sm) {
                if state.tabs.count > 1 || scopeInMore {
                    Picker(selection: Binding(get: { scopeInMore ? nil : state.scope }, set: { if let new = $0 { onScope(new) } })) {
                        ForEach(state.tabs) { Text($0.label).tag(Optional($0)) }
                    } label: { Text("mp.rank.title") }
                    .cyAdaptiveSegmented()
                    .accessibilityIdentifier("rankBoard.scope")
                }
                if !state.more.isEmpty {
                    Button { moreShown = true } label: {
                        HStack(spacing: CYSpacing.xxs) {
                            if scopeInMore, let scope = state.scope { Text(scope.label) } else { Text("mp.rank.more") }
                            Image(systemName: "chevron.down")
                                .accessibilityHidden(true)
                        }
                        .cyText(.label)
                        .frame(minHeight: CYSpacing.minTouchTarget)
                    }
                    .buttonStyle(.cy(scopeInMore ? .primary : .secondary, fullWidth: false))
                    .accessibilityIdentifier("rankBoard.more")
                }
            }
            if let board, let rank = board.heroRank { hero(rank: rank, board: board) }
            // MP rank-board wxml `rb-period`: 累计 / 本周 only when the scope is neither 队内 (`team`) nor 队伍 (`teams`).
            if state.scope?.kind != .teams, state.scope?.kind != .team {
                Picker(selection: Binding(get: { state.period }, set: onPeriod)) {
                    Text("mp.rank.period.all").tag(JourneyRankPeriod.all)
                    Text("mp.rank.period.week").tag(JourneyRankPeriod.week)
                } label: { Text("mp.rank.period") }
                .cyAdaptiveSegmented()
                .accessibilityIdentifier("rankBoard.period")
            }
            Group {
                switch state.phase {
                case .loading:
                    CYLoadingStateView(rows: 3).accessibilityIdentifier("rankBoard.loading")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                case .failed(let message):
                    CYStateLayout(kind: .failure, title: message.map { Text(verbatim: $0) } ?? Text("mp.rank.error"),
                                  primary: (title: "action.retry", action: onRetry), primaryStyle: .secondary, primaryIdentifier: "rankBoard.retry", artSize: 96)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                case .empty:
                    CYEmptyState(systemImage: "list.number", state.scope?.kind == .team ? "mp.rank.empty.team" : "mp.rank.empty", messageIdentifier: "rankBoard.empty")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                case .ready(let board), .refreshing(let board):
                    let isRefreshing = state.phase != .ready(board)
                    list(board, refreshing: isRefreshing)
                        .opacity(isRefreshing ? 0.65 : 1)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            }
            .cyMotion(.smooth, value: state.phase)
        }
        .cySheet(isPresented: $moreShown) {
            NavigationStack {
                List(state.more) { scope in
                    Button {
                        onScope(scope); moreShown = false
                    } label: {
                        HStack { Text(scope.label); Spacer(); if scope == state.scope { Image(systemName: "checkmark").foregroundStyle(CYColor.selection) } }
                            .frame(minHeight: CYSpacing.minTouchTarget)
                    }
                    .accessibilityIdentifier("rankBoard.more.\(scope.id)")
                }
                .socialLiquidCanvas()
                .navigationTitle(Text("mp.rank.moreTitle"))
                .navigationBarTitleDisplayMode(.inline)
            }
            .cySheet(detents: [.medium])
        }
        .cyHaptic(.selection, trigger: state.scope)
        .cyHaptic(.selection, trigger: state.period)
        .cyDomainScreen(.player)
        .cyPlainPlayer()
    }

    /// Laurel hero: wreath springs from 0.6 to 1, the number rolls up, then "top N%" rises.
    private func hero(rank: Int, board: JourneyRankBoard) -> some View {
        VStack(spacing: CYSpacing.sm) {
            HStack(spacing: CYSpacing.sm) {
                // MP rank-board wxml:12/:20: the shipped `laurel.svg`, the right branch mirrored (MP assets).
                MPAsset.BadgeMedal.laurel.resizable().scaledToFit().frame(width: 48, height: 110).accessibilityHidden(true)
                Text(verbatim: String(heroOn ? rank : 0))
                    .cyText(.data2XL)
                    .cyMilestoneRoll(Double(heroOn ? rank : 0))
                MPAsset.BadgeMedal.laurel.resizable().scaledToFit().frame(width: 48, height: 110)
                    .scaleEffect(x: -1, y: 1).accessibilityHidden(true)
            }
            .foregroundStyle(CYNight.lanternHot)
            .scaleEffect(heroOn ? 1 : 0.6)
            .background { Circle().fill(CYNight.glow(radius: 70)).frame(width: 220, height: 220) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("mp.report.rank \(rank)"))
            if let pct = board.topPercent {
                Text("mp.rank.top \(pct)").cyText(.bodyMedium).foregroundStyle(CYColor.textSecondary)
                    .opacity(heroOn ? 1 : 0).offset(y: heroOn ? 0 : 8)
            }
            if !board.stats.isEmpty {
                HStack(spacing: CYSpacing.xl) {
                    ForEach(board.stats) { stat in
                        VStack(spacing: CYSpacing.xxs) {
                            (stat.kind == .teamDone ? Text("mp.rank.stat.teamDone") : Text("mp.rank.stat.active")).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                            Text(verbatim: stat.value).cyText(.cardTitle).monospacedDigit()
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYSpacing.md)
        .onAppear {
            CYMotion.animate(.celebrate, delay: CYMotion.Delay.afterEnter, reduceMotion: reduceMotion) { heroOn = true }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: heroOn) { _, on in on && !reduceMotion }
    }

    /// N-r11-3: a grouped system list card (system `Divider`s, secondary grouped background) instead of MPCard/MPDivider.
    private func list(_ board: JourneyRankBoard, refreshing: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if board.basis != nil || board.windowText != nil {
                HStack {
                    if let basis = board.basis { Text(basis.label).cyText(.label).cyShimmer(active: refreshing) }
                    Spacer()
                    if let window = board.windowText { Text(verbatim: window).cyText(.meta).foregroundStyle(CYColor.textSecondary).cyShimmer(active: refreshing) }
                }
                .padding(.horizontal, CYSpacing.lg).padding(.vertical, CYSpacing.sm)
                Divider()
            }
            ForEach(Array(board.entries.enumerated()), id: \.element.id) { index, entry in
                if index > 0 { Divider() }
                HStack(spacing: CYSpacing.md) {
                    Text(verbatim: entry.rank.map(String.init) ?? MPText.unknown)
                        .cyText(.cardTitle)
                        .cyNumericRoll(Double(entry.rank ?? 0))
                        .foregroundStyle((entry.rank ?? 99) <= 3 ? CYNight.lantern : CYColor.textSecondary)
                        .frame(minWidth: 32)
                    // MP journey-view.js:130 `initial(name)`: first character, else 玩.
                    MPAvatar(url: entry.avatarURL, initial: String((entry.name ?? appLocalized("mp.rank.player", locale: .current)).prefix(1)), size: 32)
                    (entry.name.map { Text(verbatim: $0) } ?? Text("mp.rank.player")).cyText(.bodyMedium).cyWrapText()
                    Spacer()
                    Text(verbatim: entry.scoreText).cyText(.bodyMedium).monospacedDigit().accessibilityLabel(CYFractionSpeech.label(entry.scoreText))
                }
                .padding(.horizontal, CYSpacing.lg).padding(.vertical, CYSpacing.sm)
                .background(entry.mine ? CYColor.selection.opacity(0.16) : .clear)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("rankBoard.entry.\(entry.id)")
            }
            if let runs = board.unattributedRuns {
                Divider()
                Text("mp.rank.unattributed \(runs)").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                    .padding(.horizontal, CYSpacing.lg).padding(.vertical, CYSpacing.sm)
            }
            if let runs = board.unverifiedRuns {
                Divider()
                Text("mp.rank.unverified \(runs)").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                    .padding(.horizontal, CYSpacing.lg).padding(.vertical, CYSpacing.sm)
                    .accessibilityIdentifier("rankBoard.unverified")
            }
        }
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }
}

// MARK: - Report

enum JourneyReportPhase: Equatable {
    case loading
    case missing
    case auth
    case gone
    case denied(String?)
    case failed
    case ready(JourneyReport)
}

/// Logic stub for Cursor: Core `PWaveReader.battleReport` (P7), P8 memory, P9 boards, choices (team tab); share issues a referral.
@MainActor protocol JourneyReportBinding: AnyObject, Observable {
    var phase: JourneyReportPhase { get }
    var memory: JourneyMemoryPhase { get }
    var rank: JourneyRankState { get }
    /// The public topic link; nil hides Share.
    var shareURL: URL? { get }
    /// JREF-r11-1: the referral landing link, issued when Share is tapped; nil falls back to `shareURL`.
    func issueShareURL() async -> URL?
    func load()
    func signIn()
    func loadMemory()
    func loadRank()
    func selectRankScope(_ scope: JourneyRankScope)
    func selectRankPeriod(_ period: JourneyRankPeriod)
    /// U08-02 problem feedback for this run. False hides the entry.
    var feedbackAvailable: Bool { get }
    var feedback: JourneyFeedbackState { get }
    func submitFeedback(category: PostGameFeedbackCategory, nodeID: String?, text: String)
    /// Same request id, same text: reads the original receipt back.
    func recheckFeedback()
    func resetFeedback()
}

/// U08-02. Only `received` says sent; `unconfirmed` keeps the text locked and offers the same-request check.
enum JourneyFeedbackState: Equatable {
    case editing(PostGameFeedbackDraft.Problem?)
    case sending
    case unconfirmed
    case received(PostGameFeedbackReceipt)
    case refused(String?)
}

@MainActor struct JourneyReportHost: View {
    let binding: any JourneyReportBinding
    let scope: JourneyRunScope
    @State private var route: MPParityRoute?
    @Environment(\.mpParity) private var bindings

    var body: some View {
        JourneyReportView(
            phase: binding.phase, memory: binding.memory, rank: binding.rank, shareURL: binding.shareURL,
            topicName: scope.topicName, hasSeats: scope.registrationID != nil && bindings.journeySeats != nil,
            onRetry: { binding.load() }, onSignIn: { binding.signIn() }, onLoadMemory: { binding.loadMemory() }, onLoadRank: { binding.loadRank() },
            onRankScope: { binding.selectRankScope($0) }, onRankPeriod: { binding.selectRankPeriod($0) },
            feedbackAvailable: binding.feedbackAvailable, feedback: binding.feedback,
            onSubmitFeedback: { choice, nodeID, text in
                // r17-L22: same mapping and default content as the mini program (`PlayFeedbackLoop.feedbackDraft`).
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                binding.submitFeedback(category: choice.category, nodeID: nodeID, text: trimmed.isEmpty ? choice.label : trimmed)
            },
            onRecheckFeedback: { binding.recheckFeedback() }, onResetFeedback: { binding.resetFeedback() },
            onOpenSettle: bindings.journeySettle == nil ? nil : {
                var settle = scope
                if case .ready(let report) = binding.phase { settle.runID = report.runID ?? scope.runID }
                route = .journeySettle(settle)
            },
            onOpenSeats: { if let id = scope.registrationID { route = .journeySeats(registrationID: id) } },
            onIssueShare: { await binding.issueShareURL() })
            .task { binding.load() }
            // Reload once the shared sign-in sheet closes (MP onShow re-reads after login).
            .onChange(of: PlayerJourneySignInBridge.shared.presented) { was, now in if was && !now { binding.load() } }
            .mpParityRouteDestination($route)
            // G11: the report is plain player black, also when it is opened from theme play.
            .cyPlainPlayer()
    }
}

struct JourneyReportView: View {
    @Environment(\.dismiss) private var backFromMissing
    @Environment(\.dynamicTypeSize) private var reportTypeSize
    @QuestifyReduceMotion private var reduceMotion
    /// MP missing link: navigateBack (the sheet / push closes).
    private func missingBack() { backFromMissing() }
    let phase: JourneyReportPhase
    let memory: JourneyMemoryPhase
    let rank: JourneyRankState
    let shareURL: URL?
    let topicName: String?
    let hasSeats: Bool
    let onRetry: () -> Void
    let onSignIn: () -> Void
    let onLoadMemory: () -> Void
    let onLoadRank: () -> Void
    let onRankScope: (JourneyRankScope) -> Void
    let onRankPeriod: (JourneyRankPeriod) -> Void
    var feedbackAvailable = false
    var feedback: JourneyFeedbackState = .editing(nil)
    var onSubmitFeedback: (PlayReportChoice, String?, String) -> Void = { _, _, _ in }
    var onRecheckFeedback: () -> Void = {}
    var onResetFeedback: () -> Void = {}
    let onOpenSettle: (() -> Void)?
    let onOpenSeats: () -> Void
    /// JREF-r11-1: issues the referral link on tap; nil shares `shareURL` as is.
    var onIssueShare: (@MainActor () async -> URL?)? = nil
    @State private var rankShown = false
    @State private var memoryShown = false
    @State private var feedbackShown = false
    /// JREPORT-2: the station photo opened from a node row. https only.
    @State private var nodePhoto: JourneyNodePhoto?
    @State private var heroScrolledAway = false

    private var title: LocalizedStringKey {
        if case .ready(let report) = phase, report.legacy { return "mp.report.legacyTitle" }
        return "mp.report.title"
    }

    var body: some View {
        Group {
            switch phase {
            case .loading:
                CYLoadingStateView(rows: 3).padding(CYSpacing.pageHorizontal).frame(maxHeight: .infinity, alignment: .top)
                    .accessibilityIdentifier("journeyReport.loading")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .missing:
                CYEmptyState(systemImage: "map", "mp.common.linkExpired", messageIdentifier: "journeyReport.missing",
                             actionTitle: "action.back", actionIdentifier: "journeyReport.back", action: { missingBack() }).frame(maxHeight: .infinity)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .auth:
                CYEmptyState(systemImage: "person.crop.circle", "mp.report.auth", messageIdentifier: "journeyReport.auth",
                             actionTitle: "mp.common.signIn", actionIdentifier: "journeyReport.signIn", action: onSignIn).frame(maxHeight: .infinity)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .gone:
                CYEmptyState(systemImage: "map", "mp.report.gone", messageIdentifier: "journeyReport.gone").frame(maxHeight: .infinity)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .denied(let message):
                CYStateLayout(kind: .generic, title: message.map { Text(verbatim: $0) } ?? Text("mp.report.denied"))
                    .frame(maxHeight: .infinity).accessibilityIdentifier("journeyReport.denied")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .failed:
                CYErrorState("mp.report.error", retryTitle: "mp.common.reload", onRetry: onRetry).frame(maxHeight: .infinity)
                    .accessibilityIdentifier("journeyReport.error")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .ready(let report):
                ready(report)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .cyMotion(.smooth, value: phase)
        .background(CYDS.Tone.bg)
        .navigationTitle(Text(title))
        .navigationBarTitleDisplayMode(.inline)
        // burn6 (std-refs §10.1): the board switches scope / period tabs, so it is a floating card, not a sheet.
        .cyCardSheet(isPresented: $rankShown, expandable: true) {
            CYFloatingCard("mp.rank.title") {
                ScrollView {
                    JourneyRankBoardView(state: rank, onScope: onRankScope, onPeriod: onRankPeriod, onRetry: onLoadRank)
                        .padding(.horizontal, CYDS.Space.pageX)
                }
                .scrollBounceBehavior(.basedOnSize)
            } footer: {
                EmptyView()
            }
            .cyPlainPlayer()
            .onAppear(perform: onLoadRank)
        }
        .cySheet(isPresented: $memoryShown) {
            NavigationStack {
                ScrollView { JourneyMemoryTimeline(phase: memory, onRetry: onLoadMemory).padding(CYSpacing.pageHorizontal) }
                    .background(CYNight.ink0)
                    .navigationTitle(Text("mp.report.memory"))
                    .navigationBarTitleDisplayMode(.inline)
            }
            .cySheet()
            .cyPlainPlayer()
            .onAppear(perform: onLoadMemory)
        }
        .cyCardSheet(isPresented: $feedbackShown, expandable: true) { Group {
            if case .ready(let report) = phase {
                JourneyFeedbackSheet(nodes: report.nodes, state: feedback, onSubmit: onSubmitFeedback,
                                     onRecheck: onRecheckFeedback, onReset: onResetFeedback, onClose: { feedbackShown = false })
            }
        }.cyPlainPlayer() }
        .cyCardSheet(isPresented: nodePhotoShown, expandable: true) {
            // JREPORT-2 (MP `previewNodePhoto` → wx.previewImage over every node photo): paged, opened on the tapped one.
            // burn6 (std-refs §10.1): a paging pop-up is a floating card.
            if let photo = nodePhoto {
                JourneyNodePhotoPages(photos: nodePhotos, selected: photo.id, onClose: { nodePhoto = nil })
                    .cyPlainPlayer()
            }
        }
        .cyDomainScreen(.player)
        .cyPlainPlayer()
    }

    /// The photo pager's card is up while a node photo is picked.
    private var nodePhotoShown: Binding<Bool> {
        Binding(get: { nodePhoto != nil }, set: { if !$0 { nodePhoto = nil } })
    }

    /// Every https node photo of this run, in node order (the pager's pages).
    private var nodePhotos: [JourneyNodePhoto] {
        guard case .ready(let report) = phase else { return [] }
        return report.nodes.compactMap { JourneyNodePhoto.url($0.photoURL).map(JourneyNodePhoto.init(url:)) }
    }

    /// G11 Revolut dark canvas + crisp `CYGroupedSectionCard` hierarchy (MP `subpackageJourney/pages/report/index.wxml`).
    /// Requests, strings and identifiers are unchanged.
    private func ready(_ report: JourneyReport) -> some View {
        let hasCover = report.coverURL.map { !$0.isEmpty } ?? false
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if let cover = report.coverURL, !cover.isEmpty {
                    reportCoverHero(report: report, coverURL: cover)
                }
                reportSummaryCard(report: report, showsHeader: !hasCover)
                reportActionsCard(report: report)
                if !report.nodes.isEmpty {
                    CYGroupedSectionCard("mp.report.nodes") {
                        ForEach(Array(report.nodes.enumerated()), id: \.element.id) { offset, node in
                            if offset > 0 { Divider() }
                            nodeRow(node)
                        }
                    }
                }
            }
            .padding(.top, hasCover ? 0 : CYDS.Space.x3)
            .padding(.bottom, (report.finished || report.inProgress) ? 112 : CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .ignoresSafeArea(edges: hasCover ? .top : [])
        .toolbarBackground(hasCover ? (heroScrolledAway ? .visible : .hidden) : .automatic, for: .navigationBar)
        .cyTracksHeroScroll($heroScrolledAway)
        .cyRefreshable { onRetry() }
        .cyFloatingPrimary {
            if report.finished {
                // At accessibility sizes the two pills stack so 结算 / Share keep full words.
                let barLayout = reportTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CYDS.Space.x2)) : AnyLayout(HStackLayout(spacing: CYDS.Space.x3))
                barLayout {
                    if let onOpenSettle {
                        CYPillButton("mp.report.settle", style: Self.settleStyle(hasShare: shareURL != nil), action: onOpenSettle)
                            .tint(shareURL == nil ? nil : Color.primary)
                            .accessibilityIdentifier("journeyReport.settle")
                    }
                    if let shareURL {
                        // MP report wxml `jn-share` aria-label 分享本局.
                        JourneyIssuedShareButton(fallback: shareURL, issue: onIssueShare, identifier: "journeyReport.share",
                                                 title: JourneyShareTitle.text(topicName: topicName, win: report.result?.win == true))
                            .accessibilityLabel(G1TJ.text("g1tj.report.shareRun"))
                    }
                }
            } else if report.inProgress {
                CYPillButton("mp.report.refresh", style: .secondary, action: onRetry)
                    .tint(.primary)
                    .accessibilityIdentifier("journeyReport.refresh")
            }
        }
    }

    /// Strips debug/fixture suffixes so raw uppercase `FIXTURE` never leaks into user-facing metadata.
    private var sanitizedTopicName: String? {
        guard let raw = topicName?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        let cleaned = raw
            .replacingOccurrences(of: " · FIXTURE", with: "")
            .replacingOccurrences(of: "· FIXTURE", with: "")
            .replacingOccurrences(of: "FIXTURE", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    private func reportCoverHero(report: JourneyReport, coverURL: String) -> some View {
        CYFullBleedHero(height: 240, blurStart: 0.36) {
            CYCachedAsyncImage(coverURL, role: .cover)
        } caption: {
            let eyebrow = [report.dateLabel, sanitizedTopicName].compactMap { $0 }.joined(separator: " · ")
            if !eyebrow.isEmpty {
                Text(verbatim: eyebrow)
                    .cyText(.meta)
                    .opacity(0.85)
            }
            if let result = report.result {
                Label { Text(result.label) } icon: { Image(systemName: result.win ? "trophy.fill" : "flag.checkered") }
                    .cyText(.pageTitle)
                    .foregroundStyle(result.win ? CYColor.brand : CYDS.Tone.text)
                    .cyHeroTitleRise()
            }
        }
    }

    private func reportSummaryCard(report: JourneyReport, showsHeader: Bool) -> some View {
        let glowColor = report.result?.win == true
            ? CYCollectiblePalette.gold
            : CYCollectiblePalette.indigo
        return CYGroupedSectionCard {
            ZStack {
                CYAmbientGlow(color: glowColor, radius: 150, opacity: 0.22)
                    .frame(height: 150)
                VStack(spacing: CYDS.Space.x3) {
                    if showsHeader {
                        let eyebrow = [report.dateLabel, sanitizedTopicName].compactMap { $0 }.joined(separator: " · ")
                        if !eyebrow.isEmpty {
                            Text(verbatim: eyebrow)
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                        if let result = report.result {
                            Label { Text(result.label) } icon: { Image(systemName: result.win ? "trophy.fill" : "flag.checkered") }
                                .cyText(.sectionTitle)
                                .foregroundStyle(result.win ? CYCollectiblePalette.gold : CYDS.Tone.text)
                        }
                    }
                    // mp-journey r3 (MP report wxml:17-21): always the three MP tiles 完成节点 · 用时 · 解谜分;
                    // an unread value is a muted "—" and an unscored run says 本局不计分 inside its own tile.
                    HStack(alignment: .top, spacing: CYDS.Space.x2) {
                        ForEach(Array(Self.stats(report).enumerated()), id: \.offset) { index, item in
                            stat(item, unscoredTile: index == 2 && report.score == nil)
                        }
                    }
                    .padding(.top, showsHeader ? CYDS.Space.x2 : CYDS.Space.x1)
                    .accessibilityIdentifier("journeyReport.stats")
                }
                .padding(.vertical, CYDS.Space.x2)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func reportActionsCard(report: JourneyReport) -> some View {
        CYGroupedSectionCard {
            Button { rankShown = true } label: {
                Self.chevronRow(Text("mp.report.rankRow"), sub: report.rankBasisCount.map { Text("mp.report.rankBasis \($0)") },
                                value: report.rank.map { Text("mp.report.rank \($0)") } ?? Text("mp.report.noRank"))
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("mp.report.rank.hint"))  // JREPORT-9: says it opens the board
            .accessibilityIdentifier("journeyReport.rank")
            if let penalty = report.penaltyText {
                Divider()
                LabeledContent { Text(verbatim: penalty) } label: { Text("mp.report.penalty") }
            }
            if let items = report.rewardItems, items > 0 {
                Divider()
                LabeledContent { Text("mp.report.items \(items)") } label: { Text("mp.report.backpack") }
            }
            if !report.legacy && report.runID != nil {
                Divider()
                Button { memoryShown = true } label: { Self.chevronRow(Text("mp.report.memory")) }
                    .buttonStyle(.plain).accessibilityIdentifier("journeyReport.memory")
            }
            if hasSeats {
                Divider()
                Button(action: onOpenSeats) { Self.chevronRow(Text("mp.report.seats")) }
                    .buttonStyle(.plain).accessibilityIdentifier("journeyReport.seats")
            }
            if feedbackAvailable {
                Divider()
                Button { feedbackShown = true } label: { Self.chevronRow(Text("mp.feedback.entry")) }
                    .buttonStyle(.plain).accessibilityIdentifier("journeyReport.feedback")
            }
        }
    }

    /// 结算 in the finished report's bottom bar: the primary action when it stands alone, secondary beside 分享
    /// (MP report wxml `jn-footer`: 结算 secondary, 分享 primary).
    static func settleStyle(hasShare: Bool) -> CYPillStyle { hasShare ? .secondary : .primary }

    /// A List row that opens something: title (+ sub) on the left, value and a disclosure chevron on the right.
    static func chevronRow(_ title: Text, sub: Text? = nil, value: Text? = nil) -> some View {
        HStack(spacing: CYSpacing.sm) {
            LabeledContent {
                if let value { value.monospacedDigit() }
            } label: {
                title
                if let sub { sub }
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder private func nodeRow(_ node: JourneyNodeRow) -> some View {
        let photo = JourneyNodePhoto.url(node.photoURL)
        let row = HStack(spacing: CYSpacing.md) {
            if let photo { Self.nodeThumb(photo) }
            LabeledContent {
                (node.score.map { Text(verbatim: String($0)) } ?? Text("mp.report.node.notScored")).monospacedDigit()
            } label: {
                node.name.map { Text(verbatim: $0) } ?? Text("mp.report.node")
                if let mode = node.mode { mode == .skipped ? Text("mp.report.node.skipped") : Text("mp.report.node.revealed") }
            }
            if photo != nil {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        if let photo {
            Button { nodePhoto = JourneyNodePhoto(url: photo) } label: { row }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("mp.report.node.photo \(node.name ?? "")"))
                .accessibilityIdentifier("journeyReport.node.photo." + node.id)
        } else {
            row.accessibilityElement(children: .combine)
        }
    }

    /// JREPORT-2 (MP report wxml:53-54): a 44 pt thumb of the player's own photo; the row button opens the viewer.
    static func nodeThumb(_ url: URL) -> some View {
        AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { CYNight.ink2 }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
            .accessibilityHidden(true)
    }

    /// The MP 战报 tiles in MP order (report wxml:17-21): 完成节点, 用时, 解谜分. A value the report
    /// cannot read is nil and renders muted (MP `is-muted`), never dropped.
    static func stats(_ report: JourneyReport) -> [(label: LocalizedStringKey, value: String?)] {
        let nodes = report.nodesText.flatMap { $0.isEmpty ? nil : $0 }
        let elapsed = report.elapsedText.flatMap { $0.isEmpty ? nil : $0 }
        return [("mp.report.stat.nodes", nodes), ("mp.report.stat.time", elapsed), ("mp.report.stat.score", report.score.map(String.init))]
    }

    private func stat(_ item: (label: LocalizedStringKey, value: String?), unscoredTile: Bool) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            // JREPORT-8: a long 用时 (1天 3小时 12分) in a third of the width stays one line and scales down.
            if let value = item.value {
                let rollValue = Double(value.prefix(while: \.isNumber)) ?? 0
                Text(verbatim: value)
                    .cyText(.data2XL, monospacedDigit: true)
                    .cyNumericRoll(rollValue)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .multilineTextAlignment(.center)
            } else if unscoredTile {
                Text("mp.report.notScored")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("journeyReport.notScored")
            } else {
                Text(verbatim: MPText.unknown)
                    .cyText(.dataXL, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text3)
            }
            Text(item.label)
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// JREPORT-2: the station-photo viewer. One page per photo; swipe moves between them.
struct JourneyNodePhotoPages: View {
    let photos: [JourneyNodePhoto]
    @State var selected: String
    let onClose: () -> Void

    var body: some View {
        CYFloatingCard("mp.report.photos.title") {
            TabView(selection: $selected) {
                ForEach(photos) { photo in
                    AsyncImage(url: photo.url) { phase in
                        switch phase {
                        case .success(let image): image.resizable().scaledToFit()
                        case .failure: CYEmptyState(systemImage: "exclamationmark.triangle", "mp.report.photos.failed", kind: .failure)
                        // cloud-1205 page-motion: the photo's own shape while it downloads, not a bare spinner.
                        default: CYSkeletonPlaceholder(.photo, label: Text("cy.state.loading"))
                            .aspectRatio(4.0 / 3.0, contentMode: .fit)
                            .padding(.horizontal, CYDS.Space.pageX)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .tag(photo.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: photos.count > 1 ? .automatic : .never))
            .aspectRatio(3.0 / 4.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
        } footer: {
            EmptyView()
        }
        .cyPlainPlayer()
    }
}

/// P8 memory as one timeline: the day is written once per change, one dot per stop, photo under its stop.
struct JourneyMemoryTimeline: View {
    let phase: JourneyMemoryPhase
    let onRetry: () -> Void

    var body: some View {
        switch phase {
        case .idle, .loading:
            CYLoadingStateView(rows: 3).accessibilityIdentifier("journeyMemory.loading")
        case .failed(let message):
            CYStateLayout(kind: .failure, title: message.map { Text(verbatim: $0) } ?? Text("mp.report.memory.error"),
                          primary: (title: "action.retry", action: onRetry), primaryStyle: .secondary, primaryIdentifier: "journeyMemory.retry", artSize: 96)
        case .empty:
            CYEmptyState(systemImage: "tray", "mp.report.memory.empty", messageIdentifier: "journeyMemory.empty")
        case .ready(let memory):
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                if let count = memory.participants, count > 1 {
                    Text("mp.report.memory.together \(count)").cyText(.label).foregroundStyle(CYColor.textSecondary)
                }
                // G8-J (MP journey-view.js:202-206 memoryView, L09-153): only 同行人数 and the moments; the photo-privacy
                // and companion-consent lines are not drawn there.
                ForEach(memory.moments) { moment in
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        if let day = moment.dayText { Text(verbatim: day).cyText(.label).foregroundStyle(CYNight.lantern).padding(.top, CYSpacing.sm) }
                        HStack(alignment: .top, spacing: CYSpacing.md) {
                            VStack(spacing: 0) {
                                Circle().fill(CYNight.lantern).frame(width: 10, height: 10).padding(.top, 5)
                                Rectangle().fill(CYColor.borderSubtle).frame(width: 2)
                            }
                            .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                                HStack {
                                    (moment.name.map { Text(verbatim: $0) } ?? Text("mp.report.node")).cyText(.bodyMedium)
                                    Spacer()
                                    if let time = moment.timeText { Text(verbatim: time).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                                }
                                if let text = moment.text { Text(verbatim: text).cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary) }
                                if let url = moment.pictureURL {
                                    // JREPORT-7: cached, with the shared placeholder / failure tile; 16:10 instead of a fixed 180 pt crop.
                                    CYCachedAsyncImage(url.absoluteString, role: .cover)
                                        .frame(maxWidth: .infinity)
                                        // JREPORT-9: the photo is described, not silently hidden.
                                        .accessibilityLabel(Text("mp.report.memory.photo \(moment.name ?? "")"))
                                }
                            }
                            .padding(.bottom, CYSpacing.md)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// MARK: - Settle

enum JourneySettlePhase: Equatable {
    case loading
    case missing
    case auth
    case failed(gone: Bool)
    case notFinished
    case ready(JourneyReport)
}

enum JourneyRateState: Equatable {
    case idle
    case busy
    /// Server sentence (content safety, rate limit) or the network message; stars and text stay.
    case error(String)
    case thanks
}

/// Logic stub for Cursor: battle report + `/api/comment/add` (owner type 1 topic / 2 session) + referral issue on share.
@MainActor protocol JourneySettleBinding: AnyObject, Observable {
    var phase: JourneySettlePhase { get }
    var rank: JourneyRankState { get }
    var rate: JourneyRateState { get }
    var shareURL: URL? { get }
    /// JREF-r11-1: the referral landing link, issued when Share is tapped; nil falls back to `shareURL`.
    func issueShareURL() async -> URL?
    /// Topic name filled from `/api/topic/info-to-user` when the link did not carry it.
    var topicName: String? { get }
    /// JSETTLE-r7-1 完局优惠卡; nil hides it.
    var finishOffer: JourneyFinishOffer? { get }
    func load()
    func signIn()
    func loadRank()
    func selectRankScope(_ scope: JourneyRankScope)
    func selectRankPeriod(_ period: JourneyRankPeriod)
    func submitRating(stars: Int, text: String)
    func leave()
}

extension JourneySettleBinding {
    var finishOffer: JourneyFinishOffer? { nil }
}

@MainActor struct JourneySettleHost: View {
    let binding: any JourneySettleBinding
    let scope: JourneyRunScope
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss
    /// JSETTLE-r7-1: MP `openOffer` navigateTo(offer.url) — membership for the month pass, pass detail for a product.
    @State private var offerRoute: MPParityRoute?
    /// G11 §6.10: triggers the screen-edge glow once when settlement appears.
    @State private var settleGlowTrigger = 0
    var body: some View {
        JourneySettleView(phase: binding.phase, rank: binding.rank, rate: binding.rate, shareURL: binding.shareURL,
                          topicName: binding.topicName ?? scope.topicName,
                          onRetry: { binding.load() }, onSignIn: { binding.signIn() }, onLoadRank: { binding.loadRank() },
                          onRankScope: { binding.selectRankScope($0) }, onRankPeriod: { binding.selectRankPeriod($0) },
                          onSubmitRating: { binding.submitRating(stars: $0, text: $1) }, onDone: { binding.leave(); dismiss() },
                          finishOffer: binding.finishOffer,
                          onOpenOffer: { offer in offerRoute = offer.kind == .pass ? .membership : .pass(productID: offer.id) },
                          onTrackOffer: { offer, event in
                              let payload = offer.trackPayload(topicID: scope.topicID)
                              MiniProgramAnalytics.track(session.analyticsEventClient, event, bizType: payload.bizType, bizID: payload.bizID,
                                                         pagePath: "subpackageJourney/settle/index", properties: payload.properties)
                          },
                          onIssueShare: { await binding.issueShareURL() })
            .mpParityRouteDestination($offerRoute)
            .task { binding.load() }
            // Reload once the shared sign-in sheet closes (MP onShow re-reads after login).
            .onChange(of: PlayerJourneySignInBridge.shared.presented) { was, now in if was && !now { binding.load() } }
            // G11: settlement, ranking, rating and share are plain player black, never the route look.
            .cyPlainPlayer()
            // G11 §6.10: the screen edge glow marks the settlement moment (refs-1201/edgeglow.jpg).
            .cyEdgeGlow(trigger: settleGlowTrigger, color: CYDS.Tone.success)
            .onAppear { if settleGlowTrigger == 0 { settleGlowTrigger = 1 } }
    }
}

struct JourneySettleView: View {
    @Environment(\.dismiss) private var backFromMissing
    /// MP missing link: navigateBack (the sheet / push closes).
    private func missingBack() { backFromMissing() }
    let phase: JourneySettlePhase
    let rank: JourneyRankState
    let rate: JourneyRateState
    let shareURL: URL?
    let topicName: String?
    let onRetry: () -> Void
    let onSignIn: () -> Void
    let onLoadRank: () -> Void
    let onRankScope: (JourneyRankScope) -> Void
    let onRankPeriod: (JourneyRankPeriod) -> Void
    let onSubmitRating: (Int, String) -> Void
    let onDone: () -> Void
    /// JSETTLE-r7-1 (MP settle wxml:32): the 完局优惠卡 under the overview, only when the server has one on sale.
    var finishOffer: JourneyFinishOffer? = nil
    var onOpenOffer: (JourneyFinishOffer) -> Void = { _ in }
    /// `finish_offer_shown` / `finish_offer_click`. Does not turn `PlayStageAnalyticsGate` on.
    var onTrackOffer: (JourneyFinishOffer, String) -> Void = { _, _ in }
    /// JREF-r11-1: issues the referral link on tap; nil shares `shareURL` as is.
    var onIssueShare: (@MainActor () async -> URL?)? = nil

    /// wave2 MP `STEPS = ['overview', 'rate', 'share', 'rank']`: 5 秒评价与分享 leads from the overview; the board is last.
    enum Step: Int, CaseIterable { case overview, rate, share, rank }
    enum ShareKind: String, CaseIterable, Identifiable { case post, story; var id: String { rawValue } }

    /// Rating chips (submitted ahead of the text, joined by the server-side format the mini-program uses).
    static let tagKeys: [LocalizedStringKey] = ["mp.settle.tag.story", "mp.settle.tag.places", "mp.settle.tag.puzzles", "mp.settle.tag.far", "mp.settle.tag.hints", "mp.settle.tag.hard"]
    static let reviewMax = 500

    @State private var step: Step = .overview
    /// wave2 overall stars + 3 quick dimensions + spoiler (Core `JourneySettleReview`, MP `_reviewText`).
    @State private var draft = JourneySettleReview()
    private var stars: Int { draft.stars }
    @State private var dimTaps = 0
    @State private var tags: Set<Int> = []
    @State private var review = ""
    @State private var localError: LocalizedStringKey?
    @State private var shareKind: ShareKind = .post
    @State private var overviewOn = false
    @State private var shownScore = 0
    /// A tap on the overview jumps every beat to its settled frame (SR2-49: every moment is skippable).
    @State private var skipped = false
    /// The success haptic 150 ms after the seal's contact (skill-r2 SR2-49 "Seal lands").
    @State private var sealSuccess = false
    /// mp-journey r3 (sweep 05:50, P30): the seal is the overview hero (MP `st-hero` trophy), sized with Dynamic Type.
    /// Sweep 23:40 P2: MP `st-hero` is 300 rpx (≈ 150 pt), so the seal is 136 pt, not 88.
    @ScaledMetric(relativeTo: .largeTitle) private var sealSize: CGFloat = 136
    /// mp-journey r3: MP `st-pop` 谢谢 — the centred pop after a rating lands; it stays until 去分享.
    @State private var thanksPop = false
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var settleTypeSize
    private var settleFactsLayout: AnyLayout {
        settleTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CYSpacing.lg))
            : AnyLayout(HStackLayout(spacing: CYSpacing.xxxl))
    }
    @Environment(\.dismiss) private var dismiss
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// wave2 3D finish medal (hero + poster), fetched once per URL; nil keeps the seal (MP `medalImgBroken` → trophy).
    @State private var medalImage: UIImage?
    @State private var medalLoadedFor: String?
    /// The rendered cinema-ticket poster (MP `shareImage`): the overview thumbnail and the saved image.
    @State private var ticketImage: UIImage?
    @StateObject private var posterSaver = JourneySettlePosterSaver()
    @State private var posterToast: String?
    @State private var posterToastTone: CYToastTone = .info

    var body: some View {
        Group {
            switch phase {
            case .loading:
                CYLoadingStateView(rows: 3).padding(CYSpacing.pageHorizontal).frame(maxHeight: .infinity, alignment: .top)
                    .accessibilityIdentifier("journeySettle.loading")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .missing:
                CYEmptyState(systemImage: "map", "mp.common.linkExpired", messageIdentifier: "journeySettle.missing",
                             actionTitle: "action.back", actionIdentifier: "journeySettle.back", action: { missingBack() }).frame(maxHeight: .infinity)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .auth:
                CYEmptyState(systemImage: "person.crop.circle", "mp.settle.auth", messageIdentifier: "journeySettle.auth",
                             actionTitle: "mp.common.signIn", actionIdentifier: "journeySettle.signIn", action: onSignIn).frame(maxHeight: .infinity)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .failed(let gone):
                if gone {
                    CYEmptyState(systemImage: "map", "mp.report.gone", messageIdentifier: "journeySettle.gone").frame(maxHeight: .infinity)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else {
                    CYErrorState("mp.settle.error", retryTitle: "mp.common.reload", onRetry: onRetry).frame(maxHeight: .infinity)
                        .accessibilityIdentifier("journeySettle.error")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            case .notFinished:
                CYEmptyState(systemImage: "figure.walk", "mp.settle.notFinished", messageIdentifier: "journeySettle.notFinished").frame(maxHeight: .infinity)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .ready(let report):
                flow(report)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .cyMotion(.smooth, value: phase)
        .socialLiquidCanvas()
        .cyPushedChrome(domain: .player)
        .navigationTitle(Text("mp.settle.title"))
        .navigationBarTitleDisplayMode(.inline)
        // consist-1 type-and-chrome: the system back stays; no custom chevron replaces it. The steps only go forward
        // (each has its own next or skip; an earlier progress dot steps back, JSETTLE-8), and back leaves 结算 as it does on every pushed page.
        .cyDomainScreen(.player)
        .cyPlainPlayer()
    }

    private func flow(_ report: JourneyReport) -> some View {
        let stepSwap = AnyTransition.cyBlurSwap(reduceMotion: reduceMotion)
        return VStack(spacing: 0) {
            HStack(spacing: CYSpacing.xs) {
                ForEach(Step.allCases, id: \.rawValue) { item in
                    Capsule().fill(item.rawValue <= step.rawValue ? CYColor.selection : CYColor.borderSubtle).frame(height: 4)
                        // JSETTLE-8 (MP onBack = previous step): an earlier dot steps back; the system back still leaves 结算.
                        .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                        .onTapGesture { if item.rawValue < step.rawValue { go(item) } }
                }
            }
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("mp.settle.progress \(step.rawValue + 1)"))
            .accessibilityAdjustableAction { direction in
                if direction == .decrement, let previous = Step(rawValue: step.rawValue - 1) { go(previous) }
            }
            .cyAnimation(value: step)
            // ADA 1128 t5-settle: the MP dots only speak their step (aria-label 第 N 步，共 4 步); natively the same line
            // is shown under the bar so the bar is never an unexplained ornament.
            Text("mp.settle.progress \(step.rawValue + 1)")
                .font(.caption).foregroundStyle(.secondary)
                .cyNumericRoll(Double(step.rawValue + 1))
                .accessibilityHidden(true)
                .padding(.bottom, CYSpacing.sm)
            ZStack {
                switch step {
                case .overview: overview(report).transition(stepSwap)
                case .rank:
                    ScrollView {
                        CYGroupedSectionCard {
                            // JSETTLE-9: MP `st-h` (32 rpx) is a card title.
                            (topicName.map { Text(verbatim: $0) } ?? Text("mp.settle.thisStage"))
                                .cyText(.cardTitle)
                                .accessibilityAddTraits(.isHeader)
                            JourneyRankBoardView(state: rank, onScope: onRankScope, onPeriod: onRankPeriod, onRetry: onLoadRank)
                        }
                    }
                    .transition(stepSwap)
                    .onAppear(perform: onLoadRank)
                case .rate: rateStep.transition(stepSwap)
                case .share: shareStep(report).transition(stepSwap)
                }
            }
            .frame(maxHeight: .infinity)
            footer(report)
        }
        // Owner rule 2: the MP `st-pop` popup is a native sheet with a detent. The MP mask does not close it, so
        // neither does a swipe; 去分享 moves to the share step (`go` clears `thanksPop`).
        // burn6 (std-refs §8): a compact inset sheet with the one primary; still not dismissible by drag or tap.
        .cyInsetSheet(isPresented: $thanksPop, dismissible: false) {
            thanksCard
        }
        // wave2 `_resolveHeroMedal` / `_loadMedal` then `_paintCard`: the poster is painted once the medal read settles.
        .task(id: posterKey(report)) { await paintTicket(report) }
        .onChange(of: posterSaver.notice) { _, notice in
            guard let notice else { return }
            switch notice {
            case .rendering: posterToastTone = .info; posterToast = G5J.string("g5j.settle.posterRendering", locale: locale)
            case .saved: posterToastTone = .success; posterToast = G5J.string("g5j.settle.saved", locale: locale)
            case .failed: posterToastTone = .warning; posterToast = G5J.string("g5j.settle.saveFailed", locale: locale)
            }
            posterSaver.notice = nil
        }
        .cyToast(verbatimMessage: $posterToast, tone: posterToastTone)
        .cyDialogSheet(Text("g5j.settle.photosTitle", tableName: G5J.table), isPresented: $posterSaver.permissionPrompt) {
            Button { posterSaver.openSettings() } label: { G5J.text("g5j.settle.openSettings") }
            Button(role: .cancel) { posterSaver.dropPending() } label: { G5J.text("g5j.settle.notNow") }
        } message: {
            G5J.text("g5j.settle.photosBody")
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { posterSaver.resumeAfterSettings() } }
        .onChange(of: rate) { _, value in
            if value == .thanks && step == .rate {
                // Motion r3: the rating landed (MP 谢谢 pop) — one success tap.
                HapticsService.shared.play(.success)
                withAnimation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion)) { thanksPop = true }
            }
        }
    }

    /// MP settle wxml `st-pop` (proto pop-rated): the star, 谢谢 and the one 去分享, in a Liquid inset sheet.
    private var thanksCard: some View {
        CYInsetSheet(primaryTitle: "mp.settle.toShare", onPrimary: { go(.share) }) {
            VStack(spacing: CYDS.Space.x4) {
                Image(systemName: "star.fill")
                    .font(.largeTitle).imageScale(.large)
                    .foregroundStyle(.yellow)
                    .cySuccessBounce(trigger: thanksPop)
                    .accessibilityHidden(true)
                Text("mp.settle.thanks")
                    .cyText(.sectionTitle, weight: .bold)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.top, CYDS.Space.x2)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("journeySettle.thanks")
    }

    private var rateSubmitPhase: CYSubmitPhase {
        switch rate {
        case .busy: return .working
        case .thanks: return .done
        case .error: return .failed
        case .idle: return localError == nil ? .idle : .failed
        }
    }

    private static func completedNodeCount(_ text: String?) -> Int {
        guard let text else { return 0 }
        return Int(text.prefix(while: \.isNumber)) ?? 0
    }

    /// Core hands the MP label (`RUN_START_MODE_LABEL`); the two known labels read from the catalog, anything else as sent.
    static func startModeLabel(_ text: String) -> Text {
        switch text {
        case "桌面完成": Text("mp.settle.startMode.desk")
        case "替代站开局": Text("mp.settle.startMode.alt")
        default: Text(verbatim: text)
        }
    }

    // 1 overview (204:15096): the seal, result, topic, rank, then score / stops. The score counts up once the text is
    // in; nothing redraws. Beats follow the moment table (seal from 0, text +950 ms, chips 0 / 50 / 90).
    private func overview(_ report: JourneyReport) -> some View {
        VStack(spacing: CYSpacing.md) {
            // mp-journey r3 (sweep 02:15 P2 / P48): no dead band between the facts and the bottom bar. The MP overview
            // has no further section (board = step 2, offer only when sold), so the MP `st-hero` takes the free
            // height: the seal grows from its scaled size up to 300 pt and the facts follow it straight down.
            Spacer(minLength: CYSpacing.sm).frame(maxHeight: CYSpacing.lg)
            // 结算 (204:15096, skill-r2 SR2-07): the `Moment/Art` seal lands over the stop count (6 / 6).
            // N-JOURNEY-3 (r10): an SF Symbol seal instead of the drawn moment art (MP subpackageJourney/pages/settle).
            // wave2 (MP settle wxml:18): the 3D finish medal replaces the trophy; no image or a failed load keeps the seal.
            Group {
                if let medalImage {
                    Image(uiImage: medalImage)
                        .resizable()
                        .scaledToFit()
                        .frame(minHeight: min(sealSize, 200) * 0.75, maxHeight: 300)
                } else {
                    CYCollectibleSeal(size: min(max(sealSize, 136), 176))
                }
            }
                .padding(CYSpacing.xl)
                // Any Distance + Moonly ambient radial glow behind the settle trophy / finish medal.
                .background {
                    CYAmbientGlow(color: CYCollectiblePalette.gold, radius: 170, opacity: 0.36)
                        .frame(width: 280, height: 280)
                        .opacity(overviewOn ? 1 : 0)
                        .scaleEffect(overviewOn || reduceMotion ? 1 : 0.6)
                        .animation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion).delay(CYMotion.Delay.glow), value: overviewOn)
                }
                // P30: the seal bounces once with the success haptic; Reduce Motion keeps it still.
                .cySuccessBounce(trigger: sealSuccess)
                .accessibilityHidden(true)
                // The hero takes the free height before the trailing spacer does.
                .layoutPriority(1)
            if let result = report.result {
                Text(result.label)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYCollectiblePalette.gold)
                    .settleRise(overviewOn, 0, skipped: skipped, reduceMotion: reduceMotion)
            }
            (topicName.map { Text(verbatim: $0) } ?? Text("mp.settle.thisRun"))
                .cyText(.pageTitle)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .settleRise(overviewOn, 1, skipped: skipped, reduceMotion: reduceMotion)
            if let rank = report.rank, report.rankBasisCount != nil {
                Text("mp.settle.rank \(rank)")
                    .cyText(.sectionTitle, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text2)
                    .cyMilestoneRoll(Double(rank))
                    .settleRise(overviewOn, 2, skipped: skipped, reduceMotion: reduceMotion)
            }
            // a11y-dt r3: the score / stops / assisted / start cells stack at accessibility sizes (same order), so the
            // data2XL numbers never clip off the sides at AX5.
            settleFactsLayout {
                if let score = report.score {
                    VStack(spacing: CYDS.Space.x1) {
                        Text(verbatim: String(shownScore))
                            .cyText(.data2XL, monospacedDigit: true)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .cyMilestoneRoll(Double(shownScore))
                        // MP settle wxml:26 labels this cell 分数 (the report's stat is 解谜分).
                        Text("mp.settle.score").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("mp.settle.score") + Text(verbatim: " \(score)"))
                    .accessibilityIdentifier("journeySettle.score")
                    .task(id: skipped) { await countUp(to: score) }
                }
                // The stop count under the seal (6 / 6); unknown is a dash, never 0.
                VStack(spacing: CYDS.Space.x1) {
                    Text(verbatim: MPText.orDash(report.nodesText))
                        .cyText(.data2XL, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .cyNumericRoll(Double(Self.completedNodeCount(report.nodesText)))
                    Text("mp.settle.nodes").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                .accessibilityElement(children: .combine)
                // JSETTLE-4: assisted cell only when `showsAssistedCount`; start mode only when `showsStartMode`.
                // The words are the report's own labels (桌面完成 / 替代站开局).
                if report.showsAssistedCount {
                    VStack(spacing: CYDS.Space.x1) {
                        Text(verbatim: String(report.assistedCount))
                            .cyText(.data2XL, monospacedDigit: true)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .cyNumericRoll(Double(report.assistedCount))
                        Text("mp.settle.assisted").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("journeySettle.assisted")
                }
                // r17-L18: 零提示 cell, only for a flawless legitimate clear (MP settle wxml, same condition).
                if report.flawless {
                    VStack(spacing: CYDS.Space.x1) {
                        Text("mp.settle.flawless").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text).multilineTextAlignment(.center)
                        Text("mp.settle.flawlessSub").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("journeySettle.flawless")
                }
                // JSETTLE-4 (MP settle wxml:29): 开局 cell, catalog words for the two known labels.
                if report.showsStartMode, let start = report.startModeText {
                    VStack(spacing: CYDS.Space.x1) {
                        Self.startModeLabel(start)
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                            .multilineTextAlignment(.center)
                        Text("mp.settle.startMode").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("journeySettle.startMode")
                }
            }
            .padding(.top, CYDS.Space.x2)
            .settleRise(overviewOn, 3, skipped: skipped, reduceMotion: reduceMotion)
            // wave2 (MP settle wxml:33-36 `st-ticket-mini`): once the poster is painted, its thumbnail opens the share step.
            if let ticketImage {
                Button { go(.share) } label: {
                    VStack(spacing: CYSpacing.xs) {
                        Image(uiImage: ticketImage).resizable().scaledToFit().frame(maxHeight: 120)
                            .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                        G5J.text("g5j.settle.ticketCaption").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(G5J.text("g5j.settle.ticketA11y"))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("journeySettle.ticketMini")
                .settleRise(overviewOn, 4, skipped: skipped, reduceMotion: reduceMotion)
            }
            // JSETTLE-r7-1: name and price as the server sent them; purchase stays gated (money TEST-only, owner #12).
            if let offer = finishOffer {
                JourneyFinishOfferCardView(offer: offer, purchaseGated: !PlatformPass.writesReachable,
                                           onAppearTrack: { onTrackOffer(offer, JourneyFinishOfferAnalytics.shown) },
                                           onTapOffer: {
                                               onTrackOffer(offer, JourneyFinishOfferAnalytics.click)
                                               onOpenOffer(offer)
                                           })
                    .accessibilityIdentifier("journeySettle.finishOffer")
                    .settleRise(overviewOn, 4, skipped: skipped, reduceMotion: reduceMotion)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CYSpacing.pageHorizontal)
        .contentShape(Rectangle())
        .onTapGesture { if !skipped { skipped = true } }
        // P39: one confetti burst with the seal. CYBurst draws nothing under Reduce Motion; the success haptic still fires.
        .overlay {
            if sealSuccess && !reduceMotion {
                CYBurst(origin: UnitPoint(x: 0.5, y: 0.28), count: 48, duration: CYMotion.Duration.burst, style: .confetti, reach: 180)
            }
        }
        .onAppear {
            // The seal owns its spring (`CYMotion.celebrate`) and its heavy impact at contact.
            overviewOn = true
        }
        .task {
            // Seal contact ≈ 180 ms after it starts; success follows 150 ms later. Haptics stay under Reduce Motion.
            try? await Task.sleep(for: .milliseconds(330))
            guard !Task.isCancelled else { return }
            sealSuccess = true
        }
    }

    /// The score counts up from 0 once the text beat is in (`cyNumericRoll`: tabular digits, numericText, one roll).
    /// Reduce Motion cross-fades the digits; a skip lands on the value at once.
    private func countUp(to score: Int) async {
        guard shownScore != score else { return }
        if !(reduceMotion || skipped) {
            try? await Task.sleep(for: .seconds(CYMotion.Delay.momentText + CYMotion.Stagger.delay(3)))
            guard !Task.isCancelled else { return }
        }
        shownScore = score
    }

    // 3 rate: five gold stars light in order, chips after a star, one line, errors under the field.
    private var rateStep: some View {
        ScrollView {
            VStack(spacing: CYSpacing.lg) {
                Text("mp.settle.rate.title").cyText(.pageTitle).padding(.top, CYSpacing.xl)
                HStack(spacing: CYSpacing.md) {
                    ForEach(1...5, id: \.self) { value in
                        Button {
                            draft.pickStar(value); localError = nil
                        } label: {
                            Image(systemName: value <= stars ? "star.fill" : "star")
                                .font(.title)
                                .foregroundStyle(value <= stars ? CYColor.ratingStar : Color.secondary)
                                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("mp.settle.stars \(value)"))
                        .accessibilityAddTraits(value <= stars ? [.isSelected] : [])
                        .accessibilityIdentifier("journeySettle.star.\(value)")
                    }
                }
                .cyHaptic(.impactLight, trigger: stars)
                if stars > 0 { dimensionRows.transition(.opacity.combined(with: .move(edge: .top))) }
                if stars > 0 {
                    FlowChips(count: Self.tagKeys.count) { index in
                        let on = tags.contains(index)
                        Button {
                            if on { tags.remove(index) } else { tags.insert(index) }
                            localError = nil
                        } label: {
                            Label { Text(Self.tagKeys[index]) } icon: { if on { Image(systemName: "checkmark") } }
                        }
                        // N-JOURNEY-3 (r10): DS pill buttons; selected = primary + checkmark.
                        .buttonStyle(.cy(on ? .primary : .secondary, fullWidth: false))
                        .accessibilityAddTraits(on ? [.isSelected] : [])
                        .accessibilityIdentifier("journeySettle.tag.\(index)")
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                spoilerToggle
                VStack(alignment: .trailing, spacing: CYSpacing.xs) {
                    TextField(text: $review, axis: .vertical) { Text("mp.settle.rate.placeholder") }
                        .lineLimit(3...6)
                        .playLiquidField(multiline: true)  // Liquid Dark (std-refs §3): fill-only field, no border
                        .onChange(of: review) { _, value in
                            if value.count > Self.reviewMax { review = String(value.prefix(Self.reviewMax)) }
                            localError = nil
                        }
                        .accessibilityIdentifier("journeySettle.review")
                    Text(verbatim: "\(review.count) / \(Self.reviewMax)").accessibilityLabel(Text("a11y.value.characters \(Int(review.count)) \(Int(Self.reviewMax))")).cyText(.caption).monospacedDigit().foregroundStyle(CYColor.textTertiary)
                }
                if let localError { MPInlineError(text: Text(localError)) }
                else if case .error(let message) = rate { MPInlineError(text: Text(verbatim: message)) }
            }
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .cyAnimation(value: stars > 0)
        }
    }

    // 4 share: post / story card, then one row: share + done.
    private func shareStep(_ report: JourneyReport) -> some View {
        VStack(spacing: CYSpacing.lg) {
            Picker(selection: $shareKind) {
                Text("mp.settle.share.post").tag(ShareKind.post)
                Text("mp.settle.share.story").tag(ShareKind.story)
            } label: { Text("mp.settle.share.kind") }
            .cyAdaptiveSegmented()
            .cyHaptic(.selection, trigger: shareKind)
            .accessibilityIdentifier("journeySettle.shareKind")
            JourneyShareCard(report: report, topicName: topicName, story: shareKind == .story, medalImage: medalImage)
                .frame(maxWidth: shareKind == .story ? 260 : .infinity)
                .cyAnimation(value: shareKind)
            // wave2 (MP settle wxml:94-96 `st-save`): 保存纪念海报 / 正在保存….
            Button { posterSaver.save(ticketImage) } label: {
                Label { G5J.text(posterSaver.busy ? "g5j.settle.saving" : "g5j.settle.savePoster") }
                    icon: { Image(systemName: "square.and.arrow.down") }
                    .frame(minHeight: CYSpacing.minTouchTarget)
            }
            .buttonStyle(.cy(.secondary))
            .disabled(posterSaver.busy)
            .accessibilityLabel(G5J.text("g5j.settle.savePoster"))
            .accessibilityIdentifier("journeySettle.savePoster")
            // G8-J (MP settle wxml:97-100 `st-next-route`): 推荐下一程 + the offer name, only when an offer is on sale.
            if let offer = finishOffer {
                Button {
                    onTrackOffer(offer, JourneyFinishOfferAnalytics.click)
                    onOpenOffer(offer)
                } label: {
                    HStack(spacing: CYSpacing.sm) {
                        G8JJ.text("g8jj.settle.nextRoute").cyText(.label).foregroundStyle(CYColor.textSecondary)
                        Text(verbatim: offer.name).cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary).lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(CYColor.textTertiary)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(G8JJ.text("g8jj.settle.nextRouteA11y \(offer.name)"))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("journeySettle.nextRoute")
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CYSpacing.pageHorizontal)
        .padding(.top, CYSpacing.md)
    }

    @ViewBuilder private func footer(_ report: JourneyReport) -> some View {
        MPBottomBar {
            switch step {
            case .overview:
                // wave2 (MP settle wxml footer, overview): 5 秒评价与分享 is the one primary; 看排行榜 and 完成 are links under it.
                CYPillButton("g5j.settle.rateAndShare5s", size: .moment, tableName: G5J.table) { go(.rate) }
                    .accessibilityIdentifier("journeySettle.toRate")
                HStack(spacing: CYSpacing.xl) {
                    Button("mp.settle.toRank") { go(.rank) }.accessibilityIdentifier("journeySettle.toRank")
                    Button("action.done", action: onDone).accessibilityIdentifier("journeySettle.done")
                }
                .cyText(.label).foregroundStyle(CYColor.textSecondary)
                .frame(minHeight: CYSpacing.minTouchTarget)
            case .rank:
                // wave2 rank step: 评价与分享 primary, 完成 link.
                CYPillButton("mp.settle.toRate") { go(.rate) }.accessibilityIdentifier("journeySettle.rankToRate")
                Button("action.done", action: onDone).cyText(.label).foregroundStyle(CYColor.textSecondary)
                    .frame(minHeight: CYSpacing.minTouchTarget).accessibilityIdentifier("journeySettle.rankDone")
            case .rate:
                // 提交 → 正在提交 → 已提交 in the button, then the MP 谢谢 pop (st-pop) with 去分享 over the page
                // (mp-journey r3: MP behaviour wins over the earlier in-place hold).
                CYSubmitButton("mp.settle.rate.submit", doneTitle: "mp.settle.rate.submitted",
                               phase: rateSubmitPhase, action: submit)
                    .accessibilityIdentifier("journeySettle.submitRate")
                Button("mp.settle.skip") { go(.share) }.cyText(.label).foregroundStyle(CYColor.textSecondary)
                    .frame(minHeight: CYSpacing.minTouchTarget).accessibilityIdentifier("journeySettle.skip")
            case .share:
                HStack(spacing: CYSpacing.md) {
                    if let shareURL {
                        // JSETTLE-1: the link travels with the rendered card (mini-program share imageUrl).
                        // JREF-r11-1: the referral link is issued on tap (MP settle/index.js:264-279).
                        JourneyIssuedShareButton(fallback: shareURL, issue: onIssueShare, identifier: "journeySettle.share",
                                                 image: cardUIImage(report),
                                                 title: JourneyShareTitle.text(topicName: topicName, win: report.result?.win == true))
                    }
                    CYPillButton("action.done", style: .secondary, action: onDone).accessibilityIdentifier("journeySettle.finish")
                }
            }
        }
    }

    /// The share card as an image (post or story size), the same face the step shows.
    /// JREF-r11-1: a `UIImage` for the system share sheet.
    @MainActor private func cardUIImage(_ report: JourneyReport) -> UIImage? {
        let size = shareKind == .story ? CYCinemaTicket.storySize : CYCinemaTicket.postSize
        let card = JourneyShareCard(report: report, topicName: topicName, story: shareKind == .story, medalImage: medalImage)
            .frame(width: size.width, height: size.height)
            .environment(\.locale, locale)
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        return renderer.uiImage
    }

    private func go(_ next: Step) {
        withAnimation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion)) {
            step = next
            thanksPop = false
        }
    }

    private func submit() {
        // MP submitRate: an already rated run only shows the 谢谢 pop again.
        if rate == .thanks {
            withAnimation(CYMotion.resolve(CYMotion.smooth, reduceMotion: reduceMotion)) { thanksPop = true }
            return
        }
        guard stars > 0 else { localError = "mp.settle.rate.needStars"; CYHaptic.warning(); return }
        let picked = Self.tagKeys.indices.filter { tags.contains($0) }.map { String(localized: Self.tagResource[$0], locale: locale) }
        // wave2 `_reviewText`: [剧透] and [氛围s/玩法p/实景r] prefix tokens, then tags。text, sliced to 500.
        let contents = draft.contents(tags: picked, text: review)
        guard !contents.isEmpty else { localError = "mp.settle.rate.needText"; CYHaptic.warning(); return }
        onSubmitRating(stars, contents)
    }

    /// wave2 3 quick dimensions (MP wxml st-dims): label + five numbered dots; aria `{label} {n} 分`.
    private var dimensionRows: some View {
        VStack(spacing: CYSpacing.sm) {
            ForEach(JourneySettleReview.Dimension.allCases, id: \.rawValue) { dimension in
                HStack(spacing: CYSpacing.sm) {
                    Self.dimLabel(dimension).cyText(.label).foregroundStyle(CYColor.textSecondary)
                    Spacer(minLength: CYSpacing.xs)
                    ForEach(1...5, id: \.self) { n in
                        let on = n <= draft.value(dimension)
                        Button {
                            draft.pickDim(dimension, n); localError = nil; dimTaps += 1
                        } label: {
                            Text(verbatim: String(n)).cyText(.label).monospacedDigit()
                                .foregroundStyle(on ? CYColor.textOnAccent : CYColor.textSecondary)
                                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                                .background(Circle().fill(on ? CYColor.brand : CYColor.borderSubtle).padding(CYSpacing.xs))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(G5J.text("g5j.settle.dimScore \(G5J.string(Self.dimKey(dimension), locale: locale)) \(n)"))
                        .accessibilityAddTraits(on ? [.isSelected] : [])
                        .accessibilityIdentifier("journeySettle.dim.\(dimension.rawValue).\(n)")
                    }
                }
            }
        }
        .cyHaptic(.impactLight, trigger: dimTaps)
    }

    /// wave2 spoiler checkbox (MP wxml st-spoiler).
    private var spoilerToggle: some View {
        Button {
            draft.spoiler.toggle(); localError = nil
        } label: {
            Label { G5J.text("g5j.settle.spoiler").multilineTextAlignment(.leading) }
                icon: { Image(systemName: draft.spoiler ? "checkmark.square.fill" : "square") }
                .cyText(.label)
                .foregroundStyle(draft.spoiler ? CYColor.brand : CYColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(G5J.text("g5j.settle.spoilerA11y"))
        .accessibilityAddTraits(draft.spoiler ? [.isSelected] : [])
        .accessibilityIdentifier("journeySettle.spoiler")
    }

    private static func dimKey(_ d: JourneySettleReview.Dimension) -> String.LocalizationValue {
        switch d {
        case .story: return "g5j.settle.dim.story"
        case .play: return "g5j.settle.dim.play"
        case .route: return "g5j.settle.dim.route"
        }
    }

    private static func dimLabel(_ d: JourneySettleReview.Dimension) -> Text {
        switch d {
        case .story: G5J.text("g5j.settle.dim.story")
        case .play: G5J.text("g5j.settle.dim.play")
        case .route: G5J.text("g5j.settle.dim.route")
        }
    }

    private func posterKey(_ report: JourneyReport) -> String {
        [report.medalImageURL ?? "", report.medalName ?? "", report.endingQuote ?? "", topicName ?? "", shareKind.rawValue].joined(separator: "|")
    }

    /// MP `_loadMedal` (5 s cap; a failure paints without the medal) then `_paintCard` → `shareImage`.
    private func paintTicket(_ report: JourneyReport) async {
        if medalLoadedFor != report.medalImageURL {
            var loaded: UIImage?
            if let raw = report.medalImageURL, let url = URL(string: raw) {
                var request = URLRequest(url: url)
                request.timeoutInterval = 5
                if let (data, response) = try? await URLSession.shared.data(for: request),
                   (response as? HTTPURLResponse)?.statusCode == 200 {
                    loaded = UIImage(data: data)
                }
            }
            guard !Task.isCancelled else { return }
            medalImage = loaded
            medalLoadedFor = report.medalImageURL
        }
        guard !Task.isCancelled else { return }
        ticketImage = cardUIImage(report)
    }

    private static let tagResource: [String.LocalizationValue] = ["mp.settle.tag.story", "mp.settle.tag.places", "mp.settle.tag.puzzles", "mp.settle.tag.far", "mp.settle.tag.hints", "mp.settle.tag.hard"]
}

private extension View {
    /// 结算 text beats: headline offset 12 → 0 with opacity on `CYMotion.morph` from +950 ms, the following lines
    /// 0 / 50 / 90 ms after it. Reduce Motion: opacity only (200 ms). A skip lands them at once.
    func settleRise(_ on: Bool, _ index: Int, skipped: Bool, reduceMotion: Bool) -> some View {
        let delay = CYMotion.Delay.momentText + CYMotion.Stagger.delay(index)
        let animation: Animation? = skipped ? nil : (reduceMotion ? CYMotion.fade.delay(delay) : CYMotion.morph.delay(delay))
        return opacity(on || skipped ? 1 : 0).offset(y: on || skipped || reduceMotion ? 0 : 12)
            .animation(animation, value: on)
            .animation(nil, value: skipped)
    }
}

/// Wrapping chip row.
private struct FlowChips<Chip: View>: View {
    let count: Int
    @ViewBuilder let chip: (Int) -> Chip
    var body: some View {
        FlowLayoutMP(spacing: CYSpacing.sm) { ForEach(0..<count, id: \.self) { chip($0) } }
    }
}

private struct FlowLayoutMP: Layout {
    var spacing: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width { x = 0; y += row + spacing; row = 0 }
            x += size.width + spacing; row = max(row, size.height); maxX = max(maxX, x - spacing)
        }
        return CGSize(width: maxX, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing; row = max(row, size.height)
        }
    }
}

/// wave2 cinema-ticket memorial poster (MP `subpackageJourney/utils/share-card.js` `cardLines` + `draw`, aligned with
/// `pages/play/utils/route-card.js`): dark theatre top with the gold route trail and the 3D medal (or the gold seal),
/// the ticket stub arc with the 城瘾 mark, a perforated split with notches, then badge (medal name or 已通关 / result),
/// title, the ending quote and the facts line, and the gold 城瘾 word. Only server facts; a missing line is not drawn.
/// Post 4:5, story 9:16. It is drawn at its final frame (the MP export is `t = 1`), so Reduce Motion needs nothing.
struct JourneyShareCard: View {
    let report: JourneyReport
    let topicName: String?
    let story: Bool
    var medalImage: UIImage? = nil

    var body: some View {
        let size = story ? CYCinemaTicket.storySize : CYCinemaTicket.postSize
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let artH = h * 0.48
            let lift = artH * 0.12
            let by = artH - lift
            let bs = w * 0.175
            ZStack(alignment: .top) {
                Canvas { ctx, canvas in Self.drawArt(ctx, w: canvas.width, h: canvas.height, medal: medalImage != nil) }
                if let medalImage {
                    let mr = min(w, h) * 0.175
                    Image(uiImage: medalImage).resizable().scaledToFill()
                        .frame(width: mr * 2, height: mr * 2).clipShape(Circle())
                        .position(x: w / 2, y: artH * 0.44)
                }
                RoundedRectangle(cornerRadius: bs * 0.27, style: .continuous).fill(Color.white)
                    .frame(width: bs, height: bs)
                    .overlay { MPAsset.BrandLogo.cyLogoMark.resizable().scaledToFit().frame(width: bs * 0.72, height: bs * 0.72) }
                    .shadow(color: .black.opacity(0.45), radius: 6, y: 5)
                    .position(x: w / 2, y: by)
                VStack(spacing: 0) {
                    if let badge = badgeText {
                        badge.font(CYCinemaTicket.font(.badge))
                            .foregroundStyle(CYCinemaTicket.gold).lineLimit(1)
                            .padding(.horizontal, w * 0.04).frame(height: w * 0.082)
                            .background(Capsule().fill(CYCinemaTicket.goldSoft))
                            .padding(.bottom, w * 0.045)
                    }
                    title.font(CYCinemaTicket.font(.title))
                        .foregroundStyle(CYCinemaTicket.text).multilineTextAlignment(.center).lineLimit(2)
                        .frame(maxWidth: w * 0.82)
                    if let quote = report.endingQuote.flatMap(PostGameRunReport.shareQuote) {
                        Text(verbatim: "“" + quote + "”").font(CYCinemaTicket.font(.quote))
                            .foregroundStyle(CYCinemaTicket.muted).lineLimit(1).truncationMode(.tail)
                            .frame(maxWidth: w * 0.8).padding(.top, w * 0.03)
                    }
                    if let meta = metaText {
                        meta.font(CYCinemaTicket.font(.meta))
                            .foregroundStyle(CYCinemaTicket.muted).lineLimit(1).minimumScaleFactor(0.7)
                            .padding(.top, w * 0.03)
                    }
                }
                .frame(width: w)
                .padding(.top, by + bs / 2 + w * 0.065)
                Text("mp.brand").font(CYCinemaTicket.font(.mark))
                    .foregroundStyle(CYCinemaTicket.gold)
                    .position(x: w / 2, y: h - w * 0.065)
            }
        }
        .aspectRatio(size.width / size.height, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(CYCinemaTicket.typeSize(story: story))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("journeySettle.card")
    }

    /// MP `cardLines.title`: topic name sliced to 24; no name → 本局.
    private var title: Text {
        guard let topicName, !topicName.isEmpty else { return Text("mp.settle.thisRun") }
        return Text(verbatim: String(topicName.prefix(24)))
    }

    /// MP `card.medal || card.kicker`: medal name (16) or 已通关 for a win, else the result word.
    private var badgeText: Text? {
        if let medal = report.medalName?.trimmingCharacters(in: .whitespacesAndNewlines), !medal.isEmpty {
            return Text(verbatim: String(medal.prefix(16)))
        }
        if report.result?.win == true { return G5J.text("g5j.ticket.cleared") }
        return report.result.map { Text($0.label) }
    }

    /// MP `cardLines.meta`: 节点 a/b · N 分 · 第 N 名 (rank only with its basis), joined by ` · `.
    private var metaText: Text? {
        var parts: [Text] = []
        if let nodes = report.nodesText { parts.append(G5J.text("g5j.ticket.nodes \(nodes)")) }
        if let score = report.score { parts.append(G5J.text("g5j.ticket.score \(score)")) }
        if let rank = report.rank, report.rankBasisCount != nil { parts.append(G5J.text("g5j.ticket.rank \(rank)")) }
        guard let first = parts.first else { return nil }
        return parts.dropFirst().reduce(first) { $0 + Text(verbatim: " · ") + $1 }
    }

    /// MP `draw` art layer at t = 1: theatre light, gold route trail, medal ring or gold seal, ticket stub arc,
    /// thin gold frame, perforated split and notches.
    static func drawArt(_ ctx: GraphicsContext, w: CGFloat, h: CGFloat, medal: Bool) {
        let cx = w / 2, artH = h * 0.48, pad = (w * 0.036).rounded()
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(CYCinemaTicket.page))
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: artH)),
                 with: .linearGradient(Gradient(colors: [CYCinemaTicket.topLight, CYCinemaTicket.page]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: artH)))
        var route = Path()
        route.move(to: CGPoint(x: w * 0.12, y: artH * 0.8))
        route.addCurve(to: CGPoint(x: w * 0.62, y: artH * 0.48), control1: CGPoint(x: w * 0.3, y: artH * 0.34), control2: CGPoint(x: w * 0.45, y: artH * 0.88))
        route.addCurve(to: CGPoint(x: w * 0.88, y: artH * 0.18), control1: CGPoint(x: w * 0.75, y: artH * 0.2), control2: CGPoint(x: w * 0.84, y: artH * 0.34))
        ctx.stroke(route, with: .color(CYCinemaTicket.route), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [2, 8]))
        for point in [CGPoint(x: w * 0.12, y: artH * 0.8), CGPoint(x: w * 0.88, y: artH * 0.18)] {
            ctx.fill(Path(ellipseIn: CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)), with: .color(CYCinemaTicket.text))
        }
        let sy = artH * 0.44
        func circle(_ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: cx - r, y: sy - r, width: r * 2, height: r * 2)) }
        if medal {
            let mr = min(w, h) * 0.175
            ctx.fill(circle(mr + 7), with: .color(CYCinemaTicket.goldSoft))
            ctx.stroke(circle(mr + 2), with: .color(CYCinemaTicket.goldLine), lineWidth: 1.5)
        } else {
            let r = min(w, h) * 0.13
            ctx.fill(circle(r + 8), with: .color(CYCinemaTicket.goldSoft))
            ctx.stroke(circle(r + 4), with: .color(CYCinemaTicket.goldLine), lineWidth: 1.5)
            ctx.fill(circle(r), with: .color(CYCinemaTicket.gold))
            ctx.stroke(circle(r * 0.78), with: .color(CYCinemaTicket.page), lineWidth: 1.5)
            var check = Path()
            check.move(to: CGPoint(x: cx - r * 0.34, y: sy))
            check.addLine(to: CGPoint(x: cx - r * 0.06, y: sy + r * 0.28))
            check.addLine(to: CGPoint(x: cx + r * 0.38, y: sy - r * 0.26))
            ctx.stroke(check, with: .color(CYCinemaTicket.page), style: StrokeStyle(lineWidth: r * 0.14, lineCap: .round, lineJoin: .round))
        }
        let lift = artH * 0.12, rx = w * 0.82, ry = lift / 0.22, ey = artH - lift + ry
        ctx.fill(Path(ellipseIn: CGRect(x: cx - rx, y: ey - ry, width: rx * 2, height: ry * 2)), with: .color(CYCinemaTicket.stub))
        ctx.fill(Path(CGRect(x: 0, y: ey, width: w, height: max(0, h - ey))), with: .color(CYCinemaTicket.stub))
        let line = GraphicsContext.Shading.color(CYCinemaTicket.goldLine)
        ctx.fill(Path(CGRect(x: pad, y: pad, width: w - pad * 2, height: 1)), with: line)
        ctx.fill(Path(CGRect(x: pad, y: h - pad, width: w - pad * 2, height: 1)), with: line)
        ctx.fill(Path(CGRect(x: pad, y: pad, width: 1, height: h - pad * 2)), with: line)
        ctx.fill(Path(CGRect(x: w - pad - 1, y: pad, width: 1, height: h - pad * 2)), with: line)
        let splitY = (artH + w * 0.01).rounded()
        var dx = pad + 18
        while dx < w - pad - 18 { ctx.fill(Path(CGRect(x: dx, y: splitY, width: 6, height: 1.5)), with: line); dx += 12 }
        for x in [pad, w - pad] {
            ctx.fill(Path(ellipseIn: CGRect(x: x - 9, y: splitY + 1 - 9, width: 18, height: 18)), with: .color(CYCinemaTicket.notch))
        }
    }
}

/// JREF-r11-1: Share signs the referral token only when tapped (MP subpackageJourney/pages/settle/index.js:264-279,
/// report/index.js:132-147, 点分享才签发), then opens the system share sheet with the landing link (`k=r&t=`), or the
/// public topic link when the issue fails.
@MainActor struct JourneyIssuedShareButton: View {
    let fallback: URL
    let issue: (@MainActor () async -> URL?)?
    let identifier: String
    var image: UIImage? = nil
    /// MP report / settle `onShareAppMessage` title: `topicName · ` + (通关 ? 我通关了，一起来玩 : 一起来玩).
    var title: String? = nil
    @State private var shared: JourneySharedLink?
    @State private var issuing = false

    var body: some View {
        Button {
            guard !issuing else { return }
            issuing = true
            Task { @MainActor in
                let issued = await issue?()
                issuing = false
                shared = JourneySharedLink(url: issued ?? fallback)
            }
        } label: {
            Text("mp.common.share").frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.primary))
        .disabled(issuing)
        .accessibilityIdentifier(identifier)
        .cySheet(item: $shared) { link in
            PlayerShareCardSheet(
                content: Self.card(title: title, url: link.url, cover: image),
                titleKey: "playerShare.recapEyebrow",
                saveKey: "playerShare.session.save",
                backKey: "action.done",
                showsCopy: true
            )
            .cySheet()
        }
    }

    /// Recap card for the issued link. MP `subpackageJourney/utils/share-card.js` and settle/report share.
    /// The QR is the issued `chein://` landing or the topic https link, never a WeChat code.
    static func card(title: String?, url: URL, cover: UIImage?) -> CYShareCardContent {
        let scan = PlayerShareScanLink.accepts(url) ? url : nil
        let heading = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return CYShareCardContent(
            kind: .medal,
            eyebrow: appLocalized("playerShare.recapEyebrow", locale: .current),
            title: heading.isEmpty ? appLocalized("mp.settle.thisRun", locale: .current) : heading,
            showsPlace: false,
            artSeed: url.absoluteString,
            artSymbol: "flag.checkered",
            brand: appLocalized("share.card.brand", locale: .current),
            mpRouteArt: cover == nil,
            coverImageData: cover.flatMap { $0.pngData() },
            scanURL: scan
        )
    }
}

/// MP journey-view `shareTitle` with the topic prefix (report / settle `onShareAppMessage`).
enum JourneyShareTitle {
    static func text(topicName: String?, win: Bool) -> String {
        let base = G1TJ.string(win ? "g1tj.report.shareWin" : "g1tj.report.sharePlay")
        guard let topicName, !topicName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return base }
        return topicName + " · " + base
    }
}

struct JourneySharedLink: Identifiable {
    let id = UUID()
    let url: URL
}

/// The system share sheet (`UIActivityViewController`).
struct JourneyActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
