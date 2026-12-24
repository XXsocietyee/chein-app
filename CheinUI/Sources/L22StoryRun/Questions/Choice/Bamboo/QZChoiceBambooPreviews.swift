import SRCore
import SRQuestions
import SRSkins
import SwiftUI

#if DEBUG
/// 假外壳：真的 `QZSession`，不联网，照设定回话。
private struct QZChoiceBambooDemo: View {
    enum Way { case open, waiting, right, wrong, unsent, ended }
    var look: Look, way: Way = .open, long = false, reduced = false, width = 393.0, palette: Palette = .standard, multi = false
    @State private var session: QZSession?
    @State private var refusals = 0

    var body: some View {
        var context = QZContext(look: look, palette: palette, reduced: reduced, width: width, top: long ? 220 : 150, bottom: 800)
        context.refusals = refusals
        return ZStack(alignment: .topLeading) {
            Color(context.skin.ground)
            if let session {
                if multi {
                    QZChoiceBambooMultiView(question: session.question, phase: session.phase, context: context) { handle($0) }
                } else {
                    QZChoiceBambooView(question: session.question, phase: session.phase, context: context) { handle($0) }
                }
                Text(session.question.title).foregroundStyle(Color(context.skin.ink)).padding(.horizontal, 28).padding(.top, 122)
            }
        }
        .frame(width: width, height: 844)
        .ignoresSafeArea()
        .onAppear {
            var question = long ? QZSamples.longest(.choice) : QZSamples.short(.choice)
            question.isMulti = multi
            var made = QZSession(question: question)
            made.entered()
            session = made
        }
    }

    private func handle(_ event: QZEvent) {
        switch event {
        case .touched: session?.touched()
        case let .submit(payload):
            guard let request = session?.submit(payload, now: Date().timeIntervalSince1970) else { refusals += 1; return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(way == .waiting ? 600 : 1.5))
                if way == .unsent { session?.offline(request.id); return }
                session?.receive(way == .ended ? QZVerdict(.ended, reply: "他早走了。") : way == .wrong ? QZVerdict(.wrong, reply: "他那晚根本没上过楼。") : QZVerdict(.right), for: request.id, now: Date().timeIntervalSince1970)
            }
        default: break
        }
    }
}

// 等回执、对、错、没送到：打开后从最上面往下推到只剩一句，松手，1.5 秒后来回执。推到一半不松就是答题中。
#Preview("纸本 打开、答题中") { QZChoiceBambooDemo(look: .paper) }
#Preview("城市 打开、答题中") { QZChoiceBambooDemo(look: .cyber) }
#Preview("星尘 打开、答题中") { QZChoiceBambooDemo(look: .stardust) }
#Preview("末世 打开、答题中") { QZChoiceBambooDemo(look: .survival) }
#Preview("纸本 等回执") { QZChoiceBambooDemo(look: .paper, way: .waiting) }
#Preview("城市 等回执") { QZChoiceBambooDemo(look: .cyber, way: .waiting) }
#Preview("星尘 等回执") { QZChoiceBambooDemo(look: .stardust, way: .waiting) }
#Preview("末世 等回执") { QZChoiceBambooDemo(look: .survival, way: .waiting) }
#Preview("纸本 对") { QZChoiceBambooDemo(look: .paper, way: .right) }
#Preview("城市 对") { QZChoiceBambooDemo(look: .cyber, way: .right) }
#Preview("星尘 对") { QZChoiceBambooDemo(look: .stardust, way: .right) }
#Preview("末世 对") { QZChoiceBambooDemo(look: .survival, way: .right) }
#Preview("纸本 错") { QZChoiceBambooDemo(look: .paper, way: .wrong) }
#Preview("城市 错") { QZChoiceBambooDemo(look: .cyber, way: .wrong) }
#Preview("星尘 错") { QZChoiceBambooDemo(look: .stardust, way: .wrong) }
#Preview("末世 错") { QZChoiceBambooDemo(look: .survival, way: .wrong) }
#Preview("纸本 没送到") { QZChoiceBambooDemo(look: .paper, way: .unsent) }
#Preview("城市 没送到") { QZChoiceBambooDemo(look: .cyber, way: .unsent) }
#Preview("纸本 没做对就结束") { QZChoiceBambooDemo(look: .paper, way: .ended) }
#Preview("城市 没做对就结束") { QZChoiceBambooDemo(look: .cyber, way: .ended) }
#Preview("最长 375") { QZChoiceBambooDemo(look: .paper, way: .wrong, long: true, width: 375) }
#Preview("最长 440") { QZChoiceBambooDemo(look: .cyber, way: .wrong, long: true, width: 440) }
#Preview("减弱动态 纸本") { QZChoiceBambooDemo(look: .paper, way: .right, reduced: true) }
#Preview("减弱动态 城市") { QZChoiceBambooDemo(look: .cyber, way: .wrong, reduced: true) }
#Preview("多选 纸本 对") { QZChoiceBambooDemo(look: .paper, way: .right, multi: true) }
#Preview("多选 城市 错") { QZChoiceBambooDemo(look: .cyber, way: .wrong, multi: true) }
#Preview("多选 纸本 没送到") { QZChoiceBambooDemo(look: .paper, way: .unsent, multi: true) }
#Preview("多选 城市 等回执") { QZChoiceBambooDemo(look: .cyber, way: .waiting, multi: true) }
#Preview("多选 最长 375") { QZChoiceBambooDemo(look: .paper, way: .wrong, long: true, width: 375, multi: true) }
#Preview("留在故事里") {
    ScrollView {
        VStack(spacing: 24) {
            ForEach(Look.allCases, id: \.self) { look in
                let question = QZSamples.short(.choice)
                QZChoiceBambooKeepsake(question: question, answer: QZSamples.answer(question.body), context: QZContext(look: look, width: 390))
            }
        }
    }
    .background(Color.gray)
}
#endif
