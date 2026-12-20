import Foundation

/// Read-only station hints. Only the server can accept evidence or grant rewards.
public struct QuestStationTrigger {
    public enum Method: Hashable { case gps, indoor, scan, manual }
    public enum Refusal: Equatable {
        case unavailable, outOfOrder, invalidRule, clockUnavailable, notStarted, ended
        case attemptsExhausted, methodUnavailable, invalidLocation, datumMismatch
        case speedRequired, staleLocation, accuracyLow, tooFar, headingRequired, wrongDirection
    }
    public enum Hint: Equatable {
        case canAttempt(Method)
        case refused(Refusal)
    }

    public let nodeID: Int
    public let ordered: Bool
    public let methods: Set<Method>
    public var startsAt: Date?
    public var endsAt: Date?
    public var attemptLimit: Int?
    public var gps: (datum: RoamDeviceFix.Datum, radiusMeters: Double, maxAccuracyMeters: Double)?
    public var minimumSpeed: Double?
    public var direction: (bearing: Double, tolerance: Double)?

    public init(nodeID: Int, ordered: Bool, methods: Set<Method>) {
        self.nodeID = nodeID
        self.ordered = ordered
        self.methods = methods
    }

    /// Supply server progress explicitly. Device time only measures fix age.
    public func hint(in snapshot: PlaySnapshot, method: Method, attempts: Int, nextNodeID: Int? = nil,
                     clock: (anchor: ServerClockAnchor, uptime: TimeInterval)? = nil,
                     fix: RoamDeviceFix? = nil, deviceNow: Date? = nil, heading: Double? = nil, speed: Double? = nil) -> Hint {
        guard snapshot.availability == .active, snapshot.result.leadSpectator != true, let node = snapshot.visibleNodes.first(where: { $0.id == nodeID }),
              node.done == false, !snapshot.isDone(node), !snapshot.isLocked(node) else { return .refused(.unavailable) }
        if ordered && nextNodeID != nodeID { return .refused(.outOfOrder) }
        guard attempts >= 0 else { return .refused(.invalidRule) }
        if let limit = attemptLimit {
            guard limit >= 0 else { return .refused(.invalidRule) }
            if attempts >= limit { return .refused(.attemptsExhausted) }
        }
        if startsAt != nil || endsAt != nil {
            if let start = startsAt, !start.timeIntervalSinceReferenceDate.isFinite { return .refused(.invalidRule) }
            if let end = endsAt, !end.timeIntervalSinceReferenceDate.isFinite { return .refused(.invalidRule) }
            if let startsAt, let endsAt, startsAt >= endsAt { return .refused(.invalidRule) }
            guard let clock, clock.anchor.uptime >= 0, clock.uptime.isFinite,
                  let now = clock.anchor.serverNow(uptime: clock.uptime),
                  now.timeIntervalSinceReferenceDate.isFinite else { return .refused(.clockUnavailable) }
            if let start = startsAt, now < start { return .refused(.notStarted) }
            if let end = endsAt, now >= end { return .refused(.ended) }
        }
        guard methods.contains(method), node.visitCheck != .online,
              (node.needScan != true && node.visitCheck != .scan) || method == .scan else {
            return .refused(.methodUnavailable)
        }
        // Alternatives require an explicit selection and never attest GPS arrival.
        guard method == .gps else {
            guard method != .manual || node.needGPS != true else { return .refused(.methodUnavailable) }
            return .canAttempt(method)
        }
        if let minimumSpeed {
            guard minimumSpeed.isFinite, minimumSpeed >= 0 else { return .refused(.invalidRule) }
            guard let speed, speed.isFinite, speed >= minimumSpeed else { return .refused(.speedRequired) }
        }
        guard let gps, gps.radiusMeters.isFinite, gps.radiusMeters > 0,
              gps.maxAccuracyMeters.isFinite, gps.maxAccuracyMeters >= 0 else { return .refused(.invalidRule) }
        guard let fix, fix.simulatedBySoftware != true, let deviceNow, let lat = node.latitude, let lng = node.longitude,
              RoamCoordinate(latitude: lat, longitude: lng) != nil else { return .refused(.invalidLocation) }
        guard gps.datum == .gcj02, fix.datum == gps.datum else { return .refused(.datumMismatch) }
        do {
            try PlayLocationMeasurement.validate(accuracyMeters: fix.accuracyMeters, measuredAt: fix.measuredAt, now: deviceNow)
        } catch { return .refused(.staleLocation) }
        guard fix.accuracyMeters <= gps.maxAccuracyMeters else { return .refused(.accuracyLow) }
        let distance = PlayArrivalPolicy.distanceMeters(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude,
                                                        toLatitude: lat, toLongitude: lng)
        guard distance <= gps.radiusMeters else { return .refused(.tooFar) }
        if let direction {
            guard (0..<360).contains(direction.bearing), (0...180).contains(direction.tolerance) else {
                return .refused(.invalidRule)
            }
            guard let heading, (0..<360).contains(heading) else { return .refused(.headingRequired) }
            guard PlayWalkingSync.angleDiff(heading, direction.bearing) <= direction.tolerance else {
                return .refused(.wrongDirection)
            }
        }
        return .canAttempt(.gps)
    }
}
