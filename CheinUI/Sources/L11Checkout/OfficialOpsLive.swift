import CheinRoute
import CheinDesign
import SwiftUI

// MARK: - Live data of official-inbox (官方活动邀约) and official-mine (我发布的)
//
// The app registers `L11OfficialOpsData` (App/CheinDataLiveRegistry.swift, `L11OfficialOpsLive`) over the calls the old
// screens use: `GET api/official/v2/party-inbox`, the inbox replies of `OfficialActionCoordinator`
// (`POST api/official/v2/parties/{id}/{ACCEPT|DECLINE|WITHDRAW}`, `…/organizer-invites/{id}/{accept|decline}`), and
// `GET api/official/my-published`. Mini-program: pages/activity/official-inbox, pages/activity/official-mine.

/// One row of the party inbox, as the server sent it. Server words (titles, summary) stay as sent.
public struct L11OpsInvite: Identifiable, Sendable, Equatable {
    public enum Role: Sendable, Equatable { case organizer, coOrganizer, fulfillmentMerchant, fulfillmentClub, sponsor, promotion, unknown }
    public enum Status: Sendable, Equatable { case invited, accepted, active, unknown }
    public enum Scope: Sendable, Equatable { case event, node, route, chapter, other }

    public let id: Int
    public let eventTitle: String?
    public let city: String?
    public let role: Role
    public let status: Status
    public let scope: Scope
    /// The service window, already in both languages (`未限定服务时段` when the server set none).
    public let window: L11LiveCopy
    public let capacity: Int?
    public let summary: String?
    public let paused: Bool
    /// The replies the server row allows (`OfficialInboxPresentation.actions`): decline + accept, withdraw, or none.
    public let actions: [L11OpsResponse]
    /// An accepted organizer: hand over first (转交主办需先邀请对方接受), never a withdraw.
    public let transferNotice: Bool

    public init(id: Int, eventTitle: String?, city: String?, role: Role, status: Status, scope: Scope, window: L11LiveCopy,
                capacity: Int?, summary: String?, paused: Bool, actions: [L11OpsResponse], transferNotice: Bool) {
        self.id = id
        self.eventTitle = eventTitle
        self.city = city
        self.role = role
        self.status = status
        self.scope = scope
        self.window = window
        self.capacity = capacity
        self.summary = summary
        self.paused = paused
        self.actions = actions
        self.transferNotice = transferNotice
    }
}

public enum L11OpsResponse: Sendable, Equatable { case accept, decline, withdraw }

/// A read of an official-ops page.
public enum L11OpsRead<Value: Sendable>: Sendable {
    case loaded(Value)
    case signedOut
    /// The server says this account may not open the page (`无官方发布权限`, 403).
    case noAccess
    /// No usable answer; the server's sentence when it sent one (shown only by `L11ServerSentence`).
    case failed(String?)
}

/// The four results of a write, plus "nothing was sent" (a read before the send failed, so 重试 is safe).
public enum L11OpsWrite: Sendable, Equatable {
    case done
    case refused(String?)
    case notSent
    /// Sent, and no answer proves what happened (timeout, lost connection, HTTP 5xx, or an earlier reply still open).
    case unconfirmed
    case signedOut
}

/// 我发布的: the events and notices of `GET api/official/my-published`, as the mini-program writes them.
public struct L11OpsPublished: Sendable, Equatable {
    public struct Event: Identifiable, Sendable, Equatable {
        public let id: Int
        public let title: String
        /// City and category (`城市待确认` when the server sent no city).
        public let meta: L11LiveCopy
        /// The owner's status (`activityStatusText(status, 'owner')`).
        public let status: L11LiveCopy
        /// A contract-2 event: 主办控制台 is offered under it (MP official-mine `_isV2`); the console's publish-check decides.
        public let console: Bool
        public init(id: Int, title: String, meta: L11LiveCopy, status: L11LiveCopy, console: Bool = false) {
            self.id = id
            self.title = title
            self.meta = meta
            self.status = status
            self.console = console
        }
    }

    public struct Notice: Identifiable, Sendable, Equatable {
        public let id: Int
        public let title: String
        /// `一起发 · 发给 玩家 / 商家 · 杭州`.
        public let line: L11LiveCopy
        public let status: L11LiveCopy
        public let sent: Bool
        /// `站内触达 N 人` from the list; the full reach is read on a tap.
        public let reach: L11LiveCopy
        public init(id: Int, title: String, line: L11LiveCopy, status: L11LiveCopy, sent: Bool, reach: L11LiveCopy) {
            self.id = id
            self.title = title
            self.line = line
            self.status = status
            self.sent = sent
            self.reach = reach
        }
    }

    public let events: [Event]
    public let notices: [Notice]
    public init(events: [Event], notices: [Notice]) {
        self.events = events
        self.notices = notices
    }
}

@MainActor
public protocol L11OfficialOpsData: AnyObject {
    var isSignedIn: Bool { get }
    func invites() async -> L11OpsRead<[L11OpsInvite]>
    /// One tap, one request: the coordinator keeps a durable lock per party, so a second reply for an unconfirmed one is
    /// never sent (it answers `.unconfirmed`).
    func respond(_ invite: L11OpsInvite, _ action: L11OpsResponse) async -> L11OpsWrite
    func published() async -> L11OpsRead<L11OpsPublished>
    /// `GET api/official/broadcast/{id}/stats`: the notice's reach line (`站内触达 N 人 · 点击 M 人` or the delivery counts).
    func noticeReach(id: Int) async -> L11OpsRead<L11LiveCopy>
    /// official-detail 榜单 · 奖励 · 全城点亮 from `GET api/official/events/{id}`; nil: nothing to draw, or no answer.
    func standings(eventID: String) async -> L11OfficialStandings?
}

extension L11OfficialOpsData {
    public func standings(eventID: String) async -> L11OfficialStandings? { nil }
}

/// official-detail 榜单 · 奖励 · 全城点亮 (MP official-detail wxml:143-180, index.js:364-390), in a type of its own so the
/// event's live model stays as it is. Only what the server sent: a part it did not send is nil and draws nothing.
public struct L11OfficialStandings: Sendable, Equatable {
    public struct Rank: Sendable, Equatable, Identifiable {
        public let id: String
        public let rank: Int
        /// nil: the server sent no name; the page says 城瘾玩家 / Chein player.
        public let name: String?
        /// `done / total`, with ` · h:mm:ss` when the server sent the time.
        public let score: String
        public init(id: String, rank: Int, name: String?, score: String) {
            self.id = id
            self.rank = rank
            self.name = name
            self.score = score
        }
    }

    /// `leaderboard` with `enabled === true`.
    public struct Board: Sendable, Equatable {
        public let rows: [Rank]
        public let myRank: Int?
        public let isFinal: Bool
        public init(rows: [Rank], myRank: Int?, isFinal: Bool) {
            self.rows = rows
            self.myRank = myRank
            self.isFinal = isFinal
        }
    }

    /// The rewards `rewardJson` really configures (MP `_rewards`), in its order.
    public enum Reward: Sendable, Equatable {
        case badge
        case coupon
        case experience(String)
        /// The group coupon; `goalOn`: the organizer opened the city goal (enabled and a threshold above 0).
        case collective(goalOn: Bool)
    }

    /// `collective` with `enabled === true`.
    public struct Collective: Sendable, Equatable {
        public let percent: Int?
        public let current: Int?
        public let threshold: Int?
        /// A valid group coupon is configured: only then the page promises it.
        public let hasReward: Bool
        public init(percent: Int?, current: Int?, threshold: Int?, hasReward: Bool) {
            self.percent = percent
            self.current = current
            self.threshold = threshold
            self.hasReward = hasReward
        }
    }

    public let board: Board?
    public let rewards: [Reward]
    public let collective: Collective?

    public init(board: Board?, rewards: [Reward], collective: Collective?) {
        self.board = board
        self.rewards = rewards
        self.collective = collective
    }

    public var isEmpty: Bool { board == nil && rewards.isEmpty && collective == nil }
}

/// The words of `L11OfficialStandingsSection`, apart from the view so they can be tested.
public enum L11OfficialStandingsCopy {
    /// MP `_board.chip`: 第 N 名 once final, 暂列第 N 名 before; nothing without a rank.
    public static func chip(_ board: L11OfficialStandings.Board) -> CheinCopy? {
        guard let rank = board.myRank, rank > 0 else { return nil }
        if board.isFinal { return CheinCopy(zh: "第 \(rank) 名", en: "Rank \(rank)") }
        return CheinCopy(zh: "暂列第 \(rank) 名", en: "Rank \(rank) so far")
    }

    /// MP `_rewards` words without the emoji.
    public static func title(_ reward: L11OfficialStandings.Reward) -> CheinCopy {
        switch reward {
        case .badge: return CheinCopy(zh: "结算限定徽章", en: "Results badge")
        case .coupon: return CheinCopy(zh: "结算专属券", en: "Results coupon")
        case .experience(let amount): return CheinCopy(zh: "\(amount) 成长值", en: "\(amount) growth points")
        case .collective: return CheinCopy(zh: "集体达标券", en: "Group goal coupon")
        }
    }

    /// MP `_collectiveRewardText`: the group coupon says both conditions.
    public static func subtitle(_ reward: L11OfficialStandings.Reward) -> CheinCopy? {
        guard case .collective(let goalOn) = reward else { return nil }
        if goalOn {
            return CheinCopy(zh: "全城达标且本人完成全部任务后发放", en: "Given when the city goal is met and you finish every task")
        }
        return CheinCopy(zh: "主办方未开启全城达标，开启后达标且本人完成全部任务才发放",
                         en: "The city goal isn't on. Once on, it's given when the goal is met and you finish every task")
    }

    public static func symbol(_ reward: L11OfficialStandings.Reward) -> String {
        switch reward {
        case .badge: return "medal.fill"
        case .coupon: return "ticket"
        case .experience: return "sparkles"
        case .collective: return "person.3"
        }
    }
}

private struct L11OfficialOpsKey: EnvironmentKey {
    static let defaultValue: (any L11OfficialOpsData)? = nil
}

extension EnvironmentValues {
    /// Set only by the live root of an official-ops page; the pictures (CheinHost, previews) keep their samples.
    var l11OfficialOps: (any L11OfficialOpsData)? {
        get { self[L11OfficialOpsKey.self] }
        set { self[L11OfficialOpsKey.self] = newValue }
    }
}

/// Which official-ops pages read the server in this build; the others keep their unavailable state.
public enum L11OfficialLive {
    public static let pageIDs: Set<String> = ["official-inbox", "official-mine"]
    public static func serves(_ pageID: String) -> Bool { pageIDs.contains(pageID) }
}

/// What the inbox page shows after a reply, per card.
enum L11OpsReplyState: Equatable {
    case failed(L11OpsResponse)
    case refused(String?)
    case unconfirmed
}

/// The reply rules of the live inbox, apart from the view so they can be tested.
enum L11OpsReplyRule {
    /// The card line after a reply; nil when the reply was applied (the list is read again).
    static func state(after write: L11OpsWrite, action: L11OpsResponse) -> L11OpsReplyState? {
        switch write {
        case .done, .signedOut: return nil
        case .refused(let sentence): return .refused(sentence)
        case .notSent: return .failed(action)
        case .unconfirmed: return .unconfirmed
        }
    }

    /// Mini-program `readbackMismatch`: after an accept the row is ACCEPTED or ACTIVE; after decline / withdraw it is gone.
    static func settled(_ rows: [L11OpsInvite], id: Int, action: L11OpsResponse) -> Bool {
        let row = rows.first { $0.id == id }
        if action == .accept { return row?.status == .accepted || row?.status == .active }
        return row == nil
    }
}

// MARK: - Live data of official-organizer (主办控制台)
//
// The app registers `L11OrganizerData` (App/CheinDataLiveRegistry.swift, `L11OrganizerLive`) over the calls the old console
// uses (`App/OfficialOrganizerConsoleView.swift`, `Core/OfficialOrganizer.swift`, `coordinator.organizer`):
// `GET api/official/v2/events/{id}/publish-check`, the event's state, `POST api/official/command` (schedule, pause, resume)
// with a request id saved before it is sent, `…/command/query` and `…/command/cancel`; attendance through
// `GET api/official/events/{id}/attendance/manage` and the `attendance-config` / `attendance-verify` commands.
// Mini-program: pages/activity/official-organizer, pages/activity/components/event-attendance (organizer).

public enum L11OrganizerAction: String, Sendable, Equatable, CaseIterable { case schedule, pause, resume }

/// The console as the server sent it: publish-check and the event state. Unknown facts stay unknown.
public struct L11OrganizerConsole: Sendable, Equatable {
    public let title: String
    /// Lifecycle (`status`); nil when the server sent no integer.
    public let status: Int?
    /// `controlState` PAUSED / NORMAL; nil when unknown.
    public let paused: Bool?
    public let pausedReason: String
    public let resumeNote: String
    /// False when publish-check sent no blocker list: unknown, never "passed".
    public let checkKnown: Bool
    public let blockers: [String]
    public let risks: [String]
    /// The actions the event state allows now (`OfficialOrganizerRules.availability`; publish also needs a passed check).
    public let allowed: Set<L11OrganizerAction>
    /// The state read found no event (a draft missing from 我发布的).
    public let missing: Bool

    public init(title: String, status: Int?, paused: Bool?, pausedReason: String, resumeNote: String, checkKnown: Bool,
                blockers: [String], risks: [String], allowed: Set<L11OrganizerAction>, missing: Bool) {
        self.title = title
        self.status = status
        self.paused = paused
        self.pausedReason = pausedReason
        self.resumeNote = resumeNote
        self.checkKnown = checkKnown
        self.blockers = blockers
        self.risks = risks
        self.allowed = allowed
        self.missing = missing
    }

    public var checkPassed: Bool { checkKnown && blockers.isEmpty }
}

/// A command sent without a proving answer, kept on the device until a receipt settles it (MP `commandRecovery`).
public struct L11OrganizerPending: Sendable, Equatable {
    public let action: L11OrganizerAction
    public let requestID: String
    public init(action: L11OrganizerAction, requestID: String) {
        self.action = action
        self.requestID = requestID
    }
}

public enum L11OrganizerLoad: Sendable, Equatable {
    case loaded(L11OrganizerConsole, pending: L11OrganizerPending?)
    case signedOut
    /// publish-check refused: not this event's organizer. The server's sentence when it sent one.
    case denied(String?)
    /// No usable answer; `accountChanged` when the signed-in account changed during the read.
    case failed(accountChanged: Bool)
}

/// The results of a console write: done, refused with the server's reason, not confirmed, signed out, or nothing sent.
public enum L11OrganizerResult: Sendable, Equatable {
    /// The server's receipt APPLIED, with its message; `seen` is false when the read-back does not show it yet.
    case applied(String?, seen: Bool)
    case refused(String?)
    /// A request that never ran was stopped (`CANCELLED`).
    case cancelled
    /// Sent, no proving answer: the request id is kept for 查询原请求 / 按原输入重试 / 终止.
    case unconfirmed
    case signedOut
    /// Nothing went out (the state does not allow it, the form is incomplete, or another request is still open).
    case notSent
}

public enum L11OrganizerRecovery: Sendable, Equatable { case query, retry, cancel }

/// 联络与签到 as `GET api/official/events/{id}/attendance/manage` sent it (MP event-attendance, organizer).
public struct L11OrganizerAttendance: Sendable, Equatable {
    /// MP `dutyLabel`: 未配置值班联络 / 值班尚未开始 / 配置的值班时段内 / 值班已结束 / 值班状态未知.
    public let duty: L11LiveCopy
    /// Beijing time `YYYY-MM-DDTHH:mm 至 …`; nil when not set.
    public let dutyWindow: String?
    public let checkinWindow: String?
    public let meetingName: String
    public let meetingAddress: String
    public let phone: String
    public let backupPhone: String
    /// The form as the server holds it, in the MP's field order and text (`FIELDS`).
    public let fields: [String: String]
    public let publicConfirmed: Bool
    public let configVersion: Int?

    public init(duty: L11LiveCopy, dutyWindow: String?, checkinWindow: String?, meetingName: String, meetingAddress: String,
                phone: String, backupPhone: String, fields: [String: String], publicConfirmed: Bool, configVersion: Int?) {
        self.duty = duty
        self.dutyWindow = dutyWindow
        self.checkinWindow = checkinWindow
        self.meetingName = meetingName
        self.meetingAddress = meetingAddress
        self.phone = phone
        self.backupPhone = backupPhone
        self.fields = fields
        self.publicConfirmed = publicConfirmed
        self.configVersion = configVersion
    }
}

/// A save of 联系与签到配置 that got no answer: what was typed, sent again only as it was.
public struct L11OrganizerOpenSave: Sendable, Equatable {
    public let fields: [String: String]
    public let publicConfirmed: Bool

    public init(fields: [String: String], publicConfirmed: Bool) {
        self.fields = fields
        self.publicConfirmed = publicConfirmed
    }
}

@MainActor
public protocol L11OrganizerData: AnyObject {
    var isSignedIn: Bool { get }
    /// publish-check, then the event state. A request still open from an earlier visit comes back as `pending`.
    func load(eventID: Int) async -> L11OrganizerLoad
    /// publish-check only: true when the server lets this account open the console (the entry rows of official-detail and
    /// 我发布的). No answer, a refusal and a guest are all false.
    func canOrganize(eventID: Int) async -> Bool
    /// The request id is saved before the send; while one is open no second command goes out (`.notSent`).
    func command(eventID: Int, _ action: L11OrganizerAction, picks: [String: String], extras: [String: String],
                 resumeNote: String) async -> L11OrganizerResult
    func recover(eventID: Int, _ mode: L11OrganizerRecovery) async -> L11OrganizerResult
    func attendance(eventID: Int) async -> L11OpsRead<L11OrganizerAttendance>
    /// `attendance-config` with the MP's form (`fields`, Beijing times `YYYY-MM-DDTHH:mm`). An unconfirmed save is sent
    /// again only with the same request id and the same input.
    func saveAttendance(eventID: Int, fields: [String: String], publicConfirmed: Bool, configVersion: Int?) async -> L11OrganizerResult
    /// The unconfirmed save of this event, also from an earlier visit of the page: the form shows it, locked, until its
    /// result is known. A save with another input is not sent meanwhile (`.unconfirmed`).
    func openSave(eventID: Int) -> L11OrganizerOpenSave?
    /// `attendance-verify` with a full 64-character code; the same request id for the same code while unconfirmed.
    func verify(eventID: Int, code: String) async -> L11OrganizerResult
}

private struct L11OrganizerKey: EnvironmentKey {
    static let defaultValue: (any L11OrganizerData)? = nil
}

private struct L11OrganizerEventKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    /// Set only by the live root of 主办控制台 and the live pages that push it; the pictures keep their samples.
    var l11Organizer: (any L11OrganizerData)? {
        get { self[L11OrganizerKey.self] }
        set { self[L11OrganizerKey.self] = newValue }
    }

    /// The `id` of a routed 主办控制台 root (the lane root reads no params of its own).
    var l11OrganizerEventID: String? {
        get { self[L11OrganizerEventKey.self] }
        set { self[L11OrganizerEventKey.self] = newValue }
    }
}

/// The form rules of the live console, apart from the view so they can be tested.
public enum L11OrganizerRule {
    /// MP event-attendance `FIELDS`, in order: key, Chinese label, English label.
    public static let attendanceFields: [(key: String, zh: String, en: String)] = [
        ("phone", "公开值班电话", "Public duty phone"), ("role", "值班岗位", "Duty role"),
        ("backupPhone", "备用电话（选填）", "Backup phone (optional)"), ("backupRole", "备用岗位", "Backup role"),
        ("dutyStart", "值班开始（北京时间 YYYY-MM-DDTHH:mm）", "Duty starts (Beijing time YYYY-MM-DDTHH:mm)"),
        ("dutyEnd", "值班结束（北京时间 YYYY-MM-DDTHH:mm）", "Duty ends (Beijing time YYYY-MM-DDTHH:mm)"),
        ("meetingName", "集合点名称", "Meeting point name"), ("meetingAddress", "集合点地址", "Meeting point address"),
        ("latitude", "纬度", "Latitude"), ("longitude", "经度", "Longitude"),
        ("checkinOpenAt", "签到开始（北京时间 YYYY-MM-DDTHH:mm）", "Check-in opens (Beijing time YYYY-MM-DDTHH:mm)"),
        ("checkinCloseAt", "签到结束（北京时间 YYYY-MM-DDTHH:mm）", "Check-in closes (Beijing time YYYY-MM-DDTHH:mm)")
    ]
    /// MP `TIMES`.
    public static let timeKeys: Set<String> = ["dutyStart", "dutyEnd", "checkinOpenAt", "checkinCloseAt"]

    /// MP `verify`: only a full code of 64 lowercase hex characters is sent.
    public static func isFullCode(_ code: String) -> Bool {
        let text = code.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.count == 64 && text.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    /// MP official-organizer `onAction`: all four pause fields need a preset or a note.
    public static func pauseComplete(picks: [String: String], extras: [String: String]) -> Bool {
        ["reason", "impactScope", "alternativePlan", "notificationPlan"].allSatisfy { key in
            !(picks[key] ?? "").isEmpty || !(extras[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private static func formatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 8 * 3600) ?? .current
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return formatter
    }

    /// MP `formatted(ms)`: Beijing time `YYYY-MM-DDTHH:mm`.
    public static func beijing(_ ms: Double) -> String {
        formatter().string(from: Date(timeIntervalSince1970: ms / 1000))
    }

    /// MP `Date.parse(value + ':00+08:00')`, only when it prints back the same (`formatted(c[key]) !== value`).
    public static func beijingMS(_ text: String) -> Int64? {
        guard text.count == 16, let date = formatter().date(from: text) else { return nil }
        let ms = Int64((date.timeIntervalSince1970 * 1000).rounded())
        return beijing(Double(ms)) == text ? ms : nil
    }

    /// MP `saveConfig`: the first problem of the form in field order, then the public confirmation; nil when it may be sent.
    public static func attendanceProblem(_ fields: [String: String], publicConfirmed: Bool) -> L11LiveCopy? {
        for field in attendanceFields {
            let value = fields[field.key] ?? ""
            if timeKeys.contains(field.key) {
                if value.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$", options: .regularExpression) == nil {
                    return L11LiveCopy(zh: "时段请填写完整北京时间", en: "Enter each time in full, Beijing time")
                }
                if beijingMS(value) == nil { return L11LiveCopy(zh: "时间无效", en: "That time isn't valid") }
            } else if field.key == "latitude" || field.key == "longitude" {
                let text = value.trimmingCharacters(in: .whitespaces)
                if text.isEmpty { return L11LiveCopy(zh: "请填写集合点坐标", en: "Enter the meeting point's coordinates") }
                guard let number = Double(text), number.isFinite else {
                    return L11LiveCopy(zh: "坐标无效", en: "Those coordinates aren't valid")
                }
            }
        }
        if !publicConfirmed { return L11LiveCopy(zh: "请确认联系方式可公开", en: "Confirm the contacts may be public") }
        return nil
    }
}

/// The publish-check lines are written by the server's code, not by people (`OfficialEventV2ServiceImpl`
/// `check.block` / `check.risk`), so the English page maps them; codes, ids and names inside them stay as sent.
/// A line not known here reads as one English sentence of our own on the English page, never as Chinese.
public enum L11OrganizerCheckWords {
    private static let exact: [String: String] = [
        "活动不存在": "The event doesn’t exist",
        "历史 V1 活动不能按 V2 发布": "An older V1 event can’t be published this way",
        "参与型活动至少需要一项任务": "A participation event needs at least one task",
        "报名、开始、结束和结算完成时间均不能为空": "Set the sign-up, start, end and settlement times",
        "时间必须满足 报名开始 < 活动开始 < 活动结束 < 结算完成": "Times must run sign-up < start < end < settlement",
        "参与型活动必须恰有一位已接受的有效主办方": "A participation event needs exactly one accepted organizer",
        "ROAM_SESSION_AREA 是 P1，P0 不允许发布": "ROAM_SESSION_AREA can’t be published yet",
        "EVENT_POINT_ARRIVAL 尚未完成 Gate 0 受控定位验证，不能发布或计奖": "EVENT_POINT_ARRIVAL isn’t verified yet; it can’t be published or rewarded",
        "ROAM_POI_ARRIVAL 尚未完成 Gate 0 抗伪造到达事实验证，不能发布或自动计奖": "ROAM_POI_ARRIVAL isn’t verified yet; it can’t be published or rewarded",
        "ROAM_AREA 在 P0 仅可展示，不能作为任务目标": "ROAM_AREA is display only and can’t be a task target",
        "DISPLAY_ONLY 不能作为任务目标": "DISPLAY_ONLY can’t be a task target",
        "引用绑定缺少来源对象": "A reference binding has no source",
        "P0 同一绑定只能对应一个可计奖任务，避免来源事实跨任务复用": "One binding can serve only one rewarded task",
        "存在空绑定": "There is an empty binding",
        "SELF_RUN 不能配置外部履约需求": "A self-run event can’t have outside fulfillment needs",
        "未知承接策略": "Unknown fulfillment policy"
    ]
    /// (prefix, suffix, English before, English after): the part between them (a code or an id) stays as sent.
    private static let framed: [(String, String, String, String)] = [
        ("任务 ", " 缺少绑定", "Task ", " has no binding"),
        ("任务 ", " 的 required_count 必须为 1", "Task ", ": required_count must be 1"),
        ("任务 ", " 与绑定类型不兼容", "Task ", " doesn’t fit its binding type"),
        ("任务 ", " 的绑定来源模式不兼容，无法由服务端证据适配器核验", "Task ", ": its binding source can’t be verified by the server"),
        ("任务 ", " 的可用开始必须早于结束", "Task ", ": its start must be before its end"),
        ("任务 ", " 的可用开始不能早于活动开始", "Task ", " can’t start before the event"),
        ("任务 ", " 的可用结束不能晚于活动结束", "Task ", " can’t end after the event"),
        ("绑定 ", " 的来源模式与绑定类型不兼容", "Binding ", ": its source doesn’t fit its type"),
        ("绑定 ", " 的活动自有点坐标或半径不合法", "Binding ", ": the point’s coordinates or radius aren’t valid"),
        ("绑定 ", " 缺少来源对象", "Binding ", " has no source"),
        ("绑定 ", " 与活动城市不一致", "Binding ", " isn’t in the event’s city"),
        ("引用 POI 不可用：", "", "Referenced place unavailable: ", ""),
        ("引用主题不可用：", "", "Referenced theme unavailable: ", ""),
        ("官方主办账号不可用：", "", "Official organizer account unavailable: ", ""),
        ("商家承接主体不可用：", "", "Partner merchant unavailable: ", ""),
        ("俱乐部承接主体不可用：", "", "Partner club unavailable: ", ""),
        ("承接主体类型不合法：", "", "Partner type isn’t valid: ", ""),
        ("关键履约缺口：", "", "Key fulfillment gap: ", "")
    ]

    /// The English form of one server line.
    public static func english(_ line: String) -> String {
        let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if let hit = exact[text] { return hit }
        for (head, tail, enHead, enTail) in framed where text.hasPrefix(head) && text.hasSuffix(tail) {
            let middle = String(text.dropFirst(head.count).dropLast(tail.count))
            if !middle.isEmpty, !hasHan(middle) { return enHead + middle + enTail }
        }
        return hasHan(text) ? "A setup item needs fixing" : text
    }

    /// One line per language: Chinese as sent, joined with 、; English mapped, joined with "; ".
    public static func joined(_ lines: [String], english: Bool) -> String {
        english ? lines.map(Self.english).joined(separator: "; ") : lines.joined(separator: "、")
    }

    /// True when the text holds Chinese characters (the App console asks this of its own server lines).
    public static func hasChinese(_ text: String) -> Bool { hasHan(text) }

    static func hasHan(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) || (0x3400...0x4DBF).contains($0.value) }
    }
}
