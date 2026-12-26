import SwiftUI

/// `PLY-25-2` / `25-3` / `25-4` / `25-5`: Orient score leaderboard sheet, per-row/missing-node appeal sheet,
/// and owner-gated sync/settle section.
public struct OrientScoreLeaderboardSheetView: View {
    public let rows: [OrientScoreLeaderboardItem]
    public let myRow: OrientScoreLeaderboardItem?
    public var onClose: () -> Void

    public init(
        rows: [OrientScoreLeaderboardItem],
        myRow: OrientScoreLeaderboardItem? = nil,
        onClose: @escaping () -> Void
    ) {
        self.rows = rows
        self.myRow = myRow
        self.onClose = onClose
    }

    // NAT-R11-2: plain navigation bar with a system close button (MP orient-score/index.wxml cy-sheet).
    public var body: some View {
        NavigationStack {
            boardContent
                .navigationTitle(Text("orientScore.board.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("action.close", action: onClose) }
                }
        }
        .presentationDetents([.large])
    }

    @ViewBuilder private var boardContent: some View {
            if rows.isEmpty {
                // k60 #180: the empty board carries its one action, 关闭 back to the score page (P41).
                ContentUnavailableView {
                    Label("orientScore.board.empty", systemImage: "list.number")
                } actions: {
                    CYStateActionButton(style: .primary, action: onClose) { Text("action.close") }
                        .accessibilityIdentifier("orientScore.board.empty.close")
                }
            } else {
                List {
                    if let myRow {
                        Section("orientScore.board.mineSection") {
                            rowView(myRow)
                        }
                    }
                    Section("orientScore.board.allSection") {
                        ForEach(rows) { row in
                            rowView(row)
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
    }

    private func rowView(_ row: OrientScoreLeaderboardItem) -> some View {
        HStack {
            Text("\(row.rank)")
                .cyText(.numericBody, monospacedDigit: true)
                .frame(minWidth: 32, alignment: .leading)
            (row.isMine ? Text("orientScore.board.mine") : Text("orientScore.board.player"))
                .cyText(.bodyMedium)
            Spacer()
            Text("\(row.scoreText) · \(row.elapsedText)")
                .cyText(.meta, monospacedDigit: true)
                .foregroundStyle(CYColor.textSecondary)
        }
    }
}

/// A stop of the run as 申诉漏记任务 lists it.
public struct OrientScoreStop: Identifiable, Equatable, Sendable {
    public let id: Int
    public let name: String

    public init(id: Int, name: String) {
        self.id = id
        self.name = name
    }
}

/// What the player wrote last and has not sent: the form opens with it again.
public struct OrientScoreReviewDraft: Equatable, Sendable {
    public let nodeID: Int?
    public let reason: String

    public init(nodeID: Int?, reason: String) {
        self.nodeID = nodeID
        self.reason = reason
    }
}

public struct OrientScoreAppealSheetView: View {
    public let kind: OrientReviewSheetKind
    public let entryID: String?
    public let isBusy: Bool
    public let errorMessage: String?
    /// Reads the run's stops for 申诉漏记任务. Nil or an empty answer shows the failure line with another try.
    public var loadStops: () async -> [OrientScoreStop]?
    public var onSubmit: (_ nodeID: Int?, _ reason: String) -> Void
    public var onClose: () -> Void

    @State private var stops: [OrientScoreStop]
    @State private var stopsFailed = false
    @State private var stopID: Int?
    @State private var reason: String

    public init(
        kind: OrientReviewSheetKind,
        entryID: String? = nil,
        isBusy: Bool = false,
        errorMessage: String? = nil,
        draft: OrientScoreReviewDraft? = nil,
        stops: [OrientScoreStop] = [],
        loadStops: @escaping () async -> [OrientScoreStop]? = { nil },
        onSubmit: @escaping (_ nodeID: Int?, _ reason: String) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.kind = kind
        self.entryID = entryID
        self.isBusy = isBusy
        self.errorMessage = errorMessage
        self.loadStops = loadStops
        _stops = State(initialValue: stops)
        _stopID = State(initialValue: draft?.nodeID)
        _reason = State(initialValue: draft?.reason ?? "")
        self.onSubmit = onSubmit
        self.onClose = onClose
    }

    // NAT-R11-2: plain navigation bar with a system close button (MP orient-score/index.wxml cy-sheet).
    public var body: some View {
        NavigationStack {
            appealForm
                .navigationTitle(kind == .appeal ? Text("orientScore.review.appeal") : Text("orientScore.review.dispute"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("action.close", action: onClose) }
                }
        }
        .task { if picksStop, stops.isEmpty { await readStops() } }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    /// 申诉漏记任务: no ledger row, so the player names the stop.
    private var picksStop: Bool { kind == .appeal && entryID == nil }

    private func readStops() async {
        stopsFailed = false
        let read = await loadStops() ?? []
        guard !Task.isCancelled else { return }
        stops = read
        stopsFailed = read.isEmpty
        if let chosen = stopID, !read.contains(where: { $0.id == chosen }) { stopID = nil }
    }

    @ViewBuilder private var stopRow: some View {
        if !stops.isEmpty {
            Picker("orientScore.appeal.missingNodeTitle", selection: $stopID) {
                Text("orientScore.appeal.missingNodePlaceholder").tag(Int?.none)
                ForEach(stops) { stop in
                    Text(verbatim: stop.name).tag(Int?.some(stop.id))
                }
            }
            .pickerStyle(.navigationLink)
            .accessibilityIdentifier("orientScore.appeal.stop")
        } else if stopsFailed {
            CYSectionFailure {
                Text("orientScore.appeal.stopsFailed")
            } actions: {
                Button { Task { await readStops() } } label: { Text("action.retry") }
            }
            .accessibilityIdentifier("orientScore.appeal.stopsFailed")
        } else {
            ProgressView { Text("orientScore.appeal.stopsLoading") }
                .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                .accessibilityIdentifier("orientScore.appeal.stopsLoading")
        }
    }

    /// Empty until a listed stop is chosen, which keeps 提交 off.
    private var chosenStopText: String {
        guard let stopID, stops.contains(where: { $0.id == stopID }) else { return "" }
        return String(stopID)
    }

    private var appealForm: some View {
            Form {
                if entryID != nil {
                    Section {
                        Text("orientScore.appeal.singleEntry")
                            .cyText(.bodyCompact)
                    }
                } else if picksStop {
                    Section { stopRow }
                }

                Section {
                    TextEditor(text: $reason)
                        .frame(minHeight: 120)
                        .onChange(of: reason) { _, newValue in
                            let clamped = OrientScoreReviewText.clamped(newValue)
                            if clamped != newValue { reason = clamped }
                        }
                } header: {
                    Text("orientScore.appeal.reasonTitle")
                } footer: {
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        HStack {
                            Spacer()
                            Text("\(reason.utf16.count)/\(OrientScoreReviewText.limit)").accessibilityLabel(Text("a11y.value.characters \(Int(reason.utf16.count)) \(Int(OrientScoreReviewText.limit))"))
                                .cyText(.meta, monospacedDigit: true)
                                .foregroundStyle(CYColor.textSecondary)
                        }
                        if let errorMessage, !errorMessage.isEmpty {
                            Text(errorMessage)
                                .cyText(.meta)
                                .foregroundStyle(CYColor.dangerText)
                        }
                    }
                }

                Section {
                    Button("common.submit") {
                        onSubmit(picksStop ? stopID : nil, reason.trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                    .buttonStyle(.cy(.primary))
                    .frame(maxWidth: .infinity)
                    .disabled(isBusy || !OrientAppealValidator.isValid(kind: kind, entryID: entryID, nodeIDText: chosenStopText, reason: reason))
                }
            }
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
    }
}

/// MP 结算结果 actions (`orient-score/index.wxml:39-41`, `index.js:268-283` confirm modal).
/// PLY-25-2: mounted by `OrientScoreSettlementActions`; no app-only gate (MP-first).
public struct OrientScoreSettlementGapSection: View {
    public let canSync: Bool
    public let canSettle: Bool
    public let pendingReviewCount: Int
    /// MP `busy || !!pending`.
    public let busy: Bool
    public var onSync: () -> Void = {}
    public var onSettle: () -> Void = {}

    @State private var confirmSync = false
    @State private var confirmSettle = false

    public init(
        canSync: Bool,
        canSettle: Bool,
        pendingReviewCount: Int = 0,
        busy: Bool = false,
        onSync: @escaping () -> Void = {},
        onSettle: @escaping () -> Void = {}
    ) {
        self.canSync = canSync
        self.canSettle = canSettle
        self.pendingReviewCount = pendingReviewCount
        self.busy = busy
        self.onSync = onSync
        self.onSettle = onSettle
    }

    public var body: some View {
        if canSync || canSettle || pendingReviewCount > 0 {
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                if canSync {
                    Button { confirmSync = true } label: {
                        Text("orientScore.syncTasks").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    }
                    .buttonStyle(.cy(.secondary))
                    .disabled(busy)
                    .accessibilityIdentifier("orientScore.sync")
                    .cyDialogSheet("orientScore.sync.confirmTitle", isPresented: $confirmSync, titleVisibility: .visible) {
                        Button("orientScore.write.confirm", action: onSync)
                        Button("common.cancel", role: .cancel) {}
                    } message: {
                        Text("orientScore.sync.confirmMessage")
                    }
                }
                if pendingReviewCount > 0 {
                    Text("orientScore.pendingReview \(pendingReviewCount)")
                        .cyText(.meta, monospacedDigit: true)
                        .foregroundStyle(CYColor.textSecondary)
                }
                if canSettle {
                    Button { confirmSettle = true } label: {
                        Text("orientScore.settleRun").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    }
                    .buttonStyle(.cy(.primary))
                    .disabled(busy)
                    .accessibilityIdentifier("orientScore.settle")
                    .cyDialogSheet("orientScore.settle.confirmTitle", isPresented: $confirmSettle, titleVisibility: .visible) {
                        Button("orientScore.write.confirm", action: onSettle)
                        Button("common.cancel", role: .cancel) {}
                    } message: {
                        Text("orientScore.settle.confirmMessage")
                    }
                }
            }
        }
    }
}
