import Foundation

/// Identity of an opened form read, separate from the current external session. This
/// changes only after open() has installed the new session and exact ticket scope.
public struct RegistrationWaitlistReadKey: Hashable {
    let identity: ProfileReadIdentity
    let scope: RegistrationWaitlistScope
}

public enum RegistrationUIParticipantsState: Equatable { case idle, loading, received, unavailable }
public enum RegistrationUIBlock: Equatable {
    case sessionChanged, quotingDisabled, creationDisabled, invalidForm, missingConsent
    case signupClosed, soldOut, quoteUnavailable, confirmationChanged, intentAlreadySubmitted, waitlistUnavailable
    case paymentRequired
    /// R7-PC-C2-1: MP baoming.js:1714-1719 — a family ticket without a picked 儿童年龄 does not submit (请选择儿童年龄).
    case childAgeRequired
    /// R11-PC-C-5: MP quote-view.js:79-84 / baoming.js:1425 — the quote lists channels without the app's; pay stays closed (支付通道未就绪).
    case paymentChannelUnavailable
}

/// Immutable review snapshot. This is local UI confirmation, not legal consent evidence.
public struct RegistrationUIConfirmation: Equatable {
    public let identity: ProfileReadIdentity
    public let selection: RegistrationQuoteRequest
    public let quote: RegistrationQuote
    public let draft: RegistrationUIFormDraft
}

/// Local destructive-action review, bound to the exact observed owner and queue entry.
public struct RegistrationUIWaitlistCancellation: Equatable {
    public let identity: ProfileReadIdentity
    public let status: RegistrationWaitlistStatus
}

/// Testable presentation controller. The host owns the coordinator and synchronizes its
/// account on every session epoch change. Keep that coordinator alive across dismissals.
/// No credential, production configuration, logging, persistence or payment SDK lives here.
@MainActor
public final class RegistrationUIFlow {
    public let activity: ActivityDetail
    public let coordinator: RegistrationCoordinator
    public let quoteEnabled: Bool
    public let creationPolicy: RegistrationUICreationPolicy
    public var onChange: (() -> Void)?
    public private(set) var draft = RegistrationUIFormDraft()
    public private(set) var participants: [ProfileParticipant] = []
    public private(set) var participantsState: RegistrationUIParticipantsState = .idle
    /// MP baoming.wxml:41-43 `participantState === 'staleError'`: a re-read failed while the rows already shown
    /// for this account stay usable; the sheet reads 参与人信息暂未更新 + 重试 above them.
    public private(set) var participantsStale = false
    public private(set) var selectedParticipantID: Int?
    public private(set) var selectedTicketID: Int?
    public private(set) var usePoints = false
    /// R7-PC-C2-1: the picked 儿童年龄 (MP baoming.wxml:155-161). Cleared on ticket change; a change re-quotes.
    public private(set) var childAge: Int?
    /// OWN-D-01.b: why the server quoted 0 for points after the toggle was on. Cleared by the next toggle or ticket change.
    public private(set) var pointsRefusal: RegistrationPointsRefusal?
    /// pq-social (MP baoming.wxml:287-323 优惠码): the code carried by the current selection. Set only while a code is
    /// being tried or after the server applied it; a refused code is dropped and the quote re-read without it.
    public private(set) var promoCode: String?
    /// Why the last 使用 did not apply a code. Cleared by typing, clearing, or a successful apply.
    public private(set) var promoIssue: RegistrationPromoCodeIssue?
    public private(set) var isApplyingPromoCode = false
    /// The viewer's point balance (`userInfo.point`). Nil when unknown, as in `baoming.js:1240`.
    public var availablePoints: (() -> Int?)?
    public private(set) var consented = false
    public private(set) var confirmation: RegistrationUIConfirmation?
    public private(set) var waitlistCancellation: RegistrationUIWaitlistCancellation?
    public private(set) var block: RegistrationUIBlock?
    public private(set) var isQuoting = false
    public private(set) var isSubmitting = false
    public private(set) var isReadingStatus = false
    public private(set) var waitlistStatus: RegistrationWaitlistStatus?
    public private(set) var isRecordingConsent = false
    public private(set) var isReadingWaitlist = false
    public private(set) var isMutatingWaitlist = false
    public private(set) var waitlistOutcomeUnknown = false
    /// The server's own sentence for the last refused join or cancel (nil: none, or not a short Chinese sentence).
    /// Cleared by the next join, cancel or opening of the form.
    public private(set) var waitlistRefusal: String?
    private var waitlistRefusalScope: RegistrationWaitlistScope?
    /// ui-3 12-26: the kept refusal, only while the sheet still shows the ticket it was for. The page draws this one.
    public var shownWaitlistRefusal: String? {
        guard let waitlistRefusal, waitlistRefusalScope == waitlistScope else { return nil }
        return waitlistRefusal
    }
    public private(set) var durableCreation: RegistrationDurableCreation = .none
    public private(set) var durableStatus: RegistrationStatusSnapshot?
    public private(set) var durableStatusFailed = false
    public private(set) var activeWaitlistOffer: RegistrationWaitlistOffer?
    private let waitlistService: (any RegistrationWaitlistServing)?
    private let now: () -> Date
    private var quoteReceivedAt: Date?
    public var currentQuoteReceivedAt: Date? { quoteReceivedAt }
    private var waitlistGeneration: UInt64 = 0
    private let participantReader: (any ProfileReading)?
    private let currentIdentity: () -> ProfileReadIdentity?
    private var participantProjectionIdentity: ProfileReadIdentity?
    private var participantSuppliedDraft = false
    public var participantsIdentity: ProfileReadIdentity? { participantReader?.identity }
    public var participantProjectionIsCurrent: Bool {
        guard let identity = participantProjectionIdentity else { return false }
        return identity == participantReader?.identity && participantIdentityMatchesOwner(identity)
    }
    private func participantIdentityMatchesOwner(_ identity: ProfileReadIdentity) -> Bool {
        guard hasCurrentSession, let owner = openedIdentity else { return false }
        // Participant approval/viewer revision is independent of the registration grant.
        return identity.accountID == owner.accountID && identity.epoch == owner.epoch
    }
    public func synchronizeParticipantIdentity() {
        guard participantProjectionIdentity != participantReader?.identity else { return }
        participantGeneration &+= 1
        if participantSuppliedDraft, !hasRetainedIntent, durableCreation == .none {
            draft = .init(); participantSuppliedDraft = false; invalidateConfirmation()
        }
        participantProjectionIdentity = nil; participants = []; selectedParticipantID = nil
        participantsState = .idle; participantsStale = false; changed()
    }
    private let onReadback: (RegistrationStatusSnapshot) -> Void
    private var openedIdentity: ProfileReadIdentity?
    private var generation: UInt64 = 0
    // Navigation evidence belongs to this opening, never a later reconstructed form.
    public private(set) var resultOrderVisitID = UUID()
    public func retireResultOrderNavigation() { resultOrderVisitID = UUID(); changed() }
    private var quoteGeneration: UInt64 = 0
    private var participantGeneration: UInt64 = 0
    private var manuallyEdited = false

    public init(activity: ActivityDetail, coordinator: RegistrationCoordinator,
                participantReader: (any ProfileReading)? = nil,
                currentIdentity: @escaping () -> ProfileReadIdentity?, quoteEnabled: Bool = false,
                creationPolicy: RegistrationUICreationPolicy = .disabled,
                waitlistService: (any RegistrationWaitlistServing)? = nil, now: @escaping () -> Date = Date.init,
                onReadback: @escaping (RegistrationStatusSnapshot) -> Void = { _ in }) {
        self.activity = activity; self.coordinator = coordinator
        self.waitlistService = waitlistService; self.now = now
        self.participantReader = participantReader; self.currentIdentity = currentIdentity
        self.quoteEnabled = quoteEnabled; self.creationPolicy = creationPolicy; self.onReadback = onReadback
    }
    public var identity: ProfileReadIdentity? { currentIdentity() }
    public var hasCurrentSession: Bool {
        guard let openedIdentity else { return false }
        return currentIdentity() == openedIdentity && coordinator.accountID == openedIdentity.accountID
    }
    public var hasRetainedIntent: Bool { hasCurrentSession && coordinator.retainedIntent != nil }
    public var retainedForAnotherActivity: Bool {
        hasRetainedIntent && coordinator.retainedIntent?.selection.ownerID != activity.summary.id
    }
    public var canEdit: Bool { hasCurrentSession && !hasRetainedIntent && !isSubmitting && !isMutatingWaitlist && !isRecordingConsent && durableCreation == .none }
    public var selectedTicket: ActivityTicket? { activity.tickets.first { $0.id == selectedTicketID } }
    public var quoteState: RegistrationQuoteState {
        hasCurrentSession && coordinator.selection == expectedSelection ? coordinator.quoteState : .idle
    }
    public var creationState: RegistrationCreationState { hasCurrentSession ? coordinator.creationState : .idle }
    /// R11-PC-C-2: MP quote-view.js CONFLICT_TEXT — 优惠已变化或与本单不一致… or 价格已更新，请重新确认.
    public var createConflictMessage: String? { hasCurrentSession ? coordinator.createConflictMessage : nil }
    public var readbackState: RegistrationReadbackState { hasCurrentSession ? coordinator.readbackState : .idle }
    /// QA-533 (d): the server's answer to a refused create of this event (the page filters the sentence).
    public var createRefusal: RegistrationCreateRefusal? {
        hasCurrentSession && !retainedForAnotherActivity ? coordinator.createRefusal : nil
    }
    public var canRecheckRefusedCreate: Bool { hasCurrentSession && !isReadingStatus && coordinator.canRecheckRefusedCreate }
    /// One read of the player's own orders after a refused create whose first read failed. Never a second create.
    public func recheckRefusedCreate() async {
        guard canRecheckRefusedCreate else { return }
        let stamp = generation, identity = openedIdentity
        isReadingStatus = true; changed()
        _ = await coordinator.recheckRefusedCreate()
        guard matches(stamp, identity) else { return }
        isReadingStatus = false
        if coordinator.retainedIntent == nil, case .received = coordinator.quoteState { quoteReceivedAt = now() }
        refreshCreationLock()
        changed()
        if case .responseReceived = creationState { await readKnownStatus() }
    }
    public var canReadStatus: Bool {
        guard hasCurrentSession, !isReadingStatus else { return false }
        if case .responseReceived = creationState { return true }
        return false
    }
    /// A current, scoped waitlist offer has a separate authoritative expiry. It must not
    /// be rejected by the ordinary ticket's sales window.
    public var signupClosed: Bool { selectedTicket?.registrationClosed(at: now()) == true && !hasActiveWaitlistOffer }
    public var confirmationBlock: RegistrationUIBlock? {
        if !hasCurrentSession { return .sessionChanged }
        if hasRetainedIntent || durableCreation != .none { return .intentAlreadySubmitted }
        if let state = waitlistStatus?.state, [.claimed, .converted].contains(state) { return .intentAlreadySubmitted }
        if !creationPolicy.permits(identity: openedIdentity, activityID: activity.summary.id, ticketID: selectedTicketID, now: now()) { return .creationDisabled }
        if signupClosed { return .signupClosed }
        if isRecordingConsent { return .missingConsent }
        if isReadingWaitlist || isMutatingWaitlist || waitlistOutcomeUnknown { return .waitlistUnavailable }
        if activeWaitlistOffer != nil && !hasActiveWaitlistOffer { return .soldOut }
        if selectedTicket?.isSoldOut == true && !hasActiveWaitlistOffer { return .soldOut }
        if case .approved = creationPolicy, quoteReceivedAt.map({ now().timeIntervalSince($0) >= 0 && now().timeIntervalSince($0) < 120 }) != true { return .quoteUnavailable }
        // Free path: consent first (missingConsent), then a fresh known-zero quote.
        if case .free = creationPolicy, consented {
            let age = quoteReceivedAt.map { now().timeIntervalSince($0) }
            let fresh = age.map { $0 >= 0 && $0 < 120 } == true
            if !fresh { return .quoteUnavailable }
            if case .received(let quote) = quoteState {
                guard let amount = quote.payAmount else { return .quoteUnavailable }
                // fix/1128-cn-pay P0-1: a paid quote confirms while the payment switch is on (MP baoming create → pay).
                if amount != .zero, !coordinator.acceptsPaidOrders { return .paymentRequired }
            } else {
                return .quoteUnavailable
            }
        }
        if case .received(let quote) = quoteState, quote.paymentChannelUnavailable { return .paymentChannelUnavailable }
        if draft.validation != nil { return .invalidForm }
        // MP baoming.js:1716 (`familyTicket.isFamily(selectedTicket) && childAge == null`).
        if selectedTicket?.childAgeRange != nil && childAge == nil { return .childAgeRequired }
        if !consented { return .missingConsent }
        if isQuoting || !coordinator.canConfirm { return .quoteUnavailable }
        return nil
    }

    /// Called when the sheet opens or the host's session identity changes. No requests.
    public func open() {
        resultOrderVisitID = UUID()
        generation &+= 1; quoteGeneration &+= 1; participantGeneration &+= 1
        clearForm()
        openedIdentity = currentIdentity()
        guard hasCurrentSession else { block = .sessionChanged; changed(); return }
        // QA-533 (c): this event's own record, or none; an unknown sign-up of another event no longer blocks this one.
        coordinator.focus(activityID: activity.summary.id)
        if let intent = coordinator.retainedIntent {
            selectedTicketID = intent.selection.ticketID; usePoints = intent.selection.usePoints; childAge = intent.selection.childAge
            promoCode = intent.selection.promoCode
        } else {
            selectedTicketID = activity.tickets.first?.id; usePoints = false
            applySelection()
        }
        refreshCreationLock()
        changed()
    }
    public func setName(_ value: String) {
        guard canEdit else { return }
        draft.realName = value; participantSuppliedDraft = false; manuallyEdited = true; invalidateConfirmation(); changed()
    }
    public func setPhone(_ value: String) {
        guard canEdit else { return }
        draft.phone = value; participantSuppliedDraft = false; manuallyEdited = true; invalidateConfirmation(); changed()
    }
    public func selectParticipant(id: Int) {
        guard canEdit, participantProjectionIsCurrent, let participant = participants.first(where: { $0.id == id }) else { return }
        applyParticipant(participant); manuallyEdited = true; invalidateConfirmation(); changed()
    }
    /// Only an acknowledged create receipt supplies the new ID. Re-read that owned row;
    /// stale accounts, cancellation and malformed/mismatched readbacks never select it.
    public func selectCreatedParticipant(_ receipt: ProfileParticipant, identity: ProfileReadIdentity) async {
        synchronizeParticipantIdentity()
        guard canEdit, participantIdentityMatchesOwner(identity), let participantReader,
              participantReader.identity == identity, receipt.id > 0 else { return }
        participantGeneration &+= 1
        let stamp = generation, participantStamp = participantGeneration, registrationIdentity = openedIdentity
        do {
            let row = try await participantReader.profileParticipant(id: receipt.id)
            guard matches(stamp, registrationIdentity), participantStamp == participantGeneration, canEdit, !Task.isCancelled,
                  participantReader.identity == identity, row.id == receipt.id,
                  row.fullName == receipt.fullName, row.mobilePhone == receipt.mobilePhone else { return }
            participantProjectionIdentity = identity
            participants.removeAll { $0.id == row.id }; participants.append(row); participantsState = .received
            applyParticipant(row); manuallyEdited = true; invalidateConfirmation(); changed()
        } catch { if matches(stamp, registrationIdentity), participantStamp == participantGeneration,
                     participantReader.identity == identity { participantsState = .unavailable; changed() } }
    }
    public func useManualEntry() {
        guard canEdit else { return }
        selectedParticipantID = nil; participantSuppliedDraft = false; manuallyEdited = true; invalidateConfirmation(); changed()
    }
    @discardableResult public func selectTicket(id: Int?) -> Bool {
        guard canEdit, (id == nil ? activity.tickets.isEmpty : activity.tickets.contains(where: { $0.id == id })) else { return false }
        guard selectedTicketID != id else { return false }
        selectedTicketID = id; childAge = nil; pointsRefusal = nil; resetWaitlist(); refreshCreationLock(); applySelection(); changed(); return true
    }
    @discardableResult public func setChildAge(_ value: Int?) -> Bool {
        guard canEdit, value != childAge else { return false }
        if let value {
            guard let range = activity.tickets.first(where: { $0.id == selectedTicketID })?.childAgeRange,
                  range.options.contains(value) else { return false }
        }
        childAge = value; applySelection(); changed(); return true
    }
    @discardableResult public func setUsePoints(_ value: Bool) -> Bool {
        guard canEdit, value != usePoints else { return false }
        usePoints = value; pointsRefusal = nil; applySelection(); changed(); return true
    }
    /// MP `applyPromoCode` (baoming.js:1198-1207 + refreshQuote 1323-1457): quote with the code; when the server does not
    /// apply it, keep the reason, drop the code and quote again without it, so the selection and quote always agree.
    public func applyPromoCode(_ raw: String) async {
        guard canEdit, !isApplyingPromoCode else { return }
        let code = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty else { promoIssue = .empty; changed(); return }
        guard code.count <= 32 else { promoIssue = .notApplied(nil); changed(); return }
        let stamp = generation
        promoIssue = nil; promoCode = code; isApplyingPromoCode = true; applySelection(); changed()
        await requestQuote()
        guard generation == stamp else { return }
        isApplyingPromoCode = false
        switch quoteState {
        case .received(let quote) where quote.promoCodeApplied:
            promoIssue = nil; changed()
        case .received(let quote):
            await dropPromoCode(.notApplied(quote.promoMessage))
        case .unavailable(.business(let failure)):
            await dropPromoCode(.notApplied(failure.message))
        case .unavailable:
            await dropPromoCode(.network)
        case .idle, .loading:
            changed()
        }
    }
    /// MP `clearPromoCode` (baoming.js:1209-1220): drop the code and quote again.
    public func clearPromoCode() async {
        guard canEdit, !isApplyingPromoCode, promoCode != nil || promoIssue != nil else { return }
        let hadCode = promoCode != nil
        promoCode = nil; promoIssue = nil
        if hadCode { applySelection(); changed(); await requestQuote() } else { changed() }
    }
    /// MP `onPromoCodeInput`: typing clears the last error.
    public func clearPromoIssue() {
        guard promoIssue != nil else { return }
        promoIssue = nil; changed()
    }
    private func dropPromoCode(_ issue: RegistrationPromoCodeIssue) async {
        promoCode = nil; promoIssue = issue; applySelection(); changed()
        await requestQuote()
        promoIssue = issue; changed()
    }
    public func setConsent(_ value: Bool) {
        guard canEdit, creationPolicy.permitsCreation else { return }
        consented = value; invalidateConfirmation(); changed()
    }
    public func loadParticipants() async {
        synchronizeParticipantIdentity()
        guard hasCurrentSession, !hasRetainedIntent, let participantReader,
              participantReader.isConfigured, let participantIdentity = participantReader.identity,
              participantIdentityMatchesOwner(participantIdentity) else { return }
        participantGeneration &+= 1
        let stamp = generation, participantStamp = participantGeneration
        let registrationIdentity = openedIdentity
        let hadRows = participantsState == .received && !participants.isEmpty
        participantsState = .loading; changed()
        do {
            let rows = try await participantReader.profileParticipants()
            guard matches(stamp, registrationIdentity), participantStamp == participantGeneration,
                  participantReader.identity == participantIdentity, !Task.isCancelled else { return }
            participantProjectionIdentity = participantIdentity
            participants = rows; participantsState = .received; participantsStale = false
            if canEdit, !manuallyEdited, selectedParticipantID == nil,
               draft.realName.isEmpty, draft.phone.isEmpty,
               let preferred = rows.first(where: \.isDefault) ?? rows.first {
                applyParticipant(preferred)
            }
        } catch {
            guard matches(stamp, registrationIdentity), participantStamp == participantGeneration,
                  participantReader.identity == participantIdentity, !Task.isCancelled else { return }
            if hadRows, participantProjectionIdentity == participantIdentity {
                participantsState = .received; participantsStale = true
            } else {
                participantProjectionIdentity = nil; participants = []; participantsState = .unavailable; participantsStale = false
            }
        }
        changed()
    }
    public func requestQuote() async {
        guard canEdit else { block = .sessionChanged; changed(); return }
        guard quoteEnabled else { block = .quotingDisabled; changed(); return }
        quoteGeneration &+= 1
        guard !waitlistOnly else { isQuoting = false; changed(); return }
        let stamp = generation, quoteStamp = quoteGeneration, identity = openedIdentity
        isQuoting = true; invalidateConfirmation(); changed()
        _ = await coordinator.requestQuote()
        guard matches(stamp, identity), quoteStamp == quoteGeneration else { return }
        isQuoting = false
        if case .received = coordinator.quoteState { quoteReceivedAt = now() }
        // OWN-D-01.b (`mp:pages/activity/baoming/baoming.js:1238-1243`): the toggle was on and the server quoted no
        // deduction. Turn it off, say the real reason, and quote again without points so the shown total matches.
        if usePoints, case .received(let quote) = coordinator.quoteState,
           let refusal = RegistrationPointsRefusal(usePoints: true, quote: quote, availablePoints: availablePoints?()) {
            usePoints = false; applySelection(); pointsRefusal = refusal; changed()
            await requestQuote()
            return
        }
        changed()
    }
    @discardableResult public func prepareConfirmation() -> Bool {
        if let reason = confirmationBlock { block = reason; changed(); return false }
        guard let identity = openedIdentity, let selection = coordinator.selection,
              selection == expectedSelection, case .received(let quote) = coordinator.quoteState else {
            block = .quoteUnavailable; changed(); return false
        }
        confirmation = .init(identity: identity, selection: selection, quote: quote, draft: draft)
        block = nil; changed(); return true
    }
    public func cancelConfirmation() { confirmation = nil; changed() }
    public func confirm() async {
        guard let review = confirmation else { block = .confirmationChanged; changed(); return }
        guard confirmationBlock == nil, review.identity == openedIdentity,
              review.selection == coordinator.selection, review.selection == expectedSelection,
              review.draft == draft, case .received(let quote) = coordinator.quoteState,
              review.quote == quote else {
            confirmation = nil; block = confirmationBlock ?? .confirmationChanged; changed(); return
        }
        // Final check repeats the compile-time creation gate immediately before dispatch.
        guard creationPolicy.permitsCreation else { block = .creationDisabled; changed(); return }
        let stamp = generation, identity = openedIdentity
        confirmation = nil; isSubmitting = true; changed()
        _ = await coordinator.confirm(review.draft.details(waitlistOffer: review.selection.waitlistOffer))
        guard matches(stamp, identity) else { return }
        isSubmitting = false
        // R11-PC-C-2: MP baoming.js:1492-1498 — after a quote-conflict 409 the coordinator has re-quoted.
        // Stamp the new quote and re-read the durable lock (cleared for this refusal) so confirm reopens.
        if coordinator.createConflictMessage != nil || (coordinator.createRefusal != nil && coordinator.retainedIntent == nil) {
            if case .received = coordinator.quoteState { quoteReceivedAt = now() } else { quoteReceivedAt = nil }
            refreshCreationLock()
        } else if coordinator.createRefusal != nil {
            // QA-533: the production journal may have freed or acknowledged its record after the receipt read.
            refreshCreationLock()
        }
        changed()
    }
    public func readKnownStatus() async {
        guard canReadStatus else { return }
        let stamp = generation, identity = openedIdentity
        isReadingStatus = true; changed()
        let action = await coordinator.readKnownStatus()
        guard matches(stamp, identity) else { return }
        isReadingStatus = false; changed()
        if action == .applied, case .received(let snapshot) = coordinator.readbackState { onReadback(snapshot) }
    }
    /// Dismissal invalidates callbacks and scrubs form fields. It never resets/recreates
    /// the host's retained intent, sends cancellation, or claims a dispatched write failed.
    public func leave() {
        resultOrderVisitID = UUID()
        if hasCurrentSession { coordinator.cancelPendingOperations() }
        generation &+= 1; quoteGeneration &+= 1; participantGeneration &+= 1
        clearForm(); openedIdentity = nil; changed()
    }
    private func refreshCreationLock() {
        durableStatus = nil; durableStatusFailed = false
        guard case .approved = creationPolicy, let service = waitlistService as? any RegistrationPendingServing, let scope = waitlistScope else { durableCreation = .none; return }
        do { durableCreation = try service.creationLock(scope) }
        catch { durableCreation = .pending(registrationID: nil) }
    }
    public func readDurableStatus() async {
        guard hasCurrentSession, !isReadingStatus, case .pending(let id) = durableCreation, id != nil,
              let scope = waitlistScope, let service = waitlistService as? any RegistrationPendingServing else { return }
        let stamp = generation, identity = openedIdentity
        durableStatus = nil; durableStatusFailed = false; resultOrderVisitID = UUID()
        isReadingStatus = true; changed()
        defer {
            if matches(stamp, identity), waitlistScope == scope { isReadingStatus = false; changed() }
        }
        do {
            let snapshot = try await service.readRetainedStatus(scope)
            guard matches(stamp, identity), waitlistScope == scope, !Task.isCancelled else { return }
            guard snapshot.registrationID == id else { throw APIError.malformedResponse }
            durableStatus = snapshot; onReadback(snapshot)
        } catch {
            guard matches(stamp, identity), waitlistScope == scope, !Task.isCancelled else { return }
            durableStatusFailed = true
        }
    }
    public var waitlistReadKey: RegistrationWaitlistReadKey? {
        guard hasCurrentSession, let openedIdentity, let scope = waitlistScope else { return nil }
        return .init(identity: openedIdentity, scope: scope)
    }
    /// QA-521: a full ticket without a held place in review is only good for its waitlist: no price, no sign-up.
    public var waitlistOnly: Bool { selectedTicket?.isSoldOut == true && !hasActiveWaitlistOffer }
    /// A full ticket stays pickable for its waitlist while its own window is open (mini-program `openTicketSheet`).
    public func canPick(_ ticket: ActivityTicket) -> Bool {
        !ticket.isSoldOut || (waitlistAvailable && !ticket.registrationClosed(at: now()))
    }
    public var waitlistAvailable: Bool { waitlistService != nil && selectedTicketID != nil }
    public var hasActiveWaitlistOffer: Bool {
        guard let activeWaitlistOffer, let waitlistStatus, let scope = waitlistScope else { return false }
        return waitlistStatus.offer(at: now()) == activeWaitlistOffer && waitlistStatus.matches(scope, accountID: openedIdentity?.accountID ?? 0)
    }
    public var canJoinWaitlist: Bool { canEdit && !isReadingWaitlist && !waitlistOutcomeUnknown && waitlistStatus?.canJoin == true && selectedTicket?.isSoldOut == true }
    public var canCancelWaitlist: Bool { canEdit && !isReadingWaitlist && !waitlistOutcomeUnknown && waitlistStatus?.canCancel == true }
    private var waitlistScope: RegistrationWaitlistScope? {
        guard let selectedTicketID else { return nil }
        return try? .init(activityID: activity.summary.id, ticketID: selectedTicketID)
    }
    /// A fresh authoritative read stays in the existing form; never auto-claims or pays.
    public func loadWaitlist() async {
        guard canEdit, !isReadingWaitlist, let scope = waitlistScope, let waitlistService else { return }
        waitlistGeneration &+= 1
        let stamp = generation, waitlistStamp = waitlistGeneration, identity = openedIdentity
        isReadingWaitlist = true; invalidateConfirmation(); changed()
        defer {
            // Cancellation may be ignored by the transport. Finish only this read's
            // presentation state, including canceled success, never a newer read's spinner.
            if matches(stamp, identity), waitlistStamp == waitlistGeneration, waitlistScope == scope {
                isReadingWaitlist = false; changed()
            }
        }
        do {
            let result = try await waitlistService.status(scope)
            guard matches(stamp, identity), waitlistStamp == waitlistGeneration, waitlistScope == scope, !Task.isCancelled else { return }
            guard result.matches(scope, accountID: identity?.accountID ?? 0) else { throw APIError.malformedResponse }
            waitlistStatus = result; waitlistOutcomeUnknown = false
            if let activeWaitlistOffer, result.offer(at: now()) != activeWaitlistOffer {
                self.activeWaitlistOffer = nil; consented = false; applySelection()
            }
        } catch {
            guard matches(stamp, identity), waitlistStamp == waitlistGeneration,
                  waitlistScope == scope, !Task.isCancelled else { return }
            waitlistStatus = nil; activeWaitlistOffer = nil; consented = false; applySelection()
            if error is RegistrationPendingFailure { waitlistOutcomeUnknown = true }
            block = .waitlistUnavailable
        }
    }
    public func recordSignupConsent() async {
        if case .free = creationPolicy {
            await recordFreeSignupConsent()
            return
        }
        guard canEdit, consented, case .approved = creationPolicy,
              let scope = waitlistScope, let service = waitlistService as? any RegistrationLegalServing else { return }
        let stamp = generation, identity = openedIdentity
        isRecordingConsent = true; invalidateConfirmation(); changed()
        do {
            try await service.agreeToSignupNotice(scope)
            guard matches(stamp, identity), waitlistScope == scope, !Task.isCancelled else { return }
            isRecordingConsent = false; changed()
            await requestQuote()
        } catch {
            guard matches(stamp, identity) else { return }
            isRecordingConsent = false; block = .missingConsent; changed()
        }
    }
    private func recordFreeSignupConsent() async {
        guard canEdit, consented else { return }
        let stamp = generation, identity = openedIdentity
        isRecordingConsent = true
        invalidateConfirmation()
        changed()
        let action = await coordinator.recordFreeSignupConsent()
        guard matches(stamp, identity) else { return }
        isRecordingConsent = false
        guard action == .applied else {
            block = .missingConsent
            changed()
            return
        }
        changed()
        await requestQuote()
    }
    public func joinWaitlist() async { guard canJoinWaitlist else { return }; await mutateWaitlist(join: true) }
    @discardableResult public func prepareWaitlistCancellation() -> Bool {
        guard canCancelWaitlist, let openedIdentity, let status = waitlistStatus,
              let scope = waitlistScope, status.matches(scope, accountID: openedIdentity.accountID),
              status.expiresAt.map({ $0 > now() }) ?? true else { return false }
        invalidateConfirmation()
        waitlistCancellation = .init(identity: openedIdentity, status: status)
        changed(); return true
    }
    public func dismissWaitlistCancellation() { waitlistCancellation = nil; changed() }
    /// Consume once, then read again before dispatch. A changed queue entry requires a new review.
    public func cancelWaitlist() async {
        let review = waitlistCancellation
        waitlistCancellation = nil; changed()
        guard let review, canCancelWaitlist, review.identity == openedIdentity,
              review.status == waitlistStatus, review.status.expiresAt.map({ $0 > now() }) ?? true,
              let scope = waitlistScope, let waitlistService, !Task.isCancelled else { return }
        let stamp = generation, identity = openedIdentity
        waitlistGeneration &+= 1
        let waitlistStamp = waitlistGeneration
        isReadingWaitlist = true; invalidateConfirmation(); changed()
        defer {
            if matches(stamp, identity), waitlistStamp == waitlistGeneration, waitlistScope == scope {
                isReadingWaitlist = false; changed()
            }
        }
        do {
            let latest = try await waitlistService.status(scope)
            guard matches(stamp, identity), waitlistStamp == waitlistGeneration,
                  waitlistScope == scope, !Task.isCancelled else { return }
            guard latest.matches(scope, accountID: review.identity.accountID) else { throw APIError.malformedResponse }
            isReadingWaitlist = false
            guard latest == review.status, latest.expiresAt.map({ $0 > now() }) ?? true else {
                waitlistStatus = latest; activeWaitlistOffer = nil; consented = false; applySelection()
                block = .confirmationChanged; changed(); return
            }
            guard canCancelWaitlist else { return }
            await mutateWaitlist(join: false)
        } catch {
            guard matches(stamp, identity), waitlistStamp == waitlistGeneration, waitlistScope == scope else { return }
            block = .waitlistUnavailable
        }
    }
    private func mutateWaitlist(join: Bool) async {
        guard let scope = waitlistScope, let waitlistService else { return }
        let stamp = generation, identity = openedIdentity
        isMutatingWaitlist = true; waitlistRefusal = nil; activeWaitlistOffer = nil; consented = false; applySelection(); changed()
        do {
            let result: RegistrationWaitlistStatus
            if join { result = try await waitlistService.join(scope) }
            else { result = try await waitlistService.cancel(scope) }
            guard matches(stamp, identity), waitlistScope == scope, !Task.isCancelled else { return }
            guard result.matches(scope, accountID: identity?.accountID ?? 0) else { throw APIError.malformedResponse }
            waitlistStatus = result; waitlistOutcomeUnknown = false
        } catch let failure as RegistrationResponseFailure {
            // The server answered with a refusal (code ≠ 200). `ClubWaitlistServiceImpl.join/cancel` run in one
            // transaction that rolls back on refusal, so nothing changed: not "unknown". Keep its sentence and
            // read the place again; that read, not this refusal, decides what the player can do next.
            guard matches(stamp, identity) else { return }
            waitlistStatus = nil; waitlistOutcomeUnknown = false
            waitlistRefusal = Self.waitlistRefusalSentence(failure.message)
            waitlistRefusalScope = scope
            isMutatingWaitlist = false; changed()
            await loadWaitlist()
            return
        } catch {
            guard matches(stamp, identity) else { return }
            waitlistStatus = nil; waitlistOutcomeUnknown = true; block = .waitlistUnavailable
        }
        guard matches(stamp, identity) else { return }
        isMutatingWaitlist = false; changed()
    }
    /// The server's reason for a waitlist refusal, for the Chinese page: a sentence with Chinese characters,
    /// at most 80, never a code or a raw error. Nil otherwise; the page then says its own line.
    nonisolated static func waitlistRefusalSentence(_ raw: String?) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, text.count <= 80 else { return nil }
        let low = text.lowercased()
        guard !low.contains("exception"), !low.contains("error") else { return nil }
        let han = text.unicodeScalars.contains { (0x3400...0x4DBF).contains($0.value) || (0x4E00...0x9FFF).contains($0.value) }
        return han ? text : nil
    }
    public func reviewWaitlistOffer() async {
        guard canEdit, !isReadingWaitlist else { return }
        let scope = waitlistScope, identity = openedIdentity, stamp = generation
        await loadWaitlist()
        guard matches(stamp, identity), waitlistScope == scope, canEdit, !waitlistOutcomeUnknown, let offer = waitlistStatus?.offer(at: now()) else { return }
        activeWaitlistOffer = offer; consented = false; applySelection(); changed()
        await requestQuote()
    }
    /// Local countdown expiry only removes capability; only the backend releases inventory.
    public func checkWaitlistDeadline() {
        if let deadline = waitlistCancellation?.status.expiresAt, deadline <= now() {
            waitlistCancellation = nil; changed()
        }
        if activeWaitlistOffer != nil && !hasActiveWaitlistOffer {
            activeWaitlistOffer = nil; consented = false; applySelection(); changed()
        }
    }
    private func resetWaitlist() {
        waitlistCancellation = nil
        waitlistGeneration &+= 1; waitlistStatus = nil; activeWaitlistOffer = nil; consented = false
        waitlistOutcomeUnknown = false; waitlistRefusal = nil; isReadingWaitlist = false; isMutatingWaitlist = false; isRecordingConsent = false
    }
    private var expectedSelection: RegistrationQuoteRequest? {
        try? RegistrationQuoteRequest(ownerID: activity.summary.id, ticketID: selectedTicketID, usePoints: usePoints, waitlistOffer: activeWaitlistOffer,
                                       childAge: childAge, promoCode: promoCode)
    }
    /// `baoming.js` turns the toggle off when the quote deducts nothing, and says why.
    private func applySelection() {
        quoteGeneration &+= 1; isQuoting = false; quoteReceivedAt = nil; invalidateConfirmation()
        if let selection = expectedSelection { _ = coordinator.select(selection) }
    }
    private func applyParticipant(_ participant: ProfileParticipant) {
        selectedParticipantID = participant.id; participantSuppliedDraft = true
        draft = .init(realName: participant.fullName, phone: participant.mobilePhone)
    }
    private func matches(_ stamp: UInt64, _ identity: ProfileReadIdentity?) -> Bool {
        generation == stamp && openedIdentity == identity && hasCurrentSession
    }
    private func invalidateConfirmation() { confirmation = nil; waitlistCancellation = nil; block = nil }
    private func clearForm() {
        resetWaitlist(); quoteReceivedAt = nil; durableCreation = .none; durableStatus = nil; durableStatusFailed = false
        draft = .init(); participantSuppliedDraft = false; participants = []; participantProjectionIdentity = nil; participantsState = .idle; participantsStale = false; selectedParticipantID = nil
        selectedTicketID = nil; usePoints = false; childAge = nil; pointsRefusal = nil; consented = false; confirmation = nil; block = nil
        promoCode = nil; promoIssue = nil; isApplyingPromoCode = false
        manuallyEdited = false; isQuoting = false; isSubmitting = false; isReadingStatus = false
    }
    private func changed() { onChange?() }
}


/// pq-social: why 使用 did not apply a 优惠码 (MP baoming.js:1202, 1391, 1425, 1453).
public enum RegistrationPromoCodeIssue: Equatable, Sendable {
    /// 「请输入优惠码」
    case empty
    /// The server's reason, or 「优惠码无效或已使用」 when it gave none.
    case notApplied(String?)
    /// 「网络异常，请重试」
    case network
}

/// OWN-D-01.b: the two reasons a points deduction is refused (`mp:pages/activity/baoming/baoming.js:1238-1243`).
/// The server quote is the only source; the client never computes a rate.
public enum RegistrationPointsRefusal: String, Equatable, Sendable {
    /// 「暂无可用积分」: the viewer has no points. An unknown balance reads as none, as `!(Number(point) > 0)` does.
    case noPoints
    /// 「该票不支持积分抵扣」: the viewer has points and the ticket refuses them.
    case ticketRefusesPoints
    public var localizationKey: String {
        switch self {
        case .noPoints: return "registration.form.points.noPoints"
        case .ticketRefusesPoints: return "registration.form.points.ticketRefuses"
        }
    }
    /// Nil when the toggle is off or the quote deducts something.
    public init?(usePoints: Bool, quote: RegistrationQuote, availablePoints: Int?) {
        guard usePoints, (quote.pointsDeductYuan ?? .zero) <= .zero else { return nil }
        self = (availablePoints ?? 0) > 0 ? .ticketRefusesPoints : .noPoints
    }
}
