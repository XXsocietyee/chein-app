import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// RSESS-2: utils/roam-share-snapshot.js `publishShareSnapshot` — `POST api/roam/share/snapshot`
/// (form: clientTs, sessionId, snapshot JSON). The server quantizes coordinates and content-checks the text;
/// the 32-hex token is the only thing the link carries. The track sent is the same clipped route the card shows,
/// and only when the player turned the route on.
public enum RoamShareLinkReason: Equatable { case ready(String), failed, unavailable }

public struct RoamShareSnapshotPublisher {
    public static let path = "api/roam/share/snapshot"
    private static let tokenPattern = #"^[a-f0-9]{32}$"#
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    private let token: () -> String?
    public init(configuration: APIConfiguration, transport: any HTTPTransport, token: @escaping () -> String?) {
        self.configuration = configuration; self.transport = transport; self.token = token
    }

    /// MP `buildSharePayload`, from a saved local record.
    /// `trimPercent` (ui-1 walk-share): nil keeps the fixed 10 % clip; a value trims both ends by that share of the
    /// walked length (`RoamWalkShareTrim`, 10–40 %) and a place inside a trimmed end is sent without coordinates.
    public static func payload(_ record: RoamHistoryRecord, includeRoute: Bool, routeName: String?, trimPercent: Int? = nil) -> [String: Any] {
        let trim = trimPercent.flatMap { includeRoute ? RoamWalkShareTrim.trim(record.track, percent: $0) : nil }
        let clipped = trimPercent == nil ? RoamShareRoutePrivacy.clippedTrack(record.track) : (trim?.track ?? [])
        let track = includeRoute ? Array(clipped.prefix(500)) : []
        let pois: [[String: Any]] = record.pois.prefix(50).map { place in
            var row: [String: Any] = ["name": place.name, "cat": place.cat ?? "", "catLabel": ""]
            let keeps = trimPercent == nil || (trim.map { RoamWalkShareTrim.keepsCoordinates(place.point, of: record.track, trim: $0) } ?? false)
            if includeRoute, keeps, abs(place.lat) <= 90, abs(place.lng) <= 180 { row["lat"] = place.lat; row["lng"] = place.lng }
            return row
        }
        var body: [String: Any] = [
            "routeName": routeName ?? "", "time": record.durationText ?? "",
            "medal": record.medal ?? "", "shopMedalName": record.shopMedalName ?? "",
            "track": track.map { ["lat": $0.lat, "lng": $0.lng] }, "pois": pois,
        ]
        body["distance"] = record.distance.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil } ?? NSNull()
        body["explorePct"] = record.explorePct.flatMap { $0 >= 0 ? $0 : nil } ?? NSNull()
        body["shops"] = record.shops.flatMap { $0 >= 0 ? $0 : nil } ?? NSNull()
        return body
    }

    public func publish(_ record: RoamHistoryRecord, includeRoute: Bool, routeName: String?, trimPercent: Int? = nil) async -> RoamShareLinkReason {
        guard let sessionID = record.serverSessionID, sessionID > 0, record.ts > 0, let token = token(),
              let snapshot = try? JSONSerialization.data(withJSONObject: Self.payload(record, includeRoute: includeRoute, routeName: routeName, trimPercent: trimPercent), options: [.sortedKeys]),
              let text = String(data: snapshot, encoding: .utf8),
              let request = try? AuthRequestBuilder.makeFormRequest(url: configuration.baseURL.appendingPathComponent(Self.path),
                  fields: ["clientTs": String(record.ts), "sessionId": String(sessionID), "snapshot": text], token: token)
        else { return .failed }
        guard let response = try? await transport.send(request) else { return .failed }
        let (bytes, status) = response
        guard (200..<300).contains(status),
              let root = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any],
              (root["code"] as? Int) == 200 || (root["code"] as? String) == "200",
              let data = root["data"] as? [String: Any], let value = data["token"] as? String,
              value.range(of: Self.tokenPattern, options: .regularExpression) != nil else { return .failed }
        return .ready(value)
    }

    /// The link a friend opens: `subpackageRoam/session?shareToken=` (parsed by MiniProgramPageLink).
    /// mp-nav r3 (23): the https universal link first (what the MP shares); `chein://mp/…` only when that host is not reviewed.
    public static func link(token: String) -> URL? {
        if let url = PublicContentShareLink.roamSession(shareToken: token) { return url }
        var components = URLComponents()
        components.scheme = CheinDeepLink.scheme; components.host = "mp"; components.path = "/subpackageRoam/session/index"
        components.queryItems = [URLQueryItem(name: "shareToken", value: token)]
        return components.url
    }
}

// MARK: - ui-1 walk-share (design/ui1-1222 `ui1-play` phone B1): the mini-program's share rules, pure and testable.

/// 藏起出发和结束的一段: both ends are cut by the same share of the walked length, 10–40 % (default 10, never less).
/// The cut happens on the phone before upload; the ends are interpolated on the segment where the cut falls.
public enum RoamWalkShareTrim {
    public static let minPercent = 10
    public static let maxPercent = 40
    public static let defaultPercent = 10

    public static func clamp(_ percent: Int) -> Int { min(maxPercent, max(minPercent, percent)) }

    public struct Result: Equatable {
        /// The kept part, starting and ending at interpolated points.
        public let track: [RoamHistoryPoint]
        /// Kept window along the original walk, metres from its start.
        public let startMeters: Double
        public let endMeters: Double
        public let totalMeters: Double
    }

    /// Nil when the walk has no usable length (fewer than two points, zero length, a longitude wrap).
    public static func trim(_ track: [RoamHistoryPoint], percent: Int) -> Result? {
        guard track.count >= 2, let lengths = segmentLengths(track) else { return nil }
        let total = lengths.reduce(0, +)
        guard total.isFinite, total > 0 else { return nil }
        let start = total * Double(clamp(percent)) / 100, end = total - start
        var out: [RoamHistoryPoint] = []
        var travelled = 0.0
        for index in 1..<track.count {
            let length = lengths[index - 1], next = travelled + length
            if length > 0, next > start, travelled < end {
                let a = track[index - 1], b = track[index]
                if out.isEmpty {
                    guard let p = point(a, b, (max(start, travelled) - travelled) / length) else { return nil }
                    out.append(p)
                }
                guard let p = point(a, b, (min(end, next) - travelled) / length) else { return nil }
                out.append(p)
            }
            travelled = next
            if travelled >= end { break }
        }
        guard out.count >= 2 else { return nil }
        return Result(track: out, startMeters: start, endMeters: end, totalMeters: total)
    }

    /// A place keeps its coordinates only when its nearest point on the walk lies inside the kept window.
    public static func keepsCoordinates(_ place: RoamHistoryPoint, of track: [RoamHistoryPoint], trim: Result) -> Bool {
        guard let along = distanceAlong(place, track) else { return false }
        return along >= trim.startMeters && along <= trim.endMeters
    }

    /// Metres from the walk's start to the point on the walk nearest to `place` (local flat projection per segment).
    public static func distanceAlong(_ place: RoamHistoryPoint, _ track: [RoamHistoryPoint]) -> Double? {
        guard track.count >= 2, let lengths = segmentLengths(track) else { return nil }
        var best: (gap: Double, along: Double)?
        var travelled = 0.0
        for index in 1..<track.count {
            let a = track[index - 1], b = track[index], length = lengths[index - 1]
            let k = cos(a.lat * .pi / 180)
            let bx = (b.lng - a.lng) * k, by = b.lat - a.lat
            let px = (place.lng - a.lng) * k, py = place.lat - a.lat
            let squared = bx * bx + by * by
            let t = squared > 0 ? min(1, max(0, (px * bx + py * by) / squared)) : 0
            let gap = hypot(px - bx * t, py - by * t)
            if best == nil || gap < best!.gap { best = (gap, travelled + length * t) }
            travelled += length
        }
        return best?.along
    }

    private static func segmentLengths(_ track: [RoamHistoryPoint]) -> [Double]? {
        var lengths: [Double] = []
        for index in 1..<track.count {
            let a = track[index - 1], b = track[index]
            guard abs(b.lng - a.lng) <= 180 else { return nil }
            lengths.append(RoamExperienceMath.distanceMeters(a.coordinate, b.coordinate))
        }
        return lengths
    }

    private static func point(_ a: RoamHistoryPoint, _ b: RoamHistoryPoint, _ fraction: Double) -> RoamHistoryPoint? {
        let f = min(1, max(0, fraction))
        return RoamCoordinate(latitude: a.lat + (b.lat - a.lat) * f, longitude: a.lng + (b.lng - a.lng) * f).map { RoamHistoryPoint(coordinate: $0) }
    }
}

/// 谁能看: 有链接的人 or 只有我. 只有我 never creates a link. The snapshot route takes no audience field and the app cannot
/// limit a link to Moments, so there is no 朋友 choice (owner review on #700).
public enum RoamWalkShareAudience: String, CaseIterable, Equatable, Sendable {
    case withLink, onlyMe
    public var makesLink: Bool { self != .onlyMe }
}

/// Why a walk can only be saved as a picture.
public enum RoamWalkShareImageOnly: Equatable, Sendable {
    case signedOut, noSession, trackExpired

    /// Nil: a link may be made. The track counts as expired when nothing usable is left of it on this phone.
    public static func reason(signedIn: Bool, record: RoamHistoryRecord) -> Self? {
        if !signedIn { return .signedOut }
        guard let id = record.serverSessionID, id > 0 else { return .noSession }
        if RoamWalkShareTrim.trim(record.track, percent: RoamWalkShareTrim.maxPercent) == nil { return .trackExpired }
        return nil
    }
}

/// One share or stop-all, in the mini-program's order. A failed revoke stays marked for the account; the next share
/// retries it first and makes no new link until it worked.
public struct RoamWalkShareFlow {
    public enum Outcome: Equatable { case link(String), imageOnly, revokeStillPending, failed }
    let isPending: () -> Bool
    let setPending: (Bool) -> Void
    let revoke: () async -> Bool
    let publish: (_ trimPercent: Int) async -> RoamShareLinkReason

    public init(isPending: @escaping () -> Bool, setPending: @escaping (Bool) -> Void,
                revoke: @escaping () async -> Bool, publish: @escaping (_ trimPercent: Int) async -> RoamShareLinkReason) {
        self.isPending = isPending; self.setPending = setPending; self.revoke = revoke; self.publish = publish
    }

    public func share(audience: RoamWalkShareAudience, trimPercent: Int) async -> Outcome {
        guard audience.makesLink else { return .imageOnly }
        let percent = RoamWalkShareTrim.clamp(trimPercent)
        return await publishAfterPendingRevoke { await publish(percent) }
    }

    /// The shared "retry first, no new link if it fails" step for every caller that makes a link, including the older
    /// share rows that publish with the fixed clip.
    public func publishAfterPendingRevoke(_ makeLink: () async -> RoamShareLinkReason) async -> Outcome {
        if isPending() {
            guard await revoke() else { return .revokeStillPending }
            setPending(false)
        }
        switch await makeLink() {
        case .ready(let token): return .link(token)
        case .failed, .unavailable: return .failed
        }
    }

    /// 停止分享我的全部足迹 (after the system confirmation). The mark is set before the call so a crash keeps it.
    public func stopAll() async -> Bool {
        setPending(true)
        let ok = await revoke()
        if ok { setPending(false) }
        return ok
    }
}
