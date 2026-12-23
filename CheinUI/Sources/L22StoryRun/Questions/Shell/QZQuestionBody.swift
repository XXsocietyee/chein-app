import SRCore
import SRQuestions
import SwiftUI

// 题型 → 画面。只有这个文件认得八个题的类型：它们分别由 A5-1～A5-8 写，全部合进来之前这里编译不过。
// 选择题两种样子由主题定（look.choiceStyle），不问发布者。

struct QZQuestionBody: View {
    let question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: (QZEvent) -> Void

    var body: some View {
        switch question.body.kind {
        case .choice:
            if context.look.choiceStyle == .dot {
                QZChoiceDotView(question: question, phase: phase, context: context, onEvent: onEvent)
            } else {
                QZChoiceBambooView(question: question, phase: phase, context: context, onEvent: onEvent)
            }
        case .image: QZImageView(question: question, phase: phase, context: context, onEvent: onEvent)
        case .spell: QZSpellView(question: question, phase: phase, context: context, onEvent: onEvent)
        case .order: QZOrderView(question: question, phase: phase, context: context, onEvent: onEvent)
        case .match: QZMatchView(question: question, phase: phase, context: context, onEvent: onEvent)
        case .sorting: QZSortingView(question: question, phase: phase, context: context, onEvent: onEvent)
        case .story: QZStoryView(question: question, phase: phase, context: context, onEvent: onEvent)
        }
    }
}

/// 做完以后留在故事里的那件。故事页重进时也用它。
public struct QZKeepsake: View {
    let question: QZQuestion, answer: QZPayload, context: QZContext
    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {
        self.question = question; self.answer = answer; self.context = context
    }

    /// 题里收尾时成品停在哪，外壳就从哪接过去。没说就摆在正中。
    static func top(question: QZQuestion, context: QZContext) -> Double? {
        switch question.body.kind {
        case .order: QZOrderView.keepsakeTop(question: question, context: context)
        case .match: QZMatchView.keepsakeTop(question: question, context: context)
        default: nil
        }
    }

    public var body: some View {
        switch question.body.kind {
        case .choice:
            if context.look.choiceStyle == .dot {
                QZChoiceDotKeepsake(question: question, answer: answer, context: context)
            } else {
                QZChoiceBambooKeepsake(question: question, answer: answer, context: context)
            }
        case .image: QZImageKeepsake(question: question, answer: answer, context: context)
        case .spell: QZSpellKeepsake(question: question, answer: answer, context: context)
        case .order: QZOrderKeepsake(question: question, answer: answer, context: context)
        case .match: QZMatchKeepsake(question: question, answer: answer, context: context)
        case .sorting: QZSortingKeepsake(question: question, answer: answer, context: context)
        case .story: QZStoryKeepsake(question: question, answer: answer, context: context)
        }
    }
}

/// 各题自己的宠物台词和站位。各题的 `petCue`、`petSpot` 合进来以后，由组长在这里换上；换之前用外壳按 pet.js 抄的那份。
enum QZQuestionPet {
    static func cue(_ question: QZQuestion) -> QZPetCue { QZShellPet.cue(question.body.kind) }
    static func wrongSpot(_ question: QZQuestion, _ context: QZContext) -> QZPetSpot {
        QZShellPet.wrongSpot(question.body.kind, context.look.choiceStyle)
    }
}
