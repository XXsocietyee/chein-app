import SwiftUI
import CheinRoute
import CheinDesign
import CheinAssets

// Live data for the L02Discover part-b pages: square · my-likes · notifications · notify-settings · scan-entry.
// Part a (home-feed, topic-list, activity-list, search…) owns its own protocol, so the two parts never edit the
// same file. The app registers `L02DiscoverSocialLive` (App/CheinDataL02DiscoverSocialLive.swift); when nothing is
// registered (previews, CheinHost, tests) every page keeps its prototype sample data.

/// One square post with its first page of comments.
public struct L02LiveSquarePost: Sendable {
    public let id: String
    public let author: String
    public let when: String
    public let text: String
    public let imageURLs: [String]
    public let likes: Int
    public let liked: Bool
    public let commentTotal: Int
    public let mine: Bool
    public let comments: [L02LiveSquareComment]
    /// The post loaded but its comments did not.
    public let commentsFailed: Bool
    /// Author member id, for report and block (nil when the server left it out).
    public let authorID: Int?

    public init(id: String, author: String, when: String, text: String, imageURLs: [String], likes: Int, liked: Bool,
                commentTotal: Int, mine: Bool, comments: [L02LiveSquareComment], commentsFailed: Bool, authorID: Int? = nil) {
        self.id = id
        self.authorID = authorID
        self.author = author
        self.when = when
        self.text = text
        self.imageURLs = imageURLs
        self.likes = likes
        self.liked = liked
        self.commentTotal = commentTotal
        self.mine = mine
        self.comments = comments
        self.commentsFailed = commentsFailed
    }
}

public struct L02LiveSquareComment: Sendable {
    public let id: String
    public let author: String
    public let when: String
    public let text: String
    public let likes: Int
    public let liked: Bool
    public let mine: Bool
    public let removed: Bool
    public let authorID: Int?

    public init(id: String, author: String, when: String, text: String, likes: Int, liked: Bool, mine: Bool, removed: Bool,
                authorID: Int? = nil) {
        self.id = id
        self.authorID = authorID
        self.author = author
        self.when = when
        self.text = text
        self.likes = likes
        self.liked = liked
        self.mine = mine
        self.removed = removed
    }
}

public struct L02LiveSavedPost: Sendable {
    public let id: String
    public let author: String
    public let when: String
    public let text: String
    public let likes: Int
    public let comments: Int
    public let imageURL: String?
    /// The author's own picture (nil: the server sent none; the card draws the name's first letter).
    public let authorAvatar: String?
    /// A legacy creativesquare post; `post-detail` then reads it with `params["generation"] = "legacy"`.
    public let legacy: Bool

    public init(id: String, author: String, when: String, text: String, likes: Int, comments: Int, imageURL: String?,
                authorAvatar: String? = nil, legacy: Bool = false) {
        self.id = id
        self.author = author
        self.when = when
        self.text = text
        self.likes = likes
        self.comments = comments
        self.imageURL = imageURL
        self.authorAvatar = authorAvatar
        self.legacy = legacy
    }
}

public struct L02LiveSavedTopic: Sendable {
    public let id: String
    public let name: String
    public let detail: String
    public let imageURL: String?

    public init(id: String, name: String, detail: String, imageURL: String?) {
        self.id = id
        self.name = name
        self.detail = detail
        self.imageURL = imageURL
    }
}

/// 我的收藏: saved posts and saved themes. Strongholds have no saved-list reader in the app yet.
public struct L02LiveSaved: Sendable {
    public let posts: [L02LiveSavedPost]
    public let topics: [L02LiveSavedTopic]
    /// The read stopped at its page size: more saved posts / themes may exist, so the page never says 已加载全部.
    public let postsHaveMore: Bool
    public let topicsHaveMore: Bool

    public init(posts: [L02LiveSavedPost], topics: [L02LiveSavedTopic], postsHaveMore: Bool = false, topicsHaveMore: Bool = false) {
        self.posts = posts
        self.topics = topics
        self.postsHaveMore = postsHaveMore
        self.topicsHaveMore = topicsHaveMore
    }
}

/// One inbox row. `kind` follows the page tabs: 1 互动 · 2 活动 · 3 系统.
public struct L02LiveNotice: Sendable {
    public let id: String
    public let kind: Int
    public let unread: Bool
    public let symbol: String
    public let title: String
    public let body: String
    public let when: String
    /// English time line; nil uses `when`.
    public let whenEN: String?
    /// English preview line; nil uses `body`.
    public let bodyEN: String?
    /// English title; nil uses `title`.
    public let titleEN: String?
    public let page: String
    public let param: String

    public init(id: String, kind: Int, unread: Bool, symbol: String, title: String, body: String, when: String, page: String, param: String,
                whenEN: String? = nil, bodyEN: String? = nil, titleEN: String? = nil) {
        self.titleEN = titleEN
        self.id = id
        self.kind = kind
        self.unread = unread
        self.symbol = symbol
        self.title = title
        self.body = body
        self.when = when
        self.whenEN = whenEN
        self.bodyEN = bodyEN
        self.page = page
        self.param = param
    }
}

public enum L02LivePushStatus: Sendable, Equatable {
    case notDetermined
    case allowed
    case denied
}

public enum L02LiveWrite: Sendable, Equatable {
    case done
    case signInRequired
    case failed(message: String)
    /// Sent, but the result is not known; the page must not claim success.
    case unknown
}

/// What a scanned or typed code opens.
public enum L02LiveScan {
    /// A native page by id, with its server id in `params["id"]`.
    case open(page: String, params: [String: String])
    /// An app landing for a 城瘾 code with no native page (team invite, shop, door, badge, city node, mini-program page, or a code that no longer opens).
    case landing(AnyView)
    case invalid
}

@MainActor public protocol L02DiscoverSocialData: AnyObject {
    var isSignedIn: Bool { get }

    /// `id` is a server post id; nil or a non-numeric id reads the newest post of the square feed.
    func squarePost(id: String?) async -> CheinLoad<L02LiveSquarePost>
    func squareLike(postID: String, on: Bool) async -> L02LiveWrite
    func squareComment(postID: String, text: String) async -> L02LiveWrite

    func saved() async -> CheinLoad<L02LiveSaved>
    /// `kind` is "post" or "topic".
    func unsave(kind: String, id: String) async -> L02LiveWrite

    func notices() async -> CheinLoad<[L02LiveNotice]>
    /// Inbox row writes (`param` is the row's `param`, a conversation id), through the same IM coordinators the
    /// old inbox used: 标已读, 免打扰 and 删除 (hide). Never claims success without the server's receipt.
    func noticeRead(param: String) async -> L02LiveWrite
    func noticeMute(param: String) async -> L02LiveWrite
    func noticeHide(param: String) async -> L02LiveWrite

    func pushStatus() async -> L02LivePushStatus
    /// Asks iOS when the player has not chosen yet; otherwise opens the app's notification settings.
    func requestPush() async -> L02LivePushStatus

    func scan(_ payload: String) -> L02LiveScan
    /// The camera scanner; calls `onCode` with the raw payload.
    func scanner(onCode: @escaping (String) -> Void) -> AnyView
}

enum L02SocialLive {
    @MainActor static var data: L02DiscoverSocialData? { CheinData.resolve(L02DiscoverSocialData.self) }
}

