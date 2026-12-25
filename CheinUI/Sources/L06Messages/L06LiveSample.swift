#if DEBUG
import CheinRoute
import Foundation

/// CheinHost picture states of the pages whose live view differs from the sample page (ui-3, batch 27): the page as a
/// signed-in player sees it, drawn from scripted answers through `L06Live.data`, the way `U3ChatLiveSample` does it for
/// `im-chat@live`. Debug only; the sample states beside the HTML stay as they are.
///
/// - `im-list@live` / `@live-empty` / `@live-error`: the one live 消息 list (no outbox, no invitations, no notices); the
///   rows show a text, a picture, a recalled message, a row without a line, a muted and an unread row.
/// - `im-new@live` / `@live-empty` / `@live-error`: 最近私信, the people of the player's direct chats.
/// - `post-detail@live` / `@live-empty` (no comments yet) / `@live-error`: a Square post as the server sends it, with the
///   heart and reply under every comment; `@live-reply`: the same post where one comment has an answer (`parentId`).
/// - `post-compose@live`: the editor without the controls the live publish call does not send.
@MainActor
final class L06LiveSample: L06MessagesData {
    enum Answer { case filled, empty, failed, reply }

    /// The scripted source for a route, or nil when the state is not one of the `@live` picture states above.
    static func make(pageID: String, state: String) -> L06LiveSample? {
        guard CheinData.samplesAllowed else { return nil }
        let answer: Answer
        switch state {
        case "live": answer = .filled
        case "live-empty": answer = .empty
        case "live-error": answer = .failed
        case "live-reply": answer = .reply
        default: return nil
        }
        switch pageID {
        case "post-detail": return L06LiveSample(answer: answer)
        case "im-list", "im-new": return answer == .reply ? nil : L06LiveSample(answer: answer)
        case "post-compose": return answer == .filled ? L06LiveSample(answer: answer) : nil
        default: return nil
        }
    }

    /// What the page opens with: post-detail reads a numeric post id.
    static func params(pageID: String) -> [String: String] {
        pageID == "post-detail" ? ["post": String(postID)] : [:]
    }

    private let answer: Answer
    private init(answer: Answer) { self.answer = answer }

    let isSignedIn = true
    var accountID: Int? { 1 }
    var viewerName: String? { "探索者" }

    // MARK: im-list, im-new

    func conversations() async -> CheinLoad<[L06LiveConversation]> {
        switch answer {
        case .failed: return .failed(message: "")
        case .empty: return .empty
        case .filled, .reply: return .loaded(Self.conversationList)
        }
    }

    private static func ago(_ minutes: Double) -> Date { Date(timeIntervalSinceNow: -minutes * 60) }

    /// A line as Core's `MessagingConversationLine` gives it (already in the reader's language).
    private static func line(_ zh: String, _ en: String) -> L06LiveLine { L06LiveLine { _, chinese in chinese ? zh : en } }

    /// A text (unread), the player's own picture (你：), a recalled message (muted), a row without a line, and the rest.
    private static let conversationList: [L06LiveConversation] = [
        L06LiveConversation(id: 801, kind: .direct, title: "阿柚", peerID: 13, lastAt: ago(26), unread: 2, muted: false,
                            line: line("到了吗？我在断桥这边", "Here yet? I'm by the bridge")),
        L06LiveConversation(id: 802, kind: .group, title: "外滩夜行俱乐部", peerID: nil, lastAt: ago(48), unread: 5, muted: false,
                            line: line("你：[图片]", "You: [Photo]")),
        L06LiveConversation(id: 803, kind: .system, title: "", peerID: nil, lastAt: ago(190), unread: 1, muted: false,
                            line: line("[系统卡片] 报名成功", "[Card] You're in")),
        L06LiveConversation(id: 804, kind: .direct, title: "林野", peerID: 12, lastAt: ago(1_380), unread: 0, muted: true,
                            line: line("消息已撤回", "Message recalled")),
        L06LiveConversation(id: 805, kind: .merchant, title: "老码头咖啡", peerID: nil, lastAt: ago(2_900), unread: 0, muted: false,
                            line: line("[路线] 外滩夜行", "[Route] Bund Night Walk")),
        L06LiveConversation(id: 806, kind: .direct, title: "小北", peerID: 14, lastAt: ago(5_600), unread: 0, muted: false),
        L06LiveConversation(id: 807, kind: .direct, title: "许言", peerID: 15, lastAt: ago(95), unread: 1, muted: false, isRequest: true,
                            line: line("你好，想问下周六的路线", "Hi, a question about Saturday's route"))
    ]

    // MARK: post-detail

    static let postID = 5101

    func postDetail(id: Int, community: Bool) async -> L06LivePostRead {
        switch answer {
        case .failed: return .failed(.network)
        case .empty: return .loaded(L06LivePostDetail(post: Self.post(comments: 0), comments: [], commentsFailed: false))
        case .filled: return .loaded(L06LivePostDetail(post: Self.post(comments: 50), comments: Self.comments, commentsFailed: false))
        case .reply: return .loaded(L06LivePostDetail(post: Self.post(comments: 51), comments: Self.comments + [Self.answer], commentsFailed: false))
        }
    }

    private static func post(comments: Int) -> L06LivePost {
        L06LivePost(id: postID, authorID: 21, authorName: "chein.official", verified: true, topic: "城市夜行",
                    body: "外滩夜行本周更新：第 3 站换到老码头，夜里江面的灯最好看。你还记得第一次走这条线是哪天吗？",
                    when: stamp(minutesAgo: 1_380), likes: 2_935, comments: comments, reposts: 136, liked: false, mine: false,
                    canComment: true)
    }

    private static let comments: [L06LiveComment] = [
        L06LiveComment(id: 9001, authorID: 31, authorName: "lemira_88", body: "每年都想来一次，这条线越走越喜欢 ❤️",
                       when: stamp(minutesAgo: 120), likes: 12, liked: false),
        L06LiveComment(id: 9002, authorID: 32, authorName: "parkera16", body: "老码头那段的灯确实绝了，周六晚上人有点多，建议早点去。",
                       when: stamp(minutesAgo: 180), likes: 4, liked: false),
        L06LiveComment(id: 9003, authorID: 33, authorName: "苏州河摄影社", body: "第 3 站拍江面记得带三脚架，快门 2 秒左右刚好。",
                       when: stamp(minutesAgo: 420), likes: 27, liked: true)
    ]

    /// An answer to lemira_88's comment, as the server sends it (`parentId` and `rootId` 9001).
    private static let answer = L06LiveComment(id: 9004, authorID: 21, authorName: "chein.official", body: "谢谢喜欢，下周还有新站点 🌙",
                                               when: stamp(minutesAgo: 60), likes: 3, liked: false, parentID: 9001, rootID: 9001)

    /// A server-style time (Beijing, `yyyy-MM-dd HH:mm:ss`), as `CheinPostTime` reads it.
    private static func stamp(minutesAgo: Double) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: ago(minutesAgo))
    }

    // MARK: post-compose

    func editablePost(id: Int) async -> CheinLoad<String> { .failed(message: "") }

    func preparePost(body: String, visibility: L06PostComposeVisibility, editingPostID: Int?,
                     images: [L06PostComposeImage]) async -> L06PostComposePrepared {
        .ready(guideline: nil)
    }

    func confirmPost(acceptGuideline: Bool) async -> L06PostComposeResult { .published }

    func cancelPost() {}
}

/// The picture states' community writer: the heart and reply are offered and every write answers `.done`. Nothing is sent.
extension L06LiveSample: CheinCommunityData {
    var viewerID: Int? { accountID }
    var sendsCommentActions: Bool { true }
    func setLike(postID: Int, liked: Bool) async -> CheinSafetyResult { .done }
    func comment(postID: Int, text: String) async -> CheinSafetyResult { .done }
    func delete(postID: Int) async -> CheinSafetyResult { .failed(message: nil) }
    func setCommentLike(postID: Int, commentID: Int, liked: Bool) async -> CheinSafetyResult { .done }
    func reply(postID: Int, commentID: Int, text: String) async -> CheinSafetyResult { .done }
}
#endif
