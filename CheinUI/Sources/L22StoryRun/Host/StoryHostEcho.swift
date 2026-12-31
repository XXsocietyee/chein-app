#if canImport(UIKit)
import Foundation
import SRQuestions
import SRStory

/// 做完的题留在故事里的那一行：行首小记号、答案、「已完成」。整幅成品缩进记号里就没了，不留在故事里。
/// 剧情选择不走这里，写过的那句整宽留着。答案只从玩家交过、服务器认下的那份取。
enum StoryHostEcho {
    /// `word`：排好以后服务器给的那个词。
    static func answer(_ question: QZQuestion, _ answer: QZPayload?, word: String?) -> StoryAnswer {
        func item(_ items: [QZItem], _ id: String) -> QZItem? { items.first { $0.id == id } }
        let puzzle: StoryEchoPuzzle
        switch (question.body, answer) {
        case (.choice(let items), .pick(_, let id)?): puzzle = .choice(right: item(items, id)?.text)
        case (.choice, .picks?): puzzle = .choice(right: answer.flatMap(question.chosen))
        case (.image(let items), .pick(_, let id)?): puzzle = .image(item(items, id)?.image)
        case (.spell(let slots, _), .slots(let put)?): puzzle = .spell(answer: slots.map { put[$0.index] ?? $0.char }.joined())
        case (.order(let items, let own), .order(let ids)?): puzzle = .order(word: word ?? own ?? "", items: ids.compactMap { item(items, $0)?.text })
        case (.match(let left, let right), .pairs(let pairs)?):
            puzzle = .match(pairs: left.compactMap { l in
                pairs.first { $0.left == l.id }.flatMap { item(right, $0.right) }.map { StoryEchoPuzzle.Pair(l.text, $0.text) }
            })
        case (.sorting(let bins, let items), .placement(let put)?):
            puzzle = .sorting(items: items.map { one in StoryEchoPuzzle.Sorted(one.text, bin: bins.firstIndex { $0.id == put[one.id] } ?? -1) })
        default: puzzle = .other
        }
        return StoryEchoAnswer.answer(puzzle, result: "")
    }
}
#endif
