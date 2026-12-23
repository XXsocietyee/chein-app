import SRCore
import SRQuestions
import SRSkins
import SwiftUI

#if DEBUG
/// 预览用的假主机：不联网，照设定回话。
private struct QZStoryDemo: View {
    enum Way { case next, ended, silent, waiting, offline }
    var look: Look = .paper, palette: Palette = .standard, way: Way = .next, long = false, reduced = false, hint = ""
    @State private var session: QZSession?
    @State private var turn = 0

    private var context: QZContext { QZContext(look: look, palette: palette, pet: .gudu, reduced: reduced, top: 122) }
    private var second: QZStoryStep {
        QZStoryStep(id: "s2", title: "第二样", text: "它往旁边挪了半步，墨点跟着挪了半步。",
                    options: [QZItem(id: "a", text: "“坐一会儿吧”，把椅子推过去"), QZItem(id: "b", text: "不看它，先把灯拨亮")])
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(context.skin.ground)
            if let session {
                QZStoryView(question: session.question, phase: session.phase, context: context, onEvent: handle)
                    .environment(\.qzStoryHint, hint)
            }
        }
        .frame(width: 390, height: 844)
        .onAppear {
            guard session == nil else { return }
            // 每次预览都从头来，不接上次写的
            var q = long ? QZSamples.longest(.story) : QZSamples.short(.story); q.id = UUID().uuidString
            var s = QZSession(question: q); s.entered(); session = s
        }
    }

    private func handle(_ event: QZEvent) {
        guard case let .submit(payload) = event, let request = session?.submit(payload, now: 0) else { return }
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            turn += 1
            switch way {
            case .waiting: break
            case .offline: session?.offline(request.id)
            case .next where turn == 1: session?.receive(QZVerdict(.next(second)), for: request.id, now: 0)
            case .silent: session?.receive(QZVerdict(.next(QZStoryStep(id: "e", title: "灯亮着", text: "椅子空着，灯下多了一双湿脚印。", options: [], terminal: true))), for: request.id, now: 0)
            case .next, .ended: session?.receive(QZVerdict(.ended, reply: "灯亮着。"), for: request.id, now: 0)
            }
        }
    }
}

#Preview("纸本") { QZStoryDemo(look: .paper) }
#Preview("末世") { QZStoryDemo(look: .survival) }
#Preview("城市") { QZStoryDemo(look: .cyber) }
#Preview("星尘") { QZStoryDemo(look: .stardust) }
#Preview("浅底") { QZStoryDemo(look: .stardust, palette: .white) }
#Preview("等回执") { QZStoryDemo(look: .stardust, way: .waiting) }
#Preview("写完一句就走到头") { QZStoryDemo(look: .survival, way: .ended) }
#Preview("最后一段没有回应") { QZStoryDemo(look: .paper, way: .silent) }
#Preview("没送到") { QZStoryDemo(look: .cyber, way: .offline) }
#Preview("提示") { QZStoryDemo(look: .paper, hint: "再看看墨点的边上，那里还有半个字没干") }
#Preview("最长题") { QZStoryDemo(look: .paper, long: true) }
#Preview("最长题，最后一段没有回应") { QZStoryDemo(look: .survival, way: .silent, long: true) }
#Preview("减弱动态") { QZStoryDemo(look: .cyber, reduced: true) }
#Preview("成品") {
    VStack(spacing: 12) {
        ForEach(Look.allCases, id: \.self) { look in
            QZStoryKeepsake(question: QZSamples.short(.story), answer: QZSamples.answer(QZSamples.short(.story).body), context: QZContext(look: look))
        }
    }
}
#endif
