import Foundation
import SRCore

// 游玩菜单里的卡：背包、线索、证据、提示、奖励、记录、这一趟、我的状态、人物表、设置。
// 主机把现有接口读到的东西填进 `StoryToolsRead`，卡片只摆，不算。
// 是 nil 的都是「没读到，或者服务器没有」：那一格、那一行不出现，不写 0，不写横线。

public enum StoryToolsKind: String, CaseIterable, Sendable { case bag, clues, evidence, hints, rewards, record, recap, status, cast, settings }

/// 一站。走别的分支、这一局到不了的站不放进来。
public struct StoryToolsStop: Identifiable, Equatable, Sendable {
    /// 这一站在全部站里的固定序号，和 run.road.now、items[].stop 同一套。
    public let id: Int
    public var name: String, chapterID: String, done: Bool
    /// 玩家自己的答案；没有就用作者写的过关那句。
    public var answer: String?, pass: String?
    public var photo: URL?
    /// nil：没读到这一站的提示记录。空数组：没用过。
    public var hints: [String]?
    public var score: Int?
    /// 奖励已经领走了（`/api/play/journey/backpack` 的 state）。
    public var claimed: Bool
    public init(id: Int, name: String, chapterID: String = "", done: Bool = false, answer: String? = nil, pass: String? = nil, photo: URL? = nil,
                hints: [String]? = nil, score: Int? = nil, claimed: Bool = false) {
        self.id = id; self.name = name; self.chapterID = chapterID; self.done = done; self.answer = answer; self.pass = pass
        self.photo = photo; self.hints = hints; self.score = score; self.claimed = claimed
    }
}

/// 没开掷骰的主题自己的背包（`/api/play/theme/state`）。
public struct StoryThemeBag: Equatable, Sendable {
    public struct Value: Identifiable, Equatable, Sendable {
        public let id: String
        public var name: String, value: String, max: String?
        public init(id: String, name: String, value: String, max: String? = nil) { self.id = id; self.name = name; self.value = value; self.max = max }
    }
    public var values: [Value], items: [StoryThing], pending: [StoryThing], used: Int, capacity: Int
    public init(values: [Value] = [], items: [StoryThing] = [], pending: [StoryThing] = [], used: Int = 0, capacity: Int = 6) {
        self.values = values; self.items = items; self.pending = pending; self.used = used; self.capacity = capacity
    }
}

/// 背包里的一件。
public struct StoryThing: Identifiable, Equatable, Sendable {
    public enum Source: Hashable, Sendable {
        /// `asked`：问话送的那件。同一站可能两件都有，要分开认。
        case run(stop: Int, asked: Bool = false)
        case theme(String)
        /// Never send a different source as an "ask" item on the legacy transport.
        case other(stop: Int, from: String)
    }
    public enum Effect: Equatable, Sendable {
        case stat(StatKind, Int)
        case keepsake          // 纪念品，不能使用
        case text(String)      // 主题自己写的
        case none
    }
    public var source: Source
    public var name: String, effect: Effect, count: Int, slots: Int
    /// 从哪一站来的。
    public var from: String?
    public var picture: URL?
    public var waiting: Bool, canUse: Bool, canDrop: Bool
    public var id: Source { source }
    public init(source: Source, name: String, effect: Effect = .none, count: Int = 1, slots: Int = 1, from: String? = nil, picture: URL? = nil,
                waiting: Bool = false, canUse: Bool = false, canDrop: Bool = false) {
        self.source = source; self.name = name; self.effect = effect; self.count = count; self.slots = slots; self.from = from; self.picture = picture
        self.waiting = waiting; self.canUse = canUse; self.canDrop = canDrop
    }
}

public struct StoryToolsClue: Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String?, text: String?, from: String?
    public init(id: String, name: String? = nil, text: String? = nil, from: String? = nil) { self.id = id; self.name = name; self.text = text; self.from = from }
}

public struct StoryToolsPast: Identifiable, Equatable, Sendable {
    public let id: Int
    public var title: String, date: String?, summary: String?
    public init(id: Int, title: String, date: String? = nil, summary: String? = nil) { self.id = id; self.title = title; self.date = date; self.summary = summary }
}

/// 人物表的一位。
public struct StoryToolsPerson: Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String, role: String?
    public var avatarURL: URL?
    public var clues: [Clue]
    public var redacted: Bool
    public var gender: String?
    public init(id: String, name: String, role: String? = nil, avatarURL: URL? = nil, gender: String? = nil,
                clues: [Clue] = [], redacted: Bool = false) {
        self.id = id; self.name = name; self.role = role; self.gender = gender
        self.avatarURL = avatarURL; self.clues = clues; self.redacted = redacted
    }
}

/// 设置里的一个开关。主机能管的才给，没给的不出现。
public struct StoryToolsSetting: Identifiable, Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable { case motion, bigText, voice, music }
    public var kind: Kind, isOn: Bool
    public var id: Kind { kind }
    public init(_ kind: Kind, isOn: Bool) { self.kind = kind; self.isOn = isOn }
}

/// 几张卡共用的一份。换账号、换局 `scope` 就变，旧的那份不会接着显示。
public struct StoryToolsRead: Equatable, Sendable {
    public var scope: String, topic: String, stops: [StoryToolsStop]
    /// 正在读的那一章。
    public var chapterID: String?
    /// 掷骰的一局。nil：这个主题没有掷骰，生命体力看 `bag.values`。
    public var run: RunState?
    public var pet: Pet
    public var bag: StoryThemeBag?
    public var clues: [StoryToolsClue]
    /// 打开着哪一站的题。没有就是该去的那一站。
    public var openStop: Int?
    public var seconds: Int?, kilometres: String?
    /// 结算时的原始站点事实。键同 StoryToolsStop.id。旧主机没保留 usedHints 是否缺失。
    public var roadPickups: [Int: StoryRoadPickup.Item] = [:]
    public var roadMeters: Int?
    public var roadPart: String? {
        guard let run, let leg = run.leg.leg, leg.stop == current?.id else { return nil }
        return leg.part
    }
    public var roadSource: StoryRoadPickup.Item? {
        guard let run, let stop = current, !stop.done, !isCarol, roadPart == nil,
              run.sessionId?.isEmpty == false, !run.place.quiet.contains(stop.id) else { return nil }
        return roadPickups[stop.id]
    }
    public var blockedPickups: Set<String> {
        var ids = Set((run?.items ?? []).map(\.id))
        if let id = run?.lostItem?.id { ids.insert(id) }
        for item in (bag?.items ?? []) + (bag?.pending ?? []) {
            if case .theme(let id) = item.source { ids.insert(id) }
        }
        return Set(ids.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) })
    }
    public var tripNodes: [Int: StoryTrip.Node] = [:]
    /// 结局的名字。没走完是 nil。
    public var ending: String?
    /// 评语落款的角色。
    public var speaker: String?
    /// 服务器发的成就。
    public var medals: [String]
    public var past: [StoryToolsPast]
    /// 掷骰局的东西长什么样：按 id 给图。
    public var pictures: [String: URL]
    /// 每一章的配图，按章 id。那一站没有照片时，收藏上用它。
    public var covers: [String: URL]
    /// 玩家的名字，写在「我的状态」上。
    public var you: String?
    public var people: [StoryToolsPerson]
    public var walkingVoice: StoryWalkingVoice?
    public var sessionID: String?
    public var completedChapters: Set<String> = []
    public var isCarol = false
    public var settings: [StoryToolsSetting]

    public init(scope: String, topic: String, stops: [StoryToolsStop], chapterID: String? = nil, run: RunState? = nil, pet: Pet = .peng, bag: StoryThemeBag? = nil,
                clues: [StoryToolsClue] = [], openStop: Int? = nil, seconds: Int? = nil, kilometres: String? = nil, ending: String? = nil,
                speaker: String? = nil, medals: [String] = [], past: [StoryToolsPast] = [], pictures: [String: URL] = [:],
                covers: [String: URL] = [:], you: String? = nil, people: [StoryToolsPerson] = [], settings: [StoryToolsSetting] = []) {
        self.scope = scope; self.topic = topic; self.stops = stops; self.chapterID = chapterID; self.run = run; self.pet = pet; self.bag = bag; self.clues = clues
        self.openStop = openStop; self.seconds = seconds; self.kilometres = kilometres; self.ending = ending; self.speaker = speaker
        self.medals = medals; self.past = past; self.pictures = pictures
        self.covers = covers; self.you = you; self.people = people; self.settings = settings
    }

    var done: [StoryToolsStop] { stops.filter(\.done) }
    var photos: [StoryToolsStop] { stops.filter { $0.photo != nil } }

    /// 该去的那一站。有掷骰听服务器的 road；没有掷骰的主题和小程序一样，是第一个没做完的。
    public var current: StoryToolsStop? {
        if let run { return run.road.over ? nil : stops.first { $0.id == run.road.now } }
        return stops.first { !$0.done }
    }

    /// 菜单里这一行出不出现。证据、背包、线索没有东西也能打开；没有该去的站就没有提示；没走完就没有「这一趟」。
    public func offers(_ kind: StoryToolsKind) -> Bool {
        switch kind {
        case .bag: run?.stat != nil || bag != nil || !roster.isEmpty
        case .clues, .evidence, .record, .rewards: !stops.isEmpty
        case .hints: hintStop != nil
        case .recap: ending != nil
        case .status: run?.stat != nil
        case .cast: !roster.isEmpty
        case .settings: !settings.isEmpty
        }
    }
    var hintStop: StoryToolsStop? { openStop.flatMap { id in stops.first { $0.id == id } } ?? current }
}

/// 卡片上按了什么。主机去问服务器，问完给一份新的 `StoryToolsRead`。
public enum StoryToolsAct: Equatable, Sendable {
    case use(StoryThing.Source), drop(StoryThing.Source), take(StoryThing.Source)
    case recover           // 去打恢复球
    case reload
    case set(StoryToolsSetting.Kind, Bool)

    /// 掷骰局的东西走 `POST item`；主题自己的走原来的背包接口。
    public var run: RunAct? {
        switch self {
        case .take(.other(let stop, let from)): .item(stop: stop, .take, from: from)
        case .use(.other(let stop, let from)) where from != "part": .item(stop: stop, .use, from: from)
        case .drop(.other(let stop, let from)) where from != "part" && !from.contains("mid") && !from.contains("end"):
            .item(stop: stop, .drop, from: from)
        case .use(.run(let stop, let asked)): .item(stop: stop, .use, asked: asked)
        case .drop(.run(let stop, let asked)): .item(stop: stop, .drop, asked: asked)
        case .take(.run(let stop, let asked)): .item(stop: stop, .take, asked: asked)
        default: nil
        }
    }
}

/// 谁去读。由主机实现，本组不联网。
public protocol StoryToolsData: Sendable {
    func read() async throws -> StoryToolsRead
}
