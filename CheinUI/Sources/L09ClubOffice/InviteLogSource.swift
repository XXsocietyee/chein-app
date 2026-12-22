import CheinDesign
import CheinRoute
import Foundation

// MARK: - invite-log · data seam
//
// Same pattern as `L09ClubOfficeData`: the lane declares what it needs in its own value types, the app registers a live
// implementation (`CheinData.register(InviteLogSource.self, …)`) built from the Core readers it already has:
// - history: `POST api/coop/list` (`CooperationService.invitations`), the 发出的 rows of the session's topic grouped by
//   `supplyStationId` (the mini-program 导演台 opens the same list: `/pages/coop/list/index?tab=sent&topicId=`);
// - withdraw: `POST api/coop/handle {id, status: 3}` (`CoopFlowMutation.handle(inviteID:action: .cancel, reason:)`),
//   allowed by the server only for the sender while the invitation is still 待确认;
// - remind: the server has no route. `inviteLogRemindOpen` stays false and the page offers no 再提醒一次.
// - 找一家 / 再找一家: the director's merchant picker, opened with the session and the station
//   (`club-director?state=merchant-invite&topicId=&stationId=`). `DirectorScreen` does not read them yet, so a live app
//   keeps `inviteLogPickerOpen` false until it does: the host is never sent to a sample picker.
// When nothing is registered: CheinHost / previews / tests show the samples below (Debug only); a Release build shows
// the not-open state with a way back. No sample ever reaches a signed-in account.

/// Outcome of a write. The page shows a success only for `.done`.
public enum InviteLogWriteResult: Sendable, Equatable {
    case done
    /// The server refused (already handled, not the sender, …): the page reloads and shows what is true now.
    case refused(message: String)
    case failed(message: String)
    /// No server route for this action yet.
    case notOpen
}

@MainActor public protocol InviteLogSource: AnyObject {
    var inviteLogSignedIn: Bool { get }
    /// An opaque id of the signed-in account ("" while signed out). When it changes (sign-in, sign-out, another
    /// account) the page drops what it shows and reads again.
    var inviteLogAccountKey: String { get }
    /// One session's invitations. `.failed(L09LoadMessage.noPermission)` for anyone who may not direct it.
    func inviteLog(topicID: Int) async -> CheinLoad<InviteLogSnapshot>
    /// `POST api/coop/handle {id, status: 3}`.
    func inviteLogWithdraw(inviteID: Int) async -> InviteLogWriteResult
    /// False while the server has no remind route: the page then offers no 再提醒一次.
    var inviteLogRemindOpen: Bool { get }
    /// True only once the director's merchant picker reads `topicId` and `stationId` from live data. False hides
    /// 找一家 / 再找一家.
    var inviteLogPickerOpen: Bool { get }
    func inviteLogRemind(inviteID: Int) async -> InviteLogWriteResult
}

enum InviteLogLive {
    @MainActor static var source: InviteLogSource? { CheinData.resolve(InviteLogSource.self) }
}

// MARK: - Samples (CheinHost, previews, tests; names are samples)

#if DEBUG
enum InviteLogFixture {
    /// 2026-12-22 12:00 in Shanghai: the drawing's 今天.
    static let timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
    static var now: Date { at(22, 12, 0) }

    static func at(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)) ?? Date()
    }

    static let stations = (1...4).map { InviteLogStationRef(id: 100 + $0, number: $0) }

    private static func rec(_ id: Int, _ station: Int, _ name: String, _ status: InviteLogRecord.Status, sent: Date,
                            by: String = "林然", handled: Date? = nil, reason: String? = nil) -> InviteLogRecord {
        InviteLogRecord(id: id, stationID: 100 + station, merchantName: name, status: status, sentAt: sent, sentBy: by,
                        handledAt: handled, reason: reason, expiresAt: sent.addingTimeInterval(72 * 3600))
    }

    static let base: [InviteLogRecord] = [
        rec(1, 1, "拾光咖啡", .accepted, sent: at(15, 10, 0), handled: at(15, 18, 20)),
        rec(2, 2, "幸福里花店", .declined, sent: at(14, 9, 30), by: "乔乔", handled: at(14, 20, 5), reason: "那天店里有包场"),
        rec(3, 2, "苏河面馆", .accepted, sent: at(15, 11, 0), handled: at(16, 9, 40)),
        rec(4, 3, "渡口书店", .expired, sent: at(16, 10, 0), handled: at(19, 10, 0)),
        rec(5, 3, "夜泊小馆", .withdrawn, sent: at(19, 15, 20), handled: at(21, 10, 30)),
        rec(6, 3, "街角酒馆", .pending, sent: at(22, 10, 12))
    ]

    static let long = ["城隍庙老街手作皮具与精品咖啡生活方式集合店", "苏州河畔二十四小时营业的老上海风味面馆（总店）",
                       "外滩源历史建筑里的独立书店与黑胶唱片铺", "永康路转角那家只在晚上开门的精酿小酒馆"]

    /// The sample for a review state, and the station whose sheet that state opens.
    static func snapshot(for state: String) -> (InviteLogSnapshot, open: Int?) {
        var records = base
        var reminders: [InviteLogReminder] = []
        var open: Int?
        func replace(_ id: Int, _ make: (InviteLogRecord) -> InviteLogRecord) {
            if let index = records.firstIndex(where: { $0.id == id }) { records[index] = make(records[index]) }
        }
        func with(_ r: InviteLogRecord, name: String? = nil, status: InviteLogRecord.Status? = nil, handled: Date? = nil) -> InviteLogRecord {
            InviteLogRecord(id: r.id, stationID: r.stationID, merchantName: name ?? r.merchantName, status: status ?? r.status,
                            sentAt: r.sentAt, sentBy: r.sentBy, handledAt: handled ?? r.handledAt, handledBy: r.handledBy,
                            reason: r.reason, expiresAt: r.expiresAt)
        }
        switch state {
        case "all-taken":
            replace(6) { with($0, status: .accepted, handled: at(22, 11, 5)) }
            records.append(rec(7, 4, "老码头茶室", .accepted, sent: at(20, 9, 0), handled: at(20, 13, 15)))
        case "none-asked":
            records = []
        case "waiting", "withdraw-armed":
            open = 103
        case "withdrawn":
            replace(6) { with($0, status: .withdrawn, handled: at(22, 11, 30)) }
            open = 103
        case "reminded":
            reminders = [InviteLogReminder(inviteID: 6, at: at(22, 11, 40), by: "林然")]
            open = 103
        case "declined":
            records.append(rec(7, 4, "老码头茶室", .declined, sent: at(20, 9, 0), handled: at(21, 16, 40), reason: "那个周末在装修，下次吧"))
            open = 104
        case "long-names":
            replace(1) { with($0, name: long[0]) }
            replace(3) { with($0, name: long[1]) }
            replace(4) { with($0, name: long[2]) }
            replace(6) { with($0, name: long[3]) }
        case "many-attempts":
            records.removeAll { $0.stationID == 103 }
            let names = ["渡口书店", "夜泊小馆", "弄堂面包房", "梧桐唱片", "半岛茶铺", "老洋房花园"]
            let ends: [InviteLogRecord.Status] = [.expired, .declined, .withdrawn, .expired, .declined, .withdrawn]
            for (index, name) in names.enumerated() {
                records.append(rec(20 + index, 3, name, ends[index], sent: at(8 + index * 2, 10, 0), handled: at(9 + index * 2, 16, 20),
                                   reason: ends[index] == .declined ? "人手不够" : nil))
            }
            records.append(rec(30, 3, "街角酒馆", .pending, sent: at(22, 10, 12)))
        default:
            break
        }
        let snapshot = InviteLogSnapshot(sessionText: "12月25日 周五", timeZone: timeZone, stations: stations, records: records,
                                         reminders: reminders, canDirect: state != "no-permission")
        return (snapshot, open)
    }
}
#endif
