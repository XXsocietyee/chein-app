import SRCore

/// 一局从出发到纪念卡走到哪一屏。只看服务器给的状态决定下一屏，不算点数和输赢。
/// 出发 → 开局掷骰和分点 → 第一章的标题 → 故事（路上那一掷、支线、恢复球、题都盖在故事上）→ 结尾那一掷 → 结局 → 纪念卡。
/// 没开掷骰的主题少了中间那几步，其余一样。
public struct StoryHost: Equatable, Sendable {
    public enum Stage: Equatable, Sendable { case loading, front, opening, gate, story, ending, card }
    /// 盖在故事页上的一层，一次只有一层。
    public enum Cover: Equatable, Sendable { case roll(RollSpot), stop(Int), side, heal }

    public private(set) var stage = Stage.loading
    public private(set) var chapter = 0
    public private(set) var cover: Cover?
    /// 玩到一半按了返回：盖着的那层不自己再出来，等玩家点那一站、那颗骰子。
    private var isResting = false
    /// 开局那几行已经读过了，开局掷完直接接着读，不再出第一章的标题。
    private var hasRead = false

    public init() {}

    /// 状态读回来了。没读到（断网）就留在原地，等再读一次。
    public mutating func loaded(_ snapshot: RunSnapshot?) { if stage == .loading, snapshot != nil { stage = .front } }

    /// 出发页上点「出发」或「接着上次」。
    public mutating func begin(_ snapshot: RunSnapshot?, chapters: [StoryChapter], finished: Bool) {
        guard stage == .front, let snapshot else { return }
        switch snapshot.run?.phase {
        case .start, .points: stage = .opening
        case .done: stage = .ending
        case .play, .ask: stage = .story; chapter = place(snapshot.run, chapters); ask(snapshot.run); heal(snapshot.run)
        case nil:
            chapter = place(nil, chapters)
            stage = finished ? .ending : chapter == 0 && !chapters.contains(where: { $0.blocks.contains { $0.stop?.isDone == true } }) ? .gate : .story
        }
    }

    /// 开局那一场结束。中途离开、没分完点，回到出发页，下次从断的地方接着。
    public mutating func opened(_ run: RunState?) {
        guard stage == .opening else { return }
        let ready = run?.phase == .play || run?.phase == .ask
        stage = ready ? hasRead ? .story : .gate : .front
        if ready { chapter = 0 }
    }

    /// 玩到一半按返回：回到故事里刚才那一行。掷出去、结果已经定了的照算。开局也一样，那颗骰子摆在第一站前面。
    public mutating func back(_ run: RunState?) {
        if stage == .opening { stage = .story; chapter = 0; hasRead = true; return }
        guard stage == .story, cover != nil else { return }
        isResting = true
        closed(run)
    }

    /// 开局那一屏按了返回，骰子还在往回缩：故事先在底下站起来，缩完再 `back`。
    public mutating func peek() {
        guard stage == .opening else { return }
        stage = .story; chapter = 0; hasRead = true; cover = .roll(.start)
    }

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
        // 掷过了还没分点，`rollable` 是空的，也接着开局那一场
        if run.phase == .start || run.phase == .points { cover = .roll(.start); return true }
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
        if run?.phase == .start || run?.phase == .points { cover = .roll(.start) } else if run?.rollable == .mid { cover = .roll(.mid) } else { ask(run) }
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
    public mutating func changed(_ run: RunState?) { if stage == .story { heal(run) } }

    public mutating func openCard() { if stage == .ending { stage = .card } }
    /// 再走一次、换了账号：从头读。
    public mutating func reset() { self = StoryHost() }

    // MARK: 判断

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
