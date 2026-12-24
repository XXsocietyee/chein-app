import SRCore
import SRQuestions
import SRSkins
import SwiftUI

#if DEBUG
/// 预览用的假主机：不看对错，照设定回话。
private struct QZMatchDemo: View {
    enum Way { case right, wrong, ended, waiting, offline }
    var look: Look = .paper, palette: Palette = .standard, way: Way = .right, long = false, reduced = false, done = 0
    @State private var session: QZSession?

    private var context: QZContext { QZContext(look: look, palette: palette, pet: .mashu, reduced: reduced) }
    private func fresh() -> QZSession {
        var q = long ? QZSamples.longest(.match) : QZSamples.short(.match)
        if done > 0, case let .pairs(all) = QZSamples.answer(q.body) { q.confirmed = .pairs(Array(all.prefix(done))) }
        var s = QZSession(question: q)
        s.entered()
        return s
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(context.skin.ground)
            if let session {
                Text(session.question.title).font(.system(size: 20, weight: .medium)).foregroundStyle(Color(context.skin.ink)).padding(.horizontal, 28).offset(y: 122)
                QZMatchView(question: session.question, phase: session.phase, context: context, onEvent: handle)
            }
        }
        .frame(width: 390, height: 844)
        .onAppear { if session == nil { session = fresh() } }
    }

    private func handle(_ event: QZEvent) {
        switch event {
        case .touched: session?.touched()
        case let .submit(payload):
            guard let request = session?.submit(payload, now: 0) else { return }
            Task {
                try? await Task.sleep(for: .seconds(0.6))
                switch way {
                case .waiting: break
                case .offline: session?.offline(request.id)
                case .wrong: session?.receive(QZVerdict(.wrong, reply: "这两半不是一张，再看看它们各自少了什么，想好了再推一次试试。"), for: request.id, now: 0)
                case .ended: session?.receive(QZVerdict(.ended), for: request.id, now: 0)
                case .right:
                    guard let now = session, case let .match(left, _) = now.question.body else { return }
                    var count = 1
                    if case let .pairs(old)? = now.question.confirmed { count += old.count }
                    session?.receive(QZVerdict(count == left.count ? .right : .step), for: request.id, now: 0)
                }
            }
        default: break
        }
    }
}

#Preview("纸本") { QZMatchDemo(look: .paper) }
#Preview("末世") { QZMatchDemo(look: .survival) }
#Preview("城市") { QZMatchDemo(look: .cyber) }
#Preview("星尘") { QZMatchDemo(look: .stardust) }
#Preview("答题中，已对一对") { QZMatchDemo(look: .cyber, palette: .yellow, done: 1) }
#Preview("等回执") { QZMatchDemo(look: .stardust, way: .waiting) }
#Preview("对，差最后一对") { QZMatchDemo(look: .survival, done: 2) }
#Preview("错") { QZMatchDemo(look: .paper, way: .wrong) }
#Preview("没做对就结束") { QZMatchDemo(look: .paper, way: .ended) }
#Preview("最长题答错，整张往下让") { QZMatchDemo(look: .paper, way: .wrong, long: true) }
#Preview("没送到") { QZMatchDemo(look: .paper, way: .offline) }
#Preview("最长题") { QZMatchDemo(look: .paper, long: true) }
#Preview("减弱动态") { QZMatchDemo(look: .cyber, reduced: true) }
#Preview("成品") {
    VStack(spacing: 12) {
        ForEach(Look.allCases, id: \.self) { look in
            QZMatchKeepsake(question: QZSamples.short(.match), answer: QZSamples.answer(QZSamples.short(.match).body), context: QZContext(look: look, bottom: 380))
        }
    }
}
#endif
