import Foundation

/// Only the current authorized nodes response selects gameplay. ACTIVITY/TOPIC
/// entry scope, creator labels and permanent CITY/MAP are separate identities.
public enum PlayGameplayMode: Int, Codable, Equatable, Sendable {
    case cityOrientation = 1
    case freeExploration = 2
    public init?(serverValue: Int?) {
        guard let serverValue, let mode = Self(rawValue: serverValue) else { return nil }
        self = mode
    }
}

/// Store cards retain exact server order and identity. No fixed card count,
/// ordered stop, run clock or local redemption is inferred.
public struct FreeExplorationPresentation: Equatable {
    public let stores: [PlayNode]
    public let redeemed: Int?
    public let total: Int?
    public let isFullyRedeemed: Bool
    public init?(snapshot: PlaySnapshot) {
        guard PlayGameplayMode(serverValue: snapshot.result.mode) == .freeExploration else { return nil }
        stores = snapshot.availability == .registrationRequired ? [] : snapshot.visibleNodes
        if let total = snapshot.result.total, let redeemed = snapshot.displayedDoneCount,
           total > 0, (0...total).contains(redeemed) {
            self.total = total; self.redeemed = redeemed
            isFullyRedeemed = redeemed == total && !stores.isEmpty && stores.allSatisfy(snapshot.isDone)
        } else { self.total = nil; self.redeemed = nil; isFullyRedeemed = false }
    }
    /// Arrival precedes an optional in-store game. Missing game state never
    /// borrows a city-orientation answer/sensor/route-completion command.
    public static func evidenceTask(for node: PlayNode, in snapshot: PlaySnapshot) -> PlayNodeTask? {
        guard snapshot.result.mode == 2, snapshot.availability == .active,
              snapshot.visibleNodes.contains(node), !snapshot.isLocked(node), node.done == false,
              snapshot.route?.isBranch != true else { return nil }
        if node.arrived == false { return .merchantScan }
        if node.arrived == true, node.selfReported == false,
           node.hasGame == false || (node.hasGame == true && node.gameDone == true) { return .merchantPhoto }
        return nil
    }
    public enum StoreState: String, Equatable {
        case unavailable, redeemed, proofRecorded, arrived, available, unknown
        public var titleKey: String { "playFree.store." + rawValue }
    }
    public static func state(of node: PlayNode, in snapshot: PlaySnapshot) -> StoreState {
        guard snapshot.result.mode == 2, snapshot.visibleNodes.contains(node) else { return .unavailable }
        if snapshot.isDone(node) { return .redeemed }
        if snapshot.isLocked(node) { return .unavailable }
        if node.selfReported == true { return .proofRecorded }
        if node.arrived == true { return .arrived }
        return node.done == false ? .available : .unknown
    }
}

/// MP pages/play/utils/fe-story-visit.js:20-23 `visitDateText`: 「11月17日到访」 by the China civil day, whatever the
/// phone's time zone; nil when the time can't be read (the line is then left out).
public enum FreeExplorationVisitDate {
    public static func dayText(_ raw: String?, chinese: Bool) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        guard let zone = TimeZone(identifier: "Asia/Shanghai") else { return nil }
        var date: Date?
        if text.allSatisfy(\.isNumber), let ms = Double(text) {
            date = Date(timeIntervalSince1970: ms / 1000)
        } else {
            for pattern in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd", "yyyy/MM/dd HH:mm:ss", "yyyy/MM/dd"] {
                let parser = DateFormatter()
                parser.calendar = Calendar(identifier: .gregorian)
                parser.locale = Locale(identifier: "en_US_POSIX")
                parser.timeZone = zone
                parser.dateFormat = pattern
                if let parsed = parser.date(from: text) { date = parsed; break }
            }
        }
        guard let date else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.month, .day], from: date)
        guard let month = parts.month, let day = parts.day else { return nil }
        if chinese { return "\(month)月\(day)日" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.timeZone = zone
        formatter.setLocalizedDateFormatFromTemplate("MMMd")
        return formatter.string(from: date)
    }
}

/// MP pages/play/utils/play-open-state.js `resolveOpenState`: the server's three states 营业中 / 即将打烊 / 已打烊 win;
/// without one, `businessTime` gives open / closed by the China clock; an all-day window or an unparseable time shows nothing.
public enum PlayOpenState: Equatable {
    case open(String), soon(String), off(String)
    public var text: String {
        switch self { case .open(let t), .soon(let t), .off(let t): return t }
    }
    public static func resolve(openStatus: String?, businessTime: String?, nowMinutes: Int? = nil) -> PlayOpenState? {
        if let status = openStatus?.trimmingCharacters(in: .whitespaces), !status.isEmpty {
            if status == "营业中" { return .open(status) }
            if status == "即将打烊" { return .soon(status) }
            return .off(status)
        }
        guard let time = businessTime, !time.isEmpty else { return nil }
        if time.range(of: #"^\s*0?0:00\s*[-~—–至]\s*(23:59|24:00)\s*$"#, options: .regularExpression) != nil { return nil }
        guard let match = time.range(of: #"(\d{1,2}):(\d{2})\s*[-~—至]\s*(\d{1,2}):(\d{2})"#, options: .regularExpression) else { return nil }
        let numbers = time[match].split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard numbers.count == 4 else { return nil }
        let start = numbers[0] * 60 + numbers[1], end = numbers[2] * 60 + numbers[3]
        let now: Int
        if let nowMinutes { now = nowMinutes } else {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let parts = calendar.dateComponents([.hour, .minute], from: Date())
            now = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
        let inside = end >= start ? (now >= start && now <= end) : (now >= start || now <= end)
        return inside ? .open(W8Text.t("营业中", "Open")) : .off(W8Text.t("已打烊", "Closed"))
    }
}
