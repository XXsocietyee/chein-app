import SRCore
import SRQuestions
import SRSkins
import SwiftUI

#if DEBUG
/// 假外壳：真的 `QZSession`，不联网，照设定回话。
private struct QZTableDemo: View {
    enum Way { case open, waiting, right, wrong, unsent, ended }
    var look: Look = .paper, palette: Palette = .standard, way: Way = .right, long = false, reduced = false, width = 390.0, height = 844.0
    @State private var session: QZSession?

    var body: some View {
        let context = QZContext(look: look, palette: palette, reduced: reduced, width: width, top: long ? 252 : 155, bottom: height - (height > 700 ? 44 : 20))
        ZStack(alignment: .topLeading) {
            Color(context.skin.ground)
            if let session {
                QZTableView(question: session.question, phase: session.phase, context: context) { handle($0) }
                    .environment(\.qzTableResend, { _ = self.session?.resend() })
            }
        }
        .frame(width: width, height: height)
        .ignoresSafeArea()
        .onAppear {
            guard session == nil else { return }
            var fresh = QZSession(question: QZSamples.table(long: long))
            fresh.entered()
            session = fresh
        }
    }

    private func handle(_ event: QZEvent) {
        switch event {
        case .touched: session?.touched()
        case let .submit(payload):
            guard let request = session?.submit(payload, now: 0) else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.5))
                var verdict = QZVerdict(way == .right ? .right : way == .ended ? .ended : .wrong, reply: "那天没有船。")
                verdict.rule = way == .right ? 0 : 2
                switch way {
                case .open, .waiting: break
                case .unsent: session?.offline(request.id)
                case .right, .wrong, .ended: session?.receive(verdict, for: request.id, now: 0)
                }
            }
        default: break
        }
    }
}

// 打开后点一行、按「确认」，1.5 秒后来回执。
#Preview("表 纸本 对") { QZTableDemo(look: .paper) }
#Preview("表 末世 对") { QZTableDemo(look: .survival) }
#Preview("表 星尘 对") { QZTableDemo(look: .stardust) }
#Preview("表 城市 对") { QZTableDemo(look: .cyber) }
#Preview("表 纸本 错") { QZTableDemo(look: .paper, palette: .white, way: .wrong) }
#Preview("表 末世 错") { QZTableDemo(look: .survival, palette: .white, way: .wrong) }
#Preview("表 星尘 等回执") { QZTableDemo(look: .stardust, way: .waiting) }
#Preview("表 城市 没送到") { QZTableDemo(look: .cyber, way: .unsent) }
#Preview("表 没做对就结束") { QZTableDemo(look: .paper, way: .ended) }
#Preview("表 减弱动态") { QZTableDemo(look: .stardust, way: .wrong, reduced: true) }
#Preview("表 最长 375 × 667") { QZTableDemo(look: .survival, way: .wrong, long: true, width: 375, height: 667) }
#Preview("表 最长 440") { QZTableDemo(look: .paper, way: .wrong, long: true, width: 440, height: 956) }
#Preview("表 留在故事里") {
    VStack(spacing: 24) {
        ForEach(Look.allCases, id: \.self) { look in
            let context = QZContext(look: look, top: 155)
            QZTableKeepsake(question: QZSamples.table(), answer: .pick(index: 3, optionID: "r4"), context: context).background(Color(context.skin.ground))
        }
    }
}
#endif
