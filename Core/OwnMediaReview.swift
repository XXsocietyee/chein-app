import Foundation
import Observation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// 设置 → 隐私与定位 → 我的待审媒体 (`GET /api/media/asset/list[?beforeId=]`).
/// Read-only: re-submission (`POST …/retry`) and author preview are not included.
public struct OwnMediaAsset: Equatable, Identifiable {
    public enum ReviewState: String, Equatable { case hold = "HOLD", approved = "APPROVED", rejected = "REJECTED", unavailable = "UNAVAILABLE" }
    public enum MediaType: Equatable { case image, audio, model3D, other }
    public let id: Int64
    public let reviewState: ReviewState
    public let reviewReason: String
    public let mediaType: MediaType
    /// When the player submitted the media, when the server sent a readable moment.
    public var uploadedAt: Date? = nil
    /// A `yyyy-MM-dd…` text the server sent that is not a readable moment (a day without a time): its first 10
    /// characters, kept as sent (rule 3). Empty otherwise.
    public var uploadDay: String = ""
    /// MP `uploadTimeText(row.createdAt)` (OR-042): `yyyy-MM-dd` on the phone's clock, empty when the server sends
    /// nothing readable.
    public var uploadDate: String { uploadDate(in: .autoupdatingCurrent) }

    /// `uploadDate` in `zone`. A submission is something the player did (rule 1), so it is dated on the phone's clock.
    public func uploadDate(in zone: TimeZone) -> String {
        guard let uploadedAt else { return uploadDay }
        return Self.day(uploadedAt, in: zone)
    }

    /// MP `uploadTimeText`: a Beijing wall-clock text (`yyyy-MM-dd HH:mm[:ss]`), epoch milliseconds or an ISO 8601
    /// string become a `yyyy-MM-dd` in `zone` (by default the phone's); a day without a time and any other
    /// `yyyy-MM-dd…` string keep their first 10 characters; anything else is empty. On a phone on Beijing time this is
    /// the same text as before.
    static func uploadDateText(milliseconds: Double?, text: String?, zone: TimeZone = .autoupdatingCurrent) -> String {
        let moment = uploadMoment(milliseconds: milliseconds, text: text)
        guard let instant = moment.at else { return moment.day }
        return day(instant, in: zone)
    }

    /// The submitted moment (`at`, read in Beijing when the text carries no zone) or, failing that, the day as sent.
    static func uploadMoment(milliseconds: Double?, text: String?) -> (at: Date?, day: String) {
        if let milliseconds, milliseconds.isFinite, milliseconds > 0 {
            return (Date(timeIntervalSince1970: milliseconds / 1000), "")
        }
        guard let text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return (nil, "") }
        if text.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}( |$)", options: .regularExpression) != nil {
            let day = String(text.prefix(10))
            guard text.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}(:[0-9]{2})?$", options: .regularExpression) != nil,
                  let beijing = TimeZone(secondsFromGMT: 8 * 3600) else { return (nil, day) }
            let read = DateFormatter()
            read.locale = Locale(identifier: "en_US_POSIX")
            read.calendar = Calendar(identifier: .gregorian)
            read.timeZone = beijing
            read.dateFormat = text.count == 16 ? "yyyy-MM-dd HH:mm" : "yyyy-MM-dd HH:mm:ss"
            read.isLenient = false
            guard let date = read.date(from: text) else { return (nil, day) }
            return (date, "")
        }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) { return (date, "") }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return (iso.date(from: text), "")
    }

    /// Built per call: `zone` may be the phone's, which can change while the app runs.
    private static func day(_ date: Date, in zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = zone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

public struct OwnMediaPage: Equatable {
    public static let pageSize = 50
    public let rows: [OwnMediaAsset]
    /// The source asks for older rows only after a full page.
    public var hasMore: Bool { rows.count == Self.pageSize }
    public var nextCursor: Int64? { hasMore ? rows.last?.id : nil }

    /// Mirrors the source page validation: at most 50 rows, positive 64-bit IDs,
    /// known review states, strictly descending, and older than the cursor.
    public static func decode(_ data: Data, before cursor: Int64?) throws -> OwnMediaPage {
        guard let status = try? JSONDecoder().decode(Status.self, from: data) else { throw APIError.malformedResponse }
        if status.code == 401 || status.code == 2 { throw APIError.unauthorized }
        guard status.code == 200 else { throw OwnMediaReadFailure.rejected(code: status.code) }
        guard let raw = (try? JSONDecoder().decode(Payload.self, from: data))?.data, raw.count <= pageSize
        else { throw APIError.malformedResponse }
        var rows: [OwnMediaAsset] = []
        for item in raw {
            guard let id = item.assetId, let state = OwnMediaAsset.ReviewState(rawValue: item.reviewState) else { throw APIError.malformedResponse }
            if let previous = rows.last?.id, id >= previous { throw APIError.malformedResponse }
            if let cursor, id >= cursor { throw APIError.malformedResponse }
            let type: OwnMediaAsset.MediaType
            switch item.mediaType {
            case "IMAGE": type = .image
            case "AUDIO": type = .audio
            case "MODEL3D": type = .model3D
            default: type = .other
            }
            let reason = item.reviewReason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            rows.append(.init(id: id, reviewState: state, reviewReason: String(reason.prefix(200)), mediaType: type,
                              uploadedAt: item.upload.at, uploadDay: item.upload.day))
        }
        return .init(rows: rows)
    }
    private struct Status: Decodable { let code: Int }
    private struct Payload: Decodable { let data: [Row] }
    private struct Row: Decodable {
        let assetId: Int64?
        let reviewState: String
        let reviewReason: String?
        let mediaType: String?
        let upload: (at: Date?, day: String)
        enum CodingKeys: String, CodingKey { case assetId, reviewState, reviewReason, mediaType, createdAt }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let createdText: String? = try? c.decode(String.self, forKey: .createdAt)
            let createdMilliseconds: Double? = try? c.decode(Double.self, forKey: .createdAt)
            upload = OwnMediaAsset.uploadMoment(milliseconds: createdMilliseconds, text: createdText)
            if let number = try? c.decode(Int64.self, forKey: .assetId) {
                assetId = number > 0 && number <= 9_007_199_254_740_991 ? number : nil
            } else {
                assetId = OwnMediaPage.identifier(try? c.decode(String.self, forKey: .assetId))
            }
            reviewState = try c.decode(String.self, forKey: .reviewState)
            reviewReason = try? c.decodeIfPresent(String.self, forKey: .reviewReason)
            mediaType = try? c.decodeIfPresent(String.self, forKey: .mediaType)
        }
    }
    /// A positive decimal ID string of at most 19 digits (source `validMediaId`).
    static func identifier(_ text: String?) -> Int64? {
        guard let text, text.range(of: "^[1-9][0-9]{0,18}$", options: .regularExpression) != nil else { return nil }
        return Int64(text)
    }
}

public enum OwnMediaReadFailure: Error, Equatable { case rejected(code: Int) }

public enum OwnMediaReadRoute {
    public static let path = "api/media/asset/list"
    /// Exactly GET, no body, the bare list path or one positive `beforeId`.
    public static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let url = request.url, url.fragment == nil, request.httpMethod == "GET",
              request.httpBody == nil, request.httpBodyStream == nil,
              request.value(forHTTPHeaderField: "Content-Type") == nil,
              let token = request.value(forHTTPHeaderField: "Authorization"), AuthRequestBuilder.isValidToken(token),
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return false }
        let items = components.queryItems
        components.query = nil
        guard let bare = components.url,
              bare.absoluteString.utf8.elementsEqual(baseURL.appendingPathComponent(path).absoluteString.utf8) else { return false }
        guard let items else { return url.query == nil }
        return items.count == 1 && items[0].name == "beforeId" &&
            OwnMediaPage.identifier(items[0].value) != nil
    }
    static func request(baseURL: URL, before cursor: Int64?, token: String) throws -> URLRequest {
        guard AuthRequestBuilder.isValidToken(token), cursor.map({ $0 > 0 }) ?? true,
              var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        else { throw APIError.invalidRequest }
        if let cursor { components.queryItems = [URLQueryItem(name: "beforeId", value: String(cursor))] }
        guard let url = components.url else { throw APIError.invalidRequest }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        return request
    }
}

/// A bounded, independently supplied read lease. Signing in never creates one.
/// Revoke the prior instance before removing or replacing its selector result.
@available(macOS 14.0, *)
@MainActor @Observable public final class OwnMediaReadApproval {
    public let context: RuntimeDependencyContext
    public let expiresAt: Date
    /// Separate explicit approval; existing leases remain list-only.
    public let allowsStatus: Bool
    public let revision = UUID()
    public private(set) var isRevoked = false
    @ObservationIgnored private var expiryTask: Task<Void, Never>?
    public init(context: RuntimeDependencyContext, expiresAt: Date, allowsStatus: Bool = false) throws {
        let duration = expiresAt.timeIntervalSinceNow
        guard context.market == .china, context.session.accountID > 0,
              AuthRequestBuilder.isValidToken(context.session.token),
              duration.isFinite, duration > 0, duration <= 86_400 else { throw APIError.invalidConfiguration }
        self.context = context; self.expiresAt = expiresAt; self.allowsStatus = allowsStatus
        // Publish expiry even when the private list is idle. The bounded sleep
        // never extends a lease when the wall clock moves backwards.
        expiryTask = Task { @MainActor [weak self] in
            let remaining = max(0, min(duration, expiresAt.timeIntervalSinceNow))
            do {
                if remaining > 0 { try await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000)) }
                try Task.checkCancellation()
            } catch { return }
            self?.revoke()
        }
    }
    deinit { expiryTask?.cancel() }
    public func revoke() { isRevoked = true; expiryTask?.cancel(); expiryTask = nil }
    public func matches(_ current: RuntimeDependencyContext, now: Date = Date()) -> Bool {
        !isRevoked && now < expiresAt && ContentDraftContextFence.matches(context, current)
    }
}

public struct OwnMediaService {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration; self.transport = transport
    }
    public func status(id: Int64, token: String) async throws -> OwnMediaStatus {
        try await OwnMediaStatusService(configuration: configuration, transport: transport).status(id: id, token: token)
    }
    public func retry(id: Int64, token: String) async throws {
        try await OwnMediaStatusService(configuration: configuration, transport: transport).retry(id: id, token: token)
    }
    public func page(before cursor: Int64?, token: String) async throws -> OwnMediaPage {
        let request = try OwnMediaReadRoute.request(baseURL: configuration.baseURL, before: cursor, token: token)
        try Task.checkCancellation()
        let (data, status) = try await transport.send(request)
        try Task.checkCancellation()
        if status == 401 { throw APIError.unauthorized }
        if status == 403 { throw OwnMediaReadFailure.rejected(code: 403) }
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        guard data.count <= 128 * 1024 else { throw APIError.malformedResponse }
        return try OwnMediaPage.decode(data, before: cursor)
    }
}

public struct OwnMediaSession: Equatable {
    public let accountID: Int
    public let epoch: UInt64
    public let approval: UUID?
    public let statusApproved: Bool
    let token: String
    public init(accountID: Int, epoch: UInt64, token: String, approval: UUID?, statusApproved: Bool = false) throws {
        guard accountID > 0, AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        self.accountID = accountID; self.epoch = epoch; self.token = token; self.approval = approval
        self.statusApproved = approval != nil && statusApproved
    }
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.accountID == rhs.accountID && lhs.epoch == rhs.epoch && lhs.approval == rhs.approval &&
            lhs.statusApproved == rhs.statusApproved &&
            lhs.token.utf8.elementsEqual(rhs.token.utf8)
    }
}

@MainActor public protocol OwnMediaReading: AnyObject {
    var scope: UUID { get }
    var isSignedIn: Bool { get }
    var isAvailable: Bool { get }
    func page(before cursor: Int64?) async throws -> OwnMediaPage
}

@MainActor public final class OwnMediaSessionReader: OwnMediaRetryWriting {
    private let service: OwnMediaService?
    private let currentSession: () -> OwnMediaSession?
    private let onUnauthorized: (OwnMediaSession) -> Void
    private var snapshot: OwnMediaSession?
    private var stamp = UUID()
    public var scope: UUID {
        let current = currentSession()
        if snapshot != current { snapshot = current; stamp = UUID() }
        return stamp
    }
    public var isSignedIn: Bool { currentSession() != nil }
    public var isAvailable: Bool { service != nil && currentSession()?.approval != nil }
    public var isStatusAvailable: Bool { isAvailable && currentSession()?.statusApproved == true }
    public var isRetryAvailable: Bool { isStatusAvailable }
    public func retry(id: Int64) async throws {
        try Task.checkCancellation()
        guard let captured = currentSession() else { throw APIError.unauthorized }
        guard captured.approval != nil, captured.statusApproved, let service else { throw APIError.notConfigured }
        do {
            try await service.retry(id: id, token: captured.token)
        } catch {
            if error as? APIError == .unauthorized, currentSession() == captured { onUnauthorized(captured) }
            throw error
        }
    }
    public init(service: OwnMediaService?, currentSession: @escaping () -> OwnMediaSession?,
                onUnauthorized: @escaping (OwnMediaSession) -> Void = { _ in }) {
        self.service = service; self.currentSession = currentSession; self.onUnauthorized = onUnauthorized
        snapshot = currentSession()
    }
    public func status(id: Int64) async throws -> OwnMediaStatus {
        try Task.checkCancellation()
        guard let captured = currentSession() else { throw APIError.unauthorized }
        guard captured.approval != nil, captured.statusApproved, let service else { throw APIError.notConfigured }
        do {
            let value = try await service.status(id: id, token: captured.token)
            guard !Task.isCancelled, currentSession() == captured else { throw CancellationError() }
            return value
        } catch {
            guard !Task.isCancelled, currentSession() == captured else { throw CancellationError() }
            if error as? APIError == .unauthorized { onUnauthorized(captured) }
            throw error
        }
    }
    public func page(before cursor: Int64?) async throws -> OwnMediaPage {
        try Task.checkCancellation()
        guard let captured = currentSession() else { throw APIError.unauthorized }
        guard captured.approval != nil, let service else { throw APIError.notConfigured }
        do {
            let value = try await service.page(before: cursor, token: captured.token)
            guard currentSession() == captured else { throw CancellationError() }
            return value
        } catch {
            guard !Task.isCancelled, currentSession() == captured else { throw CancellationError() }
            if error as? APIError == .unauthorized { onUnauthorized(captured) }
            throw error
        }
    }
}
