import Foundation

/// Credentials stay private to the reader; never put this value in navigation or analytics.
public struct TopicReadSession: Equatable {
    public let accountID: Int
    public let epoch: UInt64
    public let role: String?
    public let viewerRevision: UInt64
    fileprivate let token: String
    public init(accountID: Int, epoch: UInt64, token: String, role: String? = nil, viewerRevision: UInt64 = 0) throws {
        guard accountID > 0, AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        self.accountID = accountID; self.epoch = epoch; self.token = token
        self.role = role; self.viewerRevision = viewerRevision
    }
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.accountID == rhs.accountID && lhs.epoch == rhs.epoch && lhs.viewerRevision == rhs.viewerRevision &&
        lhs.role.map { Data($0.utf8) } == rhs.role.map { Data($0.utf8) } && Data(lhs.token.utf8) == Data(rhs.token.utf8)
    }
}
@MainActor public protocol TopicReading: AnyObject {
    var isConfigured: Bool { get }
    var isOfflineExample: Bool { get }
    /// Opaque, credential-free cache identity. Changes for guest/account/epoch/token transitions.
    var scope: UUID { get }
    func topicList(query: TopicQuery, pageNumber: Int) async throws -> TopicPage
    func topicDetail(id: Int) async throws -> TopicDetail
}
@MainActor public final class TopicSessionReader: TopicReading, TopicThemeRecordsReading {
    private let service: TopicService?
    private let currentSession: () -> TopicReadSession?
    private let onUnauthorized: (TopicReadSession) -> Void
    private var snapshot: TopicReadSession?
    private var stamp = UUID()
    public var isConfigured: Bool { service != nil }
    public var isOfflineExample: Bool { false }
    public var scope: UUID {
        let current = currentSession()
        if current != snapshot { snapshot = current; stamp = UUID() }
        return stamp
    }
    public init(service: TopicService?, currentSession: @escaping () -> TopicReadSession?,
                onUnauthorized: @escaping (TopicReadSession) -> Void = { _ in }) {
        self.service = service; self.currentSession = currentSession; self.onUnauthorized = onUnauthorized
        snapshot = currentSession()
    }
    public func topicList(query: TopicQuery, pageNumber: Int) async throws -> TopicPage {
        try await read { try await $0.list(query: query, pageNumber: pageNumber, token: $1) }
    }
    public func topicListDocument(query: TopicQuery, pageNumber: Int) async throws -> TopicListDocument {
        try await read { try await $0.listDocument(query: query, pageNumber: pageNumber, token: $1) }
    }
    public func topicDetail(id: Int) async throws -> TopicDetail {
        try await topicDetailDocument(id: id).detail
    }
    /// Public `POST api/topic/info-to-user`, including the raw body. A guest passes a nil token.
    public func topicDetailDocument(id: Int) async throws -> TopicDetailDocument {
        guard service != nil else { throw APIError.notConfigured }
        return try await read { try await $0.detailDocument(id: id, token: $1) }
    }
    /// Records need a signed-in session; the token never leaves this reader.
    public func themeHistory(topicID: Int, beforeSessionID: Int?) async throws -> TopicThemeHistoryPage {
        guard currentSession() != nil else { throw APIError.unauthorized }
        return try await read { service, token in
            guard let token else { throw APIError.unauthorized }
            return try await service.themeHistory(topicID: topicID, beforeSessionID: beforeSessionID, token: token)
        }
    }
    public func themeCard(sessionID: Int) async throws -> TopicThemeCard {
        guard currentSession() != nil else { throw APIError.unauthorized }
        return try await read { service, token in
            guard let token else { throw APIError.unauthorized }
            return try await service.themeCard(sessionID: sessionID, token: token)
        }
    }
    private func read<T>(_ operation: (TopicService, String?) async throws -> T) async throws -> T {
        guard let service else { throw APIError.notConfigured }
        let session = currentSession()
        let startedScope = scope
        try Task.checkCancellation()
        do {
            let result = try await operation(service, session?.token)
            try Task.checkCancellation()
            guard currentSession() == session, scope == startedScope else { throw CancellationError() }
            return result
        } catch {
            guard !Task.isCancelled, currentSession() == session, scope == startedScope else { throw CancellationError() }
            if error as? APIError == .unauthorized, let session { onUnauthorized(session) }
            throw error
        }
    }
}

/// Pagination accumulator advances by raw server pages, not by the deduplicated display count.
public struct TopicPagination {
    public private(set) var rows: [TopicSummary] = []
    public private(set) var nextPage = 1
    public private(set) var hasMore = true
    public init() {}
    public mutating func reset() { self = TopicPagination() }
    /// Topic ids of the last page 1 read (MP mylike `_mergeFavoriteReturn` needs the old head).
    public private(set) var firstPageIDs: Set<Int> = []
    public mutating func accept(_ page: TopicPage) throws {
        guard page.pageNumber == nextPage, page.pageSize > 0 else { throw APIError.invalidRequest }
        var seen = Set(rows.map(\.id))
        let fresh = page.rows.filter { $0.id > 0 && seen.insert($0.id).inserted }
        if page.pageNumber == 1 { firstPageIDs = Set(fresh.map(\.id)) }
        rows += fresh
        hasMore = page.hasMore && nextPage < Int.max
        if nextPage < Int.max { nextPage += 1 }
    }
    /// MP wave2 b1025696/fa5cc747 (mylike `_mergeFavoriteReturn`): a re-read page 1 replaces the head; the later-page
    /// rows already loaded stay after it unless they were in the old or the new page 1. The page counter keeps its depth.
    public mutating func replaceHead(with page: TopicPage) throws {
        guard page.pageNumber == 1, page.pageSize > 0 else { throw APIError.invalidRequest }
        guard nextPage > 2 else { reset(); try accept(page); return }
        var seen = Set<Int>()
        let head = page.rows.filter { $0.id > 0 && seen.insert($0.id).inserted }
        let tail = rows.filter { !firstPageIDs.contains($0.id) && !seen.contains($0.id) }
        rows = head + tail
        firstPageIDs = Set(head.map(\.id))
    }
}
