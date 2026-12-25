import Foundation

/// The shared session layer of `zz-platform.js` (`P.play`): one active run across 城市定向 / 计分定向 / 自由探索 /
/// 城市大富翁; finishing a run puts its record at the top of the history and opens 本局回顾 on it.
struct L20PlayRun: Equatable {
    var mode: String
    var title: String
    var chapter: String
    var page: String
    var paused: Bool
    var startedAt: Date

    /// `D.play.active`: 外滩夜行计划 · 第 3 章, started 42 minutes ago.
    static var seed: L20PlayRun {
        L20PlayRun(mode: "orient", title: "外滩夜行计划", chapter: "第 3 章", page: "play-session", paused: false, startedAt: Date().addingTimeInterval(-42 * 60))
    }

    /// A hub card is the active one when it is this run's game (计分定向 counts as 城市定向).
    func matches(_ hubMode: String) -> Bool {
        mode == hubMode || (hubMode == "orient" && mode == "score")
    }
}

enum L20PlayModes {
    /// `MODES[mode].name`.
    static func name(_ mode: String) -> String {
        switch mode {
        case "score": return "计分定向"
        case "explore": return "自由探索"
        case "monopoly": return "城市大富翁"
        case "roam": return "城市漫游"
        default: return "城市定向"
        }
    }

    static func glyph(_ mode: String) -> String {
        switch mode {
        case "explore": return "探"
        case "monopoly": return "店"
        case "score": return "分"
        case "orient": return "定"
        default: return "印"
        }
    }
}

extension L20PlayRun {
    /// `第 3 章` → `Chapter 3` for the active row.
    var chapterEN: String {
        let digits = chapter.filter(\.isNumber)
        return digits.isEmpty ? chapter : "Chapter \(digits)"
    }
}

extension L20Session {
    /// `P.play.start`: replaces any active run.
    func playStart(_ mode: String, title: String, chapter: String = "", page: String) {
        if mode == "explore" { doneNodes.removeAll() }
        playRun = L20PlayRun(mode: mode, title: title, chapter: chapter, page: page, paused: false, startedAt: Date())
    }

    /// `P.play.openActive`: each game reopens on its running screen.
    func playOpenActive() {
        guard let run = playRun else {
            open("play-hub")
            return
        }
        let next: String
        switch run.page {
        case "play-session": next = "leg"
        case "orienteering": next = run.paused ? "paused" : "running"
        case "fe-play": next = doneNodes.count == ExplorePack.nodes.count ? "all-done" : "dealt"
        default: next = "normal"
        }
        open(run.page, state: next)
    }

    /// `P.play.finish`: records the run (刚刚, minutes since start) and clears the active one.
    @discardableResult
    func playFinish(_ mode: String, title: String, km: String, line: String, stats: [(String, String)], stamps: [String]?, seals: Int?) -> RecapFix {
        let run = playRun
        let mins: Int
        if let run, run.mode == mode {
            mins = max(1, Int(Date().timeIntervalSince(run.startedAt) / 60))
        } else {
            mins = 1
        }
        let record = RecapFix(
            mode: mode,
            modeName: L20PlayModes.name(mode),
            title: (run?.mode == mode ? run?.title : nil) ?? title,
            when: "刚刚",
            km: km,
            mins: "\(mins)",
            line: line,
            glyph: L20PlayModes.glyph(mode),
            stats: stats,
            stamps: stamps,
            seals: seals
        )
        playHistory.insert(record, at: 0)
        playLast = record
        if run?.mode == mode { playRun = nil }
        return record
    }

    /// play-recap's record: a mode state shows the last finished run of that mode (else its newest history entry);
    /// `normal` shows history `i` from the hub, else the run just finished.
    func playRecap(for state: String) -> RecapFix {
        if state != "normal" {
            if let last = playLast, last.mode == state { return last }
            return playHistory.first { $0.mode == state } ?? Recaps.forState(state)
        }
        if let raw = params["i"], let index = Int(raw), playHistory.indices.contains(index) {
            return playHistory[index]
        }
        return playLast ?? playHistory.first ?? Recaps.explore
    }
}

/// English for strings wave 4 added.
enum L20ENFid4 {
    static let extra: [String: String] = [
        "已暂停 · 城市定向": "Paused · City orienteering",
        "已暂停 · 计分定向": "Paused · Score orienteering",
        "已暂停 · 自由探索": "Paused · Free explore",
        "已暂停 · 城市大富翁": "Paused · City Monopoly",
        "进行中 · 计分定向": "In progress · Score orienteering",
        "进行中 · 自由探索": "In progress · Free explore",
        "进行中 · 城市大富翁": "In progress · City Monopoly",
        "6 家全部体验 · 集满 6 枚印章": "All 6 shops tried · 6 stamps collected"
    ]
}
