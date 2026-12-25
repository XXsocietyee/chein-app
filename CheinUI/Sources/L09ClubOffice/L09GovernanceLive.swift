import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - Live data seam for `club-governance` (成员治理)
//
// The app registers `L09ClubOfficeLive` as `L09GovernanceData` (App/CheinDataL09ClubOfficeGovernanceLive.swift). It
// reads the same three governance reads the old 管理 tab's 成员治理 sections used (`ClubOpsGovernanceMembersSection`,
// `ClubOpsBanSection`, `ClubOpsCaseSection`): `.members` (api/club/members), `.bans` (api/club/governance/list) and
// `.cases` (api/club/governance/cases/mine), and sends writes only through the existing
// `ClubGovernanceCoordinator` prepare + confirm (ban / unban / owner transfer / report / appeal).

/// One member the viewer may ban or hand the club to (the owner row is excluded, as the old list did).
public struct L09GovMember: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    /// The member's picture, when the read carries one.
    public let avatarURL: String?

    public init(id: Int, name: String, avatarURL: String? = nil) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
    }
}

/// One 治理记录 row.
public struct L09GovBan: Sendable, Equatable, Identifiable {
    public let id: Int
    public let memberID: Int
    public let name: String
    public let platform: Bool
    /// `active`, `expired` or `lifted`.
    public let status: String
    public let bannedAt: String
    /// `至 …` end, nil when unknown.
    public let until: String?
    public let platformPermanent: Bool
    public let note: String?
    /// Present only on an ACTIVE CLUB ban (the unban review's version anchor).
    public let unbanVersion: Int?

    public init(id: Int, memberID: Int, name: String, platform: Bool, status: String, bannedAt: String, until: String?,
                platformPermanent: Bool, note: String?, unbanVersion: Int?) {
        self.id = id
        self.memberID = memberID
        self.name = name
        self.platform = platform
        self.status = status
        self.bannedAt = bannedAt
        self.until = until
        self.platformPermanent = platformPermanent
        self.note = note
        self.unbanVersion = unbanVersion
    }
}

/// One 我的平台工单 row.
public struct L09GovCase: Sendable, Equatable, Identifiable {
    public let id: Int
    /// `APPEAL`, `REPORT_MEMBER`, `REPORT_CLUB` or `REPORT_ACTIVITY`.
    public let kind: String
    public let reason: String
    public let submittedAt: String
    public let decision: String?
    /// `pending`, `approved` or `rejected`.
    public let status: String

    public init(id: Int, kind: String, reason: String, submittedAt: String, decision: String?, status: String) {
        self.id = id
        self.kind = kind
        self.reason = reason
        self.submittedAt = submittedAt
        self.decision = decision
        self.status = status
    }
}

/// The viewer's own active ban, when the server says there is one (封禁申诉).
public struct L09GovActiveBan: Sendable, Equatable {
    public let platform: Bool
    public let bannedAt: String
    public let until: String?
    public let platformPermanent: Bool
    public let reason: String?

    public init(platform: Bool, bannedAt: String, until: String?, platformPermanent: Bool, reason: String?) {
        self.platform = platform
        self.bannedAt = bannedAt
        self.until = until
        self.platformPermanent = platformPermanent
        self.reason = reason
    }
}

/// Everything the page needs for one club.
public struct L09GovernanceSnapshot: Sendable, Equatable {
    /// The viewer may ban / unban (`club:member:manage`); false shows the appeal view only.
    public let canManage: Bool
    /// The viewer is the club owner (转让主理人).
    public let isOwner: Bool
    public let members: [L09GovMember]
    public let bans: [L09GovBan]
    public let cases: [L09GovCase]
    /// nil = no active ban (or not reported by this backend).
    public let activeBan: L09GovActiveBan?
    /// Reports are filed by active members.
    public let canReport: Bool
    /// The writes this build may send ("ban", "unban", "transfer", "report", "appeal"); nil when not known. A closed
    /// write has no row, so nobody types a reason for a write that can't leave.
    public let writable: Set<String>?

    public init(canManage: Bool, isOwner: Bool, members: [L09GovMember], bans: [L09GovBan], cases: [L09GovCase],
                activeBan: L09GovActiveBan?, canReport: Bool, writable: Set<String>? = nil) {
        self.writable = writable
        self.canManage = canManage
        self.isOwner = isOwner
        self.members = members
        self.bans = bans
        self.cases = cases
        self.activeBan = activeBan
        self.canReport = canReport
    }
}

/// A governance write, sent through the app's existing review + confirm.
public enum L09GovernanceWrite: Sendable, Equatable {
    case ban(memberID: Int, days: Int, reason: String)
    case unban(banID: Int, version: Int, note: String)
    case transfer(memberID: Int, reason: String)
    case report(memberID: Int, reason: String)
    case appeal(reason: String)
}

public enum L09GovernanceWriteResult: Sendable, Equatable {
    case done
    /// The write is not open in this build (the coordinator's gate); nothing was sent.
    case unavailable
    /// Refused or failed; the server's sentence when it gave one (else empty).
    case failed(message: String)
    /// Ban, unban or appeal without a clear answer: locked until 查看结果 reads the result.
    case unconfirmed
}

@MainActor public protocol L09GovernanceData: AnyObject {
    func l09Governance(clubID: Int) async -> CheinLoad<L09GovernanceSnapshot>
    func l09GovernanceSend(_ write: L09GovernanceWrite, clubID: Int) async -> L09GovernanceWriteResult
    /// 查看结果 after an unconfirmed ban, unban or appeal: true once a read shows the result. Never sends.
    func l09GovernanceCheck(_ write: L09GovernanceWrite, clubID: Int) async -> Bool
}

public extension L09GovernanceData {
    func l09GovernanceCheck(_ write: L09GovernanceWrite, clubID: Int) async -> Bool { false }
}

enum L09GovernanceLiveMap {
    @MainActor static var data: L09GovernanceData? { CheinData.resolve(L09GovernanceData.self) }

    /// The ban durations the server accepts, in the page's order (7 / 30 / 90 天).
    static let days: [Int] = [7, 30, 90]

    static func source(_ platform: Bool) -> CheinCopy {
        platform ? CheinCopy(zh: "平台治理", en: "Platform governance") : CheinCopy(zh: "俱乐部治理", en: "Club governance")
    }

    /// 至 12月20日 / until Dec 20; nothing when the read does not say how long.
    static func expiry(until: String?, platformPermanent: Bool) -> CheinCopy {
        if platformPermanent { return CheinCopy(zh: "平台永久封禁", en: "Permanently banned by the platform") }
        guard let day = self.day(until) else { return CheinCopy(zh: "", en: "") }
        return CheinCopy(zh: "至 \(day.zh)", en: "until \(day.en)")
    }

    /// A server day in the HTML's form: `11月20日`, `10月02日` (`Nov 20`). The server's text is China time; a text
    /// that is no date stays as sent; a dash or nothing is nil.
    static func day(_ raw: String?) -> CheinCopy? {
        guard let text = L09OfficeTime.present(raw) else { return nil }
        guard let moment = L09OfficeTime.parse(text) else { return CheinCopy(zh: text, en: text) }
        let civil: (date: String, time: String) = L09EventOpsZone.civil(moment.instant, in: L09EventOpsZone.china)
        let parts: [Substring] = civil.date.split(separator: "-")
        guard parts.count == 3, let month = Int(parts[1]), (1...12).contains(month) else { return CheinCopy(zh: text, en: text) }
        let names: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let dayNumber: Int = Int(parts[2]) ?? 0
        return CheinCopy(zh: "\(month)月\(parts[2])日", en: "\(names[month - 1]) \(dayNumber)")
    }

    /// Parts joined with ` · `, without the ones that are empty.
    static func joined(_ parts: [CheinCopy]) -> CheinCopy {
        let shown: [CheinCopy] = parts.filter { (part: CheinCopy) -> Bool in !part.zh.isEmpty }
        return CheinCopy(
            zh: shown.map { (part: CheinCopy) -> String in part.zh }.joined(separator: " · "),
            en: shown.map { (part: CheinCopy) -> String in part.en }.joined(separator: " · ")
        )
    }

    /// A member without a nickname is 城瘾玩家 / Chein player.
    static func nickname(_ text: String) -> CheinCopy {
        let shown: (zh: String, en: String) = L09OfficeName.person(text)
        return CheinCopy(zh: shown.zh, en: shown.en)
    }

    static func caseType(_ kind: String) -> CheinCopy {
        switch kind {
        case "APPEAL": return CheinCopy(zh: "封禁申诉", en: "Ban appeal")
        case "REPORT_CLUB": return CheinCopy(zh: "俱乐部举报", en: "Club report")
        case "REPORT_ACTIVITY": return CheinCopy(zh: "活动举报", en: "Activity report")
        default: return CheinCopy(zh: "成员举报", en: "Report member")
        }
    }

    /// 当前封禁: `俱乐部治理 · 11月20日 至 12月20日` (the HTML's row), parts the read lacks left out.
    static func appealLine(_ ban: L09GovActiveBan) -> CheinCopy {
        let source: CheinCopy = self.source(ban.platform)
        let start: CheinCopy? = day(ban.bannedAt)
        if !ban.platformPermanent, let end = day(ban.until) {
            guard let start else { return joined([source, CheinCopy(zh: "至 \(end.zh)", en: "until \(end.en)")]) }
            return CheinCopy(zh: "\(source.zh) · \(start.zh) 至 \(end.zh)", en: "\(source.en) · \(start.en) until \(end.en)")
        }
        return joined([source, start ?? CheinCopy(zh: "", en: ""), expiry(until: nil, platformPermanent: ban.platformPermanent)])
    }
}
