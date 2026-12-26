import Foundation
import SwiftUI
import CheinDesign
import CheinRoute
#if canImport(PhotosUI)
import PhotosUI
#endif
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Club post comments and the club post composer (club-detail, live data)
//
// The sample club page shows comments under a post and a composer row for members who may post. A live club hid
// both: no provider wrote a comment or a club post. The app registers `L08PostTalkData`
// (extension at the end of App/CheinDataL08ClubAdminLive.swift) over the app's club community service; previews,
// CheinHost and tests register nothing, so the sample page stays as it was.

/// One comment of a club post.
public struct L08TalkComment: Sendable, Equatable, Identifiable {
    public let id: String
    public let author: String
    public let text: String
    /// Written by the signed-in account.
    public let mine: Bool

    public init(id: String, author: String, text: String, mine: Bool) {
        self.id = id
        self.author = author
        self.text = text
        self.mine = mine
    }
}

/// A theme (a joined play) the post can link to.
public struct L08TalkTheme: Sendable, Equatable, Identifiable {
    public let refType: Int
    public let refID: Int
    public let title: String
    public let subtitle: String?

    public var id: String { "\(refType)-\(refID)" }

    public init(refType: Int, refID: Int, title: String, subtitle: String? = nil) {
        self.refType = refType
        self.refID = refID
        self.title = title
        self.subtitle = subtitle
    }
}

/// What the composer sends.
public struct L08TalkDraft: Sendable, Equatable {
    public let text: String
    /// Uploaded picture addresses, in order.
    public let pictures: [String]
    public let theme: L08TalkTheme?

    public init(text: String, pictures: [String], theme: L08TalkTheme?) {
        self.text = text
        self.pictures = pictures
        self.theme = theme
    }
}

/// The answer to one write.
public enum L08TalkWrite: Sendable, Equatable {
    /// The server confirmed it.
    case done
    /// No signed-in account (or it ended).
    case signedOut
    /// The server refused it.
    case refused
    /// It was sent but no answer came back: it may or may not have landed.
    case unconfirmed
    /// Nothing was sent (checks before sending failed, or the post is no longer on the first page).
    case notSent
}

/// The answer to one picture upload.
public enum L08TalkPicture: Sendable, Equatable {
    case uploaded(url: String)
    case signedOut
    case refused
    /// The upload landed but the picture is still being reviewed: it cannot be posted yet.
    case underReview
    /// Not read, too large, or the answer was lost.
    case failed
}

/// Live data for comments and club posts on club-detail. Resolve with `CheinData.resolve(L08PostTalkData.self)`.
@MainActor
public protocol L08PostTalkData: AnyObject {
    /// Changes whenever the account (or its sign-in) changes. An answer read under another scope is dropped.
    var talkScope: String { get }
    var talkSignedIn: Bool { get }
    /// Comments can be read on this build (the China host). False hides the reply control.
    var commentsOpen: Bool { get }
    /// Comments can be written and deleted on this build.
    var commentWritesOpen: Bool { get }
    /// Club posts can be written to this club on this build.
    func composeOpen(clubID: String) -> Bool
    /// Pictures can be added to a post for this club.
    func picturesOpen(clubID: String) -> Bool
    /// A theme can be linked to a post.
    var themesOpen: Bool { get }

    /// The post's comments (the server's one page). `.empty` = none yet.
    func comments(clubID: String, postID: String) async -> CheinLoad<[L08TalkComment]>
    /// `again`: the last send was not confirmed, the comments were read again, and the person chose to send once more.
    func sendComment(clubID: String, postID: String, text: String, again: Bool) async -> L08TalkWrite
    func deleteComment(clubID: String, postID: String, commentID: String) async -> L08TalkWrite
    /// The viewer's joined plays a post may link to. `.empty` = none.
    func postThemes() async -> CheinLoad<[L08TalkTheme]>
    /// Uploads one picked picture (any image data) for a post in this club.
    func uploadPicture(clubID: String, image: Data) async -> L08TalkPicture
    /// `again`: as for `sendComment`.
    func publishPost(clubID: String, draft: L08TalkDraft, again: Bool) async -> L08TalkWrite
}

// MARK: - Rules

enum L08PostTalkRules {
    /// `ClubCommunityReview` body rule: at most 300 characters and 9 pictures.
    static let textLimit = 300
    static let pictureLimit = 9
    /// `ClubCommentOriginalService.validateContent`: at most 300 UTF-16 units.
    static let commentLimit = 300

    static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Why this comment cannot be sent; nil = it can.
    static func commentProblem(_ text: String) -> CheinCopy? {
        let value: String = trimmed(text)
        if value.isEmpty { return CheinCopy(zh: "先写点什么", en: "Write something first") }
        if value.utf16.count > commentLimit {
            return CheinCopy(zh: "评论最多 \(commentLimit) 字", en: "Comments can have up to \(commentLimit) characters")
        }
        return nil
    }

    /// Why this post cannot be sent; nil = it can.
    static func postProblem(text: String, pictures: Int, uploading: Bool) -> CheinCopy? {
        if uploading { return CheinCopy(zh: "图片还在上传", en: "Pictures are still uploading") }
        let value: String = trimmed(text)
        if value.isEmpty && pictures == 0 { return CheinCopy(zh: "写点内容或添加图片", en: "Add text or a picture") }
        if value.count > textLimit {
            return CheinCopy(zh: "正文最多 \(textLimit) 字", en: "Posts can have up to \(textLimit) characters")
        }
        if pictures > pictureLimit {
            return CheinCopy(zh: "最多 \(pictureLimit) 张图片", en: "Up to \(pictureLimit) pictures")
        }
        return nil
    }

    /// Closing the composer asks first when something would be lost.
    static func asksBeforeClosing(text: String, pictures: Int, theme: Bool) -> Bool {
        !trimmed(text).isEmpty || pictures > 0 || theme
    }

    /// Our own words for a comment write that did not succeed (never the server's text).
    static func commentFailure(_ result: L08TalkWrite) -> CheinCopy {
        switch result {
        case .done: return CheinCopy(zh: "已发送", en: "Sent")
        case .signedOut: return CheinCopy(zh: "请先登录", en: "Please sign in first")
        case .refused: return CheinCopy(zh: "评论未通过，请修改后再试", en: "Comment not accepted. Edit it and try again.")
        case .unconfirmed: return CheinCopy(zh: "上次发送未确认，请先查看评论", en: "Last send not confirmed. Check the comments first.")
        case .notSent: return CheinCopy(zh: "暂时无法发送，请稍后再试", en: "Can't send right now. Try again later.")
        }
    }

    static func deleteFailure(_ result: L08TalkWrite) -> CheinCopy {
        switch result {
        case .done: return CheinCopy(zh: "已删除", en: "Deleted")
        case .signedOut: return CheinCopy(zh: "请先登录", en: "Please sign in first")
        case .refused: return CheinCopy(zh: "无法删除这条评论", en: "Can't delete this comment")
        case .unconfirmed: return CheinCopy(zh: "未确认是否删除，已重新读取评论", en: "Not confirmed. Comments reloaded.")
        case .notSent: return CheinCopy(zh: "暂时无法删除，请稍后再试", en: "Can't delete right now. Try again later.")
        }
    }

    static func postFailure(_ result: L08TalkWrite) -> CheinCopy {
        switch result {
        case .done: return CheinCopy(zh: "已发布", en: "Posted")
        case .signedOut: return CheinCopy(zh: "请先登录", en: "Please sign in first")
        case .refused: return CheinCopy(zh: "帖文未通过，请修改后再试", en: "Post not accepted. Edit it and try again.")
        case .unconfirmed: return CheinCopy(zh: "上次发布未确认，请先查看帖文", en: "Last post not confirmed. Check the posts first.")
        case .notSent: return CheinCopy(zh: "暂时无法发布，请稍后再试", en: "Can't post right now. Try again later.")
        }
    }

    static func pictureFailure(_ result: L08TalkPicture) -> CheinCopy? {
        switch result {
        case .uploaded: return nil
        case .signedOut: return CheinCopy(zh: "请先登录", en: "Please sign in first")
        case .refused: return CheinCopy(zh: "这张图片不能使用", en: "This picture can't be used")
        case .underReview: return CheinCopy(zh: "图片审核中，暂不能发布", en: "Picture under review. It can't be posted yet.")
        case .failed: return CheinCopy(zh: "图片上传失败", en: "Picture upload failed")
        }
    }

    /// The reply control on a live post: only where comments can be read.
    @MainActor static func replyShown(live: Bool, data: L08PostTalkData?) -> Bool {
        guard live else { return true }
        return data?.commentsOpen == true
    }

    /// The composer row: members who may post, and on a live club only where club posts can be written.
    @MainActor static func composerShown(canPost: Bool, live: Bool, clubID: String, data: L08PostTalkData?) -> Bool {
        guard canPost else { return false }
        guard live else { return true }
        return data?.composeOpen(clubID: clubID) == true
    }
}

/// Which answers still belong on screen: the account scope and the club the request was made for.
struct L08TalkTicket: Equatable {
    let scope: String
    let clubID: String
    let serial: Int
}

/// One request per control: a second tap while one runs waits (is ignored).
struct L08TalkGate {
    private(set) var running: Set<String> = []
    private var serial = 0

    mutating func begin(_ key: String, scope: String, clubID: String) -> L08TalkTicket? {
        guard !running.contains(key) else { return nil }
        running.insert(key)
        serial += 1
        return L08TalkTicket(scope: scope, clubID: clubID, serial: serial)
    }

    mutating func end(_ key: String) {
        running.remove(key)
    }

    func busy(_ key: String) -> Bool { running.contains(key) }

    /// An answer is kept only when it was asked under the scope and club still on screen.
    static func current(_ ticket: L08TalkTicket, scope: String, clubID: String) -> Bool {
        ticket.scope == scope && ticket.clubID == clubID
    }
}

// MARK: - Comments model

@MainActor
final class L08PostTalkModel: ObservableObject {
    @Published private(set) var threads: [String: CheinLoad<[L08TalkComment]>] = [:]
    @Published var drafts: [String: String] = [:]
    @Published private(set) var gate = L08TalkGate()
    /// Posts whose last comment was not confirmed: the next send asks first.
    @Published private(set) var unconfirmed: Set<String> = []
    /// The post the 再次发送 question is open for.
    @Published var asksAgain: String?
    /// The scope and club the threads were read for; another one clears them.
    private var boundScope: String?
    private var boundClub: String?

    var data: L08PostTalkData? { CheinData.resolve(L08PostTalkData.self) }

    /// Forgets everything read for another account or club.
    func bind(clubID: String) {
        guard let data else { return }
        let scope: String = data.talkScope
        if boundScope != scope || boundClub != clubID {
            threads = [:]
            drafts = [:]
            gate = L08TalkGate()
            unconfirmed = []
            asksAgain = nil
            boundScope = scope
            boundClub = clubID
        }
    }

    /// False until the comments were read: the list sends no count, so 0 would be a guess.
    func counted(_ postID: String) -> Bool {
        switch threads[postID] {
        case .loaded, .empty: return true
        default: return false
        }
    }

    func count(_ postID: String) -> Int {
        if case .loaded(let rows) = threads[postID] { return rows.count }
        return 0
    }

    func load(clubID: String, postID: String) {
        bind(clubID: clubID)
        guard let data else { return }
        let key: String = "read-" + postID
        guard let ticket: L08TalkTicket = gate.begin(key, scope: data.talkScope, clubID: clubID) else { return }
        if threads[postID] == nil { threads[postID] = .loading }
        Task { @MainActor in
            let result: CheinLoad<[L08TalkComment]> = await data.comments(clubID: clubID, postID: postID)
            guard L08TalkGate.current(ticket, scope: data.talkScope, clubID: self.boundClub ?? ""),
                  self.boundScope == ticket.scope else { return }
            self.gate.end(key)
            self.threads[postID] = result
        }
    }

    func sending(_ postID: String) -> Bool { gate.busy("send-" + postID) }
    func deleting(_ commentID: String) -> Bool { gate.busy("delete-" + commentID) }

    /// Sends the draft once. The draft stays until the server confirms it.
    /// After an unconfirmed send the next one asks first; `again` is the person's yes.
    func send(clubID: String, postID: String, again: Bool = false, say: @escaping (CheinCopy) -> Void, signIn: @escaping () -> Void) {
        bind(clubID: clubID)
        guard let data else { return }
        guard data.talkSignedIn else { return signIn() }
        let text: String = L08PostTalkRules.trimmed(drafts[postID] ?? "")
        if let problem: CheinCopy = L08PostTalkRules.commentProblem(text) { return say(problem) }
        if unconfirmed.contains(postID), !again {
            asksAgain = postID
            return
        }
        let key: String = "send-" + postID
        guard let ticket: L08TalkTicket = gate.begin(key, scope: data.talkScope, clubID: clubID) else { return }
        Task { @MainActor in
            let result: L08TalkWrite = await data.sendComment(clubID: clubID, postID: postID, text: text, again: again)
            guard L08TalkGate.current(ticket, scope: data.talkScope, clubID: self.boundClub ?? ""),
                  self.boundScope == ticket.scope else { return }
            self.gate.end(key)
            if result == .unconfirmed { self.unconfirmed.insert(postID) } else if result == .done { self.unconfirmed.remove(postID) }
            switch result {
            case .done:
                if L08PostTalkRules.trimmed(self.drafts[postID] ?? "") == text { self.drafts[postID] = "" }
                say(L08PostTalkRules.commentFailure(.done))
                self.load(clubID: clubID, postID: postID)
            case .unconfirmed:
                say(L08PostTalkRules.commentFailure(.unconfirmed))
                self.load(clubID: clubID, postID: postID)
            case .signedOut:
                say(L08PostTalkRules.commentFailure(.signedOut))
                signIn()
            case .refused, .notSent:
                say(L08PostTalkRules.commentFailure(result))
            }
        }
    }

    func delete(clubID: String, postID: String, commentID: String, say: @escaping (CheinCopy) -> Void, signIn: @escaping () -> Void) {
        bind(clubID: clubID)
        guard let data else { return }
        guard data.talkSignedIn else { return signIn() }
        let key: String = "delete-" + commentID
        guard let ticket: L08TalkTicket = gate.begin(key, scope: data.talkScope, clubID: clubID) else { return }
        Task { @MainActor in
            let result: L08TalkWrite = await data.deleteComment(clubID: clubID, postID: postID, commentID: commentID)
            guard L08TalkGate.current(ticket, scope: data.talkScope, clubID: self.boundClub ?? ""),
                  self.boundScope == ticket.scope else { return }
            self.gate.end(key)
            say(L08PostTalkRules.deleteFailure(result))
            switch result {
            case .done, .unconfirmed: self.load(clubID: clubID, postID: postID)
            case .signedOut: signIn()
            case .refused, .notSent: break
            }
        }
    }
}

// MARK: - Comments under a live post

/// The sample `comments(for:)` block with live rows: loading, empty, failure with retry, delete own, report others.
struct L08PostTalkComments: View {
    @Environment(\.cheinLang) private var lang
    @ObservedObject var model: L08PostTalkModel
    let clubID: String
    let postID: String
    let joined: Bool
    let manage: Bool
    let say: (CheinCopy) -> Void
    let signIn: () -> Void
    let askDelete: (L08TalkComment) -> Void
    let report: (L08TalkComment) -> Void

    private var data: L08PostTalkData? { model.data }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            thread
            writer
        }
        .onAppear { model.load(clubID: clubID, postID: postID) }
        .confirmationDialog(CheinCopy(zh: "再次发送？", en: "Send again?").text(lang), isPresented: asksAgain, titleVisibility: .visible) {
            Button(CheinCopy(zh: "再次发送", en: "Send again").text(lang)) {
                model.send(clubID: clubID, postID: postID, again: true, say: say, signIn: signIn)
            }
            Button(L08Strings.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "上一条可能已发出，再次发送可能重复。", en: "The last one may already be there. Sending again may post it twice.").text(lang))
        }
    }

    private var asksAgain: Binding<Bool> {
        Binding<Bool>(get: { model.asksAgain == postID }, set: { (open: Bool) in if !open, model.asksAgain == postID { model.asksAgain = nil } })
    }

    @ViewBuilder private var thread: some View {
        switch model.threads[postID] ?? .loading {
        case .loading:
            HStack(spacing: CheinRadius.xs) {
                ProgressView()
                L08Text(copy: CheinCopy(zh: "正在读取评论", en: "Loading comments"), style: .footnote, color: CheinPaper.ink2)
            }
            .frame(minHeight: CheinHit.minimum)
            .accessibilityElement(children: .combine)
        case .empty:
            L08Text(copy: CheinCopy(zh: "还没有评论，来抢沙发", en: "No comments yet. Be the first"), style: .footnote, color: CheinPaper.ink2)
        case .failed:
            HStack(spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "评论读取失败", en: "Couldn't load comments"), style: .footnote, color: CheinColor.destructive)
                Spacer(minLength: 0)
                Button {
                    model.load(clubID: clubID, postID: postID)
                } label: {
                    L08Text(copy: L08Strings.retry, style: .footnote, weight: .semibold)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
            }
        case .loaded(let rows):
            ForEach(rows) { (comment: L08TalkComment) in
                row(comment)
            }
        }
    }

    private func row(_ comment: L08TalkComment) -> some View {
        HStack(alignment: .firstTextBaseline) {
            (
                Text(comment.author + "：")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                + Text(comment.text)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink)
            )
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: CheinSpace.side)
            if (comment.mine || manage), data?.commentWritesOpen == true {
                Button {
                    askDelete(comment)
                } label: {
                    Group {
                        if model.deleting(comment.id) {
                            ProgressView()
                        } else {
                            Text(CheinCopy(zh: "删除", en: "Delete").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.destructive)
                        }
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .disabled(model.deleting(comment.id))
                .accessibilityLabel(Text(CheinCopy(zh: "删除评论", en: "Delete comment").text(lang)))
            }
            if !comment.mine {
                Button {
                    report(comment)
                } label: {
                    Text(CheinCopy(zh: "举报", en: "Report").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "举报评论", en: "Report comment").text(lang)))
            }
        }
    }

    @ViewBuilder private var writer: some View {
        if data?.talkSignedIn != true {
            HStack(spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "登录后可评论", en: "Sign in to comment"), style: .footnote, color: CheinPaper.ink3)
                Spacer(minLength: 0)
                Button(action: signIn) {
                    L08Text(copy: CheinCopy(zh: "登录", en: "Sign in"), style: .footnote, weight: .semibold)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
            }
        } else if !joined {
            L08Text(copy: CheinCopy(zh: "加入俱乐部后可评论", en: "Join the club to comment"), style: .footnote, color: CheinPaper.ink3)
        } else if data?.commentWritesOpen == true {
            HStack {
                CheinField(CheinCopy(zh: "写评论…", en: "Write a comment…").text(lang), text: draft)
                    .submitLabel(.send)
                    .onSubmit { send() }
                Button {
                    send()
                } label: {
                    Group {
                        if model.sending(postID) {
                            ProgressView().tint(CheinPaper.onPrimary)
                        } else {
                            Text(CheinCopy(zh: "发送", en: "Send").text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                        }
                    }
                    .foregroundStyle(CheinPaper.onPrimary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinPaper.primary, in: Capsule())
                }
                .buttonStyle(L08PressStyle())
                .disabled(model.sending(postID))
                .accessibilityLabel(Text(CheinCopy(zh: "发送评论", en: "Send comment").text(lang)))
            }
        }
    }

    private var draft: Binding<String> {
        Binding<String>(
            get: { model.drafts[postID] ?? "" },
            set: { (value: String) in model.drafts[postID] = value }
        )
    }

    private func send() {
        model.send(clubID: clubID, postID: postID, say: say, signIn: signIn)
    }
}

// MARK: - Composer

/// One picked picture: uploading, uploaded (with its address) or failed.
struct L08TalkSlot: Identifiable {
    enum Phase: Equatable {
        case waiting
        case uploading
        case ready(String)
        case failed
    }

    let id: UUID
    let bytes: Data
    var phase: Phase
}

@MainActor
final class L08PostComposeModel: ObservableObject {
    @Published var text = ""
    @Published private(set) var slots: [L08TalkSlot] = []
    @Published var theme: L08TalkTheme?
    @Published private(set) var themes: CheinLoad<[L08TalkTheme]>?
    @Published private(set) var sending = false
    /// Our own short text for the last refusal (red under the editor).
    @Published var problem: CheinCopy?
    @Published private(set) var posted = 0
    /// The last 发布 was not confirmed: the next one asks first.
    @Published private(set) var unconfirmed = false
    @Published var asksAgain = false

    let clubID: String
    private var scope: String?
    private var uploading = false
    private var themesReading = false

    init(clubID: String) {
        self.clubID = clubID
    }

    var data: L08PostTalkData? { CheinData.resolve(L08PostTalkData.self) }

    var readyPictures: [String] {
        slots.compactMap { (slot: L08TalkSlot) -> String? in
            if case .ready(let url) = slot.phase { return url }
            return nil
        }
    }

    var busyPictures: Bool {
        slots.contains { (slot: L08TalkSlot) -> Bool in slot.phase == .waiting || slot.phase == .uploading }
    }

    var dirty: Bool {
        L08PostTalkRules.asksBeforeClosing(text: text, pictures: slots.count, theme: theme != nil)
    }

    var roomForPictures: Int { max(0, L08PostTalkRules.pictureLimit - slots.count) }

    /// Called when the sheet opens: an answer from an earlier account is dropped from here on.
    func open() {
        guard let data else { return }
        scope = data.talkScope
        if data.themesOpen, themes == nil { readThemes() }
    }

    private func stillCurrent(_ captured: String?) -> Bool {
        guard let data, let captured else { return false }
        return data.talkScope == captured && scope == captured
    }

    func readThemes() {
        guard let data, !themesReading else { return }
        themesReading = true
        themes = .loading
        let captured: String? = scope
        Task { @MainActor in
            let result: CheinLoad<[L08TalkTheme]> = await data.postThemes()
            self.themesReading = false
            guard self.stillCurrent(captured) else { return }
            self.themes = result
        }
    }

    func add(_ pictures: [Data]) {
        for bytes in pictures.prefix(roomForPictures) where !bytes.isEmpty {
            slots.append(L08TalkSlot(id: UUID(), bytes: bytes, phase: .waiting))
        }
        pump()
    }

    func remove(_ id: UUID) {
        guard !sending else { return }
        slots.removeAll { (slot: L08TalkSlot) -> Bool in slot.id == id && slot.phase != .uploading }
    }

    func retry(_ id: UUID) {
        guard let index: Int = slots.firstIndex(where: { (slot: L08TalkSlot) -> Bool in slot.id == id }),
              slots[index].phase == .failed else { return }
        slots[index].phase = .waiting
        pump()
    }

    /// One upload at a time, in the order picked.
    private func pump() {
        guard !uploading, let data,
              let index: Int = slots.firstIndex(where: { (slot: L08TalkSlot) -> Bool in slot.phase == .waiting }) else { return }
        uploading = true
        let id: UUID = slots[index].id
        let bytes: Data = slots[index].bytes
        slots[index].phase = .uploading
        let captured: String? = scope
        let club: String = clubID
        Task { @MainActor in
            let result: L08TalkPicture = await data.uploadPicture(clubID: club, image: bytes)
            self.uploading = false
            guard self.stillCurrent(captured) else { return }
            if let at: Int = self.slots.firstIndex(where: { (slot: L08TalkSlot) -> Bool in slot.id == id }) {
                if case .uploaded(let url) = result {
                    self.slots[at].phase = .ready(url)
                } else {
                    self.slots[at].phase = .failed
                    self.problem = L08PostTalkRules.pictureFailure(result)
                }
            }
            self.pump()
        }
    }

    /// Publishes once; the sheet closes only after the server confirmed it.
    /// After an unconfirmed answer the next one asks first; `again` is the person's yes.
    func publish(again: Bool = false, done: @escaping () -> Void, reload: @escaping () -> Void, signIn: @escaping () -> Void) {
        guard !sending, let data else { return }
        guard data.talkSignedIn else { return signIn() }
        if let problem: CheinCopy = L08PostTalkRules.postProblem(text: text, pictures: readyPictures.count, uploading: busyPictures) {
            self.problem = problem
            return
        }
        if slots.contains(where: { (slot: L08TalkSlot) -> Bool in slot.phase == .failed }) {
            problem = CheinCopy(zh: "请先移除上传失败的图片", en: "Remove the pictures that failed first")
            return
        }
        if unconfirmed, !again {
            asksAgain = true
            return
        }
        let draft = L08TalkDraft(text: L08PostTalkRules.trimmed(text), pictures: readyPictures,
                                 theme: data.themesOpen ? theme : nil)
        let captured: String? = scope
        let club: String = clubID
        sending = true
        problem = nil
        Task { @MainActor in
            let result: L08TalkWrite = await data.publishPost(clubID: club, draft: draft, again: again)
            self.sending = false
            guard self.stillCurrent(captured) else { return }
            if result == .unconfirmed { self.unconfirmed = true } else if result == .done { self.unconfirmed = false }
            switch result {
            case .done:
                self.posted += 1
                done()
                reload()
            case .unconfirmed:
                self.problem = L08PostTalkRules.postFailure(.unconfirmed)
                reload()
            case .signedOut:
                self.problem = L08PostTalkRules.postFailure(.signedOut)
            case .refused, .notSent:
                self.problem = L08PostTalkRules.postFailure(result)
            }
        }
    }
}

/// The club post composer for a live club: text, pictures and a linked theme.
struct L08PostComposeSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @StateObject private var model: L08PostComposeModel
    @State private var asksClose = false
    #if canImport(PhotosUI)
    @State private var picks: [PhotosPickerItem] = []
    #endif
    let close: () -> Void
    let posted: () -> Void
    let reload: () -> Void
    let signIn: () -> Void

    init(clubID: String, close: @escaping () -> Void, posted: @escaping () -> Void, reload: @escaping () -> Void,
         signIn: @escaping () -> Void) {
        _model = StateObject(wrappedValue: L08PostComposeModel(clubID: clubID))
        self.close = close
        self.posted = posted
        self.reload = reload
        self.signIn = signIn
    }

    private var data: L08PostTalkData? { model.data }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    editor
                    if data?.picturesOpen(clubID: model.clubID) == true { pictures }
                    if data?.themesOpen == true { themeRow }
                    if let problem = model.problem {
                        L08Text(copy: problem, style: .footnote, color: CheinColor.destructive)
                            .accessibilityAddTraits(.isStaticText)
                    }
                }
                .padding(CheinSpace.side)
            }
            .background(CheinPaper.ground)
            .navigationTitle(CheinCopy(zh: "发布帖文", en: "New post").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        requestClose()
                    } label: {
                        Text(L08Strings.cancel.text(lang))
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .disabled(model.sending)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        publish()
                    } label: {
                        Group {
                            if model.sending {
                                ProgressView()
                            } else {
                                Text(CheinCopy(zh: "发布", en: "Post").text(lang)).fontWeight(.semibold)
                            }
                        }
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .disabled(model.sending)
                    .accessibilityLabel(Text(CheinCopy(zh: "发布帖文", en: "Publish post").text(lang)))
                }
            }
        }
        .tint(CheinPaper.ink)
        .interactiveDismissDisabled(model.dirty || model.sending)
        .onAppear { model.open() }
        .confirmationDialog(CheinCopy(zh: "再次发布？", en: "Post again?").text(lang), isPresented: $model.asksAgain, titleVisibility: .visible) {
            Button(CheinCopy(zh: "再次发布", en: "Post again").text(lang)) { publish(again: true) }
            Button(L08Strings.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "上一条可能已发布，再次发布可能重复。", en: "The last one may already be there. Posting again may post it twice.").text(lang))
        }
        .confirmationDialog(CheinCopy(zh: "放弃这条帖文？", en: "Discard this post?").text(lang), isPresented: $asksClose,
                            titleVisibility: .visible) {
            Button(CheinCopy(zh: "放弃", en: "Discard").text(lang), role: .destructive) { close() }
            Button(CheinCopy(zh: "继续编辑", en: "Keep editing").text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "已写的内容不会保存。", en: "What you wrote won't be saved.").text(lang))
        }
    }

    private func publish(again: Bool = false) {
        model.publish(again: again, done: { posted(); close() }, reload: reload, signIn: signIn)
    }

    private func requestClose() {
        guard !model.sending else { return }
        if model.dirty { asksClose = true } else { close() }
    }

    private var editor: some View {
        VStack(alignment: .trailing, spacing: CheinRadius.xs) {
            TextField(CheinCopy(zh: "有什么新鲜事？", en: "What's new?").text(lang), text: $model.text, axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink)
                .lineLimit(5...)
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityLabel(Text(CheinCopy(zh: "帖文内容", en: "Post text").text(lang)))
            let count: Int = L08PostTalkRules.trimmed(model.text).count
            Text("\(count)/\(L08PostTalkRules.textLimit)")
                .font(.chein(.caption))
                .monospacedDigit()
                .foregroundStyle(count > L08PostTalkRules.textLimit ? CheinColor.destructive : CheinPaper.ink3)
        }
    }

    private var columns: [GridItem] {
        let count: Int = typeSize.isAccessibilitySize ? 2 : 3
        return Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: count)
    }

    private var pictures: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L08Text(
                copy: CheinCopy(
                    zh: "图片 \(model.slots.count)/\(L08PostTalkRules.pictureLimit)",
                    en: cheinCount(model.slots.count, "picture", "pictures") + " of \(L08PostTalkRules.pictureLimit)"
                ),
                style: .footnote, color: CheinPaper.ink2
            )
            LazyVGrid(columns: columns, spacing: CheinRadius.xs) {
                ForEach(model.slots) { (slot: L08TalkSlot) in
                    tile(slot)
                }
                if model.roomForPictures > 0 && !model.sending { addTile }
            }
        }
    }

    private func tile(_ slot: L08TalkSlot) -> some View {
        ZStack {
            CheinPaper.card
            localPicture(slot.bytes)
            switch slot.phase {
            case .waiting, .uploading:
                Color.black.opacity(0.35)
                ProgressView().tint(Color.white)
            case .failed:
                Color.black.opacity(0.5)
                Button {
                    model.retry(slot.id)
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "重新上传", en: "Upload again").text(lang)))
            case .ready:
                EmptyView()
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if slot.phase != .uploading && !model.sending {
                Button {
                    model.remove(slot.id)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.chein(.body))
                        .foregroundStyle(Color.white, Color.black.opacity(0.6))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "移除图片", en: "Remove picture").text(lang)))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "已选图片", en: "Picked picture").text(lang)))
    }

    @ViewBuilder private func localPicture(_ bytes: Data) -> some View {
        #if canImport(UIKit)
        if let image = UIImage(data: bytes) {
            Image(uiImage: image).resizable().scaledToFill()
        }
        #endif
    }

    @ViewBuilder private var addTile: some View {
        #if canImport(PhotosUI)
        PhotosPicker(selection: $picks, maxSelectionCount: max(1, model.roomForPictures), matching: .images) {
            ZStack {
                CheinPaper.card
                Image(systemName: "plus")
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
        }
        .accessibilityLabel(Text(CheinCopy(zh: "添加图片", en: "Add pictures").text(lang)))
        .onChange(of: picks) { _, items in
            guard !items.isEmpty else { return }
            picks = []
            Task { @MainActor in
                var loaded: [Data] = []
                for item in items {
                    if let bytes: Data = try? await item.loadTransferable(type: Data.self) { loaded.append(bytes) }
                }
                model.add(loaded)
            }
        }
        #endif
    }

    @ViewBuilder private var themeRow: some View {
        switch model.themes ?? .loading {
        case .loading:
            HStack(spacing: CheinRadius.xs) {
                ProgressView()
                L08Text(copy: CheinCopy(zh: "正在读取主题", en: "Loading themes"), style: .footnote, color: CheinPaper.ink2)
            }
            .frame(minHeight: CheinHit.minimum)
        case .failed:
            HStack(spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "主题读取失败", en: "Couldn't load themes"), style: .footnote, color: CheinColor.destructive)
                Spacer(minLength: 0)
                Button {
                    model.readThemes()
                } label: {
                    L08Text(copy: L08Strings.retry, style: .footnote, weight: .semibold)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
            }
        case .empty:
            L08Text(copy: CheinCopy(zh: "暂无可关联的主题", en: "No themes to link"), style: .footnote, color: CheinPaper.ink3)
                .frame(minHeight: CheinHit.minimum, alignment: .leading)
        case .loaded(let rows):
            Menu {
                Button(CheinCopy(zh: "不关联主题", en: "No theme").text(lang)) { model.theme = nil }
                ForEach(rows) { (row: L08TalkTheme) in
                    Button(row.title) { model.theme = row }
                }
            } label: {
                HStack(spacing: CheinSpace.side) {
                    Image(systemName: "link")
                        .foregroundStyle(CheinPaper.ink2)
                    L08Text(copy: CheinCopy(zh: "关联主题", en: "Linked theme"), style: .subhead)
                    Spacer(minLength: CheinRadius.xs)
                    Text(model.theme?.title ?? CheinCopy(zh: "不关联", en: "None").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
            }
            .disabled(model.sending)
            .accessibilityLabel(Text(CheinCopy(zh: "关联主题", en: "Linked theme").text(lang)))
            .accessibilityValue(Text(model.theme?.title ?? CheinCopy(zh: "不关联", en: "None").text(lang)))
        }
    }
}

extension View {
    /// Presents the live club post composer (club-detail hook).
    func l08PostComposer(isPresented: Binding<Bool>, clubID: String, session: L08Session, reload: @escaping () -> Void) -> some View {
        sheet(isPresented: isPresented) {
            L08PostComposeSheet(
                clubID: clubID,
                close: { isPresented.wrappedValue = false },
                posted: { session.say(L08PostTalkRules.postFailure(.done)) },
                reload: reload,
                signIn: {
                    isPresented.wrappedValue = false
                    session.open(CheinLink.to("login"))
                }
            )
            .presentationBackground(CheinPaper.ground)
        }
    }
}
