import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - club-detail post actions: like, repost, follow the author (live data)
//
// The sample rows (previews) are the approved look; with live data the same controls send through `L08ClubsData`.
// Every write: one at a time (a second tap waits), the new state only after the server's answer, our own short text
// for a refusal, an unconfirmed answer re-reads the posts, and an answer for an earlier account is dropped.

/// The live facts a post action needs that `L08Post` does not carry for samples.
struct L08PostActFacts: Equatable {
    var reposted: Bool
    var reposts: Int
    /// The viewer follows the author; nil when the read did not say (then no + is offered).
    var followsAuthor: Bool?
    let followMemberID: Int?

    init(reposted: Bool, reposts: Int, followsAuthor: Bool?, followMemberID: Int?) {
        self.reposted = reposted
        self.reposts = max(0, reposts)
        self.followsAuthor = followsAuthor
        self.followMemberID = followMemberID.flatMap { (id: Int) -> Int? in id > 0 ? id : nil }
    }

    init(_ live: L08LivePost) {
        self.init(reposted: live.reposted, reposts: live.reposts, followsAuthor: live.followsAuthor,
                  followMemberID: live.followMemberID ?? live.authorID)
    }
}

/// One post action, with the state it asks the server for.
enum L08PostAct: Equatable {
    case like(Bool)
    case repost(Bool)
    case follow(Int)

    /// Like and repost go through the club community coordinator, which reviews one write at a time.
    var communityWrite: Bool {
        if case .follow = self { return false }
        return true
    }

    func key(postID: String) -> String {
        switch self {
        case .like: return "like-\(postID)"
        case .repost: return "repost-\(postID)"
        case .follow(let member): return "follow-\(member)"
        }
    }
}

/// Who a write was sent for. An answer that comes back under another account or club is dropped.
struct L08PostActScope: Equatable {
    let clubID: String
    let viewer: String?
}

/// In-flight writes and follows confirmed during this visit.
struct L08PostActsState: Equatable {
    /// The one like / repost waiting for the server.
    private(set) var writing: String?
    private(set) var following: Set<Int> = []
    /// Authors followed in this visit after the server's answer (the badge then shows ✓).
    private(set) var followed: Set<Int> = []

    func busy(_ act: L08PostAct, postID: String) -> Bool {
        if case .follow(let member) = act { return following.contains(member) }
        return writing == act.key(postID: postID)
    }

    /// False while the same kind of write is still waiting: the tap does nothing.
    mutating func begin(_ act: L08PostAct, postID: String) -> Bool {
        if case .follow(let member) = act {
            guard member > 0, !following.contains(member) else { return false }
            following.insert(member)
            return true
        }
        guard writing == nil else { return false }
        writing = act.key(postID: postID)
        return true
    }

    mutating func end(_ act: L08PostAct, postID: String, result: L08WriteResult) {
        if case .follow(let member) = act {
            following.remove(member)
            if case .done = result { followed.insert(member) }
            return
        }
        if writing == act.key(postID: postID) { writing = nil }
    }
}

/// What the page says after an answer.
enum L08PostActNotice: Equatable {
    case none
    case say(CheinCopy)
    case signIn
    /// The answer was lost: say so and read the posts again.
    case unconfirmed(CheinCopy)
}

enum L08PostActRules {
    static func likeShown(live: Bool, open: L08PostActionsOpen) -> Bool { !live || open.like }

    static func repostShown(live: Bool, open: L08PostActionsOpen) -> Bool { !live || open.repost }

    /// 引用 opens the composer with a quote, which has no live write: samples only.
    static func quoteShown(live: Bool) -> Bool { !live }

    /// The +/✓ badge on a live post: the follow write is open, the author is known and not the viewer, and the read
    /// said the viewer does not follow them yet (the mini-program shows + only then). ✓ stays after a follow here.
    static func followShown(_ post: L08Post, open: L08PostActionsOpen, viewerID: String?, followed: Set<Int>) -> Bool {
        guard open.follow, !post.mine, let facts = post.acts, let member = facts.followMemberID else { return false }
        if let viewerID, viewerID == String(member) || viewerID == post.authorID.map({ (id: Int) -> String in String(id) }) {
            return false
        }
        return facts.followsAuthor == false || followed.contains(member)
    }

    static func reposted(_ post: L08Post, sample: Set<String>) -> Bool {
        post.acts?.reposted ?? sample.contains(post.id)
    }

    static func repostCount(_ post: L08Post, sample: Set<String>) -> Int {
        if let facts = post.acts { return facts.reposts }
        return post.reposts + (sample.contains(post.id) ? 1 : 0)
    }

    /// The posts after the server confirmed `act`. Anything but `.done` changes nothing.
    static func applying(_ result: L08WriteResult, _ act: L08PostAct, postID: String, to posts: [L08Post]) -> [L08Post] {
        guard case .done = result else { return posts }
        return posts.map { (post: L08Post) -> L08Post in
            var next: L08Post = post
            switch act {
            case .like(let on):
                guard post.id == postID, post.liked != on else { return post }
                next.liked = on
                next.likes = max(0, post.likes + (on ? 1 : -1))
            case .repost(let on):
                guard post.id == postID, var facts = post.acts, facts.reposted != on else { return post }
                facts.reposted = on
                facts.reposts = max(0, facts.reposts + (on ? 1 : -1))
                next.acts = facts
            case .follow(let member):
                // The mini-program flips every post by the same author.
                guard var facts = post.acts, facts.followMemberID == member else { return post }
                facts.followsAuthor = true
                next.acts = facts
            }
            return next
        }
    }

    static func notice(_ result: L08WriteResult, _ act: L08PostAct) -> L08PostActNotice {
        switch result {
        case .done:
            switch act {
            case .like: return .none
            case .repost(let on): return .say(on ? L08PostActCopy.reposted : L08PostActCopy.repostUndone)
            case .follow: return .say(L08PostActCopy.followed)
            }
        case .signedOut: return .signIn
        case .rejected: return .say(L08PostActCopy.refused)
        case .notSent: return .say(L08PostActCopy.notSent)
        case .unknown: return .unconfirmed(L08PostActCopy.unconfirmed)
        }
    }

    /// The badge's 44 pt target is centred on the badge where the sample draws it (its corner `xs` past the avatar's,
    /// a glyph of about 12 pt + `xs` padding), so most of the avatar still opens the author's page (QA-257).
    static let badgeTargetOffset: CGFloat = CheinHit.minimum / 2 + CheinRadius.xs / 2 - 6
}

enum L08PostActCopy {
    static let reposted = CheinCopy(zh: "已转发", en: "Reposted")
    static let repostUndone = CheinCopy(zh: "已取消转发", en: "Repost canceled")
    static let followed = CheinCopy(zh: "已关注", en: "Following")
    static let refused = CheinCopy(zh: "操作未通过，请稍后重试", en: "Not accepted. Try again later")
    static let notSent = CheinCopy(zh: "没有发送，请检查网络后重试", en: "Not sent. Check your connection and try again")
    static let unconfirmed = CheinCopy(zh: "结果未确认，已重新读取", en: "Result not confirmed. Reloaded the posts")

    @MainActor static func signInDialog(_ signIn: @escaping () -> Void) -> L08Dialog {
        L08Dialog(
            title: CheinCopy(zh: "登录后操作", en: "Sign in to continue"),
            message: CheinCopy(zh: "登录后可点赞、转发和关注。", en: "Sign in to like, repost and follow."),
            confirmTitle: CheinCopy(zh: "登录", en: "Sign in"),
            cancelTitle: L08Strings.cancel,
            destructive: false,
            onConfirm: signIn
        )
    }
}

/// Sends one action through the provider and reads the posts again after a lost answer.
@MainActor
enum L08PostActRun {
    static func send(_ act: L08PostAct, postID: String, clubID: String, data: L08ClubsData) async -> L08WriteResult {
        switch act {
        case .like(let on): return await data.setPostLike(clubID: clubID, postID: postID, liked: on)
        case .repost(let on): return await data.setPostRepost(clubID: clubID, postID: postID, reposted: on)
        case .follow(let member): return await data.followPostAuthor(clubID: clubID, memberID: member)
        }
    }

    /// The club's posts as the server has them now; nil when the read did not load (the rows stay as they are).
    static func reread(clubID: String, data: L08ClubsData) async -> [L08Post]? {
        let result: CheinLoad<[L08LivePost]> = await data.clubPosts(clubID: clubID)
        switch result {
        case .loaded(let rows): return rows.map { (row: L08LivePost) -> L08Post in L08LiveMap.post(row) }
        case .empty: return []
        case .failed, .loading: return nil
        }
    }
}

/// The live post's +/✓ badge: the sample badge's look, with its target centred on the badge.
struct L08PostFollowBadge: View {
    let author: CheinCopy
    let following: Bool
    let busy: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if following {
                glyph
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityElement()
                    .accessibilityLabel(Text(CheinCopy(zh: "已关注 \(author.zh)", en: "Following \(author.en)").text(lang)))
            } else {
                Button {
                    guard !busy else { return }
                    action()
                } label: {
                    glyph
                        .opacity(busy ? 0.5 : 1)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "关注 \(author.zh)", en: "Follow \(author.en)").text(lang)))
                .accessibilityAddTraits(busy ? .updatesFrequently : [])
            }
        }
        .offset(x: L08PostActRules.badgeTargetOffset, y: L08PostActRules.badgeTargetOffset)
    }

    private var glyph: some View {
        Image(systemName: following ? "checkmark" : "plus")
            .font(.chein(.caption, weight: .bold))
            .foregroundStyle(following ? CheinPaper.ink : CheinPaper.onPrimary)
            .padding(CheinRadius.xs / 2)
            .background(following ? CheinColor.secondaryFill : CheinPaper.primary, in: Circle())
            .contentTransition(.symbolEffect(.replace))
    }
}
