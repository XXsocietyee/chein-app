import SwiftUI
import Observation

/// Presentation shared only by the participation and original-run journeys.
/// It carries no operation, authority or retained business state.
struct G01JourneyFormStyle: ViewModifier {
    @Environment(\.themeDomain) private var domain
    func body(content: Content) -> some View {
        content
            .cyText(.body)
            .tint(Theme.Color.accent(in: domain))
            .scrollContentBackground(.hidden)
            .background(Theme.Color.bgPage(in: domain))
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
    }
}

/// A non-interactive explanation; the original action stays at its call site.
struct G01JourneyNotice: View {
    let message: Text
    var symbol = "info.circle"
    var body: some View {
        Label { message.fixedSize(horizontal: false, vertical: true) } icon: {
            Image(systemName: symbol).accessibilityHidden(true)
        }
        .cyText(.bodyCompact)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Space.s1)
        .accessibilityElement(children: .combine)
    }
}

struct G01JourneyActionStyle: ViewModifier {
    var primary = false
    @ViewBuilder func body(content: Content) -> some View {
        if primary { content.buttonStyle(.cy(.primary, fullWidth: false)) }
        else { content.buttonStyle(.cy(.secondary, fullWidth: false)) }
    }
}

/// G11 (DESIGN-SYSTEM §2 "actions live in pop-ups"): an in-play confirm as a bottom sheet with its two buttons pinned
/// at the bottom, in place of a system action sheet. Inside theme play the sheet takes the look's pop-up surface.
/// Same title, message and button copy as the dialog it replaces. A swipe down closes it without confirming.
struct PlayConfirmSheet: ViewModifier {
    @Binding var isPresented: Bool
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    let confirmTitle: LocalizedStringKey
    let cancelTitle: LocalizedStringKey
    var isDestructive = true
    /// Prefix of the two button identifiers (`<identifier>.confirm` / `<identifier>.cancel`).
    let identifier: String
    let onConfirm: () -> Void
    var onCancel: () -> Void = {}

    func body(content: Content) -> some View {
        content.cySheet(isPresented: $isPresented) { sheet }
    }

    private var sheet: some View {
        CYSheet(title) {
            Text(message)
                .cyText(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                CYButton(confirmTitle, variant: isDestructive ? .destructive : .primary, action: confirm)
                    .accessibilityIdentifier(identifier + ".confirm")
                CYButton(cancelTitle, variant: .secondary, action: cancel)
                    .accessibilityIdentifier(identifier + ".cancel")
            }
        }
    }

    private func confirm() {
        isPresented = false
        onConfirm()
    }

    private func cancel() {
        isPresented = false
        onCancel()
    }
}

/// `PlayConfirmSheet` for copy that is already resolved (another string table, an interpolated name). The message is
/// optional. Button identifiers are `<identifier>.confirm` / `<identifier>.cancel`.
struct PlayResolvedConfirmSheet: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    var message: String? = nil
    let confirmTitle: String
    let cancelTitle: String
    var isDestructive = true
    let identifier: String
    let onConfirm: () -> Void

    func body(content: Content) -> some View {
        content.cySheet(isPresented: $isPresented) { sheet }
    }

    private var sheet: some View {
        CYSheet(verbatim: title) {
            if let message {
                Text(verbatim: message)
                    .cyText(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                CYButton(verbatim: confirmTitle, variant: isDestructive ? .destructive : .primary, action: confirm)
                    .accessibilityIdentifier(identifier + ".confirm")
                CYButton(verbatim: cancelTitle, variant: .secondary) { isPresented = false }
                    .accessibilityIdentifier(identifier + ".cancel")
            }
        }
    }

    private func confirm() {
        isPresented = false
        onConfirm()
    }
}

/// G11 §6.10 (refs-1201/edgeglow.jpg): the screen edge glows once when a station is completed during this visit.
/// The first read of a run only records its count, so opening a run that already has done stations stays quiet.
/// Decoration only; Reduce Motion turns it off inside `motionR2EdgeGlow`.
struct PlayArrivalEdgeGlow: ViewModifier {
    /// Stations done in the current read; nil while there is no read.
    let doneCount: Int?
    @State private var pulse = false

    func body(content: Content) -> some View {
        content
            .motionR2EdgeGlow(when: pulse)
            .onChange(of: doneCount) { old, new in
                guard let old, let new, new > old else { return }
                fire()
            }
    }

    private func fire() {
        pulse = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            pulse = false
        }
    }
}

struct PlayLoadIssue {
    let titleKey: String
    let detailKey: String
    let message: String?
    let retryable: Bool
    /// k60-states F24: signed out / session expired. The issue view offers the root 登录 action for it.
    let isUnauthorized: Bool
    init(_ error: Error) {
        let passClosed = (error as? PlayFailure)?.needsPass == true && !PlatformPassLaunch.enabled
        message = passClosed ? nil : (error as? PlayFailure)?.message
        isUnauthorized = error as? APIError == .unauthorized || (error as? PlayFailure)?.isUnauthorized == true
        if error as? APIError == .notConfigured {
            titleKey = "play.unconfigured"; detailKey = "play.unconfigured.detail"; retryable = false
        } else if error as? APIError == .unauthorized || (error as? PlayFailure)?.isUnauthorized == true {
            titleKey = "play.expired"; detailKey = "play.expired.detail"; retryable = false
        } else if passClosed {
            titleKey = "play.themeLocked"; detailKey = "play.themeLocked.detail"; retryable = false
        } else if (error as? PlayFailure)?.needsPass == true {
            titleKey = "play.passRequired"; detailKey = "play.passRequired.detail"; retryable = false
        } else if error as? APIError == .invalidRequest {
            titleKey = "play.missing"; detailKey = "play.missing.detail"; retryable = false
        } else {
            titleKey = "play.loadFailed"; detailKey = "play.loadFailed.detail"; retryable = true
        }
    }
}

struct PlayIssueView: View {
    @Environment(\.themeDomain) private var domain
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    let issue: PlayLoadIssue
    var retry: (() -> Void)? = nil
    var body: some View {
        // Native state (spec §3.5): one ContentUnavailableView with headline, detail and one retry. Same copy and identifiers.
        ContentUnavailableView {
            Label(LocalizedStringKey(issue.titleKey), systemImage: "exclamationmark.circle")
        } description: {
            if let message = issue.message, !message.isEmpty { Text(verbatim: message) }
            else { Text(LocalizedStringKey(issue.detailKey)) }
        } actions: { CYStateActions {
            if issue.isUnauthorized, let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                Button(action: signIn) { Text("mp.common.signIn") }
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("play.signIn")
            } else if issue.retryable, let retry {
                Button("play.retry", action: retry)
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("play.retry")
            }
        } }
        .frame(maxWidth: .infinity)
        .tint(Theme.Color.accent(in: domain))
    }
}

extension PlaySessionAvailability {
    var titleKey: String {
        switch self {
        case .registrationRequired: return "play.registrationRequired"
        case .empty: return "play.empty"
        case .completed: return "play.completed"
        case .unavailable: return "play.unavailable"
        case .unknown: return "play.unknown"
        case .active: return "play.active"
        }
    }
    var detailKey: String { titleKey + ".detail" }
}

extension PlayAnswerAvailability {
    var detailKey: String {
        switch self {
        case .text, .choice: return "play.answer.instructions"
        case .completed: return "play.node.completed"
        case .locked: return "play.node.locked"
        case .sessionUnavailable: return "play.unavailable.detail"
        case .arrivalRequired: return "play.answer.arrivalRequired"
        case .unsupported: return "play.answer.unsupported"
        case .advancedRequired: return "play.answer.advancedRequired"
        case .branchReadOnly: return "play.answer.branchReadOnly"
        case .missingQuestion: return "play.answer.missingQuestion"
        case .mediaUnavailable: return "play.answer.mediaUnavailable"
        }
    }
}

@Observable @MainActor
final class PlayViewModel {
    let reader: any PlayReading
    private(set) var snapshot: PlaySnapshot?
    private(set) var loadedIdentity: PlayReadIdentity?
    private(set) var isLoading = false
    private(set) var isSubmitting = false
    private(set) var issue: PlayLoadIssue?
    private(set) var actionIssue: PlayLoadIssue?
    private(set) var receipt: PlayAnswerReceipt?
    private(set) var needsProgressCheck = false
    private var generation: UInt64 = 0
    private var answerVisit: UUID?
    private var pendingAnswerReview: PlayAnswerReview?
    private var answerReviewConfirmed = false
    private var issueIdentity: PlayReadIdentity?
    private var receiptIdentity: PlayReadIdentity?
    private var receiptChoice: String?
    /// Only the choice paired with this exact current-session server receipt is displayed.
    func acceptedChoice(for nodeID: Int) -> String? {
        guard let receipt = visibleReceipt, receipt.nodeID == nodeID else { return nil }
        return receiptChoice
    }
    var visibleIssue: PlayLoadIssue? { issueIdentity != nil && issueIdentity == reader.identity ? issue : nil }
    var visibleReceipt: PlayAnswerReceipt? { receiptIdentity != nil && receiptIdentity == reader.identity ? receipt : nil }
    init(reader: any PlayReading) { self.reader = reader }
    var visibleSnapshot: PlaySnapshot? {
        loadedIdentity != nil && loadedIdentity == reader.identity ? snapshot : nil
    }
    func invalidate() {
        clearAnswerReview(); answerVisit = nil
        generation &+= 1; snapshot = nil; loadedIdentity = nil
        issue = nil; actionIssue = nil; receipt = nil; receiptChoice = nil; needsProgressCheck = false
        isLoading = false; isSubmitting = false
    }
    func load(keepingReceipt: Bool = false) async {
        guard !isSubmitting else { return }
        clearAnswerReview()
        generation &+= 1
        let request = generation, identity = reader.identity
        snapshot = nil; loadedIdentity = nil; issue = nil; isLoading = true
        if !keepingReceipt { receipt = nil; receiptChoice = nil; actionIssue = nil }
        defer { if generation == request { isLoading = false } }
        guard reader.isConfigured, identity != nil, reader.scope.isValid else { return }
        do {
            let result = try await reader.playSession()
            guard current(request, identity), result.scope == reader.scope else { return }
            snapshot = result; loadedIdentity = identity; actionIssue = nil
            needsProgressCheck = reader.supportsAnswerSubmission && !reader.canSubmitAnswer
        } catch is CancellationError {} catch {
            guard current(request, identity) else { return }
            issue = PlayLoadIssue(error); issueIdentity = identity
        }
    }
    func beginAnswerVisit() -> UUID {
        clearAnswerReview()
        let visit = UUID(); answerVisit = visit; return visit
    }
    func endAnswerVisit(_ visit: UUID?) {
        guard let visit, visit == answerVisit else { return }
        clearAnswerReview(); answerVisit = nil
    }
    func answerReviewGeneration(visit: UUID) -> UInt64? {
        guard answerVisit == visit, loadedIdentity != nil, loadedIdentity == reader.identity else { return nil }
        return generation
    }
    func prepareAnswerReview(nodeID: Int, answer: String, visit: UUID?) throws -> PlayAnswerReview {
        guard let visit, visit == answerVisit, pendingAnswerReview == nil,
              !isLoading, !isSubmitting, !needsProgressCheck, reader.supportsAnswerSubmission, reader.canSubmitAnswer,
              let identity = loadedIdentity, identity == reader.identity, let snapshot = visibleSnapshot,
              let node = snapshot.visibleNodes.first(where: { $0.id == nodeID }), let question = node.question else {
            throw APIError.invalidRequest
        }
        try snapshot.validateAnswer(nodeID: nodeID, answer: answer)
        let displayAnswer = node.validationMethod == 3 ? answer + ". " + (node.options?[answer] ?? "") : answer
        let review = PlayAnswerReview(id: UUID(), visit: visit, generation: generation, identity: identity,
            snapshot: snapshot, nodeID: nodeID, question: question, answer: answer, displayAnswer: displayAnswer)
        pendingAnswerReview = review; answerReviewConfirmed = false
        return review
    }
    func canConfirmAnswerReview(_ review: PlayAnswerReview) -> Bool {
        !answerReviewConfirmed && matchesAnswerReview(review)
    }
    /// Claim synchronously before closing the sheet or scheduling an asynchronous send.
    func confirmAnswerReview(_ review: PlayAnswerReview) -> Bool {
        guard canConfirmAnswerReview(review) else { return false }
        answerReviewConfirmed = true; return true
    }
    func cancelAnswerReview(_ review: PlayAnswerReview) {
        // Adaptive dismissal after a confirmed tap must not cancel that claimed send.
        guard pendingAnswerReview?.id == review.id, !answerReviewConfirmed else { return }
        clearAnswerReview()
    }
    private func matchesAnswerReview(_ review: PlayAnswerReview) -> Bool {
        guard let pending = pendingAnswerReview else { return false }
        return answerVisit == review.visit && pending == review && generation == review.generation &&
            pending.answer.utf8.elementsEqual(review.answer.utf8) &&
            pending.question.utf8.elementsEqual(review.question.utf8) &&
            pending.displayAnswer.utf8.elementsEqual(review.displayAnswer.utf8) &&
            loadedIdentity == review.identity && reader.identity == review.identity && visibleSnapshot == review.snapshot &&
            !isLoading && !isSubmitting && !needsProgressCheck && reader.supportsAnswerSubmission && reader.canSubmitAnswer
    }
    private func clearAnswerReview() { pendingAnswerReview = nil; answerReviewConfirmed = false }
    func submit(_ review: PlayAnswerReview) async {
        await dispatchAnswer(nodeID: review.nodeID, answer: review.answer, reviewed: review)
    }
    func submit(nodeID: Int, answer: String) async {
        await dispatchAnswer(nodeID: nodeID, answer: answer, reviewed: nil)
    }
    private func dispatchAnswer(nodeID: Int, answer: String, reviewed: PlayAnswerReview?) async {
        guard !isLoading, !isSubmitting, reader.canSubmitAnswer,
              let snapshot = visibleSnapshot else { return }
        if let reviewed {
            guard answerReviewConfirmed, matchesAnswerReview(reviewed) else { return }
        }
        do { try snapshot.validateAnswer(nodeID: nodeID, answer: answer) } catch { return }
        clearAnswerReview()
        generation &+= 1
        let request = generation, identity = loadedIdentity
        isSubmitting = true; receipt = nil; receiptChoice = nil; actionIssue = nil; needsProgressCheck = true
        defer { if generation == request { isSubmitting = false } }
        do {
            let result = try await reader.submitAnswer(nodeID: nodeID, answer: answer)
            guard current(request, identity) else { return }
            guard result.nodeID == nodeID else { throw APIError.malformedResponse }
            receipt = result; receiptIdentity = identity
            let node = snapshot.visibleNodes.first { $0.id == nodeID }
            receiptChoice = node?.validationMethod == 3 && node?.options?[answer] != nil ? answer : nil
            isSubmitting = false
            // Readback only; a successful answer never advances the UI speculatively.
            await load(keepingReceipt: true)
        } catch is CancellationError {
            if generation == request { isSubmitting = false }
        } catch {
            guard current(request, identity) else { return }
            actionIssue = PlayLoadIssue(error); isSubmitting = false
            // Preserve the server rejection; user may explicitly refresh. No auto-retry.
        }
    }
    private func current(_ request: UInt64, _ identity: PlayReadIdentity?) -> Bool {
        !Task.isCancelled && generation == request && identity != nil && reader.identity == identity
    }
}
