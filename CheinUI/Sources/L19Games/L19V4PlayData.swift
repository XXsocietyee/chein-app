import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

// v4 (owner 12-19, `CheinFeature.v4Review1219`): data behind the play-session 更多 tools sheet.
// Prototype: proto/pages/gameplay/zzz-1219c-play-menu.js + zz-team-broadcast.js (branch proto/integrated-1218, §§ C-3, R2-4).
// Mini-program: chengyinhub-xcx pages/play/index.js (loadPlayContact, openBoard, loadTeamProgress, leadBroadcast).
//
// Endpoints the app maps (App/CheinDataL19GamesLive.swift):
// - GET  api/play/contact           {activityId} | {topicId, nodeId?} -> {kind, name, phone}   (联系主办 / 联系商家)
// - GET  api/play/leaderboard       {activityId | topicId}            -> {list[], me}          (同行者榜)
// - GET  api/club/lead/team-progress {activityId}                      -> {arrived, total, members[], broadcast, isLeader}
// - POST api/club/lead/broadcast    {activityId, text}  — leader only (server: 只有队长可以广播)
// Missing (handoff/NATIVE-V4-PLAY.md): a player broadcast, per-member live positions, the director's 允许队员广播 switch.

/// 联系主办 / 联系商家: the mini-program only dials; the number is shown in the A alert's call step, never on the row.
public struct L19PlayContactInfo: Sendable, Equatable {
    public let merchant: Bool
    public let name: String
    public let phone: String

    public init(merchant: Bool, name: String, phone: String) {
        self.merchant = merchant
        self.name = name
        self.phone = phone
    }
}

/// One 同行者榜 row (`/api/play/leaderboard` list[]). `score` is the completed stops.
public struct L19BoardRow: Sendable, Equatable, Identifiable {
    public let id: Int
    public let rank: Int?
    public let name: String
    public let score: Int
    public let time: String?

    public init(id: Int, rank: Int?, name: String, score: Int, time: String? = nil) {
        self.id = id
        self.rank = rank
        self.name = name
        self.score = score
        self.time = time
    }
}

public struct L19BoardRead: Sendable, Equatable {
    public let rows: [L19BoardRow]
    public let me: L19BoardRow?

    public init(rows: [L19BoardRow], me: L19BoardRow?) {
        self.rows = rows
        self.me = me
    }
}

/// One member in 队伍位置. `x` / `y` (0…100 on the route map) only when a per-member position exists —
/// no endpoint sends one yet, so live members never carry a point.
public struct L19TeamMember: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let leader: Bool
    public let me: Bool
    public let arrived: Bool
    /// 已到第 n 站 · 14:32 / 去往第 n 站 · 约 3 分钟 — empty when the server does not say.
    public let detail: CheinCopy?
    public let x: Double?
    public let y: Double?

    public init(id: Int, name: String, leader: Bool, me: Bool, arrived: Bool, detail: CheinCopy? = nil, x: Double? = nil, y: Double? = nil) {
        self.id = id
        self.name = name
        self.leader = leader
        self.me = me
        self.arrived = arrived
        self.detail = detail
        self.x = x
        self.y = y
    }
}

public struct L19TeamRead: Sendable, Equatable {
    public let teamName: String
    public let arrived: Int
    public let total: Int
    public let isLeader: Bool
    public let members: [L19TeamMember]
    /// The text the leader pinned for the team (`team-progress.broadcast`), shown as the 广播 banner.
    public let broadcast: String?
    public let broadcastFrom: String?

    public init(teamName: String, arrived: Int, total: Int, isLeader: Bool, members: [L19TeamMember], broadcast: String?, broadcastFrom: String? = nil) {
        self.teamName = teamName
        self.arrived = arrived
        self.total = total
        self.isLeader = isLeader
        self.members = members
        self.broadcast = broadcast
        self.broadcastFrom = broadcastFrom
    }
}

public enum L19BroadcastOutcome: Sendable, Equatable {
    case sent(reached: Int)
    case refused(String)
    /// The write is not proven (network loss): never shown as sent.
    case unknown
    /// No endpoint lets this player broadcast (only the leader may, server side).
    case unavailable
}

/// The v4 tools-sheet reads. Registered by the app next to `L19GamesData`; previews, CheinHost and the Debug review
/// build fall back to `L19V4Sample`.
@MainActor
public protocol L19PlayToolsData: AnyObject {
    func l19Contact(scope: L19PlayScope) async -> L19PlayContactInfo?
    func l19Board(scope: L19PlayScope) async -> CheinLoad<L19BoardRead>
    func l19Team(scope: L19PlayScope) async -> CheinLoad<L19TeamRead>
    /// Leader broadcast to the own team only (`api/club/lead/broadcast`). Players get `.unavailable`.
    func l19Broadcast(scope: L19PlayScope, text: String) async -> L19BroadcastOutcome
}

/// Prototype sample (zzz-1219c-play-menu.js TEAM / BOARD / CONTACT, zz-team-broadcast.js). Debug only.
enum L19V4Sample {
    static let club = L19PlayContactInfo(merchant: false, name: "外滩夜行俱乐部", phone: "021 6321 0419")
    static let clubEN = L19PlayContactInfo(merchant: false, name: "Bund Night Walk club", phone: "021 6321 0419")
    static let shop = L19PlayContactInfo(merchant: true, name: "一只猫咖啡", phone: "021 6431 2291")
    static let shopEN = L19PlayContactInfo(merchant: true, name: "One Cat Café", phone: "021 6431 2291")

    static func contact(free: Bool, lang: CheinLang) -> L19PlayContactInfo {
        if free { return lang == .en ? shopEN : shop }
        return lang == .en ? clubEN : club
    }

    static func board(lang: CheinLang) -> L19BoardRead {
        let en = lang == .en
        return L19BoardRead(rows: [
            L19BoardRow(id: 1, rank: 1, name: en ? "Lin Ye" : "林野", score: 6, time: "0:38"),
            L19BoardRow(id: 2, rank: 2, name: en ? "A Qing" : "阿青", score: 5, time: "0:35"),
            L19BoardRow(id: 3, rank: 3, name: en ? "Xiaoman" : "小满", score: 5, time: "0:41"),
            L19BoardRow(id: 4, rank: 4, name: en ? "Ayou" : "阿柚", score: 4, time: "0:29"),
        ], me: L19BoardRow(id: 9, rank: 2, name: en ? "Me" : "我", score: 5, time: "0:42"))
    }

    static let emptyBoard = L19BoardRead(rows: [], me: L19BoardRow(id: 9, rank: nil, name: "我", score: 0))

    static func team(lang: CheinLang) -> L19TeamRead {
        let en = lang == .en
        func at(_ time: String) -> CheinCopy { CheinCopy(zh: "已到第 4 站 · \(time)", en: "At stop 4 · \(time)") }
        return L19TeamRead(
            teamName: en ? "Team 3 · Suhe" : "三队 · 苏河",
            arrived: 3,
            total: 4,
            isLeader: false,
            members: [
                L19TeamMember(id: 1, name: en ? "Ayou" : "阿柚", leader: true, me: false, arrived: true, detail: at("14:32"), x: 46, y: 41),
                L19TeamMember(id: 2, name: en ? "Me" : "我", leader: false, me: true, arrived: true, detail: at("14:34"), x: 47, y: 43),
                L19TeamMember(id: 3, name: en ? "Xiaoman" : "小满", leader: false, me: false, arrived: true, detail: at("14:35"), x: 45, y: 40),
                L19TeamMember(id: 4, name: en ? "Lin Ye" : "林野", leader: false, me: false, arrived: false,
                              detail: CheinCopy(zh: "去往第 4 站 · 约 3 分钟", en: "Heading to stop 4 · about 3 min"), x: 56, y: 36),
            ],
            broadcast: en ? "We’re at the Post Office — 6 statues, don’t miscount" : "我们到邮政大楼了，雕像一共 6 座，后面的队别数错",
            broadcastFrom: en ? "Ayou · Team 2" : "阿柚 · 二队"
        )
    }

    /// The route pins baked onto the dark map (gameplay/_common.js GP.routePins, first 7), 0…100.
    static let pins: [(x: Double, y: Double)] = [(82, 22), (70, 26), (58, 34), (46, 41), (46, 55), (52, 68), (66, 74)]
}

extension L19Session {
    /// The v4 menu is on for play-session while the review flag is on.
    var v4Menu: Bool { CheinFeature.v4Review1219 && pageID == "play-session" }

    /// Free explore (自由探索) uses 联系商家 and the short tool list.
    var v4Free: Bool { state == "free" || state == "menu-free" || livePlay?.mode == .free }

    /// A registered v4 tools provider, or nil (previews and the Debug review build then use the sample).
    var toolsData: L19PlayToolsData? { CheinData.resolve(L19PlayToolsData.self) }

    var playScope: L19PlayScope? { L19PlayScope.from(params: routeParams) }

    /// Samples are for previews / CheinHost and, under the review flag, for the Debug review build.
    var v4SamplesAllowed: Bool { CheinData.samplesAllowed || CheinFeature.v4Review1219 }
}
