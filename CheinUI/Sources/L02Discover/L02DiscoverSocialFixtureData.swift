#if DEBUG
import Foundation
import SwiftUI
import CheinRoute
import CheinDesign

/// F11 fixture world: square · my-likes · notifications · notify-settings · scan-entry.
/// Square posts and saved items come from `handoff/fixtures/fixture-social-1224.json`, the inbox from
/// `handoff/fixtures/fixture-notifications-1224.json`. Either document may be nil (that part reads `.empty`).
/// Writes succeed locally and change only this provider's memory. Debug only.
@MainActor
public final class L02DiscoverSocialFixtureData: L02DiscoverSocialData {
    public var isSignedIn: Bool { true }

    private(set) var squarePosts: [L02LiveSquarePost]
    private(set) var savedPosts: [L02LiveSavedPost]
    private(set) var savedTopics: [L02LiveSavedTopic]
    private(set) var noticeRows: [L02LiveNotice]
    /// Params (conversation / row keys) muted in the fixture or by 免打扰 this launch.
    private(set) var mutedParams: Set<String>
    private let viewerID: Int
    private let viewerName: String

    public init(social: CheinFixtureNode?, notifications: CheinFixtureNode?) {
        let now = Date()
        let me = social?["viewer"]?.int("id") ?? 0
        viewerID = me
        viewerName = social?["viewer"]?.str("name") ?? ""

        squarePosts = (social?.list("posts") ?? []).compactMap { row in
            let id = row.int("id")
            // Posts the viewer cannot read (state closed / missing …) stay out of the square.
            guard id > 0, row.str("state").isEmpty else { return nil }
            let comments: [L02LiveSquareComment] = row.list("commentList").map { c in
                let author = c.int("authorID")
                return L02LiveSquareComment(id: c.str("id"), author: c.str("authorName"),
                                            when: L02DiscoverSocialFixtureData.stamp(c, key: "when", now: now), text: c.str("body"),
                                            likes: c.int("likes"), liked: c.bool("liked"),
                                            mine: me > 0 && author == me, removed: c.bool("removed"),
                                            authorID: author > 0 ? author : nil)
            }
            let author = row.int("authorID")
            let failed = row.bool("commentsFailed")
            return L02LiveSquarePost(id: String(id), author: row.str("authorName"), when: L02DiscoverSocialFixtureData.stamp(row, key: "when", now: now),
                                     text: row.str("body"), imageURLs: row.strings("images"), likes: row.int("likes"),
                                     liked: row.bool("liked"), commentTotal: row.optInt("commentCount") ?? comments.count,
                                     mine: me > 0 && author == me, comments: failed ? [] : comments,
                                     commentsFailed: failed, authorID: author > 0 ? author : nil)
        }

        let saved = social?["saved"]
        savedPosts = (saved?.list("posts") ?? []).map { row in
            L02LiveSavedPost(id: row.str("id"), author: row.str("author"), when: L02DiscoverSocialFixtureData.stamp(row, key: "when", now: now),
                             text: row.str("text"), likes: row.int("likes"), comments: row.int("comments"),
                             imageURL: row.optStr("imageURL"))
        }
        savedTopics = (saved?.list("topics") ?? []).map { row in
            L02LiveSavedTopic(id: row.str("id"), name: row.str("name"), detail: row.str("detail"), imageURL: row.optStr("imageURL"))
        }

        let rows: [CheinFixtureNode] = (notifications?.list("notices") ?? []) + (notifications?.list("roleNotices") ?? [])
        noticeRows = rows.map { row in
            let body = row.copy("body")
            let when = row.copy("when")
            return L02LiveNotice(id: row.str("id"), kind: min(3, max(1, row.int("kind", 3))), unread: row.bool("unread"),
                                 symbol: row.str("symbol", "bell"), title: row.copy("title").zh, body: body.zh,
                                 when: when.zh, page: row.str("page"), param: row.str("param"),
                                 whenEN: when.en, bodyEN: body.en)
        }
        mutedParams = Set(rows.filter { $0.bool("muted") }.map { $0.str("param") })
    }

    // MARK: square

    public func squarePost(id: String?) async -> CheinLoad<L02LiveSquarePost> {
        if let raw = id, let value = Int(raw), value > 0 {
            guard let post = squarePosts.first(where: { $0.id == String(value) }) else {
                return .failed(message: CheinFixtureCopy.refused.zh)
            }
            return .loaded(post)
        }
        guard let first = squarePosts.first else { return .empty }
        return .loaded(first)
    }

    public func squareLike(postID: String, on: Bool) async -> L02LiveWrite {
        guard let index = squarePosts.firstIndex(where: { $0.id == postID }) else { return .failed(message: "") }
        let p = squarePosts[index]
        guard p.liked != on else { return .done }
        squarePosts[index] = L02LiveSquarePost(id: p.id, author: p.author, when: p.when, text: p.text, imageURLs: p.imageURLs,
                                               likes: max(0, p.likes + (on ? 1 : -1)), liked: on, commentTotal: p.commentTotal,
                                               mine: p.mine, comments: p.comments, commentsFailed: p.commentsFailed,
                                               authorID: p.authorID)
        return .done
    }

    public func squareComment(postID: String, text: String) async -> L02LiveWrite {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty, let index = squarePosts.firstIndex(where: { $0.id == postID }) else { return .failed(message: "") }
        let p = squarePosts[index]
        let comment = L02LiveSquareComment(id: "fx-\(p.comments.count + 1)-\(p.id)", author: viewerName, when: CheinPostTime.label(Self.format(Date())).zh,
                                           text: body, likes: 0, liked: false, mine: true, removed: false,
                                           authorID: viewerID > 0 ? viewerID : nil)
        squarePosts[index] = L02LiveSquarePost(id: p.id, author: p.author, when: p.when, text: p.text, imageURLs: p.imageURLs,
                                               likes: p.likes, liked: p.liked, commentTotal: p.commentTotal + 1,
                                               mine: p.mine, comments: p.comments + [comment], commentsFailed: p.commentsFailed,
                                               authorID: p.authorID)
        return .done
    }

    // MARK: my-likes

    public func saved() async -> CheinLoad<L02LiveSaved> {
        if savedPosts.isEmpty && savedTopics.isEmpty { return .empty }
        return .loaded(L02LiveSaved(posts: savedPosts, topics: savedTopics))
    }

    public func unsave(kind: String, id: String) async -> L02LiveWrite {
        switch kind {
        case "post":
            guard savedPosts.contains(where: { $0.id == id }) else { return .failed(message: "") }
            savedPosts.removeAll { $0.id == id }
        case "topic":
            guard savedTopics.contains(where: { $0.id == id }) else { return .failed(message: "") }
            savedTopics.removeAll { $0.id == id }
        default:
            return .failed(message: "")
        }
        return .done
    }

    // MARK: notifications

    public func notices() async -> CheinLoad<[L02LiveNotice]> {
        noticeRows.isEmpty ? .empty : .loaded(noticeRows)
    }

    public func noticeRead(param: String) async -> L02LiveWrite {
        guard !param.isEmpty, noticeRows.contains(where: { $0.param == param }) else { return .failed(message: "") }
        noticeRows = noticeRows.map { n in
            guard n.param == param, n.unread else { return n }
            return L02LiveNotice(id: n.id, kind: n.kind, unread: false, symbol: n.symbol, title: n.title, body: n.body,
                                 when: n.when, page: n.page, param: n.param, whenEN: n.whenEN, bodyEN: n.bodyEN)
        }
        return .done
    }

    public func noticeMute(param: String) async -> L02LiveWrite {
        guard !param.isEmpty, noticeRows.contains(where: { $0.param == param }) else { return .failed(message: "") }
        mutedParams.insert(param)
        return .done
    }

    public func noticeHide(param: String) async -> L02LiveWrite {
        guard !param.isEmpty, noticeRows.contains(where: { $0.param == param }) else { return .failed(message: "") }
        noticeRows.removeAll { $0.param == param }
        return .done
    }

    // MARK: notify-settings

    public func pushStatus() async -> L02LivePushStatus { .allowed }
    public func requestPush() async -> L02LivePushStatus { .allowed }

    // MARK: scan-entry

    /// The fixture knows no codes: every payload is the page's "unknown code" state.
    public func scan(_ payload: String) -> L02LiveScan { .invalid }

    public func scanner(onCode: @escaping (String) -> Void) -> AnyView { AnyView(EmptyView()) }

    // MARK: time

    /// The square pages print `when` as given, so the fixture hands them the system's own label (45分钟前, 12月10日).
    private static func stamp(_ row: CheinFixtureNode, key: String, now: Date) -> String {
        let raw: String
        if let minutes = row.optInt("minutesAgo") {
            raw = format(now.addingTimeInterval(-Double(minutes) * 60))
        } else {
            raw = row.str(key)
        }
        let label = CheinPostTime.label(raw, now: now).zh
        return label.isEmpty ? raw : label
    }

    private static func format(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: date)
    }
}
#endif
