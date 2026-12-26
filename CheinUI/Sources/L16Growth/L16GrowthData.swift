import Foundation
import CheinRoute

// Live data for the L16Growth pages (badges, growth, leaderboard, video-bounty, report-list, report-detail,
// complaint, appeal, invite, character). The app registers `L16GrowthLive` (App/CheinDataL16GrowthLive.swift); previews,
// CheinHost and tests resolve nothing and keep the prototype sample data.
//
// Value types carry plain strings and raw keys only (no CheinCopy, no Core types); the pages map them to copy.

/// Write outcome for submit / cancel / appeal.
public enum L16LiveWrite: Sendable, Equatable {
    case done
    /// The server or the form refused it; `message` is already player-facing (may be empty → page copy).
    case rejected(message: String)
    /// Sent, but the result is not known (network loss after send). The page must not say it failed.
    case pending(message: String)
    case signedOut
    /// The route is not available for this account / build.
    case unavailable
}

// MARK: growth + leaderboard

public struct L16LiveBadge: Sendable, Equatable {
    public let code: String
    public let name: String
    public let nameEn: String?
    public let iconURL: String?
    /// `yyyy.MM.dd` (China wall-clock as supplied) or nil while locked.
    public let earnedAt: String?
    public let about: String?
    public let condition: String?
    /// Group title as supplied by the server (identity category, or "medal" for activity medals).
    public let group: String
    public init(code: String, name: String, nameEn: String?, iconURL: String?, earnedAt: String?,
                about: String?, condition: String?, group: String) {
        self.code = code; self.name = name; self.nameEn = nameEn; self.iconURL = iconURL; self.earnedAt = earnedAt
        self.about = about; self.condition = condition; self.group = group
    }
}

public struct L16LiveBadgeWall: Sendable, Equatable {
    public let badges: [L16LiveBadge]
    /// Medal read failed while identity badges loaded (page `partial` state).
    public let partial: Bool
    public init(badges: [L16LiveBadge], partial: Bool) { self.badges = badges; self.partial = partial }
}

public struct L16LiveGrowth: Sendable, Equatable {
    public let nickname: String?
    public let avatarURL: String?
    public let level: Int?
    public let experience: Int?
    public let points: Int?
    public let badgeCount: Int?
    public let completedTopics: Int?
    public let mileageKm: Double?
    public let streakDays: Int?
    /// Own rank on the total points board, nil when the rank read failed.
    public let pointsRank: Int?
    public let badges: [L16LiveBadge]
    public init(nickname: String?, avatarURL: String?, level: Int?, experience: Int?, points: Int?, badgeCount: Int?,
                completedTopics: Int?, mileageKm: Double?, streakDays: Int?, pointsRank: Int?, badges: [L16LiveBadge]) {
        self.nickname = nickname; self.avatarURL = avatarURL; self.level = level; self.experience = experience
        self.points = points; self.badgeCount = badgeCount; self.completedTopics = completedTopics
        self.mileageKm = mileageKm; self.streakDays = streakDays; self.pointsRank = pointsRank; self.badges = badges
    }
}

public struct L16LiveBoardRow: Sendable, Equatable {
    public let rank: Int
    public let name: String
    public let avatarURL: String?
    public let points: Int
    /// The player's member id (digits) when the server sends one; only then does the row open the profile.
    public let memberID: String?
    public init(rank: Int, name: String, avatarURL: String?, points: Int, memberID: String? = nil) {
        self.rank = rank; self.name = name; self.avatarURL = avatarURL; self.points = points; self.memberID = memberID
    }
}

public struct L16LiveBoard: Sendable, Equatable {
    public let rows: [L16LiveBoardRow]
    public let myRank: Int?
    public let myPoints: Int?
    /// The player's own member id as the board sends it: the list then marks that row instead of adding a second one.
    public let myMemberID: String?
    public init(rows: [L16LiveBoardRow], myRank: Int?, myPoints: Int?, myMemberID: String? = nil) {
        self.rows = rows; self.myRank = myRank; self.myPoints = myPoints; self.myMemberID = myMemberID
    }
}

// MARK: invite

public enum L16LiveInviteReward: Sendable, Equatable {
    /// Points already formatted (e.g. "120").
    case earned(points: String)
    case pendingFirstPurchase
    case notSynced
}

public struct L16LiveInvitee: Sendable, Equatable {
    public let id: String
    public let name: String?
    public let avatarURL: String?
    /// `yyyy-MM-dd HH:mm:ss` as supplied, or nil.
    public let joinedAt: String?
    public let reward: L16LiveInviteReward
    public init(id: String, name: String?, avatarURL: String?, joinedAt: String?, reward: L16LiveInviteReward) {
        self.id = id; self.name = name; self.avatarURL = avatarURL; self.joinedAt = joinedAt; self.reward = reward
    }
}

public struct L16LiveInvitePage: Sendable, Equatable {
    public let invitees: [L16LiveInvitee]
    public let total: Int?
    public let hasMore: Bool
    /// False while the reward ledger could not be fully read (page `pending-sync`).
    public let rewardsReady: Bool
    /// People and points of the whole reward ledger, not only of the invitees read so far; nil while it is not ready.
    public let paidCount: Int?
    public let paidPoints: String?
    public init(invitees: [L16LiveInvitee], total: Int?, hasMore: Bool, rewardsReady: Bool,
                paidCount: Int? = nil, paidPoints: String? = nil) {
        self.invitees = invitees; self.total = total; self.hasMore = hasMore; self.rewardsReady = rewardsReady
        self.paidCount = paidCount; self.paidPoints = paidPoints
    }
}

// MARK: character

public struct L16LiveCharacterAttribute: Sendable, Equatable {
    public let key: String
    public let label: String
    public let value: Int
    public let min: Int
    public let max: Int
    /// "stars", "bar" or "number"; another word is drawn as a bar.
    public let kind: String
    /// Kept across the runs of its theme; else it starts again with every run.
    public let kept: Bool
    /// The word of the level the value has reached (the theme's own); nil when the theme names none.
    public let level: String?
    public init(key: String, label: String, value: Int, min: Int, max: Int, kind: String, kept: Bool, level: String? = nil) {
        self.key = key; self.label = label; self.value = value; self.min = min; self.max = max
        self.kind = kind; self.kept = kept; self.level = level
    }
}

/// Momentum (without a label) or one clock of the run.
public struct L16LiveCharacterMeter: Sendable, Equatable {
    public let label: String?
    public let value: Int
    public let total: Int
    public init(label: String?, value: Int, total: Int) { self.label = label; self.value = value; self.total = total }
}

public struct L16LiveCharacterTrait: Sendable, Equatable {
    public let label: String
    public let about: String?
    /// 本局特质 (only this run); else 侧面.
    public let run: Bool
    public init(label: String, about: String?, run: Bool) { self.label = label; self.about = about; self.run = run }
}

/// The player's role card of one theme (`api/play/character`).
public struct L16LiveCharacter: Sendable, Equatable {
    /// The theme's name; nil when it could not be read (the page then leaves the line away).
    public let topicName: String?
    /// False: the theme's starting card, none was made for this player yet.
    public let created: Bool
    public let running: Bool
    public let attributes: [L16LiveCharacterAttribute]
    public let momentum: L16LiveCharacterMeter?
    public let clocks: [L16LiveCharacterMeter]
    public let traits: [L16LiveCharacterTrait]
    public init(topicName: String?, created: Bool, running: Bool, attributes: [L16LiveCharacterAttribute],
                momentum: L16LiveCharacterMeter?, clocks: [L16LiveCharacterMeter], traits: [L16LiveCharacterTrait]) {
        self.topicName = topicName; self.created = created; self.running = running; self.attributes = attributes
        self.momentum = momentum; self.clocks = clocks; self.traits = traits
    }
}

// MARK: reports

public struct L16LiveReportEvent: Sendable, Equatable {
    /// Server stage after this event (SUBMITTED / TRIAGED / INVESTIGATING / RESOLVED / CLOSED / APPEALED) or nil (an
    /// update without a new stage).
    public let stageKey: String?
    public let note: String?
    public let time: String?
    public init(stageKey: String?, note: String?, time: String?) { self.stageKey = stageKey; self.note = note; self.time = time }
}

public struct L16LiveReport: Sendable, Equatable {
    public let id: String
    /// MEMBER / MERCHANT / CLUB / ACTIVITY / CONTENT / COMMENT / SAFETY_RATING / UNKNOWN
    public let targetKey: String
    /// Server reason label (taxonomy) or nil.
    public let reason: String?
    /// SUBMITTED / TRIAGED / INVESTIGATING / RESOLVED / CLOSED / APPEALED / UNKNOWN
    public let stageKey: String
    public let created: String?
    public let eta: String?
    public let decided: Bool
    public let decision: String?
    public let description: String?
    public let timeline: [L16LiveReportEvent]
    /// The server's stage allows an appeal of the decision, and this session can send one.
    public let appealable: Bool
    /// An appeal was sent and its answer never came: only the same one may go out again.
    public let appealUnconfirmed: Bool
    public init(id: String, targetKey: String, reason: String?, stageKey: String, created: String?, eta: String?,
                decided: Bool, decision: String?, description: String?, timeline: [L16LiveReportEvent],
                appealable: Bool = false, appealUnconfirmed: Bool = false) {
        self.appealable = appealable; self.appealUnconfirmed = appealUnconfirmed
        self.id = id; self.targetKey = targetKey; self.reason = reason; self.stageKey = stageKey; self.created = created
        self.eta = eta; self.decided = decided; self.decision = decision; self.description = description; self.timeline = timeline
    }
}

// MARK: appeals

public struct L16LiveAppeal: Sendable, Equatable {
    public let id: String
    /// "appeal" or "dispute"
    public let kindKey: String
    public let node: Int?
    /// "open", "accepted" or "rejected"
    public let statusKey: String
    public let topicName: String?
    public let created: String?
    public let sessionID: String?
    public init(id: String, kindKey: String, node: Int?, statusKey: String, topicName: String?, created: String?, sessionID: String?) {
        self.id = id; self.kindKey = kindKey; self.node = node; self.statusKey = statusKey
        self.topicName = topicName; self.created = created; self.sessionID = sessionID
    }
}

public struct L16LiveAppeals: Sendable, Equatable {
    public let items: [L16LiveAppeal]
    /// nil when the reputation read is unavailable.
    public let restricted: Bool?
    public init(items: [L16LiveAppeal], restricted: Bool?) { self.items = items; self.restricted = restricted }
}

// MARK: complaint

public struct L16LiveComplaintTopic: Sendable, Equatable {
    public let id: String
    public let name: String
    public init(id: String, name: String) { self.id = id; self.name = name }
}

public struct L16LiveComplaint: Sendable, Equatable {
    public let id: String
    public let topic: String?
    public let status: String?
    public let reason: String?
    public let note: String?
    public init(id: String, topic: String?, status: String?, reason: String?, note: String?) {
        self.id = id; self.topic = topic; self.status = status; self.reason = reason; self.note = note
    }
}

// MARK: video bounty

public struct L16LiveBounty: Sendable, Equatable {
    public let id: String
    /// Brand name (TikTok / Instagram Reels / YouTube) or empty.
    public let platform: String
    /// SUBMITTED / UNDER_REVIEW / APPROVED / REJECTED / REVOKED / APPEALING / CANCELLED / UNKNOWN
    public let statusKey: String
    public let url: String
    public let windowEnd: String?
    public let note: String?
    public let canAppeal: Bool
    public let canCancel: Bool
    public init(id: String, platform: String, statusKey: String, url: String, windowEnd: String?, note: String?,
                canAppeal: Bool, canCancel: Bool) {
        self.id = id; self.platform = platform; self.statusKey = statusKey; self.url = url; self.windowEnd = windowEnd
        self.note = note; self.canAppeal = canAppeal; self.canCancel = canCancel
    }
}

/// Reads return `CheinLoad`; `.failed(message:)` uses the sentinel messages "signed-out" and "no-permission" for
/// those page states, anything else is the error state (message is player-facing or empty).
public struct L16LiveAccrual: Sendable, Equatable {
    public let id: String
    /// Formatted payable amount ("¥12.30"); nil renders an em dash, never 0. Record only, never withdrawable.
    public let amount: String?
    public let views: Int?
    public let groupViews: Int?
    public init(id: String, amount: String?, views: Int?, groupViews: Int?) {
        self.id = id; self.amount = amount; self.views = views; self.groupViews = groupViews
    }
}

/// One server campaign (`/api/video-bounty/campaign` list). The topic id only comes from the ops link.
public struct L16LiveBountyCampaign: Sendable, Equatable {
    public let key: String
    public let title: String?
    public let about: String?
    public let windowDays: Int?
    public init(key: String, title: String?, about: String?, windowDays: Int?) {
        self.key = key; self.title = title; self.about = about; self.windowDays = windowDays
    }
}

public struct L16LiveBounties: Sendable, Equatable {
    /// nil when that half failed to read.
    public let submissions: [L16LiveBounty]?
    public let accruals: [L16LiveAccrual]?
    /// Active campaigns as the server lists them; nil when that read failed.
    public let campaigns: [L16LiveBountyCampaign]?
    public init(submissions: [L16LiveBounty]?, accruals: [L16LiveAccrual]?, campaigns: [L16LiveBountyCampaign]? = nil) {
        self.submissions = submissions; self.accruals = accruals; self.campaigns = campaigns
    }
}

@MainActor public protocol L16GrowthData: AnyObject {
    /// False → pages show their prototype `signed-out` state and the deferred sign-in.
    var isSignedIn: Bool { get }

    func growth() async -> CheinLoad<L16LiveGrowth>
    /// `total`: all-time board (else weekly). `experience`: growth (EXP) board (else points).
    func leaderboard(total: Bool, experience: Bool) async -> CheinLoad<L16LiveBoard>
    func badgeWall() async -> CheinLoad<L16LiveBadgeWall>
    func invites(page: Int) async -> CheinLoad<L16LiveInvitePage>
    /// The role card of one theme. Besides "signed-out", "no-permission" and "not-open" a failure can name the page's
    /// other states: "missing-param", "session-changed", "unavailable", "upgrade".
    func character(topicID: String) async -> CheinLoad<L16LiveCharacter>
    func reports() async -> CheinLoad<[L16LiveReport]>
    func report(id: String) async -> CheinLoad<L16LiveReport>
    /// Appeals the decision of one report. `.pending`: the answer never came; the next call for this report sends the
    /// same appeal (its key and its words) again, never a second one.
    func appealReport(id: String, reason: String) async -> L16LiveWrite
    func appeals() async -> CheinLoad<L16LiveAppeals>
    func complaintTopics() async -> CheinLoad<[L16LiveComplaintTopic]>
    func complaintHistory() async -> CheinLoad<[L16LiveComplaint]>
    /// `kind`: "service" / "fees" / "safety" / "advertising" / "other" or nil (optional complaint type).
    func submitComplaint(topicID: String, kind: String?, reason: String, contact: String) async -> L16LiveWrite
    func bounties() async -> CheinLoad<L16LiveBounties>
    func cancelBounty(id: String) async -> L16LiveWrite
    /// Submit through the app's video-bounty service. `platform`: "tiktok" / "reels" / "youtube".
    /// `campaignKey` and `topicID` come from the ops link (page param); the page never invents them.
    func submitBounty(campaignKey: String, topicID: String, platform: String, url: String, group: String) async -> L16LiveWrite
    /// Appeal a refused entry with the player's note (required, at most 140 characters).
    func appealBounty(id: String, note: String) async -> L16LiveWrite
    /// QA-164: the signed-in player's public invite link (MP myinvite shares `/pages/index/index?inviter=<userId>`);
    /// nil while signed out or without a share base, which hides the share button of 邀请记录.
    var inviteLink: String? { get }
    /// True for a player of the US market (the app's `UserMarketMemory.legalDocumentMarket`, as for the legal
    /// documents): the complaint's contact field asks for an e-mail address instead of 手机号/微信.
    var contactIsEmail: Bool { get }
    /// False when this account cannot read its reports (`report-list` would only say 暂未开放): no button leads there.
    var reportHistoryOpen: Bool { get }
    /// 受理编号 of the report against this member that the server has just accepted; nil when its answer named none.
    func reportCase(memberID: Int) -> String?
    /// 积分余额 of the signed-in player; nil when it could not be read.
    func pointsBalance() async -> Int?
}

extension L16GrowthData {
    public var inviteLink: String? { nil }
    public var contactIsEmail: Bool { false }
    public var reportHistoryOpen: Bool { true }
    public func reportCase(memberID: Int) -> String? { nil }
    public func pointsBalance() async -> Int? { nil }
}

@MainActor enum L16Live {
    #if DEBUG
    /// `<page>@live` in CheinHost only (`L16LiveSample.install`); nil in the app, which registers its own provider.
    static var scripted: (any L16GrowthData)?
    static var scriptedSafety: (any CheinSafetyData)?
    #endif

    static var data: (any L16GrowthData)? {
        #if DEBUG
        if let scripted, CheinData.samplesAllowed { return scripted }
        #endif
        return CheinData.resolve((any L16GrowthData).self)
    }

    /// The report write: the app's `CheinSafety.data`, or the scripted one of `report@live`.
    static var safety: (any CheinSafetyData)? {
        #if DEBUG
        if let scriptedSafety, CheinData.samplesAllowed { return scriptedSafety }
        #endif
        return CheinSafety.data
    }
}
