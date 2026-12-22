import Foundation

// Club loop (be-clubs) wire contracts, from the XXsocietyee/chengyin draft PRs:
// #418 docs/api/club-loop-rsvp.md, #428 club-loop-calendar.md, #426 club-loop-checkin.md,
// #422 club-loop-legend.md, #419 club-loop-pickup.md. Every field the server may leave out is optional;
// nothing is invented on decode.

/// Server switches from `POST /api/config/features`. Missing or not exactly `true` = off.
public enum ClubLoopFeature: String, CaseIterable, Sendable {
    case clubRsvp, clubCalendarFeed, clubMeetupCheckin, localLegend, pickupTeams
}

// MARK: - RSVP, invite landing, photo wall (#418)

public enum ClubRsvpResponse: String, Codable, Sendable, CaseIterable {
    case going = "GOING", interested = "INTERESTED", cant = "CANT"

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self).uppercased()
        guard let value = ClubRsvpResponse(rawValue: raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: raw))
        }
        self = value
    }
}

public struct ClubRsvpCounts: Decodable, Equatable, Sendable {
    public let going: Int
    public let interested: Int
    /// Absent on the anonymous landing page.
    public let cant: Int?
}

public struct ClubRsvpFace: Decodable, Equatable, Sendable {
    public let nickname: String?
    public let avatar: String?
}

public struct ClubEventBrief: Decodable, Equatable, Sendable {
    public let id: Int
    public let title: String?
    public let coverUrl: String?
    public let startAt: String?
    public let endAt: String?
    public let timezone: String?
    public let placeName: String?
    public let address: String?
    public let cancelled: Bool?
    public let ended: Bool?
}

public struct ClubRsvpSummary: Decodable, Equatable, Sendable {
    public let activityId: Int
    public let myResponse: ClubRsvpResponse?
    public let counts: ClubRsvpCounts
    public let faces: [ClubRsvpFace]?
    public let canSeeGuests: Bool?
    public let host: Bool?
    public let checkedIn: Bool?
    public let openForReplies: Bool?
    public let event: ClubEventBrief?
}

public struct ClubRsvpGuest: Decodable, Equatable, Sendable {
    public let rsvpId: Int
    public let guest: Bool?
    public let nickname: String?
    public let avatar: String?
    public let host: Bool?
    public let repliedAt: String?
}

public struct ClubRsvpGuestPage: Decodable, Equatable, Sendable {
    public let response: ClubRsvpResponse?
    public let items: [ClubRsvpGuest]
    public let nextBeforeId: Int?
}

public struct ClubEventShareLink: Decodable, Equatable, Sendable {
    public let activityId: Int
    public let token: String
    public let path: String
    public let createdAt: String?
    public let rewarded: Bool?
}

public struct ClubInviteClub: Decodable, Equatable, Sendable {
    public let id: Int
    public let name: String?
    public let logo: String?
    public let city: String?
}

public struct ClubEventInvite: Decodable, Equatable, Sendable {
    public let token: String
    public let event: ClubEventBrief
    public let club: ClubInviteClub?
    public let host: ClubRsvpFace?
    public let counts: ClubRsvpCounts?
    public let faces: [ClubRsvpFace]?
    public let membersOnly: Bool?
    public let guestReplyAllowed: Bool?
    public let contactTypes: [String]?
}

public struct ClubInviteRsvpResult: Decodable, Equatable, Sendable {
    public let activityId: Int
    public let myResponse: ClubRsvpResponse?
    public let counts: ClubRsvpCounts?
}

public enum ClubGuestContactType: String, Sendable { case phone = "PHONE", email = "EMAIL" }

public struct ClubEventPhoto: Decodable, Equatable, Sendable {
    public let photoId: Int
    public let url: String?
    public let nickname: String?
    public let avatar: String?
    public let mine: Bool?
    public let createdAt: String?
}

public struct ClubEventPhotoPage: Decodable, Equatable, Sendable {
    public let activityId: Int
    public let total: Int?
    public let items: [ClubEventPhoto]
    public let nextBeforeId: Int?
    public let canUpload: Bool?
    public let canModerate: Bool?
}

public struct ClubEventPhotoAdded: Decodable, Equatable, Sendable {
    public let photoId: Int
    public let reviewState: String?
    public let visible: Bool?
}

public struct ClubEventPhotoRemoved: Decodable, Equatable, Sendable {
    public let photoId: Int
    public let state: String?
}

/// `https://<share-host>/e/<token>` → the token. The share host is a deploy setting, so only the path is checked.
public enum ClubEventInviteLink {
    public static func token(from url: URL) -> String? {
        let parts = url.path.split(separator: "/").map(String.init)
        guard parts.count == 2, parts[0] == "e", isToken(parts[1]) else { return nil }
        return parts[1]
    }

    /// 128 random bits in base64url = 22 characters.
    public static func isToken(_ raw: String) -> Bool {
        raw.count == 22 && raw.unicodeScalars.allSatisfy { ($0.isASCII && CharacterSet.alphanumerics.contains($0)) || $0 == "-" || $0 == "_" }
    }

    public static func url(shareHost: URL, path: String) -> URL? {
        guard shareHost.scheme == "https", path.hasPrefix("/e/") else { return nil }
        return URL(string: shareHost.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + path)
    }
}

// MARK: - Calendar feed and list (#428)

public struct ClubCalendarFeedState: Decodable, Equatable, Sendable {
    public let clubId: Int?
    public let scope: String?
    public let subscribed: Bool
    public let createdAt: String?
    public let lastFetchedAt: String?
    /// Subscribe only: true when this call issued a token (shown once).
    public let issued: Bool?
    public let token: String?
    public let path: String?
}

public struct ClubCalendarFeedRevoke: Decodable, Equatable, Sendable {
    public let clubId: Int?
    public let revoked: Bool
    public let subscribed: Bool?
}

public enum ClubCalendarRange: String, Sendable { case upcoming = "UPCOMING", past = "PAST" }

public struct ClubCalendarItem: Decodable, Equatable, Sendable {
    public let activityId: Int
    public let title: String?
    public let clubId: Int?
    public let clubName: String?
    public let startAt: String?
    public let endAt: String?
    public let timezone: String?
    public let placeName: String?
    public let myResponse: ClubRsvpResponse?
    public let cancelled: Bool?
    /// PAST only.
    public let photoCount: Int?
}

public struct ClubCalendarEvents: Decodable, Equatable, Sendable {
    public let clubId: Int?
    public let range: String?
    public let truncated: Bool?
    public let items: [ClubCalendarItem]
}

/// The two subscription URLs for a feed path: `webcal://` (Apple, Outlook) and `https://` (Google "From URL").
/// Built from the app's own API base (keeping any path prefix the base has), so cn and us use the same rule.
public struct ClubCalendarSubscriptionURLs: Equatable, Sendable {
    public let webcal: URL
    public let https: URL

    public static func make(apiBase: URL, path: String) -> ClubCalendarSubscriptionURLs? {
        guard apiBase.scheme == "https", let host = apiBase.host, !host.isEmpty,
              path.hasPrefix("/api/club/calendar/feed/"), path.hasSuffix(".ics"),
              !path.contains(".."), !path.contains("?"), !path.contains("#") else { return nil }
        let authority = apiBase.port.map { "\(host):\($0)" } ?? host
        let prefix = apiBase.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let full = prefix.isEmpty ? path : "/" + prefix + path
        guard let webcal = URL(string: "webcal://\(authority)\(full)"),
              let https = URL(string: "https://\(authority)\(full)") else { return nil }
        return ClubCalendarSubscriptionURLs(webcal: webcal, https: https)
    }
}

// MARK: - Meetup check-in, stamps, medals (#426)

public enum ClubCheckinCoordSystem: String, Sendable { case wgs84 = "WGS84", gcj02 = "GCJ02" }

public struct ClubMedalLevel: Decodable, Equatable, Sendable {
    public let code: String
    public let name: String?
    public let tier: String?
    public let threshold: Int?
    public let unlocked: Bool?
}

public struct ClubMedalProgress: Decodable, Equatable, Sendable {
    public let count: Int
    public let unit: String?
    public let levels: [ClubMedalLevel]?
    public let currentCode: String?
    public let nextCode: String?
    public let remainingToNext: Int?
    public let minCheckinsPerEvent: Int?
}

public struct ClubCheckinStamp: Decodable, Equatable, Sendable {
    public let activityId: Int?
    public let title: String?
    public let titleEn: String?
    public let eventName: String?
    public let clubId: Int?
    public let clubName: String?
    public let city: String?
    public let method: String?
    public let checkedInAt: String?
    public let checkedInAtMs: Int64?
    public let eventStartAt: String?
}

public struct ClubCheckinResult: Decodable, Equatable, Sendable {
    public let activityId: Int
    public let checkedIn: Bool
    public let alreadyCheckedIn: Bool?
    /// `SELF_GPS`, `GROUP_CODE`, or nil for an old `/arrive` row.
    public let method: String?
    public let distanceM: Int?
    public let radiusM: Int?
    public let checkedInAt: String?
    public let checkedInAtMs: Int64?
    public let stamp: ClubCheckinStamp?
    public let inPerson: ClubMedalProgress?
    public let newlyUnlocked: [String]?
}

public struct ClubCheckinGroupCode: Decodable, Equatable, Sendable {
    public let code: String
    public let expiresAt: String?
    public let expiresAtMs: Int64?
}

public struct ClubCheckinCounts: Decodable, Equatable, Sendable {
    public let checkedIn: Int
    public let registered: Int?
    public let notYet: Int?
    public let checkedInExcludingLeader: Int?
    public let countsTowardLeaderMedal: Bool?
}

public struct ClubCheckinRosterRow: Decodable, Equatable, Sendable {
    public let memberId: Int?
    public let nickname: String?
    public let avatar: String?
    public let method: String?
    public let checkedInAt: String?
    public let checkedInAtMs: Int64?
}

public struct ClubCheckinLeaderView: Decodable, Equatable, Sendable {
    public let activityId: Int
    public let eventName: String?
    public let isLeader: Bool?
    public let opensAt: String?
    public let closesAt: String?
    /// Only when `issueCode` was true; the plain code is returned this once.
    public let groupCode: ClubCheckinGroupCode?
    public let counts: ClubCheckinCounts?
    public let roster: [ClubCheckinRosterRow]?
    public let leaderMedal: ClubMedalProgress?
    public let newlyUnlocked: [String]?
}

public struct ClubMedalsMine: Decodable, Equatable, Sendable {
    public let inPerson: ClubMedalProgress?
    public let leader: ClubMedalProgress?
    public let newlyUnlocked: [String]?
    public let stamps: [ClubCheckinStamp]?
}

/// Extra facts a refused check-in carries in `data` (`CHECKIN_TOO_EARLY` → opensAt, `CHECKIN_TOO_FAR` → distance).
public struct ClubCheckinRefusalFacts: Equatable, Sendable {
    public let opensAt: String?
    public let opensAtMs: Int64?
    public let distanceM: Int?
    public let radiusM: Int?

    public init(opensAt: String? = nil, opensAtMs: Int64? = nil, distanceM: Int? = nil, radiusM: Int? = nil) {
        self.opensAt = opensAt; self.opensAtMs = opensAtMs; self.distanceM = distanceM; self.radiusM = radiusM
    }
}

public enum ClubCheckinPolicy {
    public static let radiusM = 200
    /// The server refuses a fix less accurate than this (`CHECKIN_LOCATION_INACCURATE`).
    public static let maxAccuracyM = 200.0

    /// Accuracy sent as whole metres, rounded up so the server never sees a better fix than the device had.
    public static func reportedAccuracy(_ meters: Double) -> Int? {
        guard meters.isFinite, meters >= 0 else { return nil }
        return Int(meters.rounded(.up))
    }

    /// Group codes accept any case, spaces and `-`.
    public static func normalizedGroupCode(_ raw: String) -> String? {
        let code = raw.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        guard code.count == 6, code.unicodeScalars.allSatisfy({ CharacterSet.alphanumerics.contains($0) && $0.isASCII }) else { return nil }
        return code
    }
}

// MARK: - Local Legend (#422)

public enum LocalLegendPlaceType: String, Sendable { case station = "STATION", merchant = "MERCHANT" }

public struct LocalLegendEntry: Decodable, Equatable, Sendable {
    public let rank: Int
    public let memberId: Int?
    public let nickname: String?
    public let avatar: String?
    public let visitDays: Int
    public let lastVisitDay: String?
    public let me: Bool?
}

public struct LocalLegendMe: Decodable, Equatable, Sendable {
    public let visitDays: Int
    public let rank: Int?
    public let isLegend: Bool?
    public let optedOut: Bool?
    /// Nil while opted out.
    public let visitsToBecomeLegend: Int?
}

public struct LocalLegendWeeks: Decodable, Equatable, Sendable {
    /// 13 numbers, index 0 is the oldest week.
    public let me: [Int]
    public let rival: [Int]?
    /// `LEGEND` or `SECOND`.
    public let rivalRole: String?
}

public struct LocalLegendPerk: Decodable, Equatable, Sendable {
    public let text: String
    public let monthlyLimit: Int?
    public let merchantName: String?
    public let eligible: Bool?
}

public struct LocalLegendPlace: Decodable, Equatable, Sendable {
    public let placeType: String
    public let placeId: Int
    public let name: String?
    public let coverImg: String?
    public let windowDays: Int?
    public let timezone: String?
    public let today: String?
    /// `LEGEND`, `YOU_ARE_LEGEND` or `NO_LEGEND`.
    public let state: String
    public let dataDays: Int?
    public let newPlace: Bool?
    public let computedForDate: String?
    public let computedAt: Int64?
    public let legend: LocalLegendEntry?
    public let board: [LocalLegendEntry]
    public let visitorCount: Int?
    public let me: LocalLegendMe?
    public let weeks: LocalLegendWeeks?
    public let perk: LocalLegendPerk?
    public let canManagePerk: Bool?
}

public struct LocalLegendRow: Decodable, Equatable, Sendable {
    public let placeType: String
    public let placeId: Int
    public let windowDays: Int?
    public let legendNickname: String?
    public let legendVisitDays: Int
    public let myVisitDays: Int
    public let isLegend: Bool?
    public let optedOut: Bool?
}

public struct LocalLegendOptState: Decodable, Equatable, Sendable {
    public let optedOut: Bool
    public let countedFrom: String?
    public let timezone: String?
}

public struct LocalLegendPerkSaved: Decodable, Equatable, Sendable {
    public let placeType: String
    public let placeId: Int
    public let text: String
    public let monthlyLimit: Int?
}

public struct LocalLegendPerkRemoved: Decodable, Equatable, Sendable {
    public let removed: Bool
}

public enum LocalLegendPerkRule {
    public static let monthlyLimitRange = 1...10
    public static let textLength = 1...40

    public static func trimmedText(_ raw: String) -> String? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return textLength.contains(text.count) ? text : nil
    }
}

// MARK: - Pick-up teams (#419)

public enum PickupTeamRule {
    /// Pick-up teams hold 2–4 people.
    public static let memberRange = 2...4
    public static let titleMaxLength = 60
}

public struct PickupActivity: Decodable, Equatable, Sendable {
    public let activityId: Int
    public let name: String?
    /// Epoch milliseconds (UTC).
    public let startAt: Int64?
    public let endAt: Int64?
    public let dissolveAt: Int64?
    public let timezone: String?
    public let recruitOpen: Bool
}

public struct PickupViewer: Decodable, Equatable, Sendable {
    public let hasTicket: Bool
    public let verified: Bool
    public let myTeamId: Int?
    public let myTeamIsPickup: Bool?
    public let canCreate: Bool?
}

public struct PickupMember: Decodable, Equatable, Sendable {
    public let nickname: String?
    public let avatar: String?
    public let verified: Bool?
    public let leader: Bool?
}

public struct PickupTeam: Decodable, Equatable, Sendable {
    public let teamId: Int
    public let title: String?
    public let maxMembers: Int
    public let joinedCount: Int
    public let seatsLeft: Int?
    public let full: Bool?
    public let mine: Bool?
    public let leader: PickupMember?
    public let members: [PickupMember]?
    public let canJoin: Bool?
    public let joinBlockers: [String]?
}

public struct PickupTeamList: Decodable, Equatable, Sendable {
    public let activity: PickupActivity
    public let viewer: PickupViewer
    public let teams: [PickupTeam]
    public let maxMembersLimit: Int?
}

public struct PickupTeamCreated: Decodable, Equatable, Sendable {
    public let teamId: Int
    public let maxMembers: Int?
    public let joinedCount: Int?
    /// Only to the creator.
    public let inviteCode: String?
}

public struct PickupTeamJoined: Decodable, Equatable, Sendable {
    public let teamId: Int
    public let joinedCount: Int?
    public let maxMembers: Int?
    public let alreadyJoined: Bool?
    public let requestId: String?
}

/// `requestId` for a join: ≤ 64 characters of letters, digits, `_` and `-`.
public enum PickupRequestID {
    public static func make() -> String { UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased() }

    public static func isValid(_ raw: String) -> Bool {
        !raw.isEmpty && raw.count <= 64 && raw.unicodeScalars.allSatisfy {
            ($0.isASCII && CharacterSet.alphanumerics.contains($0)) || $0 == "_" || $0 == "-"
        }
    }
}
