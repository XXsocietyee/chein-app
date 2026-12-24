import SRCore

/// 一局从出发到护照走到哪一屏。只看服务器给的状态决定下一屏，不算点数和输赢。
/// 进游戏的飞行 → 开局掷骰和分点 → 路线地图 → 第一章的封面 → 故事（路上那一掷、支线、恢复球、题都盖在故事上）→ 结尾那一掷 → 结局 → 走过的路线 → 护照。
/// 没开掷骰的主题少了掷骰，其余一样。故事页以前的先后只由 `entry` 定：开场没放完，故事页不出来。
public struct StoryHost: Equatable, Sendable {
    public enum Stage: Equatable, Sendable { case flight, opening, route, gate, story, ending, road, passport, card }
    /// 盖在故事页上的一层，一次只有一层。
    public enum Cover: Equatable, Sendable { case roll(RollSpot), stop(Int), side, heal }

    public private(set) var stage = Stage.flight
    public private(set) var chapter = 0
    public private(set) var cover: Cover?
    /// 主机手上有没有真的路线地图。没有就没有那一步，不拿编的线顶替。
    public var hasRoute = false
    /// 玩到一半按了返回：盖着的那层不自己再出来，等玩家点那一站、那颗骰子。
    private var isResting = false

    /// 这一局看完过哪几段。存在本机，退出再进不重放。没开掷骰的局不看它。
    public struct Seen: Codable, Equatable, Sendable {
        public var route = false, ending = false, road = false
        public init() {}
    }
    public private(set) var seen = Seen()

    public init() {}

    /// 飞到了，状态也读到了。没读到就接着飞。
    /// - hasOpened: 第一章的开场这一局看完过，不再放。
    /// - seen: 上一次退出以前看完过的几段。
    public mutating func landed(_ snapshot: RunSnapshot?, chapters: [StoryChapter], finished: Bool, hasOpened: Bool, seen: Seen = Seen()) {
        guard stage == .flight, let snapshot, !chapters.isEmpty else { return }
        if snapshot.run != nil { self.seen = seen }
        stage = entry(snapshot.run, chapters, finished, hasOpened)
        guard stage == .story else { return }
        chapter = place(snapshot.run, chapters); ask(snapshot.run); heal(snapshot.run)
    }

    /// 开局那一场收干净了。没掷、没分完点就留在这一步，下次进来从断的地方接着。
    public mutating func opened(_ run: RunState?) {
        guard stage == .opening, run?.phase == .play || run?.phase == .ask else { return }
        stage = front; chapter = 0
    }

    /// 玩到一半按返回：回到故事里刚才那一行。掷出去、结果已经定了的照算。
    public mutating func back(_ run: RunState?) {
        guard stage == .story, cover != nil else { return }
        isResting = true
        closed(run)
    }

    /// 路线地图看完了，点了「进入第一章」。
    public mutating func routeSeen() { if stage == .route { stage = .gate; seen.route = true } }
    public mutating func gateOpened() { if stage == .gate { stage = .story } }

    /// 一章到底。返回 false：现在哪也去不了，留在原地。
    @discardableResult
    public mutating func next(_ run: RunState?, chapters: [StoryChapter], finished: Bool) -> Bool {
        guard stage == .story, cover == nil else { return false }
        if chapter + 1 < chapters.count { chapter += 1; return true }
        isResting = false
        guard let run else { if finished { stage = .ending }; return finished }
        if run.end?.final == true { stage = .ending; return true }
        ask(run); heal(run)
        if cover != nil { return true }
        switch run.rollable {
        case .end: cover = .roll(.end); return true
        case .mid: return findRoll(chapters)
        default: return false
        }
    }

    /// 回到路上那颗骰子所在的那一章。
    @discardableResult
    public mutating func findRoll(_ chapters: [StoryChapter]) -> Bool {
        guard stage == .story, let at = StoryWeave.rollChapter(chapters) else { return false }
        chapter = at
        return true
    }

    public mutating func openRoll(_ run: RunState?) {
        guard stage == .story, cover == nil else { return }
        isResting = false
        if run?.rollable == .mid { cover = .roll(.mid) } else { ask(run) }
    }

    /// 点了一站，接着做什么：什么都不做、向服务器报到站、开题。
    public enum StopStep: Equatable, Sendable { case none, arrive, open }
    /// `fromPet`：从宠物那一面回来的。宠物那边没有米数也算到了，只够开小游戏，不能替玩家报到站；这一站本来就到了才接着开题。
    public static func step(_ id: Int, in chapters: [StoryChapter], fromPet: Bool = false) -> StopStep {
        let state = chapters.lazy.flatMap(\.blocks).compactMap { if case .stop(let s) = $0.kind, s.id == id { s.state } else { nil } }.first
        guard let state else { return .none }
        return state == .arrived ? .open : fromPet ? .none : .arrive
    }

    /// 归零了先补满，再开题。
    public mutating func openStop(_ id: Int, _ run: RunState? = nil) {
        guard stage == .story, cover == nil else { return }
        isResting = false; heal(run)
        if cover == nil { cover = .stop(id) }
    }
    public mutating func openSide(_ run: RunState?) {
        if stage == .story, cover == nil { isResting = false; heal(run) }
        if stage == .story, cover == nil, run?.side?.done == false, run?.side?.question != nil { cover = .side }
    }

    /// 盖着的那一层收起来以后：结尾掷完就进结局；归零了，恢复球接着出来。
    public mutating func closed(_ run: RunState?) {
        let was = cover
        cover = nil
        guard stage == .story else { return }
        if was == .roll(.end), run?.end?.final == true { stage = .ending } else { heal(run) }
    }

    /// 状态变了（答完题、到站、回到前台）。没有东西盖着时，该出恢复球就出。盖着的那层自己收，不在这里打断它的收尾。
    /// 在别处重新开了一局：开局还没掷，故事页不能留着。
    public mutating func changed(_ run: RunState?) {
        guard stage == .story else { return }
        if run?.phase == .start || run?.phase == .points { stage = .opening; cover = nil; isResting = false; seen = Seen() } else { heal(run) }
    }

    /// 结局读完：先看走过的整条路，再翻护照。没有真地图就直接翻护照。
    public mutating func endingRead() { if stage == .ending { stage = hasRoute ? .road : .passport; seen.ending = true } }
    public mutating func roadSeen() { if stage == .road { stage = .passport; seen.road = true } }
    /// 纪念卡现在没有接，留着。
    public mutating func openCard() { if stage == .ending { stage = .card } }
    /// 再走一次、换了账号：从头读。
    public mutating func reset() { self = StoryHost() }

    // MARK: 判断

    /// 进来以后该在哪一步。这一局动过的（做完过一站、路上掷过）不用再看开场。
    private func entry(_ run: RunState?, _ chapters: [StoryChapter], _ finished: Bool, _ hasOpened: Bool) -> Stage {
        switch run?.phase {
        case .start, .points: return .opening
        case .done: return !seen.ending ? .ending : hasRoute && !seen.road ? .road : .passport
        case nil where finished: return .ending
        default: return hasOpened || run?.mid != nil || chapters.contains { $0.blocks.contains { $0.stop?.isDone == true } } ? .story : front
        }
    }
    /// 第一章的开场从哪一步起。没看完就退出，再进也从这里；路线图看完过就直接开场。
    private var front: Stage { hasRoute && !seen.route ? .route : .gate }

    /// 掷了还没决定要不要重掷。
    private mutating func ask(_ run: RunState?) {
        guard cover == nil, run?.phase == .ask else { return }
        for spot in [RollSpot.mid, .end] where run?.die(spot)?.canReroll == true { cover = .roll(spot); return }
    }

    /// 有的站作者说了路上不出球，等到下一站再出。
    private mutating func heal(_ run: RunState?) {
        if run?.zero.isEmpty == true { isResting = false }
        guard cover == nil, !isResting, let run, run.phase == .play, !run.zero.isEmpty, !run.place.noBall.contains(run.road.now) else { return }
        cover = .heal
    }

    /// 接着上次：服务器说的那一章，其次是该去的那一站所在的一章，都没有就看做完的站。
    private func place(_ run: RunState?, _ chapters: [StoryChapter]) -> Int {
        if let id = run?.road.chapterId, let i = chapters.firstIndex(where: { $0.id == id }) { return i }
        if let run, run.road.over { return max(0, chapters.count - 1) }
        let stops = chapters.map { $0.blocks.compactMap(\.stop) }
        if let now = run?.road.now, let i = stops.firstIndex(where: { $0.contains { $0.id == now } }) { return i }
        return stops.firstIndex { $0.contains { !$0.isDone } } ?? max(0, chapters.count - 1)
    }
}

extension StoryStop { var isDone: Bool { if case .done = state { true } else { false } } }
