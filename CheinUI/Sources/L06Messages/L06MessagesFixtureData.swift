#if DEBUG
import Foundation
import SwiftUI
import CheinRoute
import CheinDesign

/// F11 fixture world: im-list, post-detail and post-compose from `handoff/fixtures/fixture-social-1224.json`.
/// Never touches the network; writes change only this provider's memory. Debug only.
///
/// Shape: `viewer {id, name}`, `conversations` (+ the role block's `roleConversations`), `posts` (each with
/// `commentList`), `guideline`, `publishResult` (`published` | `underReview`). Times: `minutesAgo` wins over
/// `lastAt` / `when`.
@MainActor
public final class L06MessagesFixtureData: L06MessagesData {
    public let viewerID: Int
    public let viewerName: String?
    public var isSignedIn: Bool { true }

    private(set) var conversationList: [L06LiveConversation]
    private(set) var posts: [FixturePost]
    private let guideline: L06PostComposeGuideline?
    private let underReview: Bool
    private var prepared: (body: String, editingPostID: Int?)?

    struct FixturePost {
        var post: L06LivePost
        var comments: [L06LiveComment]
        var commentsFailed: Bool
        var failure: L06LivePostFailure?
    }

    public init(_ doc: CheinFixtureNode) {
        let now = Date()
        let viewer = doc["viewer"] ?? .null
        let me = viewer.int("id")
        viewerID = me
        let name = viewer.str("name").trimmingCharacters(in: .whitespacesAndNewlines)
        viewerName = name.isEmpty ? nil : name

        conversationList = (doc.list("conversations") + doc.list("roleConversations")).compactMap { row in
            let id = row.int("id")
            guard id > 0 else { return nil }
            // `line` / `lineEN`: the second line as the app's rule gives it; absent = a row without a line.
            let zh = row.str("line"), en = row.str("lineEN")
            let line: L06LiveLine? = zh.isEmpty ? nil : L06LiveLine { _, chinese in chinese || en.isEmpty ? zh : en }
            return L06LiveConversation(id: id, kind: L06MessagesFixtureData.kind(row.str("kind")), title: row.str("title"),
                                       peerID: row.optInt("peerID"), lastAt: L06MessagesFixtureData.date(row, key: "lastAt", now: now),
                                       unread: max(0, row.int("unread")), muted: row.bool("muted"),
                                       isRequest: row.bool("request"), line: line)
        }

        posts = doc.list("posts").compactMap { row in
            let id = row.int("id")
            guard id > 0 else { return nil }
            let comments: [L06LiveComment] = row.list("commentList").compactMap { c in
                // Like the live reader: removed or empty comments are not listed.
                guard !c.bool("removed"), !c.str("body").isEmpty else { return nil }
                return L06LiveComment(id: c.int("id"), authorID: c.int("authorID"), authorName: c.str("authorName"),
                                      body: c.str("body"), when: L06MessagesFixtureData.stamp(c, key: "when", now: now),
                                      likes: c.optInt("likes"), liked: c.bool("liked"))
            }
            let commentCount: Int? = row["commentCount"] != nil ? row.optInt("commentCount") : comments.count
            let authorID = row.int("authorID")
            let post = L06LivePost(id: id, authorID: authorID, authorName: row.str("authorName"),
                                   verified: row.bool("verified"), topic: row.str("topic"), body: row.str("body"),
                                   when: L06MessagesFixtureData.stamp(row, key: "when", now: now), likes: row.optInt("likes"),
                                   comments: commentCount, reposts: row.optInt("reposts"), liked: row.bool("liked"),
                                   mine: me > 0 && authorID == me, canComment: row.bool("canComment", true))
            return FixturePost(post: post, comments: comments, commentsFailed: row.bool("commentsFailed"),
                               failure: L06MessagesFixtureData.failure(row.str("state")))
        }

        if let g = doc["guideline"], !g.str("text").isEmpty {
            guideline = L06PostComposeGuideline(id: g.int("id", 1), text: g.str("text"))
        } else {
            guideline = nil
        }
        underReview = doc.str("publishResult") == "underReview"
    }

    // MARK: im-list

    public func conversations() async -> CheinLoad<[L06LiveConversation]> {
        conversationList.isEmpty ? .empty : .loaded(conversationList)
    }

    // MARK: post-detail

    public func postDetail(id: Int, community: Bool) async -> L06LivePostRead {
        guard let item = posts.first(where: { $0.post.id == id }) else { return .failed(.missing) }
        if let failure = item.failure { return .failed(failure) }
        return .loaded(L06LivePostDetail(post: item.post, comments: item.commentsFailed ? [] : item.comments,
                                         commentsFailed: item.commentsFailed))
    }

    // MARK: post-compose

    public func editablePost(id: Int) async -> CheinLoad<String> {
        guard let item = posts.first(where: { $0.post.id == id }), item.post.mine else {
            return .failed(message: CheinFixtureCopy.refused.zh)
        }
        return .loaded(item.post.body)
    }

    public func preparePost(body: String, visibility: L06PostComposeVisibility, editingPostID: Int?,
                            images: [L06PostComposeImage]) async -> L06PostComposePrepared {
        let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || !images.isEmpty else { return .invalid }
        if let editingPostID, !posts.contains(where: { $0.post.id == editingPostID && $0.post.mine }) { return .invalid }
        prepared = (text, editingPostID)
        return .ready(guideline: guideline)
    }

    public func confirmPost(acceptGuideline: Bool) async -> L06PostComposeResult {
        guard let draft = prepared else { return .stale }
        if guideline != nil, !acceptGuideline { return .failed(message: CheinFixtureCopy.refused.zh) }
        prepared = nil
        if let editID = draft.editingPostID, let index = posts.firstIndex(where: { $0.post.id == editID }) {
            let old = posts[index].post
            posts[index].post = L06LivePost(id: old.id, authorID: old.authorID, authorName: old.authorName,
                                            verified: old.verified, topic: old.topic, body: draft.body, when: old.when,
                                            likes: old.likes, comments: old.comments, reposts: old.reposts,
                                            liked: old.liked, mine: old.mine, canComment: old.canComment)
        } else {
            let id = (posts.map(\.post.id).max() ?? 7000) + 1
            let post = L06LivePost(id: id, authorID: viewerID, authorName: viewerName ?? "", verified: false, topic: "",
                                   body: draft.body, when: Self.format(Date()), likes: 0, comments: 0, reposts: 0,
                                   liked: false, mine: true, canComment: true)
            posts.insert(FixturePost(post: post, comments: [], commentsFailed: false, failure: nil), at: 0)
        }
        return underReview ? .underReview : .published
    }

    public func cancelPost() {
        prepared = nil
    }

    // MARK: mapping

    private static func kind(_ raw: String) -> L06LiveConversationKind {
        switch raw {
        case "direct": return .direct
        case "system": return .system
        case "merchant": return .merchant
        case "group": return .group
        default: return .other
        }
    }

    private static func failure(_ raw: String) -> L06LivePostFailure? {
        switch raw {
        case "closed": return .closed
        case "missing": return .missing
        case "signInRequired": return .signInRequired
        case "network": return .network
        default: return nil
        }
    }

    private static func date(_ row: CheinFixtureNode, key: String, now: Date) -> Date? {
        if let minutes = row.optInt("minutesAgo") { return now.addingTimeInterval(-Double(minutes) * 60) }
        return row.optStr(key).flatMap { CheinPostTime.date($0) }
    }

    /// A server-style time string (Beijing, `yyyy-MM-dd HH:mm:ss`) that `CheinPostTime` reads.
    private static func stamp(_ row: CheinFixtureNode, key: String, now: Date) -> String {
        if let minutes = row.optInt("minutesAgo") { return format(now.addingTimeInterval(-Double(minutes) * 60)) }
        return row.str(key)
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
