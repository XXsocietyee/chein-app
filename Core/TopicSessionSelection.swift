import Foundation

/// Session choice for a topic is derived only from the already-loaded
/// `TopicDetail.activities`. A ticket has no activity mapping in the current
/// contract, so a ticket identifier is never promoted to an activity identifier.
public enum TopicSessionSelectionResolution: Equatable {
    /// The topic response omitted `activityList`; this is not an empty shelf.
    case missingData
    /// The server explicitly returned an empty activity shelf.
    case empty
    /// Real activities exist, but the host did not inject an activity destination.
    case destinationUnavailable([TopicActivitySummary])
    case ready([TopicActivitySummary])

    public static func resolve(activities: [TopicActivitySummary]?, hasDestination: Bool) -> TopicSessionSelectionResolution {
        guard let activities else { return .missingData }
        guard !activities.isEmpty else { return .empty }
        let rows = sessionRows(activities)
        return hasDestination ? .ready(rows) : .destinationUnavailable(rows)
    }

    /// MP `session-picker/index.js` `sessionRows` (P-18/P-30): the activity the
    /// publisher auto-creates for the topic's whole window (spanning more than a
    /// day) is not a real session, so it is dropped when real sessions exist;
    /// rows are sorted by start time, undated ones last, ties in server order.
    public static func sessionRows(_ activities: [TopicActivitySummary]) -> [TopicActivitySummary] {
        let real = activities.filter { !isWindow($0) }
        let rows = real.isEmpty ? activities : real
        let indexed = Array(rows.enumerated())
        let sorted = indexed.sorted { (lhs: (offset: Int, element: TopicActivitySummary), rhs: (offset: Int, element: TopicActivitySummary)) -> Bool in
            let left = civilSeconds(lhs.element.startDate)
            let right = civilSeconds(rhs.element.startDate)
            if let left, let right, left != right { return left < right }
            if left != nil, right == nil { return true }
            if left == nil, right != nil { return false }
            return lhs.offset < rhs.offset
        }
        return sorted.map { $0.element }
    }

    /// MP `isWindow`: start and end both known and more than 24 h apart.
    public static func isWindow(_ activity: TopicActivitySummary) -> Bool {
        guard let start = civilSeconds(activity.startDate), let end = civilSeconds(activity.endDate) else { return false }
        return end - start > 24 * 3600
    }

    /// Month and day of a window activity's end (MP 「随时可玩 · 至 M.D」); nil for a real session.
    public static func windowEnd(_ activity: TopicActivitySummary) -> (month: Int, day: Int, year: Int)? {
        guard isWindow(activity), let parts = civilParts(activity.endDate) else { return nil }
        return (month: parts[1], day: parts[2], year: parts[0])
    }

    /// `yyyy-MM-dd[ HH:mm[:ss]]` (any separators) read as civil time, no zone shift.
    static func civilParts(_ raw: String?) -> [Int]? {
        guard let raw else { return nil }
        let parts = raw.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard parts.count >= 3, parts[0] >= 1970, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        return parts
    }

    static func civilSeconds(_ raw: String?) -> Double? {
        guard let parts = civilParts(raw) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        var components = DateComponents()
        components.year = parts[0]
        components.month = parts[1]
        components.day = parts[2]
        components.hour = parts.count > 3 ? parts[3] : 0
        components.minute = parts.count > 4 ? parts[4] : 0
        guard components.isValidDate(in: calendar), let date = calendar.date(from: components) else { return nil }
        return date.timeIntervalSince1970
    }

    public var activities: [TopicActivitySummary] {
        switch self {
        case .missingData, .empty: return []
        case .destinationUnavailable(let activities), .ready(let activities): return activities
        }
    }
}

/// Value-owned presentation state for one topic/session sheet.
///
/// The snapshot is captured when the sheet opens. A selection is accepted only
/// once, only while presented, and only for an identifier present in that
/// snapshot. Closing, backgrounding, or an account-scope change discards the
/// snapshot, so a stale response or an identifier from an earlier presentation
/// (including a ticket identifier that happens to be tapped later) cannot open
/// an activity.
public struct TopicSessionSelectionFlow: Equatable {
    public private(set) var isPresented = false
    public private(set) var presentation = 0
    public private(set) var selectedActivityID: Int?
    private var snapshotIDs: [Int] = []
    private var scope: UUID?

    public init() {}

    @discardableResult
    public mutating func open(scope: UUID, activityIDs: [Int]) -> Int {
        guard !isPresented else { return presentation }
        presentation += 1
        self.scope = scope
        snapshotIDs = activityIDs
        selectedActivityID = nil
        isPresented = true
        return presentation
    }

    /// Returns the accepted activity identifier, or nil for a duplicate tap,
    /// a missing destination, a closed/stale presentation, or an identifier
    /// outside the captured snapshot.
    @discardableResult
    public mutating func select(activityID: Int, hasDestination: Bool) -> Int? {
        guard isPresented, hasDestination, selectedActivityID == nil,
              snapshotIDs.contains(activityID) else { return nil }
        selectedActivityID = activityID
        return activityID
    }

    /// Returning from the pushed activity detail re-arms choice within the
    /// same presentation without reopening a previously selected activity.
    public mutating func returnedFromActivity() {
        guard isPresented else { return }
        selectedActivityID = nil
    }

    public mutating func close() {
        isPresented = false
        selectedActivityID = nil
        snapshotIDs = []
    }

    /// Backgrounding discards any pending selection; nothing is replayed on
    /// foregrounding.
    public mutating func backgrounded() { close() }

    /// An account/scope change invalidates the captured snapshot. Returns true
    /// when a presented sheet must be dismissed.
    @discardableResult
    public mutating func scopeChanged(to newScope: UUID) -> Bool {
        guard scope != newScope else { return false }
        let wasPresented = isPresented
        close()
        scope = newScope
        return wasPresented
    }
}
