import CheinDesign
import CheinRoute
import Foundation

// ui-1 lane st-devices (design/ui1-1222 · ui1-settings phone B1) — 登录的设备, page id `signed-in-devices`.
// The app registers `SignedInDevicesData` (App/CheinDataSignedInDevicesLive.swift) on top of
// `POST /api/session/devices/list | revoke | revoke-others` (backend draft, not live). Without a provider the page
// shows its "not offered" state in Release and the prototype sample in DEBUG / previews / CheinHost only.
// There is no location: none is read or shown.

public enum SignedInDeviceKind: Sendable, Equatable {
    case app
    case miniProgram
    case unknown
}

/// One server session (`devices[]`).
public struct SignedInDevice: Sendable, Equatable, Identifiable {
    public let id: String
    /// Market name sent at sign-in (`iPhone 17`); nil → 未知设备.
    public let name: String?
    public let kind: SignedInDeviceKind
    public let system: String?
    public let signedInAt: Date?
    /// To the hour.
    public let lastActiveAt: Date?
    public let current: Bool

    public init(id: String, name: String?, kind: SignedInDeviceKind, system: String?, signedInAt: Date?, lastActiveAt: Date?, current: Bool) {
        self.id = id
        self.name = name
        self.kind = kind
        self.system = system
        self.signedInAt = signedInAt
        self.lastActiveAt = lastActiveAt
        self.current = current
    }
}

public enum SignedInDevicesRead: Sendable, Equatable {
    case loaded([SignedInDevice])
    case signedOut
    /// The server or the app's route gate does not offer the feature: never an error on screen.
    case unavailable
    case rateLimited
    case failed
}

public enum SignedInDevicesRevoke: Sendable, Equatable {
    /// How many sessions ended.
    case revoked(Int)
    /// `SESSION_DEVICE_NOT_FOUND`: already gone; the page reads the list again.
    case notFound
    case rateLimited
    case signedOut
    case unavailable
    case failed
}

@MainActor public protocol SignedInDevicesData: AnyObject {
    var isSignedIn: Bool { get }
    func devicesList() async -> SignedInDevicesRead
    func devicesRevoke(deviceID: String) async -> SignedInDevicesRevoke
    func devicesRevokeOthers() async -> SignedInDevicesRevoke
}

// MARK: Rules (pure, unit-tested)

/// One row under 其他设备: an app or unknown session, or every mini-program session merged into one.
public struct SignedInDevicesRow: Sendable, Equatable, Identifiable {
    public let id: String
    public let kind: SignedInDeviceKind
    public let name: String?
    /// Every session this row signs out (several for the merged mini-program row).
    public let deviceIDs: [String]
    public let lastActiveAt: Date?

    public var count: Int { deviceIDs.count }
}

public enum SignedInDevicesModel {
    public static let miniProgramRowID = "mini-program"

    /// This phone (the server's `current`, else none) and the other rows in server order; the merged mini-program
    /// row sits where its first session was and carries the latest activity.
    public static func split(_ devices: [SignedInDevice]) -> (current: SignedInDevice?, rows: [SignedInDevicesRow]) {
        let current = devices.first(where: \.current)
        var rows: [SignedInDevicesRow] = []
        var miniIDs: [String] = []
        var miniLast: Date?
        var miniIndex: Int?
        for device in devices where !device.current {
            if device.kind == .miniProgram {
                if miniIndex == nil { miniIndex = rows.count }
                miniIDs.append(device.id)
                if let last = device.lastActiveAt, miniLast.map({ last > $0 }) ?? true { miniLast = last }
            } else {
                // The icon follows the name: a named session is a phone, a nameless one is 未知设备.
                rows.append(SignedInDevicesRow(id: device.id, kind: device.name == nil ? .unknown : .app, name: device.name,
                                               deviceIDs: [device.id], lastActiveAt: device.lastActiveAt))
            }
        }
        if let miniIndex {
            rows.insert(SignedInDevicesRow(id: miniProgramRowID, kind: .miniProgram, name: nil, deviceIDs: miniIDs, lastActiveAt: miniLast),
                        at: miniIndex)
        }
        return (current, rows)
    }

    /// A list is usable only when it holds this phone: the session reading it is always signed in, so an empty list
    /// or one without `current` is a bad answer and the page says it couldn't load (with 重试), never "no devices".
    public static func isUsable(_ devices: [SignedInDevice]) -> Bool {
        devices.contains(where: \.current)
    }

    /// The number the settings row shows (this phone plus each row), as the design's 登录的设备 4.
    public static func rowCount(_ devices: [SignedInDevice]) -> Int {
        let parts = split(devices)
        return parts.rows.count + (parts.current == nil ? 0 : 1)
    }

    public static func name(_ row: SignedInDevicesRow) -> CheinCopy {
        switch row.kind {
        case .miniProgram: CheinCopy(zh: "微信小程序", en: "WeChat mini program")
        case .app, .unknown: row.name.map { CheinCopy(zh: $0, en: $0) } ?? unknownName
        }
    }

    public static let unknownName = CheinCopy(zh: "未知设备", en: "Unknown device")

    /// `3 次登录 · 昨天` for a merged row, else the time alone; nil when there is nothing to say.
    public static func detail(_ row: SignedInDevicesRow, now: Date, calendar: Calendar) -> CheinCopy? {
        let time = row.lastActiveAt.map { since($0, now: now, calendar: calendar) }
        guard row.kind == .miniProgram, row.count > 1 else { return time }
        let count = CheinCopy(zh: "\(row.count) 次登录", en: "\(row.count) sign-ins")
        guard let time else { return count }
        return CheinCopy(zh: "\(count.zh) · \(time.zh)", en: "\(count.en) · \(time.en)")
    }

    /// Hours, then 昨天, then the date (with the year when it is not this year). The server sends the hour only,
    /// so nothing finer than an hour is shown; a time ahead of the phone's clock reads as within the hour.
    public static func since(_ date: Date, now: Date, calendar: Calendar) -> CheinCopy {
        let hours = Int(now.timeIntervalSince(date) / 3600)
        let startNow = calendar.startOfDay(for: now)
        let startThen = calendar.startOfDay(for: date)
        let days = calendar.dateComponents([.day], from: startThen, to: startNow).day ?? 0
        if hours < 1 { return CheinCopy(zh: "1 小时内", en: "Within the hour") }
        if days <= 0 { return CheinCopy(zh: "\(hours) 小时前", en: "\(hours) h ago") }
        if days == 1 { return CheinCopy(zh: "昨天", en: "Yesterday") }
        return day(date, now: now, calendar: calendar)
    }

    /// `12月2日` / `Dec 2`, with the year when it is not this year.
    public static func day(_ date: Date, now: Date, calendar: Calendar) -> CheinCopy {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let thisYear = calendar.component(.year, from: now)
        let year = parts.year ?? thisYear
        let month = parts.month ?? 1
        let dayOfMonth = parts.day ?? 1
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let en = "\(months[max(0, min(11, month - 1))]) \(dayOfMonth)" + (year == thisYear ? "" : ", \(year)")
        let zh = (year == thisYear ? "" : "\(year)年") + "\(month)月\(dayOfMonth)日"
        return CheinCopy(zh: zh, en: en)
    }

    /// This phone's lines for the header and its single VoiceOver label (name, system, signed-in date, 这台手机).
    public static func currentLines(_ device: SignedInDevice, now: Date, calendar: Calendar) -> [CheinCopy] {
        var lines = [device.name.map { CheinCopy(zh: $0, en: $0) } ?? unknownName]
        if let system = device.system { lines.append(CheinCopy(zh: system, en: system)) }
        if let signed = device.signedInAt {
            let date = day(signed, now: now, calendar: calendar)
            lines.append(CheinCopy(zh: "\(date.zh)登录", en: "Signed in \(date.en)"))
        }
        lines.append(thisPhone)
        return lines
    }

    public static let thisPhone = CheinCopy(zh: "这台手机", en: "This phone")

    /// The merged mini-program row's 退出: each session one after the other, stopping at the first failure.
    /// `notFound` counts as signed out (the session is already gone). Returns the ids that ended and, when it
    /// stopped early, the failure and how many sessions are left.
    public static func revokeEach(
        _ ids: [String],
        revoke: (String) async -> SignedInDevicesRevoke
    ) async -> (ended: [String], stopped: SignedInDevicesRevoke?, left: Int) {
        var ended: [String] = []
        for (index, id) in ids.enumerated() {
            let result = await revoke(id)
            switch result {
            case .revoked, .notFound:
                ended.append(id)
            case .rateLimited, .signedOut, .unavailable, .failed:
                return (ended, result, ids.count - index)
            }
        }
        return (ended, nil, 0)
    }

    /// The honest line after a merged sign-out stopped early.
    public static func leftLine(_ left: Int, because failure: SignedInDevicesRevoke) -> CheinCopy {
        if failure == .rateLimited {
            return CheinCopy(zh: "操作太频繁，还有 \(left) 个小程序登录没有退出，请稍后再试",
                             en: "Too many tries. \(left) mini-program sign-in\(left == 1 ? "" : "s") still active. Try again in a minute.")
        }
        return CheinCopy(zh: "还有 \(left) 个小程序登录没有退出，请重试",
                         en: "\(left) mini-program sign-in\(left == 1 ? "" : "s") still active. Try again.")
    }
}

#if DEBUG
/// Prototype sample (proto member/zzzzz-ui1-st-devices.js): previews, CheinHost and DEBUG builds without a provider.
enum SignedInDevicesSample {
    static func devices(now: Date) -> [SignedInDevice] {
        let hour: TimeInterval = 3600
        return [
            SignedInDevice(id: "d-this", name: "iPhone 17", kind: .app, system: "iOS 27.0", signedInAt: now.addingTimeInterval(-20 * 24 * hour), lastActiveAt: now, current: true),
            SignedInDevice(id: "d-15", name: "iPhone 15", kind: .app, system: "iOS 26.2", signedInAt: nil, lastActiveAt: now.addingTimeInterval(-3 * hour), current: false),
            SignedInDevice(id: "mp-1", name: nil, kind: .miniProgram, system: nil, signedInAt: nil, lastActiveAt: now.addingTimeInterval(-24 * hour), current: false),
            SignedInDevice(id: "mp-2", name: nil, kind: .miniProgram, system: nil, signedInAt: nil, lastActiveAt: now.addingTimeInterval(-72 * hour), current: false),
            SignedInDevice(id: "mp-3", name: nil, kind: .miniProgram, system: nil, signedInAt: nil, lastActiveAt: now.addingTimeInterval(-240 * hour), current: false),
            SignedInDevice(id: "d-x", name: nil, kind: .unknown, system: nil, signedInAt: nil, lastActiveAt: now.addingTimeInterval(-21 * 24 * hour), current: false)
        ]
    }
}
#endif
