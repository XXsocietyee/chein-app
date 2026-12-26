import Foundation
import SwiftUI
import CheinRoute
import CheinDesign

// Live data for the L06 pages that used to bridge to old app screens: im-list, post-detail, post-compose.
// The app registers `L06MessagesData` (App/CheinDataL06MessagesLive.swift). When nothing is registered
// (previews, CheinHost, tests) the pages keep their prototype sample data.

/// One conversation row from the session's messaging reader.
public struct L06LiveConversation: Sendable, Identifiable {
    public let id: Int
    public let kind: L06LiveConversationKind
    /// Counterparty nickname; empty when the server did not send one.
    public let title: String
    public let peerID: Int?
    /// Last activity, nil when the server sent no time or an unreadable one.
    public let lastAt: Date?
    public let unread: Int
    public let muted: Bool
    /// A first message from someone the player has no relationship with (owner decision #33 / #46: one text-only
    /// request until accepted). Listed under 消息请求, not in the inbox.
    public let isRequest: Bool
    /// The row's second line (the last message), decided by the app's one rule; nil = the row has no second line.
    public let line: L06LiveLine?

    public init(id: Int, kind: L06LiveConversationKind, title: String, peerID: Int?, lastAt: Date?, unread: Int, muted: Bool, isRequest: Bool = false,
                line: L06LiveLine? = nil) {
        self.id = id
        self.kind = kind
        self.title = title
        self.peerID = peerID
        self.lastAt = lastAt
        self.unread = unread
        self.muted = muted
        self.isRequest = isRequest
        self.line = line
    }
}

/// The last message of a chat as one line, for the block list on this device (`CheinBlocked`) and a language.
/// The app hands the rule in (Core `MessagingConversationLine`); pages only call it, so a block changes the row
/// on the next draw without a new request. nil means no second line: never a kind of chat or a made-up text.
public struct L06LiveLine: Sendable {
    private let resolve: @Sendable (_ blocked: Set<Int>, _ zh: Bool) -> String?

    public init(_ resolve: @escaping @Sendable (_ blocked: Set<Int>, _ zh: Bool) -> String?) {
        self.resolve = resolve
    }

    /// Both languages, or nil when the rule gives no line.
    public func copy(blocked: Set<Int>) -> CheinCopy? {
        guard let zh = resolve(blocked, true), let en = resolve(blocked, false) else { return nil }
        return CheinCopy(zh: zh, en: en)
    }
}

public enum L06LiveConversationKind: Sendable {
    case direct
    case system
    case merchant
    case group
    case other
}

/// A team invitation carried by a chat message (zz-invite-1219d.js `type: 'invite'`, owner 12-19f: the invitation
/// is a card in the chat that opens as a sheet, never a page). The live chat maps a message whose payload is a team
/// invitation onto this and draws `L06TeamInviteMessage`; fields the server did not send stay nil and their lines hide.
/// Pictures are bundled asset paths (`CheinPicture`); nil draws the initial-letter disc.
public struct L06TeamInvite: Sendable, Equatable, Identifiable {
    public enum Status: Sendable, Equatable {
        case pending, joined, declined, expired, full, ticketRequired
    }

    public let id: String
    public let teamID: Int?
    public let teamName: String
    public var inviterName: String?
    public var inviterPicture: String?
    public var message: String?
    public var topicName: String?
    /// 场次, e.g. 12月20日 周六 19:30.
    public var sessionText: String?
    /// The stamp's date line, e.g. 12·20 19:30.
    public var dateBadge: String?
    public var chapterText: String?
    public var joined: Int?
    public var capacity: Int?
    public var memberPictures: [String]
    public var clubName: String?
    public var clubLogo: String?
    public var cover: String?
    /// The topic's seal glyph stamped on the cover (夜).
    public var seal: String?
    public var expiresText: String?
    public var sentText: String?
    public var status: Status

    public init(id: String, teamID: Int?, teamName: String, inviterName: String? = nil, inviterPicture: String? = nil,
                message: String? = nil, topicName: String? = nil, sessionText: String? = nil, dateBadge: String? = nil,
                chapterText: String? = nil, joined: Int? = nil, capacity: Int? = nil, memberPictures: [String] = [],
                clubName: String? = nil, clubLogo: String? = nil, cover: String? = nil, seal: String? = nil,
                expiresText: String? = nil, sentText: String? = nil, status: Status = .pending) {
        self.id = id
        self.teamID = teamID
        self.teamName = teamName
        self.inviterName = inviterName
        self.inviterPicture = inviterPicture
        self.message = message
        self.topicName = topicName
        self.sessionText = sessionText
        self.dateBadge = dateBadge
        self.chapterText = chapterText
        self.joined = joined
        self.capacity = capacity
        self.memberPictures = memberPictures
        self.clubName = clubName
        self.clubLogo = clubLogo
        self.cover = cover
        self.seal = seal
        self.expiresText = expiresText
        self.sentText = sentText
        self.status = status
    }
}

/// A Square post read for post-detail. Counts are nil when the server did not send a usable number.
public struct L06LivePost: Sendable {
    public let id: Int
    public let authorID: Int
    public let authorName: String
    public let verified: Bool
    public let topic: String
    public let body: String
    /// Server publish time as sent; the page formats it (`CheinPostTime`).
    public let when: String
    public let likes: Int?
    public let comments: Int?
    public let reposts: Int?
    public let liked: Bool
    public let mine: Bool
    public let canComment: Bool
    /// The post is published and its comment policy is not OFF (`SquarePost.lifecycle`, `commentPolicy`): what the old
    /// screen's writer checks before a reply to a comment is sent.
    public let commentsOpen: Bool
    /// The post's photos as the server sent them (`SquarePost.images`); only absolute https ones are kept.
    public let photos: [String]

    public init(id: Int, authorID: Int, authorName: String, verified: Bool, topic: String, body: String, when: String,
                likes: Int?, comments: Int?, reposts: Int?, liked: Bool, mine: Bool, canComment: Bool, commentsOpen: Bool = true,
                photos: [String] = []) {
        self.id = id
        self.authorID = authorID
        self.authorName = authorName
        self.verified = verified
        self.topic = topic
        self.body = body
        self.when = when
        self.likes = likes
        self.comments = comments
        self.reposts = reposts
        self.liked = liked
        self.mine = mine
        self.canComment = canComment
        self.commentsOpen = commentsOpen
        self.photos = photos.compactMap { L06PostPhoto.remoteURL($0)?.absoluteString }
    }
}

public struct L06LiveComment: Sendable, Identifiable {
    public let id: Int
    public let authorID: Int
    public let authorName: String
    public let body: String
    public let when: String
    public let likes: Int?
    public let liked: Bool
    /// `SquareComment.parentID` / `rootID`: set on an answer to a comment, nil on a comment on the post.
    public let parentID: Int?
    public let rootID: Int?
    /// Published and `VISIBLE` (`lifecycle`, `approvalState`). The author's own comment in review is read but not visible:
    /// it offers no like and no reply.
    public let visible: Bool
    /// The signed-in reader wrote it (`memberId == viewer`); a guest has none of their own.
    public let mine: Bool
    /// The reader's own, and the old screen would offer 删除 for it on this post (a versioned community comment its
    /// deletion writer allows, or an old-square comment).
    public let deletable: Bool

    public init(id: Int, authorID: Int, authorName: String, body: String, when: String, likes: Int?, liked: Bool,
                parentID: Int? = nil, rootID: Int? = nil, visible: Bool = true, mine: Bool = false, deletable: Bool = false) {
        self.id = id
        self.authorID = authorID
        self.authorName = authorName
        self.body = body
        self.when = when
        self.likes = likes
        self.liked = liked
        self.parentID = parentID
        self.rootID = rootID
        self.visible = visible
        self.mine = mine
        self.deletable = mine && deletable
    }
}

/// Post plus its first page of comments. `commentsFailed` keeps the post on screen when only the comments read failed.
public struct L06LivePostDetail: Sendable {
    public let post: L06LivePost
    public let comments: [L06LiveComment]
    public let commentsFailed: Bool

    public init(post: L06LivePost, comments: [L06LiveComment], commentsFailed: Bool) {
        self.post = post
        self.comments = comments
        self.commentsFailed = commentsFailed
    }
}

/// Why a post read did not load, so post-detail can pick gone / missing / closed / error.
public enum L06LivePostFailure: Sendable {
    case missing
    case closed
    case signInRequired
    case network
}

public enum L06LivePostRead: Sendable {
    case loaded(L06LivePostDetail)
    case failed(L06LivePostFailure)
}

/// The compose sheet's visibility picker (公开 / 仅关注者 / 仅俱乐部成员 / 仅自己可见). `followers` = FOLLOWERS, the people who follow me.
public enum L06PostComposeVisibility: Sendable {
    case everyone
    case followers
    case clubMembers
    case onlyMe
}

/// The community guideline the player must accept before a community post goes out.
public struct L06PostComposeGuideline: Sendable {
    public let id: Int
    public let text: String

    public init(id: Int, text: String) {
        self.id = id
        self.text = text
    }
}

public enum L06PostComposePrepared: Sendable {
    /// Ready to confirm. When `guideline` is non-nil the player must accept it first.
    case ready(guideline: L06PostComposeGuideline?)
    case signedOut
    /// Publishing is not issued for this viewer (no live service or grant).
    case unavailable
    /// The draft does not pass the workspace's own validation (length, audience…).
    case invalid
    case failed(message: String)
}

public enum L06PostComposeResult: Sendable {
    case published
    case underReview
    case signedOut
    case unavailable
    /// The post or guideline changed between review and confirm.
    case stale
    /// The publish was sent and no answer came back: the post may be out. Never shown as failed, and no 重试
    /// (a new attempt is a new post with a new request id).
    case unconfirmed
    case failed(message: String)
}

/// One library picture ready for `uploadOSS` (`image/jpeg` or `image/png`).
public struct L06PostComposeImage: Sendable {
    public let data: Data
    public let mimeType: String

    public init(data: Data, mimeType: String) {
        self.data = data
        self.mimeType = mimeType
    }
}

@MainActor
public protocol L06MessagesData: AnyObject {
    /// False for a guest; pages that need sign-in show their prototype signed-out state.
    var isSignedIn: Bool { get }
    /// The signed-in account, for what the phone keeps per account (the post draft); nil for a guest.
    var accountID: Int? { get }
    /// The signed-in player's nickname for the composer header; nil when unknown (no sample name stands in).
    var viewerName: String? { get }

    /// im-list: the player's conversations, newest first is not required (the page sorts).
    func conversations() async -> CheinLoad<[L06LiveConversation]>

    /// post-detail: one Square post and its first page of comments.
    func postDetail(id: Int, community: Bool) async -> L06LivePostRead

    /// post-compose (edit): the current body of the player's own post.
    func editablePost(id: Int) async -> CheinLoad<String>

    /// post-compose: validate and prepare a publish (reads the current guideline). No write yet.
    func preparePost(body: String, visibility: L06PostComposeVisibility, editingPostID: Int?, images: [L06PostComposeImage]) async -> L06PostComposePrepared
    /// V17: the same, reporting each picture as its upload starts (`started` of `total`, 1-based).
    func preparePost(body: String, visibility: L06PostComposeVisibility, editingPostID: Int?, images: [L06PostComposeImage],
                     progress: @escaping @MainActor (_ started: Int, _ total: Int) -> Void) async -> L06PostComposePrepared

    /// post-compose: publish the prepared draft. `acceptGuideline` is the player's explicit acceptance.
    func confirmPost(acceptGuideline: Bool) async -> L06PostComposeResult

    /// post-compose: drop a prepared review the player backed out of.
    func cancelPost()

    /// post-compose: 仅关注者 and 仅自己可见 can be sent now (the community grant is on). Off, 发布 would only answer
    /// 暂时无法发帖, so the 谁可以看 sheet does not offer them.
    var allowsLimitedAudience: Bool { get }
}

extension L06MessagesData {
    public var accountID: Int? { nil }
    public var allowsLimitedAudience: Bool { true }

    public func preparePost(body: String, visibility: L06PostComposeVisibility, editingPostID: Int?, images: [L06PostComposeImage],
                            progress: @escaping @MainActor (_ started: Int, _ total: Int) -> Void) async -> L06PostComposePrepared {
        await preparePost(body: body, visibility: visibility, editingPostID: editingPostID, images: images)
    }
}

@MainActor
enum L06Live {
    static var data: (any L06MessagesData)? {
        #if DEBUG
        if let sample { return sample }
        #endif
        return CheinData.resolve((any L06MessagesData).self)
    }

    #if DEBUG
    /// The scripted answers of a CheinHost `@live` picture state (`L06LiveSample`); set by the screen that shows one.
    nonisolated(unsafe) static var sample: (any L06MessagesData)?
    #endif
}
