import SRCore
import SRQuestions
import SRSkins
import SwiftUI

#if DEBUG
/// 预览用的假主机：不看对错，照设定回话。
private struct QZSpellDemo: View {
    enum Way { case right, wrong, waiting, offline }
    var look: Look = .paper, palette: Palette = .standard, way: Way = .right, long = false, reduced = false, half = false
    @State private var session: QZSession?

    private var context: QZContext { QZContext(look: look, palette: palette, pet: .gudu, reduced: reduced) }
    private func fresh() -> QZSession {
        var q = long ? QZSamples.longest(.spell) : QZSamples.short(.spell)
        if half, case let .spell(slots, pool) = q.body {
            q.body = .spell(slots: slots.map { $0.isFillable ? QZSlot(index: $0.index, kind: .filled, char: pool[1]) : $0 }, pool: pool)
        }
        var s = QZSession(question: q)
        s.entered()
        return s
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(context.skin.ground)
            if let session {
                Text(session.question.title).font(.system(size: 20, weight: .medium)).foregroundStyle(Color(context.skin.ink)).padding(.horizontal, 28).offset(y: 96)
                QZSpellView(question: session.question, phase: session.phase, context: context, onEvent: handle)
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
                try? await Task.sleep(for: .seconds(0.8))
                switch way {
                case .waiting: break
                case .offline: session?.offline(request.id)
                case .wrong: session?.receive(QZVerdict(.wrong), for: request.id, now: 0)
                case .right: session?.receive(QZVerdict(.right), for: request.id, now: 0)
                }
            }
        default: break
        }
    }
}

#Preview("末世") { QZSpellDemo(look: .survival) }
#Preview("纸本") { QZSpellDemo(look: .paper) }
#Preview("星尘") { QZSpellDemo(look: .stardust) }
#Preview("城市") { QZSpellDemo(look: .cyber) }
#Preview("答题中，已填一个") { QZSpellDemo(look: .cyber, palette: .red, half: true) }
#Preview("等回执（摸一遍就交）") { QZSpellDemo(look: .stardust, way: .waiting, half: true) }
#Preview("错：纸本错开") { QZSpellDemo(look: .paper, way: .wrong, half: true) }
#Preview("错：城市灭灯") { QZSpellDemo(look: .cyber, way: .wrong, half: true) }
#Preview("对") { QZSpellDemo(look: .survival, way: .right, half: true) }
#Preview("没送到") { QZSpellDemo(look: .paper, way: .offline, half: true) }
#Preview("最长题") { QZSpellDemo(look: .paper, long: true) }
#Preview("最长题，城市") { QZSpellDemo(look: .cyber, long: true) }
#Preview("减弱动态") { QZSpellDemo(look: .survival, reduced: true) }
#Preview("成品") {
    ScrollView {
        VStack(spacing: 12) {
            ForEach(Look.allCases, id: \.self) { look in
                QZSpellKeepsake(question: QZSamples.short(.spell), answer: QZSamples.answer(QZSamples.short(.spell).body), context: QZContext(look: look, bottom: 560))
            }
        }
    }
}
#endif
