import Foundation
import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets
#if canImport(UIKit)
import UIKit
#endif

// Live data for the chat pages (L06ChatView with a real conversation, see ChatLive.swift). The app registers `U3ChatLiveData`
// (App/CheinDataL06MessagesLive.swift, built on the existing message engine). Nothing here imports Core: the app maps
// its engine values onto the plain values below. With nothing registered the pages keep their sample states
// (previews, CheinHost) or say that messages are unavailable (release).

// MARK: - Values

/// What kind of chat a conversation is. `team`: a team's own chat (no leave, nothing about the game's clues or places).
public enum U3ChatLiveKind: String, Sendable, Equatable {
    case direct, group, team, system

    /// The `kind` a list puts into the route; nil when it did not say.
    init?(param: String?) {
        guard let param, let kind = U3ChatLiveKind(rawValue: param) else { return nil }
        self = kind
    }

    /// The kind of a row in the message list; nil when the server named one the app does not know.
    init?(_ row: L06LiveConversationKind) {
        switch row {
        case .group: self = .group
        case .system: self = .system
        case .direct, .merchant: self = .direct
        case .other: return nil
        }
    }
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
/// The page a system notice or card names by its server id (server-notices-1226). Nothing else opens from a card.
public enum U3ChatLiveTarget: Sendable, Equatable {
    case activity(Int)
    case topic(Int)
    case post(Int)
    case ticketWallet
    /// The player's coupons: only as the target of a card's own button (MP `/subpackageMember/coupon-wallet/index`).
    case couponWallet
}

/// One answer button of a system card (MP `genericButtons`): the server's own text and the page it opens. A button
/// whose action names no page the app knows is not made at all.
public struct U3ChatLiveButton: Sendable, Equatable {
    public let title: String
    public let target: U3ChatLiveTarget

    public init(title: String, target: U3ChatLiveTarget) {
        self.title = title
        self.target = target
    }
}

public struct U3ChatLiveCard: Sendable, Equatable {
    public enum Kind: Sendable, Equatable { case route, signup, place, other }

    public let kind: Kind
    public let title: String
    public let lines: [String]
    public let topicID: Int?
    /// A route's cover and number of stops, as the message carries them; nil without them.
    public let cover: URL?
    public let stops: Int?
    /// A notice's own page (event, theme, post, ticket wallet); nil when the server sent no usable id.
    public let target: U3ChatLiveTarget?
    /// What to do next and the task number of a review or takedown card (server `result.followUp`, `result.taskId`).
    public let followUp: String?
    public let taskNumber: Int?
    /// The official notice this card belongs to (`bcId`); opening the card counts one click for it. nil = none.
    public let broadcastID: Int?
    /// The review task whose current record 查看生成时记录 reads (`GET api/audit/{taskId}/detail`); nil = no such button
    /// (no task, or a card the record is not for, such as the one to the reported side).
    public let reviewTask: Int?
    /// The card's own answer buttons, in the server's order (MP `genericButtons`); empty = none.
    public let buttons: [U3ChatLiveButton]

    public init(kind: Kind, title: String, lines: [String], topicID: Int?, cover: URL? = nil, stops: Int? = nil,
                target: U3ChatLiveTarget? = nil, followUp: String? = nil, taskNumber: Int? = nil, broadcastID: Int? = nil,
                reviewTask: Int? = nil, buttons: [U3ChatLiveButton] = []) {
        self.buttons = buttons
        self.reviewTask = reviewTask.flatMap { $0 > 0 ? $0 : nil }
        self.kind = kind
        self.title = title
        self.lines = lines
        self.topicID = topicID
        self.cover = cover
        self.stops = stops
        self.target = target
        self.followUp = followUp
        self.taskNumber = taskNumber
        self.broadcastID = broadcastID.flatMap { $0 > 0 ? $0 : nil }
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

/// A conversation as it was last read in this app run.
public struct U3ChatLiveMemory: Sendable, Equatable {
    public let conversation: U3ChatLiveConversation?
    public let page: U3ChatLivePage

    public init(conversation: U3ChatLiveConversation?, page: U3ChatLivePage) {
        self.conversation = conversation
        self.page = page
    }

    /// The newest `limit` messages: what the server's next answer replaces.
    func newest(_ limit: Int) -> U3ChatLivePage {
        U3ChatLivePage(messages: Array(page.messages.suffix(limit)), hasMore: page.hasMore || page.messages.count > limit,
                       blocked: page.blocked, blockedByMe: page.blockedByMe)
    }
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
    /// The server's own sentence for a refused message.
    public let reason: String?

    public init(clientID: String?, result: U3ChatLiveSendResult, reason: String? = nil) {
        self.clientID = clientID
        self.result = result
        self.reason = reason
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

/// The message request of a one-to-one chat as the server last read it for this person (MP `dmState`).
public enum U3ChatLiveRequest: Sendable, Equatable {
    /// Nothing to decide: the chat is as before.
    case none
    /// Received and not accepted yet: 接受 / 删除 replace the composer.
    case incoming
    /// Sent by this person and not accepted yet: 等待对方接受.
    case waiting
}

/// The answer to 接受 or 删除 (拒绝) a message request.
public enum U3ChatLiveRequestAnswer: Sendable, Equatable {
    case done
    /// The server refused it. `reason`: its sentence, unfiltered (the page shows it only through
    /// `CheinSafety.serverSentence`). `changed`: the request is gone or was decided elsewhere, so the chat is read again.
    case refused(reason: String?, changed: Bool)
    /// No answer: the server may have applied it. Asking again is safe (both writes are idempotent there).
    case notConfirmed
    case signedOut
    /// Not offered here, or a decision is already running.
    case unavailable
}

/// The current review record of a review result card (`GET api/audit/{taskId}/detail`), as the server gave it.
public struct U3ChatLiveReviewLog: Sendable, Equatable {
    public struct Step: Sendable, Equatable {
        public let time: String
        public let label: String
        public let reason: String?
        public init(time: String, label: String, reason: String?) {
            self.time = time
            self.label = label
            self.reason = reason
        }
    }
    /// 审核未通过 and so on; nil when the server sent no status this app knows.
    public let status: String?
    public let steps: [Step]
    public init(status: String?, steps: [Step]) {
        self.status = status
        self.steps = steps
    }
}

public enum U3ChatLiveReviewRead: Sendable, Equatable {
    case loaded(U3ChatLiveReviewLog)
    /// `reason`: the server's sentence, unfiltered. `retry`: false when asking again cannot change it (403, 404).
    case failed(reason: String?, retry: Bool)
    case signedOut
}

/// A poll whose create got no answer, exactly as it was sent.
public struct U3ChatLivePendingPoll: Sendable, Equatable {
    public let question: String
    public let options: [String]
    public let deadline: Date?

    public init(question: String, options: [String], deadline: Date?) {
        self.question = question
        self.options = options
        self.deadline = deadline
    }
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
    /// The theme's picture for the route sheet; an https address or nil.
    public let cover: URL?
    public var id: Int { topicID }

    public init(topicID: Int, title: String, detail: String = "", cover: URL? = nil) {
        self.topicID = topicID
        self.title = title
        self.detail = detail
        self.cover = cover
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
    /// The signed-in person's name, so a message that @-mentions them is marked; nil when unknown.
    var viewerName: String? { get }

    /// The conversation row, or nil when the list does not have it (the chat still opens as one to one).
    func conversation(id: Int) async -> U3ChatLiveConversation?
    /// What this app run already read of a conversation for the signed-in account, without asking the server; nil when
    /// nothing is held. Memory only: nothing is written to the phone.
    func remembered(conversationID: Int) -> U3ChatLiveMemory?
    /// Deleted from a list: not shown from memory again until the server answers with its messages.
    func forget(conversationID: Int)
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
    /// `messageID` nil: the latest message someone else sent. `reason`: the approved reason the person chose.
    func report(messageID: Int?, reason: String, conversationID: Int) async -> U3ChatLiveOutcome
    func setBlocked(_ blocked: Bool, conversationID: Int) async -> U3ChatLiveOutcome
    /// Hides the chat from this person's list only; the next message brings it back.
    func hide(conversationID: Int) async -> U3ChatLiveOutcome

    func poll(messageID: Int, conversationID: Int) async -> U3ChatLivePoll?
    /// The poll as read after the server answered; nil = it did not go through.
    func vote(optionID: Int, messageID: Int, conversationID: Int) async -> U3ChatLivePoll?
    func closePoll(messageID: Int, conversationID: Int) async -> U3ChatLivePoll?
    func createPoll(question: String, options: [String], deadline: Date?, conversationID: Int) async -> U3ChatLiveOutcome
    /// The poll whose create got no answer, as it was sent; nil when there is none or it can't be sent again.
    func pendingPoll(conversationID: Int) -> U3ChatLivePendingPoll?
    /// Sends that poll again, identical (the same key, so the server answers with the same poll, never a second one).
    func resendPoll(conversationID: Int) async -> U3ChatLiveOutcome
    /// The server's sentence for the last refused poll of this chat, to show once; nil = none, or not one to show.
    func pollRefusal(conversationID: Int) -> String?
    /// True when the last vote or end of this poll got no answer (timeout, lost connection, 5xx) and the read since
    /// shows no change: the server may still apply it, so it is neither failed nor done.
    func pollNotConfirmed(messageID: Int, conversationID: Int) -> Bool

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
    /// The player opened the card of official notice `broadcastID` (`POST api/official/broadcast/{id}/click`, as the
    /// mini-program counts it). Best effort: nothing is shown either way.
    func noticeOpened(broadcastID: Int) async
    /// New updates of the player's own reports (`GET api/v1/community/notifications`, unread `REPORT_*` rows), for the
    /// 我的举报 entry of the system chat. nil = not read (signed out, read closed, no answer): no figure is shown.
    func reportUnread() async -> Int?
    /// The message request of this chat as the last page read said it; nil = the server did not say (as before).
    func request(conversationID: Int) -> U3ChatLiveRequest?
    /// 接受 (`accept`) or 拒绝 the message request of this chat: one request (`POST api/im/dm/request/accept|decline`).
    func decideRequest(accept: Bool, conversationID: Int) async -> U3ChatLiveRequestAnswer
    /// True when the current review record of a review card can be read here (signed in, the reader is there).
    var offersReviewLog: Bool { get }
    /// The current review record of task `taskID`, in the page's language (`chinese`).
    func reviewLog(taskID: Int, chinese: Bool) async -> U3ChatLiveReviewRead
}

public extension U3ChatLiveData {
    var offersReviewLog: Bool { false }
    func reviewLog(taskID: Int, chinese: Bool) async -> U3ChatLiveReviewRead { .failed(reason: nil, retry: false) }
    func request(conversationID: Int) -> U3ChatLiveRequest? { nil }
    func decideRequest(accept: Bool, conversationID: Int) async -> U3ChatLiveRequestAnswer { .unavailable }
    func noticeOpened(broadcastID: Int) async {}
    func reportUnread() async -> Int? { nil }
    var viewerName: String? { nil }
    func pendingPoll(conversationID: Int) -> U3ChatLivePendingPoll? { nil }
    func resendPoll(conversationID: Int) async -> U3ChatLiveOutcome { .unavailable }
    func remembered(conversationID: Int) -> U3ChatLiveMemory? { nil }
    func forget(conversationID: Int) {}
    func pollRefusal(conversationID: Int) -> String? { nil }
    func pollNotConfirmed(messageID: Int, conversationID: Int) -> Bool { false }
}

@MainActor
public enum U3ChatLive {
    public static var data: (any U3ChatLiveData)? { CheinData.resolve((any U3ChatLiveData).self) }

    #if DEBUG
    /// The scripted chat of a CheinHost picture state (`U3ChatLiveSample`): its photo messages read their bytes here,
    /// since nothing is registered in the host. Only the picture view asks it.
    nonisolated(unsafe) static var samplePictures: (any U3ChatLiveData)?
    #endif

    /// Where a photo message's bytes come from.
    static var pictureSource: (any U3ChatLiveData)? {
        #if DEBUG
        if let samplePictures { return samplePictures }
        #endif
        return data
    }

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

    /// A picture this page reads itself: a message's, a local one, or none at all (a grey tile).
    static func isLivePath(_ path: String) -> Bool { path.hasPrefix(prefix) }

    /// The page for a real conversation, or nil when the live chat is not registered or nobody is signed in.
    static func entry(conversationID: Int, route: L06Route) -> AnyView? {
        guard conversationID > 0, let data, data.isSignedIn else { return nil }
        return AnyView(U3ChatLiveEntry(conversationID: conversationID, route: route))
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

    /// What a real chat calls an author: the server's name, never a sample one.
    static func display(_ id: String) -> CheinCopy {
        if let name = name(id) { return CheinCopy(zh: name, en: name) }
        switch id {
        case "me": return CheinCopy(zh: "我", en: "Me")
        case "sys": return CheinCopy(zh: "城瘾小助手", en: "Chein Assistant")
        default: return CheinCopy(zh: "用户", en: "Member")
        }
    }

    /// Width / height of the pictures read so far, by path: a row keeps its size when it scrolls back in.
    nonisolated(unsafe) static var aspects: [String: CGFloat] = [:]

    static func clear() {
        table = [:]
        pictures = [:]
        localPictures = [:]
        aspects = [:]
    }

    /// Pictures written on this device and not answered yet, by local id (the preview while sending).
    nonisolated(unsafe) static var localPictures: [String: Data] = [:]
}

/// A picture in a chat: a live message's picture is read through the engine; anything else is a bundled path.
struct U3ChatLivePhoto: View {
    let path: String
    var mode: ContentMode = .fill
    /// The picture's own size once it is read.
    var onSize: (CGSize) -> Void = { _ in }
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
                        .onAppear { onSize(picked.size) }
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
                let bytes = await U3ChatLive.pictureSource?.picture(messageID: ids.message, conversationID: ids.conversation)
                #if canImport(UIKit)
                if let bytes, let decoded = UIImage(data: bytes) {
                    image = decoded
                    onSize(decoded.size)
                } else {
                    missing = true
                }
                #else
                missing = bytes == nil
                #endif
            }
        } else {
            L06ChatPhoto(path: path, mode: mode)
        }
    }
}

/// A picture row: at most `width` × `maxHeight`, in the picture's own proportions once they are known.
struct U3ChatLiveThumbnail: View {
    let path: String
    let width: CGFloat
    let maxHeight: CGFloat
    @State private var read: CGFloat?

    private var aspect: CGFloat { min(max(read ?? U3ChatLiveNames.aspects[path] ?? 8 / 5, 0.5), 2.2) }

    var body: some View {
        let height = min(width / aspect, maxHeight)
        U3ChatLivePhoto(path: path) { size in
            guard size.width > 0, size.height > 0 else { return }
            U3ChatLiveNames.aspects[path] = size.width / size.height
            read = size.width / size.height
        }
        .frame(width: height * aspect, height: height)
    }
}

// MARK: - Store

/// One live conversation for the chat page. It keeps the server's messages and this device's unsent ones, and writes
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
        /// The server's sentence when it refused this message.
        var reason: String? = nil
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
    /// A poll whose create got no answer: 投票 in ＋ sends it again, identical.
    @Published private(set) var pendingPoll: U3ChatLivePendingPoll?
    /// The server's sentence for the last refused poll, for the form to show once.
    private(set) var pollRefusal: String?
    /// The last vote or end that went out got no answer: the page says it is not confirmed, never that it failed.
    private(set) var pollNotConfirmed = false
    @Published private(set) var blocked: Bool?
    @Published private(set) var blockedByMe: Bool?
    /// New updates of my reports as the server last said; nil = not known, no badge.
    @Published private(set) var reportUnread: Int?
    /// The message request as the last page read said it; nil = the server did not say.
    @Published private(set) var request: U3ChatLiveRequest?
    /// The review log sheet of a review result card, while it is open.
    @Published private(set) var review: Review?
    private var reviewEpoch = 0
    /// 查看生成时记录 is drawn only where the record can be read.
    var offersReviewLog: Bool { data?.offersReviewLog == true }

    struct Review: Equatable {
        enum Phase: Equatable {
            case loading
            case ready(U3ChatLiveReviewLog)
            case failed(reason: String?, retry: Bool)
        }
        let taskID: Int
        /// What the card said when it was sent: its title and lines (reason, what to do next and the task number).
        let title: CheinCopy
        let lines: [CheinCopy]
        var phase: Phase
    }
    @Published private(set) var muted = false
    @Published private(set) var ended = false
    /// The messages on screen are the ones held from before; the server has not answered for this visit yet.
    @Published private(set) var catchingUp = false
    /// The server could not be asked: the messages from before stay, and the page says so.
    @Published private(set) var stale = false
    /// Ids that came from memory; the server's answer decides about them.
    private var rememberedIDs: Set<Int> = []
    static let rememberedLimit = 30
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

    /// From the page's route: `conversation` (a server id) and, for a team's chat, `team`. `kind`: what the list said.
    convenience init(route: L06Route, kind: U3ChatLiveKind? = nil, data: (any U3ChatLiveData)? = nil) {
        let hint: U3ChatLiveKind? = route.params["team"] != nil ? .team : (kind ?? (route.pageID == "channel-chat" ? .group : nil))
        self.init(conversationID: Self.conversationID(route), data: Self.source(route, data), kind: hint)
    }

    static func conversationID(_ route: L06Route) -> Int { route.params["conversation"].flatMap { Int($0) } ?? 0 }

    /// Where a route's messages come from; nil for the prototype's samples.
    static func source(_ route: L06Route, _ data: (any U3ChatLiveData)?) -> (any U3ChatLiveData)? {
        conversationID(route) > 0 ? (data ?? U3ChatLive.data) : nil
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
        // A chat the server reports closed is read only too: its composer and 打个招呼 could only fail silently.
        let closed: Bool = phase == .failed(.closed)
        guard phase == .ready || closed else { return nil }
        if ended || closed { return kind == .direct ? CheinCopy(zh: "这个组局已结束", en: "This meetup has ended") : CheinCopy(zh: "聊天已结束，只能查看", en: "This chat has ended. Read only") }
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
        stale = false
        showRemembered(data)
        push()
        // Read on every open: unread and muted are the list's current values, not the ones from an earlier visit.
        let row = await data.conversation(id: conversationID)
        guard current() else { return }
        if let row { conversation = row }
        takeOffers(data)
        await readFresh(data)
    }

    /// What was read earlier in this app run shows at once; the read that follows replaces it.
    private func showRemembered(_ data: any U3ChatLiveData) {
        guard let memory = data.remembered(conversationID: conversationID), !memory.page.messages.isEmpty else { return }
        if let row = memory.conversation { conversation = row }
        takeOffers(data)
        let page = memory.newest(Self.rememberedLimit)
        rememberedIDs = Set(page.messages.map(\.id))
        apply(page, mode: .replace)
        catchingUp = true
        phase = .ready
        restoreHeld()
    }

    private func takeOffers(_ data: any U3ChatLiveData) {
        if let value = conversation?.muted { muted = value }
        allowed = data.allowed(conversationID: conversationID, kind: kind)
        pendingPoll = data.pendingPoll(conversationID: conversationID)
        var offers = allowed.send ? data.attach(conversationID: conversationID, kind: kind) : .none
        // A team's chat sits beside the game: nothing about places or routes goes out from here.
        if kind == .team { offers.route = false }
        attach = offers
    }

    /// The newest page, starting over. With messages from memory on screen a lost connection keeps them (`stale`);
    /// every other refusal (left, closed, signed out) takes them away as before.
    @discardableResult
    private func readFresh(_ data: any U3ChatLiveData) async -> Bool {
        let read = await data.latest(conversationID: conversationID, fresh: true)
        let remembering = catchingUp
        catchingUp = false
        guard current() else { return false }
        switch read {
        case .loaded(let page):
            lastRead = now()
            // Sent from here while the read ran and newer than the answer: it stays below it.
            let newest = page.messages.map(\.id).max() ?? 0
            let sentMeanwhile = remembering ? messages.filter { !rememberedIDs.contains($0.id) && $0.id > newest } : []
            apply(page, mode: .replace)
            messages += sentMeanwhile
            rememberedIDs = []
            stale = false
            phase = .ready
            restoreHeld()
            push()
            offerPollAgainIfWaiting()
            readPolls()
            await markRead(afterNewMessages: false)
            return true
        case .failed(.network) where remembering:
            stale = true
            push()
            return false
        case .failed(let failure):
            messages = []
            rememberedIDs = []
            stale = false
            phase = failure == .signedOut ? .signedOut : .failed(failure)
            push()
            return false
        }
    }

    /// Messages from memory are on screen and the server could not be asked: ask again, starting over, so nothing is
    /// missing between them and the newest page.
    @discardableResult
    func catchUp() async -> Bool {
        guard let data, stale, !catchingUp, phase == .ready, current() else { return false }
        catchingUp = true
        return await readFresh(data)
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
            guard phase == .ready, !catchingUp, !loadingOlder, !pending.contains(where: { $0.state == .sending }) else { continue }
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
        guard let data, !catchingUp, current() else { return false }
        if stale { return await catchUp() }
        let read = await data.latest(conversationID: conversationID, fresh: false)
        guard current() else { return false }
        switch read {
        case .loaded(let page):
            lastRead = now()
            let known = Set(messages.map(\.id))
            apply(page, mode: .latest)
            push()
            rereads += 1
            offerPollAgainIfWaiting()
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
        guard let data, phase == .ready, hasMore, !catchingUp, !loadingOlder, current() else { return }
        // The older pages hang on the newest one read from the server.
        if stale {
            guard await catchUp(), phase == .ready, hasMore, !loadingOlder else { return }
        }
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
        catchingUp = false
        stale = false
        rememberedIDs = []
        messages = []
        pending = []
        polls = [:]
        pendingPoll = nil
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
        settle(localID, clientID: answer.clientID, result: answer.result, reason: answer.reason)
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
        settle(localID, clientID: answer.clientID, result: answer.result, reason: answer.reason)
        return answer.result
    }

    /// A not confirmed or failed message, sent again with the same client message id (the engine checks first).
    /// Returns the server's answer for the page to say; nil when nothing was sent (or the account changed meanwhile).
    @discardableResult
    func retry(_ localID: String) async -> U3ChatLiveSendResult? {
        guard let data, let index = pending.firstIndex(where: { $0.localID == localID }), pending[index].state != .sending, current() else { return nil }
        // The first request (or an earlier retry) is still running: it decides. The row stays as it is.
        guard !inFlight.contains(localID) else { return nil }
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
        guard current() else { return nil }
        settle(localID, clientID: answer.clientID, result: answer.result, reason: answer.reason, before: row.state)
        return answer.result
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

    /// Why the server refused this message, in its own words, for the Chinese page. Nil without a short Chinese sentence:
    /// a code, a raw error or an English text never shows.
    func refusal(_ localID: String?) -> String? {
        let row = localID == nil ? pending.last : pending.first { $0.localID == localID }
        guard let row, row.state == .failed, let reason = row.reason?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        let low = reason.lowercased()
        guard reason.count <= 80, !low.contains("exception"), !low.contains("error"),
              reason.unicodeScalars.contains(where: { (0x3400...0x4DBF).contains($0.value) || (0x4E00...0x9FFF).contains($0.value) }) else { return nil }
        return reason
    }

    /// A failed row can go. For a refused attachment request the engine lets go of it first (`letGo`).
    func canDiscard(_ localID: String) -> Bool {
        guard let row = pending.first(where: { $0.localID == localID }) else { return false }
        return row.state == .failed
    }

    /// The last photo picker could not open (the page says so; a cancelled one says nothing).
    private(set) var pickUnavailable = false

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
    private func settle(_ localID: String, clientID: String?, result: U3ChatLiveSendResult, reason: String?, before: SendState? = nil) {
        guard let index = pending.firstIndex(where: { $0.localID == localID }) else { return }
        // A retry that never reached the server brings no sentence: the last refusal still stands.
        switch result {
        case .failed, .busy: pending[index].reason = reason ?? pending[index].reason
        case .sent, .notConfirmed, .closed: pending[index].reason = nil
        }
        if let clientID { pending[index].clientID = clientID }
        switch result {
        case .sent(let message):
            // The same picture under its server path: the row keeps its size.
            if let aspect = U3ChatLiveNames.aspects[U3ChatLive.localPicturePath(localID)] {
                U3ChatLiveNames.aspects[U3ChatLive.picturePath(conversationID: conversationID, messageID: message.id)] = aspect
            }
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

    func report(messageID: Int?, reason: String) async -> U3ChatLiveOutcome {
        guard let data, allowed.report, !busy, current() else { return .unavailable }
        busy = true
        let outcome = await data.report(messageID: messageID, reason: reason, conversationID: conversationID)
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

    /// The 我的举报 badge of the system chat, read again each time the page shows (after report-list too).
    func readReportUnread() async {
        guard let data, current() else { return }
        let count: Int? = await data.reportUnread()
        guard current() else { return }
        reportUnread = count.flatMap { $0 >= 0 ? $0 : nil }
    }

    /// Counts one click of the notice whose card was just opened; only for the account that read it.
    func noticeOpened(_ broadcastID: Int) {
        guard let data, broadcastID > 0, current() else { return }
        Task { @MainActor in await data.noticeOpened(broadcastID: broadcastID) }
    }

    /// 接受 or 拒绝 the message request. `busy` is taken at the tap, before anything is awaited, so a second tap sends
    /// nothing. After the answer the page shows what the server reads back (accepted, gone or changed).
    func decideRequest(accept: Bool, answered: @escaping @MainActor (U3ChatLiveRequestAnswer) -> Void) {
        guard let data, kind == .direct, request == .incoming || box?.request == true, !busy, current() else { return }
        busy = true
        Task { @MainActor [weak self] in
            let answer: U3ChatLiveRequestAnswer = await data.decideRequest(accept: accept, conversationID: self?.conversationID ?? 0)
            guard let self else { return }
            self.busy = false
            guard self.current() else { answered(.signedOut); return }
            var reread = false
            switch answer {
            case .done: reread = accept
            case .refused(_, let changed): reread = changed
            case .notConfirmed: reread = true
            case .signedOut, .unavailable: reread = false
            }
            if answer == .done {
                // The server took it: the bar goes at once; a re-read below shows the chat as the server keeps it.
                self.request = U3ChatLiveRequest.none
                self.box?.request = false
            }
            if reread { _ = await self.refreshLatest() }
            answered(answer)
        }
    }

    /// Opens the review log of a review result card and reads its current record once; nothing is written.
    func openReview(taskID: Int, title: CheinCopy, lines: [CheinCopy], chinese: Bool) {
        guard let data, data.offersReviewLog, taskID > 0, current() else { return }
        review = Review(taskID: taskID, title: title, lines: lines, phase: .loading)
        readReview(chinese: chinese)
    }

    /// 重试 only when the server's answer can still change (not for 403 or 404).
    func retryReview(chinese: Bool) {
        guard let open = review, case .failed(_, true) = open.phase else { return }
        review?.phase = .loading
        readReview(chinese: chinese)
    }

    func closeReview() {
        reviewEpoch += 1
        review = nil
    }

    private func readReview(chinese: Bool) {
        guard let data, let open = review else { return }
        reviewEpoch += 1
        let epoch: Int = reviewEpoch
        let task: Int = open.taskID
        Task { @MainActor [weak self] in
            let read: U3ChatLiveReviewRead = await data.reviewLog(taskID: task, chinese: chinese)
            guard let self, epoch == self.reviewEpoch, self.review?.taskID == task, self.current() else { return }
            switch read {
            case .loaded(let log): self.review?.phase = .ready(log)
            case .failed(let reason, let retry): self.review?.phase = .failed(reason: reason, retry: retry)
            case .signedOut: self.closeReview()
            }
        }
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
                    // My own poll on screen may be the create that got no answer: what ＋ offers is read again.
                    if poll.creatorIsMe, self.pendingPoll != nil { self.offerPolls() }
                } else if first {
                    // The first read failed: try again with the next re-read. A failed refresh keeps the last read.
                    self.pollReads.remove(id)
                }
            }
        }
    }

    /// Vote for option `index` of a poll item. The server takes one vote per person and no change, so a poll that
    /// already has this person's vote sends nothing. nil = nothing was sent (a second tap, a write still running, not
    /// allowed, or the page ended); false = sent, and the server's read shows no vote of this person; true = it shows
    /// one (the card then draws the server's vote, even an earlier one).
    func vote(pollItemID: String, index: Int) async -> Bool? {
        guard let data, let messageID = U3ChatLive.pollMessageID(pollItemID), let poll = polls[messageID], poll.canVote,
              poll.open, poll.myOptionID == nil, poll.options.indices.contains(index), votesHere, !busy, current() else { return nil }
        let option = poll.options[index].id
        busy = true
        pollNotConfirmed = false
        let fresh = await data.vote(optionID: option, messageID: messageID, conversationID: conversationID)
        busy = false
        guard current() else { return nil }
        guard let fresh else {
            pollNotConfirmed = data.pollNotConfirmed(messageID: messageID, conversationID: conversationID)
            return false
        }
        polls[messageID] = fresh
        // The server's vote, also when it is an earlier one that arrived (a second vote is refused): no error then.
        return fresh.myOptionID != nil
    }

    /// Ends a poll this person started. nil = nothing was sent; otherwise whether the server's read shows it ended.
    func closePoll(pollItemID: String) async -> Bool? {
        guard let data, let messageID = U3ChatLive.pollMessageID(pollItemID), let poll = polls[messageID], poll.canClose,
              poll.open, votesHere, !busy, current() else { return nil }
        busy = true
        pollNotConfirmed = false
        let fresh = await data.closePoll(messageID: messageID, conversationID: conversationID)
        busy = false
        guard current() else { return nil }
        guard let fresh else {
            pollNotConfirmed = data.pollNotConfirmed(messageID: messageID, conversationID: conversationID)
            return false
        }
        polls[messageID] = fresh
        return !fresh.open
    }

    /// A new poll. No answer (`notConfirmed`) is never sent again from here: the server may already have it. What ＋
    /// offers is read again either way, so a poll still waiting for its answer cannot be started a second time.
    func createPoll(question: String, options: [String], deadline: Date?) async -> U3ChatLiveOutcome {
        guard let data, allowed.poll, !busy, current() else { return .unavailable }
        busy = true
        let outcome = await data.createPoll(question: question, options: options, deadline: deadline, conversationID: conversationID)
        busy = false
        guard current() else { return outcome }
        settlePollSend(outcome)
        return outcome
    }

    /// Sends the poll whose create got no answer again, identical. The same outcomes as `createPoll`.
    func resendPoll() async -> U3ChatLiveOutcome {
        guard let data, pendingPoll != nil, allowed.poll, !busy, current() else { return .unavailable }
        busy = true
        let outcome = await data.resendPoll(conversationID: conversationID)
        busy = false
        guard current() else { return outcome }
        settlePollSend(outcome)
        return outcome
    }

    /// After a create or a resend: what ＋ offers is read again, and a refusal keeps the server's sentence. The page
    /// closes its form first and then reads the chat (`refreshLatest`), so a poll that arrived shows and settles.
    private func settlePollSend(_ outcome: U3ChatLiveOutcome) {
        offerPolls()
        pollRefusal = outcome == .done || outcome == .notConfirmed ? nil : data?.pollRefusal(conversationID: conversationID)
    }

    /// What ＋ offers for polls, read again: a create may have settled (by its answer, its key on screen, or its age).
    private func offerPolls() {
        guard let data else { return }
        allowed = data.allowed(conversationID: conversationID, kind: kind)
        pendingPoll = data.pendingPoll(conversationID: conversationID)
    }

    /// After a read: while a create waits ask again every time; when 投票 is missing in a group, with the first read and
    /// every fourth re-read (the read may have let an old create go).
    private func offerPollAgainIfWaiting() {
        guard kind == .group || kind == .team, allowed.send else { return }
        guard pendingPoll != nil || (!allowed.poll && rereads % Self.pollRefreshEvery == 0) else { return }
        offerPolls()
    }

    /// One poll read again now, for a closing time that passed while the page is open: the final counts.
    func refreshPoll(pollItemID: String) {
        guard let data, let messageID = U3ChatLive.pollMessageID(pollItemID), polls[messageID] != nil,
              !pollRefreshes.contains(messageID), current() else { return }
        pollRefreshes.insert(messageID)
        Task { @MainActor [weak self] in
            let poll = await data.poll(messageID: messageID, conversationID: self?.conversationID ?? 0)
            guard let self else { return }
            self.pollRefreshes.remove(messageID)
            guard self.current(), let poll else { return }
            self.polls[messageID] = poll
        }
    }

    /// Votes and 结束投票 need a chat this person can still write in: not read only, banned, left or ended.
    var votesHere: Bool { phase == .ready && allowed.send && !ended }

    /// Whether the page is the one on screen. A write that answers after the page went away changes the store, but
    /// the page says nothing about it (no notice, no sound).
    private(set) var onScreen = true

    func setOnScreen(_ value: Bool) { onScreen = value }

    /// Whether a bubble is the line that announces a poll.
    func isPoll(_ bubbleID: String) -> Bool {
        guard let id = U3ChatLive.serverID(bubbleID), case .poll? = messages.first(where: { $0.id == id })?.body else { return false }
        return true
    }

    /// The card's picture of a server read. `canVote` comes from the server's own rule (open, a member, no vote yet).
    static func pollItem(_ poll: U3ChatLivePoll) -> U3ChannelChatPoll {
        let options = poll.options.enumerated().map { index, option in
            U3ChannelChatPoll.Option(id: index, title: CheinCopy(zh: option.title, en: option.title), votes: max(0, option.votes ?? 0))
        }
        return U3ChannelChatPoll(
            id: U3ChatLive.pollItemID(poll.messageID),
            question: CheinCopy(zh: poll.question, en: poll.question),
            options: options,
            mine: poll.myOptionID.flatMap { mine in poll.options.firstIndex { $0.id == mine } },
            deadline: poll.deadline,
            closed: !poll.open,
            canVote: poll.open && poll.canVote && poll.myOptionID == nil,
            hasCounts: !poll.options.isEmpty && poll.options.allSatisfy { $0.votes != nil }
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
            let title = card.title.isEmpty ? untitled(card.kind) : plain(card.title)
            let detail: CheinCopy? = card.lines.isEmpty ? nil : plain(card.lines.joined(separator: " · "))
            switch card.kind {
            case .route:
                var bubble = L06Bubble(id: id, author: writer, kind: .route, text: title, detail: detail, topicID: card.topicID.map(String.init))
                if let stops = card.stops, stops > 0 {
                    let before = card.lines.map { $0 + " · " }.joined()
                    bubble.detail = CheinCopy(zh: before + "\(stops) 个点", en: before + (stops == 1 ? "1 stop" : "\(stops) stops"))
                }
                bubble.cover = card.cover
                return bubble
            case .place:
                return L06Bubble(id: id, author: writer, kind: .location, text: title, detail: detail)
            case .signup, .other:
                var bubble = L06Bubble(id: id, author: writer, kind: .card, text: title, detail: detail, topicID: card.topicID.map(String.init))
                bubble.opens = card.target
                bubble.noticeID = card.broadcastID
                bubble.reviewTask = card.reviewTask
                bubble.buttons = card.buttons
                // Row 7 of server-notices-1226: the card row's own second line says what to do next and the task number.
                if let next = nextStep(card) {
                    // The row splits its detail at the first line break, so the server's own text keeps none.
                    bubble.detail = detail.map { (own: CheinCopy) -> CheinCopy in
                        let zh: String = own.zh.replacingOccurrences(of: "\n", with: " ")
                        let en: String = own.en.replacingOccurrences(of: "\n", with: " ")
                        return CheinCopy(zh: zh + "\n" + next.zh, en: en + "\n" + next.en)
                    } ?? next
                }
                return bubble
            }
        case .poll(let question):
            let who = message.sender.isMe ? "你" : (message.sender.name.isEmpty ? "有人" : message.sender.name)
            let whoEn = message.sender.isMe ? "You" : (message.sender.name.isEmpty ? "Someone" : message.sender.name)
            return L06Bubble(id: id, author: writer, kind: .system, text: CheinCopy(zh: "\(who)发起了投票：\(question)", en: "\(whoEn) started a poll: \(question)"))
        case .recalled:
            return L06Bubble(id: id, author: "sys", kind: .recalled, text: CheinCopy(zh: "一条消息已撤回", en: "A message was withdrawn"))
        case .withheld:
            return L06Bubble(id: id, author: "sys", kind: .system, text: CheinCopy(zh: "这条消息不可见", en: "This message isn't available"))
        case .unsupported:
            return L06Bubble(id: id, author: writer, kind: .system, text: CheinCopy(zh: "请更新后查看这条消息", en: "Update the app to see this message"))
        }
    }

    /// The server's follow-up sentence and the task number it asks for, on one line; nil without either.
    nonisolated static func nextStep(_ card: U3ChatLiveCard) -> CheinCopy? {
        let follow: String = card.followUp?.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ") ?? ""
        let number: Int? = card.taskNumber.flatMap { $0 > 0 ? $0 : nil }
        guard !follow.isEmpty || number != nil else { return nil }
        let zhTask: String = number.map { "任务编号 \($0)" } ?? ""
        let enTask: String = number.map { "Task no. \($0)" } ?? ""
        let zh: String = [follow, zhTask].filter { !$0.isEmpty }.joined(separator: " ")
        let en: String = [follow, enTask].filter { !$0.isEmpty }.joined(separator: " ")
        return CheinCopy(zh: zh, en: en)
    }

    /// A card the server sends without a title says what it is (QA-472). A sign-up to a theme carries only the theme's id;
    /// the mini-program writes 报名成功 and 路线暂不可用 itself.
    nonisolated static func untitled(_ kind: U3ChatLiveCard.Kind) -> CheinCopy {
        switch kind {
        case .signup: CheinCopy(zh: "报名成功", en: "You're signed up")
        case .route: CheinCopy(zh: "路线暂不可用", en: "Route unavailable")
        case .place: CheinCopy(zh: "共享位置", en: "Shared location")
        case .other: CheinCopy(zh: "通知", en: "Notice")
        }
    }

    nonisolated static func clock(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    /// 今天 19:24 · 昨天 22:10 · 12月1日 10:20 (the labels the page already reads).
    nonisolated static func timeLabel(_ date: Date, now: Date) -> CheinCopy {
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

    /// A notice the player opened in full (MP `openNotices`) stays open when the rows are written again: every re-read
    /// (8 s) rebuilt them, and the opened text folded back to three lines.
    nonisolated static func keepingOpened(_ rows: [L06Bubble], from shown: [L06Bubble]) -> [L06Bubble] {
        let opened: Set<String> = Set(shown.filter { (row: L06Bubble) -> Bool in row.expanded }.map { (row: L06Bubble) -> String in row.id })
        guard !opened.isEmpty else { return rows }
        var out: [L06Bubble] = rows
        for index in out.indices where opened.contains(out[index].id) {
            out[index].expanded = true
        }
        return out
    }

    /// Writes the current values into the page's chat model.
    func push() {
        if kind == .direct, let read = data?.request(conversationID: conversationID) { request = read }
        guard let box else { return }
        box.messages = Self.keepingOpened(bubbles(), from: box.messages)
        box.phase = modelPhase
        box.liveName = title
        box.noMore = !hasMore
        box.loadingEarlier = loadingOlder
        box.loadFailed = olderFailed
        box.muted = muted
        box.roomID = groupFaceID
        switch kind {
        case .system:
            box.peer = "sys"
        case .direct:
            // The server's request state, when it said one: 接受 / 删除 for the recipient, 等待对方接受 for the sender.
            if let request {
                box.request = request == .incoming
                box.gateSent = request == .waiting ? true : nil
            }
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
