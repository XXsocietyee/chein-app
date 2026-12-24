import CheinRoute
import Foundation

// L15Account: another player's 个人主页 (`user-profile` with a server member id; the app's `member-profile/<id>`).
// The app registers `L15AccountMemberLive` (App/CheinDataL15AccountMemberLive.swift). Follow goes through
// `L15AccountProfileData.setFollow`, report and block through `CheinSafety`, so each write has one owner.

/// Role mark on the head. A player or a merchant shows none.
public enum L15AMemberBadge: String, Sendable, Equatable {
    case club
    case official
}

/// Another player's public profile. A nil value means the server did not send it: the page leaves it out.
public struct L15AMemberProfile: Sendable, Equatable {
    public var id: Int
    public var name: String?
    public var avatarURL: String?
    public var intro: String?
    public var badge: L15AMemberBadge?
    public var city: String?
    public var following: Int?
    public var followers: Int?
    public var likes: Int?
    /// Topics plus activities; nil when either count is missing.
    public var published: Int?
    public var interests: [String]
    public var workPictureURLs: [String]
    /// The server's `isFollow`; nil when it was not sent (the button then reads 关注).
    public var isFollowed: Bool?

    public init(id: Int, name: String?, avatarURL: String?, intro: String?, badge: L15AMemberBadge?, city: String?,
                following: Int?, followers: Int?, likes: Int?, published: Int?, interests: [String],
                workPictureURLs: [String], isFollowed: Bool?) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
        self.intro = intro
        self.badge = badge
        self.city = city
        self.following = following
        self.followers = followers
        self.likes = likes
        self.published = published
        self.interests = interests
        self.workPictureURLs = workPictureURLs
        self.isFollowed = isFollowed
    }
}

/// The outcome of reading another player's profile.
public enum L15AMemberLoad: Sendable, Equatable {
    case loaded(L15AMemberProfile)
    /// The server knows no such player (or no longer shows them).
    case notFound
    /// The server asked for a sign-in.
    case signedOut
    case failed
}

/// The 帖文 read so far, and whether the server has another page.
public struct L15AMemberPosts: Sendable, Equatable {
    public var rows: [L15APost]
    public var hasMore: Bool

    public init(rows: [L15APost], hasMore: Bool) {
        self.rows = rows
        self.hasMore = hasMore
    }
}

/// The outcome of 发消息.
public enum L15AChatStart: Sendable, Equatable {
    /// The server opened (or found) the conversation.
    case opened(conversationID: Int)
    case signedOut
    case failed
}

@MainActor public protocol L15AccountMemberData: AnyObject {
    var isSignedIn: Bool { get }
    /// The signed-in member, nil for a guest.
    var viewerID: Int? { get }
    func memberProfile(id: Int) async -> L15AMemberLoad
    /// First page of the player's posts; `more` appends the next page. A guest gets `.failed(message: "signed-out")`.
    func memberPosts(id: Int, more: Bool) async -> CheinLoad<L15AMemberPosts>
    /// Whether 发消息 can open a conversation from this page.
    func messageOffered(id: Int) -> Bool
    func startChat(id: Int) async -> L15AChatStart
    /// The public link of the player's page, nil when there is none.
    func shareURL(id: Int) -> URL?
}

/// Which profile a `user-profile` route shows, and how a read becomes a page state.
enum L15AMember {
    @MainActor static var data: (any L15AccountMemberData)? { CheinData.resolve((any L15AccountMemberData).self) }

    enum Subject: Equatable {
        /// The signed-in viewer's own profile.
        case own
        /// Another player, by server member id.
        case member(Int)
        /// The link names someone the server cannot know (a sample id or a name): 链接已失效.
        case invalid
    }

    /// Route keys that do not name a person.
    private static let neutralKeys: Set<String> = ["self", "tab", "state"]

    /// `self=1` or no person at all: the own profile. A digits id (canonical, > 0) is that player, or the own profile
    /// when it is the viewer's id. Anything else names nobody the server knows.
    static func subject(params: [String: String], viewerID: Int?) -> Subject {
        if params["self"] == "1" { return .own }
        if let raw = params["id"] {
            guard let id = canonicalID(raw) else { return .invalid }
            if let viewerID, viewerID == id { return .own }
            return .member(id)
        }
        if params.keys.allSatisfy({ neutralKeys.contains($0) }) { return .own }
        return .invalid
    }

    /// Digits only, no sign, no leading zero, above 0.
    static func canonicalID(_ raw: String) -> Int? {
        guard !raw.isEmpty, raw.utf8.allSatisfy({ (48...57).contains($0) }),
              let id = Int(raw), id > 0, String(id) == raw else { return nil }
        return id
    }

    /// The page state for a profile read. A blocked player shows the blocked state whatever the server sent.
    static func phase(_ load: L15AMemberLoad, blocked: Bool) -> String {
        switch load {
        case .loaded: return blocked ? "blocked" : "normal"
        case .notFound: return "not-found"
        case .signedOut: return "signed-out"
        case .failed: return "error"
        }
    }

    /// 关注 / 粉丝 / 获赞 for another player: only the counts the server sent, in the HTML's order.
    static func stats(_ profile: L15AMemberProfile) -> [Stat] {
        var rows: [Stat] = []
        if let value = profile.following { rows.append(Stat(kind: .following, value: value)) }
        if let value = profile.followers { rows.append(Stat(kind: .followers, value: value)) }
        if let value = profile.likes { rows.append(Stat(kind: .likes, value: value)) }
        return rows
    }

    struct Stat: Equatable {
        enum Kind: Equatable {
            case following
            case followers
            case likes
        }

        var kind: Kind
        var value: Int
    }
}
