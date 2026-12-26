import Foundation
import CheinDesign
import CheinRoute

/// The phone's clock setting (24-Hour Time): 19:30, else 7:30 PM / 下午7:30. Team times read in the place's zone.
enum L10Clock: Equatable, Sendable {
    case twentyFour
    case twelve

    static func phone(_ locale: Locale = Locale.autoupdatingCurrent) -> L10Clock {
        let hour: String = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale) ?? "HH"
        return hour.contains("H") || hour.contains("k") ? .twentyFour : .twelve
    }

    static func locale(_ lang: CheinLang) -> Locale {
        Locale(identifier: lang == .en ? "en_US_POSIX" : "zh_CN")
    }

    func time(_ lang: CheinLang) -> String {
        switch self {
        case .twentyFour: return "HH:mm"
        case .twelve: return lang == .en ? "h:mm a" : "ah:mm"
        }
    }
}

/// Copy for live rows and live write outcomes. Unknown counts are never drawn as zero.
enum L10LiveCopy {
    static func teamed(joined: Int?, max: Int?) -> CheinCopy {
        if let joined, let max {
            return CheinCopy(zh: "已组 \(joined)/\(max)", en: "Teamed \(joined)/\(max)")
        }
        if let joined {
            return CheinCopy(zh: "已组 \(joined) 人", en: "Teamed \(joined)")
        }
        return CheinCopy(zh: "人数加载失败", en: "Member count unavailable")
    }

    /// A person the server names with nothing (or a dash): 城瘾玩家 / Chein player.
    static func person(_ name: String?) -> CheinCopy {
        let text: String = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let blank: Bool = text.isEmpty || text.allSatisfy { (mark: Character) -> Bool in "-—–·.".contains(mark) }
        return blank ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: text, en: text)
    }

    /// my-teams `dateText` (team.js `10/20 10:00 开始`): month/day and time in `zone`, then 开始; nil without a start.
    static func starts(_ start: Date?, zone: TimeZone = CheinZone.eventFallback(), clock: L10Clock = L10Clock.phone()) -> CheinCopy? {
        guard let start else { return nil }
        let format = DateFormatter()
        format.calendar = Calendar(identifier: .gregorian)
        format.timeZone = CheinZone.fixed(zone)
        format.locale = L10Clock.locale(.zh)
        format.dateFormat = "MM/dd " + clock.time(.zh)
        let zh: String = format.string(from: start)
        format.locale = L10Clock.locale(.en)
        format.dateFormat = "MMM d " + clock.time(.en)
        let en: String = format.string(from: start)
        return CheinCopy(zh: "\(zh) 开始", en: "Starts \(en)")
    }

    /// The line under a live row's name (team.js `MT.groups`): 10/20 10:00 开始 for a team the viewer leads or joined;
    /// the session for an application, else 队长 and the leader; 不能再申请这支队伍 for a refused one. Empty: no line.
    static func myTeamsLine(_ row: L10TeamRowData, zone: TimeZone = CheinZone.eventFallback(),
                            clock: L10Clock = L10Clock.phone()) -> CheinCopy {
        let none = CheinCopy(zh: "", en: "")
        switch row.group {
        case .lead, .ok:
            return starts(row.start, zone: zone, clock: clock) ?? none
        case .wait:
            if !row.subtitle.isEmpty { return CheinCopy(zh: row.subtitle, en: row.subtitle) }
            guard let leader = row.leaderName else { return none }
            let name: CheinCopy = person(leader)
            return CheinCopy(zh: "队长 \(name.zh)", en: "Captain \(name.en)")
        case .bad:
            return CheinCopy(zh: "不能再申请这支队伍", en: "You can't apply to this team again")
        }
    }

    /// team-create 场次 (the sample's `12月13日 19:30` / `Dec 13 19:30`) in `zone`.
    static func sessionStart(_ start: Date, lang: CheinLang, zone: TimeZone = CheinZone.eventFallback(),
                             clock: L10Clock = L10Clock.phone()) -> String {
        let format = DateFormatter()
        format.locale = L10Clock.locale(lang)
        format.calendar = Calendar(identifier: .gregorian)
        format.timeZone = CheinZone.fixed(zone)
        format.dateFormat = (lang == .en ? "MMM d " : "M月d日 ") + clock.time(lang)
        return format.string(from: start)
    }

    /// The start shown for a registration: its time when read, else the text it carries; nil when there is none.
    static func registrationStart(_ row: L10TeamRegistrationData, lang: CheinLang, zone: TimeZone = CheinZone.eventFallback(),
                                  clock: L10Clock = L10Clock.phone()) -> String? {
        if let start = row.startsAt { return sessionStart(start, lang: lang, zone: zone, clock: clock) }
        let text: String = row.start.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// my-teams 附近招募 (team.js `已组 2/4 · 1.2 km`): the count and the distance in m / km in both languages.
    static func teamedNear(joined: Int?, max: Int?, meters: Double?) -> CheinCopy {
        let count: CheinCopy = teamed(joined: joined, max: max)
        guard let near = distance(meters) else { return count }
        return CheinCopy(zh: "\(count.zh) · \(near)", en: "\(count.en) · \(near)")
    }

    /// zzz-pickup-teams.js head `GAME.t · GAME.when`: 外滩夜行 · 周五 19:30 within the week, 12月27日 19:30 further out.
    /// Nil without a name (a team without `activityId` has no line).
    /// The HTML's own forms (`周五 19:30`, `12月27日 19:30`; `Fri 19:30`, `Dec 27 19:30`), in the event's zone
    /// (`CheinZone.eventFallback`): no other separator than the HTML's.
    static func sessionLine(name: String?, start: Date?, lang: CheinLang, now: Date = Date(),
                            zone: TimeZone = CheinZone.eventFallback(), clock: L10Clock = L10Clock.phone()) -> String? {
        guard let name, !name.isEmpty else { return nil }
        guard let start else { return name }
        let format = DateFormatter()
        format.locale = L10Clock.locale(lang)
        format.calendar = Calendar(identifier: .gregorian)
        format.timeZone = CheinZone.fixed(zone)
        let soon: Bool = start > now.addingTimeInterval(-12 * 3600) && start < now.addingTimeInterval(6 * 24 * 3600)
        let day: String = soon ? "EEE " : (lang == .en ? "MMM d " : "M月d日 ")
        format.dateFormat = day + clock.time(lang)
        return "\(name) · \(format.string(from: start))"
    }

    /// 320 米 / 1.2 公里 in Chinese (zzz-pickup-teams.js), 320 m / 1.2 km in English.
    static func distance(_ meters: Double?, lang: CheinLang = .en) -> String? {
        guard let meters, meters.isFinite, meters >= 0 else { return nil }
        if meters < 1000 {
            let m: Int = Int(meters.rounded())
            return lang == .zh ? "\(m) 米" : "\(m) m"
        }
        let km: Double = (meters / 100).rounded() / 10
        return lang == .zh ? "\(km) 公里" : "\(km) km"
    }

    static func writeFailure(_ result: L10TeamWriteResult) -> CheinCopy {
        switch result {
        case .rejected(let message, let code):
            return L10Refusal.words(code: code, message: message, else: L10Refusal.general)
        case .notSent:
            return CheinCopy(zh: "暂时不能操作，请稍后再试", en: "Not available right now. Try again later")
        case .unknown:
            return L10Refusal.unconfirmed
        case .signedOut:
            return CheinCopy(zh: "登录后再操作", en: "Sign in to continue")
        case .done:
            return CheinCopy(zh: "已完成", en: "Done")
        }
    }
}

/// Why the server refused a team write, in our own short words (the HTML's where it has them). From the machine code,
/// else from a server sentence the app knows; another reason is shown as the server wrote it (`words`). A lost connection
/// and an answer that never came are not refusals: they keep their own lines.
enum L10Refusal {
    static let general = CheinCopy(zh: "操作失败，请稍后重试", en: "Something went wrong. Try again later")
    /// Sent, but the answer never came.
    static let unconfirmed = CheinCopy(zh: "结果未确认，请稍后刷新", en: "Result not confirmed. Refresh later")

    static let full = CheinCopy(zh: "队伍已满", en: "Team is full")
    static let ticket = CheinCopy(zh: "需要先买这一场的票", en: "Buy a ticket for this session first")
    static let alreadyOnTeam = CheinCopy(zh: "你已在队伍中", en: "You're already on this team")
    static let otherTeam = CheinCopy(zh: "你已在这一场的另一支队伍", en: "You're already on a team for this session")
    static let started = CheinCopy(zh: "场次已开始", en: "The session has started")
    static let underReview = CheinCopy(zh: "队伍审核中", en: "Team under review")
    static let notPublic = CheinCopy(zh: "队伍不公开招募", en: "This team isn't recruiting publicly")
    static let pending = CheinCopy(zh: "申请审核中", en: "Request under review")
    static let declined = CheinCopy(zh: "你的申请已被拒绝", en: "Your request was declined")
    static let blocked = CheinCopy(zh: "暂时不能加入这支队伍", en: "You can't join this team right now")
    static let handled = CheinCopy(zh: "这条申请已处理", en: "This request was already handled")
    static let inviteExpired = CheinCopy(zh: "邀请已失效", en: "Invitation expired")
    static let changed = CheinCopy(zh: "队伍状态已变化，请刷新", en: "The team changed. Refresh")
    static let handover = CheinCopy(zh: "队长移交失败", en: "Couldn't hand off captain")
    static let notMember = CheinCopy(zh: "你已不在这支队伍", en: "You're no longer on this team")
    static let notCaptain = CheinCopy(zh: "你已不是队长", en: "You're no longer the captain")
    static let closed = CheinCopy(zh: "队伍已停止招募", en: "The team stopped recruiting")
    static let verify = CheinCopy(zh: "需要先完成实名认证", en: "Verify your identity first")
    static let gone = CheinCopy(zh: "队伍已不存在", en: "This team no longer exists")
    static let signIn = CheinCopy(zh: "登录后再操作", en: "Sign in to continue")

    static let codes: [String: CheinCopy] = [
        "TEAM_FULL": full,
        "TICKET_REQUIRED": ticket,
        "ALREADY_JOINED": alreadyOnTeam,
        "ALREADY_IN_GAME_TEAM": otherTeam, "SYNTHETIC_ALREADY_IN_TEAM": otherTeam,
        "ACTIVITY_STARTED": started,
        "TEAM_UNDER_REVIEW": underReview,
        "TEAM_NOT_PUBLIC": notPublic,
        "APPLY_PENDING": pending,
        "APPLY_REJECTED": declined,
        "APPLY_BLOCKED": blocked,
        "APPLY_NOT_PENDING": handled, "APPLY_STATE_CHANGED": handled,
        "INVITE_UNAVAILABLE": inviteExpired, "INVITE_EXPIRED": inviteExpired, "INVITE_REVOKED": inviteExpired,
        "TEAM_STATE_CHANGED": changed,
        "LEADER_HANDOVER_FAILED": handover,
        "TEAM_NOT_MEMBER": notMember, "ORIENT_TEAM_NOT_MEMBER": notMember,
        "NOT_LEADER": notCaptain, "NOT_CAPTAIN": notCaptain, "TEAM_NOT_LEADER": notCaptain,
        "RECRUIT_CLOSED": closed, "TEAM_CLOSED": closed,
        "VERIFICATION_REQUIRED": verify,
        "TEAM_NOT_FOUND": gone,
        "NOT_SIGNED_IN": signIn,
    ]

    /// Server sentences the app knows (the mini-program's words), checked in this order when no code says why.
    static let sentences: [(String, CheinCopy)] = [
        ("不是队长", notCaptain), ("非队长", notCaptain), ("已不是队长", notCaptain),
        ("另一支队伍", otherTeam), ("已在其他队伍", otherTeam), ("已加入其他队伍", otherTeam),
        ("已在队伍中", alreadyOnTeam), ("已加入该队伍", alreadyOnTeam), ("已加入队伍", alreadyOnTeam),
        ("已满", full),
        ("实名", verify),
        ("已开始", started), ("已开场", started),
        ("买票", ticket), ("持票", ticket), ("本场票", ticket),
        ("邀请已失效", inviteExpired), ("邀请已过期", inviteExpired), ("邀请码已失效", inviteExpired),
        ("队伍审核中", underReview), ("申请审核中", pending),
        ("已拒绝", declined),
        ("不公开", notPublic),
        ("停止招募", closed),
        ("队伍不存在", gone),
    ]

    static func line(code: String?, message: String?) -> CheinCopy? {
        if let code, let copy = codes[code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()] { return copy }
        guard let message, !message.isEmpty else { return nil }
        return sentences.first { (entry: (String, CheinCopy)) -> Bool in message.contains(entry.0) }?.1
    }

    /// The reason in our own words; a reason the app doesn't know as the server wrote it, in the language it is written
    /// in (the other language says `general`). Never a code, a raw error or a long text.
    static func words(code: String?, message: String?, else general: CheinCopy) -> CheinCopy {
        if let known = line(code: code, message: message) { return known }
        let text: String = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let low: String = text.lowercased()
        guard !text.isEmpty, text.count <= 80, !low.contains("exception"), !low.contains("error") else { return general }
        if hasChinese(text) { return CheinCopy(zh: text, en: general.en) }
        guard let first = text.first, first.isUppercase, text.contains(" "), !text.contains("(") else { return general }
        return CheinCopy(zh: general.zh, en: text)
    }

    private static func hasChinese(_ text: String) -> Bool {
        text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in
            (0x3400...0x4DBF).contains(scalar.value) || (0x4E00...0x9FFF).contains(scalar.value)
        }
    }
}

/// 举报队伍's fixed reasons (mini-program `team-report-sheet`): the Chinese label is the reason sent.
enum L10TeamReportReason: Int, CaseIterable, Identifiable, Sendable {
    case ads, illegal, fraud, abuse, other

    var id: Int { rawValue }

    var copy: CheinCopy {
        switch self {
        case .ads: return CheinCopy(zh: "广告或营销骚扰", en: "Ads or spam")
        case .illegal: return CheinCopy(zh: "色情低俗或违法内容", en: "Sexual or illegal content")
        case .fraud: return CheinCopy(zh: "诈骗或虚假信息", en: "Scam or false information")
        case .abuse: return CheinCopy(zh: "辱骂或人身攻击", en: "Abuse or personal attacks")
        case .other: return CheinCopy(zh: "其他问题", en: "Other")
        }
    }

    /// What the server receives: the source Chinese label, in every language.
    var sent: String { copy.zh }
}
