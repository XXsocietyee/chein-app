import Foundation
import SwiftUI
import CheinDesign
import CheinRoute

// u3 · im-requests (私信请求): capability switch, gate rules (sender side), request cards. See U3ImNewData.swift.

/// One capability switch per feature without an endpoint (handoff/u3 README rule 6), on the shared sample gate:
/// on only while `CheinData.samplesAllowed` (previews, CheinHost, tests; never in Release or with a live session)
/// until the backend ships the endpoint listed beside it.
enum U3ImRequestsCapability {
    /// Message requests: list / accept / ignore / withdraw / send-request. No endpoint on master yet.
    static var messageRequests: Bool { CheinData.samplesAllowed }
    /// Search for people beyond the player's own chats (club members, strangers). No endpoint on master yet.
    static var peopleSearch: Bool { CheinData.samplesAllowed }
}

/// The sender side of the stranger-DM gate (owner decision #33, App Review 1.2): one text message, no pictures,
/// no links, at most 200 characters; nothing more until the other person accepts (ChatView `gateSent`).
enum U3ImRequestsRules {
    static let maxLength = 200
    static let showListAbove = 5
    /// Drag distance (pt) past which a card leaves; a flick faster than `flickSpeed` (pt/s) leaves too.
    static let flyDistance: CGFloat = 90
    static let flickSpeed: CGFloat = 600
    static let maxTilt: Double = 14
    /// At most eight people in 常聊.
    static let oftenLimit = 8

    static func trimmed(_ text: String) -> String { String(text.prefix(maxLength)) }

    /// True when the text carries a link (the one request message is text only).
    static func hasLink(_ text: String) -> Bool {
        if text.range(of: #"(https?://|www\.|[A-Za-z0-9-]+\.(com|cn|net|org|io|me|top|xyz)\b)"#, options: [.regularExpression, .caseInsensitive]) != nil {
            return true
        }
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return false }
        return detector.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)) != nil
    }

    static func canSend(_ text: String) -> Bool {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return !value.isEmpty && value.count <= maxLength && !hasLink(value)
    }
}

/// What 发送请求 hands on: the chat opens in the waiting state of im-requests with these params.
struct U3ImRequestsSent: Hashable {
    let person: U3ImNewPerson
    let text: String
    let time: String

    var params: [String: String] {
        ["peer": person.id, "name": person.name.zh, "letter": person.letter, "city": person.detail.zh, "text": text, "time": time]
    }
}

/// One incoming request card. Built from the same data the inbox already has: `L06IMListSeed` request rows
/// (sample) or `L06LiveConversation.isRequest` (live list; accept / ignore need the endpoint).
struct U3ImRequestsCard: Identifiable, Hashable {
    let id: String
    let name: CheinCopy
    let letter: String
    var picture: String? = nil
    /// 你们都在外滩夜行俱乐部, or the city.
    let shared: CheinCopy?
    /// The one text message; nil when the live list did not send it.
    let text: CheinCopy?
    let time: String
    var conversation: Int? = nil
    /// Live cards: the sender's member id, when the answer has one; the letter circle takes its colour.
    var member: Int? = nil

    /// One person, one colour (`L06Lists.personColor`, as 消息 and the chat); grey without a member id.
    var letterFill: Color { member.map { L06Lists.personColor(memberID: $0) } ?? CheinColor.raised }

    var chatParams: [String: String] {
        if let conversation { return ["conversation": String(conversation)] }
        return ["peer": name.zh, "name": name.zh]
    }
}

/// Sample requests: compiled in Debug alone, handed out only while `CheinData.samplesAllowed`. Release gets none.
@MainActor
enum U3ImRequestsSamples {
    #if DEBUG
    private static let drawn: [U3ImRequestsCard] = [
        U3ImRequestsCard(id: "xu", name: CheinCopy(zh: "许言", en: "Xu Yan"), letter: "许", shared: CheinCopy(zh: "你们都在外滩夜行俱乐部", en: "You're both in Bund Night Walk Club"), text: CheinCopy(zh: "嗨，上次在老码头你帮我们拍的合照，可以发我一份吗？", en: "Hi, could you send me the group photo you took for us at Old Dock?"), time: "今天 20:41"),
        U3ImRequestsCard(id: "chen", name: CheinCopy(zh: "陈默", en: "Chen Mo"), letter: "陈", shared: CheinCopy(zh: "你们都在外滩夜行俱乐部", en: "You're both in Bund Night Walk Club"), text: CheinCopy(zh: "周五那场还有位置吗，我想带一个朋友。", en: "Is there still room on Friday? I'd like to bring a friend."), time: "今天 18:05"),
        U3ImRequestsCard(id: "fang", name: CheinCopy(zh: "方圆", en: "Fang Yuan"), letter: "方", shared: CheinCopy(zh: "杭州", en: "Hangzhou"), text: CheinCopy(zh: "你好，看到你发的苏州河路线，想问问全程大概多久？", en: "Hi, I saw your Suzhou Creek route. About how long does it take?"), time: "昨天 22:30")
    ]

    private static let extra: [U3ImRequestsCard] = [
        U3ImRequestsCard(id: "he", name: CheinCopy(zh: "阿禾", en: "A He"), letter: "阿", shared: CheinCopy(zh: "你们都在周末小队", en: "You're both in Weekend squad"), text: CheinCopy(zh: "上次组队我们差一点通关，下次还一起吗？", en: "We almost cleared it last time. Team up again?"), time: "12月10日"),
        U3ImRequestsCard(id: "ning", name: CheinCopy(zh: "宁宁", en: "Ning Ning"), letter: "宁", shared: CheinCopy(zh: "苏州", en: "Suzhou"), text: CheinCopy(zh: "想问一下武康路那条线适合带小朋友吗？", en: "Is the Wukang Road route good for kids?"), time: "12月8日")
    ]

    /// The inbox's own request rows (鹿鸣, Sam) as cards: same people, same one message.
    private static var inbox: [U3ImRequestsCard] {
        L06IMListSeed.items().filter(\.request).map { item in
            let name = item.route?.context?["name"] ?? item.title.zh
            return U3ImRequestsCard(id: item.id, name: item.title, letter: String(name.prefix(1)).uppercased(),
                                    shared: CheinCopy(zh: "上海", en: "Shanghai"), text: item.preview ?? CheinCopy(zh: "", en: ""),
                                    time: item.route?.context?["time"] ?? "")
        }
    }
    #endif

    static func cards(for state: String) -> [U3ImRequestsCard] {
        #if DEBUG
        guard CheinData.samplesAllowed else { return [] }
        switch state {
        case "one": return Array(drawn.prefix(1))
        case "many", "list": return drawn + inbox + extra
        case "empty": return []
        default: return drawn
        }
        #else
        return []
        #endif
    }
}

extension U3ImRequestsCard {
    /// The loading card: neutral words under `.redacted(reason: .placeholder)`.
    static let filler = U3ImRequestsCard(id: "filler", name: U3ImNewFiller.name, letter: "", shared: U3ImNewFiller.detail,
                                         text: U3ImNewFiller.message, time: "")
}
