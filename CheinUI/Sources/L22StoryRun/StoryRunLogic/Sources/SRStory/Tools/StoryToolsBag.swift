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
        public var side = false
        fileprivate var rank: Int {
            switch state { case .now: 0; case .ahead: 1; case .done: 2 }
        }
    }
    public struct Scrap: Identifiable, Equatable, Sendable {
        public let id: String
        public var photo: URL?, text: String?
    }

    public var stats: [Stat], slots: [Slot], waiting: [StoryThing], used: Int, capacity: Int
    public var scraps: [Scrap], tasks: [Task]
    /// Keep station order in the source. Only the bag groups current, waiting, then completed rows.
    public var displayedTasks: [Task] { tasks.sorted { $0.rank < $1.rank } }
    /// 归零的那几样：去打恢复球。
    public var zero: [StatKind]

    public init(_ read: StoryToolsRead) {
        let run = read.run, bag = read.bag
        if let run, let stat = run.stat {
            stats = StatKind.allCases.map { Stat(kind: $0, name: nil, value: "\(stat[$0])", max: "\(run.caps[$0])", part: Self.part(Double(stat[$0]), Double(run.caps[$0]))) }
        } else if run == nil {
            stats = (bag?.values ?? []).map { v in Stat(kind: nil, name: v.name, value: v.value, max: v.max, part: v.max.flatMap(Double.init).flatMap { top in Double(v.value).flatMap { Self.part($0, top) } }) }
        } else { stats = [] } // 有掷骰、还没分点：旧的数不拿出来，免得两套数字打架

        let mine = (run?.items ?? []).map { StoryThing($0, read) }
        let held = (bag?.items ?? []) + mine.filter { !$0.waiting }
        waiting = (bag?.pending ?? []) + mine.filter(\.waiting)
        // 两边各有各的格数，放在一起显示。主题自己没有东西时不把它的空格子也摆出来。
        let themed = bag.map { !$0.items.isEmpty || !$0.pending.isEmpty || run == nil } ?? false
        capacity = (run == nil ? 0 : RunRules.bag) + (themed ? bag!.capacity : 0)
        used = mine.filter { !$0.waiting }.reduce(0) { $0 + $1.slots } + (themed ? bag!.used : 0)
        slots = held.map(Slot.thing) + Array(repeating: .empty, count: max(0, capacity - used))
        zero = run?.zero ?? []

        let receipts = Dictionary((run?.answers ?? []).map { ($0.stop, $0) }, uniquingKeysWith: { first, _ in first })
        scraps = read.stops.compactMap { stop in
            guard let url = stop.photo ?? receipts[stop.id]?.bagPhoto else { return nil }
            return Scrap(id: "photo:\(stop.id)", photo: url, text: stop.name)
        }
        scraps += StoryClueRow.found(read).map { Scrap(id: $0.id, photo: nil, text: $0.title ?? $0.note) }
        if let gift = StoryClueRow.clean(run?.side?.gift) {
            scraps.append(Scrap(id: "side", photo: nil, text: gift))
        }
        let now = read.current?.id
        let chapter = read.chapterID ?? run?.road.chapterId
        tasks = read.stops.filter { chapter == nil || $0.chapterID == chapter }.map { stop in
            let sent = receipts[stop.id]
            let answer = sent.flatMap { $0.submitted(in: run, fallback: stop.answer) } ?? (sent == nil ? stop.answer : nil)
            let done = stop.done || sent != nil
            return Task(id: stop.id, number: stop.id, name: stop.name, state: done ? .done(answer) : stop.id == now ? .now : .ahead)
        }
        if let side = run?.side {
            tasks.append(Task(id: 0, number: 0, name: side.title, state: side.done ? .done(nil) : .ahead, side: true))
        }
    }

    private static func part(_ value: Double, _ top: Double) -> Double? { top > 0 ? min(1, max(0, value / top)) : nil }

    /// 按下去以前先看行不行。不行就说为什么，不发请求。
    public enum Block: Equatable, Sendable { case bagFull, statFull(StatKind) }
    public static func block(_ act: StoryToolsAct, in read: StoryToolsRead) -> Block? {
        switch act {
        case .take(.run), .take(.other):
            (read.run?.items.filter { $0.in == .bag && !$0.kept }.count ?? 0) >= RunRules.bag ? .bagFull : nil
        case .use(.other(let stop, let origin)):
            read.run.flatMap { run in
                guard let stat = run.items.first(where: { $0.stop == stop && $0.from == origin })?.stat,
                      let now = run.stat, now[stat] >= run.caps[stat] else { return nil }
                return .statFull(stat)
            }
        case .take(.theme(let id)):
            read.bag.flatMap { bag in bag.used + (bag.pending.first { $0.source == .theme(id) }?.slots ?? 1) > bag.capacity ? .bagFull : nil }
        case .use(.run(let stop, let asked)):
            read.run.flatMap { run in
                guard let stat = run.items.first(where: { $0.stop == stop && ($0.from ?? "") == (asked ? "ask" : "") })?.stat, let now = run.stat, now[stat] >= run.caps[stat] else { return nil }
                return .statFull(stat)
            }
        default: nil
        }
    }
}

private extension RunState.Answer {
    var bagPhoto: URL? {
        guard kind == "photo" || kind == "shot", case .object(let fields) = payload,
              case .string(let path) = fields["imageUrl"], let url = URL(string: path),
              url.scheme == "https", url.host != nil else { return nil }
        return url
    }

    func submitted(in run: RunState?, fallback: String?) -> String? {
        guard case .object(let fields) = payload, let run else { return nil }
        let words = kind == "order" ? run.words.filter { $0.stop == stop }.map(\.text)
            : run.echo.filter { $0.stop == stop }.map(\.text)
        if !words.isEmpty { return words.joined(separator: "、") }
        for key in ["input", "text", "answer", "value"] {
            switch fields[key] {
            case .string(let text): return StoryClueRow.clean(text)
            case .number(let n) where n.isFinite: return Int(exactly: n).map(String.init) ?? String(n)
            case nil, .null: continue
            default: return fallback
            }
        }
        return fallback
    }
}

private extension RunItem {
    var kept: Bool { (from ?? "").contains("mid") || (from ?? "").contains("end") }
}

extension StoryThing {
    init(_ item: RunItem, _ read: StoryToolsRead) {
        let origin = item.from ?? ""
        let supported = origin.isEmpty || origin == "ask"
        let source: Source = supported ? .run(stop: item.stop, asked: origin == "ask") : .other(stop: item.stop, from: origin)
        self.init(source: source, name: item.name, effect: item.stat.map { .stat($0, item.d) } ?? .keepsake,
                  slots: item.kept ? 0 : 1, from: read.stops.first { $0.id == item.stop }?.name,
                  picture: item.img.flatMap(URL.init(string:)) ?? read.pictures[item.id],
                  waiting: item.in == .wait, canUse: origin != "part" && item.stat != nil && item.in == .bag,
                  canDrop: origin != "part" && !item.kept)
    }
}

/// 做完一站，前后两份一比，多出来的才提示。一次来两件，一件件提示；同一件不提示第二次。
public struct StoryItemGains: Equatable, Sendable {
    public private(set) var queue: [StoryThing] = []
    private var scope: String?, seen: [StoryThing.Source: Int] = [:]
    public init() {}

    public static func readPast(offset: Double, height: Double, rowBottom: Double, atEnd: Bool) -> Bool {
        atEnd || (offset > 4 && rowBottom - offset <= height * 360 / 844)
    }
    public private(set) var picked: Set<String> = []
    private var baseline: Set<String> = []
    private var reached: Set<String> = []
    private var pendingIDs: [String] = []

    /// The story marker can arrive before or after inventory. Only the server supplies the item.
    public mutating func takeConfirmed(_ read: StoryToolsRead, marked: Set<String> = [],
                                       visible: Set<String> = [], restored: Set<String> = []) {
        let key = read.journalScope
        let initial = scope != key
        if initial {
            self = Self()
            scope = key
        }
        picked.formUnion(restored)
        reached.formUnion(visible.intersection(marked))
        let items = read.run?.items ?? []
        func clean(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        var reserved = Set(items.filter { $0.from == "mid" || $0.from == "end" }.map { clean($0.id) })
        if let lost = read.run?.lostItem?.id { reserved.insert(clean(lost)) }
        var rows: [(String, StoryThing)] = []
        for item in items where item.in == .bag {
            rows.append((clean(item.id), StoryThing(item, read)))
        }
        for item in read.bag?.items ?? [] where !item.waiting {
            if case .theme(let id) = item.source { rows.append((clean(id), item)) }
        }
        rows = rows.filter { !$0.0.isEmpty && !reserved.contains($0.0) && !clean($0.1.name).isEmpty }
        let held = Set(rows.map { $0.0 })
        if initial { baseline = held }
        pendingIDs.removeAll { !held.contains($0) }
        for (id, _) in rows where !picked.contains(id) {
            guard marked.contains(id) ? reached.contains(id) : !baseline.contains(id) else { continue }
            picked.insert(id)
            pendingIDs.append(id)
        }
        queue = pendingIDs.compactMap { id in rows.first { $0.0 == id }?.1 }
    }

    public var showing: StoryThing? { queue.first }
    public mutating func next() {
        if !queue.isEmpty { queue.removeFirst() }
        if !pendingIDs.isEmpty { pendingIDs.removeFirst() }
    }

    /// 第一次读到、换了一局：只记住，不提示。断网重试读回同一份：没有多出来的，不提示。
    public mutating func take(_ read: StoryToolsRead) {
        let view = StoryBagView(read), things = view.slots.compactMap { if case .thing(let t) = $0 { t } else { nil } } + view.waiting
        // 装进背包、放回待领取只是换地方，不算多一件。
        let counts = Dictionary(things.map { ($0.source, $0.count) }, uniquingKeysWith: +)
        guard scope == read.journalScope else { scope = read.journalScope; seen = counts; queue = []; return }
        for thing in things {
            let more = counts[thing.source, default: 0] - seen[thing.source, default: 0]
            guard more > 0, !queue.contains(where: { $0.source == thing.source }) else { continue }
            var gained = thing; gained.count = more
            queue.append(gained)
        }
        seen.merge(counts, uniquingKeysWith: max)
    }
}

/// A road find is a local cue, never a server item or a reason to send an item operation.
public struct StoryRoadPickup: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let id: String, name: String
        public init?(id: String, name: String) {
            self.id = id.trimmingCharacters(in: .whitespacesAndNewlines)
            self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !self.id.isEmpty, !self.name.isEmpty else { return nil }
        }
    }
    /// dice-lead.walk 以首个有效距离为全程，定位漂移不会让已到达的进度倒退。
    public struct Walk: Equatable, Sendable {
        private var stop: Int?, total: Int?, remaining: Int?
        public private(set) var available = false
        public init() {}
        public mutating func advance(stop: Int?, meters: Int?) {
            if self.stop != stop { self = Walk(); self.stop = stop }
            guard stop != nil, let meters, meters >= 0 else { available = false; return }
            let length = total ?? max(meters, 1)
            let left = min(remaining ?? meters, meters <= 20 ? 0 : meters)
            total = length
            remaining = left
            available = left <= length / 2
        }
    }
    public var walk = Walk()
    public private(set) var carrying: Item?
    public private(set) var finds: [Item] = []
    public init() {}

    public mutating func dig(_ source: Item?, excluding blocked: Set<String>) {
        guard let source, !blocked.contains(source.id), !finds.contains(where: { $0.id == source.id }) else {
            carrying = nil
            return
        }
        carrying = source
    }

    @discardableResult public mutating func tap(_ id: String, source: Item?, excluding blocked: Set<String>) -> Item? {
        guard let item = carrying, source == item, !blocked.contains(item.id) else {
            carrying = nil
            return nil
        }
        guard item.id == id else { return nil }
        finds.append(item)
        carrying = nil
        return item
    }
}
