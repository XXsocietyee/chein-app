import Foundation

// MARK: - station-codes: rules (no SwiftUI, unit-tested in StationCodesTests)
//
// `station-codes` (proto/pages/zz-bets-clubs/zz-station-codes.js, spec handoff/ui2-1222/r3-phones.html #pr):
// print the QR code of every station of a club session, then check on site that each one is on the right door.
// A code is `CHEIN-` + 3 to 24 capital letters or digits (the studio engine's scan-game format,
// `StudioKitRules.validScanCode`). It holds nothing else: no answer, no link, no name.

public enum StationCodesFormat {
    public static let prefix = "CHEIN-"

    /// `CHEIN-` followed by 3 to 24 of A–Z / 0–9, nothing else.
    public static func isValid(_ code: String) -> Bool {
        guard code.hasPrefix(prefix) else { return false }
        let suffix = code.utf8.dropFirst(prefix.utf8.count)
        guard (3...24).contains(suffix.count) else { return false }
        return suffix.allSatisfy { (65...90).contains($0) || (48...57).contains($0) }
    }

    /// What the letters typed under a code become: upper case, no spaces, the prefix optional.
    public static func normalized(_ typed: String) -> String {
        let compact = typed.uppercased().filter { !$0.isWhitespace }
        guard !compact.isEmpty else { return "" }
        return compact.hasPrefix(prefix) ? compact : prefix + compact
    }
}

public enum StationCodesRules {
    /// The read follows the session and the signed-in account (`me`: the host's profile, so a switch re-renders).
    public static func readKey(sessionID: Int?, account: String, me: String?) -> String {
        "\(sessionID.map(String.init) ?? "-")|\(account)|\(me ?? "")"
    }
}

/// The title in English: "1 code, 1 sheet", "4 codes, 2 sheets".
public enum StationCodesCount {
    public static func english(codes: Int, sheets: Int) -> String {
        "\(codes) \(codes == 1 ? "code" : "codes"), \(sheets) \(sheets == 1 ? "sheet" : "sheets")"
    }
}

/// 一页四张 / 一张一页 / 小贴纸, on A4.
public enum StationCodesSize: String, CaseIterable, Sendable, Hashable {
    case four
    case one
    case stickers

    public var perSheet: Int {
        switch self {
        case .four: return 4
        case .one: return 1
        case .stickers: return 12
        }
    }

    public var columns: Int {
        switch self {
        case .four: return 2
        case .one: return 1
        case .stickers: return 3
        }
    }

    public var rows: Int { perSheet / columns }

    /// Side of the printed code in millimetres, quiet zone of four modules included.
    /// Stickers: 44 mm, so even the smallest symbol (21 modules of 29) is 31.9 mm without its quiet zone.
    public var codeMillimetres: Double {
        switch self {
        case .four: return 66
        case .one: return 150
        case .stickers: return 44
        }
    }

    /// Sheets of paper for `count` codes (0 codes → 0 sheets).
    public func sheets(for count: Int) -> Int {
        count > 0 ? (count + perSheet - 1) / perSheet : 0
    }

    /// Where the code at `index` (in station order) sits: sheet, column and row.
    public func cell(of index: Int) -> (sheet: Int, column: Int, row: Int) {
        let slot = index % perSheet
        return (index / perSheet, slot % columns, slot / columns)
    }
}

public struct StationCodesStation: Sendable, Equatable, Identifiable, Hashable {
    /// The server's station (node) id.
    public let id: String
    /// 1-based position in the session's route.
    public let number: Int
    public let name: String
    public let code: String

    public init(id: String, number: Int, name: String, code: String) {
        self.id = id
        self.number = number
        self.name = name
        self.code = code
    }
}

/// Who the viewer is in the club that runs the session. Only the host and admins with the director right may open the page.
public enum StationCodesRole: Sendable, Equatable {
    case host
    case admin(director: Bool)
    case other

    var grants: Set<L09DeskGrant> {
        switch self {
        case .host: return [.owner]
        case .admin(let director): return [.admin(director: director)]
        case .other: return [.member]
        }
    }

    public var mayManage: Bool { L09DeskAccess.canDirect(grants) }
}

public struct StationCodesSet: Sendable, Equatable {
    public let sessionID: Int
    public let sessionName: String
    public let stations: [StationCodesStation]
    public let role: StationCodesRole

    public init(sessionID: Int, sessionName: String, stations: [StationCodesStation], role: StationCodesRole) {
        self.sessionID = sessionID
        self.sessionName = sessionName
        self.stations = stations
        self.role = role
    }
}

/// The codes that go on paper: every station that was not left out, in route order.
public enum StationCodesPrintList {
    public static func stations(_ all: [StationCodesStation], leftOut: Set<String>) -> [StationCodesStation] {
        all.filter { !leftOut.contains($0.id) }
    }

    /// The pages: `size.perSheet` codes each, the last one possibly short.
    public static func pages(_ all: [StationCodesStation], leftOut: Set<String>, size: StationCodesSize) -> [[StationCodesStation]] {
        let list = stations(all, leftOut: leftOut)
        return stride(from: 0, to: list.count, by: size.perSheet).map { Array(list[$0..<min($0 + size.perSheet, list.count)]) }
    }
}

// MARK: - check on site

/// What one scan at a station means.
public enum StationCodesVerdict: Sendable, Equatable {
    /// 贴对了.
    case right
    /// 贴错门了: the code of station `found` (index) hangs here; swap stations `swap.0` and `swap.1` (1-based, ascending).
    case wrongDoor(found: Int, swap: (Int, Int))
    /// A code in our format from another session.
    case otherSession
    /// One of this session's codes that 换一套码 replaced.
    case oldSet
    /// Not a station code at all.
    case notOurs

    public static func == (lhs: StationCodesVerdict, rhs: StationCodesVerdict) -> Bool {
        switch (lhs, rhs) {
        case (.right, .right), (.otherSession, .otherSession), (.oldSet, .oldSet), (.notOurs, .notOurs): return true
        case let (.wrongDoor(a, s), .wrongDoor(b, t)): return a == b && s.0 == t.0 && s.1 == t.1
        default: return false
        }
    }

    public var isRight: Bool { self == .right }
}

public enum StationCodesJudge {
    /// What the code `scanned`, read at the door of `stations[index]`, means.
    public static func verdict(_ scanned: String, at index: Int, stations: [StationCodesStation], replaced: Set<String> = []) -> StationCodesVerdict {
        let code = scanned.trimmingCharacters(in: .whitespacesAndNewlines)
        guard StationCodesFormat.isValid(code) else { return .notOurs }
        guard stations.indices.contains(index) else { return .otherSession }
        if stations[index].code == code { return .right }
        if let found = stations.firstIndex(where: { $0.code == code }) {
            let a = stations[index].number, b = stations[found].number
            return .wrongDoor(found: found, swap: (min(a, b), max(a, b)))
        }
        return replaced.contains(code) ? .oldSet : .otherSession
    }
}

/// The results of one walk past the doors. Kept on the device only: the server has no field for it.
public struct StationCodesCheck: Sendable, Equatable {
    public private(set) var results: [String: StationCodesVerdict] = [:]
    /// The station whose latest result is a problem the header talks about.
    public private(set) var focus: String?

    public init() {}

    public mutating func record(_ verdict: StationCodesVerdict, for stationID: String, in stations: [StationCodesStation]) {
        results[stationID] = verdict
        if verdict.isRight {
            // Only this station's result changes; the other door of a swapped pair stays as it was until it is scanned.
            // The header moves on to the next station that still has a problem, if any.
            focus = stations.first { results[$0.id].map { !$0.isRight } ?? false }?.id
        } else {
            focus = stationID
        }
    }

    /// Before a station is scanned again its old problem is cleared (the person fixed the door first).
    public mutating func clear(_ stationID: String, in stations: [StationCodesStation]) {
        results[stationID] = nil
        if focus == stationID { focus = stations.first { results[$0.id].map { !$0.isRight } ?? false }?.id }
    }

    public func rightCount(_ stations: [StationCodesStation]) -> Int {
        stations.filter { results[$0.id]?.isRight == true }.count
    }

    /// 贴完了 is active only when every station is right.
    public func allRight(_ stations: [StationCodesStation]) -> Bool {
        !stations.isEmpty && rightCount(stations) == stations.count
    }
}
