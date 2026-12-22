import CheinDesign
import Foundation

// MARK: - O10 (12-24) · 导演台 live rules
//
// Three rules the director desk and the team-status board share, kept free of SwiftUI and unit-tested:
// 1. Live status while an event runs: refreshes may overlap (15 s poll + pull / toolbar refresh); only the newest
//    answer is applied, and the change between two boards is what gets announced.
// 2. Merchant invitations from a club director: invite → accept / decline / expire, or revoke by the director while
//    pending; every step is appended to an audit trail (who, what, when). Illegal steps change nothing.
// 3. Who may direct: only a club role grant (owner, or an admin preset holding 导演台). A guide recommendation or a
//    guide certificate never grants director permissions.

// MARK: 1 · live status

/// Hands out request tickets and accepts only the newest finished one (an older reply landing late is dropped).
struct L09BoardSequencer: Equatable {
    private(set) var issued = 0
    private(set) var applied = 0

    mutating func next() -> Int {
        issued += 1
        return issued
    }

    /// True when the reply for `ticket` should replace what is shown.
    mutating func accept(_ ticket: Int) -> Bool {
        guard ticket > applied, ticket <= issued else { return false }
        applied = ticket
        return true
    }
}

/// One team's change between two boards.
struct L09BoardChange: Equatable {
    enum Kind: Equatable {
        case state(from: L09BoardTeamState, to: L09BoardTeamState)
        case progress(from: Int, to: Int)
        case issue(String)
        case joined
        case gone
    }
    let teamID: String
    let name: String
    let kind: Kind
}

enum L09BoardDiff {
    /// State changes first, then progress, then a new issue; one change per team (the most important one).
    static func changes(from old: L09LiveBoard?, to new: L09LiveBoard) -> [L09BoardChange] {
        guard let old else { return [] }
        let before = Dictionary(old.teams.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var out: [L09BoardChange] = []
        for team in new.teams {
            guard let was = before[team.id] else {
                out.append(L09BoardChange(teamID: team.id, name: team.name, kind: .joined))
                continue
            }
            if was.state != team.state {
                out.append(L09BoardChange(teamID: team.id, name: team.name, kind: .state(from: was.state, to: team.state)))
            } else if team.done > was.done {
                out.append(L09BoardChange(teamID: team.id, name: team.name, kind: .progress(from: was.done, to: team.done)))
            } else if let issue = team.issue, issue != was.issue {
                out.append(L09BoardChange(teamID: team.id, name: team.name, kind: .issue(issue)))
            }
        }
        let now = Set(new.teams.map(\.id))
        for team in old.teams where !now.contains(team.id) {
            out.append(L09BoardChange(teamID: team.id, name: team.name, kind: .gone))
        }
        return out
    }

    static func line(_ change: L09BoardChange) -> CheinCopy {
        switch change.kind {
        case .state(_, .finished): return CheinCopy(zh: "\(change.name) 已完成", en: "\(change.name) finished")
        case .state(_, .paused): return CheinCopy(zh: "\(change.name) 已暂停", en: "\(change.name) paused")
        case .state(_, .answering): return CheinCopy(zh: "\(change.name) 开始答题", en: "\(change.name) answering")
        case .state(_, .moving): return CheinCopy(zh: "\(change.name) 在路上", en: "\(change.name) on the move")
        case .state(_, .notStarted): return CheinCopy(zh: "\(change.name) 未出发", en: "\(change.name) not started")
        case .progress(_, let to): return CheinCopy(zh: "\(change.name) 完成第 \(to) 站", en: "\(change.name) cleared stop \(to)")
        case .issue(let text): return CheinCopy(zh: "\(change.name) · \(text)", en: "\(change.name) · \(text)")
        case .joined: return CheinCopy(zh: "\(change.name) 已加入", en: "\(change.name) joined")
        case .gone: return CheinCopy(zh: "\(change.name) 已离开", en: "\(change.name) left")
        }
    }

    /// One VoiceOver line for a refresh (nil when nothing changed).
    static func announcement(_ changes: [L09BoardChange]) -> CheinCopy? {
        guard !changes.isEmpty else { return nil }
        let lines = changes.prefix(3).map(line)
        let more = changes.count > 3 ? changes.count - 3 : 0
        let zh = lines.map(\.zh).joined(separator: "，") + (more > 0 ? "，另有 \(more) 队更新" : "")
        let en = lines.map(\.en).joined(separator: ", ") + (more > 0 ? ", \(more) more updated" : "")
        return CheinCopy(zh: zh, en: en)
    }
}

// MARK: 3 · who may direct

/// Where an account's standing in a club comes from. Only `owner` and `admin(director: true)` open the desk.
enum L09DeskGrant: Equatable, Hashable {
    case owner
    /// A club admin; `director` is the 导演台 permission of the admin's preset.
    case admin(director: Bool)
    /// Recommended as a guide (导游推荐) by a director or the platform — a profile signal, not a role.
    case guideRecommended
    /// 持导游 / 旅游资质 on the host application — informational.
    case guideCertified
    case member
}

enum L09DeskAccess {
    static func canDirect(_ grants: Set<L09DeskGrant>) -> Bool {
        grants.contains(.owner) || grants.contains(.admin(director: true))
    }

    /// Inviting and revoking merchants is the director's; a merchant only answers its own invitation.
    static func canInviteMerchants(_ grants: Set<L09DeskGrant>) -> Bool { canDirect(grants) }
}

// MARK: 2 · merchant invitations

enum L09InviteActor: Equatable, Hashable {
    case director(String)
    case merchant(String)
    case system
}

enum L09InviteAction: String, Equatable {
    case invite, accept, decline, revoke, expire, reinvite
}

struct L09InviteAudit: Equatable {
    let at: Date
    let actor: L09InviteActor
    let action: L09InviteAction
    let inviteID: String
    let note: String?
}

enum L09InviteError: Error, Equatable {
    case notDirector
    case notThisMerchant
    case notPending
    case alreadyInvited
    case stopTaken
    case unknownInvite
}

struct L09MerchantInvite: Equatable, Identifiable {
    enum Status: Equatable { case pending, accepted, declined, expired, revoked }
    let id: String
    let merchantID: String
    let stopID: String
    var status: Status
    let sentAt: Date
    let replyBy: Date
}

/// The director's invitations for one session, with an append-only audit trail.
struct L09InviteBook: Equatable {
    private(set) var invites: [L09MerchantInvite] = []
    private(set) var audit: [L09InviteAudit] = []
    private var counter = 0

    init(invites: [L09MerchantInvite] = []) {
        self.invites = invites
        self.counter = invites.count
    }

    func invite(_ id: String) -> L09MerchantInvite? { invites.first { $0.id == id } }

    @discardableResult
    mutating func send(merchant: String, stop: String, by director: String, grants: Set<L09DeskGrant>,
                       at now: Date, replyWithin: TimeInterval = 72 * 3600) -> Result<String, L09InviteError> {
        guard L09DeskAccess.canInviteMerchants(grants) else { return .failure(.notDirector) }
        if invites.contains(where: { $0.stopID == stop && $0.status == .accepted }) { return .failure(.stopTaken) }
        if invites.contains(where: { $0.stopID == stop && $0.merchantID == merchant && $0.status == .pending }) {
            return .failure(.alreadyInvited)
        }
        let again = invites.contains { $0.stopID == stop && $0.merchantID == merchant }
        counter += 1
        let id = "inv-\(counter)"
        invites.append(L09MerchantInvite(id: id, merchantID: merchant, stopID: stop, status: .pending,
                                         sentAt: now, replyBy: now.addingTimeInterval(replyWithin)))
        audit.append(L09InviteAudit(at: now, actor: .director(director), action: again ? .reinvite : .invite,
                                    inviteID: id, note: nil))
        return .success(id)
    }

    @discardableResult
    mutating func revoke(_ id: String, by director: String, grants: Set<L09DeskGrant>, at now: Date,
                         reason: String? = nil) -> Result<Void, L09InviteError> {
        guard L09DeskAccess.canInviteMerchants(grants) else { return .failure(.notDirector) }
        return transition(id, to: .revoked, actor: .director(director), action: .revoke, at: now, note: reason)
    }

    @discardableResult
    mutating func answer(_ id: String, merchant: String, accept: Bool, at now: Date) -> Result<Void, L09InviteError> {
        guard let current = invite(id) else { return .failure(.unknownInvite) }
        guard current.merchantID == merchant else { return .failure(.notThisMerchant) }
        if now >= current.replyBy {
            expireDue(at: now)
            return .failure(.notPending)
        }
        if accept, invites.contains(where: { $0.stopID == current.stopID && $0.status == .accepted }) {
            return .failure(.stopTaken)
        }
        return transition(id, to: accept ? .accepted : .declined, actor: .merchant(merchant),
                          action: accept ? .accept : .decline, at: now, note: nil)
    }

    /// Pending invitations past their reply date expire (system actor). Returns the ids that expired.
    @discardableResult
    mutating func expireDue(at now: Date) -> [String] {
        let due = invites.filter { $0.status == .pending && now >= $0.replyBy }.map(\.id)
        for id in due { _ = transition(id, to: .expired, actor: .system, action: .expire, at: now, note: nil) }
        return due
    }

    private mutating func transition(_ id: String, to status: L09MerchantInvite.Status, actor: L09InviteActor,
                                     action: L09InviteAction, at now: Date, note: String?) -> Result<Void, L09InviteError> {
        guard let index = invites.firstIndex(where: { $0.id == id }) else { return .failure(.unknownInvite) }
        guard invites[index].status == .pending else { return .failure(.notPending) }
        invites[index].status = status
        audit.append(L09InviteAudit(at: now, actor: actor, action: action, inviteID: id, note: note))
        return .success(())
    }
}

extension L09InviteAction {
    var copy: CheinCopy {
        switch self {
        case .invite: CheinCopy(zh: "发出邀请", en: "Invited")
        case .reinvite: CheinCopy(zh: "再次邀请", en: "Invited again")
        case .accept: CheinCopy(zh: "商家接受", en: "Merchant accepted")
        case .decline: CheinCopy(zh: "商家拒绝", en: "Merchant declined")
        case .revoke: CheinCopy(zh: "已撤回", en: "Withdrawn")
        case .expire: CheinCopy(zh: "已过期", en: "Expired")
        }
    }
}
