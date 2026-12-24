import SRCore
import SRQuestions
import SRSkins
import SwiftUI

#if DEBUG
/// 假外壳：真的 `QZSession`，不联网，照设定回话。
private struct QZSortingDemo: View {
    enum Way { case open, waiting, right, wrong, ended, unsent, solved }
    var look: Look, way: Way = .open, long = false, bins = 2, reduced = false, width = 393.0, small = false, palette: Palette = .standard
    @State private var session: QZSession?

    private var question: QZQuestion {
        var q = long ? QZSamples.longest(.sorting) : QZSamples.short(.sorting)
        if bins > 2, !long, case let .sorting(_, items) = q.body {
            q.body = .sorting(bins: ["亲眼看见", "听人说的", "梦里的", "自己编的"].prefix(bins).enumerated().map { QZItem(id: "b\($0.offset + 1)", text: $0.element) }, items: items)
        }
        if way == .solved { q.confirmed = QZSamples.answer(q.body) }
        return q
    }

    var body: some View {
        let context = QZContext(look: look, palette: palette, reduced: reduced, width: width, top: small ? 191 : long ? 220 : 150, bottom: small ? 653 : 800)
        ZStack(alignment: .topLeading) {
            Color(context.skin.ground)
            if let session {
                QZSortingView(question: session.question, phase: session.phase, context: context) { handle($0) }
                Text(session.question.title).foregroundStyle(Color(context.skin.ink)).padding(.horizontal, 28).padding(.top, 122)
            }
        }
        .frame(width: width, height: small ? 667 : 844)
        .clipped()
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
                guard case let .round(_, rows, _) = payload, case let .sorting(all, _)? = session?.question.body, let done = session?.question.rounds else { return }
                let verdict = way == .ended ? QZVerdict(.ended, wrongIDs: [rows[rows.count / 2]]) : way == .wrong ? QZVerdict(.wrong, wrongIDs: [rows[rows.count / 2]]) : QZVerdict(done >= all.count - 2 ? .right : .step)
                session?.receive(verdict, for: request.id, now: Date().timeIntervalSince1970)
            }
        default: break
        }
    }
}

// 等回执、对、错、没送到：打开后从上划到下，再按住往外拉，1.5 秒后来回执。
#Preview("星尘 打开") { QZSortingDemo(look: .stardust) }
#Preview("纸本 打开") { QZSortingDemo(look: .paper) }
#Preview("末世 打开") { QZSortingDemo(look: .survival) }
#Preview("城市 打开") { QZSortingDemo(look: .cyber) }
#Preview("星尘 对") { QZSortingDemo(look: .stardust, way: .right) }
#Preview("纸本 对") { QZSortingDemo(look: .paper, way: .right) }
#Preview("末世 对") { QZSortingDemo(look: .survival, way: .right) }
#Preview("城市 对") { QZSortingDemo(look: .cyber, way: .right) }
#Preview("星尘 错") { QZSortingDemo(look: .stardust, way: .wrong) }
#Preview("纸本 错") { QZSortingDemo(look: .paper, way: .wrong) }
#Preview("末世 错") { QZSortingDemo(look: .survival, way: .wrong) }
#Preview("城市 错") { QZSortingDemo(look: .cyber, way: .wrong) }
#Preview("纸本 等回执") { QZSortingDemo(look: .paper, way: .waiting) }
#Preview("城市 等回执") { QZSortingDemo(look: .cyber, way: .waiting) }
#Preview("星尘 没送到") { QZSortingDemo(look: .stardust, way: .unsent) }
#Preview("末世 没送到") { QZSortingDemo(look: .survival, way: .unsent) }
#Preview("没做对就结束") { QZSortingDemo(look: .paper, way: .ended) }
#Preview("三类") { QZSortingDemo(look: .paper, way: .right, bins: 3) }
#Preview("四类") { QZSortingDemo(look: .cyber, way: .right, bins: 4) }
#Preview("最长 375") { QZSortingDemo(look: .paper, way: .right, long: true, width: 375) }
#Preview("最长 SE 走纸") { QZSortingDemo(look: .paper, way: .right, long: true, width: 375, small: true) }
#Preview("最长 SE 走纸 错") { QZSortingDemo(look: .cyber, way: .wrong, long: true, width: 375, small: true) }
#Preview("最长 440") { QZSortingDemo(look: .stardust, way: .right, long: true, width: 440) }
#Preview("减弱动态") { QZSortingDemo(look: .survival, way: .right, reduced: true) }
#Preview("重进已做完") { QZSortingDemo(look: .stardust, way: .solved) }
#Preview("留在故事里") {
    ScrollView {
        VStack(spacing: 24) {
            ForEach(Look.allCases, id: \.self) { look in
                let question = QZSamples.short(.sorting)
                QZSortingKeepsake(question: question, answer: QZSamples.answer(question.body), context: QZContext(look: look, width: 390))
            }
        }
    }
    .background(Color.gray)
}
#endif
