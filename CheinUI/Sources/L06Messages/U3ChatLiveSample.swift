#if DEBUG
import CheinAssets
import CheinRoute
import SwiftUI

/// `im-chat@live` and `channel-chat@live` in CheinHost: the pages as a real conversation draws them, with the approved
/// pages' own messages. It answers what the server answers, so nothing shows here that a real chat cannot show.
@MainActor
final class U3ChatLiveSample: U3ChatLiveData {
    static func shows(_ route: L06Route) -> Bool {
        route.state == "live" && ["im-chat", "channel-chat"].contains(route.pageID) && CheinData.samplesAllowed
    }

    static func page(_ route: L06Route) -> some View {
        let room = route.pageID == "channel-chat"
        return L06ChatView(kind: room ? .room : .direct,
                           route: L06Route(pageID: route.pageID, state: "normal", params: ["conversation": "7"]),
                           liveKind: room ? .group : .direct, data: U3ChatLiveSample(room: room))
    }

    private let room: Bool
    init(room: Bool) { self.room = room }

    let isSignedIn = true
    let sessionKey = "sample"
    let accountKey = "sample"

    private static let me = U3ChatLiveSender(id: 1, name: "探索者", isMe: true)
    private static let host = U3ChatLiveSender(id: 11, name: "老陈", isMe: false)
    private static let lin = U3ChatLiveSender(id: 12, name: "林野", isMe: false)
    private static let you = U3ChatLiveSender(id: 13, name: "阿柚", isMe: false)

    /// `days` ago at hh:mm, in this device's time.
    private static func at(_ hour: Int, _ minute: Int, days: Int = 0) -> Date {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private func place(_ title: String, _ address: String) -> U3ChatLiveBody {
        .card(U3ChatLiveCard(kind: .place, title: title, lines: [address], topicID: nil))
    }

    private var messages: [U3ChatLiveMessage] {
        func say(_ id: Int, _ who: U3ChatLiveSender, _ body: U3ChatLiveBody, _ at: Date) -> U3ChatLiveMessage {
            U3ChatLiveMessage(id: id, sender: who, body: body, sentAt: at)
        }
        if room {
            return [
                say(1, Self.host, .text("各位今晚的外滩夜行照常，天气不错 🌙"), Self.at(18, 2)),
                say(2, Self.lin, .text("收到，我带两位朋友"), Self.at(18, 3)),
                say(3, Self.host, place("老码头", "上海市黄浦区中山南路 505 号"), Self.at(18, 4)),
                say(4, Self.you, .picture, Self.at(18, 5)),
                say(5, Self.lin, .poll(question: "结束以后去哪？"), Self.at(18, 6)),
                say(6, Self.host, .text("今晚 19:30 老码头集合 @探索者 记得带上次的通关卡"), Self.at(21, 4))
            ]
        }
        return [
            say(1, Self.you, .text("周六的苏州河胶片计划你去吗？"), Self.at(20, 11, days: 1)),
            say(2, Self.me, .text("去！第二站我想换个机位。"), Self.at(20, 12, days: 1)),
            say(3, Self.you, .card(U3ChatLiveCard(kind: .route, title: "苏州河胶片计划", lines: ["5.5 km", "5 个点"], topicID: 2)), Self.at(20, 13, days: 1)),
            say(4, Self.you, .text("这是路线，四个镜头点都标好了"), Self.at(21, 4, days: 1)),
            say(5, Self.you, place("四行仓库", "上海市静安区光复路 1 号"), Self.at(21, 5, days: 1)),
            say(6, Self.me, .text("好，14:00 见"), Self.at(21, 6, days: 1))
        ]
    }

    func conversation(id: Int) async -> U3ChatLiveConversation? {
        room ? U3ChatLiveConversation(id: 7, kind: .group, title: "外滩夜行俱乐部", peerID: nil, muted: false)
            : U3ChatLiveConversation(id: 7, kind: .direct, title: "阿柚", peerID: 13, muted: false)
    }

    func latest(conversationID: Int, fresh: Bool) async -> U3ChatLiveRead {
        .loaded(U3ChatLivePage(messages: messages, hasMore: false, blocked: false, blockedByMe: false))
    }

    func older(conversationID: Int) async -> U3ChatLiveRead {
        .loaded(U3ChatLivePage(messages: [], hasMore: false, blocked: nil, blockedByMe: nil))
    }

    func allowed(conversationID: Int, kind: U3ChatLiveKind) -> U3ChatLiveAllowed {
        U3ChatLiveAllowed(send: true, poll: room, mute: true, report: true, block: !room, hide: !room)
    }

    func attach(conversationID: Int, kind: U3ChatLiveKind) -> U3ChatLiveAttach { U3ChatLiveAttach(picture: true, route: true) }

    func poll(messageID: Int, conversationID: Int) async -> U3ChatLivePoll? {
        U3ChatLivePoll(messageID: messageID, creatorIsMe: false, question: "结束以后去哪？",
                       options: [.init(id: 1, title: "生煎", votes: 7), .init(id: 2, title: "便利店坐着", votes: 3), .init(id: 3, title: "直接回家", votes: 2)],
                       myOptionID: 1, open: true, deadline: nil, canVote: true, canClose: false)
    }

    func picture(messageID: Int, conversationID: Int) async -> Data? {
        #if canImport(UIKit)
        CheinAssets.uiImage("fe-night.jpg")?.jpegData(compressionQuality: 0.9)
        #else
        nil
        #endif
    }

    // A picture state: nothing is sent and nothing is changed.
    func send(text: String, conversationID: Int) async -> U3ChatLiveSend { U3ChatLiveSend(clientID: nil, result: .failed) }
    func retry(clientID: String, text: String, refused: Bool, conversationID: Int) async -> U3ChatLiveSend { U3ChatLiveSend(clientID: nil, result: .failed) }
    func send(_ attachment: U3ChatLiveAttachment, conversationID: Int) async -> U3ChatLiveSend { U3ChatLiveSend(clientID: nil, result: .failed) }
    func retryAttachment(clientID: String, attachment: U3ChatLiveAttachment, refused: Bool, conversationID: Int) async -> U3ChatLiveSend { U3ChatLiveSend(clientID: nil, result: .failed) }
    func markRead(conversationID: Int, afterNewMessages: Bool) async {}
    func setMuted(_ muted: Bool, conversationID: Int) async -> U3ChatLiveOutcome { .unavailable }
    func report(messageID: Int?, reason: String, conversationID: Int) async -> U3ChatLiveOutcome { .unavailable }
    func setBlocked(_ blocked: Bool, conversationID: Int) async -> U3ChatLiveOutcome { .unavailable }
    func hide(conversationID: Int) async -> U3ChatLiveOutcome { .unavailable }
    func vote(optionID: Int, messageID: Int, conversationID: Int) async -> U3ChatLivePoll? { nil }
    func closePoll(messageID: Int, conversationID: Int) async -> U3ChatLivePoll? { nil }
    func createPoll(question: String, options: [String], deadline: Date?, conversationID: Int) async -> U3ChatLiveOutcome { .unavailable }
    func pickPicture(conversationID: Int) async -> U3ChatLivePick { .cancelled }
    func routes(keyword: String, page: Int, conversationID: Int) async -> U3ChatLiveRoutePage? { nil }
    func held(conversationID: Int) -> [U3ChatLiveHeld] { [] }
    func letGo(clientID: String, conversationID: Int) -> Bool { false }
}

#Preview("聊天 · 真实会话") { L06MessagesScreen(pageID: "im-chat", state: "live").cheinMessagesPreview(true) }
#Preview("频道 · 真实会话") { L06MessagesScreen(pageID: "channel-chat", state: "live").cheinMessagesPreview(true) }
#endif
