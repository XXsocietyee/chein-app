import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

// Live data of the channel page (`U3ChannelLivePage`): the clubs the signed-in person belongs to and their chats. The app
// registers `U3ChannelLiveData` (App/CheinDataL06MessagesLive.swift) on the readers the clubs page and the chat list use.

/// One server of the rail.
public struct U3ChannelLiveClub: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let members: Int
    public let logo: URL?
    public let cover: URL?

    public init(id: String, name: String, members: Int, logo: URL?, cover: URL?) {
        self.id = id
        self.name = name
        self.members = members
        self.logo = logo
        self.cover = cover
    }
}

/// One conversation.
public struct U3ChannelLiveChat: Sendable, Equatable, Identifiable {
    /// What the chat page is opened with; `kind` lets it open in its own look at once (rows for a group, bubbles for one person).
    var route: [String: String] {
        let look = switch kind {
        case .direct, .merchant: "direct"
        case .system: "system"
        case .team: "team"
        case .group: "group"
        }
        return ["conversation": String(id), "kind": look]
    }

    public enum Kind: Sendable, Equatable { case direct, system, merchant, team, group }

    public let id: Int
    public let kind: Kind
    /// Empty when the server sent no name.
    public let title: String
    /// The club this chat belongs to: a channel of that server, not a row of 消息.
    public let clubID: String?
    /// The club's own group chat; its other chats are channels with a name.
    public let isClubMain: Bool
    public let at: Date?
    public var unread: Int
    public var muted: Bool
    public let avatar: URL?
    /// The other person of a direct chat (their member id), for their letter colour; nil otherwise.
    public let peerID: Int?
    public let canMute: Bool
    public let canRemove: Bool
    /// The last message as the row's second line (the app's one rule); nil = no second line.
    public let line: U3ChannelLiveLine?

    public init(id: Int, kind: Kind, title: String, clubID: String? = nil, isClubMain: Bool = false, at: Date?, unread: Int,
                muted: Bool, avatar: URL? = nil, peerID: Int? = nil, canMute: Bool = true, canRemove: Bool = false,
                line: U3ChannelLiveLine? = nil) {
        self.id = id
        self.kind = kind
        self.title = title
        self.clubID = clubID
        self.isClubMain = isClubMain
        self.at = at
        self.unread = unread
        self.muted = muted
        self.avatar = avatar
        self.peerID = peerID
        self.canMute = canMute
        self.canRemove = canRemove
        self.line = line
    }
}

/// One collaboration invitation of 消息 (`POST api/coop/list`: `received` and `sent`), as zz-messages.js draws it: the other
/// side, the topic and the status. The invitation page itself (answer, withdraw, terms) is the app's; a tap opens it.
public struct U3ChannelLiveInvite: Sendable, Equatable, Identifiable {
    public enum Box: String, Sendable, Equatable { case received, sent }
    /// The server's `status` 0…5; nil for any other value (no chip, never a guessed state).
    public enum Status: Sendable, Equatable {
        case pending, accepted, declined, canceled, replaced, expired

        public init?(code: Int?) {
            switch code {
            case 0?: self = .pending
            case 1?: self = .accepted
            case 2?: self = .declined
            case 3?: self = .canceled
            case 4?: self = .replaced
            case 5?: self = .expired
            default: return nil
            }
        }
    }

    public let inviteID: Int
    public let box: Box
    /// The other side's name; empty when the server sent none.
    public let partner: String
    /// The topic's name; empty when the server sent none.
    public let topic: String
    public let status: Status?
    /// `createTime`; nil keeps the row without a time.
    public let at: Date?

    public var id: String { "\(box.rawValue).\(inviteID)" }

    public init(inviteID: Int, box: Box, partner: String, topic: String, status: Status?, at: Date?) {
        self.inviteID = inviteID
        self.box = box
        self.partner = partner
        self.topic = topic
        self.status = status
        self.at = at
    }
}

/// The last message of a chat as one line, for the device block list (`CheinBlocked`) and a language. The app hands
/// the rule in; the page only calls it, so a block changes the row on the next draw without a new read.
/// `key` says when two lines are the same (it is an in-memory hash, never the text).
public struct U3ChannelLiveLine: Sendable, Equatable {
    public let key: Int
    private let resolve: @Sendable (_ blocked: Set<Int>, _ zh: Bool) -> String?

    public init(key: Int, _ resolve: @escaping @Sendable (_ blocked: Set<Int>, _ zh: Bool) -> String?) {
        self.key = key
        self.resolve = resolve
    }

    /// Both languages, or nil when the rule gives no line.
    public func copy(blocked: Set<Int>) -> CheinCopy? {
        guard let zh = resolve(blocked, true), let en = resolve(blocked, false) else { return nil }
        return CheinCopy(zh: zh, en: en)
    }

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.key == rhs.key }
}

public enum U3ChannelLiveRead<Value: Sendable & Equatable>: Sendable, Equatable {
    case loaded(Value)
    case signedOut
    case offline
    case failed
}

@MainActor
public protocol U3ChannelLiveData: AnyObject, Sendable {
    var isSignedIn: Bool { get }
    /// Another value is another person: everything on the page is dropped.
    var accountKey: String { get }
    func clubs() async -> U3ChannelLiveRead<[U3ChannelLiveClub]>
    func chats() async -> U3ChannelLiveRead<[U3ChannelLiveChat]>
    /// The writes answer true only when the server's answer proves the change. False is not a refusal: the store reads the
    /// list back before it says the change failed.
    func markRead(chatID: Int) async -> Bool
    func setMuted(_ muted: Bool, chatID: Int) async -> Bool
    /// Takes the chat out of this person's list; a new message brings it back.
    func remove(chatID: Int) async -> Bool
    /// The club's own group chat: the conversation the server names for it (get or create), nil without such an answer.
    func clubChat(clubID: String) async -> Int?
    /// The collaboration invitations of this person, received and sent. The server gives rows only to those who can take
    /// part in a collaboration; everybody else gets an empty list.
    func invites() async -> U3ChannelLiveRead<[U3ChannelLiveInvite]>
    /// The app's invitation page for one row; nil when the app has none, and then the row is not drawn.
    func invitePage(_ invite: U3ChannelLiveInvite) -> AnyView?
}

public extension U3ChannelLiveData {
    /// A source that cannot ask the server for a club's chat has none to open.
    func clubChat(clubID: String) async -> Int? { nil }
    /// A source without the invitation read has none: 消息 draws no invitation row.
    func invites() async -> U3ChannelLiveRead<[U3ChannelLiveInvite]> { .loaded([]) }
    func invitePage(_ invite: U3ChannelLiveInvite) -> AnyView? { nil }
}

// MARK: - Rules

enum U3ChannelLiveRules {
    static let messages = "dm"

    /// What the page shows: 消息, a club or a game that is there now. Anything else (a club just left, a sample id) is 消息.
    static func selection(_ wanted: String, clubs: [String], guests: [String]) -> String {
        clubs.contains(wanted) || guests.contains(wanted) ? wanted : messages
    }

    /// 消息: every chat that is not a channel of a club on the rail, newest first. A chat whose club is not on the rail
    /// stays here, so no chat can get lost.
    static func messages(_ chats: [U3ChannelLiveChat], clubs: [String]) -> [U3ChannelLiveChat] {
        newestFirst(chats.filter { chat in !(chat.clubID.map(clubs.contains) ?? false) })
    }

    /// A club's channels: its own group chat first, then the others by name.
    static func rooms(_ chats: [U3ChannelLiveChat], clubID: String) -> [U3ChannelLiveChat] {
        chats.filter { $0.clubID == clubID }.sorted { one, two in
            if one.isClubMain != two.isClubMain { return one.isClubMain }
            return one.title == two.title ? one.id < two.id : one.title.localizedStandardCompare(two.title) == .orderedAscending
        }
    }

    static func newestFirst(_ chats: [U3ChannelLiveChat]) -> [U3ChannelLiveChat] {
        chats.sorted { one, two in
            let (a, b) = (one.at ?? .distantPast, two.at ?? .distantPast)
            return a == b ? one.id > two.id : a > b
        }
    }

    /// The number on 消息 and on a server; a muted chat does not count.
    static func unread(_ chats: [U3ChannelLiveChat]) -> Int {
        chats.reduce(0) { $0 + ($1.muted ? 0 : $1.unread) }
    }

    static func matches(_ chat: U3ChannelLiveChat, _ query: String, blocked: Set<Int> = []) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return true }
        let (title, kind) = (title(chat), kindLine(chat.kind))
        let line = chat.line?.copy(blocked: blocked)
        return [title.zh, title.en, kind.zh, kind.en, line?.zh ?? "", line?.en ?? ""]
            .contains { $0.localizedCaseInsensitiveContains(needle) }
    }

    /// The row's second line: the last message, or empty (no line). Never the kind of chat.
    static func line(_ chat: U3ChannelLiveChat, blocked: Set<Int>) -> CheinCopy {
        chat.line?.copy(blocked: blocked) ?? CheinCopy(zh: "", en: "")
    }

    static func title(_ chat: U3ChannelLiveChat) -> CheinCopy {
        let name = chat.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if chat.kind != .system, !name.isEmpty { return CheinCopy(zh: name, en: name) }
        return switch chat.kind {
        case .system: CheinCopy(zh: "城瘾小助手", en: "Chein Assistant")
        case .merchant: CheinCopy(zh: "商家", en: "Merchant")
        case .team: CheinCopy(zh: "队伍", en: "Team")
        case .group: CheinCopy(zh: "群聊", en: "Group chat")
        case .direct: CheinCopy(zh: "城瘾玩家", en: "Chein player")
        }
    }

    /// The second line. The list answer does not say whether its last text was recalled, so Core drops that text and the row
    /// names the kind of chat.
    static func kindLine(_ kind: U3ChannelLiveChat.Kind) -> CheinCopy {
        switch kind {
        case .system: CheinCopy(zh: "系统通知", en: "System notice")
        case .merchant: CheinCopy(zh: "商家消息", en: "Merchant message")
        case .team: CheinCopy(zh: "队伍频道", en: "Team channel")
        case .group: CheinCopy(zh: "群聊", en: "Group chat")
        case .direct: CheinCopy(zh: "私信", en: "Direct message")
        }
    }

    /// zz-messages.js tl(): 刚刚 · 5 分钟前 · 19:30 · 昨天 · 周三 · 12月1日; another year is written out.
    static func time(_ date: Date?, now: Date = Date(), calendar: Calendar = .current) -> CheinCopy {
        guard let date else { return CheinCopy(zh: "", en: "") }
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return CheinCopy(zh: "刚刚", en: "Just now") }
        if seconds < 3600 {
            let minutes = Int(seconds / 60)
            return CheinCopy(zh: "\(minutes) 分钟前", en: "\(minutes) min ago")
        }
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: date)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        if days == 0 {
            let clock = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
            return CheinCopy(zh: clock, en: clock)
        }
        if days == 1 { return CheinCopy(zh: "昨天", en: "Yesterday") }
        if days < 7 {
            let day = ((parts.weekday ?? 1) - 1) % 7
            return CheinCopy(zh: ["周日", "周一", "周二", "周三", "周四", "周五", "周六"][day],
                             en: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][day])
        }
        let (year, month, day) = (parts.year ?? 0, parts.month ?? 1, parts.day ?? 1)
        let name = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][(month - 1) % 12]
        if year == calendar.component(.year, from: now) { return CheinCopy(zh: "\(month)月\(day)日", en: "\(name) \(day)") }
        return CheinCopy(zh: "\(year)年\(month)月\(day)日", en: "\(name) \(day), \(year)")
    }

    // MARK: Invitations (zz-messages.js rowParts 'invite' / 'outvite')

    /// What 消息 lists: rows the app can open, newest first; a row without a server id or a page is not drawn.
    static func invites(_ list: [U3ChannelLiveInvite], canOpen: (U3ChannelLiveInvite) -> Bool) -> [U3ChannelLiveInvite] {
        var seen: Set<String> = []
        let kept: [U3ChannelLiveInvite] = list.filter { invite in
            invite.inviteID > 0 && seen.insert(invite.id).inserted && canOpen(invite)
        }
        return kept.sorted { one, two in
            let (a, b) = (one.at ?? .distantPast, two.at ?? .distantPast)
            return a == b ? one.inviteID > two.inviteID : a > b
        }
    }

    /// The other side, else the topic, else the kind of row.
    static func title(_ invite: U3ChannelLiveInvite) -> CheinCopy {
        let partner = invite.partner.trimmingCharacters(in: .whitespacesAndNewlines)
        if !partner.isEmpty { return CheinCopy(zh: partner, en: partner) }
        let topic = invite.topic.trimmingCharacters(in: .whitespacesAndNewlines)
        if !topic.isEmpty { return CheinCopy(zh: topic, en: topic) }
        return CheinCopy(zh: "合作邀请", en: "Collaboration invite")
    }

    /// 邀请你合作 · 主题 for a received one, 合作邀请 · 主题 for one this person sent; no topic, no second part.
    static func line(_ invite: U3ChannelLiveInvite) -> CheinCopy {
        let topic = invite.topic.trimmingCharacters(in: .whitespacesAndNewlines)
        let head: CheinCopy = invite.box == .received
            ? CheinCopy(zh: "邀请你合作", en: "Invited you to collaborate")
            : CheinCopy(zh: "合作邀请", en: "Collaboration invite")
        guard !topic.isEmpty else { return head }
        return CheinCopy(zh: "\(head.zh) · \(topic)", en: "\(head.en) · \(topic)")
    }

    static func tag(_ invite: U3ChannelLiveInvite) -> CheinCopy {
        invite.box == .received ? CheinCopy(zh: "邀请", en: "Invite") : CheinCopy(zh: "已发送", en: "Sent")
    }

    static func matches(_ invite: U3ChannelLiveInvite, _ query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return true }
        let (title, line) = (title(invite), line(invite))
        return [title.zh, title.en, line.zh, line.en].contains { $0.localizedCaseInsensitiveContains(needle) }
    }

    /// One list of 消息: chats and invitations by time, as zz-messages.js items() sorts them.
    static func entries(_ chats: [U3ChannelLiveChat], _ invites: [U3ChannelLiveInvite]) -> [U3ChannelLiveEntry] {
        let all: [U3ChannelLiveEntry] = chats.map { U3ChannelLiveEntry.chat($0) } + invites.map { U3ChannelLiveEntry.invite($0) }
        return all.enumerated().sorted { one, two in
            let (a, b) = (one.element.at ?? .distantPast, two.element.at ?? .distantPast)
            return a == b ? one.offset < two.offset : a > b
        }.map { $0.element }
    }

    /// What `channel-chat` opens a club's group chat with when the list did not hold it yet.
    static func clubChatRoute(_ conversationID: Int) -> [String: String] {
        ["conversation": String(conversationID), "kind": "group"]
    }

    static func members(_ count: Int) -> CheinCopy {
        guard count > 0 else { return CheinCopy(zh: "", en: "") }
        return CheinCopy(zh: "\(count) 位成员", en: count == 1 ? "1 member" : "\(count) members")
    }

    /// The same quiet tint for a server or a person each time (behind a letter, and under a cover that loads).
    static let tintCount = 4
    static func tintIndex(_ id: String) -> Int {
        id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % tintCount
    }

    static func letter(_ copy: CheinCopy, _ lang: CheinLang) -> String { String(copy.text(lang).prefix(1)).uppercased() }

    /// The club's own public link, the form the app and the mini-program open; nil without a share base.
    static func link(clubID: String) -> String? {
        guard CheinSendToChatRequest.isServerID(clubID) else { return nil }
        return CheinShareLink.link("pages/club/detail/index?id=\(clubID)")
    }
}

/// One row of 消息.
enum U3ChannelLiveEntry: Identifiable, Equatable {
    case chat(U3ChannelLiveChat)
    case invite(U3ChannelLiveInvite)

    var id: String {
        switch self {
        case .chat(let chat): "c:\(chat.id)"
        case .invite(let invite): "i:\(invite.id)"
        }
    }

    var at: Date? {
        switch self {
        case .chat(let chat): chat.at
        case .invite(let invite): invite.at
        }
    }
}

// MARK: - Store

/// What a mark, mute or delete came to. `unconfirmed`: no answer and no list to read it from, so neither done nor failed.
/// `gone`: another person is on the page now, so nothing is said.
enum U3ChannelLiveWrite: Equatable {
    case done
    case refused
    case unconfirmed
    case gone

    /// Several rows at once: the least certain result is the one said.
    static func worst(_ one: U3ChannelLiveWrite, _ two: U3ChannelLiveWrite) -> U3ChannelLiveWrite {
        let order: [U3ChannelLiveWrite] = [.done, .refused, .unconfirmed, .gone]
        let a: Int = order.firstIndex(of: one) ?? 0
        let b: Int = order.firstIndex(of: two) ?? 0
        return order[max(a, b)]
    }
}

/// The page's lists. They stay while the app runs, so the page opens with what it showed last and reads again behind it;
/// another account starts empty.
@MainActor
final class U3ChannelLiveStore: ObservableObject {
    static let shared = U3ChannelLiveStore()

    enum Trouble: Equatable { case offline, failed }

    /// nil: not read yet.
    @Published private(set) var clubs: [U3ChannelLiveClub]?
    @Published private(set) var chats: [U3ChannelLiveChat]?
    /// The collaboration invitations the app can open; empty until read, and when the server gives none. A failed read
    /// keeps what was read before and says nothing (the chats carry the page's states).
    @Published private(set) var invites: [U3ChannelLiveInvite] = []
    /// The last read of a list went wrong; what was read before it stays on the page.
    @Published private(set) var clubsTrouble: Trouble?
    @Published private(set) var chatsTrouble: Trouble?
    @Published private(set) var signedIn = false

    private var account: String?
    private var round = 0
    /// Writes under way, and how often one started or ended: a list read meanwhile may still hold the old state.
    private var writing = 0
    private var edits = 0
    private var readAt: Date?
    /// Coming back within this time shows what is there (the page is built again for each push and pop).
    static let freshFor: TimeInterval = 3
    var source: () -> (any U3ChannelLiveData)? = { CheinData.resolve((any U3ChannelLiveData).self) }

    init() {}

    /// Nothing to show yet and no answer: the skeleton.
    var isFirstLoad: Bool { signedIn && chats == nil && chatsTrouble == nil }
    var isOffline: Bool { chatsTrouble == .offline || clubsTrouble == .offline }
    var clubIDs: [String] { (clubs ?? []).map(\.id) }

    /// The person behind the page now; called before anything is drawn from the lists.
    func follow() {
        let data = source()
        let now = data?.isSignedIn == true ? data?.accountKey : nil
        if signedIn != (now != nil) { signedIn = now != nil }
        guard now != account else { return }
        account = now
        round += 1
        writing = 0
        readAt = nil
        if clubs != nil { clubs = nil }
        if chats != nil { chats = nil }
        if !invites.isEmpty { invites = [] }
        if clubsTrouble != nil { clubsTrouble = nil }
        if chatsTrouble != nil { chatsTrouble = nil }
    }

    /// Reads both lists. True when both are current.
    @discardableResult
    func load(force: Bool = true) async -> Bool {
        follow()
        guard signedIn, let data = source() else { return false }
        if !force, let readAt, Date().timeIntervalSince(readAt) < Self.freshFor { return true }
        round += 1
        let mine = round
        for _ in 0..<3 {
            let before = edits
            async let clubsRead = data.clubs()
            async let chatsRead = data.chats()
            async let invitesRead = data.invites()
            let (nextClubs, nextChats, nextInvites) = await (clubsRead, chatsRead, invitesRead)
            follow()
            // A newer read, or another person.
            guard mine == round else { return false }
            if case .loaded(let list) = nextInvites {
                let shown: [U3ChannelLiveInvite] = U3ChannelLiveRules.invites(list, canOpen: { data.invitePage($0) != nil })
                if shown != invites { invites = shown }
            }
            switch nextClubs {
            case .loaded(let list): (clubs, clubsTrouble) = (list, nil)
            case .offline: clubsTrouble = .offline
            case .failed, .signedOut: clubsTrouble = .failed
            }
            switch nextChats {
            case .loaded(let list):
                // Something was marked, muted or removed while the list was on its way: it may be from before that.
                guard writing == 0, before == edits else { continue }
                (chats, chatsTrouble) = (list, nil)
            case .offline: chatsTrouble = .offline
            case .failed, .signedOut: chatsTrouble = .failed
            }
            let done = clubsTrouble == nil && chatsTrouble == nil
            readAt = done ? Date() : nil
            return done
        }
        return false
    }

    /// The club's group chat for the person on the page now; nil when the server named none or the person changed.
    func clubChat(_ clubID: String) async -> Int? {
        follow()
        guard signedIn, let data = source() else { return nil }
        let captured = account
        let id = await data.clubChat(clubID: clubID)
        follow()
        guard account == captured, let id, id > 0 else { return nil }
        readAt = nil
        return id
    }

    /// The app's page for an invitation, for the person on the page now.
    func invitePage(_ invite: U3ChannelLiveInvite) -> AnyView? {
        follow()
        guard signedIn, invites.contains(invite) else { return nil }
        return source()?.invitePage(invite)
    }

    /// The invitation page was closed: it may have answered or withdrawn the invitation, so the next open reads again.
    func inviteClosed() { readAt = nil }

    /// The chat was opened: its own page tells the server, here the number goes at once.
    func opened(_ id: Int) {
        edits += 1
        readAt = nil
        edit(id) { $0.unread = 0 }
    }

    // MARK: Writes: shown at once, then settled by the server's answer or by the list read back

    func markRead(_ id: Int) async -> Bool { await markReadOutcome(id) == .done }
    func setMuted(_ muted: Bool, _ id: Int) async -> Bool { await setMutedOutcome(muted, id) == .done }
    func remove(_ id: Int) async -> Bool { await removeOutcome(id) == .done }

    func markReadOutcome(_ id: Int) async -> U3ChannelLiveWrite {
        guard let chat = chats?.first(where: { $0.id == id }) else { return .refused }
        guard chat.unread > 0 else { return .done }
        return await write(id, change: { edit(id) { $0.unread = 0 } },
                           undo: { edit(id) { $0.unread = max($0.unread, chat.unread) } },
                           applied: { (row: U3ChannelLiveChat?) -> Bool in row != nil && row?.unread == 0 }) {
            await $0.markRead(chatID: id)
        }
    }

    func setMutedOutcome(_ muted: Bool, _ id: Int) async -> U3ChannelLiveWrite {
        guard let chat = chats?.first(where: { $0.id == id }) else { return .refused }
        guard chat.muted != muted else { return .done }
        return await write(id, change: { edit(id) { $0.muted = muted } }, undo: { edit(id) { $0.muted = chat.muted } },
                           applied: { (row: U3ChannelLiveChat?) -> Bool in row?.muted == muted }) {
            await $0.setMuted(muted, chatID: id)
        }
    }

    func removeOutcome(_ id: Int) async -> U3ChannelLiveWrite {
        guard let chat = chats?.first(where: { $0.id == id }) else { return .refused }
        return await write(id, change: { self.chats?.removeAll { $0.id == id } }, undo: {
            if self.chats?.contains(where: { $0.id == id }) == false { self.chats?.append(chat) }
        }, applied: { (row: U3ChannelLiveChat?) -> Bool in row == nil }) { await $0.remove(chatID: id) }
    }

    /// A write the source does not confirm is not taken as refused: the server may have applied it. The list is read back
    /// once; the row there decides. Without a list (timeout, offline, 5xx) the change stays shown and is `.unconfirmed`,
    /// and the next open reads again.
    private func write(_ id: Int, change: () -> Void, undo: () -> Void, applied: (U3ChannelLiveChat?) -> Bool,
                       send: (any U3ChannelLiveData) async -> Bool) async -> U3ChannelLiveWrite {
        guard let data = source() else { return .refused }
        let person = account
        writing += 1
        edits += 1
        change()
        let done = await send(data)
        follow()
        guard account == person else { return .gone }
        if done {
            writing = max(0, writing - 1)
            edits += 1
            return .done
        }
        let back = await data.chats()
        follow()
        guard account == person else { return .gone }
        writing = max(0, writing - 1)
        edits += 1
        guard case .loaded(let list) = back else {
            readAt = nil
            return .unconfirmed
        }
        let row: U3ChannelLiveChat? = list.first(where: { $0.id == id })
        if applied(row) { return .done }
        undo()
        return .refused
    }

    private func edit(_ id: Int, _ change: (inout U3ChannelLiveChat) -> Void) {
        guard var list = chats, let index = list.firstIndex(where: { $0.id == id }) else { return }
        change(&list[index])
        chats = list
    }
}
