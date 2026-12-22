import Foundation
import SwiftUI
import CheinDesign
import CheinRoute
import L19Games

// Lane city-messages (design/ui1-1222 BRIEF-5, phones A1 and A2): the pure rules, copy and greys of the 消息 screen beside
// City Orienteering's story. Tested in Tests/AppUnitTests/CheinCityMessagesTests.swift.

/// What the 消息 screen shows.
enum CheinCityMessagesState: Equatable {
    /// The app's sign-in state; back here after signing in.
    case signedOut
    /// The switch `playTogether` is off (or a route answered 404): only the recent conversations.
    case recent
    /// Switch on, no team: 还没有队伍, 找人一起玩, then the recent conversations.
    case noTeam
    /// In a team: the strip, the team's own chat (#664 `U3TeamChat`) and the quick phrases above its input.
    case team(L19CityTeam)
    /// The team ran out of time or was ended by its leader: said once, then the same as `noTeam`.
    case teamEnded
}

enum CheinCityMessagesRules {
    /// Order matters: signed out wins, then the switch, then the team.
    static func state(signedIn: Bool, available: Bool, team: L19CityTeam?, teamGone: Bool, now: Date = Date()) -> CheinCityMessagesState {
        guard signedIn else { return .signedOut }
        guard available else { return .recent }
        if let team {
            return team.ended(now: now) ? .teamEnded : .team(team)
        }
        return teamGone ? .teamEnded : .noTeam
    }

    /// The pager keeps all three screens alive, so the team chat is told when it is really in front of the player: only on
    /// 消息, with no channel sheet and no page over it. The chat looks at the scene phase itself.
    static func chatVisible(showing: CheinCityShell.Screen?, channelOpen: Bool, pageOpen: Bool) -> Bool {
        showing == .messages && !channelOpen && !pageOpen
    }

    /// The chat is rebuilt only when the conversation changes, so its draft survives Story and back and a second `fill`.
    static func chatIdentity(_ state: CheinCityMessagesState) -> Int? {
        if case .team(let team) = state { return team.conversationID }
        return nil
    }

    /// "还剩 1 小时 42 分": whole minutes from `expiresAt` (`L19CityTeam.minutesLeft`), never an assumed length.
    static func timeLeft(minutes: Int) -> CheinCopy {
        let m = max(0, minutes)
        if m >= 60 {
            let h = m / 60, r = m % 60
            return r == 0
                ? CheinCopy(zh: "还剩 \(h) 小时", en: "\(h) h left")
                : CheinCopy(zh: "还剩 \(h) 小时 \(r) 分", en: "\(h) h \(r) min left")
        }
        return CheinCopy(zh: "还剩 \(m) 分", en: "\(m) min left")
    }

    /// Faces on the strip: the people of this team the presence answer returned, then the player. Never invented faces;
    /// the number in the title is the server's `count`.
    static func faces(team: L19CityTeam, people: [L19CityPerson], me: String?) -> [String] {
        let mates = people.filter { $0.relation == .team }.prefix(max(0, min(team.count, L19CityTeam.seats) - 1))
        var letters = mates.map { initial($0.nickname) }
        if let me { letters.append(initial(me)) }
        return letters
    }

    static func initial(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.first.map(String.init) ?? "·"
    }

    /// Recent conversations under the team area: no message requests (they wait in 消息请求), newest first, at most 20.
    static func recent(_ rows: [CheinCityMessagesConversation]) -> [CheinCityMessagesConversation] {
        Array(rows.filter { !$0.isRequest }.sorted { ($0.lastAt ?? .distantPast) > ($1.lastAt ?? .distantPast) }.prefix(20))
    }
}

/// A conversation row, from the list the Messages tab already reads (`L06MessagesData.conversations()`).
struct CheinCityMessagesConversation: Identifiable, Equatable {
    let id: Int
    let title: CheinCopy
    let lastAt: Date?
    let unread: Int
    let isRequest: Bool
    let peerID: Int?

    /// The route the Messages tab uses today (IMListView `liveItem`): page `im-chat`, context `conversation`.
    var params: [String: String] {
        var params = ["conversation": String(id)]
        params["peer"] = peerID.map { "u\($0)" } ?? ""
        return params
    }
}

enum CheinCityMessagesCopy {
    static func team(_ count: Int) -> CheinCopy { CheinCopy(zh: "我们队 · \(count) 人", en: "Our team · \(count)") }
    static let openChannel = CheinCopy(zh: "打开频道", en: "Open the channel")
    static let noTeam = CheinCopy(zh: "还没有队伍", en: "No team yet")
    static let teamEnded = CheinCopy(zh: "这支队伍已经结束", en: "This team has ended")
    static let findPeople = CheinCopy(zh: "找人一起玩", en: "Find people to play with")
    static let recent = CheinCopy(zh: "最近的对话", en: "Recent conversations")
    static let noConversations = CheinCopy(zh: "还没有对话", en: "No conversations yet")
    static let loadFailed = CheinCopy(zh: "对话没有读到", en: "Couldn’t load your conversations")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let signedOut = CheinCopy(zh: "登录后查看消息", en: "Log in to view messages")
    static let signIn = CheinCopy(zh: "登录", en: "Log in")
    static let toTeam = CheinCopy(zh: "发给全队", en: "To the whole team")
    static let phraseFailed = CheinCopy(zh: "没有发出去，再点一次", en: "Not sent. Tap it again.")
    static let unavailable = CheinCopy(zh: "这一页现在打不开", en: "This page can’t open right now")
    static let unread = CheinCopy(zh: "有未读消息", en: "Unread messages")

    static func fallback(_ kind: L06Kind) -> CheinCopy {
        switch kind {
        case .system: return CheinCopy(zh: "城瘾小助手", en: "Chein Assistant")
        case .merchant: return CheinCopy(zh: "商家", en: "Merchant")
        case .group: return CheinCopy(zh: "群聊", en: "Group chat")
        case .direct: return CheinCopy(zh: "城瘾玩家", en: "Chein player")
        case .other: return CheinCopy(zh: "会话", en: "Conversation")
        }
    }

    /// Mirrors `L06LiveConversationKind` so the rules stay testable without the lane's types.
    enum L06Kind { case direct, system, merchant, group, other }
}

/// The approved phones' greys (`ui1-citygame` A2), private to this lane until U10 decides (PR "For U10").
enum CheinCityMessagesPalette {
    private static func grey(_ hex: Int) -> Color {
        // native-ok: the approved phones' neutral greys, private to this lane until U10 decides (PR "For U10")
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// `.scr.dk`.
    static let ground = Color.black
    /// `.qk span`, `.cmp` #1C1C1E.
    static let chip = grey(0x1C1C1E)
    /// `.qk span:active` #3A3A3C.
    static let chipPressed = grey(0x3A3A3C)
    /// `.tmh small`, `.cht .sys` #98989D.
    static let secondary = grey(0x98989D)
    /// `.tmh svg` chevron #636366.
    static let chevron = grey(0x636366)
    /// `.av` faces without a picture #6B6B70 → #3A3A3C.
    static let face = grey(0x545458)
}
