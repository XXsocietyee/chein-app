import SRCore
import SRQuestions
import SRSkins
import SwiftUI

#if DEBUG
/// 假外壳：真的 `QZSession`，不联网，照设定回话。
private struct QZOrderDemo: View {
    enum Way { case open, playing, waiting, right, wrong, ended, unsent, solved, peek, late, reopened }
    var look: Look, way: Way = .open, long = false, reduced = false, width = 393.0, palette: Palette = .standard, hasWord = true
    @State private var session: QZSession?

    /// 错过一次以后服务器给的。
    private static let peek = QZPeek(text: "开门", at: ["s1": 3, "s2": 1, "s3": 0, "s4": 2])

    private var question: QZQuestion {
        var q = long ? QZSamples.longest(.order) : QZSamples.short(.order)
        if !hasWord, case let .order(items, _) = q.body { q.body = .order(items, word: nil); q.hasWord = false }
        if way == .peek || way == .late || way == .reopened, case let .order(items, _) = q.body { q.body = .order(items, word: nil); q.hasWord = false }
        if way == .reopened { q.peek = Self.peek }
        if way == .solved { q.confirmed = QZSamples.answer(q.body) }
        return q
    }

    var body: some View {
        let context = QZContext(look: look, palette: palette, reduced: reduced, width: width, top: long ? 220 : 150, bottom: 800)
        ZStack(alignment: .topLeading) {
            Color(context.skin.ground)
            if let session {
                QZOrderView(question: session.question, phase: session.phase, context: context) { handle($0) }
                Text(session.question.title).foregroundStyle(Color(context.skin.ink)).padding(.horizontal, 28).padding(.top, 122)
            }
        }
        .frame(width: width, height: 844)
        .ignoresSafeArea()
        .onAppear {
            var s = QZSession(question: question, passed: way == .solved ? QZVerdict(.right) : nil)
            s.entered()
            session = s
        }
    }

    private func handle(_ event: QZEvent) {
        switch event {
        case .touched: session?.touched()
        case let .submit(payload):
            guard let request = session?.submit(payload, now: Date().timeIntervalSince1970) else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(way == .waiting ? 600 : 1.5))
                if way == .unsent { session?.offline(request.id); return }
                if way == .ended, case let .order(ids) = payload { session?.receive(QZVerdict(.ended, wrongIDs: [ids[1]]), for: request.id, now: Date().timeIntervalSince1970); return }
                if way == .peek || way == .reopened {
                    session?.receive(QZVerdict(.wrong, wrongIDs: ["s2", "s3", "s4"], peek: Self.peek), for: request.id, now: Date().timeIntervalSince1970)
                    return
                }
                if way == .late {
                    session?.receive(QZVerdict(.right), for: request.id, now: Date().timeIntervalSince1970)
                    try? await Task.sleep(for: .seconds(0.9))
                    if let id = session?.final?.id { session?.finalAccepted(id, word: "开门") }
                    return
                }
                var second: [String]?
                if case let .order(ids) = payload { second = [ids[1], ids[ids.count - 1]] }
                session?.receive(way == .wrong ? QZVerdict(.wrong, wrongIDs: second) : QZVerdict(.right), for: request.id, now: Date().timeIntervalSince1970)
            }
        default: break
        }
    }
}

// 等回执、对、错、没送到：打开后把右边的工具从上捋到下，1.5 秒后来回执。
#Preview("星尘 打开") { QZOrderDemo(look: .stardust) }
#Preview("纸本 打开") { QZOrderDemo(look: .paper) }
#Preview("末世 打开") { QZOrderDemo(look: .survival) }
#Preview("城市 打开") { QZOrderDemo(look: .cyber) }
#Preview("星尘 对") { QZOrderDemo(look: .stardust, way: .right) }
#Preview("纸本 对") { QZOrderDemo(look: .paper, way: .right) }
#Preview("末世 对") { QZOrderDemo(look: .survival, way: .right) }
#Preview("城市 对") { QZOrderDemo(look: .cyber, way: .right) }
#Preview("星尘 错") { QZOrderDemo(look: .stardust, way: .wrong) }
#Preview("纸本 错") { QZOrderDemo(look: .paper, way: .wrong) }
#Preview("末世 错") { QZOrderDemo(look: .survival, way: .wrong) }
#Preview("城市 错") { QZOrderDemo(look: .cyber, way: .wrong) }
#Preview("纸本 等回执") { QZOrderDemo(look: .paper, way: .waiting) }
#Preview("城市 等回执") { QZOrderDemo(look: .cyber, way: .waiting) }
#Preview("星尘 没送到") { QZOrderDemo(look: .stardust, way: .unsent) }
#Preview("末世 没送到") { QZOrderDemo(look: .survival, way: .unsent) }
#Preview("没做对就结束") { QZOrderDemo(look: .paper, way: .ended) }
#Preview("减弱动态 打开") { QZOrderDemo(look: .stardust, reduced: true) }
#Preview("最长 375") { QZOrderDemo(look: .paper, long: true, width: 375) }
#Preview("最长 440") { QZOrderDemo(look: .cyber, long: true, width: 440) }
#Preview("减弱动态") { QZOrderDemo(look: .survival, way: .right, reduced: true) }
#Preview("没有词") { QZOrderDemo(look: .paper, way: .right, hasWord: false) }
#Preview("重进已做完") { QZOrderDemo(look: .stardust, way: .solved) }
#Preview("星尘 露字") { QZOrderDemo(look: .stardust, way: .peek) }
#Preview("纸本 露字") { QZOrderDemo(look: .paper, way: .peek) }
#Preview("末世 露字") { QZOrderDemo(look: .survival, way: .peek) }
#Preview("城市 露字") { QZOrderDemo(look: .cyber, way: .peek) }
#Preview("露字 减弱动态") { QZOrderDemo(look: .paper, way: .peek, reduced: true) }
#Preview("错过以后重进") { QZOrderDemo(look: .paper, way: .reopened) }
#Preview("词晚到") { QZOrderDemo(look: .survival, way: .late) }
#Preview("留在故事里") {
    ScrollView {
        VStack(spacing: 24) {
            ForEach(Look.allCases, id: \.self) { look in
                let question = QZSamples.short(.order)
                QZOrderKeepsake(question: question, answer: QZSamples.answer(question.body), context: QZContext(look: look, width: 390))
            }
        }
    }
    .background(Color.gray)
}
#endif
