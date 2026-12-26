import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Topic and activity IDs remain separate even when their integer values happen to match.
public enum ContextualReviewTarget: Hashable {
    case topic(Int), activity(Int)
    public var ownerType: Int { if case .topic = self { return 1 }; return 2 }
    public var ownerID: Int { switch self { case .topic(let id), .activity(let id): return id } }
}
public struct ContextualReviewDraft: Equatable {
    public var rating: Int
    public var contents: String
    /// PG-006: one submission intent for comment/add (`request_id`). The coordinator stamps it once per
    /// draft and reuses it when the same draft is sent again, so the server keeps a single row.
    public var requestID: String?
    /// fix-r9 R7-PC-B1-7 / R7-PC-C1-6 (thin App mount hook): uploaded review photo URLs (≤9). MP sends them as
    /// `img_arr: uploadImages.join(';')` (pages/topic/index/index.js:1256; scene-play-activity-detail/index.js:644).
    public var imageURLs: [String] = []
    public init(rating: Int = 0, contents: String = "", requestID: String? = nil) {
        self.rating = rating; self.contents = contents; self.requestID = requestID
    }
    /// R7-PC-C1-6: MP review textarea `maxlength="300"` (scene-play-activity-detail/index.wxml:138-139; topic/index.wxml:441-446).
    /// A JS string length, so UTF-16 units.
    public static let maximumContents = 300
    public var isValid: Bool { (1...5).contains(rating) && !contents.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && contents.utf16.count <= Self.maximumContents }
    public func fields(target: ContextualReviewTarget) throws -> [String: String] {
        guard isValid, target.ownerID > 0 else { throw APIError.invalidRequest }
        var fields = ["owner_type": String(target.ownerType), "owner_id": String(target.ownerID),
                      "rating": String(rating), "contents": contents.trimmingCharacters(in: .whitespacesAndNewlines), "reply_id": "0", "img_arr": imageURLs.prefix(9).joined(separator: ";")]
        if let requestID {
            guard Self.isValidRequestID(requestID) else { throw APIError.invalidRequest }
            fields["request_id"] = requestID
        }
        return fields
    }
    /// Mirrors the server's accepted shape: 16-64 ASCII letters, digits, `_` or `-`.
    public static func isValidRequestID(_ value: String) -> Bool {
        (16...64).contains(value.utf8.count) && value.utf8.allSatisfy {
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 95
        }
    }
    static func makeRequestID() -> String { requestID(for: UUID()) }
    /// The request id of one durable submission: its operation id without dashes, so the journal needs no new field.
    static func requestID(for operationID: UUID) -> String { operationID.uuidString.replacingOccurrences(of: "-", with: "").lowercased() }
    static func operationID(for requestID: String) -> UUID? {
        guard requestID.count == 32 else { return nil }
        var text = requestID
        for offset in [20, 16, 12, 8] { text.insert("-", at: text.index(text.startIndex, offsetBy: offset)) }
        return UUID(uuidString: text)
    }
}
public struct ContextualReviewSession: Equatable {
    public let identity: ProfileReadIdentity
    public let realm: String
    let token: String
    public private(set) var runtimeContext: RuntimeDependencyContext?
    public init(accountID: Int, epoch: UInt64, realm: String, token: String) throws {
        guard accountID > 0, !realm.isEmpty, AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        identity = .init(accountID: accountID, epoch: epoch); self.realm = realm; self.token = token
    }
    public init(context: RuntimeDependencyContext) throws {
        try self.init(accountID: context.session.accountID, epoch: context.session.epoch,
                      realm: context.baseURL.absoluteString, token: context.session.token)
        runtimeContext = context
    }
    var replayOwnerKey: String {
        let namespace = runtimeContext?.session.namespace ?? ""
        return "\(realm.utf8.count):\(realm)|\(namespace.utf8.count):\(namespace)|\(identity.accountID)"
    }

}
public enum ContextualReviewFailure: Error, Equatable {
    case notSent, rejected(Int), unknown
    /// A definitive refusal with the server's own sentence.
    case refused(Int, String)
    /// The server answered with this member's stored review of the target, but not the text just sent: for a resend
    /// under the same request_id, the first send had arrived.
    case storedDifferently
}
@MainActor public protocol ContextualReviewWriting {
    var isConfigured: Bool { get }
    var requiresDurableJournal: Bool { get }
    var session: ContextualReviewSession? { get }
    func submit(_ draft: ContextualReviewDraft, target: ContextualReviewTarget, session: ContextualReviewSession) async throws
    func submit(_ draft: ContextualReviewDraft, target: ContextualReviewTarget, session: ContextualReviewSession, authorization: ContextualOperationAuthorization) async throws
}
extension ContextualReviewWriting {
    public var requiresDurableJournal: Bool { false }
    public func submit(_ draft: ContextualReviewDraft, target: ContextualReviewTarget, session: ContextualReviewSession, authorization: ContextualOperationAuthorization) async throws {
        try await submit(draft, target: target, session: session)
    }
}
@MainActor public struct ContextualReviewHTTPWriter: ContextualReviewWriting {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    private let currentSession: () -> ContextualReviewSession?
    public let isConfigured: Bool
    public var session: ContextualReviewSession? { currentSession() }
    /// Explicit disabled default; an account or an API URL never grants review writes.
    public init(configuration: APIConfiguration, transport: any HTTPTransport, enabled: Bool = false,
                currentSession: @escaping () -> ContextualReviewSession?) {
        self.configuration = configuration; self.transport = transport; self.isConfigured = enabled; self.currentSession = currentSession
    }
    public func submit(_ draft: ContextualReviewDraft, target: ContextualReviewTarget, session: ContextualReviewSession) async throws {
        guard isConfigured, currentSession() == session, session.realm == configuration.baseURL.absoluteString, !Task.isCancelled else { throw ContextualReviewFailure.notSent }
        let request: URLRequest
        do { request = try AuthRequestBuilder.makeFormRequest(url: configuration.baseURL.appendingPathComponent("api/comment/add"), fields: draft.fields(target: target), token: session.token) }
        catch { throw ContextualReviewFailure.notSent }
        do {
            let (data, status) = try await transport.send(request)
            guard currentSession() == session, !Task.isCancelled else { throw ContextualReviewFailure.unknown }
            struct Envelope: Decodable { let code: Int }
            guard let result = try? JSONDecoder().decode(Envelope.self, from: data) else { throw ContextualReviewFailure.unknown }
            // Only a successfully delivered AjaxResult rejection is definitive. Proxy/timeouts
            // (including 408/499), contradictory non-2xx envelopes and server errors remain unknown.
            if (200..<300).contains(status), result.code != 200 { throw ContextualReviewFailure.rejected(result.code) }
            guard (200..<300).contains(status), result.code == 200 else { throw ContextualReviewFailure.unknown }
        } catch let error as ContextualReviewFailure { throw error }
        catch { throw ContextualReviewFailure.unknown }
    }
}
public enum ContextualReviewState: Equatable { case idle, submitting, acknowledged, notSent, rejected, unknown }
/// Retained by the session factory across sheet dismissals. Each draft carries one request_id (PG-006),
/// reused when the same draft is sent again; unknown outcomes stay locked by account+realm+target
/// and are never blindly retried. Only the person's own `resend` ends such a lock: it reuses the first
/// request_id (the server keeps one row per id), so it cannot post twice.
@MainActor public final class ContextualReviewCoordinator {
    public let target: ContextualReviewTarget
    public let writer: any ContextualReviewWriting
    private struct Key: Hashable { let owner: String }
    private var states: [Key: ContextualReviewState] = [:]
    private var requestIDs: [Key: (draft: ContextualReviewDraft, id: String)] = [:]
    /// The server's sentence of the last refusal, for the account it was said to.
    private var refusals: [Key: String] = [:]
    /// The last resend found the first review already stored with another text.
    private var kept: Set<Key> = []
    public var refusalMessage: String? { writer.session.flatMap { refusals[Key(owner: $0.replayOwnerKey)] } }
    public var keptEarlierReview: Bool { writer.session.map { kept.contains(Key(owner: $0.replayOwnerKey)) } ?? false }
    private let journal: (any OperationPendingJournal)?
    private var targetKey: String { "contextual-review|\(target.ownerType)|\(target.ownerID)" }
    public var state: ContextualReviewState {
        guard let session = writer.session else { return .idle }
        let key = Key(owner: session.replayOwnerKey)
        if states[key] == .submitting { return .submitting }
        do {
            if let record = try journal?.pending(ownerKey: session.replayOwnerKey, targetKey: targetKey) {
                return record.acknowledgedSteps > 0 ? .acknowledged : .unknown
            }
        } catch { return .unknown }
        return states[key] ?? .idle
    }
    public var canSubmit: Bool { writer.isConfigured && (!writer.requiresDurableJournal || journal != nil) && writer.session != nil && ![.submitting, .unknown, .acknowledged].contains(state) }
    /// An unconfirmed review can be sent again under its first request_id, also after a relaunch.
    public var canResend: Bool {
        guard writer.isConfigured, state == .unknown, let session = writer.session else { return false }
        return heldRequestID(session) != nil
    }
    private func heldRequestID(_ session: ContextualReviewSession) -> String? {
        if let journal {
            guard let record = try? journal.pending(ownerKey: session.replayOwnerKey, targetKey: targetKey),
                  record.acknowledgedSteps == 0 else { return nil }
            return ContextualReviewDraft.requestID(for: record.operationID)
        }
        return writer.requiresDurableJournal ? nil : requestIDs[Key(owner: session.replayOwnerKey)]?.id
    }
    public init(target: ContextualReviewTarget, writer: any ContextualReviewWriting, journal: (any OperationPendingJournal)? = nil) {
        self.target = target; self.writer = writer; self.journal = journal
    }
    public func submit(_ draft: ContextualReviewDraft, expected: ContextualReviewSession) async {
        guard canSubmit, draft.isValid, writer.session == expected else { return }
        let key = Key(owner: expected.replayOwnerKey)
        let stamped = stamp(draft, key: key)
        let operationID = stamped.requestID.flatMap { ContextualReviewDraft.operationID(for: $0) } ?? UUID()
        let record = OperationPendingRecord(operationID: operationID, ownerKey: expected.replayOwnerKey, targetKey: targetKey)
        do { try journal?.write(record) } catch { states[key] = .notSent; return }
        await dispatch(stamped, record: record, key: key, expected: expected, resending: false)
    }
    /// The person's own second send after an unconfirmed answer: same request_id, so the server answers with the
    /// review it already has or stores this one.
    public func resend(_ draft: ContextualReviewDraft, expected: ContextualReviewSession) async {
        guard canResend, draft.isValid, writer.session == expected, let id = heldRequestID(expected),
              let operationID = ContextualReviewDraft.operationID(for: id) else { return }
        let key = Key(owner: expected.replayOwnerKey)
        var stamped = draft; stamped.requestID = id
        let record = OperationPendingRecord(operationID: operationID, ownerKey: expected.replayOwnerKey, targetKey: targetKey)
        await dispatch(stamped, record: record, key: key, expected: expected, resending: true)
    }
    private func dispatch(_ stamped: ContextualReviewDraft, record held: OperationPendingRecord, key: Key,
                          expected: ContextualReviewSession, resending: Bool) async {
        var record = held
        states[key] = .submitting; refusals[key] = nil; kept.remove(key)
        do {
            let authorization = ContextualOperationAuthorization(command: .review(target, stamped), owner: expected.replayOwnerKey) {
                guard let journal = self.journal else { return false }
                return try journal.pending(ownerKey: record.ownerKey, targetKey: record.targetKey) == record
            }
            try await writer.submit(stamped, target: target, session: expected, authorization: authorization)
            states[key] = writer.session == expected && !Task.isCancelled ? .acknowledged : .unknown
        } catch let error as ContextualReviewFailure {
            switch error {
            // A resend that never left says nothing about the first send: its lock and request_id stay.
            case .notSent: states[key] = resending ? .unknown : .notSent
            case .rejected(let code):
                states[key] = resending && !Self.provesNotStored(code: code, message: nil) ? .unknown : .rejected
            case .refused(let code, let message):
                if resending, !Self.provesNotStored(code: code, message: message) { states[key] = .unknown }
                else { states[key] = .rejected; refusals[key] = message }
            case .storedDifferently:
                states[key] = resending ? .acknowledged : .unknown
                if resending { kept.insert(key) }
            case .unknown: states[key] = .unknown
            }
        } catch { states[key] = .unknown }
        do {
            if states[key] == .acknowledged { requestIDs[key] = nil; record.acknowledgedSteps = 1; try journal?.write(record) }
            else if states[key] == .notSent || states[key] == .rejected { try journal?.clear(record) }
        } catch { states[key] = .unknown }
    }
    /// Whether the answer to a resend also settles the first send. The server looks the id up before it checks the
    /// text, so its business refusal does; "still being submitted" (the first request is running), a sign-in or a rate
    /// refusal does not, and the id has to stay.
    static func provesNotStored(code: Int, message: String?) -> Bool {
        code == 500 && message?.contains("提交中") != true
    }
    /// Same rating and text under the same owner reuse the first request_id; an edited draft gets a new one.
    private func stamp(_ draft: ContextualReviewDraft, key: Key) -> ContextualReviewDraft {
        var plain = draft; plain.requestID = nil
        let id: String
        if let held = requestIDs[key], held.draft == plain { id = held.id }
        else { id = ContextualReviewDraft.makeRequestID(); requestIDs[key] = (draft: plain, id: id) }
        plain.requestID = id
        return plain
    }
}
@MainActor public final class ContextualReviewHost {
    private let writer: any ContextualReviewWriting
    private var owners: [ContextualReviewTarget: ContextualReviewCoordinator] = [:]
    private let journal: (any OperationPendingJournal)?
    public init(writer: any ContextualReviewWriting, journal: (any OperationPendingJournal)? = nil) { self.writer = writer; self.journal = journal }
    public func coordinator(_ target: ContextualReviewTarget) -> ContextualReviewCoordinator {
        if let owner = owners[target] { return owner }
        let owner = ContextualReviewCoordinator(target: target, writer: writer, journal: journal); owners[target] = owner; return owner
    }
}

// MARK: - General place (POI) reviews: FAIL-CLOSED CLIENT CONTRACT, NOT THE REAL LOOP (W14.5)
// No backend route exists for place reviews. Nothing below touches api/comment/add owner types
// or merchant-redemption review routes; the production writer/reader are disabled and no
// endpoint is wired. These types only define client semantics for a future approved contract.

/// Place identity, deliberately a distinct type from topic/activity targets and merchant row IDs.
public struct PlaceReviewTarget: Hashable {
    public let placeID: Int
    public init?(placeID: Int) { guard placeID > 0 else { return nil }; self.placeID = placeID }
}
public struct PlaceReviewDraft: Equatable {
    public var rating: Int
    public var contents: String
    public init(rating: Int = 0, contents: String = "") { self.rating = rating; self.contents = contents }
    public var trimmed: String { contents.trimmingCharacters(in: .whitespacesAndNewlines) }
    public var isValid: Bool { (1...5).contains(rating) && !trimmed.isEmpty && contents.utf16.count <= 500 }
}
/// Own-review status is separate from public visibility: pending/rejected own reviews are never public.
public enum PlaceReviewOwnStatus: Equatable { case pending, published, rejected }
public struct PlaceReviewItem: Equatable {
    public let id: Int
    public let rating: Int
    public let contents: String
    public let isPublic: Bool
    public let ownStatus: PlaceReviewOwnStatus?
    public init(id: Int, rating: Int, contents: String, isPublic: Bool, ownStatus: PlaceReviewOwnStatus?) {
        self.id = id; self.rating = rating; self.contents = contents; self.isPublic = isPublic; self.ownStatus = ownStatus
    }
}
public struct PlaceReviewPage: Equatable {
    public let page: Int
    public let items: [PlaceReviewItem]
    public let hasMore: Bool
    public let canWrite: Bool
    public init(page: Int, items: [PlaceReviewItem], hasMore: Bool, canWrite: Bool) {
        self.page = page; self.items = items; self.hasMore = hasMore; self.canWrite = canWrite
    }
}
public enum PlaceReviewFailure: Error, Equatable { case disabled, notSent, rejected, unknown, invalid }
public struct PlaceReviewReceipt: Equatable {
    public let reviewID: Int
    public let status: PlaceReviewOwnStatus
    public init(reviewID: Int, status: PlaceReviewOwnStatus) { self.reviewID = reviewID; self.status = status }
}
@MainActor public protocol PlaceReviewReading {
    var isConfigured: Bool { get }
    func page(_ target: PlaceReviewTarget, page: Int) async throws -> PlaceReviewPage
}
@MainActor public protocol PlaceReviewWriting {
    var isConfigured: Bool { get }
    /// `requestID` is a client idempotency key reused verbatim on any retry of the same draft.
    func submit(_ draft: PlaceReviewDraft, target: PlaceReviewTarget, requestID: String) async throws -> PlaceReviewReceipt
}
/// Production default: always disabled, no network.
@MainActor public struct DisabledPlaceReviewService: PlaceReviewReading, PlaceReviewWriting {
    public let isConfigured = false
    public init() {}
    public func page(_ target: PlaceReviewTarget, page: Int) async throws -> PlaceReviewPage { throw PlaceReviewFailure.disabled }
    public func submit(_ draft: PlaceReviewDraft, target: PlaceReviewTarget, requestID: String) async throws -> PlaceReviewReceipt { throw PlaceReviewFailure.disabled }
}
public enum PlaceReviewState: Equatable { case idle, submitting, ownPending, ownPublished, rejected, notSent, unknownLocked }

@MainActor public final class PlaceReviewCoordinator {
    public let target: PlaceReviewTarget
    private let reader: any PlaceReviewReading
    private let writer: any PlaceReviewWriting
    private let makeRequestID: () -> String
    public private(set) var state: PlaceReviewState = .idle
    public private(set) var items: [PlaceReviewItem] = []
    public private(set) var nextPage = 1
    public private(set) var hasMore = false
    public private(set) var canWrite = false
    public private(set) var loadFailed = false
    private var lockedRequestID: String?
    private var lockedDraft: PlaceReviewDraft?
    private var loading = false

    public init(target: PlaceReviewTarget, reader: any PlaceReviewReading, writer: any PlaceReviewWriting,
                makeRequestID: @escaping () -> String = { UUID().uuidString }) {
        self.target = target; self.reader = reader; self.writer = writer; self.makeRequestID = makeRequestID
    }
    /// Only publicly visible items; own pending/rejected reviews never appear as public.
    public var publicItems: [PlaceReviewItem] { items.filter(\.isPublic) }
    public var ownItem: PlaceReviewItem? { items.first { $0.ownStatus != nil } }
    public var canSubmit: Bool {
        reader.isConfigured && writer.isConfigured && canWrite && ownItem == nil
            && ![.submitting, .ownPending, .ownPublished, .unknownLocked].contains(state)
    }
    public func refresh() async { items = []; nextPage = 1; hasMore = false; await loadNext() }
    public func loadNext() async {
        guard reader.isConfigured, !loading, nextPage == 1 || hasMore else { return }
        loading = true; defer { loading = false }
        do {
            let result = try await reader.page(target, page: nextPage)
            guard result.page == nextPage else { loadFailed = true; return }
            let known = Set(items.map(\.id))
            items += result.items.filter { !known.contains($0.id) }
            hasMore = result.hasMore; canWrite = result.canWrite; nextPage += 1; loadFailed = false
            reconcileStateFromList()
        } catch { loadFailed = true }
    }
    private func reconcileStateFromList() {
        guard let own = ownItem?.ownStatus else { return }
        // An authoritative own item resolves an unknown lock (read-back), without re-posting.
        switch own {
        case .pending: state = .ownPending
        case .published: state = .ownPublished
        case .rejected: if state == .unknownLocked || state == .submitting { state = .rejected }
        }
        if own != .rejected { lockedRequestID = nil; lockedDraft = nil }
    }
    /// Unknown outcomes retry only the identical draft with the identical request ID.
    public func submit(_ draft: PlaceReviewDraft) async {
        guard draft.isValid, state != .submitting else { return }
        if state == .unknownLocked { guard draft == lockedDraft else { return } }
        else { guard canSubmit else { return } }
        let id = state == .unknownLocked ? (lockedRequestID ?? makeRequestID()) : makeRequestID()
        lockedRequestID = id; lockedDraft = draft; state = .submitting
        do {
            let receipt = try await writer.submit(PlaceReviewDraft(rating: draft.rating, contents: draft.trimmed), target: target, requestID: id)
            state = receipt.status == .published ? .ownPublished : (receipt.status == .pending ? .ownPending : .rejected)
            if state != .rejected { lockedRequestID = nil; lockedDraft = nil }
        } catch let error as PlaceReviewFailure {
            switch error {
            case .notSent, .disabled, .invalid: state = .notSent; lockedRequestID = nil; lockedDraft = nil
            case .rejected: state = .rejected; lockedRequestID = nil; lockedDraft = nil
            case .unknown: state = .unknownLocked
            }
        } catch { state = .unknownLocked }
    }
    /// Returning to the list: re-read from page 1; own status is taken from the server, not guessed.
    public func returnToList() async { await refresh() }
}
