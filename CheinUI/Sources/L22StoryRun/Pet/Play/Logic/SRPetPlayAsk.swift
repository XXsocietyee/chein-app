import Foundation

/// 「问」：跟立着的那件东西一句一句聊。话全是作者写好的，点着问，不接 AI、没有输入框。照 kinds.js。
enum SRPetPlayWay: String, CaseIterable, Codable, Sendable {
    case ask, chat, tell, walk
    var open: String { switch self { case .ask: "想问什么就问。"; case .chat: "你也喜欢这个？"; case .tell: "这儿的事我熟，想听哪件？"; case .walk: "走，我陪你。" } }
    /// 给它看的东西它不认识。
    var none: String { switch self { case .ask: "没见过这个。"; case .chat: "这个好看，收好。"; case .tell: "这个有年头了。"; case .walk: "哪儿捡的？" } }
    /// 能问的问完了、还有藏着的话：催一句，只说一次。
    var more: String? { switch self { case .ask: "该说的都说了。你手里有没有东西给我看？"; case .chat: "还想聊哪一段？"; case .tell: "讲完了，你自己再看看。"; case .walk: nil } }
}

struct SRPetPlayReply: Equatable, Codable, Sendable { var text: String, say: String, flag: String }
/// 它知道的一件事。need：先要有什么；back：它反问你的几个回答。
struct SRPetPlayFact: Equatable, Codable, Sendable, Identifiable {
    var id: String, ask: String?, say: String, need: String?, back: [SRPetPlayReply]
    init(id: String, ask: String?, say: String, need: String? = nil, back: [SRPetPlayReply] = []) { self.id = id; self.ask = ask; self.say = say; self.need = need; self.back = back }
}
struct SRPetPlayThingShown: Equatable, Codable, Sendable, Identifiable { var id: String, name: String, part: String? }
struct SRPetPlayRoad: Equatable, Codable, Sendable { var need: String, text: String }
struct SRPetPlayPerson: Equatable, Codable, Sendable {
    /// more：作者自己写的催一句，能问的都问完就说；没写才用这一类人的那句。
    var name: String, way: SRPetPlayWay, open: String?, more: String?, facts: [SRPetPlayFact], things: [SRPetPlayThingShown], roads: [SRPetPlayRoad]
    init(name: String, way: SRPetPlayWay, open: String? = nil, more: String? = nil, facts: [SRPetPlayFact], things: [SRPetPlayThingShown] = [], roads: [SRPetPlayRoad] = []) {
        self.name = name; self.way = way; self.open = open; self.more = more; self.facts = facts; self.things = things; self.roads = roads
    }
}

/// 聊到哪了。
struct SRPetPlayAsk: Equatable, Sendable {
    enum Line: Equatable, Sendable { case theirs(String), mine(String), shown(SRPetPlayThingShown), road(String) }
    let person: SRPetPlayPerson
    private(set) var log: [Line] = [], said: Set<String> = [], flags: Set<String> = [], replies: [SRPetPlayReply] = [], isOver = false
    private var hasNagged = false, waiting: Pending?
    private enum Pending: Equatable, Sendable { case fact(String), thing(String), reply(SRPetPlayReply) }

    init(_ person: SRPetPlayPerson) { self.person = person }
    mutating func begin() -> String { let t = person.open ?? person.way.open; if log.isEmpty { log.append(.theirs(t)) }; return t }
    private func has(_ need: String?) -> Bool { need.map { said.contains($0) || flags.contains($0) } ?? true }
    var isWaiting: Bool { waiting != nil }
    /// 现在能问的，最多三句。没到前提的不露出来。
    var questions: [SRPetPlayFact] { Array(open.prefix(3)) }
    private var open: [SRPetPlayFact] { person.facts.filter { $0.ask != nil && !said.contains($0.id) && has($0.need) } }
    var things: [SRPetPlayThingShown] { replies.isEmpty ? person.things : [] }
    /// 没有可问的了，才出现「聊完了」。
    var canFinish: Bool { waiting == nil && replies.isEmpty && open.isEmpty }
    var left: Int { person.facts.filter { !said.contains($0.id) }.count }

    /// 玩家这一头先出去，过一会儿叫 answer() 它才开口。返回要等几秒。
    mutating func ask(_ id: String) -> Double? {
        guard waiting == nil, replies.isEmpty, let f = open.first(where: { $0.id == id }), let q = f.ask else { return nil }
        log.append(.mine(q)); waiting = .fact(id)
        return 0.45
    }
    mutating func show(_ id: String) -> Double? {
        guard waiting == nil, replies.isEmpty, let t = person.things.first(where: { $0.id == id }) else { return nil }
        log.append(.shown(t)); waiting = .thing(id)
        return 0.7
    }
    mutating func reply(_ i: Int) -> Double? {
        guard waiting == nil, replies.indices.contains(i) else { return nil }
        let r = replies[i]
        log.append(.mine(r.text)); flags.insert(r.flag); replies = []; waiting = .reply(r)
        return 0.42
    }
    struct Answer: Equatable, Sendable { var say: String, isNew: Bool, roads: [String], nag: String? }
    mutating func answer() -> Answer? {
        guard let what = waiting else { return nil }
        waiting = nil
        var out: Answer
        switch what {
        case .fact(let id): out = tell(person.facts.first { $0.id == id })
        case .thing(let id):
            if let f = person.facts.first(where: { $0.need == id && !said.contains($0.id) }) { out = tell(f) } else {
                out = Answer(say: person.facts.first { $0.need == id }?.say ?? person.way.none, isNew: false, roads: [], nag: nil)
            }
        case .reply(let r): out = Answer(say: r.say, isNew: true, roads: opened(r.flag), nag: nil)
        }
        log.append(.theirs(out.say)); log += out.roads.map { Line.road($0) }
        if replies.isEmpty, open.isEmpty, !hasNagged {
            hasNagged = true
            if let m = person.more ?? (left > 0 ? person.way.more : nil) { log.append(.theirs(m)); out.nag = m }
        }
        if log.count > 30 { log.removeFirst(log.count - 30) }
        return out
    }
    private func opened(_ id: String) -> [String] { person.roads.filter { $0.need == id }.map(\.text) }
    private mutating func tell(_ fact: SRPetPlayFact?) -> Answer {
        guard let f = fact else { return Answer(say: person.way.none, isNew: false, roads: [], nag: nil) }
        let isNew = said.insert(f.id).inserted
        replies = isNew ? f.back : []
        return Answer(say: f.say, isNew: isNew, roads: isNew ? opened(f.id) : [], nag: nil)
    }
    mutating func finish() -> Bool { guard canFinish, !isOver else { return false }; isOver = true; return true }

    /// 一句话要说多久。
    static func seconds(_ say: String) -> Double { min(3.4, max(1.1, Double(say.count) * 0.12)) }

    /// 聊天框 250 高，上面 22 是渐隐，一句话的框上下各 9：里面一次露得出几行。
    static func rows(letter: Double) -> Int { min(SRPetTalk.rows, max(1, Int((250 - 22 - 18) / (letter * 1.3)))) }

    /// 东西在上半屏，宠物坐旁边听。width、height、scale 是那件东西自己的。
    static func stage(_ camera: DGCamera, thing: SRPetModeThing.Size) -> (prop: DGGround, scale: Double, pet: DGGround, tall: Double) {
        let short = camera.height < 700, d = camera.distance(atScreenY: camera.line(short ? 0.3 : 0.37)), unit = d / camera.focal, px = camera.height * (short ? 0.23 : 0.27)
        let k = min(px / (thing.height * thing.scale), camera.width * 0.46 / (thing.width * thing.scale)) * unit, tall = px * 0.56 * unit
        return (DGGround(distance: d, x: camera.width * 0.13 * unit), k * thing.scale, SRPetModeBoard(camera: camera).side(d * 0.97, tall: tall), tall)
    }
}

/// 几个动手模块接成一关：做完一个，往左让开，换下一个。
struct SRPetPlayChain: Equatable, Sendable {
    let count: Int
    private(set) var at = 0, isLeaving = false
    static let swap = 0.38, shift = -24.0
    init(count: Int) { self.count = max(0, count) }
    var isOver: Bool { at >= count }
    /// 返回 true：后面还有，等 swap 秒再叫 next()。
    mutating func solved() -> Bool {
        guard !isLeaving, !isOver else { return false }
        if at + 1 >= count { at = count; return false }
        isLeaving = true
        return true
    }
    mutating func next() { guard isLeaving else { return }; isLeaving = false; at += 1 }
}
