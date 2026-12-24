import SRCore
import SRQuestions
import SwiftUI

private struct QZQuestionReadyKey: EnvironmentKey { static let defaultValue: (@MainActor @Sendable () -> Void)? = nil }
extension EnvironmentValues {
    /// 题的画面摆好了、能动了，就叫一次。外壳等 `QZShell.readyLimit` 秒，没等到就告诉主机换画面。
    var qzQuestionReady: (@MainActor @Sendable () -> Void)? {
        get { self[QZQuestionReadyKey.self] }
        set { self[QZQuestionReadyKey.self] = newValue }
    }
}

// 题型 → 画面。只有这个文件认得八个题的类型：它们分别由 A5-1～A5-8 写，全部合进来之前这里编译不过。
// 选择题两种样子由主题定（look.choiceStyle），不问发布者。

struct QZQuestionBody: View {
    let question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: (QZEvent) -> Void

    /// 到点了，这种题准备好没有。`told` 是它自己报过。
    @MainActor static func isReady(_ question: QZQuestion, _ context: QZContext, told: Bool) -> Bool {
        if told { return true }
        guard QZShell.canStart(question, look: context.look) else { return false }
        if question.table != nil { return false }
        switch question.body.kind {
        // 这几种摆好了自己会报
        case .choice, .image, .spell, .story: return false
        // 这两种一出现就摆好了，没有要等的
        case .order, .sorting: return true
        case .match: return QZMatchModel.layout(question, context).flatMap { QZMatchArt.cached($0, context.look, screen: context.width) } != nil
        }
    }

    var body: some View {
        switch question.body.kind {
        case .choice where question.table != nil: QZTableView(question: question, phase: phase, context: context, onEvent: onEvent)
        case .choice:
            if context.look.choiceStyle == .dot {
                QZChoiceDotView(question: question, phase: phase, context: context, onEvent: onEvent)
            } else if question.isMulti {
                QZChoiceBambooMultiView(question: question, phase: phase, context: context, onEvent: onEvent)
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
    static func top(question: QZQuestion, answer: QZPayload?, context: QZContext, scope: String) -> Double? {
        switch question.body.kind {
        case .order: QZOrderView.keepsakeTop(question: question, context: context)
        case .match: QZMatchView.keepsakeTop(question: question, context: context)
        case .spell: QZSpellView.keepsakeTop(question: question, context: context)
        case .sorting: QZSortingView.keepsakeTop(question: question, context: context)
        case .choice where question.table != nil: answer.flatMap { QZTableKeepsake.place(question, $0, context)?.y }
        case .choice where context.look.choiceStyle == .bamboo && question.isMulti:
            answer.flatMap { QZChoiceBambooMultiView.keepsakeTop(question: question, answer: $0, context: context) }
        case .choice where context.look.choiceStyle == .bamboo:
            answer.flatMap { QZChoiceBambooView.keepsakeTop(question: question, answer: $0, context: context) }
        case .choice: QZChoiceDotView.keepsakeTop(question: question, context: context)
        case .story: QZStoryView.keepsakeTop(question: question, context: context, scope: scope)
        case .image: answer.flatMap { QZImageKeepsake(question: question, answer: $0, context: context).place?.y }
        }
    }

    /// 成品自己多宽，照各自 kind.js 收尾时裁的那一块。
    static func artWidth(question: QZQuestion, answer: QZPayload?, context: QZContext) -> Double {
        let width = context.width
        return switch question.body.kind {
        case .order: width - 24
        case .match: width - (context.look == .cyber ? 18 : 10)
        case .sorting: width - 22
        case .spell: QZSpellView.keepsakeWidth(question: question, context: context) ?? width
        case .image: answer.flatMap { QZImageKeepsake(question: question, answer: $0, context: context).place?.width } ?? width
        case .choice, .story: width
        }
    }

    public var body: some View {
        switch question.body.kind {
        case .choice where question.table != nil: QZTableKeepsake(question: question, answer: answer, context: context)
        case .choice:
            if context.look.choiceStyle == .dot {
                QZChoiceDotKeepsake(question: question, answer: answer, context: context)
            } else if question.isMulti {
                QZChoiceBambooMultiKeepsake(question: question, answer: answer, context: context)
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

/// 剧情选择留下来的那几句，外壳要知道每一行在哪、最后一段写没写在里面。和 `QZStoryKeepsake` 用的是同一份。
@MainActor
enum QZStoryEnd {
    static func keep(_ question: QZQuestion, _ answer: QZPayload?, _ context: QZContext, _ scope: String) -> QZStoryKeep? {
        guard question.body.kind == .story, let answer else { return nil }
        let record = QZStoryMemory.record(question.id, scope: scope)
        if record?.isDone == true, let done = QZStoryMemory.finished(question.id, context.look, width: context.width, scope: scope) { return done.keep }
        return QZStoryKeep(question: question, answer: answer, record: record, context: context, measure: QZStoryFace.measure(context.look))
    }
    /// 打开时就做完了：成品里是不是带着最后一段的字（那次没有回应，画面自己写的）。
    static func isWritten(_ question: QZQuestion, _ answer: QZPayload?, _ scope: String) -> Bool {
        guard case let .story(step) = question.body, case let .branch(i, _)? = answer,
              let record = QZStoryMemory.record(question.id, scope: scope), record.isDone, !(record.title + record.text).isEmpty, let last = record.said.last else { return false }
        return !step.options.indices.contains(i) || step.options[i].text == last.text
    }
    /// 从头到尾写过的每一句。
    static func written(_ question: QZQuestion, _ scope: String) -> [String] {
        guard question.body.kind == .story, let record = QZStoryMemory.record(question.id, scope: scope) else { return [] }
        return (record.said + (record.pending.map { [$0] } ?? [])).map(\.text)
    }
}

/// 题这一块排在哪。外壳据此让位、缩题面。
@MainActor
enum QZQuestionPlace {
    /// 分类现在这一轮排成什么样。
    static func sorting(_ question: QZQuestion, _ context: QZContext) -> QZSortingLayout? {
        guard case let .sorting(bins, items) = question.body, bins.count > 1 else { return nil }
        var done: [String: String] = [:]
        if case let .placement(map)? = question.confirmed { done = map }
        return QZSortingBoard(bins: bins, items: items, confirmed: done, rounds: question.rounds, context: context.sortingDesk, measure: QZSortingFace.measure(context.look)).layout
    }

    /// 要让位的那几种题。选择和剧情选择不用：竹简给提示自己留着地方，答错写在竹片里；句号、剧情选择的话由画面自己写。
    /// `message` 是题面底下那句话多高，`isWrong` 是不是答错的回应（连线只为这句自己让）。
    static func box(_ question: QZQuestion, _ context: QZContext, screen: Double, message: Double, isWrong: Bool) -> QZShellYield.Box? {
        switch question.body {
        case .choice: return QZTableModel.layout(question, context).map { QZShellYield.Box($0, bottom: context.bottom) }
        case .story: return nil
        case let .order(items, _):
            return QZShellYield.Box(QZOrderFace.layout(items.map(\.text), context, hasWord: question.hasWord), sag: 7 * Double(max(0, items.count - 1)))
        case .sorting: return sorting(question, context).map { QZShellYield.Box($0) }
        case let .image(items): return QZShellYield.Box(QZImageLayout(ratios: items.map { QZImageShelf.ratio($0) ?? 4.0 / 3 }, context: context))
        case .spell: return QZSpellDesk.layout(question, context).map { QZShellYield.Box($0) }
        case .match:
            guard let l = QZMatchModel.layout(question, context) else { return nil }
            let own = isWrong ? QZMatchYield.target(l, message: min(QZShellLayout.messageHeight, message.rounded()), screen: screen) : QZMatchYield()
            return QZShellYield.Box(l, own: own)
        }
    }
}

/// 各题自己的宠物台词和站位。
enum QZQuestionPet {
    @MainActor static func cue(_ question: QZQuestion, _ context: QZContext) -> QZPetCue {
        switch question.body.kind {
        case .choice where question.table != nil: QZTableView.petCue
        case .choice where question.isMulti: QZChoiceMultiPet.cue(context.look.choiceStyle == .dot ? QZChoiceDotView.petCue : QZChoiceBambooView.petCue)
        case .choice: context.look.choiceStyle == .dot ? QZChoiceDotView.petCue : QZChoiceBambooView.petCue
        case .image: QZImageView.petCue
        case .spell: QZSpellView.petCue
        case .order: QZOrderView.petCue
        case .match: QZMatchView.petCue
        case .sorting: QZSortingView.petCue
        case .story: QZStoryView.petCue
        }
    }
    /// `isTight` 是底下没地方：只探头，不说话。
    @MainActor static func wrongSpot(_ question: QZQuestion, _ context: QZContext, height: Double) -> (spot: QZPetSpot, isTight: Bool) {
        switch question.body.kind {
        case .order:
            let o = QZOrderView.petSpot(question: question, context: context, screen: height)
            return (QZPetSpot(right: o.right, bottom: o.bottom), o.isTight)
        case .match: return (QZMatchView.petSpot(question, context, height: height), false)
        case .image: return (QZImageView.petSpot(question, context, height: height), false)
        case .spell: return (QZSpellView.petSpot(question, context, height: height), false)
        case .sorting: return (QZSortingView.petSpot(question: question, context: context, screen: height), false)
        case .choice where question.table != nil: return (QZTableView.petSpot, false)
        case .choice where context.look.choiceStyle == .dot:
            return (QZShellPet.lowered(QZChoiceDotView.petSpot(question: question, context: context), screen: height, bottom: context.bottom - QZShellLayout.slack(.choice, isDot: true)), false)
        case .choice: return (QZChoiceBambooView.petSpot(question: question, context: context), false)
        case .story: return (QZStoryView.petSpot(question, context, height: height), false)
        }
    }
}
