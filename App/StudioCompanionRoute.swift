#if DEBUG
import Foundation
import CoreLocation

/// A cell is approximately 556 m across. Never serialize the map cursor or request device location.
struct StudioCompanionCell: Codable, Equatable {
    let row, column: Int

    private static func width(_ row: Int) -> Int {
        Int(floor(72_000 * cos((Double(row) + 0.5) / 200 * .pi / 180)))
    }

    var valid: Bool { (-16_000..<16_000).contains(row) && (0..<Self.width(row)).contains(column) }

    init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }

    init?(cursor: CLLocationCoordinate2D) {
        guard CLLocationCoordinate2DIsValid(cursor), (-80.0..<80.0).contains(cursor.latitude) else { return nil }
        let row = Int(floor(cursor.latitude * 200))
        let width = Self.width(row)
        self.init(row: row, column: min(width - 1, Int(floor((cursor.longitude + 180) / 360 * Double(width)))))
    }

    var center: CLLocationCoordinate2D? {
        guard valid else { return nil }
        return CLLocationCoordinate2D(latitude: (Double(row) + 0.5) / 200,
                                      longitude: (Double(column) + 0.5) / Double(Self.width(row)) * 360 - 180)
    }
}

struct StudioCompanionState: Decodable, Equatable {
    enum Status: String, Decodable { case none = "NONE", sent = "SENT", received = "RECEIVED", mutual = "MUTUAL", closed = "CLOSED" }
    let teamId: Int
    let roomId: UUID
    let mySlot, slot: Int
    let scope: String
    let revision: Int
    let again, role, area: Status
    let peerRole: String?
    let secondsLeft: Int
    let myArea, peerArea: StudioCompanionCell?

    func status(_ feature: StudioCompanionRoute.Feature) -> Status {
        switch feature {
        case .again: return again
        case .role: return role
        case .area: return area
        }
    }

    func matches(_ route: StudioCompanionRoute, mine: Int, expectedRole: String) -> Bool {
        guard teamId > 0, mySlot == mine, mySlot > 0, slot > 0, slot != mySlot,
              StudioCompanionRoute.validScope(scope), (0..<Int(Int32.max)).contains(revision),
              role == .mutual ? (["A", "B"].contains(expectedRole) && peerRole == expectedRole) : peerRole == nil,
              (0...120).contains(secondsLeft),
              (secondsLeft > 0) == (area == .mutual || area == .sent || area == .received),
              myArea?.valid != false, peerArea?.valid != false,
              area == .mutual || (myArea == nil && peerArea == nil) else { return false }
        switch route {
        case .state(let team, let room, let peer):
            return team == teamId && room == roomId && peer == slot
        case .act(let command):
            guard command.valid, command.teamId == teamId, command.roomId == roomId, command.slot == slot,
                  command.scope == scope, command.expectedRevision + 1 == revision else { return false }
            let current = status(command.feature)
            switch command.action {
            case .offer: return current == .sent
            case .accept: return current == .mutual
            case .decline, .withdraw: return current == .closed
            case .mark: return current == .mutual && myArea == command.cell
            }
        }
    }
}

enum StudioCompanionRoute {
    enum Feature: String, Codable { case again = "AGAIN", role = "ROLE", area = "AREA" }
    enum Action: String, Codable {
        case offer = "OFFER", accept = "ACCEPT", decline = "DECLINE", withdraw = "WITHDRAW", mark = "MARK"
    }
    struct Command: Codable {
        let teamId: Int
        let roomId: UUID
        let slot: Int
        let scope: String
        let expectedRevision: Int
        let feature: Feature
        let action: Action
        let cell: StudioCompanionCell?

        var valid: Bool {
            teamId > 0 && (1...Int(Int32.max)).contains(slot) && StudioCompanionRoute.validScope(scope) &&
            (0..<Int(Int32.max)).contains(expectedRevision) &&
            (action == .mark ? feature == .area && cell?.valid == true : cell == nil)
        }
    }
    case state(Int, UUID, Int)
    case act(Command)

    static func validScope(_ value: String) -> Bool {
        value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    func request(baseURL: URL, token: String) throws -> URLRequest {
        guard baseURL.scheme == "https", AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        let root = baseURL.appendingPathComponent("api/studio/companion")
        let url: URL, body: Data?
        switch self {
        case .state(let team, let room, let slot):
            guard team > 0, (1...Int(Int32.max)).contains(slot),
                  var parts = URLComponents(url: root.appendingPathComponent("state"), resolvingAgainstBaseURL: false)
            else { throw APIError.invalidRequest }
            parts.queryItems = [
                .init(name: "teamId", value: String(team)), .init(name: "roomId", value: room.uuidString),
                .init(name: "slot", value: String(slot))
            ]
            guard let target = parts.url else { throw APIError.invalidRequest }
            url = target
            body = nil
        case .act(let input):
            guard input.valid else { throw APIError.invalidRequest }
            url = root.appendingPathComponent("act")
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            body = try encoder.encode(input)
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpShouldHandleCookies = false
        request.httpMethod = body == nil ? "GET" : "POST"
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        request.httpBody = body
        return request
    }

    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard let url = request.url, !request.httpShouldHandleCookies, request.httpBodyStream == nil,
              let token = request.value(forHTTPHeaderField: "Authorization") else { return false }
        let route: Self
        switch url.lastPathComponent {
        case "state":
            guard let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems, query.count == 3,
                  let team = Int(query[0].value ?? ""), let room = UUID(uuidString: query[1].value ?? ""),
                  let slot = Int(query[2].value ?? "") else { return false }
            route = .state(team, room, slot)
        case "act":
            guard let data = request.httpBody, data.count <= 1024,
                  let command = try? JSONDecoder().decode(Command.self, from: data) else { return false }
            route = .act(command)
        default: return false
        }
        guard let expected = try? route.request(baseURL: baseURL, token: token) else { return false }
        return url.absoluteString == expected.url?.absoluteString && request.httpBody == expected.httpBody &&
            request.httpMethod == expected.httpMethod && request.allHTTPHeaderFields == expected.allHTTPHeaderFields
    }
}
#endif
