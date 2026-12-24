#if DEBUG
import CheinRoute
import Foundation
import SwiftUI

/// The live club office pages with scripted answers: the `@live` CheinHost picture states (host-states.txt) of
/// club-workbench, club-checkin, club-customers, club-customer-detail, club-event-ops (hub and `live-session`),
/// club-governance and club-live-board. Clubs, the event hub and its roster come through `L09ClubOfficeFixtureData`
/// with the world below; the other reads answer here. Each shot is its own app start, so the providers registered
/// here never reach another page. Debug only; the app itself never shows it.
@MainActor
final class L09OfficeLiveSample: L09ClubOfficeData, L09CheckinData, L09CustomersData, L09EventOpsData,
    L09GovernanceData, L09LiveBoardData {
    static let clubID = 9201
    static let seriesID = 3101
    static let sessionID = 4201
    static let sessionWhen = "12月27日 周六 19:30"
    static let memberID = 5301
    static let registrationID = 66012

    static let pageIDs: Set<String> = [
        "club-workbench", "club-checkin", "club-customers", "club-customer-detail", "club-event-ops",
        "club-governance", "club-live-board"
    ]

    /// `live`, `live-session`.
    static func isLive(pageID: String, state: String) -> Bool {
        pageIDs.contains(pageID) && (state == "live" || state.hasPrefix("live-"))
    }

    /// The link query each live picture opens with.
    static func params(pageID: String, state: String) -> [String: String] {
        let club: String = String(clubID)
        switch pageID {
        case "club-workbench": return [:]
        case "club-event-ops" where state == "live": return ["clubId": club, "openSeries": String(seriesID)]
        case "club-checkin": return ["clubId": club, "registrationId": String(registrationID)]
        case "club-customer-detail": return ["clubId": club, "memberId": String(memberID)]
        case "club-event-ops" where state == "live-session":
            return ["clubId": club, "activityId": String(sessionID), "when": sessionWhen]
        case "club-live-board": return ["activityId": String(sessionID)]
        default: return ["clubId": club]
        }
    }

    /// Registers the scripted providers unless real ones are there (Debug host only).
    static func install() {
        guard CheinData.resolve(L09ClubOfficeData.self) == nil,
              let data = world.data(using: .utf8),
              let doc = try? CheinFixtureWorld.document(json: data, role: .director) else { return }
        let sample = L09OfficeLiveSample(fixture: L09ClubOfficeFixtureData(doc))
        CheinData.register(L09ClubOfficeData.self, sample)
        CheinData.register(L09CheckinData.self, sample)
        CheinData.register(L09CustomersData.self, sample)
        CheinData.register(L09EventOpsData.self, sample)
        CheinData.register(L09GovernanceData.self, sample)
        CheinData.register(L09LiveBoardData.self, sample)
    }

    private let fixture: L09ClubOfficeFixtureData
    private var roster: L09EventRoster?
    private var details: [Int: L09LiveCustomerDetail]

    private init(fixture: L09ClubOfficeFixtureData) {
        self.fixture = fixture
        roster = fixture.rosters[Self.clubID]
        details = [Self.memberID: Self.detail]
    }

    private func pause() async {
        try? await Task.sleep(for: .milliseconds(350))
    }

    // MARK: L09ClubOfficeData

    var l09SignedIn: Bool { true }
    var l09SettlementOpen: Bool { false }
    var l09WithdrawalOpen: Bool { false }

    func l09OwnedClubs() async -> CheinLoad<[L09OwnedClub]> {
        await pause()
        return await fixture.l09OwnedClubs()
    }

    func l09SettlementClubs() async -> CheinLoad<[L09OwnedClub]> { await fixture.l09SettlementClubs() }
    func l09SettlementSummary(clubID: Int) async -> CheinLoad<L09LiveSummary> { await fixture.l09SettlementSummary(clubID: clubID) }
    func l09DirectLedger(clubID: Int) async -> CheinLoad<[L09LiveLedgerRow]> { await fixture.l09DirectLedger(clubID: clubID) }
    func l09Funds() async -> CheinLoad<L09LiveFunds> { await fixture.l09Funds() }
    func l09SignInView() -> AnyView { AnyView(EmptyView()) }

    // MARK: L09CheckinData

    func l09Checkin(clubID: Int, registrationID: Int) async -> CheinLoad<L09CheckinRecord> {
        await pause()
        guard registrationID == Self.registrationID else { return .failed(message: L09CheckinMessage.missing) }
        return .loaded(L09CheckinRecord(
            registrationID: registrationID, displayName: "沈知微", avatarURL: "clubs-b/memoji-2.webp", phoneText: "139****2716",
            phoneCallable: true, statusCode: "VERIFIED", statusText: "已核销", statusTimeText: "2026-12-20 19:42:10",
            sessionTimeText: "2026-12-20 19:30", topicName: "外滩夜行 · 霓虹拾光", topicID: 5101, coverURL: "fe-night.jpg",
            orderNo: "CY202612180417", ticketText: "标准票 × 2", orderTimeText: "2026-12-18 21:06:33", paidAmountText: "¥256.00",
            verifyTimeText: "2026-12-20 19:42:10", storeName: "外滩信号塔集合点", operatorName: "林野", railStep: 2,
            refunded: false, memberID: Self.memberID
        ))
    }

    // MARK: L09CustomersData

    func l09Customers(clubID: Int, filter: String, keyword: String, pageNum: Int) async -> CheinLoad<L09LiveCustomerPage> {
        await pause()
        var rows: [L09LiveCustomer] = Self.customers
        switch filter {
        case "repeat": rows = rows.filter { (row: L09LiveCustomer) -> Bool in row.verifiedCount > 1 }
        case "new": rows = rows.filter { (row: L09LiveCustomer) -> Bool in row.verifiedCount <= 1 }
        case "remark": rows = rows.filter { (row: L09LiveCustomer) -> Bool in row.hasRemark }
        default: break
        }
        if !keyword.isEmpty {
            rows = rows.filter { (row: L09LiveCustomer) -> Bool in (row.displayName ?? "").localizedCaseInsensitiveContains(keyword) }
        }
        guard pageNum == 1, !rows.isEmpty else { return .empty }
        return .loaded(L09LiveCustomerPage(total: Self.customers.count, monthNew: 3, rows: rows, hasMore: false))
    }

    func l09Customer(clubID: Int, memberID: Int) async -> CheinLoad<L09LiveCustomerDetail> {
        await pause()
        if let detail = details[memberID] { return .loaded(detail) }
        guard let row = Self.customers.first(where: { (item: L09LiveCustomer) -> Bool in item.id == memberID }) else {
            return .failed(message: L09LoadMessage.missingParam)
        }
        return .loaded(L09LiveCustomerDetail(
            memberID: row.id, displayName: row.displayName, phoneText: "137****4408", callURL: nil, lastMonth: 12,
            lastDay: 13, remark: row.hasRemark ? row.subText : nil, paidAmountText: "¥128.00", arrivedCount: row.verifiedCount,
            pendingCount: row.pendingCount, refundedCount: 0, records: [], tags: [], canEdit: true, avatarURL: row.avatarURL
        ))
    }

    func l09SaveCustomer(clubID: Int, memberID: Int, tags: [String], remark: String) async -> L09CustomerSaveResult {
        await pause()
        if let old = details[memberID] {
            details[memberID] = L09LiveCustomerDetail(
                memberID: old.memberID, displayName: old.displayName, phoneText: old.phoneText, callURL: old.callURL,
                lastMonth: old.lastMonth, lastDay: old.lastDay, remark: remark, paidAmountText: old.paidAmountText,
                arrivedCount: old.arrivedCount, pendingCount: old.pendingCount, refundedCount: old.refundedCount,
                records: old.records, tags: tags, canEdit: old.canEdit, avatarURL: old.avatarURL
            )
        }
        return .saved
    }

    // MARK: L09EventOpsData

    func l09EventOpsHub(clubID: Int, activityID: Int?) async -> CheinLoad<L09EventOpsHub> {
        await pause()
        let read: CheinLoad<L09EventOpsHub> = await fixture.l09EventOpsHub(clubID: clubID, activityID: activityID)
        guard case .loaded(let hub) = read else { return read }
        let shown: L09EventRoster? = activityID == nil ? nil : roster
        return .loaded(L09EventOpsHub(
            canManage: hub.canManage, canCheckin: hub.canCheckin, topics: hub.topics, series: hub.series,
            roster: shown, rosterFailed: activityID != nil && shown == nil, cancelled: false, cancelReason: nil,
            leads: Self.leads, writes: L09EventOpsWrites(create: true, update: true, canCancel: true, mark: true),
            zoneSwitch: false
        ))
    }

    func l09EventOpsSend(_ write: L09EventOpsWrite, clubID: Int, requestID: String) async -> L09EventOpsWriteResult {
        await pause()
        if case .mark(_, let memberID, let arrived, _) = write { mark(memberID, arrived: arrived) }
        return .done(id: nil)
    }

    func l09EventOpsOccurrences(clubID: Int, topicID: Int, seriesID: Int) async -> CheinLoad<[L09EventOccurrence]> {
        await pause()
        guard seriesID == Self.seriesID else { return .empty }
        return .loaded([
            Self.occurrence(1, activity: 4199, day: (2026, 12, 13), signups: 14, editable: false),
            Self.occurrence(2, activity: 4200, day: (2026, 12, 20), signups: 0, editable: false, cancelled: true, refunded: 6),
            Self.occurrence(3, activity: Self.sessionID, day: (2026, 12, 27), signups: 11, editable: false),
            Self.occurrence(4, activity: 4202, day: (2027, 1, 3), signups: 5, editable: true),
            Self.occurrence(5, activity: 4203, day: (2027, 1, 10), signups: 0, editable: true)
        ])
    }

    /// 到场 / 未到场 moves the person between the roster's buckets, as the next read would show.
    private func mark(_ memberID: Int, arrived: Bool) {
        guard let current = roster else { return }
        var buckets: [String: [L09RosterPerson]] = current.buckets
        var moved: L09RosterPerson?
        for key in ["registered", "arrived", "noShow"] {
            if let index = buckets[key]?.firstIndex(where: { (person: L09RosterPerson) -> Bool in person.id == memberID }) {
                moved = buckets[key]?.remove(at: index)
            }
        }
        guard let person = moved else { return }
        let next: L09RosterPerson = L09RosterPerson(id: person.id, name: person.name, phone: person.phone, waitState: nil,
                                                    correctionVersion: (person.correctionVersion ?? 0) + 1)
        buckets[arrived ? "arrived" : "noShow", default: []].append(next)
        roster = L09EventRoster(buckets: buckets, correctionStart: current.correctionStart, correctionEnd: current.correctionEnd,
                                correctionOpen: current.correctionOpen)
    }

    // MARK: L09GovernanceData

    func l09Governance(clubID: Int) async -> CheinLoad<L09GovernanceSnapshot> {
        await pause()
        return .loaded(L09GovernanceSnapshot(
            canManage: true, isOwner: true, members: Self.govMembers, bans: Self.bans, cases: Self.cases, activeBan: nil,
            canReport: true, writable: ["ban", "unban", "transfer", "report", "appeal"]
        ))
    }

    func l09GovernanceSend(_ write: L09GovernanceWrite, clubID: Int) async -> L09GovernanceWriteResult {
        await pause()
        return .done
    }

    // MARK: L09LiveBoardData

    func l09LiveBoard(activityID: Int) async -> CheinLoad<L09LiveBoard> {
        await pause()
        let stops: [String] = ["外白渡桥", "礼查饭店", "上海大厦", "邮政大楼", "四行仓库", "乍浦路桥", "苏河湾", "天后宫"]
        return .loaded(L09LiveBoard(
            title: "外滩夜行 · 霓虹拾光", running: true, ended: false,
            stopGlyphs: stops.map { (name: String) -> String in String(name.prefix(1)) },
            teams: [
                L09BoardTeam(id: "t2", name: "二队 · 霓虹", state: .answering, done: 3, total: 8, whereText: "第 4 站 · 邮政大楼",
                             elapsedText: "1:12:25", memberCount: 4, updatedText: "1 分钟前", issue: nil),
                L09BoardTeam(id: "t3", name: "三队 · 苏河", state: .moving, done: 2, total: 8, whereText: "第 3 站 · 上海大厦",
                             elapsedText: "1:04:29", memberCount: 5, updatedText: "2 分钟前", issue: nil),
                L09BoardTeam(id: "t1", name: "一队 · 梧桐", state: .finished, done: 8, total: 8, whereText: "已到终点",
                             elapsedText: "1:58:46", memberCount: 3, updatedText: "6 分钟前", issue: nil),
                L09BoardTeam(id: "t4", name: "四队 · 夜灯", state: .paused, done: 1, total: 8, whereText: "第 2 站 · 礼查饭店",
                             elapsedText: "0:41:10", memberCount: 4, updatedText: "9 分钟前", issue: "一名队员手机没电，正在借充电宝")
            ],
            checkedIn: 16, expected: 18, topicID: 5101, stopNames: stops
        ))
    }

    // MARK: Scripted rows

    private static let leads: [L09EventLead] = [L09EventLead(id: 5302, name: "林野"), L09EventLead(id: 5303, name: "Mia Chen")]

    private static func occurrence(_ id: Int, activity: Int, day: (Int, Int, Int), signups: Int, editable: Bool,
                                   cancelled: Bool = false, refunded: Int? = nil) -> L09EventOccurrence {
        var parts: DateComponents = DateComponents()
        parts.year = day.0
        parts.month = day.1
        parts.day = day.2
        parts.hour = 19
        parts.minute = 30
        var calendar: Calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return L09EventOccurrence(id: id, activityID: activity, at: calendar.date(from: parts), rawText: nil,
                                  timeZoneID: "Asia/Shanghai", cancelled: cancelled, editable: editable,
                                  signupCount: signups, refundedCount: refunded)
    }

    private static let customers: [L09LiveCustomer] = [
        L09LiveCustomer(id: 5301, displayName: "沈知微", hasRemark: true, pendingCount: 0, pendingTopic: nil, verifiedCount: 6,
                        lastVisit: "12-20", subText: "老朋友，喜欢夜场，常带同事来", avatarURL: "clubs-b/memoji-2.webp"),
        L09LiveCustomer(id: 5304, displayName: "Ethan Liu", hasRemark: false, pendingCount: 2, pendingTopic: "外滩夜行 · 霓虹拾光",
                        verifiedCount: 1, lastVisit: "12-13", subText: "186****3321", avatarURL: "clubs-b/memoji-1.webp"),
        L09LiveCustomer(id: 5305, displayName: "周予安", hasRemark: false, pendingCount: 0, pendingTopic: nil, verifiedCount: 4,
                        lastVisit: "12-13", subText: "138****5621", avatarURL: "clubs-b/memoji-3.webp"),
        L09LiveCustomer(id: 5306, displayName: "Chloe Wang", hasRemark: true, pendingCount: 1, pendingTopic: "苏州河夜航",
                        verifiedCount: 2, lastVisit: "12-06", subText: "需要英文讲解", avatarURL: "avatar.jpg"),
        L09LiveCustomer(id: 5307, displayName: "陆一鸣", hasRemark: false, pendingCount: 0, pendingTopic: nil, verifiedCount: 1,
                        lastVisit: "11-29", subText: "139****0218"),
        L09LiveCustomer(id: 5308, displayName: "许嘉禾", hasRemark: false, pendingCount: 0, pendingTopic: nil, verifiedCount: 3,
                        lastVisit: "11-22", subText: "135****7710", avatarURL: "clubs-b/d_profile.webp"),
        L09LiveCustomer(id: 5309, displayName: "Leo Zhang", hasRemark: true, pendingCount: 0, pendingTopic: nil, verifiedCount: 1,
                        lastVisit: "11-15", subText: "带孩子参加，注意步行距离", avatarURL: "clubs-b/memoji-1.webp")
    ]

    private static let detail = L09LiveCustomerDetail(
        memberID: memberID, displayName: "沈知微", phoneText: "139****2716", callURL: nil, lastMonth: 12, lastDay: 20,
        remark: "老朋友，喜欢夜场，常带同事来", paidAmountText: "¥1024", arrivedCount: 6, pendingCount: 0, refundedCount: 1,
        records: [
            L09LiveCustomerRecord(id: "r1", topicID: 5101, title: "外滩夜行 · 霓虹拾光", month: 12, day: 20, status: "VERIFIED"),
            L09LiveCustomerRecord(id: "r2", topicID: 5102, title: "苏州河夜航", month: 12, day: 6, status: "VERIFIED"),
            L09LiveCustomerRecord(id: "r3", topicID: 5101, title: "外滩夜行 · 霓虹拾光", month: 11, day: 29, status: "REFUNDED"),
            L09LiveCustomerRecord(id: "r4", topicID: 5103, title: "武康路梧桐慢走", month: 11, day: 15, status: "VERIFIED")
        ],
        tags: ["回头客", "夜场", "团建"], canEdit: true, avatarURL: "clubs-b/memoji-2.webp"
    )

    private static let govMembers: [L09GovMember] = [
        L09GovMember(id: 5302, name: "林野", avatarURL: "clubs-b/memoji-1.webp"),
        L09GovMember(id: 5303, name: "Mia Chen", avatarURL: "clubs-b/memoji-3.webp"),
        L09GovMember(id: 5305, name: "周予安", avatarURL: "avatar.jpg"), L09GovMember(id: 5308, name: "许嘉禾")
    ]

    private static let bans: [L09GovBan] = [
        L09GovBan(id: 801, memberID: 5310, name: "Kevin Xu", platform: false, status: "active", bannedAt: "2026-12-18 21:05",
                  until: "2027-01-17 21:05", platformPermanent: false, note: "活动中多次与其他队伍发生争执", unbanVersion: 3),
        L09GovBan(id: 802, memberID: 5311, name: "马骁", platform: false, status: "expired", bannedAt: "2026-10-09 18:40",
                  until: "2026-11-08 18:40", platformPermanent: false, note: "临时退出未通知队友", unbanVersion: nil)
    ]

    private static let cases: [L09GovCase] = [
        L09GovCase(id: 901, kind: "REPORT_MEMBER", reason: "在群内发布与活动无关的广告", submittedAt: "2026-12-21 10:12:00",
                   decision: nil, status: "pending"),
        L09GovCase(id: 902, kind: "REPORT_ACTIVITY", reason: "合作场次集合点与页面不符", submittedAt: "2026-12-02 16:30:00",
                   decision: "已联系合作方更新集合点", status: "approved")
    ]

    /// The lane's fixture shape (handoff/fixtures/fixture-merchant-1224.json) for one host with three clubs.
    static let world: String = #"""
{
 "ownedClubs": [
  {"id": 9201, "name": "外滩夜行俱乐部", "memberCount": 128, "logo": "fe-night.jpg", "pendingJoinRequestCount": 3},
  {"id": 9202, "name": "苏州河摄影社", "memberCount": 46, "logo": "clubs-b/mer1.jpg"},
  {"id": 9203, "name": "武康路梧桐漫步", "memberCount": 19}
 ],
 "settlementClubs": [{"id": 9201, "name": "外滩夜行俱乐部"}],
 "eventOps": [
  {
   "clubId": 9201,
   "canManage": true,
   "canCheckin": true,
   "topics": [
    {"id": 5101, "name": "外滩夜行 · 霓虹拾光", "rangeZh": "12月6日–1月31日", "rangeEn": "Dec 6 – Jan 31", "ownClub": true,
     "priceText": "128", "free": false, "meetingPoint": "外滩信号塔", "sessionTicketCount": 2, "paymentNotice": ""},
    {"id": 5102, "name": "苏州河夜航", "rangeZh": "12月1日–2月28日", "rangeEn": "Dec 1 – Feb 28", "ownClub": false,
     "priceText": "88", "free": false, "meetingPoint": "四行仓库", "sessionTicketCount": 1, "paymentNotice": ""}
   ],
   "series": [
    {"id": 3101, "topicId": 5101, "topicName": "外滩夜行 · 霓虹拾光", "recurrence": "WEEKLY", "waitlistEnabled": true},
    {"id": 3102, "topicId": 5102, "topicName": "苏州河夜航", "recurrence": "CUSTOM_DATES", "waitlistEnabled": false}
   ],
   "roster": {
    "registered": [
     {"id": 5304, "name": "Ethan Liu", "phone": "186****3321", "correctionVersion": 1},
     {"id": 5305, "name": "周予安", "phone": "138****5621", "correctionVersion": 1},
     {"id": 5308, "name": "许嘉禾", "phone": "135****7710", "correctionVersion": 1}
    ],
    "waitlist": [
     {"id": 5312, "name": "Grace Sun", "waitState": "WAITING"},
     {"id": 5313, "name": "顾北辰", "waitState": "OFFERED"}
    ],
    "arrived": [
     {"id": 5301, "name": "沈知微", "phone": "139****2716", "correctionVersion": 2},
     {"id": 5306, "name": "Chloe Wang", "phone": "137****4408", "correctionVersion": 2}
    ],
    "noShow": [
     {"id": 5307, "name": "陆一鸣", "phone": "139****0218", "correctionVersion": 2}
    ],
    "correctionStart": "2026-12-27 19:30:00",
    "correctionEnd": "2026-12-29 22:30:00",
    "correctionOpen": true
   }
  }
 ]
}
"""#
}
#endif
