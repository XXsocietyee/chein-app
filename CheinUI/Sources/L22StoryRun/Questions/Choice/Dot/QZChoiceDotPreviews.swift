import SRCore
import SRQuestions
import SRSkins
import SwiftUI

#if DEBUG
/// 假外壳：真的 `QZSession`，不联网，照设定回话。
private struct QZChoiceDotDemo: View {
    enum Way { case open, waiting, right, wrong, unsent, ended }
    var look: Look = .stardust, palette: Palette = .standard, way: Way = .right, long = false, reduced = false, width = 393.0, hint = "", multi = false
    @State private var session: QZSession?

    var body: some View {
        let context = QZContext(look: look, palette: palette, pet: .mian, reduced: reduced, width: width, top: 122, bottom: 804)
        ZStack(alignment: .topLeading) {
            Color(context.skin.ground)
            if let session {
                QZChoiceDotView(question: session.question, phase: session.phase, context: context) { handle($0) }
                    .environment(\.qzChoiceDotStory, QZChoiceDotStory(glyphs: glyphs, hint: hint))
            }
        }
        .frame(width: width, height: 844)
        .ignoresSafeArea()
        .onAppear {
            guard session == nil else { return }
            var question = long ? QZSamples.longest(.choice) : QZSamples.short(.choice)
            question.isMulti = multi
            var fresh = QZSession(question: question)
            fresh.entered()
            session = fresh
        }
    }

    /// 假装正在读的几行字。
    private var glyphs: [QZGlyph] {
        let text = Array("灯灭以后，楼梯上多了一串脚印，往上走的，没有下来的。守门人说他什么都没听见。")
        return text.enumerated().map { i, c in
            let line = i / 15
            return QZGlyph(char: String(c), x: 34 + Double(i % 15) * 21, y: 500 + Double(line) * 36, top: 484 + Double(line) * 36, width: 18, height: 22, size: 18, line: line)
        }
    }

    private func handle(_ event: QZEvent) {
        switch event {
        case .touched: session?.touched()
        case let .submit(payload):
            guard let request = session?.submit(payload, now: 0) else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.5))
                switch way {
                case .open, .waiting: break
                case .unsent: session?.offline(request.id)
                case .wrong: session?.receive(QZVerdict(.wrong, reply: "他那天根本不在楼里。"), for: request.id, now: 0)
                case .right: session?.receive(QZVerdict(.right), for: request.id, now: 0)
                case .ended: session?.receive(QZVerdict(.ended, reply: "他早走了。"), for: request.id, now: 0)
                }
            }
        default: break
        }
    }
}

// 等回执、对、错、没送到：打开后把一个圆拨到最底下、松手，1.5 秒后来回执。
#Preview("星尘 对") { QZChoiceDotDemo(look: .stardust) }
#Preview("末世 对") { QZChoiceDotDemo(look: .survival) }
#Preview("纸本（不用这版）") { QZChoiceDotDemo(look: .paper, way: .open) }
#Preview("城市（不用这版）") { QZChoiceDotDemo(look: .cyber, way: .open) }
#Preview("星尘 错") { QZChoiceDotDemo(look: .stardust, way: .wrong) }
#Preview("末世 错") { QZChoiceDotDemo(look: .survival, way: .wrong) }
#Preview("星尘 等回执") { QZChoiceDotDemo(look: .stardust, way: .waiting) }
#Preview("末世 等回执") { QZChoiceDotDemo(look: .survival, palette: .blue, way: .waiting) }
#Preview("星尘 没送到") { QZChoiceDotDemo(look: .stardust, way: .unsent) }
#Preview("末世 没送到") { QZChoiceDotDemo(look: .survival, way: .unsent) }
#Preview("星尘 没做对就结束") { QZChoiceDotDemo(look: .stardust, palette: .red, way: .ended) }
#Preview("末世 没做对就结束") { QZChoiceDotDemo(look: .survival, way: .ended) }
#Preview("有提示") { QZChoiceDotDemo(look: .survival, palette: .white, hint: "看看灯下面。") }
#Preview("最长 375") { QZChoiceDotDemo(look: .stardust, palette: .white, way: .wrong, long: true, width: 375) }
#Preview("最长 440") { QZChoiceDotDemo(look: .survival, palette: .yellow, way: .wrong, long: true, width: 440) }
#Preview("减弱动态") { QZChoiceDotDemo(look: .stardust, way: .wrong, reduced: true) }
#Preview("多选 星尘 对") { QZChoiceDotDemo(look: .stardust, multi: true) }
#Preview("多选 末世 错") { QZChoiceDotDemo(look: .survival, way: .wrong, multi: true) }
#Preview("多选 星尘 没送到") { QZChoiceDotDemo(look: .stardust, way: .unsent, multi: true) }
#Preview("多选 末世 等回执") { QZChoiceDotDemo(look: .survival, way: .waiting, multi: true) }
#Preview("多选 最长 375") { QZChoiceDotDemo(look: .stardust, way: .wrong, long: true, width: 375, multi: true) }
#Preview("留在故事里") {
    VStack(spacing: 24) {
        ForEach(Look.allCases, id: \.self) { look in
            let question = QZSamples.short(.choice), context = QZContext(look: look, top: 122)
            QZChoiceDotKeepsake(question: question, answer: QZSamples.answer(question.body), context: context).background(Color(context.skin.ground))
        }
    }
}
#endif
