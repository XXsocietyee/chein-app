import SwiftUI

@MainActor struct ApprovedTopicReviewObservationSection: View {
    @ObservedObject var model: ApprovedTopicReviewReadModel
    let original: ApprovedTopicReviewJournal.Snapshot
    @Environment(\.locale) private var locale
    var body: some View {
        Section {
            Text(String(localized: LocalizedStringResource("topicReview.currentTitle", defaultValue: "Current review task", locale: locale))).cyText(.cardTitle)
            Text(String(localized: LocalizedStringResource("topicReview.currentNotice", defaultValue: "This is the task state read from the server, separate from the status saved when you submitted. Even an approved task still needs independent release preparation and permission checks.", locale: locale))).cyText(.bodyCompact)
                .accessibilityIdentifier("topicReview.current.notice")
            switch model.flow.observation {
            case .notRequested: EmptyView()
            case .loading: CYSkeleton(variant: .row, label: "cy.state.loading")
            case .unauthorized:
                CYSignInRequiredState(identifier: "topicReview.current.unauthorized", title: Text("topicReview.unauthorized"))
            case .failed:
                CYSectionFailure {
                    Text(String(localized: LocalizedStringResource("topicReview.currentFailed", defaultValue: "We couldn't check the review status. Your request hasn't changed. Try again later, or close and reopen this.", locale: locale)))
                } actions: {
                    Button("common.retry") { model.observe(original) }
                        .disabled(!model.flow.canObserve)
                        .accessibilityIdentifier("topicReview.current.retry")
                }
                .accessibilityIdentifier("topicReview.current.failed")
            case .ready(let value):
                field(String(localized: LocalizedStringResource("topicReview.currentTask", defaultValue: "Observed task ID", locale: locale)), String(value.auditTaskID), "task")
                field(String(localized: LocalizedStringResource("topicReview.currentVersion", defaultValue: "Current review version", locale: locale)), String(value.observedTaskVersion), "version")
                field(String(localized: LocalizedStringResource("topicReview.currentState", defaultValue: "Current status", locale: locale)), status(value.status), "state")
                field(String(localized: LocalizedStringResource("topicReview.currentHash", defaultValue: "Observed snapshot hash", locale: locale)), value.observedSnapshotHash, "hash")
                Text(value.matchesSubmittedCapture
                    ? String(localized: LocalizedStringResource("topicReview.currentMatches", defaultValue: "The content under review matches what you submitted.", locale: locale))
                    : String(localized: LocalizedStringResource("topicReview.currentDifferent", defaultValue: "This request now refers to a different version. Your original request hasn't changed.", locale: locale)))
                    .accessibilityIdentifier("topicReview.current.captureMatch")
            }
            Button(String(localized: LocalizedStringResource("topicReview.currentRead", defaultValue: "Check current review task", locale: locale))) { model.observe(original) }
                .buttonStyle(.borderless).disabled(!model.flow.canObserve).accessibilityIdentifier("topicReview.current.read")
            if !model.flow.canObserve {
                Text(String(localized: LocalizedStringResource("topicReview.currentUnavailable", defaultValue: "Current-task checking is not configured or this saved request is not available for checking.", locale: locale))).cyText(.bodyCompact)
                    .accessibilityIdentifier("topicReview.current.unavailable")
            }
        }
    }
    private func field(_ label: String, _ value: String, _ suffix: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s2) {
            Text(verbatim: label).cyText(.meta).foregroundStyle(.secondary)
            Text(verbatim: value).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("topicReview.current." + suffix)
        }.p04FactRow()
    }
    private func status(_ value: ApprovedTopicReviewObservation.Status) -> String {
        switch value {
        case .pending: return String(localized: LocalizedStringResource("topicReview.pending", defaultValue: "Pending review", locale: locale))
        case .approved: return String(localized: LocalizedStringResource("topicReview.currentApproved", defaultValue: "Review task approved", locale: locale))
        case .rejected: return String(localized: LocalizedStringResource("topicReview.currentRejected", defaultValue: "Review task rejected", locale: locale))
        case .escalated: return String(localized: LocalizedStringResource("topicReview.escalated", defaultValue: "Escalated review", locale: locale))
        case .cancelled: return String(localized: LocalizedStringResource("topicReview.currentCancelled", defaultValue: "Review task canceled", locale: locale))
        }
    }
}
