import Foundation
import SwiftUI
import CheinDesign
import CheinRoute

// u3 · im-new (新消息) and im-requests (私信请求), 12-22 redesign: shared data and rules.
// Spec: handoff/u3/im-new.md, im-requests.md (branch proto/u3-spec-1222). Prototype: proto/pages/zzzzzz-u3/*.js.
// The stranger-DM gate itself is the one in IMRequests.swift / ChatView (`request`, `gateSent`): these types only
// carry its data into the new look; they do not decide who is a stranger.

/// A person in 新消息: a friend (常聊), a club / team member, or someone the player has no relationship with.
struct U3ImNewPerson: Identifiable, Hashable {
    enum Kind: Hashable { case friend, member, stranger }

    let id: String
    let name: CheinCopy
    /// Grey line: 昨天聊过 / 11月加入 for people you know, the city for strangers.
    let detail: CheinCopy
    let letter: String
    var picture: String? = nil
    var kind: Kind = .friend
    /// Live rows: the conversation this person's chat already has.
    var conversation: Int? = nil
    /// Live rows: the other person's member id, which gives the letter circle its colour (`L06Lists.personColor`).
    var member: Int? = nil

    func matches(_ query: String, lang: CheinLang) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return true }
        return [name.zh, name.en, name.text(lang)].contains { $0.localizedCaseInsensitiveContains(q) }
    }
}

struct U3ImNewGroup: Identifiable, Hashable {
    let id: String
    let title: CheinCopy
    let people: [U3ImNewPerson]
}

/// Sample people: prototype data only. The sets are compiled in Debug alone and handed out only while
/// `CheinData.samplesAllowed` (previews, CheinHost, tests; never with a live session). Release gets empty lists.
enum U3ImNewSamples {
    #if DEBUG
    private static let drawnOften: [U3ImNewPerson] = [
        U3ImNewPerson(id: "you", name: CheinCopy(zh: "阿柚", en: "Ayou"), detail: CheinCopy(zh: "昨天聊过", en: "Chatted yesterday"), letter: "柚", picture: "member/memoji-2.webp"),
        U3ImNewPerson(id: "lin", name: CheinCopy(zh: "林野", en: "Lin Ye"), detail: CheinCopy(zh: "昨天聊过", en: "Chatted yesterday"), letter: "野", picture: "member/memoji-1.webp"),
        U3ImNewPerson(id: "host", name: CheinCopy(zh: "老周", en: "Lao Zhou"), detail: CheinCopy(zh: "周三聊过", en: "Chatted Wednesday"), letter: "周", picture: "member/memoji-3.webp"),
        U3ImNewPerson(id: "bei", name: CheinCopy(zh: "小北", en: "Xiao Bei"), detail: CheinCopy(zh: "周一聊过", en: "Chatted Monday"), letter: "北"),
        U3ImNewPerson(id: "xia", name: CheinCopy(zh: "林夏", en: "Lin Xia"), detail: CheinCopy(zh: "12月8日聊过", en: "Chatted Dec 8"), letter: "夏")
    ]

    private static let drawnGroups: [U3ImNewGroup] = [
        U3ImNewGroup(id: "c1", title: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), people: [
            U3ImNewPerson(id: "chen", name: CheinCopy(zh: "陈默", en: "Chen Mo"), detail: CheinCopy(zh: "昨天聊过", en: "Chatted yesterday"), letter: "陈", kind: .member),
            U3ImNewPerson(id: "xu", name: CheinCopy(zh: "许言", en: "Xu Yan"), detail: CheinCopy(zh: "11月加入", en: "Joined in Nov"), letter: "许", kind: .member),
            U3ImNewPerson(id: "fang", name: CheinCopy(zh: "方圆", en: "Fang Yuan"), detail: CheinCopy(zh: "上周加入", en: "Joined last week"), letter: "方", picture: "member/avatar-default.webp", kind: .member)
        ]),
        U3ImNewGroup(id: "team-weekend", title: CheinCopy(zh: "周末小队", en: "Weekend squad"), people: [
            U3ImNewPerson(id: "mo", name: CheinCopy(zh: "墨墨", en: "Mo Mo"), detail: CheinCopy(zh: "周五聊过", en: "Chatted Friday"), letter: "墨", kind: .member),
            U3ImNewPerson(id: "qiao", name: CheinCopy(zh: "乔一", en: "Qiao Yi"), detail: CheinCopy(zh: "10月加入", en: "Joined in Oct"), letter: "乔", kind: .member)
        ])
    ]

    private static let drawnStrangers: [U3ImNewPerson] = [
        U3ImNewPerson(id: "xi", name: CheinCopy(zh: "林夕", en: "Lin Xi"), detail: CheinCopy(zh: "上海", en: "Shanghai"), letter: "夕", kind: .stranger),
        U3ImNewPerson(id: "yifan", name: CheinCopy(zh: "林一凡", en: "Lin Yifan"), detail: CheinCopy(zh: "杭州", en: "Hangzhou"), letter: "一", kind: .stranger),
        U3ImNewPerson(id: "chenyu", name: CheinCopy(zh: "陈雨", en: "Chen Yu"), detail: CheinCopy(zh: "苏州", en: "Suzhou"), letter: "雨", kind: .stranger)
    ]
    #endif

    static var often: [U3ImNewPerson] {
        #if DEBUG
        return CheinData.samplesAllowed ? drawnOften : []
        #else
        return []
        #endif
    }

    static var groups: [U3ImNewGroup] {
        #if DEBUG
        return CheinData.samplesAllowed ? drawnGroups : []
        #else
        return []
        #endif
    }

    static var strangers: [U3ImNewPerson] {
        #if DEBUG
        return CheinData.samplesAllowed ? drawnStrangers : []
        #else
        return []
        #endif
    }

    /// The query each sample state opens with (prototype STATE_Q); nothing outside samples.
    static func query(for state: String) -> String {
        guard CheinData.samplesAllowed else { return "" }
        return switch state {
        case "searching": "阿"
        case "no-result": "小王"
        case "stranger", "no-requests": "林"
        default: ""
        }
    }

    static var draft: String { CheinData.samplesAllowed ? "你好，我也常走武康路那条线，想约你周末一起" : "" }
}

/// Neutral shapes for the loading states, always drawn with `.redacted(reason: .placeholder)`: no person, no picture.
enum U3ImNewFiller {
    static let name = CheinCopy(zh: "名字", en: "Name")
    static let detail = CheinCopy(zh: "最近聊过", en: "Recent chat")
    static let message = CheinCopy(zh: "正在加载这条请求的内容，请稍等", en: "Loading what this request says, one moment")

    static func people(_ count: Int) -> [U3ImNewPerson] {
        (0..<count).map { U3ImNewPerson(id: "filler-\($0)", name: name, detail: detail, letter: "") }
    }
}
