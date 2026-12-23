#if DEBUG
import SRCore
import SRQuestions
import SwiftUI

extension StoryRunGallery {
    static func questions(_ shot: StoryRunShot, _ p: PartContext) -> AnyView? {
        switch shot.view {
        case "QZQuestionScreen", "QZShellEnterView": AnyView(StoryRunQuestionShot(id: shot.id, context: p))
        default: nil
        }
    }
}

/// 自己当服务器。答错、等结果、断网要先交过一次才有：放一份没送到的答案，外壳一打开就会补交。
private struct StoryRunQuestionShot: View {
    let id: String, context: PartContext

    private var question: QZQuestion { QZSamples.short(QZKind.allCases.first { id.hasPrefix("q-" + $0.rawValue) } ?? .spell) }
    private var isRight: Bool { id.hasSuffix("-right") || id == "q-back" || id == "q-late" }
    private var isSent: Bool { id.hasSuffix("-wrong") || ["q-again", "q-sending", "q-offline"].contains(id) }

    var body: some View {
        QZQuestionScreen(question: question, scope: "画廊", look: context.look, palette: context.palette, pet: context.pet, hearts: context.run.stat?.hp,
                         missedBefore: id == "q-again" || id == "q-late",
                         passed: isRight ? QZVerdict(question.body.isStory ? .ended : .right, reply: "灯又亮了。\n楼下没有人。") : nil,
                         answer: isRight ? QZSamples.answer(question.body) : nil,
                         glyphs: id == "q-enter" ? glyphs : [], sentenceEnd: CGPoint(x: 230, y: 560), reducedMotion: context.reducedMotion ? true : nil,
                         outbox: outbox(), host: QZQuestionHost(submit: { _ in await answer() }, hint: { "先看灯" }),
                         petVisit: { _, _ in EmptyView() }, feel: { _ in EmptyView() })
            .background { SkinBackdrop(skin: context.skin, reducedMotion: context.reducedMotion) }
    }

    private var glyphs: [QZGlyph] {
        QZGlyph.collect(["架子上的东西都挂着签", "只有最里头那一件没有"], size: 18, top: 96, bottom: 840) { line, i in
            QZRect(x: 28 + Double(i) * 19, y: 400 + Double(line) * 68, width: 18, height: 25)
        }
    }

    private func outbox() -> QZMemoryOutbox {
        let box = QZMemoryOutbox()
        guard isSent else { return box }
        var session = QZSession(question: question)
        session.entered()
        if let request = session.submit(QZSamples.answer(question.body), now: 0, id: "画廊") {
            box.save(QZSavedRequest(request, scope: "画廊", stepID: nil))
        }
        return box
    }

    private func answer() async -> QZSubmitResult {
        try? await Task.sleep(for: .seconds(id == "q-sending" ? 600 : 0.8))
        return id == "q-offline" ? .offline : .verdict(QZVerdict(.wrong, reply: "再看看。"))
    }
}

private extension QZBody {
    var isStory: Bool { if case .story = self { true } else { false } }
}
#endif
