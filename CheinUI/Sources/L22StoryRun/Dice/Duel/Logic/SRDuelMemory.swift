import Foundation

/// 末掷前只提已经走完的题。没有记录不代表一次答对。
struct SRDuelMemory {
    struct Answer {
        let title: String
        var misses: Int?
        var clean: Bool? = nil
        var completed = true
        var skipped = false
        var revealed = false
        var teammate = false
        var story = false
    }

    static func line(written: String, won: Bool?, roadWin: String? = nil, roadLose: String? = nil,
                     memoWin: String? = nil, memoLose: String? = nil, answers: [Answer]) -> String {
        func text(_ value: String?) -> String? {
            guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
            return value
        }
        if let custom = text(written), custom != "最后一次，我陪你掷。" { return custom }
        if won == false { return text(roadLose) ?? text(memoLose) ?? "路上那回是我赢的，你记得吧" }
        if won == true, let custom = text(roadWin) ?? text(memoWin) { return custom }
        var hard: String?, most = 0, ace: String?
        for answer in answers where answer.completed && !answer.skipped && !answer.revealed && !answer.teammate && !answer.story {
            guard let title = text(answer.title) else { continue }
            if let count = answer.misses, count > 0 {
                if count > most { hard = title; most = count }
            } else if answer.clean != false && (answer.clean == true || answer.misses == 0) { ace = title }
        }
        if let hard { return "「\(hard)」卡了你好久，我一直陪着" }
        if let ace { return "「\(ace)」你一次就对了，我看见的" }
        return won == true ? "路上那回，是你赢了我" : ""
    }
}
