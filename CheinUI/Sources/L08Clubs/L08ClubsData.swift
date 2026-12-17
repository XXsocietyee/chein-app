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

/// Live data for the clubs lane. Resolve with `CheinData.resolve(L08ClubsData.self)`.
@MainActor
public protocol L08ClubsData: AnyObject {
    /// A signed-in account is present (guests keep the prototype's signed-out state).
    var isSignedIn: Bool { get }

    // club-apply
    func hostStatus() async -> CheinLoad<L08HostStatus>
    func applyHost(_ application: L08HostApplication) async -> L08HostApplyResult

    // club-create
    func createEligibility() async -> CheinLoad<L08CreateEligibility>
    func checkClubName(_ name: String) async -> L08NameCheck
    func createClub(_ draft: L08ClubDraft) async -> L08CreateResult

    // club-enroll
    /// `clubID` nil → the viewer's first owned club. `.empty` = the viewer owns no club.
    func enrollBoard(clubID: String?) async -> CheinLoad<L08EnrollBoard>
    func enrollRoster(clubID: String, teamID: String) async -> CheinLoad<L08EnrollRoster>
}

extension L08Clubs {
    /// Pages of this lane that render natively with live data once the app registers `L08ClubsData`.
    static let livePages: Set<String> = ["club-apply", "club-create", "club-enroll"]

    static func ownsPage(_ pageID: String) -> Bool {
        pages.contains { $0.id == pageID }
    }

    @MainActor static func isLiveNative(_ pageID: String) -> Bool {
        livePages.contains(pageID) && CheinData.resolve(L08ClubsData.self) != nil
    }
}
