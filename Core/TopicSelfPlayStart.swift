import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Starting a self-play route without name and phone (owner 2026-12-22, US). The server decides who may start
// (`contactlessStart`); this file has the button rule, the request, the kept request id and the start itself.
// The sign-up with a form (`TopicSelfPlayFlow`) is not used here and does not change.

/// What a self-play route offers one person.
public enum TopicSelfPlayOffer: Equatable, Sendable {
    /// The page as it always was.
    case unchanged
    /// One tap creates the order and opens the route.
    case start
    /// The pass opens this route and is for sale to this person.
    case getPass
}

public enum TopicSelfPlayStartRule {
    /// Where a route may start without contact details. The pass and its line stay in the US.
    public static let startMarkets: Set<RegionalMarket> = [.unitedStates, .china]

    public static func starts(in market: RegionalMarket?) -> Bool { market.map(startMarkets.contains) ?? false }

    /// `market` is the person's market, nil while it is unknown. `passForSale` is the rule of `ApplePassSnapshot`.
    public static func offer(topic: TopicDetail, market: RegionalMarket?, merchant: Bool, signedIn: Bool,
                             passForSale: Bool, closed: Bool = false) -> TopicSelfPlayOffer {
        guard starts(in: market), !merchant, signedIn, !closed, topic.selfPlay == 1, topic.canOfferPurchase else { return .unchanged }
        if topic.contactlessStart { return .start }
        // A free route and a member who already holds the pass need no pass.
        guard market == .unitedStates, topic.platformPassIncluded, !topic.platformPassCovered, topic.selfPlayPrice != 0, passForSale else { return .unchanged }
        return .getPass
    }

    /// "Included in Chein Pass" stands where a price would. Guests see it too.
    public static func showsPassIncluded(topic: TopicDetail, market: RegionalMarket?, merchant: Bool) -> Bool {
        market == .unitedStates && !merchant && topic.selfPlay == 1 && !topic.isSignUp && topic.platformPassIncluded
            && topic.selfPlayPrice != 0
    }
}

public extension ApplePassSnapshot {
    /// The pass can lead somewhere for a member who has none: for sale by the rules of the pass, and not held.
    var forSaleToNewMember: Bool {
        guard onSale else { return false }
        if case .owned = phase { return false }
        return true
    }
}

/// `POST /api/registration/create` with `contactless: true`. It has no field for a name or a phone.
public struct TopicSelfPlayStartIntent: Encodable, Equatable, Sendable {
    public static let keys: Set<String> = ["ownerType", "ownerId", "isUsePoint", "payChannel", "requestId", "contactless"]
    public let topicID: Int
    public let requestID: String

    public init(topic: SelfPlayTopicID, requestID: String) throws {
        guard !requestID.isEmpty, requestID.utf16.count <= 64 else { throw APIError.invalidRequest }
        topicID = topic.rawValue
        self.requestID = requestID
    }

    private enum CodingKeys: String, CodingKey { case ownerType, ownerId, isUsePoint, payChannel, requestId, contactless }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(1, forKey: .ownerType)
        try c.encode(topicID, forKey: .ownerId)
        try c.encode(0, forKey: .isUsePoint)
        try c.encode("APP", forKey: .payChannel)
        try c.encode(requestID, forKey: .requestId)
        try c.encode(true, forKey: .contactless)
    }

    public static func accepts(_ body: Data) -> Bool {
        (try? JSONDecoder().decode([String: ProjectEditJSON].self, from: body)).map(validates) ?? false
    }

    /// The exact body above and nothing else, for the request check before sending.
    static func validates(_ body: [String: ProjectEditJSON]) -> Bool {
        guard Set(body.keys) == keys, body["contactless"] == .bool(true), body["ownerType"]?.integer == 1,
              body["isUsePoint"]?.integer == 0, body["payChannel"]?.text == "APP",
              let topic = body["ownerId"]?.integer.flatMap(SelfPlayTopicID.init(rawValue:)),
              let request = body["requestId"]?.text else { return false }
        return (try? TopicSelfPlayStartIntent(topic: topic, requestID: request)) != nil
    }
}

/// One start that has no confirmed end yet. No name, phone or token.
public struct TopicSelfPlayStartRecord: Codable, Equatable, Sendable {
    public let owner: String
    public let topicID: Int
    public let requestID: String

    public init(owner: String, topicID: Int, requestID: String) {
        self.owner = owner
        self.topicID = topicID
        self.requestID = requestID
    }
}

@MainActor public protocol TopicSelfPlayStartJournaling: AnyObject {
    func record(owner: String, topicID: Int) throws -> TopicSelfPlayStartRecord?
    /// Throws unless the record can be read back.
    func write(_ record: TopicSelfPlayStartRecord) throws
    /// Removes exactly this record.
    func clear(_ record: TopicSelfPlayStartRecord)
}

@MainActor public final class TopicSelfPlayStartDefaultsJournal: TopicSelfPlayStartJournaling {
    private let defaults: UserDefaults
    public init(defaults: UserDefaults) { self.defaults = defaults }

    private func key(_ owner: String, _ topicID: Int) -> String {
        "selfplay.start.v1." + Data("\(owner)|\(topicID)".utf8).base64EncodedString()
    }

    public func record(owner: String, topicID: Int) throws -> TopicSelfPlayStartRecord? {
        guard let raw = defaults.object(forKey: key(owner, topicID)) else { return nil }
        guard let data = raw as? Data, let value = try? JSONDecoder().decode(TopicSelfPlayStartRecord.self, from: data),
              value.owner == owner, value.topicID == topicID, !value.requestID.isEmpty else { throw APIError.malformedResponse }
        return value
    }

    public func write(_ record: TopicSelfPlayStartRecord) throws {
        let data = try JSONEncoder().encode(record), key = key(record.owner, record.topicID)
        defaults.set(data, forKey: key)
        guard defaults.data(forKey: key) == data else { throw APIError.malformedResponse }
    }

    public func clear(_ record: TopicSelfPlayStartRecord) {
        guard (try? self.record(owner: record.owner, topicID: record.topicID)) == record else { return }
        defaults.removeObject(forKey: key(record.owner, record.topicID))
    }
}

/// The server's answer to one contactless create.
public enum TopicSelfPlayStartAnswer: Equatable, Sendable {
    case created(registrationID: Int)
    /// 409 `SELF_PLAY_NOT_FREE`: no order was created.
    case notFree
    /// 403 `SELF_PLAY_CONTACTLESS_DISABLED`: no order was created.
    case disabled
    case signedOut
    /// Any other answer, or none. An order may exist, so the request id stays.
    case unknown

    static func parse(_ data: Data, status: Int) -> TopicSelfPlayStartAnswer {
        struct Envelope: Decodable {
            let code: Int?
            let errorCode: String?
            private enum CodingKeys: String, CodingKey { case code, errorCode }
            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                code = (try? c.decode(Int.self, forKey: .code)) ?? (try? c.decode(String.self, forKey: .code)).flatMap(Int.init)
                errorCode = try? c.decode(String.self, forKey: .errorCode)
            }
        }
        let envelope = try? JSONDecoder().decode(Envelope.self, from: data)
        switch envelope?.errorCode {
        case "SELF_PLAY_NOT_FREE": return .notFree
        case "SELF_PLAY_CONTACTLESS_DISABLED": return .disabled
        default: break
        }
        if status == 401 || envelope?.code == 401 { return .signedOut }
        guard (200..<300).contains(status),
              let created = try? JSONDecoder().decode(RegistrationCreateResponse.self, from: data).data,
              (created.payableAmount ?? 0) == 0 else { return .unknown }
        return .created(registrationID: created.registrationID)
    }
}

@MainActor public protocol TopicSelfPlayStartServing: AnyObject {
    /// Nil once the person, the role or the server changed.
    var owner: String? { get }
    func create(_ intent: TopicSelfPlayStartIntent) async -> TopicSelfPlayStartAnswer
    func order(registrationID: Int) async throws -> OrderLifecycleDetail
    func topic(id: Int) async throws -> TopicDetail
}

@MainActor public final class TopicSelfPlayStartClient: TopicSelfPlayStartServing {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    private let credentials: @MainActor () -> PublishingCredentials?

    public init(configuration: APIConfiguration, transport: any HTTPTransport,
                credentials: @escaping @MainActor () -> PublishingCredentials?) {
        self.configuration = configuration
        self.transport = transport
        self.credentials = credentials
    }

    public var owner: String? {
        guard let session = credentials()?.session, ["player", "club"].contains(session.role) else { return nil }
        return session.storageKey
    }

    public func create(_ intent: TopicSelfPlayStartIntent) async -> TopicSelfPlayStartAnswer {
        guard owner != nil, let token = credentials()?.token, let body = try? JSONEncoder().encode(intent),
              let request = try? OperationAdapterHTTP.json(configuration: configuration, path: "api/registration/create", body: body, token: token),
              let (data, status) = try? await transport.send(request) else { return .unknown }
        return TopicSelfPlayStartAnswer.parse(data, status: status)
    }

    public func order(registrationID: Int) async throws -> OrderLifecycleDetail {
        guard let token = credentials()?.token else { throw APIError.unauthorized }
        return try await OrderLifecycleService(configuration: configuration, transport: transport).detail(id: registrationID, token: token)
    }

    public func topic(id: Int) async throws -> TopicDetail {
        guard let token = credentials()?.token else { throw APIError.unauthorized }
        return try await TopicService(configuration: configuration, transport: transport).detail(id: id, token: token)
    }
}

public enum TopicSelfPlayStartResult: Equatable, Sendable {
    /// The order is usable. The id is missing when only the route says that the member is signed up.
    case opened(registrationID: Int?)
    /// The route is not free for this member any more: read it again.
    case notFree
    /// The server switch is off: the page as it was.
    case disabled
    case signedOut
    /// No confirmed order. A second tap sends the same request id.
    case failed
    /// Another start runs, or the person changed while this one ran. Nothing to show.
    case ignored
}

/// One tap, one order. The request id is written before the request and leaves only when the end is known.
@MainActor public final class TopicSelfPlayStarter {
    private let client: any TopicSelfPlayStartServing
    private let journal: any TopicSelfPlayStartJournaling
    private let gate: TopicSelfPlayOperationGate
    private let newID: @MainActor () -> String

    public init(client: any TopicSelfPlayStartServing, journal: any TopicSelfPlayStartJournaling,
                gate: TopicSelfPlayOperationGate, newID: @escaping @MainActor () -> String = { "app-" + UUID().uuidString }) {
        self.client = client
        self.journal = journal
        self.gate = gate
        self.newID = newID
    }

    public func start(topicID: Int) async -> TopicSelfPlayStartResult {
        guard AgeSessionGate.shared.enter(.eventRegistration) else { return .ignored }
        guard gate.acquire() else { return .ignored }
        defer { gate.release() }
        guard let owner = client.owner, let topic = SelfPlayTopicID(rawValue: topicID) else { return .failed }
        let kept: TopicSelfPlayStartRecord?
        do { kept = try journal.record(owner: owner, topicID: topicID) } catch { return .failed }
        guard let kept else { return await send(newRecord(owner, topicID), topic: topic, repeated: false) }
        return await send(kept, topic: topic, repeated: true)
    }

    /// A route read that already says "signed up" ends a start whose answer was lost.
    public func settle(topicID: Int, signedUp: Bool) {
        guard signedUp, let owner = client.owner, let record = try? journal.record(owner: owner, topicID: topicID) else { return }
        journal.clear(record)
    }

    private func newRecord(_ owner: String, _ topicID: Int) -> TopicSelfPlayStartRecord {
        TopicSelfPlayStartRecord(owner: owner, topicID: topicID, requestID: newID())
    }

    private func send(_ record: TopicSelfPlayStartRecord, topic: SelfPlayTopicID, repeated: Bool) async -> TopicSelfPlayStartResult {
        guard let intent = try? TopicSelfPlayStartIntent(topic: topic, requestID: record.requestID) else { return .failed }
        if !repeated {
            do { try journal.write(record) } catch { return .failed } // nothing is sent without the lock
        }
        let answer = await client.create(intent)
        guard client.owner == record.owner else { return .ignored } // the record stays for this member
        switch answer {
        case .created(let id):
            return repeated ? await checked(record, topic: topic, registrationID: id) : opened(record, id)
        case .notFree, .disabled:
            // This request made no order, but an earlier one with the same id may have.
            if repeated, let result = await signedUp(record) { return result }
            guard client.owner == record.owner else { return .ignored }
            journal.clear(record)
            return answer == .notFree ? .notFree : .disabled
        case .signedOut:
            return .signedOut
        case .unknown:
            if let result = await signedUp(record) { return result }
            return client.owner == record.owner ? .failed : .ignored
        }
    }

    private func opened(_ record: TopicSelfPlayStartRecord, _ id: Int?) -> TopicSelfPlayStartResult {
        journal.clear(record)
        return .opened(registrationID: id)
    }

    /// The read after a lost answer: the route itself says whether the member is signed up.
    private func signedUp(_ record: TopicSelfPlayStartRecord) async -> TopicSelfPlayStartResult? {
        guard let topic = try? await client.topic(id: record.topicID), client.owner == record.owner,
              topic.id == record.topicID, topic.isSignUp else { return nil }
        return opened(record, nil)
    }

    /// A kept id returns the order it made before. If that order was cancelled since, this tap is a new intent.
    private func checked(_ record: TopicSelfPlayStartRecord, topic: SelfPlayTopicID, registrationID: Int) async -> TopicSelfPlayStartResult {
        guard let order = try? await client.order(registrationID: registrationID) else {
            return client.owner == record.owner ? .failed : .ignored
        }
        guard client.owner == record.owner else { return .ignored }
        guard order.id == registrationID, order.ownerType == 1, order.ownerID == topic.rawValue else { return .failed }
        if [3, 4].contains(order.registrationStatus ?? 0) {
            journal.clear(record)
            return await send(newRecord(record.owner, record.topicID), topic: topic, repeated: false)
        }
        switch OrderPaymentObservation(payment: order.paymentStatus, registration: order.registrationStatus) {
        case .paid, .registrationAccepted: return opened(record, registrationID)
        case .failed, .pending, .unknown: return .failed
        }
    }
}
