import Foundation

public enum OrderLifecycleAction: String, CaseIterable, Equatable {
    case payment, cancel, refund
    /// Source registrationStatus==2 routes cancellation to cancel-refund, never cancel.
    public var sourcePath: String {
        switch self {
        case .payment: return "api/registration/pay/app"
        case .cancel: return "api/registration/cancel"
        case .refund: return "api/registration/cancel-refund"
        }
    }
}
public struct OrderLifecycleReview: Equatable, Identifiable {
    public let id: UUID
    public let accountID: Int
    public let scope: UUID
    public let detail: OrderLifecycleDetail
    public let action: OrderLifecycleAction
    public let expiresAt: Date
    /// Local deduplication token only. The cancellation contract has NO requestId field.
    public let localAttemptID: UUID
}
public struct OrderCancellationObservation: Decodable, Equatable {
    public let registrationId: Int?
    public let cancellationStatus: String?
    public let cashRefundStatus: String?
    public let pointsRefundStatus: String?
    /// Existing per-order counts. NULL means unconfirmed and is never read as zero returned.
    public let pointsUsed: Int?
    public let pointsReturned: Int?
    /// Server `cashRefundAmount` (yuan) of this cancel-refund. NULL (manual review, unconfirmed) stays nil and is never
    /// shown as a figure; an odd value is nil too and never fails the answer.
    public let cashRefundAmount: Decimal?
    /// Server `manualRefundCaseStatus` of the player's own case (`readPlayerManualRefundCase`), e.g. NO_REFUND. Nil when
    /// not sent or not text.
    public let manualRefundCaseStatus: String?
    /// No Boolean success aggregate. Three independent server dimensions stay independent.
    enum CodingKeys: String, CodingKey {
        case registrationId, cancellationStatus, cashRefundStatus, pointsRefundStatus, pointsUsed, pointsReturned, cashRefundAmount
        case manualRefundCaseStatus
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        registrationId = try c.decodeIfPresent(Int.self, forKey: .registrationId)
        cancellationStatus = try c.decodeIfPresent(String.self, forKey: .cancellationStatus)
        cashRefundStatus = try c.decodeIfPresent(String.self, forKey: .cashRefundStatus)
        pointsRefundStatus = try c.decodeIfPresent(String.self, forKey: .pointsRefundStatus)
        pointsUsed = try c.decodeIfPresent(Int.self, forKey: .pointsUsed)
        pointsReturned = try c.decodeIfPresent(Int.self, forKey: .pointsReturned)
        let cash: Decimal? = (try? c.decodeIfPresent(Decimal.self, forKey: .cashRefundAmount)) ?? nil
        cashRefundAmount = cash.flatMap { $0.isNaN || $0 < 0 ? nil : $0 }
        manualRefundCaseStatus = (try? c.decodeIfPresent(String.self, forKey: .manualRefundCaseStatus)) ?? nil
    }
}
/// MP utils/cancellation-feedback.js: with the server's cancellation facts present, the player reads the server's
/// own `msg` sentence; otherwise 取消请求已受理，请刷新订单查看结果. Raw status codes are never shown.
public enum OrderCancellationFeedback {
    public static let fallbackKey = "orderLifecycle.attempt.refreshHint"
    /// The server sentence to show, or nil for the fallback copy.
    public static func serverSentence(_ message: String?, observation: OrderCancellationObservation?) -> String? {
        guard let observation, observation.cancellationStatus?.isEmpty == false, observation.cashRefundStatus?.isEmpty == false else { return nil }
        let text = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }
}
public enum OrderPointsReturnObservation: String, Equatable {
    case notNeeded, returned, partial, unconfirmed
}
public extension OrderCancellationObservation {
    /// The status string and the counts must agree; a contradiction or unknown value stays
    /// unconfirmed so the UI never shows points as returned twice or offers another refund.
    var pointsReturn: OrderPointsReturnObservation {
        switch pointsRefundStatus {
        case "NOT_NEEDED":
            return pointsUsed.map { $0 == 0 } ?? true ? .notNeeded : .unconfirmed
        case "RETURNED":
            guard pointsUsed == pointsReturned, pointsUsed.map({ $0 > 0 }) ?? true else { return .unconfirmed }
            return .returned
        case "PARTIAL":
            if pointsUsed == nil && pointsReturned == nil { return .partial }
            guard let used = pointsUsed, let returned = pointsReturned, returned > 0, returned < used else { return .unconfirmed }
            return .partial
        default:
            return .unconfirmed
        }
    }
}
public enum OrderLifecycleAttemptState: Equatable {
    case submitted(localAttemptID: UUID)
    case outcomeUnknown(localAttemptID: UUID)
    case responseReceived(localAttemptID: UUID, observation: OrderCancellationObservation)
    case acknowledged(localAttemptID: UUID)
    case paymentObserved(localAttemptID: UUID, observation: OrderPaymentObservation)
}
public enum OrderLifecycleCoordinatorIssue: String, Equatable {
    case login, notConfigured, unavailable, malformed, network, accessDenied, failure
    case expiredReview, ineligible, alreadyAttempted, stale, dispatchDisabled, cancelled, reconsentRequired
    public init(_ error: Error) {
        if error is CancellationError { self = .cancelled }
        else if let error = error as? URLError { self = error.code == .cancelled ? .cancelled : .network }
        else if let error = error as? APIError {
            switch error {
            case .unauthorized: self = .login
            case .notConfigured: self = .notConfigured
            case .malformedResponse, .invalidRequest: self = .malformed
            default: self = .failure
            }
        } else if let error = error as? OrderLifecycleFailure {
            switch error {
            case .unavailable: self = .unavailable
            case .accessDenied: self = .accessDenied
            case .expiredReview: self = .expiredReview
            case .ineligible: self = .ineligible
            case .alreadyAttempted: self = .alreadyAttempted
            case .stale: self = .stale
            case .reconsentRequired: self = .reconsentRequired
            case .notDispatched: self = .dispatchDisabled
            case .response: self = .failure
            }
        } else { self = .failure }
    }
}
#if DEBUG
/// Offline fixture seam only. Production has no command protocol, adapter or transport.
@MainActor public protocol OrderLifecycleFixtureSimulating: AnyObject {
    func simulate(_ review: OrderLifecycleReview) async throws -> OrderCancellationObservation
}
#endif

/// Retain at session/root level, not inside a short-lived confirmation sheet. Dismissal
/// invalidates callbacks, but never erases an uncertain attempt or creates a retry key.
@MainActor public final class OrderLifecycleCoordinator {
    private let reader: any OrderLifecycleReading
    private let now: () -> Date
    private let production: () -> OrderLifecycleProductionDispatcher?
    public private(set) var isWaitingForPaymentProvider = false
    private var paymentDispatcher: OrderLifecycleProductionDispatcher?
    private var storedPaymentReturn: PaymentProviderReturnFlow?
    private var generation: UInt64 = 0
    private var visibleScope: UUID?
    private var loadedAt: Date?
    private var storedDetail: OrderLifecycleDetail?
    private var storedReview: OrderLifecycleReview?
    private var records: [AttemptKey: OrderLifecycleAttemptState] = [:]
    // Replay ownership survives reauthentication; only receipt visibility uses the UUID.
    private struct AttemptKey: Hashable {
        let accountID: Int
        let orderID: Int
        let replayContext: OrderLifecycleReplayContext?
    }
    private var recordScopes: [AttemptKey: UUID] = [:]
    // An unreadable journal keeps one stable unknown marker per order, never a fresh identity.
    private var unreadableJournalIDs: [AttemptKey: UUID] = [:]
    // Locks the server answered with a refusal whose read-back could not free them yet (QA-534).
    /// Orders whose request the server refused in this launch, with the detail the player had reviewed.
    private var refusedReviews: [AttemptKey: OrderLifecycleDetail] = [:]
    private var loading = false
    private var storedIssue: OrderLifecycleCoordinatorIssue?
    private var storedServerMessage: String?
    private var storedRefusal = false
    #if DEBUG
    private var fixtureSimulator: (any OrderLifecycleFixtureSimulating)?
    #endif
    public init(reader: any OrderLifecycleReading, now: @escaping () -> Date = Date.init,
                production: @escaping () -> OrderLifecycleProductionDispatcher? = { nil }) {
        self.reader = reader; self.now = now; self.production = production
    }
    #if DEBUG
    public convenience init(reader: any OrderLifecycleReading, fixtureSimulator: any OrderLifecycleFixtureSimulating, now: @escaping () -> Date = Date.init) {
        self.init(reader: reader, now: now)
        // A production reader can never accidentally acquire a DEBUG simulation path.
        if reader.isOfflineExample { self.fixtureSimulator = fixtureSimulator }
    }
    #endif
    public var scope: UUID { reader.scope }
    public var accountID: Int? { reader.accountID }
    public var isOfflineExample: Bool { reader.isOfflineExample }
    public var detail: OrderLifecycleDetail? { visibleScope == reader.scope ? storedDetail : nil }
    public var review: OrderLifecycleReview? { visibleScope == reader.scope ? storedReview : nil }
    public var issue: OrderLifecycleCoordinatorIssue? { visibleScope == reader.scope ? storedIssue : nil }
    public var serverMessage: String? { visibleScope == reader.scope ? storedServerMessage : nil }
    /// The server answered the last confirmed cancel or refund with a refusal (HTTP 200, another code), with or without
    /// a sentence. It says nothing about the lock: a refused refund stays locked. False when no answer came.
    public var wasRefusedByServer: Bool { visibleScope == reader.scope && storedRefusal }
    public var isLoading: Bool { visibleScope == reader.scope && loading }
    private func currentProduction() -> OrderLifecycleProductionDispatcher? {
        guard let dispatcher = production(), dispatcher.matchesReader(reader) else { return nil }
        return dispatcher
    }
    public var canDispatch: Bool { !reader.isOfflineExample && (review.map { currentProduction()?.canDispatch($0) == true } ?? false) }
    /// A reviewed writer is mounted and bound to this reader. It says nothing about any single action:
    /// each review is still checked by `canDispatch` before the confirm button is enabled.
    public var hasReviewedWriter: Bool { !reader.isOfflineExample && currentProduction() != nil }
    public var paymentReturn: PaymentProviderReturnFlow? { visibleScope == reader.scope ? storedPaymentReturn : nil }
    public var canSimulate: Bool {
        #if DEBUG
        return reader.isOfflineExample && fixtureSimulator != nil
        #else
        return false
        #endif
    }
    public func attempt(orderID: Int) -> OrderLifecycleAttemptState? {
        guard let accountID = reader.accountID else { return nil }
        let key = AttemptKey(accountID: accountID, orderID: orderID, replayContext: reader.replayContext)
        if let local = records[key] {
            guard recordScopes[key] == reader.scope else {
                // Keep the original no-repeat marker, never a prior session's receipt.
                switch local {
                case .submitted(let id), .outcomeUnknown(let id), .acknowledged(let id),
                     .responseReceived(let id, _), .paymentObserved(let id, _):
                    return .outcomeUnknown(localAttemptID: id)
                }
            }
            return local
        }
        do {
            if let pending = try currentProduction()?.pending(orderID: orderID) { return .outcomeUnknown(localAttemptID: pending.attemptID) }
        } catch {
            let id = unreadableJournalIDs[key] ?? UUID()
            unreadableJournalIDs[key] = id
            return .outcomeUnknown(localAttemptID: id)
        }
        return nil
    }
    public func isAttemptBlocking(_ action: OrderLifecycleAction, orderID: Int) -> Bool {
        if action == .refund, let accountID = reader.accountID,
           let state = records[AttemptKey(accountID: accountID, orderID: orderID, replayContext: reader.replayContext)],
           case .paymentObserved(_, .paid) = state {
            // Preserve the existing terminal-paid transition; an unavailable/stale factory
            // is never proof that a journal is empty or that an unknown attempt is resolved.
            guard let dispatcher = currentProduction(), dispatcher.isCurrent else { return true }
            do { return try dispatcher.pending(orderID: orderID) != nil } catch { return true }
        }
        return attempt(orderID: orderID) != nil
    }
    public func load(id: Int) async {
        guard !Task.isCancelled else { return }
        invalidateVisible()
        visibleScope = reader.scope
        guard reader.accountID != nil else { storedIssue = .login; return }
        guard reader.isConfigured else { storedIssue = .notConfigured; return }
        let stamp = generation, captured = reader.scope
        loading = true
        defer { if stamp == generation { loading = false } }
        do {
            let detail = try await reader.detail(id: id)
            guard stamp == generation, captured == reader.scope, !Task.isCancelled else { return }
            guard detail.id == id else { throw APIError.malformedResponse }
            storedDetail = detail; loadedAt = now()
            await releaseUntouchedLock(orderID: id)
        } catch {
            guard stamp == generation, captured == reader.scope, !Task.isCancelled else { return }
            storedIssue = OrderLifecycleCoordinatorIssue(error)
            if let failure = error as? OrderLifecycleFailure, case .response(_, let message) = failure { storedServerMessage = message }
        }
    }
    /// QA-534: an order this phone keeps locked from a refusal or an earlier launch is read once more by the
    /// dispatcher; it frees the lock only when that read shows nothing happened. A request of this launch that got
    /// no answer keeps its lock, and so does any failed read.
    private func releaseUntouchedLock(orderID: Int) async {
        guard let accountID = reader.accountID, let dispatcher = currentProduction(), dispatcher.isCurrent else { return }
        let key = AttemptKey(accountID: accountID, orderID: orderID, replayContext: reader.replayContext)
        let reviewed: OrderLifecycleDetail? = refusedReviews[key]
        let refused = reviewed != nil
        guard records[key] == nil || refused else { return }
        guard (try? dispatcher.pending(orderID: orderID)) != nil else { return }
        let freed = await dispatcher.releaseUntouched(orderID: orderID, refused: refused, reviewed: reviewed)
        guard freed else { return }
        records.removeValue(forKey: key); recordScopes.removeValue(forKey: key)
        unreadableJournalIDs.removeValue(forKey: key); refusedReviews.removeValue(forKey: key)
    }
    /// Reviews are local only. They are not a server cancellation/refund quote.
    public func prepare(_ action: OrderLifecycleAction, orderID: Int) {
        storedReview = nil; storedIssue = nil; storedServerMessage = nil; storedRefusal = false
        guard let accountID = reader.accountID else { storedIssue = .login; return }
        guard let detail, detail.id == orderID, let loadedAt, now().timeIntervalSince(loadedAt) >= 0,
              now().timeIntervalSince(loadedAt) < 60 else { storedIssue = .stale; return }
        guard !isAttemptBlocking(action, orderID: detail.id) else { storedIssue = .alreadyAttempted; return }
        guard Self.isReviewable(action, detail: detail) else { storedIssue = .ineligible; return }
        storedReview = OrderLifecycleReview(id: UUID(), accountID: accountID, scope: reader.scope, detail: detail,
            action: action, expiresAt: loadedAt.addingTimeInterval(60), localAttemptID: UUID())
    }
    /// FP-E4. After `.reconsentRequired`, an explicit user agreement records the signup consent for the
    /// current document and clears the issue. It never pays; the user starts a fresh payment review.
    public func agreeToSignupNotice(orderID: Int) async {
        guard storedIssue == .reconsentRequired, let dispatcher = currentProduction() else { return }
        prepare(.payment, orderID: orderID)
        guard let review = storedReview, dispatcher.canDispatch(review) else { if storedIssue == nil { storedIssue = .reconsentRequired }; return }
        let stamp = generation
        storedReview = nil
        do {
            try await dispatcher.recordSignupConsent(for: review, visible: { [weak self] in
                guard let self else { return false }
                return stamp == self.generation && review.scope == self.reader.scope && review.accountID == self.reader.accountID
            })
            if stamp == generation { storedIssue = nil }
        } catch {
            if stamp == generation { storedIssue = OrderLifecycleCoordinatorIssue(error) }
        }
    }
    /// fix/1128-cn-pay P1-4: the order-detail buttons. Payment is not a review-sheet action there: the order's Pay
    /// runs in its own pay step (`api/registration/pay/app` → WeChat SDK → one `api/registration/info` read), so a
    /// 审核支付 button would only end in `.dispatchDisabled`. The first entry is the pinned primary action.
    nonisolated public static func detailActions(detail: OrderLifecycleDetail) -> [OrderLifecycleAction] {
        OrderLifecycleAction.allCases.filter { $0 != .payment && isReviewable($0, detail: detail) }
    }
    nonisolated public static func isReviewable(_ action: OrderLifecycleAction, detail: OrderLifecycleDetail) -> Bool {
        // Unknown, closed or contradictory status never authorizes cancellation or payment.
        switch action {
        case .payment, .cancel:
            return detail.registrationStatus == 1 && detail.paymentStatus == 1 && detail.verificationStatus == 0 && detail.refundApplication == nil && detail.manualRefundCaseStatus?.isEmpty != false
        case .refund:
            return detail.registrationStatus == 2 && detail.paymentStatus == 2 && detail.verificationStatus == 0 && detail.refundable == true && detail.refundApplication == nil && detail.manualRefundCaseStatus?.isEmpty != false
        }
    }
    /// Explicit production injection is separate from the DEBUG offline simulator.
    /// Durable reservation and fresh source checks precede every ordinary HTTP mutation.
    public func confirm(reviewID: UUID) async {
        guard let review, review.id == reviewID, review.scope == reader.scope,
              review.accountID == reader.accountID, review.detail == detail else { storedIssue = .stale; return }
        guard now() < review.expiresAt else { storedReview = nil; storedIssue = .expiredReview; return }
        let key = AttemptKey(accountID: review.accountID, orderID: review.detail.id, replayContext: reader.replayContext)
        guard !isAttemptBlocking(review.action, orderID: review.detail.id) else { storedIssue = .alreadyAttempted; return }
        guard !Task.isCancelled else { storedIssue = .cancelled; return }
        if !reader.isOfflineExample, let dispatcher = currentProduction(), dispatcher.canDispatch(review) {
            let stamp = generation
            records[key] = .submitted(localAttemptID: review.localAttemptID)
            recordScopes[key] = review.scope
            storedReview = nil
            do {
                let result = try await dispatcher.dispatch(review, visible: { [weak self] in
                    guard let self else { return false }
                    return stamp == self.generation && review.scope == self.reader.scope && review.accountID == self.reader.accountID
                }, providerWillOpen: { [weak self] in self?.isWaitingForPaymentProvider = true })
                isWaitingForPaymentProvider = false
                guard !Task.isCancelled, stamp == generation, review.scope == reader.scope, review.accountID == reader.accountID else {
                    records[key] = .outcomeUnknown(localAttemptID: review.localAttemptID); return
                }
                switch result {
                case .cancellation(let response, let readback):
                    storedServerMessage = response.message
                    if let observation = response.observation { records[key] = .responseReceived(localAttemptID: review.localAttemptID, observation: observation) }
                    else { records[key] = .acknowledged(localAttemptID: review.localAttemptID) }
                    if let readback { storedDetail = readback; loadedAt = now() }
                case .payment(let flow):
                    // SDK success, cancellation and timeout all take the same server-only readback.
                    paymentDispatcher = dispatcher; storedPaymentReturn = flow
                    records[key] = .outcomeUnknown(localAttemptID: review.localAttemptID)
                }
            } catch {
                isWaitingForPaymentProvider = false
                // Preflight failures can be reviewed again only if no durable reservation exists.
                // After a reservation every failure is unknown and keeps the order locked.
                var refused = false
                if let failure = error as? OrderLifecycleFailure, case .response = failure { refused = true }
                do {
                    if let pending = try dispatcher.capturedReservation(for: review) {
                        records[key] = .outcomeUnknown(localAttemptID: pending.attemptID)
                        if refused { refusedReviews[key] = review.detail }
                    } else { records.removeValue(forKey: key); recordScopes.removeValue(forKey: key); refusedReviews.removeValue(forKey: key) }
                } catch { records[key] = .outcomeUnknown(localAttemptID: review.localAttemptID) }
                if stamp == generation {
                    storedIssue = OrderLifecycleCoordinatorIssue(error)
                    // Keep the server's own refusal sentence for the page, as `load` does.
                    if let failure = error as? OrderLifecycleFailure, case .response(_, let message) = failure { storedServerMessage = message }
                    if let failure = error as? OrderLifecycleFailure, case .response = failure { storedRefusal = true }
                }
            }
            return
        }
        #if DEBUG
        guard reader.isOfflineExample, let fixtureSimulator, review.action != .payment else { storedIssue = .dispatchDisabled; return }
        let stamp = generation
        records[key] = .submitted(localAttemptID: review.localAttemptID)
        recordScopes[key] = review.scope
        storedReview = nil
        do {
            let observation = try await fixtureSimulator.simulate(review)
            guard !Task.isCancelled, stamp == generation, review.scope == reader.scope, review.accountID == reader.accountID else {
                records[key] = .outcomeUnknown(localAttemptID: review.localAttemptID); return
            }
            if let returnedID = observation.registrationId, returnedID != review.detail.id { throw APIError.malformedResponse }
            records[key] = .responseReceived(localAttemptID: review.localAttemptID, observation: observation)
        } catch {
            // No error is proof that a mutation did not happen. Never silently retry.
            records[key] = .outcomeUnknown(localAttemptID: review.localAttemptID)
        }
        #else
        storedIssue = .dispatchDisabled
        #endif
    }
    public func dismissReview() { generation &+= 1; storedReview = nil }
    public func closePaymentReturn() {
        guard let flow = storedPaymentReturn else { return }
        guard visibleScope == reader.scope else { flow.leave(); storedPaymentReturn = nil; paymentDispatcher = nil; return }
        if flow.phase == .paid {
            do { try paymentDispatcher?.observePaid(flow) } catch { storedIssue = OrderLifecycleCoordinatorIssue(error) }
        }
        if let detail = flow.detail, detail.id == flow.registrationID, let accountID = reader.accountID {
            storedDetail = detail; loadedAt = now()
            if let state = records[AttemptKey(accountID: accountID, orderID: detail.id, replayContext: reader.replayContext)], case .outcomeUnknown(let attemptID) = state {
                records[AttemptKey(accountID: accountID, orderID: detail.id, replayContext: reader.replayContext)] = .paymentObserved(localAttemptID: attemptID,
                    observation: OrderPaymentObservation(payment: detail.paymentStatus, registration: detail.registrationStatus))
            }
        }
        flow.leave(); storedPaymentReturn = nil; paymentDispatcher = nil
    }
    public func becameInactive() { if !isWaitingForPaymentProvider { invalidateVisible() } }
    public func invalidateVisible() {
        isWaitingForPaymentProvider = false
        generation &+= 1
        storedPaymentReturn?.leave(); storedPaymentReturn = nil; paymentDispatcher = nil
        for (key, value) in records {
            if case .submitted(let id) = value { records[key] = .outcomeUnknown(localAttemptID: id) }
        }
        storedDetail = nil; storedReview = nil; storedIssue = nil; storedServerMessage = nil; storedRefusal = false; loadedAt = nil; visibleScope = nil; loading = false
    }
}
