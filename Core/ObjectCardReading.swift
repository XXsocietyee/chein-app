import Foundation

public struct ObjectCardService {
    public static let pageSize = 40
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration; self.transport = transport
    }
    /// One page of a category, newest first: 40 cards a page, page 1 is the newest.
    /// Owner is derived exclusively from JWT, never a caller-supplied user ID.
    public func list(category: ObjectCardCategory, page: Int = 1, token: String) async throws -> ObjectCardCollection {
        guard AuthRequestBuilder.isValidToken(token), page > 0 else { throw APIError.invalidRequest }
        var request = try AuthRequestBuilder.makeFormRequest(
            url: configuration.baseURL.appendingPathComponent("api/object-card/list"),
            fields: [:], token: token, includesBody: false)
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        guard let encodedCategory = category.rawValue.addingPercentEncoding(withAllowedCharacters: allowed) else { throw APIError.invalidRequest }
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpShouldHandleCookies = false
        request.httpBody = Data("pageNum=\(page)&pageSize=\(Self.pageSize)&category=\(encodedCategory)".utf8)
        try Task.checkCancellation()
        let (data, status) = try await transport.send(request)
        try Task.checkCancellation()
        if status == 401 { throw APIError.unauthorized }
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        let envelope: Envelope
        do { envelope = try JSONDecoder().decode(Envelope.self, from: data) }
        catch { throw APIError.malformedResponse }
        if envelope.code == 401 { throw APIError.unauthorized }
        guard envelope.code == 200 else { throw APIError.businessCode(envelope.code) }
        guard let listed = envelope.listed else { throw APIError.malformedResponse }
        switch listed.total {
        case .known(let total):
            return try ObjectCardCollection(cards: listed.cards, total: total)
        case .unknown:
            // A withheld total is not an empty album and is not zero.
            throw ObjectCardTotalUnknown(cards: listed.cards)
        }
    }
    private struct Envelope: Decodable {
        let code: Int
        let listed: ObjectCardListedData?
        enum CodingKeys: String, CodingKey { case code, data }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            if let value = try? c.decode(Int.self, forKey: .code) { code = value }
            else if let value = Int(try c.decode(String.self, forKey: .code)) { code = value }
            else { throw APIError.malformedResponse }
            listed = code == 200 ? try c.decode(ObjectCardListedData.self, forKey: .data) : nil
        }
    }
}
public struct ObjectCardSession: Equatable {
    public let accountID: Int
    public let epoch: UInt64
    fileprivate let token: String
    public init(accountID: Int, epoch: UInt64, token: String) throws {
        guard accountID > 0, AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        self.accountID = accountID; self.epoch = epoch; self.token = token
    }
}
@MainActor public protocol ObjectCardReading: AnyObject {
    var scope: UUID { get }
    var isConfigured: Bool { get }
    var isAuthenticated: Bool { get }
    func list(category: ObjectCardCategory) async throws -> ObjectCardCollection
    /// `page` 1 is `list(category:)`.
    func list(category: ObjectCardCategory, page: Int) async throws -> ObjectCardCollection
}
extension ObjectCardReading {
    /// A reader that sends every card at once has no later page.
    public func list(category: ObjectCardCategory, page: Int) async throws -> ObjectCardCollection {
        guard page > 1 else { return try await list(category: category) }
        return try ObjectCardCollection(cards: [], total: 0)
    }
    /// The cards of a category, read page after page until the server's total is reached, a page brings nothing new, or
    /// `pageLimit` pages are read. Without a total the next page is read while a page is full. A later page that fails is a
    /// failed read, never a shorter list. Another account in between ends the read.
    public func everyCard(category: ObjectCardCategory, pageLimit: Int = 5) async throws -> [ObjectCard] {
        let captured = scope
        var cards: [ObjectCard] = []
        var seen: Set<String> = []
        var page = 1
        while true {
            let listed: [ObjectCard]
            let total: Int?
            do {
                let value = try await list(category: category, page: page)
                listed = value.cards; total = value.total
            } catch let partial as ObjectCardTotalUnknown {
                // A withheld total still lists the cards (not an empty album).
                listed = partial.cards; total = nil
            }
            guard scope == captured else { throw CancellationError() }
            let fresh = listed.filter { seen.insert($0.id).inserted }
            cards += fresh
            let more = total.map { $0 > cards.count } ?? (listed.count >= ObjectCardService.pageSize)
            guard more, !fresh.isEmpty, page < pageLimit else { return cards }
            page += 1
        }
    }
}
@MainActor public final class ObjectCardSessionReader: ObjectCardReading {
    private let serviceProvider: () -> ObjectCardService?
    private let currentSession: () -> ObjectCardSession?
    private let currentContext: () -> RuntimeDependencyContext?
    private let requiresContext: Bool
    private var contextSnapshot: RuntimeDependencyContext?
    private let onUnauthorized: (ObjectCardSession) -> Void
    private var snapshot: ObjectCardSession?
    private var stamp = UUID()
    public var isConfigured: Bool { (!requiresContext || currentContext() != nil) && serviceProvider() != nil }
    public var isAuthenticated: Bool { currentSession() != nil }
    public var scope: UUID {
        let current = currentSession(), context = currentContext()
        if current != snapshot || context != contextSnapshot {
            snapshot = current; contextSnapshot = context; stamp = UUID()
        }
        return stamp
    }
    public init(service: ObjectCardService?, currentSession: @escaping () -> ObjectCardSession?,
                onUnauthorized: @escaping (ObjectCardSession) -> Void = { _ in }) {
        self.serviceProvider = { service }; self.currentSession = currentSession; self.onUnauthorized = onUnauthorized
        self.currentContext = { nil }; self.requiresContext = false; contextSnapshot = nil
        snapshot = currentSession()
    }
    /// Resolve approval per request so a lazy reader first opened while signed out can
    /// later bind the current session without retaining a previous account's transport.
    public init(serviceProvider: @escaping () -> ObjectCardService?, currentSession: @escaping () -> ObjectCardSession?,
                currentContext: @escaping () -> RuntimeDependencyContext?,
                onUnauthorized: @escaping (ObjectCardSession) -> Void = { _ in }) {
        self.serviceProvider = serviceProvider; self.currentSession = currentSession; self.onUnauthorized = onUnauthorized
        self.currentContext = currentContext; self.requiresContext = true; contextSnapshot = currentContext()
        snapshot = currentSession()
    }
    public func list(category: ObjectCardCategory) async throws -> ObjectCardCollection {
        try await list(category: category, page: 1)
    }
    public func list(category: ObjectCardCategory, page: Int) async throws -> ObjectCardCollection {
        guard let session = currentSession() else { throw APIError.unauthorized }
        let context = currentContext()
        guard !requiresContext || context != nil else { throw APIError.notConfigured }
        guard let service = serviceProvider() else { throw APIError.notConfigured }
        let captured = scope
        do {
            let result = try await service.list(category: category, page: page, token: session.token)
            // This MainActor fence is after the nonisolated service has decoded. A
            // transport-only check leaves a window for role/realm changes and old 401s.
            try Task.checkCancellation()
            guard currentContext() == context, currentSession() == session, scope == captured else { throw CancellationError() }
            return result
        } catch {
            guard !Task.isCancelled, currentContext() == context, currentSession() == session, scope == captured else { throw CancellationError() }
            if error as? APIError == .unauthorized { onUnauthorized(session) }
            throw error
        }
    }
}

/// Owner association supplied by the account host, not an endpoint grant.
public struct ProfileObjectCardsContext: Hashable {
    public let memberID: Int
    public let accountReader: ObjectIdentifier
    public let viewer: SocialAccountIdentity
    public let viewerRevision: UInt64
    public let objectReader: ObjectIdentifier
    public let objectScope: UUID
    public let configured: Bool
    @MainActor public static func capture(memberID: Int, accountReader: any SocialAccountReading,
        objectReader: any ObjectCardReading, owner: SocialAccountIdentity, ownerScope: UUID,
        isCurrent: Bool) -> Self? {
        guard isCurrent, memberID > 0, owner.accountID == memberID,
              accountReader.identity == owner, accountReader.isConfigured,
              objectReader.isAuthenticated, objectReader.scope == ownerScope else { return nil }
        return .init(memberID: memberID, accountReader: ObjectIdentifier(accountReader), viewer: owner,
            viewerRevision: accountReader.presentationRevision, objectReader: ObjectIdentifier(objectReader),
            objectScope: ownerScope, configured: objectReader.isConfigured)
    }
}

/// A retained profile route cannot follow the collection reader into another session.
@MainActor public final class ProfileObjectCardsScopedReader: ObjectCardReading {
    public let scope = UUID()
    private let expected: ProfileObjectCardsContext
    private let accountReader: any SocialAccountReading
    private let reader: any ObjectCardReading
    private let isCurrent: @MainActor () -> Bool
    public init(context: ProfileObjectCardsContext, accountReader: any SocialAccountReading,
                objectReader: any ObjectCardReading, isCurrent: @escaping @MainActor () -> Bool) {
        expected = context; self.accountReader = accountReader; reader = objectReader; self.isCurrent = isCurrent
    }
    public var associationIsCurrent: Bool {
        ProfileObjectCardsContext.capture(memberID: expected.memberID, accountReader: accountReader,
            objectReader: reader, owner: expected.viewer, ownerScope: expected.objectScope,
            isCurrent: isCurrent()) == expected
    }
    public var isAuthenticated: Bool { associationIsCurrent && reader.isAuthenticated }
    public var isConfigured: Bool { associationIsCurrent && reader.isConfigured }
    public func list(category: ObjectCardCategory) async throws -> ObjectCardCollection {
        try await list(category: category, page: 1)
    }
    public func list(category: ObjectCardCategory, page: Int) async throws -> ObjectCardCollection {
        try Task.checkCancellation()
        guard associationIsCurrent else { throw CancellationError() }
        guard isConfigured else { throw APIError.notConfigured }
        do {
            let value = try await reader.list(category: category, page: page)
            try Task.checkCancellation()
            guard associationIsCurrent else { throw CancellationError() }
            return value
        } catch {
            guard !Task.isCancelled, associationIsCurrent else { throw CancellationError() }
            throw error
        }
    }
}
