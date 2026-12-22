import Foundation
import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets
#if canImport(UIKit)
import UIKit
#endif

// Live data for the u3 chat pages (U3ChannelChatView, U3TeamChat). The app registers `U3ChatLiveData`
// (App/CheinDataL06MessagesLive.swift, built on the existing message engine). Nothing here imports Core: the app maps
// its engine values onto the plain values below. With nothing registered the pages keep their sample states
// (previews, CheinHost) or say that messages are unavailable (release).

// MARK: - Values

/// What kind of chat a conversation is. `team`: a team's own chat (no leave, nothing about the game's clues or places).
public enum U3ChatLiveKind: Sendable, Equatable {
    case direct, group, team, system
}

/// The conversation row the chat opens with. Empty `title` = the server sent no name.
public struct U3ChatLiveConversation: Sendable, Equatable {
    public let id: Int
    public let kind: U3ChatLiveKind
    public let title: String
    public let peerID: Int?
    /// nil = the server did not say.
    public let muted: Bool?
    /// The other person's picture (one to one only); an https address the app already accepted, or nil.
    public let avatar: URL?

    public init(id: Int, kind: U3ChatLiveKind, title: String, peerID: Int?, muted: Bool?, avatar: URL? = nil) {
        self.id = id
        self.kind = kind
        self.title = title
        self.peerID = peerID
        self.muted = muted
        self.avatar = avatar
    }
}

/// Who wrote a message. `id == 0` is the system; `isMe` the signed-in person.
public struct U3ChatLiveSender: Sendable, Equatable {
    public let id: Int
    public let name: String
    public let isMe: Bool
    /// The sender's picture; an https address the app already accepted, or nil (the letter shows).
    public let avatar: URL?

    public init(id: Int, name: String, isMe: Bool, avatar: URL? = nil) {
        self.id = id
        self.name = name
        self.isMe = isMe
        self.avatar = avatar
    }
}

/// A card carried by a message. Only what the message itself says; nothing is looked up for it.
/// A place card carries its name and address only, never a point: location cards are GCJ-02 unless they say
/// `coordSystem: WGS84` (the mini-program stores GCJ-02 without a label), and this page draws no map from them;
/// 导航过去 hands Maps the name and address as a search.
public struct U3ChatLiveCard: Sendable, Equatable {
    public enum Kind: Sendable, Equatable { case route, signup, place, other }

    public let kind: Kind
    public let title: String
    public let lines: [String]
    public let topicID: Int?

    public init(kind: Kind, title: String, lines: [String], topicID: Int?) {
        self.kind = kind
        self.title = title
        self.lines = lines
        self.topicID = topicID
    }
}

public enum U3ChatLiveBody: Sendable, Equatable {
    case text(String)
    /// A picture; its bytes come from `U3ChatLiveData.picture(messageID:conversationID:)`.
    case picture
    case card(U3ChatLiveCard)
    /// A group poll; its options and counts come from `U3ChatLiveData.poll(messageID:conversationID:)`.
    case poll(question: String)
    case recalled
    /// The server withheld the content (no text, no sender).
    case withheld
    /// A message type this build does not draw.
    case unsupported
}

public struct U3ChatLiveMessage: Sendable, Equatable, Identifiable {
    public let id: Int
    public let sender: U3ChatLiveSender
    public let body: U3ChatLiveBody
    public let sentAt: Date?

    public init(id: Int, sender: U3ChatLiveSender, body: U3ChatLiveBody, sentAt: Date?) {
        self.id = id
        self.sender = sender
        self.body = body
        self.sentAt = sentAt
    }
}

/// One page of history as the server sent it, oldest first.
public struct U3ChatLivePage: Sendable, Equatable {
    public let messages: [U3ChatLiveMessage]
    public let hasMore: Bool
    /// Either side blocked; nil = not said.
    public let blocked: Bool?
    public let blockedByMe: Bool?

    public init(messages: [U3ChatLiveMessage], hasMore: Bool, blocked: Bool?, blockedByMe: Bool?) {
        self.messages = messages
        self.hasMore = hasMore
        self.blocked = blocked
        self.blockedByMe = blockedByMe
    }
}

public enum U3ChatLiveFailure: Sendable, Equatable {
    case signedOut, missing, closed, denied, network
}

public enum U3ChatLiveRead: Sendable, Equatable {
    case loaded(U3ChatLivePage)
    case failed(U3ChatLiveFailure)
}

/// The answer to one send. Only `.sent` means the server answered with the message.
public enum U3ChatLiveSendResult: Sendable, Equatable {
    case sent(U3ChatLiveMessage)
    /// No answer (timeout, lost connection): it may or may not have arrived. Check before saying anything else.
    case notConfirmed
    /// The server refused it, or it never left the device.
    case failed
    /// The conversation has ended.
    case closed
    /// An earlier message is still open; nothing was sent.
    case busy
}

public struct U3ChatLiveSend: Sendable, Equatable {
    /// The client message id the engine keeps for a retry; nil when nothing left the device.
    public let clientID: String?
    public let result: U3ChatLiveSendResult

    public init(clientID: String?, result: U3ChatLiveSendResult) {
        self.clientID = clientID
        self.result = result
    }
}

/// What this person may do in this chat. Everything off = read only.
public struct U3ChatLiveAllowed: Sendable, Equatable {
    public var send: Bool
    public var poll: Bool
    public var mute: Bool
    public var report: Bool
    public var block: Bool
    public var hide: Bool

    public init(send: Bool, poll: Bool, mute: Bool, report: Bool, block: Bool, hide: Bool) {
        self.send = send
        self.poll = poll
        self.mute = mute
        self.report = report
        self.block = block
        self.hide = hide
    }

    public static let none = U3ChatLiveAllowed(send: false, poll: false, mute: false, report: false, block: false, hide: false)
}

/// The answer to mute, report, block, hide or a new poll.
public enum U3ChatLiveOutcome: Sendable, Equatable {
    /// The server answered and the change is in.
    case done
    /// The server answered, but reading it back shows the change did not land.
    case notApplied
    /// No answer, and no way to check yet.
    case notConfirmed
    case failed
    /// Not offered for this person or this chat.
    case unavailable
}

/// A group poll as the server reads it. `votes == nil` = the results are not visible.
public struct U3ChatLivePoll: Sendable, Equatable {
    public struct Option: Sendable, Equatable {
        public let id: Int
        public let title: String
        public let votes: Int?

        public init(id: Int, title: String, votes: Int?) {
            self.id = id
            self.title = title
            self.votes = votes
        }
    }

    public let messageID: Int
    public let creatorIsMe: Bool
    public let question: String
    public let options: [Option]
    public let myOptionID: Int?
    public let open: Bool
    public let deadline: Date?
    public let canVote: Bool
    public let canClose: Bool

    public init(messageID: Int, creatorIsMe: Bool, question: String, options: [Option], myOptionID: Int?, open: Bool,
                deadline: Date?, canVote: Bool, canClose: Bool) {
        self.messageID = messageID
        self.creatorIsMe = creatorIsMe
        self.question = question
        self.options = options
        self.myOptionID = myOptionID
        self.open = open
        self.deadline = deadline
        self.canVote = canVote
        self.canClose = canClose
    }
}

/// A theme to send as a route card, from the same topic read as the old screen's route picker.
public struct U3ChatLiveRoute: Sendable, Equatable, Identifiable {
    public let topicID: Int
    public let title: String
    /// One line under the name (the theme's place name); empty when the server sent none.
    public let detail: String
    public var id: Int { topicID }

    public init(topicID: Int, title: String, detail: String = "") {
        self.topicID = topicID
        self.title = title
        self.detail = detail
    }
}

/// One page of themes for the route sheet. `nil` from the provider = the read failed.
public struct U3ChatLiveRoutePage: Sendable, Equatable {
    public let routes: [U3ChatLiveRoute]
    public let hasMore: Bool

    public init(routes: [U3ChatLiveRoute], hasMore: Bool) {
        self.routes = routes
        self.hasMore = hasMore
    }
}

/// Something other than text to send. A picture is the one the engine's picker returned (its bytes are only the
/// preview on this device; the engine uploads what it holds). No place: MapKit search gives GCJ-02 in mainland China
/// and the app has no GCJ-02 → WGS84 conversion, which the engine's static location needs.
public enum U3ChatLiveAttachment: Sendable, Equatable {
    case picture(Data)
    case route(U3ChatLiveRoute)
    /// A request the engine still holds from before this page (a voice, file or place from the old screen, say):
    /// it can only be checked again or deleted, never sent as a new one.
    case held(String)
}

/// A request the engines still hold for this chat when the page opens (another visit, or after a restart for the
/// journal-backed ones). The page shows it as a row so it can be checked or deleted, instead of blocking ＋ unseen.
public struct U3ChatLiveHeld: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case text(String)
        /// No bytes any more: drawn as a grey tile with 图片.
        case picture
        case route(U3ChatLiveRoute)
        /// What the old screen sent (voice, file, place…), by a short label.
        case other(String)
    }

    public let clientID: String
    public let kind: Kind
    /// The server refused it, or said it does not have it: 重新发送 / 删除. Otherwise not confirmed: 再查一次.
    public let refused: Bool

    public init(clientID: String, kind: Kind, refused: Bool) {
        self.clientID = clientID
        self.kind = kind
        self.refused = refused
    }
}

/// The engine's photo picker: a picked picture, closed without one, or it could not open (an earlier upload still
/// holds it, or the picker failed).
public enum U3ChatLivePick: Sendable, Equatable {
    case picked(Data)
    case cancelled
    case unavailable
}

/// What ＋ can send in this chat. A team's chat never offers routes.
public struct U3ChatLiveAttach: Sendable, Equatable {
    public var picture: Bool
    public var route: Bool

    public init(picture: Bool, route: Bool) {
        self.picture = picture
        self.route = route
    }

    public static let none = U3ChatLiveAttach(picture: false, route: false)
    var any: Bool { picture || route }
}

/// What the engine's attachment owner holds for a chat, by the client id of its request.
public enum U3ChatLiveEngineHold: Sendable, Equatable {
    case nothing
    case sending(clientID: String?)
    /// Acknowledged; the client id the provider sent it with, nil when it does not know.
    case sent(clientID: String?)
    case unknown(clientID: String)
    case refused(clientID: String)
}

/// What a retry does: the engine's state counts only when it is about the same request.
public enum U3ChatLiveRetryStep: Sendable, Equatable {
    /// The engine answered for this very request: it was sent.
    case answerSent
    /// This request is still running: change nothing.
    case wait
    /// No answer for this request: read the receipt, send again only on a miss.
    case check
    /// The server refused this request: the engine may send the same one again.
    case resendRefused
    /// The engine holds another request, or none: nothing it says is about this message.
    case notHeld
}

/// Who lets go of a refused attachment request (`U3ChatLiveData.letGo`).
public enum U3ChatLiveLetGoStep: Sendable, Equatable {
    /// The engine does not hold this id any more: nothing to let go, the row can go.
    case nothingHeld
    /// This request is still running: not now.
    case busy
    /// The send owner lets go (`discardRefusedSend`).
    case sendOwner
    /// The upload owner holds its own reservation for it and lets go of both (`discardRefused`).
    case uploadOwner
}

public enum U3ChatLiveRetryDecision {
    public static func letGo(asked: String, held: U3ChatLiveEngineHold, uploadHoldsOwn: Bool) -> U3ChatLiveLetGoStep {
        switch held {
        case .sending(let id?) where id == asked: return .busy
        case .refused(let id) where id == asked, .unknown(let id) where id == asked:
            return uploadHoldsOwn ? .uploadOwner : .sendOwner
        default: return .nothingHeld
        }
    }

    /// `asked`: the row's client id. Never answers with another message as this one.
    public static func step(asked: String, held: U3ChatLiveEngineHold) -> U3ChatLiveRetryStep {
        switch held {
        case .sent(let id?) where id == asked: return .answerSent
        case .sending(let id?) where id == asked: return .wait
        case .unknown(let id) where id == asked: return .check
        case .refused(let id) where id == asked: return .resendRefused
        default: return .notHeld
        }
    }
}

// MARK: - Provider

@MainActor
public protocol U3ChatLiveData: AnyObject {
    var isSignedIn: Bool { get }
    /// The view identity of the session's reads. It also changes while the same person stays signed in (a renewed
    /// read approval, every hour): then the page reads again quietly and keeps what it holds.
    var sessionKey: String { get }
    /// Who is signed in; empty when nobody is. Only a change of this ends the page (signed out or another account).
    var accountKey: String { get }

    /// The conversation row, or nil when the list does not have it (the chat still opens as one to one).
    func conversation(id: Int) async -> U3ChatLiveConversation?
    /// The newest page. `fresh`: start over (first open, retry); otherwise a quiet re-read for new messages.
    func latest(conversationID: Int, fresh: Bool) async -> U3ChatLiveRead
    /// The page before the oldest one loaded.
    func older(conversationID: Int) async -> U3ChatLiveRead
    func allowed(conversationID: Int, kind: U3ChatLiveKind) -> U3ChatLiveAllowed

    func send(text: String, conversationID: Int) async -> U3ChatLiveSend
    /// Same client message id: the engine reads the receipt first and sends again only when it was not found.
    /// `refused`: the row failed (the server refused it, so it was never stored). Only then may a message whose id the
    /// engine no longer holds go out as a new message (`text`, new id); a not confirmed one stays not confirmed.
    func retry(clientID: String, text: String, refused: Bool, conversationID: Int) async -> U3ChatLiveSend

    /// Silent: no answer is shown either way. `afterNewMessages`: a re-read just brought someone else's message, so
    /// the list's unread count is out of date and must not stop the mark.
    func markRead(conversationID: Int, afterNewMessages: Bool) async
    func setMuted(_ muted: Bool, conversationID: Int) async -> U3ChatLiveOutcome
    /// `messageID` nil: the latest message someone else sent.
    func report(messageID: Int?, conversationID: Int) async -> U3ChatLiveOutcome
    func setBlocked(_ blocked: Bool, conversationID: Int) async -> U3ChatLiveOutcome
    /// Hides the chat from this person's list only; the next message brings it back.
    func hide(conversationID: Int) async -> U3ChatLiveOutcome

    func poll(messageID: Int, conversationID: Int) async -> U3ChatLivePoll?
    /// The poll as read after the server answered; nil = it did not go through.
    func vote(optionID: Int, messageID: Int, conversationID: Int) async -> U3ChatLivePoll?
    func closePoll(messageID: Int, conversationID: Int) async -> U3ChatLivePoll?
    func createPoll(question: String, options: [String], deadline: Date?, conversationID: Int) async -> U3ChatLiveOutcome

    func picture(messageID: Int, conversationID: Int) async -> Data?

    /// What ＋ can send here (the engine's grants). `kind == .team` never offers a route.
    func attach(conversationID: Int, kind: U3ChatLiveKind) -> U3ChatLiveAttach
    /// Opens the engine's own photo picker. The picked bytes (for the preview), or nil when cancelled or refused.
    func pickPicture(conversationID: Int) async -> U3ChatLivePick
    /// Themes for the route sheet (`page` from 1), the same read as the old screen's route picker. nil = failed.
    func routes(keyword: String, page: Int, conversationID: Int) async -> U3ChatLiveRoutePage?
    /// What the engines still hold for this chat (unanswered or refused requests), read when the page opens.
    func held(conversationID: Int) -> [U3ChatLiveHeld]
    /// Lets the engine go of a refused attachment request (`discardRefusedSend`): nothing is sent. False = it holds on.
    func letGo(clientID: String, conversationID: Int) -> Bool
    /// Sends a picture (the one just picked) or a route through the engine.
    func send(_ attachment: U3ChatLiveAttachment, conversationID: Int) async -> U3ChatLiveSend
    /// The engine's own retry for an attachment: it checks the receipt first and sends the same request again only
    /// when the server did not get it. `refused`: the row failed. The engine's state counts only for this client id
    /// (`U3ChatLiveRetryDecision`); a refused route the engine no longer holds goes out as new (`attachment`).
    func retryAttachment(clientID: String, attachment: U3ChatLiveAttachment, refused: Bool, conversationID: Int) async -> U3ChatLiveSend
}

@MainActor
public enum U3ChatLive {
    public static var data: (any U3ChatLiveData)? { CheinData.resolve((any U3ChatLiveData).self) }

    static let prefix = "live-"
    static let picturePrefix = "live-picture:"
    /// A live card has no bundled cover.
    static let noCover = "live-none"

    static func bubbleID(_ id: Int) -> String { "live-\(id)" }

    static func serverID(_ bubbleID: String) -> Int? {
        guard bubbleID.hasPrefix(prefix) else { return nil }
        return Int(bubbleID.dropFirst(prefix.count))
    }

    static func pollItemID(_ messageID: Int) -> String { "live-poll-\(messageID)" }

    static func pollMessageID(_ itemID: String) -> Int? {
        guard itemID.hasPrefix("live-poll-") else { return nil }
        return Int(itemID.dropFirst("live-poll-".count))
    }

    static func picturePath(conversationID: Int, messageID: Int) -> String { "\(picturePrefix)\(conversationID):\(messageID)" }

    static let localPicturePrefix = "live-local-picture:"
    static func localPicturePath(_ localID: String) -> String { localPicturePrefix + localID }

    static func pictureIDs(_ path: String) -> (conversation: Int, message: Int)? {
        guard path.hasPrefix(picturePrefix) else { return nil }
        let parts = path.dropFirst(picturePrefix.count).split(separator: ":")
        guard parts.count == 2, let conversation = Int(parts[0]), let message = Int(parts[1]), conversation > 0, message > 0 else { return nil }
        return (conversation, message)
    }

    /// The cover of a route card: the lane's bundled cover for sample topics, none for a live message.
    static func cover(_ bubble: L06Bubble) -> String {
        if bubble.id.hasPrefix(prefix) { return noCover }
        return L06ChatPhoto.topicCovers[bubble.topicID ?? ""] ?? "fe-night.jpg"
    }

    /// The page for a live conversation from the 消息 list, or nil when the live chat is not registered
    /// (the catalog then keeps the old screen).
    public static func entry(conversationID: Int) -> AnyView? {
        guard conversationID > 0, let live = U3ChatLive.data, live.isSignedIn else { return nil }
        return AnyView(U3ChatLiveEntry(conversationID: conversationID))
    }

    static func route(conversationID: Int, kind: U3ChatLiveKind) -> L06Route {
        var params: [String: String] = ["conversation": String(conversationID)]
        if kind == .team { params["team"] = "1" }
        let room = kind == .group || kind == .team
        return L06Route(pageID: room ? "channel-chat" : "im-chat", state: "normal", params: params)
    }
}

/// Names the server sent, by the chat's author id (`u<member id>`). Written on the main actor while mapping.
enum U3ChatLiveNames {
    nonisolated(unsafe) static var table: [String: String] = [:]
    /// People's pictures by author id; https only. Cleared with the names at sign-out.
    nonisolated(unsafe) static var pictures: [String: URL] = [:]

    static func picture(_ id: String) -> URL? { pictures[id] }

    static func setPicture(_ url: URL?, for id: String) {
        guard let url, url.scheme?.lowercased() == "https", url.host?.isEmpty == false else { return }
        pictures[id] = url
    }

    static func name(_ id: String) -> String? {
        guard let value = table[id], !value.isEmpty else { return nil }
        return value
    }

    static func letter(_ id: String) -> String? { name(id).map { String($0.prefix(1)) } }

    static func clear() {
        table = [:]
        pictures = [:]
        localPictures = [:]
    }

    /// Pictures written on this device and not answered yet, by local id (the preview while sending).
    nonisolated(unsafe) static var localPictures: [String: Data] = [:]
}

/// Opens a live conversation once its kind is known (a group opens the group chat).
@MainActor
struct U3ChatLiveEntry: View {
    let conversationID: Int
    @State private var kind: U3ChatLiveKind?

    var body: some View {
        Group {
            if let kind {
                U3ChannelChatView(kind: kind == .group || kind == .team ? .room : .direct,
                                  route: U3ChatLive.route(conversationID: conversationID, kind: kind))
            } else {
                U3ChannelChatDirectSkeleton()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CheinColor.ground.ignoresSafeArea())
            }
        }
        .task(id: conversationID) {
            guard kind == nil else { return }
            let row = await U3ChatLive.data?.conversation(id: conversationID)
            kind = row?.kind ?? .direct
        }
    }
}

/// A picture in a chat: a live message's picture is read through the engine; anything else is a bundled path.
struct U3ChatLivePhoto: View {
    let path: String
    var mode: ContentMode = .fill
    #if canImport(UIKit)
    @State private var image: UIImage?
    #endif
    @State private var missing = false

    var body: some View {
        if path == U3ChatLive.noCover {
            CheinColor.raised.accessibilityHidden(true)
        } else if path.hasPrefix(U3ChatLive.localPicturePrefix) {
            // A picture written here and not answered yet: the picked bytes.
            ZStack {
                CheinColor.raised
                #if canImport(UIKit)
                if let bytes = U3ChatLiveNames.localPictures[String(path.dropFirst(U3ChatLive.localPicturePrefix.count))],
                   let picked = UIImage(data: bytes) {
                    Color.clear.overlay { Image(uiImage: picked).resizable().aspectRatio(contentMode: mode) }.clipped()
                }
                #endif
            }
            .accessibilityHidden(true)
        } else if let ids = U3ChatLive.pictureIDs(path) {
            ZStack {
                CheinColor.raised
                #if canImport(UIKit)
                if let image {
                    Color.clear.overlay { Image(uiImage: image).resizable().aspectRatio(contentMode: mode) }.clipped()
                } else if missing {
                    Image(systemName: "photo").foregroundStyle(CheinColor.textTertiary)
                } else {
                    ProgressView()
                }
                #endif
            }
            .accessibilityHidden(true)
            .task(id: path) {
                let bytes = await U3ChatLive.data?.picture(messageID: ids.message, conversationID: ids.conversation)
                #if canImport(UIKit)
                if let bytes, let decoded = UIImage(data: bytes) { image = decoded } else { missing = true }
                #else
                missing = bytes == nil
                #endif
            }
        } else {
            L06ChatPhoto(path: path, mode: mode)
        }
    }
}

/// The lane's route sheet with live rows: search, loading, empty, error with 重试, more. A tap sends and closes.
struct U3ChatLiveRouteList: View {
    @Environment(\.cheinLang) private var lang
    let load: @MainActor (_ keyword: String, _ page: Int) async -> U3ChatLiveRoutePage?
    let choose: (U3ChatLiveRoute) -> Void

    @State private var query = ""
    @State private var rows: [U3ChatLiveRoute] = []
    @State private var nextPage = 1
    @State private var hasMore = false
    @State private var loading = false
    @State private var failed = false
    @State private var loaded = false

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        List {
            ForEach(rows) { row in
                Button { choose(row) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title).font(.chein(.body))
                        if !row.detail.isEmpty {
                            Text(row.detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityHint(t("发送这条路线", "Sends this route"))
            }
            if hasMore, !failed {
                Button { Task { await read(reset: false) } } label: {
                    HStack(spacing: 6) {
                        if loading { ProgressView().controlSize(.small) }
                        Text(t("加载更多", "Load more"))
                    }
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .disabled(loading)
            }
        }
        .cheinListSkin()
        .searchable(text: $query, prompt: t("搜索路线", "Search routes"))
        .overlay {
            if rows.isEmpty {
                if loading {
                    ProgressView()
                } else if failed {
                    ContentUnavailableView {
                        Label(t("路线没有加载", "Routes didn't load"), systemImage: "map")
                    } actions: {
                        Button(t("重试", "Try again")) { Task { await read(reset: true) } }
                            .buttonStyle(CheinButtonStyle(.primary))
                    }
                } else if loaded {
                    if query.isEmpty {
                        ContentUnavailableView(t("还没有路线", "No routes yet"), systemImage: "map")
                    } else {
                        ContentUnavailableView.search(text: query)
                    }
                }
            }
        }
        .task(id: query) {
            // A short pause while typing, then one read from the first page.
            if !query.isEmpty { try? await Task.sleep(for: .milliseconds(350)) }
            guard !Task.isCancelled else { return }
            await read(reset: true)
        }
    }

    private func read(reset: Bool) async {
        if reset {
            nextPage = 1
            hasMore = false
        }
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let page = nextPage
        loading = true
        failed = false
        let answer = await load(keyword, page)
        // A newer search replaced this one.
        guard !Task.isCancelled, keyword == query.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        loading = false
        loaded = true
        guard let answer else {
            failed = true
            if reset { rows = [] }
            return
        }
        if reset { rows = [] }
        let known = Set(rows.map(\.topicID))
        rows += answer.routes.filter { $0.topicID > 0 && !known.contains($0.topicID) }
        hasMore = answer.hasMore
        nextPage = page + 1
    }
}

/// One picture of the chat for the viewer: the bubble id and its picture path.
struct U3ChatLivePictureRef: Identifiable, Equatable {
    let id: String
    let path: String
}

/// Full-screen pictures of a live chat: swipe between them, close in the bar. The lane's own viewer draws bundled
/// pictures only, so a live chat uses this one.
struct U3ChatLiveViewer: View {
    @Environment(\.cheinLang) private var lang
    let paths: [U3ChatLivePictureRef]
    @State var current: String
    /// A picture that got its server id while open (local id → `live-40`): where `current` moves to.
    var follow: (String) -> String = { $0 }
    let close: () -> Void

    var body: some View {
        CheinNavigationRoot {
            TabView(selection: $current) {
                ForEach(paths) { item in
                    U3ChatLivePhoto(path: item.path, mode: .fit)
                        .tag(item.id)
                        .accessibilityLabel(lang == .en ? "Photo" : "图片")
                }
            }
            .tabViewStyle(.page(indexDisplayMode: paths.count > 1 ? .automatic : .never))
            .onChange(of: paths) { _, now in
                guard !now.contains(where: { $0.id == current }) else { return }
                let moved = follow(current)
                if now.contains(where: { $0.id == moved }) { current = moved }
            }
            .background(CheinColor.ground.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang == .en ? "Close" : "关闭", action: close)
                }
            }
        }
    }

    private var title: String {
        guard let index = paths.firstIndex(where: { $0.id == current }), paths.count > 1 else { return "" }
        return "\(index + 1) / \(paths.count)"
    }
}

// MARK: - Store

/// One live conversation for the u3 chat. It keeps the server's messages and this device's unsent ones, and writes
/// them into the page's existing chat model (`L06ChatBox`), so the layout draws live values the way it draws samples.
@MainActor
final class U3ChatLiveStore: ObservableObject {
    enum Phase: Equatable { case idle, loading, ready, failed(U3ChatLiveFailure), signedOut }
    enum SendState: Equatable { case sending, notConfirmed, failed }
    enum Merge { case replace, latest, older }

    /// A message written here that the server has not answered for yet.
    struct Pending: Equatable {
        let localID: String
        var clientID: String?
        let text: String
        var state: SendState
        let at: Date
        /// nil: a text message.
        var attachment: U3ChatLiveAttachment? = nil
    }

    let conversationID: Int
    let data: (any U3ChatLiveData)?
    private let hint: U3ChatLiveKind?

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var conversation: U3ChatLiveConversation?
    @Published private(set) var messages: [U3ChatLiveMessage] = []
    @Published private(set) var pending: [Pending] = []
    @Published private(set) var hasMore = false
    @Published private(set) var loadingOlder = false
    @Published private(set) var olderFailed = false
    @Published private(set) var allowed = U3ChatLiveAllowed.none
    /// What ＋ can send (pictures, places, routes); polls are `allowed.poll`.
    @Published private(set) var attach = U3ChatLiveAttach.none
    @Published private(set) var polls: [Int: U3ChatLivePoll] = [:]
    @Published private(set) var blocked: Bool?
    @Published private(set) var blockedByMe: Bool?
    @Published private(set) var muted = false
    @Published private(set) var ended = false
    /// A write (mute, block, vote…) is waiting for the server.
    @Published private(set) var busy = false

    /// How long a send may stay `sending` before it shows as not confirmed. The answer still counts when it comes.
    var sendTimeout: Duration = .seconds(20)
    var now: () -> Date = { Date() }

    private var sessionKey: String?
    private var accountKey: String?
    /// A quiet re-open after a renewed session key is running.
    private var renewing = false
    /// When the newest page was last read (open or re-read).
    private(set) var lastRead: Date?
    /// False while the page is mounted off screen: no re-read and no read mark.
    private(set) var visible = true
    /// A read mark held back while off screen; sent when the page shows. `afterNew`: a re-read brought news.
    private var owedRead: Bool?
    private var serial = 0
    /// Polls read (or being read). An id leaves this set when its read failed, so the next re-read tries again.
    private var pollReads: Set<Int> = []
    /// Open polls being read again right now.
    private var pollRefreshes: Set<Int> = []
    /// Successful quiet re-reads; open polls are read again with every fourth one.
    private var rereads = 0
    static let pollRefreshEvery = 4
    /// Local ids whose send or retry request is still running. While one runs, a retry changes nothing.
    private var inFlight: Set<String> = []
    private weak var box: L06ChatBox?

    init(conversationID: Int, data: (any U3ChatLiveData)?, kind: U3ChatLiveKind? = nil) {
        self.conversationID = conversationID
        self.data = data
        hint = kind
    }

    /// From the page's route: `conversation` (a server id) and, for a team's chat, `team`.
    convenience init(route: L06Route) {
        let id = route.params["conversation"].flatMap { Int($0) } ?? 0
        let kind: U3ChatLiveKind? = route.params["team"] != nil ? .team : (route.pageID == "channel-chat" ? .group : nil)
        self.init(conversationID: id, data: id > 0 ? U3ChatLive.data : nil, kind: kind)
    }

    /// True for a real conversation with the live chat registered. Off, the page keeps its sample or unavailable state.
    var isOn: Bool { data != nil && conversationID > 0 }

    var kind: U3ChatLiveKind {
        if hint == .team { return .team }
        return conversation?.kind ?? hint ?? .direct
    }

    var title: CheinCopy {
        if let name = conversation?.title.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return CheinCopy(zh: name, en: name)
        }
        switch kind {
        case .direct: return CheinCopy(zh: "聊天", en: "Chat")
        case .group: return CheinCopy(zh: "群聊", en: "Group chat")
        case .team: return CheinCopy(zh: "队伍聊天", en: "Team chat")
        case .system: return CheinCopy(zh: "城瘾小助手", en: "Chein Assistant")
        }
    }

    /// The author id the page uses for the group's own picture.
    var groupFaceID: String { "live-group-\(conversationID)" }

    /// The line that replaces the composer, or nil.
    var readOnlyLine: CheinCopy? {
        guard phase == .ready else { return nil }
        if ended { return kind == .direct ? CheinCopy(zh: "这个组局已结束", en: "This meetup has ended") : CheinCopy(zh: "聊天已结束，只能查看", en: "This chat has ended. Read only") }
        if kind == .direct, blocked == true, blockedByMe != true {
            return CheinCopy(zh: "对方暂时不能接收你的消息", en: "They can't receive your messages right now")
        }
        if blockedByMe == true { return nil }
        if kind != .system, !allowed.send {
            return CheinCopy(zh: "暂时不能在这里发消息", en: "You can't send messages here right now")
        }
        return nil
    }

    func attach(_ box: L06ChatBox) {
        self.box = box
        push()
    }

    // MARK: Reading

    func open() async {
        guard let data, conversationID > 0 else { return }
        guard data.isSignedIn else { stop(); return }
        sessionKey = data.sessionKey
        accountKey = data.accountKey
        phase = .loading
        olderFailed = false
        push()
        // Read on every open: unread and muted are the list's current values, not the ones from an earlier visit.
        let row = await data.conversation(id: conversationID)
        guard current() else { return }
        if let row { conversation = row }
        if let value = conversation?.muted { muted = value }
        allowed = data.allowed(conversationID: conversationID, kind: kind)
        var offers = allowed.send ? data.attach(conversationID: conversationID, kind: kind) : .none
        // A team's chat sits beside the game: nothing about places or routes goes out from here.
        if kind == .team { offers.route = false }
        attach = offers
        let read = await data.latest(conversationID: conversationID, fresh: true)
        guard current() else { return }
        switch read {
        case .loaded(let page):
            lastRead = now()
            apply(page, mode: .replace)
            phase = .ready
            restoreHeld()
            push()
            readPolls()
            await markRead(afterNewMessages: false)
        case .failed(let failure):
            messages = []
            phase = failure == .signedOut ? .signedOut : .failed(failure)
            push()
        }
    }

    /// Requests the engines still hold become rows again (once per client id), so they can be checked or deleted.
    private func restoreHeld() {
        guard let data else { return }
        let known = Set(pending.compactMap(\.clientID))
        for item in data.held(conversationID: conversationID) where !known.contains(item.clientID) {
            serial += 1
            let localID = "live-local-\(serial)"
            let text: String
            let attachment: U3ChatLiveAttachment?
            switch item.kind {
            case .text(let value): text = value; attachment = nil
            case .picture: text = ""; attachment = .picture(Data())
            case .route(let route): text = ""; attachment = .route(route)
            case .other(let label): text = label; attachment = .held(label)
            }
            pending.append(Pending(localID: localID, clientID: item.clientID, text: text,
                                   state: item.refused ? .failed : .notConfirmed, at: now(), attachment: attachment))
        }
    }

    /// The old screen's way of getting new messages: the newest page every `interval` while the page is visible and
    /// the app is active (the caller's task is cancelled otherwise), backing off 1, 3 and 7 ticks after failures.
    /// Coming back (a swipe back, the app active again) with a read older than one interval reads first, then sleeps.
    func pollWhileVisible(interval: Duration = .seconds(8)) async {
        var skip = 0
        var failures = 0
        let parts = interval.components
        let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
        var readFirst = lastRead.map { now().timeIntervalSince($0) >= seconds } ?? true
        while !Task.isCancelled {
            if readFirst { readFirst = false } else { try? await Task.sleep(for: interval) }
            guard !Task.isCancelled, current(), visible else { return }
            guard phase == .ready, !loadingOlder, !pending.contains(where: { $0.state == .sending }) else { continue }
            if skip > 0 { skip -= 1; continue }
            if await refreshLatest() {
                failures = 0
            } else {
                failures = min(failures + 1, 3)
                skip = (1 << failures) - 1
            }
        }
    }

    /// One quiet re-read. A failure keeps what is on screen.
    @discardableResult
    func refreshLatest() async -> Bool {
        guard let data, current() else { return false }
        let read = await data.latest(conversationID: conversationID, fresh: false)
        guard current() else { return false }
        switch read {
        case .loaded(let page):
            lastRead = now()
            let known = Set(messages.map(\.id))
            apply(page, mode: .latest)
            push()
            rereads += 1
            // Other people's votes: open polls are read again with every fourth re-read.
            readPolls(refreshOpen: rereads % Self.pollRefreshEvery == 0)
            // Someone else's new message is on screen: mark read again, once for this re-read.
            if page.messages.contains(where: { !known.contains($0.id) && !$0.sender.isMe }) {
                await markRead(afterNewMessages: true)
            }
            return true
        case .failed(let failure):
            if failure == .signedOut { stop() }
            if failure == .closed { ended = true; push() }
            return false
        }
    }

    func setVisible(_ value: Bool) {
        guard visible != value else { return }
        visible = value
        guard value, let owed = owedRead, phase == .ready else { return }
        owedRead = nil
        Task { @MainActor [weak self] in await self?.markRead(afterNewMessages: owed) }
    }

    /// Silent. Off screen it is held back until the page shows.
    private func markRead(afterNewMessages: Bool) async {
        guard let data, current() else { return }
        guard visible else {
            owedRead = (owedRead ?? false) || afterNewMessages
            return
        }
        await data.markRead(conversationID: conversationID, afterNewMessages: afterNewMessages)
    }

    func loadOlder() async {
        guard let data, phase == .ready, hasMore, !loadingOlder, current() else { return }
        loadingOlder = true
        olderFailed = false
        push()
        let read = await data.older(conversationID: conversationID)
        loadingOlder = false
        guard current() else { return }
        switch read {
        case .loaded(let page):
            apply(page, mode: .older)
            readPolls()
        case .failed(let failure):
            if failure == .signedOut { stop(); return }
            olderFailed = true
        }
        push()
    }

    private func apply(_ page: U3ChatLivePage, mode: Merge) {
        let before = messages.isEmpty
        messages = Self.merged(messages, page.messages, mode: mode)
        switch mode {
        case .replace:
            hasMore = page.hasMore
        case .older:
            hasMore = page.hasMore
        case .latest:
            if before { hasMore = page.hasMore }
        }
        if mode != .older {
            blocked = page.blocked
            blockedByMe = page.blockedByMe
        }
        for message in page.messages where message.sender.id > 0 {
            let author = Self.author(message.sender, kind: kind)
            if !message.sender.name.isEmpty { U3ChatLiveNames.table[author] = message.sender.name }
            U3ChatLiveNames.setPicture(message.sender.avatar, for: author)
        }
    }

    /// Server order is kept; one row per id, the newer copy wins. Older pages never replace a row on screen.
    static func merged(_ existing: [U3ChatLiveMessage], _ incoming: [U3ChatLiveMessage], mode: Merge) -> [U3ChatLiveMessage] {
        let fresh = unique(incoming)
        let ids = Set(fresh.map(\.id))
        switch mode {
        case .replace:
            return fresh
        case .latest:
            guard !fresh.isEmpty, let top = fresh.map(\.id).max() else { return existing }
            // A read that started before a send and ended after it: rows newer than the page stay after it.
            let rest = existing.filter { !ids.contains($0.id) }
            return rest.filter { $0.id <= top } + fresh + rest.filter { $0.id > top }
        case .older:
            let known = Set(existing.map(\.id))
            return fresh.filter { !known.contains($0.id) } + existing
        }
    }

    static func unique(_ values: [U3ChatLiveMessage]) -> [U3ChatLiveMessage] {
        var out: [U3ChatLiveMessage] = []
        var at: [Int: Int] = [:]
        for value in values {
            if let index = at[value.id] { out[index] = value } else { at[value.id] = out.count; out.append(value) }
        }
        return out
    }

    private func current() -> Bool {
        guard let data else { return false }
        // Signed out, or another account: the page ends.
        guard data.isSignedIn, accountKey == nil || data.accountKey == accountKey else {
            stop()
            return false
        }
        // The same person with a renewed session key: read again quietly, keep the unsent rows.
        if let key = sessionKey, data.sessionKey != key {
            sessionKey = data.sessionKey
            renewQuietly()
        }
        return true
    }

    /// A renewed read approval for the same account: the newest page again, nothing on screen goes away.
    private func renewQuietly() {
        guard !renewing, phase == .ready, let data else { return }
        renewing = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            let read = await data.latest(conversationID: self.conversationID, fresh: true)
            self.renewing = false
            guard self.current(), case .loaded(let page) = read else { return }
            self.lastRead = self.now()
            self.apply(page, mode: .latest)
            self.push()
        }
    }

    /// Signed out or another account: drop everything this page holds.
    func stop() {
        phase = .signedOut
        messages = []
        pending = []
        renamed = [:]
        polls = [:]
        pollReads = []
        pollRefreshes = []
        rereads = 0
        owedRead = nil
        allowed = .none
        attach = .none
        U3ChatLiveNames.clear()
        push()
    }

    // MARK: Sending

    /// Shows the message at once as sending; it counts as sent only with the server's answer. Returns nil when it
    /// could not start (nothing written, not allowed, not ready).
    @discardableResult
    func send(_ raw: String) async -> U3ChatLiveSendResult? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data, !text.isEmpty, phase == .ready, allowed.send, !ended, current() else { return nil }
        // The engine keeps one open message per chat: the next one waits while one is sending or not confirmed.
        // A failed (refused) message does not block: the server never stored it.
        guard !pending.contains(where: { $0.state != .failed }) else { return .busy }
        serial += 1
        let localID = "live-local-\(serial)"
        pending.append(Pending(localID: localID, clientID: nil, text: text, state: .sending, at: now()))
        push()
        let answer = await withTimeout(localID) { await data.send(text: text, conversationID: self.conversationID) }
        guard current() else { return nil }
        settle(localID, clientID: answer.clientID, result: answer.result)
        return answer.result
    }

    /// The engine's photo picker, then the picture is sent like a message: sending at once, sent with the answer.
    @discardableResult
    func sendPicture() async -> U3ChatLiveSendResult? {
        guard let data, attach.picture, phase == .ready, !ended, current() else { return nil }
        guard !pending.contains(where: { $0.state != .failed }) else { return .busy }
        let pick = await data.pickPicture(conversationID: conversationID)
        guard current() else { return nil }
        pickUnavailable = pick == .unavailable
        guard case .picked(let bytes) = pick else { return nil }
        return await sendAttachment(.picture(bytes))
    }

    /// A picture or a route. The same rules as text: one open message, sending until the server answered.
    @discardableResult
    func sendAttachment(_ attachment: U3ChatLiveAttachment) async -> U3ChatLiveSendResult? {
        guard let data, phase == .ready, allowed.send, !ended, current() else { return nil }
        switch attachment {
        case .picture: guard attach.picture else { return nil }
        case .route: guard attach.route, kind != .team else { return nil }
        case .held: return nil
        }
        guard !pending.contains(where: { $0.state != .failed }) else { return .busy }
        serial += 1
        let localID = "live-local-\(serial)"
        if case .picture(let bytes) = attachment { U3ChatLiveNames.localPictures[localID] = bytes }
        pending.append(Pending(localID: localID, clientID: nil, text: "", state: .sending, at: now(), attachment: attachment))
        push()
        let answer = await withTimeout(localID) { await data.send(attachment, conversationID: self.conversationID) }
        guard current() else { return nil }
        settle(localID, clientID: answer.clientID, result: answer.result)
        return answer.result
    }

    /// A not confirmed or failed message, sent again with the same client message id (the engine checks first).
    func retry(_ localID: String) async {
        guard let data, let index = pending.firstIndex(where: { $0.localID == localID }), pending[index].state != .sending, current() else { return }
        // The first request (or an earlier retry) is still running: it decides. The row stays as it is.
        guard !inFlight.contains(localID) else { return }
        let row = pending[index]
        pending[index].state = .sending
        push()
        let answer: U3ChatLiveSend
        if let attachment = row.attachment {
            if let clientID = row.clientID {
                answer = await withTimeout(localID) {
                    await data.retryAttachment(clientID: clientID, attachment: attachment, refused: row.state == .failed,
                                               conversationID: self.conversationID)
                }
            } else {
                // Nothing left the device the first time.
                answer = await withTimeout(localID) { await data.send(attachment, conversationID: self.conversationID) }
            }
        } else if let clientID = row.clientID {
            answer = await withTimeout(localID) {
                await data.retry(clientID: clientID, text: row.text, refused: row.state == .failed, conversationID: self.conversationID)
            }
        } else {
            // Nothing left the device the first time: this is the first real send.
            answer = await withTimeout(localID) { await data.send(text: row.text, conversationID: self.conversationID) }
        }
        guard current() else { return }
        settle(localID, clientID: answer.clientID, result: answer.result, before: row.state)
    }

    /// Only a failed message can be taken off the screen; a not confirmed one may still arrive. (A failed picture is
    /// not retried: see `needsChoosingAgain`.)
    @discardableResult
    func discard(_ localID: String) -> Bool {
        guard let index = pending.firstIndex(where: { $0.localID == localID }), canDiscard(localID) else { return false }
        // A refused attachment request: the engine lets go first (nothing is sent), or the row stays.
        if pending[index].attachment != nil, let clientID = pending[index].clientID {
            guard let data, data.letGo(clientID: clientID, conversationID: conversationID) else { return false }
        }
        pending.remove(at: index)
        U3ChatLiveNames.localPictures[localID] = nil
        push()
        return true
    }

    func sendState(_ localID: String) -> SendState? { pending.first { $0.localID == localID }?.state }

    /// A failed row can go. For a refused attachment request the engine lets go of it first (`letGo`).
    func canDiscard(_ localID: String) -> Bool {
        guard let row = pending.first(where: { $0.localID == localID }) else { return false }
        return row.state == .failed
    }

    /// The last photo picker could not open (the page says so; a cancelled one says nothing).
    private(set) var pickUnavailable = false

    /// The server bubble id a local picture became once sent (for the open viewer).
    private(set) var renamed: [String: String] = [:]

    /// Where an open viewer's picture is now: a sent local picture has its server id.
    func pictureID(following id: String) -> String { renamed[id] ?? id }

    /// A failed picture that never became a request (the upload failed): it can only be chosen again or deleted.
    func needsChoosingAgain(_ localID: String) -> Bool {
        guard let row = pending.first(where: { $0.localID == localID }), row.state == .failed, row.clientID == nil,
              case .picture? = row.attachment else { return false }
        return true
    }

    /// 重新选一张: the engine's picker again; a new pick replaces the failed row, a cancelled one keeps it.
    @discardableResult
    func chooseAgain(_ localID: String) async -> U3ChatLiveSendResult? {
        guard needsChoosingAgain(localID), let data, attach.picture, phase == .ready, !ended, current() else { return nil }
        guard !pending.contains(where: { $0.state != .failed }) else { return .busy }
        let pick = await data.pickPicture(conversationID: conversationID)
        guard current() else { return nil }
        pickUnavailable = pick == .unavailable
        guard case .picked(let bytes) = pick else { return nil }
        discard(localID)
        return await sendAttachment(.picture(bytes))
    }

    private func withTimeout<Value>(_ localID: String, _ work: @escaping @MainActor () async -> Value) async -> Value {
        inFlight.insert(localID)
        defer { inFlight.remove(localID) }
        let limit = sendTimeout
        let watch = Task { @MainActor [weak self] in
            try? await Task.sleep(for: limit)
            guard !Task.isCancelled, let self, let index = self.pending.firstIndex(where: { $0.localID == localID }),
                  self.pending[index].state == .sending else { return }
            self.pending[index].state = .notConfirmed
            self.push()
        }
        let value = await work()
        watch.cancel()
        return value
    }

    /// `before`: the row's state before a retry. A retry never removes a row unless the server answered with it.
    private func settle(_ localID: String, clientID: String?, result: U3ChatLiveSendResult, before: SendState? = nil) {
        guard let index = pending.firstIndex(where: { $0.localID == localID }) else { return }
        if let clientID { pending[index].clientID = clientID }
        switch result {
        case .sent(let message):
            if case .picture? = pending[index].attachment { renamed[localID] = U3ChatLive.bubbleID(message.id) }
            pending.remove(at: index)
            U3ChatLiveNames.localPictures[localID] = nil
            insertSent(message)
        case .notConfirmed:
            pending[index].state = .notConfirmed
        case .failed:
            pending[index].state = .failed
        case .closed:
            pending[index].state = .failed
            ended = true
        case .busy:
            if let before {
                // A retry the engine did not take: the row keeps what it was.
                pending[index].state = before
            } else {
                // A new message that never started; the page puts the text back into the field.
                pending.remove(at: index)
                U3ChatLiveNames.localPictures[localID] = nil
            }
        }
        push()
    }

    /// The server's copy of a sent message: replaces a row with the same id, or goes to the end.
    private func insertSent(_ message: U3ChatLiveMessage) {
        if let index = messages.firstIndex(where: { $0.id == message.id }) {
            messages[index] = message
        } else {
            messages.append(message)
        }
    }

    // MARK: Conversation actions (the state changes only after the server answered)

    func setMuted(_ value: Bool) async -> U3ChatLiveOutcome {
        guard let data, allowed.mute, !busy, current() else { return .unavailable }
        busy = true
        let outcome = await data.setMuted(value, conversationID: conversationID)
        busy = false
        guard current() else { return .failed }
        if outcome == .done {
            muted = value
            push()
        }
        return outcome
    }

    func report(messageID: Int?) async -> U3ChatLiveOutcome {
        guard let data, allowed.report, !busy, current() else { return .unavailable }
        busy = true
        let outcome = await data.report(messageID: messageID, conversationID: conversationID)
        busy = false
        return outcome
    }

    func setBlocked(_ value: Bool) async -> U3ChatLiveOutcome {
        guard let data, allowed.block, kind == .direct, !busy, current() else { return .unavailable }
        busy = true
        let outcome = await data.setBlocked(value, conversationID: conversationID)
        busy = false
        guard current() else { return .failed }
        // What the page shows comes from the page read, not from the request.
        if outcome == .done { await refreshLatest() }
        return outcome
    }

    func hide() async -> U3ChatLiveOutcome {
        guard let data, allowed.hide, !busy, current() else { return .unavailable }
        busy = true
        let outcome = await data.hide(conversationID: conversationID)
        busy = false
        return outcome
    }

    // MARK: Polls

    private func readPolls(refreshOpen: Bool = false) {
        guard let data, allowed.poll || kind == .group || kind == .team else { return }
        for message in messages {
            guard case .poll = message.body else { continue }
            let id = message.id
            let first = !pollReads.contains(id)
            let again = !first && refreshOpen && polls[id]?.open == true && !pollRefreshes.contains(id)
            guard first || again else { continue }
            if first { pollReads.insert(id) } else { pollRefreshes.insert(id) }
            Task { @MainActor [weak self] in
                let poll = await data.poll(messageID: id, conversationID: self?.conversationID ?? 0)
                guard let self else { return }
                self.pollRefreshes.remove(id)
                guard self.current() else { return }
                if let poll {
                    self.polls[id] = poll
                } else if first {
                    // The first read failed: try again with the next re-read. A failed refresh keeps the last read.
                    self.pollReads.remove(id)
                }
            }
        }
    }

    /// Vote for option `index` of a poll item. True only when the server's read shows the vote.
    func vote(pollItemID: String, index: Int) async -> Bool {
        guard let data, let messageID = U3ChatLive.pollMessageID(pollItemID), let poll = polls[messageID], poll.canVote,
              poll.options.indices.contains(index), !busy, current() else { return false }
        let option = poll.options[index].id
        busy = true
        let fresh = await data.vote(optionID: option, messageID: messageID, conversationID: conversationID)
        busy = false
        guard current(), let fresh else { return false }
        polls[messageID] = fresh
        return fresh.myOptionID == option
    }

    func closePoll(pollItemID: String) async -> Bool {
        guard let data, let messageID = U3ChatLive.pollMessageID(pollItemID), let poll = polls[messageID], poll.canClose,
              !busy, current() else { return false }
        busy = true
        let fresh = await data.closePoll(messageID: messageID, conversationID: conversationID)
        busy = false
        guard current(), let fresh else { return false }
        polls[messageID] = fresh
        return !fresh.open
    }

    func createPoll(question: String, options: [String], deadline: Date?) async -> U3ChatLiveOutcome {
        guard let data, allowed.poll, !busy, current() else { return .unavailable }
        busy = true
        let outcome = await data.createPoll(question: question, options: options, deadline: deadline, conversationID: conversationID)
        busy = false
        if outcome == .done { await refreshLatest() }
        return outcome
    }

    /// The page's poll items, anchored after the line that announces each poll.
    var pollItems: [U3ChannelChatPoll] {
        messages.compactMap { message in
            guard let poll = polls[message.id] else { return nil }
            return Self.pollItem(poll, author: Self.author(message.sender, kind: kind))
        }
    }

    static func pollItem(_ poll: U3ChatLivePoll, author: String) -> U3ChannelChatPoll {
        let options = poll.options.enumerated().map { index, option in
            U3ChannelChatPoll.Option(id: index, title: CheinCopy(zh: option.title, en: option.title), votes: max(0, option.votes ?? 0))
        }
        return U3ChannelChatPoll(
            id: U3ChatLive.pollItemID(poll.messageID),
            author: poll.creatorIsMe ? "me" : author,
            question: CheinCopy(zh: poll.question, en: poll.question),
            options: options,
            mine: poll.myOptionID.flatMap { mine in poll.options.firstIndex { $0.id == mine } },
            after: U3ChatLive.bubbleID(poll.messageID),
            deadline: poll.deadline,
            closed: !poll.open
        )
    }

    // MARK: Mapping into the page's model

    /// What the page's `phase` says.
    var modelPhase: String {
        switch phase {
        case .idle, .loading: return "loading"
        case .signedOut, .failed(.signedOut): return "signed-out"
        case .failed(.closed): return "ended"
        case .failed(.missing): return kind == .direct ? "missing" : "error"
        case .failed(.denied): return kind == .direct ? "no-permission" : "error"
        case .failed(.network): return "error"
        case .ready:
            if ended { return "ended" }
            if kind == .direct, blockedByMe == true { return "blocked" }
            return "normal"
        }
    }

    static func author(_ sender: U3ChatLiveSender, kind: U3ChatLiveKind) -> String {
        if sender.isMe { return "me" }
        if sender.id <= 0 || kind == .system { return "sys" }
        return "u\(sender.id)"
    }

    /// Server messages, then this device's unsent ones.
    func bubbles() -> [L06Bubble] {
        var out: [L06Bubble] = []
        var last: Date?
        for message in messages {
            var bubble = Self.bubble(message, conversationID: conversationID, kind: kind)
            if let at = message.sentAt {
                if last.map({ at.timeIntervalSince($0) > 300 }) ?? true { bubble.time = Self.timeLabel(at, now: now()) }
                last = at
            }
            out.append(bubble)
        }
        for row in pending {
            let copy = CheinCopy(zh: row.text, en: row.text)
            var bubble = L06Bubble(id: row.localID, author: "me", kind: .text, text: copy)
            switch row.attachment {
            case .picture(let bytes)?:
                bubble.kind = .image
                bubble.text = CheinCopy(zh: "图片", en: "Photo")
                // A held picture has no bytes any more: a grey tile.
                bubble.src = bytes.isEmpty ? U3ChatLive.noCover : U3ChatLive.localPicturePath(row.localID)
            case .held(let label)?:
                bubble.text = CheinCopy(zh: label, en: label)
            case .route(let route)?:
                bubble.kind = .route
                bubble.text = route.title.isEmpty ? CheinCopy(zh: "路线", en: "Route") : CheinCopy(zh: route.title, en: route.title)
                bubble.topicID = String(route.topicID)
            case nil:
                break
            }
            bubble.sending = row.state == .sending
            bubble.failed = row.state != .sending
            if last.map({ row.at.timeIntervalSince($0) > 300 }) ?? true { bubble.time = Self.timeLabel(row.at, now: now()) }
            last = row.at
            out.append(bubble)
        }
        return out
    }

    /// hh:mm above each message in the one-person chat.
    var stamps: [String: String] {
        var out: [String: String] = [:]
        for message in messages { if let at = message.sentAt { out[U3ChatLive.bubbleID(message.id)] = Self.clock(at) } }
        for row in pending { out[row.localID] = Self.clock(row.at) }
        return out
    }

    /// The chat's pictures in order (server and local), for the full-screen viewer.
    var picturePaths: [U3ChatLivePictureRef] {
        bubbles().compactMap { bubble in
            guard bubble.kind == .image, let src = bubble.src else { return nil }
            return U3ChatLivePictureRef(id: bubble.id, path: src)
        }
    }

    /// Local ids of messages whose answer is not confirmed (they draw a check-again mark, not a failure).
    var unconfirmed: Set<String> { Set(pending.filter { $0.state == .notConfirmed }.map(\.localID)) }

    static func bubble(_ message: U3ChatLiveMessage, conversationID: Int, kind: U3ChatLiveKind) -> L06Bubble {
        let id = U3ChatLive.bubbleID(message.id)
        let writer = Self.author(message.sender, kind: kind)
        func plain(_ value: String) -> CheinCopy { CheinCopy(zh: value, en: value) }
        switch message.body {
        case .text(let value):
            return L06Bubble(id: id, author: writer, kind: kind == .system ? .notice : .text, text: plain(value))
        case .picture:
            var bubble = L06Bubble(id: id, author: writer, kind: .image, text: CheinCopy(zh: "图片", en: "Photo"))
            bubble.src = U3ChatLive.picturePath(conversationID: conversationID, messageID: message.id)
            return bubble
        case .card(let card):
            // A team's chat sits beside the game: nothing about places or routes shows here.
            if kind == .team, card.kind == .place || card.kind == .route {
                return L06Bubble(id: id, author: writer, kind: .system, text: CheinCopy(zh: "位置和路线不在队伍聊天里显示", en: "Places and routes aren't shown in the team chat"))
            }
            let title = card.title.isEmpty ? CheinCopy(zh: "卡片", en: "Card") : plain(card.title)
            let detail: CheinCopy? = card.lines.isEmpty ? nil : plain(card.lines.joined(separator: " · "))
            switch card.kind {
            case .route:
                return L06Bubble(id: id, author: writer, kind: .route, text: title, detail: detail, topicID: card.topicID.map(String.init))
            case .place:
                return L06Bubble(id: id, author: writer, kind: .location, text: title, detail: detail)
            case .signup, .other:
                return L06Bubble(id: id, author: writer, kind: .card, text: title, detail: detail, topicID: card.topicID.map(String.init))
            }
        case .poll(let question):
            let who = message.sender.isMe ? "你" : (message.sender.name.isEmpty ? "有人" : message.sender.name)
            let whoEn = message.sender.isMe ? "You" : (message.sender.name.isEmpty ? "Someone" : message.sender.name)
            return L06Bubble(id: id, author: writer, kind: .system, text: CheinCopy(zh: "\(who)发起了投票：\(question)", en: "\(whoEn) started a poll: \(question)"))
        case .recalled:
            return L06Bubble(id: id, author: "sys", kind: .recalled, text: CheinCopy(zh: "一条消息已撤回", en: "A message was unsent"))
        case .withheld:
            return L06Bubble(id: id, author: "sys", kind: .system, text: CheinCopy(zh: "这条消息不可见", en: "This message isn't available"))
        case .unsupported:
            return L06Bubble(id: id, author: writer, kind: .system, text: CheinCopy(zh: "请更新后查看这条消息", en: "Update the app to see this message"))
        }
    }

    static func clock(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    /// 今天 19:24 · 昨天 22:10 · 12月1日 10:20 (the labels the page already reads).
    static func timeLabel(_ date: Date, now: Date) -> CheinCopy {
        let calendar = Calendar.current
        let time = clock(date)
        if calendar.isDate(date, inSameDayAs: now) { return CheinCopy(zh: "今天 \(time)", en: "Today \(time)") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return CheinCopy(zh: "昨天 \(time)", en: "Yesterday \(time)")
        }
        let parts = calendar.dateComponents([.month, .day], from: date)
        let month = parts.month ?? 1
        let day = parts.day ?? 1
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return CheinCopy(zh: "\(month)月\(day)日 \(time)", en: "\(names[max(0, min(11, month - 1))]) \(day) \(time)")
    }

    /// Writes the current values into the page's chat model.
    func push() {
        guard let box else { return }
        box.messages = bubbles()
        box.phase = modelPhase
        box.noMore = !hasMore
        box.loadingEarlier = loadingOlder
        box.loadFailed = olderFailed
        box.muted = muted
        box.roomID = groupFaceID
        switch kind {
        case .system:
            box.peer = "sys"
        case .direct:
            if let peer = conversation?.peerID, peer > 0 {
                box.peer = "u\(peer)"
                if let name = conversation?.title, !name.isEmpty { U3ChatLiveNames.table["u\(peer)"] = name }
                U3ChatLiveNames.setPicture(conversation?.avatar, for: "u\(peer)")
            }
        case .group, .team:
            U3ChatLiveNames.table[groupFaceID] = title.zh
        }
    }
}
