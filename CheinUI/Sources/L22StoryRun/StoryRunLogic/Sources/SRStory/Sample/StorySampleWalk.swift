#if DEBUG
import Foundation
import SRCore

public extension StorySample {
    /// 一局里的一刻。
    struct Moment: Identifiable, Equatable, Sendable {
        public let id: String
        public var chapter: StoryChapter, snapshot: StoryRunSnapshot, busy: Bool
        public init(id: String, chapter: StoryChapter, snapshot: StoryRunSnapshot, busy: Bool = false) {
            self.id = id; self.chapter = chapter; self.snapshot = snapshot; self.busy = busy
        }
    }

    enum Path: String, CaseIterable, Sendable { case won, lost, noDice }

    /// 从第一站走到局结束，每变一次状态留一刻。预览拿来翻，测试拿来穷举。
    static func walk(_ path: Path, pet: Pet = .peng) -> [Moment] {
        let dice = path != .noDice
        let mid = path == .won ? midWon : midLost
        var snapshot = StoryRunSnapshot(vitals: dice ? (path == .won ? fresh : RunStats(hp: 2, sta: 3, luck: 1)) : nil,
                                        start: dice ? (path == .won ? startWon : startLost) : nil, pet: pet)
        var road = Road.hidden
        var states = [StoryStop.State](repeating: .locked(lockedReason), count: stops.count)
        var moments: [Moment] = []
        func keep(_ name: String, chapter: Int, busy: Bool = false) {
            let all = chapters(pet: pet, road: road) { states[$0 - 1] }
            moments.append(Moment(id: "\(path.rawValue)-\(pet.rawValue)-\(name)", chapter: all[chapter - 1], snapshot: snapshot, busy: busy))
        }

        for n in 1...stops.count {
            let chapter = n <= 3 ? 1 : n <= 6 ? 2 : 3
            if dice { snapshot.road = RunState.Road(now: n, over: false) }
            states[n - 1] = .open; keep("stop\(n)-open", chapter: chapter)
            states[n - 1] = .arrived; keep("stop\(n)-arrived", chapter: chapter)
            states[n - 1] = .checking; keep("stop\(n)-checking", chapter: chapter)
            states[n - 1] = .done(stops[n - 1].answer)
            if dice { snapshot.road = n == stops.count ? RunState.Road(now: 0, over: true) : RunState.Road(now: n + 1, over: false) }
            if n == stops.count, dice { snapshot.rollable = .end }
            if var v = snapshot.vitals {
                // 每站扣一点体力；见底后恢复球补到 3。
                v.sta = v.sta > 1 ? v.sta - 1 : 3
                snapshot.vitals = v
            }
            if n == 3, dice {
                road = .waiting; snapshot.rollable = .mid; keep("roll-entry", chapter: 1)
                keep("roll-busy", chapter: 1, busy: true)
                snapshot.mid = mid; snapshot.rollable = nil
                road = mid.ok ? .won(mid, sideDone: false) : .lost(mid); keep("rolled", chapter: 1)
                if mid.ok { road = .won(mid, sideDone: true); keep("side-done", chapter: 1) }
            }
            if n == 3 || n == 6 || n == 8 { keep("chapter\(chapter)-end", chapter: chapter) }
        }
        if dice {
            keep("end-busy", chapter: 3, busy: true)
            snapshot.end = path == .won ? endWon : endLost; snapshot.rollable = nil
            keep("end-rolled", chapter: 3)
        }
        snapshot.finished = true
        if dice { snapshot.phase = .done }
        keep("finished", chapter: 3)
        return moments
    }

    /// 三条路、五个宠物，再加上只看样子的两章。
    static let moments: [Moment] = {
        var all: [Moment] = []
        for pet in Pet.allCases {
            for path in Path.allCases { all += walk(path, pet: pet) }
            all.append(Moment(id: "everything-\(pet.rawValue)", chapter: everything(pet), snapshot: snapshot(pet)))
            all.append(Moment(id: "longest-\(pet.rawValue)", chapter: longest(pet), snapshot: snapshot(pet)))
        }
        return all
    }()
}
#endif
