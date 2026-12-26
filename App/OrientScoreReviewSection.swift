import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

private struct OrientScoreSessionKey: EnvironmentKey {
    static let defaultValue: AppSession? = nil
}

extension EnvironmentValues {
    /// Signed-in session for the orient score appeal / dispute form. Nil keeps the form hidden.
    var orientScoreSession: AppSession? {
        get { self[OrientScoreSessionKey.self] }
        set { self[OrientScoreSessionKey.self] = newValue }
    }
}

/// Seam for the orient score appeal/dispute submitter. Nil until the reports grant
/// includes `/api/orient/scoring/appeal` and `/api/orient/scoring/dispute`.
@MainActor enum OrientScoreReviewFactory {
    static var makeSubmitter: (OrientScoreReviewContext) -> (submitter: OrientScoreReviewModel.Submitter, makeKey: () -> String)? = { context in
        OrientScoreReviewProduction.make(context)
    }
}

@MainActor final class OrientScoreReviewEntrySelection: ObservableObject {
    @Published var entryID: Int?
    /// PLY-25-5: MP 申诉漏记任务 node id (only when no ledger row is chosen).
    @Published var nodeID: Int?
}

/// PLY-25-5: which MP review sheet is open (row appeal, 漏记任务 appeal, or dispute).
struct OrientScoreReviewSheetTarget: Identifiable, Equatable {
    let kind: OrientReviewSheetKind
    let entryID: Int?
    var id: String { "\(kind.rawValue)-\(entryID ?? 0)" }
}

/// Appeal / dispute form with an explicit confirm step. 申诉漏记任务 and 提出成绩争议 stay here.
/// A timeline row opens the same appeal sheet through `requestedEntry`. Sync and settle are not on this form.
@MainActor struct OrientScoreReviewSection: View {
    @StateObject private var model: OrientScoreReviewModel
    @StateObject private var selection: OrientScoreReviewEntrySelection
    private let entries: [OrientScoreTimelineRow]
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Environment(\.locale) private var locale
    private let canDispute: Bool
    /// 申诉漏记任务 and 提出成绩争议. The timeline button still opens the sheet when this is false.
    private let showsActions: Bool
    private var requestedEntry: Binding<Int?>
    /// pq-member: the host draws 申诉漏记任务 inside 计分时间线 and 提出成绩争议 inside 成绩争议 (MP card order) and asks
    /// this section to open the matching sheet; `reviewState` mirrors the write so the host can report it.
    private var requestedForm: Binding<OrientReviewSheetKind?>
    private var reviewState: Binding<OrientScoreReviewModel.State>
    private var reviewBusy: Binding<Bool>
    @State private var sheet: OrientScoreReviewSheetTarget?
    /// Filled by the sheet's 提交; validated into the confirm step once the sheet is gone.
    @State private var pendingReview: (kind: OrientScoreReviewModel.Kind, reason: String)?
    /// The text last handed to the confirm step, kept until it is sent: a second try starts from the same words.
    @State private var draft: (sheet: String, value: OrientScoreReviewDraft)?
    /// The run's stops for 申诉漏记任务.
    private let loadStops: () async -> [OrientScoreStop]?

    init(session: AppSession, score: OrientSessionScore, entries: [OrientScoreTimelineRow],
         showsActions: Bool = true, requestedEntry: Binding<Int?> = .constant(nil), reviewBusy: Binding<Bool> = .constant(false),
         requestedForm: Binding<OrientReviewSheetKind?> = .constant(nil),
         reviewState: Binding<OrientScoreReviewModel.State> = .constant(.idle)) {
        let selection = OrientScoreReviewEntrySelection()
        self.entries = entries
        self.showsActions = showsActions
        self.requestedEntry = requestedEntry
        self.requestedForm = requestedForm
        self.reviewState = reviewState
        self.reviewBusy = reviewBusy
        // PLY-25-5: status 1 or 2, a deadline, and no dispute still in status 0. Sync and settle stay off.
        canDispute = score.canDispute
        let scope = score.scope
        loadStops = { [weak session] in
            guard let session else { return nil }
            return await OrientScoreStops.read(session: session, topicID: scope.topicID, activityID: scope.activityID)
        }
        _selection = StateObject(wrappedValue: selection)
        let built = OrientScoreReviewFactory.makeSubmitter(OrientScoreReviewContext(
            session: session, score: score, entryID: { selection.entryID }, nodeID: { selection.nodeID }))
        _model = StateObject(wrappedValue: OrientScoreReviewModel(
            submitter: built?.submitter, makeKey: built?.makeKey ?? { UUID().uuidString }))
    }

    private var busy: Bool {
        switch model.state {
        case .submitting, .awaitingConfirmation: return true
        default: return false
        }
    }

    /// MP orient-score wxml: 申诉漏记任务 stays under the list. 申诉这一条 is the timeline row button,
    /// which sets `requestedEntry` and opens this same sheet (申诉这一条计分).
    var body: some View {
        // NAT-10 (native-r2): a list Section, not a card. The hidden host still owns the sheet.
        Group {
            if showsActions {
                Section {
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        Button { sheet = OrientScoreReviewSheetTarget(kind: .appeal, entryID: nil) } label: {
                            Text("orientScore.review.appealMissing").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                        }
                        .buttonStyle(.cy(.secondary))
                        .disabled(busy)
                        .accessibilityIdentifier("orientScore.review.missing")
                        if canDispute {
                            Button { sheet = OrientScoreReviewSheetTarget(kind: .dispute, entryID: nil) } label: {
                                Text("orientScore.review.disputeEntry").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                            }
                            .buttonStyle(.cy(.secondary))
                            .disabled(busy)
                            .accessibilityIdentifier("orientScore.review.dispute")
                        }
                        CYScreenOfflineWriteBanner(
                            routes: ["/api/orient/scoring/appeal", "/api/orient/scoring/dispute"],
                            session: offlineWriteSession.session
                        )
                        statusView
                    }
                }
            } else {
                Color.clear
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityHidden(true)
            }
        }
        .onAppear {
            publishBusy()
            openRequested(requestedEntry.wrappedValue)
        }
        .onChange(of: model.state) { _, now in
            if case .submitted = now { draft = nil }
            publishBusy()
        }
        .onChange(of: requestedEntry.wrappedValue) { _, id in openRequested(id) }
        .onChange(of: requestedForm.wrappedValue) { _, kind in openRequestedForm(kind) }
        .cySheet(item: $sheet, onDismiss: {
            guard let pending = pendingReview else { return }
            pendingReview = nil
            model.review(kind: pending.kind, reason: pending.reason)
        }) { target in
            OrientScoreAppealSheetView(kind: target.kind, entryID: target.entryID.map { String($0) }, isBusy: busy,
                draft: draft?.sheet == target.id ? draft?.value : nil, loadStops: loadStops,
                onSubmit: { node, reason in
                    draft = (target.id, OrientScoreReviewDraft(nodeID: node, reason: reason))
                    selection.entryID = target.kind == .appeal ? target.entryID : nil
                    selection.nodeID = target.kind == .appeal && target.entryID == nil ? node : nil
                    pendingReview = (target.kind == .dispute ? .dispute : .appeal, reason)
                    sheet = nil
                },
                onClose: { sheet = nil })
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .cySheet(isPresented: Binding(
            get: { if case .awaitingConfirmation = model.state { return true } else { return false } },
            set: { if !$0 { model.cancel() } })
        ) {
            MemberOrientScoreConfirmSheet {
                Task {
                    await SessionOfflineSyncModel.shared.performWriteOptIn(
                        environmentSession: offlineWriteSession.session,
                        routes: ["/api/orient/scoring/appeal", "/api/orient/scoring/dispute"]
                    ) {
                        await model.confirm()
                    }
                }
            }
        }
    }

    private func publishBusy() {
        reviewBusy.wrappedValue = busy
        reviewState.wrappedValue = model.state
    }

    /// 申诉漏记任务 (appeal, no entry) or 提出成绩争议 (dispute) tapped in the host's card.
    private func openRequestedForm(_ kind: OrientReviewSheetKind?) {
        guard let kind else { return }
        requestedForm.wrappedValue = nil
        guard !busy, kind != .dispute || canDispute else { return }
        sheet = OrientScoreReviewSheetTarget(kind: kind, entryID: nil)
    }

    /// Timeline row: open the appeal sheet for that entry. A pending appeal on the row does not open.
    private func openRequested(_ id: Int?) {
        guard let id else { return }
        requestedEntry.wrappedValue = nil
        guard !busy, entries.contains(where: { $0.entryID == id && !$0.appealPending }) else { return }
        sheet = OrientScoreReviewSheetTarget(kind: .appeal, entryID: id)
    }

    private var statusView: some View { OrientScoreReviewStatusLine(state: model.state) }
}

/// The appeal / dispute write status (submitting · submitted · failed · unavailable). Shared by the review section and
/// the orient-score page, which reports it under 成绩争议 when the buttons live in the MP cards (pq-member).
@MainActor struct OrientScoreReviewStatusLine: View {
    let state: OrientScoreReviewModel.State
    var body: some View {
        switch state {
        case .submitting:
            // PLY-25-9: the spinner names what it waits for.
            ProgressView { Text("orientScore.review.submittingLabel") }
                .accessibilityIdentifier("orientScore.review.submitting")
        case .submitted:
            Label("orientScore.review.submitted", systemImage: "checkmark.circle.fill")
                .foregroundStyle(CYColor.successText)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("orientScore.review.submitted")
        case .failed(let message):
            if message == OrientScoreReviewOutcome.unknownMark {
                Label("orientScore.review.unknown", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(CYColor.dangerText)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("orientScore.review.failed")
            } else {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(CYColor.dangerText)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("orientScore.review.failed")
            }
        case .unavailable:
            Label("orientScore.notice.notSent",
                  systemImage: "exclamationmark.circle")
                .foregroundStyle(CYColor.textSecondary)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("orientScore.review.unavailable")
        case .idle, .awaitingConfirmation:
            EmptyView()
        }
    }
}
