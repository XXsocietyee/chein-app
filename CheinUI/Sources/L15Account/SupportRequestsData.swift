import CheinDesign
import CheinRoute
import Foundation

// st-support (ui-1 1222, design/ui1-1222 `ui1-settings` phones C1 + C2): 客服记录, page id `support-requests`.
// Read-only. The member's own text and the steps that happened, nothing else: the server sends no staff answers,
// so there is no chat and no promised answer time.
// The app registers `SupportRequestsData` (App/SupportTicketReadEntry.swift maps Core's `SupportTicketReadReader`).
// With nothing registered, Debug previews / CheinHost show `SupportRequestsSample`; Release shows the unavailable state.

/// The six server states (backend #438 `status`).
public enum SupportRequestStatus: String, Sendable, CaseIterable {
    case open = "OPEN"
    case pendingMember = "PENDING_MEMBER"
    case pendingAgent = "PENDING_AGENT"
    case resolved = "RESOLVED"
    case closed = "CLOSED"
    case reopened = "REOPENED"

    /// 已解决 and 已关闭 are finished: grey label, muted text. The other four have a white label.
    public var isFinished: Bool { self == .resolved || self == .closed }

    var label: CheinCopy {
        switch self {
        case .open: C("已提交", "Submitted")
        case .pendingMember: C("等你补充", "Needs your reply")
        case .pendingAgent: C("处理中", "In progress")
        case .resolved: C("已解决", "Resolved")
        case .closed: C("已关闭", "Closed")
        case .reopened: C("重新打开", "Reopened")
        }
    }
}

/// One row of 客服记录.
public struct SupportRequestSummary: Sendable, Equatable, Identifiable {
    /// `ticket_no`, `CK…` (backend #438) or `CS…` (older).
    public let number: String
    public let subject: String
    public let status: SupportRequestStatus
    /// Server `category` (ORDER, REFUND, …); nil or unknown hides the 类型 row.
    public let category: String?
    /// nil when the server sent no readable `create_time`: the row shows no date.
    public let createdAt: Date?

    public var id: String { number }

    public init(number: String, subject: String, status: SupportRequestStatus, category: String?, createdAt: Date?) {
        self.number = number
        self.subject = subject
        self.status = status
        self.category = category
        self.createdAt = createdAt
    }
}

public struct SupportRequestPage: Sendable, Equatable {
    public let items: [SupportRequestSummary]
    /// Cursor for the next page; nil when the server says there is no more.
    public let next: Int64?

    public init(items: [SupportRequestSummary], next: Int64?) {
        self.items = items
        self.next = next
    }
}

/// A step that happened (timeline event, `result_state == APPLIED`).
public enum SupportRequestStepKind: String, Sendable, Equatable {
    case submitted
    case added
    case inProgress
    case resolved
    case closed
    case reopened

    var label: CheinCopy {
        switch self {
        case .submitted: C("已提交", "Submitted")
        case .added: C("你补充了内容", "You added details")
        case .inProgress: C("处理中", "In progress")
        case .resolved: C("已解决", "Resolved")
        case .closed: C("已关闭", "Closed")
        case .reopened: C("重新打开", "Reopened")
        }
    }

    /// Server event → step. Staff replies (`SUPPORT REPLY`), ratings, SLA and rejected attempts are not shown: the page
    /// has no staff text to show and does not talk about answer times.
    public static func from(actor: String, event: String, result: String) -> SupportRequestStepKind? {
        guard result == "APPLIED" else { return nil }
        switch (actor, event) {
        case ("MEMBER", "CREATED"): return .submitted
        case ("MEMBER", "REPLY"): return .added
        case ("MEMBER", "CLOSE"), ("SYSTEM", "CLOSED"): return .closed
        case ("MEMBER", "REOPEN"): return .reopened
        case ("SUPPORT", "ASSIGN"): return .inProgress
        case ("SUPPORT", "RESOLVE"): return .resolved
        default: return nil
        }
    }
}

public struct SupportRequestStep: Sendable, Equatable, Identifiable {
    public let id: String
    public let kind: SupportRequestStepKind
    public let at: Date?

    public init(id: String, kind: SupportRequestStepKind, at: Date?) {
        self.id = id
        self.kind = kind
        self.at = at
    }
}

public struct SupportRequestDetail: Sendable, Equatable {
    public let summary: SupportRequestSummary
    /// The member's own messages, oldest first. Empty → the subject is the text.
    public let texts: [String]
    /// Oldest first. Empty → one 已提交 step from `createdAt`.
    public let steps: [SupportRequestStep]

    public init(summary: SupportRequestSummary, texts: [String], steps: [SupportRequestStep]) {
        self.summary = summary
        self.texts = texts
        self.steps = steps
    }

    /// What the page shows as steps: the server's, else 已提交 at the creation time.
    var shownSteps: [SupportRequestStep] {
        if !steps.isEmpty { return steps }
        return [SupportRequestStep(id: "submitted", kind: .submitted, at: summary.createdAt)]
    }

    /// What the page shows as the member's text: their messages, else the subject.
    var shownTexts: [String] {
        let own = texts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return own.isEmpty ? [summary.subject] : own
    }
}

public enum SupportRequestsRead<Value: Sendable>: Sendable {
    case loaded(Value)
    case signedOut
    /// The server does not offer 客服记录 (switch `supportTickets` off → 409, or no read lease): hide, never an error.
    case off
    /// One request the server does not have (a 404 on the detail read, review 12-22). The list never returns it.
    case missing
    case failed
}

/// Why a read failed, from the app's point of view (the adapter maps Core's `SupportTicketReadFailure` onto it).
public enum SupportRequestsFailure: Sendable, Equatable {
    /// The route is not there (plain 404 / body code 404) or no lease allows it.
    case notOffered
    /// 401 / 403 / 409 `CS_CAPABILITY_NOT_ENABLED`.
    case denied
    /// Network, 5xx, malformed answer.
    case other
}

@MainActor public protocol SupportRequestsData: AnyObject {
    var isSignedIn: Bool { get }
    /// `cursor` 0 is the first page.
    func supportRequests(cursor: Int64) async -> SupportRequestsRead<SupportRequestPage>
    func supportRequest(number: String) async -> SupportRequestsRead<SupportRequestDetail>
}

@MainActor enum SupportRequestsSource {
    static var data: SupportRequestsData? { CheinData.resolve(SupportRequestsData.self) }
}

// MARK: Pure rules (tested in CheinUI/Tests/L15AccountTests/SupportRequestsTests.swift)

public enum SupportRequestsRules {
    /// The list: not offered or denied hides the feature (`.off`, never an error); anything else is an error.
    public static func listRead<T: Sendable>(_ failure: SupportRequestsFailure) -> SupportRequestsRead<T> {
        failure == .other ? .failed : .off
    }

    /// One request, opened from a list that just loaded: a 404 means this request is gone (没有找到这条记录);
    /// a denial still hides the feature.
    public static func detailRead<T: Sendable>(_ failure: SupportRequestsFailure) -> SupportRequestsRead<T> {
        switch failure {
        case .notOffered: return .missing
        case .denied: return .off
        case .other: return .failed
        }
    }

    /// The same numbers Core accepts (`SupportTicketReadRoute.validNumber`): `CS` or `CK`, then 1–22 of A–Z a–z 0–9 - _.
    static func validNumber(_ value: String) -> Bool {
        guard value.hasPrefix("CS") || value.hasPrefix("CK") else { return false }
        let count = value.utf8.count
        return count > 2 && count <= 24 && value.utf8.allSatisfy {
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 95
        }
    }

    /// Adds a page to the list; a number already shown keeps its first row (pages can overlap after a new ticket).
    static func merge(_ rows: [SupportRequestSummary], _ page: [SupportRequestSummary]) -> [SupportRequestSummary] {
        var seen = Set(rows.map(\.number))
        var out = rows
        for row in page where seen.insert(row.number).inserted { out.append(row) }
        return out
    }

    static func category(_ raw: String?) -> CheinCopy? {
        switch raw {
        case "ORDER": C("订单", "Order")
        case "REFUND": C("退款", "Refund")
        case "PAYMENT": C("支付", "Payment")
        case "ACCOUNT": C("账号", "Account")
        case "CONTENT": C("内容", "Content")
        case "ACTIVITY": C("活动与玩法", "Events and games")
        case "VERIFY": C("核销", "Check-in")
        case "OTHER": C("其他", "Other")
        default: nil
        }
    }

    /// Reads the server's time text: ISO 8601 (with or without fractions / zone) or `yyyy-MM-dd HH:mm:ss`.
    /// A text with no zone is read in `zone` (the ticket's `timezone`, else Asia/Shanghai).
    public static func date(_ text: String?, zone: String? = nil) -> Date? {
        guard let text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let value = iso.date(from: text) { return value }
        iso.formatOptions = [.withInternetDateTime]
        if let value = iso.date(from: text) { return value }
        let plain = DateFormatter()
        plain.locale = Locale(identifier: "en_US_POSIX")
        plain.timeZone = zone.flatMap(TimeZone.init(identifier:)) ?? TimeZone(identifier: "Asia/Shanghai")
        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd HH:mm"] {
            plain.dateFormat = format
            if let value = plain.date(from: text) { return value }
        }
        return nil
    }

    /// C1 row time: 今天 14:20 · 12月18日 · 2025年11月21日.
    static func rowTime(_ date: Date, now: Date = Date(), calendar: Calendar = .current, lang: CheinLang) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            return (lang == .zh ? "今天 " : "Today ") + clock(date, calendar: calendar)
        }
        return day(date, now: now, calendar: calendar, lang: lang)
    }

    /// C2 step time: 12月22日 14:20 (the year only when it is not this year).
    static func stepTime(_ date: Date, now: Date = Date(), calendar: Calendar = .current, lang: CheinLang) -> String {
        day(date, now: now, calendar: calendar, lang: lang) + " " + clock(date, calendar: calendar)
    }

    private static func clock(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    private static func day(_ date: Date, now: Date, calendar: Calendar, lang: CheinLang) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let sameYear = calendar.component(.year, from: now) == parts.year
        let month = parts.month ?? 1, dayOfMonth = parts.day ?? 1, year = parts.year ?? 0
        if lang == .zh {
            return sameYear ? "\(month)月\(dayOfMonth)日" : "\(year)年\(month)月\(dayOfMonth)日"
        }
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let name = names[max(0, min(11, month - 1))]
        return sameYear ? "\(name) \(dayOfMonth)" : "\(name) \(dayOfMonth), \(year)"
    }

    /// VoiceOver for a step: "已提交，12月22日 14:20".
    static func stepLabel(_ step: SupportRequestStep, lang: CheinLang, now: Date = Date()) -> String {
        let name = step.kind.label.text(lang)
        guard let at = step.at else { return name }
        return name + (lang == .zh ? "，" : ", ") + stepTime(at, now: now, lang: lang)
    }
}

#if DEBUG
/// Previews, CheinHost and unit tests only (CheinData.samplesAllowed). Never reaches a Release build.
enum SupportRequestsSample {
    static func rows(now: Date = Date()) -> [SupportRequestSummary] {
        let day: TimeInterval = 86_400
        return [
            SupportRequestSummary(number: "CK20261222001", subject: "在步高里站扫码一直没反应，换了位置也不行",
                                  status: .pendingAgent, category: "ACTIVITY", createdAt: now.addingTimeInterval(-3_600)),
            SupportRequestSummary(number: "CK20261218004", subject: "周六的城市定向退款还没有到账",
                                  status: .pendingMember, category: "REFUND", createdAt: now.addingTimeInterval(-4 * day)),
            SupportRequestSummary(number: "CS20261203017", subject: "印章册里少了一枚外滩的章",
                                  status: .resolved, category: "CONTENT", createdAt: now.addingTimeInterval(-19 * day)),
            SupportRequestSummary(number: "CS20261121002", subject: "想把昵称改回来",
                                  status: .closed, category: "ACCOUNT", createdAt: now.addingTimeInterval(-31 * day))
        ]
    }

    static func detail(_ number: String) -> SupportRequestDetail? {
        guard let row = rows().first(where: { $0.number == number }) else { return nil }
        return SupportRequestDetail(summary: row, texts: [], steps: [SupportRequestStep(id: "1", kind: .submitted, at: row.createdAt)])
    }
}
#endif
