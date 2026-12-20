import Foundation

/// Independently loaded own-account collections. Only audited read routes exist here.
/// Inject the app's existing ephemeral/no-redirect transport; there is no default host.
public struct AccountCollectionService {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    /// Favorite topics and posts share one in-flight body. Coupon reads stay outside the join.
    private let reads = InFlightReadCoalescer<InFlightHTTPBody>()
    private let bookmarkPages = AccountCollectionBookmarkCursors()
    /// QA-119: the backend retired `api/creativesquare/list` (HTTP 410). Saved posts read
    /// `api/v1/community/me/bookmarks` directly; the legacy list is only for contract tests of the old wire.
    private let legacyFavoritesList: Bool
    public init(configuration: APIConfiguration, transport: any HTTPTransport, legacyFavoritesList: Bool = false) {
        self.configuration = configuration; self.transport = transport; self.legacyFavoritesList = legacyFavoritesList
    }
    public func favorites(pageNumber: Int = 1, pageSize: Int = 10, token: String) async throws -> TopicPage {
        guard pageNumber > 0, (1...100).contains(pageSize) else { throw APIError.invalidRequest }
        let data = try await post("api/topic/like_list", fields: ["pageNum": String(pageNumber), "pageSize": String(pageSize)], token: token)
        let envelope = try decode(FavoritesEnvelope.self, data)
        return TopicPage(rows: envelope.rows, pageNumber: pageNumber, pageSize: pageSize)
    }
    public func favoritePosts(pageNumber: Int = 1, pageSize: Int = 10, token: String) async throws -> AccountCollectionPostPage {
        guard pageNumber > 0, (1...100).contains(pageSize) else { throw APIError.invalidRequest }
        if legacyFavoritesList, !bookmarkPages.legacyRetired {
            do {
                let data = try await post("api/creativesquare/list", fields: ["favorite_only": "1", "pageNum": String(pageNumber), "pageSize": String(pageSize)], token: token)
                let envelope = try decode(FavoritePostsEnvelope.self, data)
                guard envelope.data.rows.count <= pageSize else { throw APIError.malformedResponse }
                return AccountCollectionPostPage(rows: envelope.data.rows.map { $0.post.qualified(as: .legacySquare) }, pageNumber: pageNumber, pageSize: pageSize, rawPayload: data)
            } catch APIError.httpStatus(410) {
                bookmarkPages.retireLegacy()
            } catch AccountCollectionReadFailure.rejected(let code, _) where code == 410 {
                // `ApiCreativeSquareController` retired the legacy list (HTTP 410 GONE, body code 410).
                bookmarkPages.retireLegacy()
            }
        }
        return try await communityBookmarks(pageNumber: pageNumber, pageSize: pageSize, token: token)
    }
    /// MP `pages/mylike/mylike.js:187-197` through `utils/community-post-api.js:229-249`: `favorite_only=1` is
    /// `GET api/v1/community/me/bookmarks {limit, cursor?}`. Numbered pages map onto the server cursors; a page
    /// whose cursor is unknown (not read in order, or another account) is refused, like MP 分页游标已失效.
    private func communityBookmarks(pageNumber: Int, pageSize: Int, token: String) async throws -> AccountCollectionPostPage {
        let cursor: SquareCursor?
        if pageNumber == 1 {
            bookmarkPages.reset(token: token); cursor = nil
        } else {
            guard let stored = bookmarkPages.cursor(for: pageNumber, token: token) else { throw APIError.malformedResponse }
            cursor = stored
        }
        let page = try await SquareService(configuration: configuration, transport: transport)
            .mine(.bookmarks, cursor: cursor, pageSize: min(pageSize, 50), token: token)
        guard page.items.count <= pageSize,
              page.items.allSatisfy({ $0.id > 0 && $0.generation == .communityV1 }) else { throw APIError.malformedResponse }
        let more = page.hasMore && page.nextCursor != nil
        bookmarkPages.store(more ? page.nextCursor : nil, for: pageNumber + 1, token: token)
        return AccountCollectionPostPage(rows: page.items, pageNumber: pageNumber, pageSize: pageSize, rawPayload: nil, serverHasMore: more)
    }
    public func ownCreativeSquareIDs(token: String) async throws -> [Int] {
        try await CreativeSquareAuthorDeleteClient(configuration: configuration, transport: transport).ownIDs(token: token)
    }
    public func deleteOwnCreativeSquare(postID: Int, authorMemberID: Int, token: String) async throws -> [Int] {
        let command = try CreativeSquareAuthorDelete(postID: postID, authorMemberID: authorMemberID)
        return try await CreativeSquareAuthorDeleteClient(configuration: configuration, transport: transport)
            .deleteOwnAndReread(command, viewerMemberID: authorMemberID, token: token)
    }
    public func coupons(keyword: String? = nil, token: String) async throws -> [AccountCollectionCoupon] {
        var fields: [String: String] = [:]
        if let keyword, !keyword.isEmpty { fields["keyword"] = keyword }
        let data = try await post("api/coupon/myrecvlist", fields: fields, token: token, joins: false)
        return try decode(CouponsEnvelope.self, data).data
    }
    /// No safe metadata-detail endpoint is present in the source. Reread the owned collection
    /// without a keyword, then select the exact history ID. Never call qr-token to get metadata.
    public func coupon(id: Int, token: String) async throws -> AccountCollectionCoupon {
        guard id > 0 else { throw APIError.invalidRequest }
        let rows = try await coupons(token: token)
        let matches = rows.filter { $0.id == id }
        guard matches.count == 1, let match = matches.first else { throw AccountCollectionReadFailure.unavailable }
        return match
    }
    private func post(_ path: String, fields: [String: String], token: String, joins: Bool = true) async throws -> Data {
        guard AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        try Task.checkCancellation()
        let request = try AuthRequestBuilder.makeFormRequest(url: configuration.baseURL.appendingPathComponent(path), fields: fields, token: token)
        let response: InFlightHTTPBody
        if joins {
            let key = InFlightReadKey.fields(method: "POST", path: path, fields: fields, token: token)
            response = try await reads.join(key) {
                let (data, status) = try await self.transport.send(request)
                return InFlightHTTPBody(data: data, status: status)
            }
        } else {
            let (data, status) = try await transport.send(request)
            response = InFlightHTTPBody(data: data, status: status)
        }
        try Task.checkCancellation()
        let (data, status) = (response.data, response.status)
        if status == 401 { throw APIError.unauthorized }
        guard (200..<300).contains(status) else {
            if let envelope = try? JSONDecoder().decode(StatusEnvelope.self, from: data), let message = envelope.message {
                throw AccountCollectionReadFailure.rejected(code: envelope.code, message: message)
            }
            throw APIError.httpStatus(status)
        }
        let statusEnvelope = try decode(StatusEnvelope.self, data)
        if statusEnvelope.code == 401 { throw APIError.unauthorized }
        guard statusEnvelope.code == 200 else {
            throw AccountCollectionReadFailure.rejected(code: statusEnvelope.code, message: statusEnvelope.message)
        }
        return data
    }
    private func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
        do { return try JSONDecoder().decode(type, from: data) }
        catch { throw APIError.malformedResponse }
    }
    private struct StatusEnvelope: Decodable {
        let code: Int
        let message: String?
        enum CodingKeys: String, CodingKey { case code, msg }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            code = try c.decode(Int.self, forKey: .code)
            message = try? c.decode(String.self, forKey: .msg)
        }
    }
    private struct CouponsEnvelope: Decodable { let data: [AccountCollectionCoupon] }
    private struct FavoritePostsEnvelope: Decodable {
        struct Row: Decodable {
            let post: SquarePost
            enum CodingKeys: String, CodingKey { case id, post }
            init(from decoder: Decoder) throws {
                let fields = try decoder.container(keyedBy: CodingKeys.self)
                let id = try fields.decode(Int.self, forKey: .id)
                guard id > 0, !fields.contains(.post) else { throw APIError.malformedResponse }
                post = try SquarePost(from: decoder)
                guard post.id == id else { throw APIError.malformedResponse }
            }
        }
        struct Page: Decodable { let rows: [Row] }
        let data: Page
    }
    private struct FavoritesEnvelope: Decodable {
        let rows: [TopicSummary]
        enum CodingKeys: String, CodingKey { case data }
        struct Page: Decodable { let rows: [TopicSummary] }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            if let array = try? c.decode([TopicSummary].self, forKey: .data) { rows = array }
            else { rows = try c.decode(Page.self, forKey: .data).rows }
        }
    }
}

/// Cursor memory for the v1 bookmark pages, per token. `legacyRetired` is set once the backend answers 410 for
/// `api/creativesquare/list`, so later pages go straight to v1.
final class AccountCollectionBookmarkCursors: @unchecked Sendable {
    private let lock = NSLock()
    private var retired = false
    private var token: String?
    private var cursors: [Int: SquareCursor] = [:]
    var legacyRetired: Bool { lock.lock(); defer { lock.unlock() }; return retired }
    func retireLegacy() { lock.lock(); retired = true; lock.unlock() }
    func reset(token: String) { lock.lock(); self.token = token; cursors = [:]; lock.unlock() }
    func cursor(for page: Int, token: String) -> SquareCursor? {
        lock.lock(); defer { lock.unlock() }
        guard self.token == token else { return nil }
        return cursors[page]
    }
    func store(_ cursor: SquareCursor?, for page: Int, token: String) {
        lock.lock(); defer { lock.unlock() }
        guard self.token == token else { return }
        cursors[page] = cursor
    }
}
