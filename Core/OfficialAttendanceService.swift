import Foundation
import CoreFoundation

/// Actions dispatched through `/api/official/command` by the `event-attendance` component.
public enum OfficialAttendanceAction: String, CaseIterable, Equatable {
    case attendanceConfig = "attendance-config"
    case attendanceClaim = "attendance-claim"
    case attendanceRotate = "attendance-rotate"
    case attendanceVerify = "attendance-verify"
}

/// MP event-attendance (index.js:53) + utils/team-event-command.js:93-100: an attendee's claim/rotate is a
/// `SIGNUP` command (`/api/official/signup-command`); the organiser's config/verify is an `EVENT` command
/// (`/api/official/command`). Backend TeamEventCommandService.validate only accepts each action in its own domain.
public extension OfficialAttendanceAction {
    var commandPath: String {
        switch self {
        case .attendanceClaim, .attendanceRotate: return "api/official/signup-command"
        case .attendanceConfig, .attendanceVerify: return "api/official/command"
        }
    }
}

public struct OfficialAttendanceSnapshot: Equatable {
    public let dutyState: String
    public let configVersion: Int?
    public let meetingName: String
    public let meetingAddress: String
    public let latitude: Double?
    public let longitude: Double?
    public let phone: String
    public let backupPhone: String
    public let credential: String
    public let checkedAtText: String
    public let activeParticipation: Bool
    /// MP `config.meetingAt / checkinOpenAt / checkinCloseAt`, `serverNow` (epoch ms) and `mine.qrImage / bib`.
    public var meetingAtMs: Double? = nil
    public var checkinOpenAtMs: Double? = nil
    public var checkinCloseAtMs: Double? = nil
    public var serverNowMs: Double? = nil
    public var qrImage: String = ""
    public var bib: String = ""
    /// MP `config.role` / `config.backupRole` (值班岗位 / 备用岗位), `config.dutyStart` / `dutyEnd` (epoch ms, the 值班时段 line)
    /// and the top-level `receiving` / `receivingReason` (shown when the event is not receiving check-ins). Optional; older servers omit them.
    public var role: String = ""
    public var backupRole: String = ""
    public var dutyStartMs: Double? = nil
    public var dutyEndMs: Double? = nil
    public var receiving: Bool? = nil
    public var receivingReason: String = ""
    /// MP `config.publicConfirmed`: the organizer has confirmed the duty phones may be shown.
    public var publicConfirmed: Bool = false

    public init(dutyState: String = "", configVersion: Int? = nil, meetingName: String = "",
                meetingAddress: String = "", latitude: Double? = nil, longitude: Double? = nil,
                phone: String = "", backupPhone: String = "", credential: String = "",
                checkedAtText: String = "", activeParticipation: Bool = false) {
        self.dutyState = dutyState; self.configVersion = configVersion; self.meetingName = meetingName
        self.meetingAddress = meetingAddress; self.latitude = latitude; self.longitude = longitude
        self.phone = phone; self.backupPhone = backupPhone; self.credential = credential
        self.checkedAtText = checkedAtText; self.activeParticipation = activeParticipation
    }

    public init(raw: [String: Any]) {
        let cfg = (raw["config"] as? [String: Any]) ?? [:]
        let mine = (raw["mine"] as? [String: Any]) ?? [:]
        func str(_ d: [String: Any], _ k: String) -> String { (d[k] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }
        func dbl(_ d: [String: Any], _ k: String) -> Double? {
            if let n = d[k] as? NSNumber { return n.doubleValue }
            if let s = d[k] as? String { return Double(s) }
            return nil
        }
        dutyState = str(raw, "dutyState")
        configVersion = (raw["configVersion"] as? NSNumber)?.intValue
        meetingName = str(cfg, "meetingName")
        meetingAddress = str(cfg, "meetingAddress")
        latitude = dbl(cfg, "latitude")
        longitude = dbl(cfg, "longitude")
        phone = str(cfg, "phone")
        backupPhone = str(cfg, "backupPhone")
        credential = str(mine, "credential")
        if let n = mine["checkedAt"] as? NSNumber { checkedAtText = n.stringValue } else { checkedAtText = str(mine, "checkedAt") }
        activeParticipation = (raw["activeParticipation"] as? Bool) ?? false
        meetingAtMs = dbl(cfg, "meetingAt")
        checkinOpenAtMs = dbl(cfg, "checkinOpenAt")
        checkinCloseAtMs = dbl(cfg, "checkinCloseAt")
        serverNowMs = dbl(raw, "serverNow")
        qrImage = str(mine, "qrImage")
        bib = (mine["bib"] as? NSNumber)?.stringValue ?? str(mine, "bib")
        role = str(cfg, "role")
        backupRole = str(cfg, "backupRole")
        dutyStartMs = dbl(cfg, "dutyStart")
        dutyEndMs = dbl(cfg, "dutyEnd")
        receiving = raw["receiving"] as? Bool
        receivingReason = str(raw, "receivingReason")
        if let flag = cfg["publicConfirmed"] as? Bool {
            publicConfirmed = flag
        } else if let number = cfg["publicConfirmed"] as? NSNumber {
            publicConfirmed = number.boolValue
        }
    }
}

/// MP `event-attendance/index.js` `playerView`: the player rows of 集合与联系 and 到场签到 (Beijing time).
public struct OfficialAttendancePlayerView: Equatable {
    public enum CheckinChip: Equatable {
        case done
        case closed
        /// Opens at the given Beijing `HH:mm`.
        case opensAt(String)
        case open
    }

    public struct Checkin: Equatable {
        public let done: Bool
        public let doneAt: String
        public let show: Bool
        public let ok: Bool
        public let chip: CheckinChip
    }

    /// Meeting place name without the 集合 suffix; empty when there is none.
    public let meetName: String
    /// `M/d HH:mm` parts of the meeting time (Beijing), nil when unset.
    public let meetMonth: Int?
    public let meetDay: Int?
    public let meetTime: String
    public let canNavigate: Bool
    public let hostName: String
    public let phone: String
    public let checkin: Checkin?

    public init(snapshot s: OfficialAttendanceSnapshot, contact: OfficialPlayContact?, now: Date = Date()) {
        meetName = s.meetingName
        if !s.meetingName.isEmpty, let at = s.meetingAtMs, let parts = Self.beijingParts(at) {
            meetMonth = parts.month; meetDay = parts.day; meetTime = parts.time
        } else {
            meetMonth = nil; meetDay = nil; meetTime = ""
        }
        canNavigate = s.latitude != nil && s.longitude != nil
        hostName = contact?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        phone = contact?.phone ?? ""
        let nowMs = s.serverNowMs ?? now.timeIntervalSince1970 * 1000
        if s.activeParticipation, let open = s.checkinOpenAtMs {
            let done = !s.checkedAtText.isEmpty
            let before = nowMs < open
            let closed = !done && (s.checkinCloseAtMs.map { nowMs >= $0 } ?? false)
            let chip: CheckinChip
            if done { chip = .done } else if closed { chip = .closed } else if before { chip = .opensAt(Self.beijingParts(open)?.time ?? "") } else { chip = .open }
            checkin = Checkin(done: done, doneAt: done ? Self.clock(s.checkedAtText) : "", show: !done && !closed,
                              ok: done || (!before && !closed), chip: chip)
        } else {
            checkin = nil
        }
    }

    /// MP `hm`: epoch ms, or a date-time string read as Beijing time when it has no zone.
    public static func clock(_ value: String) -> String {
        if let ms = Double(value) { return beijingParts(ms)?.time ?? "" }
        let text = value.replacingOccurrences(of: " ", with: "T")
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) { return beijingParts(date.timeIntervalSince1970 * 1000)?.time ?? "" }
        let local = DateFormatter()
        local.locale = Locale(identifier: "en_US_POSIX")
        local.timeZone = TimeZone(secondsFromGMT: 8 * 3600)
        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm"] {
            local.dateFormat = format
            if let date = local.date(from: text) { return beijingParts(date.timeIntervalSince1970 * 1000)?.time ?? "" }
        }
        return ""
    }

    /// Organizer form wire text (MP `datetime-local`): epoch ms as Beijing `yyyy-MM-ddTHH:mm`.
    public static func beijingStamp(_ ms: Double) -> String {
        beijingStampFormatter().string(from: Date(timeIntervalSince1970: ms / 1000))
    }

    /// Reads organizer form text back; nil unless it is exactly a Beijing `yyyy-MM-ddTHH:mm` stamp.
    public static func beijingStampDate(_ text: String) -> Date? {
        guard let date = beijingStampFormatter().date(from: text),
              beijingStamp(date.timeIntervalSince1970 * 1000) == text else { return nil }
        return date
    }

    private static func beijingStampFormatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 8 * 3600)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return formatter
    }

    static func beijingParts(_ ms: Double) -> (month: Int, day: Int, time: String)? {
        guard ms.isFinite else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        guard let zone = TimeZone(secondsFromGMT: 8 * 3600) else { return nil }
        calendar.timeZone = zone
        let c = calendar.dateComponents([.month, .day, .hour, .minute], from: Date(timeIntervalSince1970: ms / 1000))
        guard let month = c.month, let day = c.day, let hour = c.hour, let minute = c.minute else { return nil }
        return (month, day, String(format: "%02d:%02d", hour, minute))
    }
}

public struct OfficialPlayContact: Equatable {
    public let name: String
    public let phone: String
    public init(name: String, phone: String) { self.name = name; self.phone = phone }
}

@MainActor
public final class OfficialAttendanceService {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport

    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration
        self.transport = transport
    }

    public func fetchAttendance(eventID: Int, organizer: Bool, token: String?) async throws -> OfficialAttendanceSnapshot {
        guard eventID > 0 else { throw OfficialOrganizerFailure.invalid }
        guard let token, AuthRequestBuilder.isValidToken(token) else { throw OfficialOrganizerFailure.unauthorized }
        let suffix = organizer ? "manage" : ""
        let path = suffix.isEmpty ? "api/official/events/\(eventID)/attendance" : "api/official/events/\(eventID)/attendance/manage"
        var req = URLRequest(url: configuration.baseURL.appendingPathComponent(path))
        req.httpMethod = "GET"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(token, forHTTPHeaderField: "Authorization")
        let (data, status) = try await transport.send(req)
        if status == 401 || status == 403 { throw OfficialOrganizerFailure.unauthorized }
        guard (200..<300).contains(status),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let code = (root["code"] as? NSNumber)?.intValue, code == 200,
              let payload = root["data"] as? [String: Any] else { throw OfficialOrganizerFailure.network }
        return OfficialAttendanceSnapshot(raw: payload)
    }

    public func fetchContact(activityID: Int, token: String?) async -> OfficialPlayContact? {
        guard activityID > 0, let token, AuthRequestBuilder.isValidToken(token),
              var components = URLComponents(url: configuration.baseURL.appendingPathComponent("api/play/contact"), resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.queryItems = [URLQueryItem(name: "activityId", value: String(activityID))]
        guard let url = components.url else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(token, forHTTPHeaderField: "Authorization")
        guard let (data, status) = try? await transport.send(req), (200..<300).contains(status),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (root["code"] as? NSNumber)?.intValue == 200,
              let payload = root["data"] as? [String: Any] else { return nil }
        let phone = (payload["phone"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let name = (payload["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !phone.isEmpty else { return nil }
        return OfficialPlayContact(name: name, phone: phone)
    }

    public func sendCommand(eventID: Int, action: OfficialAttendanceAction, fields: [String: String] = [:],
                            token: String?, requestId: String = OfficialOrganizerCommand.newRequestID()) async throws -> OfficialOrganizerReceipt? {
        guard eventID > 0 else { throw OfficialOrganizerFailure.invalid }
        guard let token, AuthRequestBuilder.isValidToken(token) else { throw OfficialOrganizerFailure.unauthorized }
        var body = fields
        if action == .attendanceVerify {
            // Backend TeamEventCommand field is `credentialCode`; a `credential` key from a caller is carried over
            // so the request never goes out without the code (MP sends `{credentialCode: code}`, index.js:153).
            let code = (fields["credentialCode"] ?? fields["credential"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard code.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil else { throw OfficialOrganizerFailure.invalid }
            body.removeValue(forKey: "credential")
            body["credentialCode"] = code
        }
        body["targetId"] = String(eventID)
        body["action"] = action.rawValue
        body["requestId"] = requestId
        var req = URLRequest(url: configuration.baseURL.appendingPathComponent(action.commandPath))
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(token, forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
        let (data, status) = try await transport.send(req)
        if status == 401 || status == 403 { throw OfficialOrganizerFailure.unauthorized }
        guard (200..<300).contains(status),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let code = root["code"] as? NSNumber, CFGetTypeID(code) != CFBooleanGetTypeID() else { return nil }
        guard code.intValue == 200 else {
            // A clear refusal (ApiOfficialEventController `error("无官方发布权限")`, TeamEventCommandService.validate
            // `命令参数无效`, both before the request is registered) keeps the server's sentence. INTERNAL_ERROR,
            // UPSTREAM_UNAVAILABLE and `retryable` (GlobalExceptionHandler `unexpected`) prove nothing: unknown.
            if let refusal = OfficialAttendanceCommandRefusal(envelope: root) { throw refusal }
            return nil
        }
        return Self.receipt(root["data"], requestId: requestId)
    }

    /// ApiOfficialEventController.command answers `AjaxResult.success(receipt)`: `data` is the receipt itself
    /// (`requestId`, `state`, `message`). An older `data.receipt` wrapper is still read. Another request id is no receipt.
    nonisolated static func receipt(_ data: Any?, requestId: String) -> OfficialOrganizerReceipt? {
        guard let body = data as? [String: Any] else { return nil }
        let receipt = (body["receipt"] as? [String: Any]) ?? body
        guard let rid = receipt["requestId"] as? String, rid == requestId,
              let stateRaw = receipt["state"] as? String,
              let state = OfficialOrganizerReceipt.State(rawValue: stateRaw) else { return nil }
        return OfficialOrganizerReceipt(requestId: rid, state: state, message: (receipt["message"] as? String) ?? "")
    }
}

/// The server refused an attendance command before it registered it (HTTP 200, `code` not 200, no infrastructure mark).
/// `message` is the server's `msg` as sent; the page decides whether it may show it.
public struct OfficialAttendanceCommandRefusal: Error, Equatable {
    public let message: String?

    public init(message: String?) { self.message = message }

    /// Nil for an answer that does not prove a refusal: INTERNAL_ERROR, UPSTREAM_UNAVAILABLE or `retryable` true.
    public init?(envelope root: [String: Any]) {
        let errorCode = root["errorCode"] as? String
        if errorCode == "INTERNAL_ERROR" || errorCode == "UPSTREAM_UNAVAILABLE" { return nil }
        if (root["retryable"] as? Bool) == true { return nil }
        let text = (root["msg"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        message = text.isEmpty ? nil : text
    }
}

/// MP `event-attendance` `navigate()` (index.js:16, :156-160): the attendance meeting point is stored as WGS-84,
/// so it is converted to GCJ-02 once (the map datum the MP's `wx.openLocation` and the app's other map hand-offs use)
/// before the system map opens; outside China the conversion leaves the point unchanged.
public enum OfficialAttendanceDirections {
    public static func coordinate(_ snapshot: OfficialAttendanceSnapshot) -> RoamCoordinate? {
        guard let lat = snapshot.latitude, let lng = snapshot.longitude,
              let raw = RoamCoordinate(latitude: lat, longitude: lng) else { return nil }
        let center = RuntimeLocationProjection.MapCenter(coordinate: raw, datum: .wgs84)
        guard let projected = try? RuntimeLocationProjection.gcj02MapCenter(center) else { return raw }
        return projected.coordinate
    }

    /// `maps://?ll=<gcj02>&q=<name or address>&z=16` (MP `scale: 16`); nil without coordinates (row disabled).
    public static func mapsURL(_ snapshot: OfficialAttendanceSnapshot) -> URL? {
        guard let point = coordinate(snapshot) else { return nil }
        let label = snapshot.meetingName.isEmpty ? snapshot.meetingAddress : snapshot.meetingName
        var parts = URLComponents()
        parts.scheme = "maps"
        parts.host = ""
        parts.queryItems = [URLQueryItem(name: "ll", value: "\(point.latitude),\(point.longitude)"),
                            URLQueryItem(name: "q", value: label),
                            URLQueryItem(name: "z", value: "16")]
        return parts.url
    }
}
