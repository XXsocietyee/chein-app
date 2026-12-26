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
    /// The theme the post links to; both nil when it links none.
    let themeID: Int?
    let themeTitle: String?

    init(reposted: Bool, reposts: Int, followsAuthor: Bool?, followMemberID: Int?, themeID: Int? = nil, themeTitle: String? = nil) {
        self.reposted = reposted
        self.reposts = max(0, reposts)
        self.followsAuthor = followsAuthor
        self.followMemberID = followMemberID.flatMap { (id: Int) -> Int? in id > 0 ? id : nil }
        let title: String = (themeTitle ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let linked: Bool = (themeID ?? 0) > 0 && !title.isEmpty
        self.themeID = linked ? themeID : nil
        self.themeTitle = linked ? title : nil
    }

    init(_ live: L08LivePost) {
        self.init(reposted: live.reposted, reposts: live.reposts, followsAuthor: live.followsAuthor,
                  followMemberID: live.followMemberID ?? live.authorID, themeID: live.themeID, themeTitle: live.themeTitle)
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

// MARK: - club-detail post management: edit, pin as notice, delete, edit history (live data)
//
// The sample menu changes only the local list. With live data the same menu rows send through `L08PostManageData`:
// one write at a time, the rows change only after the server's answer, a lost answer says so and reads the posts again.

/// One management write.
enum L08PostManageAct: Equatable {
    case edit(base: String, text: String)
    case pin(Bool)
    case delete
}

enum L08PostManageRules {
    /// The signed-in account wrote the post (the live list does not say `mine`; the author id does).
    static func mine(_ post: L08Post, viewerID: String?) -> Bool {
        if post.mine { return true }
        guard let viewerID, !viewerID.isEmpty, let author = post.authorID, author > 0 else { return false }
        return viewerID == String(author)
    }

    /// `ClubCommunityEvidence.allows(.update)`: a notice is edited by a manager, any other post by its author.
    static func editShown(_ post: L08Post, open: L08PostManageOpen, manage: Bool, viewerID: String?) -> Bool {
        guard open.edit else { return false }
        return post.notice ? manage : mine(post, viewerID: viewerID)
    }

    /// `allows(.pin)`: only a notice (公告), only a manager.
    static func pinShown(_ post: L08Post, open: L08PostManageOpen, manage: Bool) -> Bool {
        open.pin && post.notice && manage
    }

    /// `allows(.delete)`: the author, or a manager for any post.
    static func deleteShown(_ post: L08Post, open: L08PostManageOpen, manage: Bool, viewerID: String?) -> Bool {
        open.delete && (manage || mine(post, viewerID: viewerID))
    }

    /// The mini-program shows 历史 only for an edited post.
    static func historyShown(_ post: L08Post, open: L08PostManageOpen) -> Bool {
        open.history && post.edited
    }

    /// Why this edit cannot be saved; nil = it can.
    static func editProblem(_ text: String) -> CheinCopy? {
        let value: String = L08PostTalkRules.trimmed(text)
        if value.isEmpty { return CheinCopy(zh: "内容不能为空", en: "Content can't be empty") }
        if value.count > L08PostTalkRules.textLimit {
            return CheinCopy(zh: "正文最多 \(L08PostTalkRules.textLimit) 字", en: "Posts can have up to \(L08PostTalkRules.textLimit) characters")
        }
        return nil
    }

    /// The posts after the server confirmed `act`. Anything but `.done` changes nothing.
    static func applying(_ result: L08WriteResult, _ act: L08PostManageAct, postID: String, to posts: [L08Post]) -> [L08Post] {
        guard case .done = result else { return posts }
        switch act {
        case .delete:
            return posts.filter { (post: L08Post) -> Bool in post.id != postID }
        case .pin(let on):
            return posts.map { (post: L08Post) -> L08Post in
                guard post.id == postID else { return post }
                var next: L08Post = post
                next.pinned = on
                return next
            }
        case .edit(_, let text):
            let value: String = L08PostTalkRules.trimmed(text)
            return posts.map { (post: L08Post) -> L08Post in
                guard post.id == postID else { return post }
                var next: L08Post = post
                next.text = CheinCopy(zh: value, en: value)
                next.bodyOverride = nil
                next.edited = true
                return next
            }
        }
    }

    /// A confirmed delete or edit, and every answer that was not clear, reads the posts again.
    static func rereads(_ result: L08WriteResult, _ act: L08PostManageAct) -> Bool {
        switch result {
        case .done:
            if case .pin = act { return false }
            return true
        case .unknown, .notSent: return true
        case .rejected, .signedOut: return false
        }
    }

    static func notice(_ result: L08WriteResult, _ act: L08PostManageAct) -> L08PostActNotice {
        switch result {
        case .done:
            switch act {
            case .edit: return .say(CheinCopy(zh: "已保存", en: "Saved"))
            case .pin(let on): return .say(on ? CheinCopy(zh: "已置顶为公告", en: "Pinned as announcement") : CheinCopy(zh: "已取消置顶", en: "Unpinned"))
            case .delete: return .say(L08Strings.deleted)
            }
        case .signedOut: return .signIn
        case .rejected(let message): return .say(refusal(message))
        case .notSent:
            if case .edit = act { return .say(CheinCopy(zh: "没有保存，已重新读取帖文", en: "Not saved. Reloaded the posts")) }
            return .say(L08PostActCopy.notSent)
        case .unknown: return .unconfirmed(L08PostActCopy.unconfirmed)
        }
    }

    /// A refusal: the server's own short sentence on the Chinese page, our own line in English. A code, a long text
    /// or an empty one is never shown.
    static func refusal(_ message: String?) -> CheinCopy {
        let fallback: CheinCopy = L08PostActCopy.refused
        guard let raw = message else { return fallback }
        let text: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasHan: Bool = text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in (0x4E00...0x9FFF).contains(scalar.value) }
        guard hasHan, text.count <= 40, !text.contains("."), !text.contains("_") else { return fallback }
        return CheinCopy(zh: text, en: fallback.en)
    }

    /// A version row: 第 N 版 · time; the parts the server left out are left out.
    static func revisionTitle(_ row: L08LivePostRevision) -> CheinCopy? {
        let when: CheinCopy? = L08LiveText.requestTime(row.when)
        let version: CheinCopy? = row.version.map { (value: Int) -> CheinCopy in CheinCopy(zh: "第 \(value) 版", en: "Version \(value)") }
        switch (when, version) {
        case let (.some(time), .some(number)): return CheinCopy(zh: time.zh + " · " + number.zh, en: time.en + " · " + number.en)
        case let (.some(time), .none): return time
        case let (.none, .some(number)): return number
        case (.none, .none): return nil
        }
    }
}

/// The one management write waiting for the server; a second tap while it runs does nothing.
struct L08PostManageState: Equatable {
    private(set) var writing: String?

    func busy(_ postID: String) -> Bool { writing == postID }

    var idle: Bool { writing == nil }

    mutating func begin(_ postID: String) -> Bool {
        guard writing == nil else { return false }
        writing = postID
        return true
    }

    mutating func end(_ postID: String) {
        if writing == postID { writing = nil }
    }
}

/// 编辑历史 for a live post: loading, empty, failure with retry. An answer for another post, club or account is dropped.
struct L08PostHistoryList: View {
    let clubID: String
    let postID: String
    let viewer: String?
    @State private var rows: CheinLoad<[L08LivePostRevision]> = .loading
    @State private var asked: String?
    @Environment(\.cheinLang) private var lang

    private var key: String { clubID + "|" + postID + "|" + (viewer ?? "") }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "编辑历史", en: "Edit history"), style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            content
        }
        .task(id: key) { await read() }
    }

    @ViewBuilder private var content: some View {
        switch rows {
        case .loading:
            HStack(spacing: CheinRadius.xs) {
                ProgressView()
                L08Text(copy: CheinCopy(zh: "正在读取", en: "Loading"), style: .footnote, color: CheinPaper.ink2)
            }
            .frame(minHeight: CheinHit.minimum)
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .combine)
        case .empty:
            L08Text(copy: CheinCopy(zh: "暂无历史版本", en: "No earlier versions"), style: .footnote, color: CheinPaper.ink2)
                .padding(.horizontal, CheinSpace.side)
        case .failed:
            HStack(spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "历史读取失败", en: "Couldn't load history"), style: .footnote, color: CheinColor.destructive)
                Spacer(minLength: 0)
                Button {
                    Task { @MainActor in await read() }
                } label: {
                    L08Text(copy: L08Strings.retry, style: .footnote, weight: .semibold)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
            }
            .padding(.horizontal, CheinSpace.side)
        case .loaded(let list):
            L08Group {
                ForEach(list) { (row: L08LivePostRevision) in
                    CheinRow(
                        (L08PostManageRules.revisionTitle(row) ?? CheinCopy(zh: "历史版本", en: "Earlier version")).text(lang),
                        subtitle: subtitle(row)
                    )
                }
            }
        }
    }

    private func subtitle(_ row: L08LivePostRevision) -> String? {
        let text: String = row.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty { return text }
        guard row.pictures > 0 else { return nil }
        return CheinCopy(zh: "\(row.pictures) 张图片", en: cheinCount(row.pictures, "picture", "pictures")).text(lang)
    }

    @MainActor private func read() async {
        guard let data = CheinData.resolve(L08PostManageData.self) else {
            rows = .failed(message: "")
            return
        }
        let ticket: String = key
        asked = ticket
        rows = .loading
        let result: CheinLoad<[L08LivePostRevision]> = await data.postHistory(clubID: clubID, postID: postID)
        guard asked == ticket, key == ticket else { return }
        rows = result
    }
}

/// The theme a live post links to: one row under the post that opens the theme page.
struct L08PostThemeRow: View {
    let title: String
    let open: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: open) {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "flag")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(title))
        .accessibilityHint(Text(CheinCopy(zh: "打开关联主题", en: "Open the linked theme").text(lang)))
    }
}
