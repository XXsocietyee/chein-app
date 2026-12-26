import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - Live data seam for `club-customers` and `club-customer-detail` (wave 2)
//
// The app registers `L09ClubOfficeLive` for this protocol (App/CheinDataL09ClubOfficeCustomersLive.swift), built on
// the same governance reads the old 客户 screens used (`api/club/crm/customers/list`, `api/club/crm/customers/detail`)
// and the reviewed `saveCustomer` command for 标签与备注. Without a registration the pages keep the prototype samples.

/// One 客户 row. Every text is the server's.
public struct L09LiveCustomer: Sendable, Equatable, Identifiable {
    public let id: Int
    public let displayName: String?
    public let hasRemark: Bool
    /// > 0: the row reads 待核销 N 张 · 最近参加「topic」.
    public let pendingCount: Int
    public let pendingTopic: String?
    public let verifiedCount: Int
    /// `MM-DD` of the last visit, when the server sent one.
    public let lastVisit: String?
    /// Remark first, otherwise the server-rendered phone line.
    public let subText: String?
    /// The customer's picture, when the server sends one.
    public let avatarURL: String?

    public init(id: Int, displayName: String?, hasRemark: Bool, pendingCount: Int, pendingTopic: String?,
                verifiedCount: Int, lastVisit: String?, subText: String?, avatarURL: String? = nil) {
        self.avatarURL = avatarURL
        self.id = id
        self.displayName = displayName
        self.hasRemark = hasRemark
        self.pendingCount = pendingCount
        self.pendingTopic = pendingTopic
        self.verifiedCount = verifiedCount
        self.lastVisit = lastVisit
        self.subText = subText
    }
}

/// One page of `api/club/crm/customers/list`.
public struct L09LiveCustomerPage: Sendable, Equatable {
    public let total: Int
    public let monthNew: Int
    public let rows: [L09LiveCustomer]
    public let hasMore: Bool

    public init(total: Int, monthNew: Int, rows: [L09LiveCustomer], hasMore: Bool) {
        self.total = total
        self.monthNew = monthNew
        self.rows = rows
        self.hasMore = hasMore
    }
}

/// One 参与记录 row of a customer.
public struct L09LiveCustomerRecord: Sendable, Equatable, Identifiable {
    public let id: String
    public let topicID: Int?
    public let title: String?
    public let month: Int?
    public let day: Int?
    /// `VERIFIED`, `PENDING`, `CONTACTED`, `REFUNDED`, `CANCELLED` or `REGISTERED`.
    public let status: String

    public init(id: String, topicID: Int?, title: String?, month: Int?, day: Int?, status: String) {
        self.id = id
        self.topicID = topicID
        self.title = title
        self.month = month
        self.day = day
        self.status = status
    }
}

/// `api/club/crm/customers/detail` for one member.
public struct L09LiveCustomerDetail: Sendable, Equatable {
    public let memberID: Int
    public let displayName: String?
    public let phoneText: String?
    /// `tel:` link, only when the server granted `phoneCallable` and the number is a real one (else no call button).
    public let callURL: String?
    public let lastMonth: Int?
    public let lastDay: Int?
    public let remark: String?
    /// nil: the server withheld the amount for this role (never shown as zero).
    public let paidAmountText: String?
    public let arrivedCount: Int
    public let pendingCount: Int
    public let refundedCount: Int
    public let records: [L09LiveCustomerRecord]
    public let tags: [String]
    public let canEdit: Bool
    /// The customer's picture, when the server sends one.
    public let avatarURL: String?

    public init(memberID: Int, displayName: String?, phoneText: String?, callURL: String?, lastMonth: Int?, lastDay: Int?,
                remark: String?, paidAmountText: String?, arrivedCount: Int, pendingCount: Int, refundedCount: Int,
                records: [L09LiveCustomerRecord], tags: [String], canEdit: Bool, avatarURL: String? = nil) {
        self.avatarURL = avatarURL
        self.memberID = memberID
        self.displayName = displayName
        self.phoneText = phoneText
        self.callURL = callURL
        self.lastMonth = lastMonth
        self.lastDay = lastDay
        self.remark = remark
        self.paidAmountText = paidAmountText
        self.arrivedCount = arrivedCount
        self.pendingCount = pendingCount
        self.refundedCount = refundedCount
        self.records = records
        self.tags = tags
        self.canEdit = canEdit
    }
}

/// Result of 保存 on 标签与备注.
public enum L09CustomerSaveResult: Sendable, Equatable {
    case saved
    /// The server's sentence, or empty for the generic 请重试 line.
    case failed(message: String)
    /// The outcome is unknown (journal-locked): the page must not offer 保存 again for this draft.
    case unknown
}

/// 查看结果 after an unconfirmed 保存: what reading the customer found.
public enum L09CustomerCheck: Sendable, Equatable {
    /// The read shows the typed tags and remark.
    case saved
    /// The read shows something else; 保存 may be sent again.
    case notSaved
    /// No read: still not confirmed.
    case unknown
}

@MainActor public protocol L09CustomersData: AnyObject {
    /// One page of customers. `filter` is `all`, `repeat`, `new` or `remark`; `pageNum` starts at 1.
    func l09Customers(clubID: Int, filter: String, keyword: String, pageNum: Int) async -> CheinLoad<L09LiveCustomerPage>
    /// One customer's detail.
    func l09Customer(clubID: Int, memberID: Int) async -> CheinLoad<L09LiveCustomerDetail>
    /// The reviewed `saveCustomer` command (tags + remark), through the existing governance coordinator.
    func l09SaveCustomer(clubID: Int, memberID: Int, tags: [String], remark: String) async -> L09CustomerSaveResult
    /// 查看结果 after an unconfirmed 保存: reads the customer. Never sends.
    func l09CheckCustomer(clubID: Int, memberID: Int, tags: [String], remark: String) async -> L09CustomerCheck
}

public extension L09CustomersData {
    func l09CheckCustomer(clubID: Int, memberID: Int, tags: [String], remark: String) async -> L09CustomerCheck { .unknown }
}

enum L09CustomersLive {
    @MainActor static var data: L09CustomersData? { CheinData.resolve(L09CustomersData.self) }

    static let filterCodes: [String] = ["all", "repeat", "new", "remark"]

    static func server(_ text: String) -> CheinCopy {
        CheinCopy(zh: text, en: text)
    }

    /// 备注 on a list row: the note just saved on this customer's detail page (the row was read before), else the list's.
    static func remark(_ row: ClubCustomer, saved: CheinCopy?) -> CheinCopy {
        saved ?? row.remark
    }

    /// A live row in the page's row shape (no sample avatar: the live row shows its initial).
    static func customer(_ row: L09LiveCustomer) -> ClubCustomer {
        let name: String = row.displayName ?? ""
        let shownName: CheinCopy = name.isEmpty ? CheinCopy(zh: "未留姓名", en: "No name given") : server(name)
        let summary: CheinCopy
        if row.pendingCount > 0 {
            if let topic = row.pendingTopic {
                summary = CheinCopy(zh: "待核销 \(row.pendingCount) 张 · 最近参加「\(topic)」",
                                    en: "\(row.pendingCount) awaiting redemption · Last joined “\(topic)”")
            } else {
                summary = CheinCopy(zh: "待核销 \(row.pendingCount) 张", en: "\(row.pendingCount) awaiting redemption")
            }
        } else if let day = row.lastVisit {
            summary = CheinCopy(zh: "核销 \(row.verifiedCount) 次 · 最近 \(day)", en: "Redeemed \(cheinCount(row.verifiedCount, "time", "times")) · Last \(day)")
        } else {
            summary = CheinCopy(zh: "核销 \(row.verifiedCount) 次", en: "Redeemed \(cheinCount(row.verifiedCount, "time", "times"))")
        }
        let sub: String = row.subText ?? ""
        return ClubCustomer(
            id: row.id,
            name: shownName,
            verified: row.verifiedCount,
            pending: row.pendingCount,
            last: server(row.pendingTopic ?? ""),
            day: row.lastVisit ?? "",
            remark: row.hasRemark ? server(sub) : CheinCopy(zh: "", en: ""),
            phone: row.hasRemark ? CheinCopy(zh: "", en: "") : server(sub),
            tags: [],
            isNew: false,
            summary: summary,
            openLabel: CheinCopy(zh: "查看客户 \(shownName.zh)", en: "View customer \(shownName.en)"),
            live: true,
            avatarURL: row.avatarURL
        )
    }

    /// The live detail as the page's person.
    static func person(_ detail: L09LiveCustomerDetail) -> ClubCustomer {
        let name: String = detail.displayName ?? ""
        let shownName: CheinCopy = name.isEmpty ? CheinCopy(zh: "未留姓名", en: "No name given") : server(name)
        var day: String = ""
        if let month = detail.lastMonth, let date = detail.lastDay {
            day = String(format: "%02d-%02d", month, date)
        }
        return ClubCustomer(
            id: detail.memberID,
            name: shownName,
            verified: detail.arrivedCount,
            pending: detail.pendingCount,
            last: CheinCopy(zh: "", en: ""),
            day: day,
            remark: server(detail.remark ?? ""),
            phone: server(detail.phoneText ?? ""),
            tags: detail.tags.map { (tag: String) -> CheinCopy in server(tag) },
            isNew: false,
            summary: CheinCopy(zh: "", en: ""),
            openLabel: CheinCopy(zh: "", en: ""),
            live: true,
            liveCallable: detail.callURL != nil,
            avatarURL: detail.avatarURL
        )
    }

    static func status(_ code: String) -> (CheinCopy, Color) {
        switch code {
        case "VERIFIED": return (CheinCopy(zh: "已核销", en: "Redeemed"), CheinColor.success)
        case "PENDING": return (CheinCopy(zh: "待核销", en: "Awaiting redemption"), CheinColor.warning)
        case "CONTACTED": return (CheinCopy(zh: "已接洽", en: "Contacted"), CheinColor.textSecondary)
        case "REFUNDED": return (CheinCopy(zh: "已退款", en: "Refunded"), CheinColor.textTertiary)
        case "CANCELLED": return (CheinCopy(zh: "已取消", en: "Canceled"), CheinColor.textTertiary)
        case "REGISTERED": return (CheinCopy(zh: "已报名", en: "Registered"), CheinColor.textSecondary)
        default: return (server(code), CheinColor.textSecondary)
        }
    }

    /// 累计实付 in the hero's form (`¥` apart, `1,280`): the server's amount with thousands grouped.
    static func hero(_ paid: String) -> (value: String, currency: String?) {
        var text: String = paid.trimmingCharacters(in: .whitespaces)
        var currency: String? = nil
        if text.hasPrefix("¥") {
            currency = "¥"
            text = String(text.dropFirst())
        }
        let parts: [Substring] = text.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        let whole: String = parts.first.map { (part: Substring) -> String in String(part).replacingOccurrences(of: ",", with: "") } ?? ""
        guard !whole.isEmpty, whole.allSatisfy({ (character: Character) -> Bool in character.isASCII && character.isNumber }) else {
            return (paid, nil)
        }
        var grouped: String = ""
        for (index, character) in whole.reversed().enumerated() {
            if index > 0 && index % 3 == 0 { grouped.append(",") }
            grouped.append(character)
        }
        var value: String = String(grouped.reversed())
        if parts.count > 1 { value += "." + parts[1] }
        return (value, currency)
    }

    /// 客户详情 of a member, in the club the list was read for.
    static func detailLink(memberID: Int, clubID: Int?) -> String {
        var link: String = CheinLink.to("club-customer-detail") + "?memberId=\(memberID)"
        if let clubID { link += "&clubId=\(clubID)" }
        return link
    }

    static func monthCopy(_ month: Int?) -> CheinCopy {
        guard let month, (1...12).contains(month) else { return CheinCopy(zh: "", en: "") }
        let names: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return CheinCopy(zh: "\(month)月", en: names[month - 1])
    }
}
