#if DEBUG
import Foundation
import CheinRoute

// u3 · 12-22 send-to-chat: prototype people and items for previews and CheinHost only. Compiled only in Debug;
// `CheinData.samplesAllowed` / `showsSample` still decides whether they are shown. Never live data.
// Same names and pictures as handoff/u3b/send-to-chat.html phone 1 and proto/pages/zzzzzz-u3/send-to-chat.js.

enum U3SendToChatSamples {
    static let recent: [U3SendToChatChat] = [
        U3SendToChatChat(id: "u3-ayou", name: "阿柚", picture: .asset("member/memoji-2.webp")),
        U3SendToChatChat(id: "u3-waitan", name: "外滩夜行", isGroup: true, picture: .asset("club_apply_hero.jpg")),
        U3SendToChatChat(id: "u3-linye", name: "林野", picture: .asset("member/memoji-1.webp")),
        U3SendToChatChat(id: "u3-laozhou", name: "老周", picture: .asset("member/memoji-3.webp")),
        U3SendToChatChat(id: "u3-xiaobei", name: "小北"),
        U3SendToChatChat(id: "u3-weekend", name: "周末小队", isGroup: true, picture: .asset("midlife-day.jpg")),
        U3SendToChatChat(id: "u3-linxia", name: "林夏"),
        U3SendToChatChat(id: "u3-momo", name: "墨墨"),
    ]

    /// Found only by search; 林木 only accepts message requests and is never listed.
    static let more: [U3SendToChatChat] = [
        U3SendToChatChat(id: "u3-ajie", name: "阿杰"),
        U3SendToChatChat(id: "u3-xiaolin", name: "小林", picture: .asset("member/avatar-default.webp")),
        U3SendToChatChat(id: "u3-suzhouhe", name: "苏州河摄影社", isGroup: true, picture: .asset("shanghai-slice.jpg")),
        U3SendToChatChat(id: "u3-linmu", name: "林木", requestsOnly: true),
    ]

    static let theme = U3SendToChatItem(kind: .theme, id: "sample-theme", title: "老建筑年份线索", line: "6 站 · 3.2 公里 · 上海",
                                        picture: .asset("midlife-day.jpg"))
    static let event = U3SendToChatItem(kind: .event, id: "sample-event", title: "外滩夜行", line: "12月26日 周六 19:30 · 老码头",
                                        picture: .asset("club_apply_hero.jpg"))
    static let club = U3SendToChatItem(kind: .club, id: "sample-club", title: "外滩夜行俱乐部", line: "上海 · 86 人",
                                       picture: .asset("fe-night.jpg"))
}

/// Sample data: 林野's first send does not go through, so part failure and retry can be tried.
@MainActor
final class U3SendToChatSampleData: U3SendToChatData {
    var isSignedIn: Bool
    var isOffline: Bool
    let cards = U3SendToChatCards.routeOnly
    let searchesServer = true
    private let chats: [U3SendToChatChat]
    private let stall: Bool
    private var tried: Set<String> = []

    init(signedIn: Bool = true, offline: Bool = false, chats: [U3SendToChatChat] = U3SendToChatSamples.recent, stall: Bool = false) {
        self.isSignedIn = signedIn
        self.isOffline = offline
        self.chats = chats
        self.stall = stall
    }

    func recentChats(limit: Int) async throws -> [U3SendToChatChat] {
        if stall { try await Task.sleep(for: .seconds(3600)) }
        return Array(chats.prefix(limit))
    }

    func searchChats(_ query: String) async throws -> [U3SendToChatChat] {
        (U3SendToChatSamples.recent + U3SendToChatSamples.more).filter { $0.name.contains(query) }
    }

    func send(_ message: U3SendToChatOutgoing) async -> U3SendToChatOutcome {
        try? await Task.sleep(for: .milliseconds(600))
        if message.conversationID == "u3-linye", tried.insert(message.clientID).inserted { return .failed }
        return .sent
    }

    func arrived(_ message: U3SendToChatOutgoing) async -> Bool? { nil }
}
#endif
