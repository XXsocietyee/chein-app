import Foundation
import SRCore

/// 背包：物品、线索、任务三页。
public struct StoryBagView: Equatable, Sendable {
    public struct Stat: Identifiable, Equatable, Sendable {
        public var kind: StatKind?, name: String?
        public var value: String
        public var max: String?
        /// 0...1，画下面那条。没有上限是 nil。
        public var part: Double?
        public var id: String { kind?.rawValue ?? name ?? value }
    }
    public enum Slot: Equatable, Sendable { case thing(StoryThing), empty }
    public struct Task: Identifiable, Equatable, Sendable {
        public enum State: Equatable, Sendable { case done(String?), now, ahead }
        public let id: Int
        public var number: Int, name: String, state: State
    }
    public struct Scrap: Identifiable, Equatable, Sendable {
        public let id: String
        public var photo: URL?, text: String?
    }

    public var stats: [Stat], slots: [Slot], waiting: [StoryThing], used: Int, capacity: Int
    public var scraps: [Scrap], tasks: [Task]
    /// 归零的那几样：去打恢复球。
    public var zero: [StatKind]

    public init(_ read: StoryToolsRead) {
        let run = read.run, bag = read.bag
        if let run, let stat = run.stat {
            stats = StatKind.allCases.map { Stat(kind: $0, name: nil, value: "\(stat[$0])", max: "\(run.caps[$0])", part: Self.part(Double(stat[$0]), Double(run.caps[$0]))) }
        } else if run == nil {
            stats = (bag?.values ?? []).map { v in Stat(kind: nil, name: v.name, value: v.value, max: v.max, part: v.max.flatMap(Double.init).flatMap { top in Double(v.value).flatMap { Self.part($0, top) } }) }
        } else { stats = [] } // 有掷骰、还没分点：旧的数不拿出来，免得两套数字打架

        let mine = (run?.items ?? []).map { item in StoryThing(item, in: run!, read) }
        let held = mine.filter { !$0.waiting } + (bag?.items ?? [])
        waiting = mine.filter(\.waiting) + (bag?.pending ?? [])
        // 两边各有各的格数，放在一起显示。主题自己没有东西时不把它的空格子也摆出来。
        let themed = bag.map { !$0.items.isEmpty || !$0.pending.isEmpty || run == nil } ?? false
        capacity = (run == nil ? 0 : RunRules.bag) + (themed ? bag!.capacity : 0)
        used = mine.filter { !$0.waiting }.count + (themed ? bag!.used : 0)
        slots = held.map(Slot.thing) + Array(repeating: .empty, count: max(0, capacity - used))
        zero = run?.zero ?? []

        scraps = read.photos.map { Scrap(id: "photo:\($0.id)", photo: $0.photo, text: $0.name) } + StoryClueRow.found(read).map { Scrap(id: $0.id, photo: nil, text: $0.title ?? $0.note) }
        let now = read.current?.id
        tasks = read.stops.enumerated().filter { read.chapterID == nil || $0.element.chapterID == read.chapterID }.map { i, stop in
            Task(id: stop.id, number: i + 1, name: stop.name, state: stop.done ? .done(stop.answer) : stop.id == now ? .now : .ahead)
        }
    }

    private static func part(_ value: Double, _ top: Double) -> Double? { top > 0 ? min(1, max(0, value / top)) : nil }

    /// 按下去以前先看行不行。不行就说为什么，不发请求。
    public enum Block: Equatable, Sendable { case bagFull, statFull(StatKind) }
    public static func block(_ act: StoryToolsAct, in read: StoryToolsRead) -> Block? {
        switch act {
        case .take(.run) where (read.run?.items.filter { $0.in == .bag }.count ?? 0) >= RunRules.bag: .bagFull
        case .take(.theme(let id)):
            read.bag.flatMap { bag in bag.used + (bag.pending.first { $0.source == .theme(id) }?.slots ?? 1) > bag.capacity ? .bagFull : nil }
        case .use(.run(let stop, let asked)):
            read.run.flatMap { run in
                guard let stat = run.items.first(where: { $0.stop == stop && ($0.from != nil) == asked })?.stat, let now = run.stat, now[stat] >= run.caps[stat] else { return nil }
                return .statFull(stat)
            }
        default: nil
        }
    }
}

extension StoryThing {
    init(_ item: RunItem, in run: RunState, _ read: StoryToolsRead) {
        self.init(source: .run(stop: item.stop, asked: item.from != nil), name: item.name, effect: item.stat.map { .stat($0, item.d) } ?? .keepsake,
                  from: read.stops.first { $0.id == item.stop }?.name, picture: read.pictures[item.id] ?? item.img.flatMap(URL.init(string:)),
                  waiting: item.in == .wait, canUse: item.stat != nil && item.in == .bag, canDrop: true)
    }
}

/// 做完一站，前后两份一比，多出来的才提示。一次来两件，一件件提示；同一件不提示第二次。
public struct StoryItemGains: Equatable, Sendable {
    public private(set) var queue: [StoryThing] = []
    private var scope: String?, seen: [StoryThing.Source: Int] = [:]
    public init() {}

    private var picked: Set<String> = []

    /// A story notice is keyed by the item ID, independent of its bag slot.
    /// The initial inventory is a baseline, including when a new session replaces the old one.
    public mutating func takeConfirmed(_ read: StoryToolsRead) {
        let key = read.scope + "/" + (read.run?.sessionId ?? "")
        let initial = scope != key
        if initial { scope = key; queue = []; picked = [] }
        let items = read.run?.items ?? []
        let reserved = Set(items.filter { $0.from == "mid" }.map { $0.id.trimmingCharacters(in: .whitespacesAndNewlines) })
        func clean(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        var rows: [(String, StoryThing)] = []
        if let run = read.run {
            for item in items where item.in == .bag {
                rows.append((clean(item.id), StoryThing(item, in: run, read)))
            }
        }
        for item in read.bag?.items ?? [] where !item.waiting {
            if case .theme(let id) = item.source { rows.append((clean(id), item)) }
        }
        for (id, item) in rows where !id.isEmpty && !reserved.contains(id) && !clean(item.name).isEmpty {
            if picked.insert(id).inserted && !initial { queue.append(item) }
        }
    }

    public var showing: StoryThing? { queue.first }
    public mutating func next() { if !queue.isEmpty { queue.removeFirst() } }

    /// 第一次读到、换了一局：只记住，不提示。断网重试读回同一份：没有多出来的，不提示。
    public mutating func take(_ read: StoryToolsRead) {
        let view = StoryBagView(read), things = view.slots.compactMap { if case .thing(let t) = $0 { t } else { nil } } + view.waiting
        // 装进背包、放回待领取只是换地方，不算多一件。
        let counts = Dictionary(things.map { ($0.source, $0.count) }, uniquingKeysWith: +)
        guard scope == read.scope else { scope = read.scope; seen = counts; queue = []; return }
        for thing in things {
            let more = counts[thing.source, default: 0] - seen[thing.source, default: 0]
            guard more > 0, !queue.contains(where: { $0.source == thing.source }) else { continue }
            var gained = thing; gained.count = more
            queue.append(gained)
        }
        seen.merge(counts, uniquingKeysWith: max)
    }
}
