import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// `GET /api/club/event/invite/{token}` (be-clubs `docs/api/club-loop-rsvp.md` §5, no login, behind `clubRsvp`):
/// turns a `/e/{token}` share link into the event's activity id. Only the id is kept; the landing payload's names,
/// faces and place are not read here.
public struct ClubEventInviteResolver {
    public static let pathPrefix = "api/club/event/invite/"

    public enum Outcome: Equatable {
        case activity(Int)
        /// Unknown, rotated or revoked token, or the event is gone (`404 LINK_NOT_FOUND` / `EVENT_NOT_FOUND`).
        case notFound
        /// Network, flag-off 404 with no reason, or a malformed reply.
        case unavailable
    }

    private let configuration: APIConfiguration
    private let transport: any HTTPTransport

    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration; self.transport = transport
    }

    public static func request(baseURL: URL, token: String) -> URLRequest? {
        guard (16...64).contains(token.utf8.count),
              token.utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 95 })
        else { return nil }
        var request = URLRequest(url: baseURL.appendingPathComponent(pathPrefix + token), timeoutInterval: 8)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    public static func decode(_ data: Data, status: Int) -> Outcome {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return .unavailable }
        let code = (root["code"] as? NSNumber).flatMap { CFGetTypeID($0) == CFBooleanGetTypeID() ? nil : $0.intValue }
        let payload = root["data"] as? [String: Any]
        if code == 404 || status == 404 {
            let reason = payload?["reason"] as? String
            return reason == "LINK_NOT_FOUND" || reason == "EVENT_NOT_FOUND" ? .notFound : .unavailable
        }
        guard status == 200, code == 200, let event = payload?["event"] as? [String: Any],
              let raw = event["id"] as? NSNumber, CFGetTypeID(raw) != CFBooleanGetTypeID(),
              raw.doubleValue == raw.doubleValue.rounded(), raw.intValue > 0 else { return .unavailable }
        return .activity(raw.intValue)
    }

    public func resolve(token: String) async -> Outcome {
        guard let request = Self.request(baseURL: configuration.baseURL, token: token) else { return .notFound }
        guard let (data, status) = try? await transport.send(request) else { return .unavailable }
        return Self.decode(data, status: status)
    }
}
