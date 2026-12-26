import Foundation
import CheinRoute
import CheinDesign

// MARK: - Live data for the clubs lane (club-apply, club-create, club-enroll)
//
// The app registers `L08ClubsLive` (App/CheinDataL08ClubsLive.swift) built from `AppSession`'s club governance
// and club operations services. Previews, CheinHost and tests register nothing, so the pages keep their samples.

/// What `api/publisher/identity/status` says about the signed-in account.
public enum L08HostRole: Sendable, Equatable {
    /// A player who can apply to become a club host.
    case player
    /// A merchant account (cannot also be a club host).
    case merchant
    /// Already a club host.
    case host
    /// No signed-in account.
    case signedOut
}

public struct L08HostStatus: Sendable, Equatable {
    public let role: L08HostRole
    /// Server club allowance when the status carries one; nil stays "up to 2" copy.
    public let allowance: Int?

    public init(role: L08HostRole, allowance: Int? = nil) {
        self.role = role
        self.allowance = allowance
    }
}

/// The four apply steps. `experience` is the canonical zh value (没有经验 / 1-5场 / 5-20场 / 20场以上);
/// `capabilities` holds the wire keys (canDesignRoute, canDesignTask, canNpc, canMerchantCoop).
public struct L08HostApplication: Sendable, Equatable {
    public var leaderName: String
    public var phone: String
    public var identity: String
    public var coFounders: String
    public var experience: String
    public var maxEventSize: String
    public var avgEventSize: String
    public var capabilities: [String]
    public var hasGuideCert: Bool

    public init(leaderName: String, phone: String, identity: String, coFounders: String, experience: String,
                maxEventSize: String, avgEventSize: String, capabilities: [String], hasGuideCert: Bool) {
        self.leaderName = leaderName
        self.phone = phone
        self.identity = identity
        self.coFounders = coFounders
        self.experience = experience
        self.maxEventSize = maxEventSize
        self.avgEventSize = avgEventSize
        self.capabilities = capabilities
        self.hasGuideCert = hasGuideCert
    }
}

public enum L08HostApplyResult: Sendable, Equatable {
    /// The server accepted the application; `allowance` is the receipt's club allowance when present.
    case accepted(allowance: Int?)
    case signedOut
    /// The server refused it (message from the server when it sent one).
    case rejected(message: String?)
    /// Nothing was sent (validation, stale review, offline before dispatch).
    case notSent(message: String?)
    /// It may or may not have reached the server; the page must not offer a blind resubmit.
    case unknown(message: String?)
}

/// Whether the signed-in account may open the create wizard (`ClubOperationsSnapshot.canCreate`).
public enum L08CreateEligibility: Sendable, Equatable {
    case allowed(ownedCount: Int)
    /// Not a club host yet → 前往申请.
    case notHost
    /// Already owns the maximum number of clubs.
    case limit
    case signedOut
    /// Creation is not available on this build / market (write gate closed).
    case closed
}

public enum L08NameCheck: Sendable, Equatable {
    case available
    case taken(message: String)
    /// The check could not run; the wizard may continue (the server checks again on create).
    case unchecked
}

/// Create wizard values. `clubType` and `prefs` are the canonical zh catalogue values.
public struct L08ClubDraft: Sendable, Equatable {
    public var clubType: String
    public var prefs: [String]
    public var name: String
    public var about: String
    public var city: String
    public var keywords: String
    public var style: String

    public init(clubType: String, prefs: [String], name: String, about: String, city: String, keywords: String, style: String) {
        self.clubType = clubType
        self.prefs = prefs
        self.name = name
        self.about = about
        self.city = city
        self.keywords = keywords
        self.style = style
    }
}

public enum L08CreateResult: Sendable, Equatable {
    case created(clubID: String?)
    /// A resubmission waiting for review (server `status == 0`).
    case pendingReview(clubID: String?)
    case nameTaken(message: String?)
    case signedOut
    case rejected(message: String?)
    case notSent(message: String?)
    case unknown(message: String?)
}

// MARK: enrollment roster

public struct L08EnrollTeamRow: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let date: String
    /// Literal sign-up count, or nil when the server could not prove it (shown as "—").
    public let signups: Int?
    /// Remote cover URL, empty when none.
    public let imageURL: String

    public init(id: String, name: String, date: String, signups: Int?, imageURL: String) {
        self.id = id
        self.name = name
        self.date = date
        self.signups = signups
        self.imageURL = imageURL
    }
}

public struct L08EnrollBoard: Sendable, Equatable {
    public let clubID: String
    public let clubName: String?
    /// False when the viewer has no roster permission (`club:member:list:read`).
    public let permitted: Bool
    public let teams: [L08EnrollTeamRow]

    public init(clubID: String, clubName: String?, permitted: Bool, teams: [L08EnrollTeamRow]) {
        self.clubID = clubID
        self.clubName = clubName
        self.permitted = permitted
        self.teams = teams
    }
}

public struct L08EnrollMoneyRow: Sendable, Equatable, Identifiable {
    public let id: String
    public let label: String?
    public let received: String
    public let refunded: String
    public let net: String
    public let cancelled: Bool

    public init(id: String, label: String?, received: String, refunded: String, net: String, cancelled: Bool) {
        self.id = id
        self.label = label
        self.received = received
        self.refunded = refunded
        self.net = net
        self.cancelled = cancelled
    }
}

public struct L08EnrollRegistrant: Sendable, Equatable, Identifiable {
    public let id: String
    public let nickname: String
    public let avatarURL: String
    public let redeemed: Bool

    public init(id: String, nickname: String, avatarURL: String, redeemed: Bool) {
        self.id = id
        self.nickname = nickname
        self.avatarURL = avatarURL
        self.redeemed = redeemed
    }
}

public struct L08EnrollTicketRow: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let signups: Int
    /// Ticket inventory; nil or 0 shows "n 人".
    public let capacity: Int?
    public let registrants: [L08EnrollRegistrant]

    public init(id: String, name: String, signups: Int, capacity: Int?, registrants: [L08EnrollRegistrant]) {
        self.id = id
        self.name = name
        self.signups = signups
        self.capacity = capacity
        self.registrants = registrants
    }
}

public struct L08EnrollRoster: Sendable, Equatable {
    public let paidCount: Int
    /// Nil when unknown (shown as "—").
    public let refundableCount: Int?
    public let deadline: String?
    public let money: [L08EnrollMoneyRow]
    public let tickets: [L08EnrollTicketRow]

    public init(paidCount: Int, refundableCount: Int?, deadline: String?, money: [L08EnrollMoneyRow], tickets: [L08EnrollTicketRow]) {
        self.paidCount = paidCount
        self.refundableCount = refundableCount
        self.deadline = deadline
        self.money = money
        self.tickets = tickets
    }
}

// MARK: wave 2 — club pages (club-mine, club-detail, club-members)

/// Failure messages the live provider returns inside `CheinLoad.failed` so pages can pick their state.
public enum L08LiveFail {
    public static let signedOut = "l08.signedOut"
    public static let forbidden = "l08.forbidden"
    public static let gone = "l08.gone"
    public static let offline = "l08.offline"
    /// The feature is not open for this build / club (badges approval gate closed).
    public static let unavailable = "l08.unavailable"
}

/// One club as `api/club/detail` / `api/club/home` return it, viewer facts included.
public struct L08LiveClub: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let type: String
    public let city: String
    public let leader: String
    public let intro: String
    public let welcome: String
    /// Remote URLs, empty when none.
    public let logoURL: String
    public let coverURL: String
    public let members: Int
    /// 0 open, 1 needs approval.
    public let joinPolicy: Int
    public let owner: Bool
    /// The viewer can govern without owning it (admin / delegated governance).
    public let admin: Bool
    public let joined: Bool
    /// Server `myJoinStatus`: 0 pending, 2 rejected, nil unknown / none.
    public let joinStatus: Int?
    /// Nil when the server did not say.
    public let pendingRequests: Int?

    public init(id: String, name: String, type: String, city: String, leader: String, intro: String, welcome: String,
                logoURL: String, coverURL: String, members: Int, joinPolicy: Int, owner: Bool, admin: Bool, joined: Bool,
                joinStatus: Int?, pendingRequests: Int?) {
        self.id = id
        self.name = name
        self.type = type
        self.city = city
        self.leader = leader
        self.intro = intro
        self.welcome = welcome
        self.logoURL = logoURL
        self.coverURL = coverURL
        self.members = members
        self.joinPolicy = joinPolicy
        self.owner = owner
        self.admin = admin
        self.joined = joined
        self.joinStatus = joinStatus
        self.pendingRequests = pendingRequests
    }
}

/// `api/club/home`: the viewer's own and joined clubs, and clubs nearby.
public struct L08LiveClubHome: Sendable, Equatable {
    public let owned: [L08LiveClub]
    public let joined: [L08LiveClub]
    public let nearby: [L08LiveClub]

    public init(owned: [L08LiveClub], joined: [L08LiveClub], nearby: [L08LiveClub]) {
        self.owned = owned
        self.joined = joined
        self.nearby = nearby
    }
}

public struct L08LiveMember: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let avatarURL: String
    /// "owner", "admin" or "member".
    public let role: String
    /// 0 when the server did not say.
    public let level: Int
    /// Server wall-clock text, nil for the creator row or when absent.
    public let joinTime: String?

    public init(id: String, name: String, avatarURL: String, role: String, level: Int, joinTime: String?) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
        self.role = role
        self.level = level
        self.joinTime = joinTime
    }
}

/// One 本团贡献榜 row (`api/club/leaderboard`), already ranked and folded the mini-program way (top 3, 「⋯ 中间 N 人」,
/// then the rows around 我). Copy is bilingual; values are as the server wrote them.
public struct L08LiveBoardRow: Sendable, Equatable, Identifiable {
    public let id: String
    /// 0 for the fold row.
    public let memberID: Int
    public let rank: Int
    public let name: String
    public let avatarURL: String
    public let detailZH: String
    public let detailEN: String
    public let pointsZH: String
    public let pointsEN: String
    public let me: Bool
    /// Members folded into the 「⋯ 中间 N 人」 row; nil for a member row.
    public let hidden: Int?

    public init(id: String, memberID: Int, rank: Int, name: String, avatarURL: String, detailZH: String, detailEN: String,
                pointsZH: String, pointsEN: String, me: Bool, hidden: Int?) {
        self.id = id
        self.memberID = memberID
        self.rank = rank
        self.name = name
        self.avatarURL = avatarURL
        self.detailZH = detailZH
        self.detailEN = detailEN
        self.pointsZH = pointsZH
        self.pointsEN = pointsEN
        self.me = me
        self.hidden = hidden
    }
}

public struct L08LiveMembers: Sendable, Equatable {
    public let club: L08LiveClub
    public let members: [L08LiveMember]
    /// The club reports members but the list came back empty (not proof of "no members").
    public let listUnavailable: Bool

    public init(club: L08LiveClub, members: [L08LiveMember], listUnavailable: Bool) {
        self.club = club
        self.members = members
        self.listUnavailable = listUnavailable
    }
}

public struct L08LivePost: Sendable, Equatable, Identifiable {
    public let id: String
    public let author: String
    public let when: String
    public let text: String
    /// First image URL, empty when none.
    public let imageURL: String
    public let likes: Int
    public let liked: Bool
    public let pinned: Bool
    public let edited: Bool
    /// Club notice (公告) rather than an ordinary post.
    public let notice: Bool
    /// Author member id, for block (nil when the server left it out).
    public let authorID: Int?
    /// The viewer reposted this post (`viewerReposted`) and the server's repost count.
    public let reposted: Bool
    public let reposts: Int
    /// The viewer follows the author (`isFollowTheUser`); nil when the read did not say.
    public let followsAuthor: Bool?
    /// The member id a follow is sent for (`memberId`, else the author); nil when unknown.
    public let followMemberID: Int?
    /// The theme the post links to (`sportTopicId`, `sportName`); nil when it links none or the read left it out.
    public let themeID: Int?
    public let themeTitle: String?

    public init(id: String, author: String, when: String, text: String, imageURL: String, likes: Int, liked: Bool,
                pinned: Bool, edited: Bool, notice: Bool, authorID: Int? = nil, reposted: Bool = false, reposts: Int = 0,
                followsAuthor: Bool? = nil, followMemberID: Int? = nil, themeID: Int? = nil, themeTitle: String? = nil) {
        self.id = id
        let title: String = (themeTitle ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let linked: Bool = (themeID ?? 0) > 0 && !title.isEmpty
        self.themeID = linked ? themeID : nil
        self.themeTitle = linked ? title : nil
        self.authorID = authorID
        self.reposted = reposted
        self.reposts = max(0, reposts)
        self.followsAuthor = followsAuthor
        self.followMemberID = followMemberID
        self.author = author
        self.when = when
        self.text = text
        self.imageURL = imageURL
        self.likes = likes
        self.liked = liked
        self.pinned = pinned
        self.edited = edited
        self.notice = notice
    }
}

public struct L08LiveEvent: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let address: String
    public let coverURL: String
    /// Server start text, empty when none.
    public let start: String
    /// "recruiting", "live" or "ended".
    public let status: String
    /// City orienteering (true) or free exploration (false).
    public let orienteering: Bool
    public let signups: Int?
    public let stations: Int?
    public let kilometres: Double?
    /// The event's own zone (IANA), when the server sends one: the event is shown in it. Nil: the phone's zone.
    public let timeZone: String?
    /// The UTC start ("2026-12-20T11:30:00Z"), when sent; it wins over `start` (China time).
    public let startAt: String?
    /// The server sent a day without a time (`ClubActivityRow.dateOnly`): no time is shown, nothing goes to the calendar.
    public let dateOnly: Bool

    public init(id: String, name: String, address: String, coverURL: String, start: String, status: String,
                orienteering: Bool, signups: Int?, stations: Int?, kilometres: Double?,
                timeZone: String? = nil, startAt: String? = nil, dateOnly: Bool = false) {
        self.timeZone = timeZone
        self.startAt = startAt
        self.dateOnly = dateOnly
        self.id = id
        self.name = name
        self.address = address
        self.coverURL = coverURL
        self.start = start
        self.status = status
        self.orienteering = orienteering
        self.signups = signups
        self.stations = stations
        self.kilometres = kilometres
    }
}

public struct L08LiveJoinRequest: Sendable, Equatable, Identifiable {
    /// The applicant's member id.
    public let id: String
    public let name: String
    public let avatarURL: String
    /// "yyyy-MM-dd HH:mm", empty when unknown.
    public let when: String
    public let note: String

    public init(id: String, name: String, avatarURL: String, when: String, note: String) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
        self.when = when
        self.note = note
    }
}

public struct L08LiveJoinBoard: Sendable, Equatable {
    public let clubID: String
    /// The viewer governs this club (owner / admin); false → no-permission state.
    public let canReview: Bool
    public let requests: [L08LiveJoinRequest]

    public init(clubID: String, canReview: Bool, requests: [L08LiveJoinRequest]) {
        self.clubID = clubID
        self.canReview = canReview
        self.requests = requests
    }
}

public enum L08ClubActionKind: String, Sendable, Equatable {
    case join, apply, leave
}

/// Outcome of a club write sent through an existing Core coordinator.
public enum L08WriteResult: Sendable, Equatable {
    case done
    case signedOut
    case rejected(message: String?)
    /// Nothing was sent (validation, stale state, offline before dispatch).
    case notSent(message: String?)
    /// It may or may not have reached the server; never offer a blind resend.
    case unknown(message: String?)
}

// MARK: club-detail post actions (like, repost, follow the author)

/// Which post actions this build and account may send. A closed action is hidden, never a dead control.
public struct L08PostActionsOpen: Sendable, Equatable {
    public let like: Bool
    public let repost: Bool
    public let follow: Bool

    public init(like: Bool, repost: Bool, follow: Bool) {
        self.like = like
        self.repost = repost
        self.follow = follow
    }

    public static let closed = L08PostActionsOpen(like: false, repost: false, follow: false)
}

// MARK: club-detail post management (edit, pin as notice, delete, edit history)

/// Which post management writes and reads this build may send. A closed one is hidden, never a dead control.
public struct L08PostManageOpen: Sendable, Equatable {
    public let edit: Bool
    public let pin: Bool
    public let delete: Bool
    public let history: Bool

    public init(edit: Bool, pin: Bool, delete: Bool, history: Bool) {
        self.edit = edit
        self.pin = pin
        self.delete = delete
        self.history = history
    }

    public static let closed = L08PostManageOpen(edit: false, pin: false, delete: false, history: false)
}

/// One earlier version of a post (`api/club/post/history`).
public struct L08LivePostRevision: Sendable, Equatable, Identifiable {
    public let id: String
    /// The server's version number; nil when it sent none.
    public let version: Int?
    /// Server time text, empty when none.
    public let when: String
    public let text: String
    public let pictures: Int

    public init(id: String, version: Int?, when: String, text: String, pictures: Int) {
        self.id = id
        self.version = version.flatMap { (value: Int) -> Int? in value > 0 ? value : nil }
        self.when = when
        self.text = text
        self.pictures = max(0, pictures)
    }
}

/// Live post management on club-detail. The app registers it next to `L08ClubsData`; previews and tests do not,
/// so the sample page keeps its local edit / pin / delete. Resolve with `CheinData.resolve(L08PostManageData.self)`.
@MainActor
public protocol L08PostManageData: AnyObject {
    func postManage(clubID: String) -> L08PostManageOpen
    /// Saves `text` over the post, keeping its pictures. `.notSent` when the server's text is no longer `base`.
    func editPost(clubID: String, postID: String, base: String, text: String) async -> L08WriteResult
    /// Pins (`true`) or unpins a club notice; `.done` when the server already has that state.
    func setPostPinned(clubID: String, postID: String, pinned: Bool) async -> L08WriteResult
    func deletePost(clubID: String, postID: String) async -> L08WriteResult
    /// The post's earlier versions, newest first as the server sends them. `.empty` = none.
    func postHistory(clubID: String, postID: String) async -> CheinLoad<[L08LivePostRevision]>
}

// MARK: wave 3 — club-roles, club-notify, club-badges

/// One delegated role (`api/club/roles/list` › assignments), names joined from `api/club/members`.
public struct L08LiveRoleAssignment: Sendable, Equatable, Identifiable {
    /// The server assignment id (the revoke anchor stays inside the live provider).
    public let id: String
    public let memberID: String
    /// Nil when the member read could not name them.
    public let memberName: String?
    /// CLUB_CO_OWNER, CLUB_OPERATOR, EVENT_LEAD or EVENT_CHECKIN.
    public let roleCode: String
    /// The server's role name, nil when the role catalogue did not name it.
    public let roleName: String?
    /// "MM-DD" expiry, nil when the role does not expire.
    public let until: String?
    public let phoneVisible: Bool

    public init(id: String, memberID: String, memberName: String?, roleCode: String, roleName: String?, until: String?, phoneVisible: Bool) {
        self.id = id
        self.memberID = memberID
        self.memberName = memberName
        self.roleCode = roleCode
        self.roleName = roleName
        self.until = until
        self.phoneVisible = phoneVisible
    }
}

/// A non-owner member that can receive a role.
public struct L08LiveRoleMember: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public struct L08LiveRoleBoard: Sendable, Equatable {
    public let clubID: String
    /// Set for 场次角色 (event scope): only EVENT_LEAD / EVENT_CHECKIN can be assigned.
    public let activityID: String?
    public let ownerName: String?
    public let assignments: [L08LiveRoleAssignment]
    public let members: [L08LiveRoleMember]
    /// False when the member read failed: names are missing and the picker cannot be offered.
    public let membersKnown: Bool

    public init(clubID: String, activityID: String?, ownerName: String?, assignments: [L08LiveRoleAssignment],
                members: [L08LiveRoleMember], membersKnown: Bool) {
        self.clubID = clubID
        self.activityID = activityID
        self.ownerName = ownerName
        self.assignments = assignments
        self.members = members
        self.membersKnown = membersKnown
    }
}

/// One audience chip (`api/club/event-notification/audience-counts`). Ids: ALL_MEMBERS, ADMINS, REGISTERED, WAITLIST,
/// NO_SHOW, INACTIVE — the prototype's chip order.
public struct L08NotifyAudience: Sendable, Equatable, Identifiable {
    public let id: String
    /// Nil when the server did not send a count (unknown, never 0).
    public let count: Int?

    public init(id: String, count: Int?) {
        self.id = id
        self.count = count
    }
}

public struct L08NotifyBoard: Sendable, Equatable {
    public let clubID: String
    public let activityID: String?
    public let audiences: [L08NotifyAudience]

    public init(clubID: String, activityID: String?, audiences: [L08NotifyAudience]) {
        self.clubID = clubID
        self.activityID = activityID
        self.audiences = audiences
    }
}

public enum L08NotifyPreview: Sendable, Equatable {
    /// The server previewed the audience; `recipients` nil = it did not say how many.
    case ready(recipients: Int?)
    case signedOut
    case failed(message: String?)
    /// An earlier notice for this club and event is not confirmed yet: 查看结果 first.
    case unconfirmed
}

/// 查看结果 after an unconfirmed notice.
public enum L08NotifyCheck: Sendable, Equatable {
    /// This form's notice: the server's first answer to it.
    case sent(L08NotifySendResult)
    /// An earlier notice (another request) was the one sent; this form's text never went out.
    case earlierSent
    /// Still no answer.
    case noResult
}

/// What the broadcast page shows after 查看结果.
enum L08NotifyCheckCopy {
    static let earlierSent = CheinCopy(zh: "上一条通知已发出", en: "Your earlier notice was sent")
    static let noResult = CheinCopy(zh: "暂未收到结果，请稍后再查看", en: "No result yet. Check again later")
    /// The line the page says; nil when the page paints the notice itself.
    static func line(_ check: L08NotifyCheck) -> CheinCopy? {
        switch check {
        case .sent: return nil
        case .earlierSent: return earlierSent
        case .noResult: return noResult
        }
    }
    /// The delivery card shows a campaign only when it is this form's notice.
    static func showsDeliveryCard(_ check: L08NotifyCheck) -> Bool {
        if case .sent = check { return true }
        return false
    }
}

/// `api/club/event-notification/status` (or the send / retry receipt).
public struct L08NotifyCampaign: Sendable, Equatable {
    public let id: String
    public let total: Int
    public let delivered: Int
    public let failed: Int
    public let pending: Int
    /// COMPLETED / PARTIAL_FAILED are final; anything else is still delivering.
    public let finished: Bool

    public init(id: String, total: Int, delivered: Int, failed: Int, pending: Int, finished: Bool) {
        self.id = id
        self.total = total
        self.delivered = delivered
        self.failed = failed
        self.pending = pending
        self.finished = finished
    }
}

public enum L08NotifySendResult: Sendable, Equatable {
    case sent(L08NotifyCampaign)
    /// Accepted, but the receipt did not carry a readable campaign.
    case sentUnread
    case signedOut
    case rejected(message: String?)
    case notSent(message: String?)
    case unknown(message: String?)
}

/// A club badge (`ClubBadgeRecord`). The server sends no award count.
public struct L08LiveBadge: Sendable, Equatable, Identifiable {
    /// The badge code.
    public let id: String
    public let name: String
    public let detail: String

    public init(id: String, name: String, detail: String) {
        self.id = id
        self.name = name
        self.detail = detail
    }
}

public struct L08LiveBadgeBoard: Sendable, Equatable {
    public let clubID: String
    /// The viewer owns the club (only the owner manages badges).
    public let owner: Bool
    /// Create / grant are open (owner, write gate, request journal available, nothing unresolved).
    public let canManage: Bool
    public let badges: [L08LiveBadge]
    /// A refresh failed after an earlier list (shown above the list).
    public let notice: String?
    /// The last create or grant has no confirmed result. `canManage` tells whether it still blocks the next one.
    public let unconfirmed: Bool

    public init(clubID: String, owner: Bool, canManage: Bool, badges: [L08LiveBadge], notice: String?, unconfirmed: Bool = false) {
        self.unconfirmed = unconfirmed
        self.clubID = clubID
        self.owner = owner
        self.canManage = canManage
        self.badges = badges
        self.notice = notice
    }
}

public struct L08LiveBadgeMember: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let avatarURL: String
    public let owner: Bool

    public init(id: String, name: String, avatarURL: String, owner: Bool) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
        self.owner = owner
    }
}

/// Outcome of a badge create / grant through `ClubBadgeManagementFlow` (journalled original request).
public enum L08BadgeWriteResult: Sendable, Equatable {
    /// Server-confirmed; `message` is the receipt's text.
    case done(message: String?)
    case signedOut
    /// Refused or changed (ownership, member or badge); the page must reload before trying again.
    case needsReview(message: String?)
    case notSent(message: String?)
    /// Not confirmed yet; never resend automatically.
    case unknown(message: String?)
}

public extension L08ClubsData {
    func badgesOpen(clubID: String) -> Bool { true }
    func clubConversationID(clubID: String) async -> Int? { nil }
    func checkHostApply(_ application: L08HostApplication) async -> Bool { false }
    func notifyCheckRetry(clubID: String, activityID: String?, campaignID: String) async -> Bool { false }
    func postActions(clubID: String) -> L08PostActionsOpen { .closed }
    func setPostLike(clubID: String, postID: String, liked: Bool) async -> L08WriteResult { .notSent(message: nil) }
    func setPostRepost(clubID: String, postID: String, reposted: Bool) async -> L08WriteResult { .notSent(message: nil) }
    func followPostAuthor(clubID: String, memberID: Int) async -> L08WriteResult { .notSent(message: nil) }
    func notifyCheckSend(clubID: String, activityID: String?, audience: String, title: String, content: String) async -> L08NotifyCheck {
        .noResult
    }
}

/// Live data for the clubs lane. Resolve with `CheinData.resolve(L08ClubsData.self)`.
@MainActor
public protocol L08ClubsData: AnyObject {
    /// A signed-in account is present (guests keep the prototype's signed-out state).
    var isSignedIn: Bool { get }

    // club-apply
    func hostStatus() async -> CheinLoad<L08HostStatus>
    func applyHost(_ application: L08HostApplication) async -> L08HostApplyResult
    /// 查看结果 after an unconfirmed application: true once the status read shows the result. Never sends.
    func checkHostApply(_ application: L08HostApplication) async -> Bool

    // club-create
    func createEligibility() async -> CheinLoad<L08CreateEligibility>
    func checkClubName(_ name: String) async -> L08NameCheck
    func createClub(_ draft: L08ClubDraft) async -> L08CreateResult

    // club-enroll
    /// `clubID` nil → the viewer's first owned club. `.empty` = the viewer owns no club.
    func enrollBoard(clubID: String?) async -> CheinLoad<L08EnrollBoard>
    func enrollRoster(clubID: String, teamID: String) async -> CheinLoad<L08EnrollRoster>

    // club-mine
    /// `.empty` = no own, joined or nearby clubs.
    func clubHome() async -> CheinLoad<L08LiveClubHome>

    // club-detail
    func clubDetail(clubID: String) async -> CheinLoad<L08LiveClub>
    func clubPosts(clubID: String) async -> CheinLoad<[L08LivePost]>
    func clubEvents(clubID: String) async -> CheinLoad<[L08LiveEvent]>
    /// Join / apply / leave through the app's club action coordinator (fresh detail check, then the write).
    func clubAction(clubID: String, kind: L08ClubActionKind, message: String) async -> L08WriteResult

    // club-members
    /// `.failed(L08LiveFail.forbidden)` when the viewer may not see the list.
    func clubMembers(clubID: String) async -> CheinLoad<L08LiveMembers>
    /// 本团贡献榜 · 本周 (`api/club/leaderboard`, MP detail loadLeaderboard). `sort`: 0 综合, 1 里程, 2 完成用时.
    /// `.empty` = nobody on the board this week; `.failed` = not read (never shown as empty).
    func clubBoard(clubID: String, sort: Int) async -> CheinLoad<[L08LiveBoardRow]>
    /// Temporary ban (`api/club/governance/ban`) through the governance coordinator.
    func banMember(clubID: String, memberID: String, days: Int) async -> L08WriteResult
    /// Report a member (`api/club/governance/cases/report`, target MEMBER) with the reporter's written reason.
    func reportMember(clubID: String, memberID: String, reason: String) async -> L08WriteResult
    /// The signed-in member's id, so the viewer's own row never offers 举报.
    var viewerMemberID: String? { get }
    /// Remove a member (`api/club/remove-member`, owner only) through the club management coordinator.
    func removeMember(clubID: String, memberID: String) async -> L08WriteResult

    // club-join-requests
    /// `clubID` nil → the viewer's first owned club. `.empty` = the viewer owns no club.
    func joinRequests(clubID: String?) async -> CheinLoad<L08LiveJoinBoard>
    /// Approve or decline one request (`api/club/join-request/approve|reject`); `reason` only for a decline.
    func reviewJoin(clubID: String, memberID: String, approve: Bool, reason: String?) async -> L08WriteResult

    // club-roles (`api/club/roles/list`, assign / revoke through the governance coordinator)
    /// `clubID` nil → the viewer's first owned club. `.failed(L08LiveFail.forbidden)` without role management.
    func clubRoles(clubID: String?, activityID: String?) async -> CheinLoad<L08LiveRoleBoard>
    /// `phoneVisible` only counts for EVENT_CHECKIN.
    func assignRole(clubID: String, activityID: String?, memberID: String, roleCode: String, phoneVisible: Bool) async -> L08WriteResult
    /// Revokes an assignment from the last `clubRoles` read (its version anchor).
    func revokeRole(clubID: String, activityID: String?, assignmentID: String) async -> L08WriteResult

    // club-notify (audience counts, preview, send, status, retry)
    /// `clubID` nil → the viewer's first owned club. `.failed(L08LiveFail.forbidden)` without `club:notify:send`.
    func notifyBoard(clubID: String?, activityID: String?) async -> CheinLoad<L08NotifyBoard>
    func notifyPreview(clubID: String, activityID: String?, audience: String, title: String, content: String) async -> L08NotifyPreview
    /// Sends exactly the last preview; anything else (changed text / audience, no preview) is `.notSent`.
    func notifySend(clubID: String, activityID: String?, audience: String, title: String, content: String) async -> L08NotifySendResult
    func notifyStatus(clubID: String, activityID: String?, campaignID: String) async -> CheinLoad<L08NotifyCampaign>
    func notifyRetry(clubID: String, activityID: String?, campaignID: String) async -> L08NotifySendResult
    /// 查看结果 after an unconfirmed retry: true once the campaign status was read. Never sends.
    func notifyCheckRetry(clubID: String, activityID: String?, campaignID: String) async -> Bool
    /// 查看结果 after an unconfirmed send: the notice first sent goes out again exactly as it was (same request), and the
    /// server answers with that first notice.
    func notifyCheckSend(clubID: String, activityID: String?, audience: String, title: String, content: String) async -> L08NotifyCheck

    // club-badges (`ClubBadgeManagementFlow` behind the app's badge approval gate + original-request journal)
    /// `.failed(L08LiveFail.unavailable)` when badges are not open for this build / club.
    func clubBadges(clubID: String) async -> CheinLoad<L08LiveBadgeBoard>
    /// Whether club-badges is open for this build and club. False: club-detail shows no 俱乐部勋章 entry (E: a closed
    /// feature has no entry, instead of a page that can only fail).
    func badgesOpen(clubID: String) -> Bool
    /// 进入频道: the club's group conversation (`POST api/club/chat`, get or create, members only), nil on any other
    /// answer. The page then pushes `channel-chat` with it (the same call as the channel tab, #941).
    func clubConversationID(clubID: String) async -> Int?
    func createBadge(clubID: String, name: String, about: String) async -> L08BadgeWriteResult
    /// Fresh owner check + member roster for granting `badgeID`.
    func badgeMembers(clubID: String, badgeID: String) async -> CheinLoad<[L08LiveBadgeMember]>
    /// The page's second confirmation has happened; grants `badgeID` to `memberID` from the last `badgeMembers`.
    func grantBadge(clubID: String, badgeID: String, memberID: String) async -> L08BadgeWriteResult

    // club-detail post actions (`api/club/post/like`, `repost`, `repost/undo`, `api/user/follow/action`)
    /// What the post rows may offer for this club. `.closed` hides the controls (no host, no reviewed write).
    func postActions(clubID: String) -> L08PostActionsOpen
    /// Sets the like to `liked` (an idempotent target, never a blind toggle). `.done` only after the server's answer;
    /// `.done` too when the server already has that state.
    func setPostLike(clubID: String, postID: String, liked: Bool) async -> L08WriteResult
    /// Reposts (`true`) or undoes the viewer's repost (`false`); `.done` when the server already has that state.
    func setPostRepost(clubID: String, postID: String, reposted: Bool) async -> L08WriteResult
    /// Follows a post's author (follow only, as the mini-program's post card).
    func followPostAuthor(clubID: String, memberID: Int) async -> L08WriteResult
}

extension L08Clubs {
    /// Pages of this lane that render natively with live data once the app registers `L08ClubsData`.
    static let livePages: Set<String> = [
        "club-apply", "club-create", "club-enroll", "club-mine", "club-detail", "club-members",
        "club-join-requests", "club-roles", "club-notify", "club-badges"
    ]

    static func ownsPage(_ pageID: String) -> Bool {
        pages.contains { $0.id == pageID }
    }

    /// N2 pages with no mini-program screen: always the native page (live, or its honest unavailable state).
    static let nativeOnlyPages: Set<String> = ["club-event", "club-calendar", "meetup-checkin", "meetup-album"]

    @MainActor static func isLiveNative(_ pageID: String) -> Bool {
        nativeOnlyPages.contains(pageID)
            || (livePages.contains(pageID) && CheinData.resolve(L08ClubsData.self) != nil) || isAdminLiveNative(pageID)
    }
}
