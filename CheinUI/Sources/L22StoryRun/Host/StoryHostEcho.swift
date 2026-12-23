import SRQuestions
import SRStory

/// 服务器只说这一站做完了、没说答了什么时，照玩家交上去的那份写出记号后面的字。写什么由故事组的 `StoryEchoAnswer` 定。
enum StoryHostEcho {
    static func answer(_ question: QZQuestion, _ given: QZPayload) -> StoryAnswer? {
        let answer = StoryEchoAnswer.answer(puzzle(question.body, given), result: "")
        return answer == .none ? nil : answer
    }

    private static func puzzle(_ body: QZBody, _ given: QZPayload) -> StoryEchoPuzzle {
        func text(_ id: String, _ items: [QZItem]) -> String { items.first { $0.id == id }?.text ?? "" }
        switch (body, given) {
        case let (.choice(options), .pick(_, id)): return .choice(right: text(id, options))
        case let (.image(options), .pick(_, id)): return .image(options.first { $0.id == id }?.image)
        case let (.spell(slots, _), .slots(put)):
            return .spell(answer: slots.map { put[$0.index] ?? $0.char }.joined())
        case let (.order(items, word), .order(ids)): return .order(word: word ?? "", items: ids.map { text($0, items) })
        case let (.match(left, right), .pairs(pairs)):
            return .match(pairs: left.compactMap { l in pairs.first { $0.left == l.id }.map { StoryEchoPuzzle.Pair(l.text, text($0.right, right)) } })
        case let (.sorting(bins, items), .placement(put)):
            return .sorting(items: items.compactMap { item in put[item.id].flatMap { bin in bins.firstIndex { $0.id == bin } }.map { StoryEchoPuzzle.Sorted(item.text, bin: $0) } })
        default: return .other
        }
    }
}
