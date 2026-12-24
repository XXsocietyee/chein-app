import SRCore
import SRQuestions
import SwiftUI

#if DEBUG
/// 预览用的假主机：不联网，照设定回话。
private struct QZShellDemo: View {
    enum Way { case right, wrong, wrongLong, waiting, offline, restored, restoredWrong, passed, silent }
    var kind: QZKind = .order, look: Look = .stardust, palette: Palette = .standard, way: Way = .right, long = false, letters = true, reduced = false

    private var question: QZQuestion { long ? QZSamples.longest(kind) : QZSamples.short(kind) }
    private var reply: String { "灯又亮了。\n楼下没有人。" }
    private var glyphs: [QZGlyph] {
        guard letters else { return [] }
        return QZGlyph.collect(["灯灭了以后街上只剩下脚步声", "她把钥匙放回那扇旧木门上"], size: 18, top: 96, bottom: 840) { p, i in
            QZRect(x: 28 + Double(i % 9) * 19, y: 400 + Double(p * 2 + i / 9) * 34, width: 18, height: 25)
        }
    }

    private func outbox() -> QZMemoryOutbox {
        let box = QZMemoryOutbox()
        if way == .restored || way == .restoredWrong {
            var session = QZSession(question: question)
            session.entered()
            if let request = session.submit(QZSamples.answer(question.body), now: 0, id: "预览") {
                var step: String?
                if case let .story(s) = question.body { step = s.id }
                box.save(QZSavedRequest(request, scope: "预览", stepID: step))
            }
        }
        return box
    }

    private func answer(_ request: QZSession.Request) async -> QZSubmitResult {
        try? await Task.sleep(for: .seconds(way == .waiting ? 600 : 0.8))
        switch way {
        case .wrong, .restoredWrong: return .verdict(QZVerdict(.wrong, reply: "再看看哪一句在前", cooldown: 3))
        case .wrongLong: return .verdict(QZVerdict(.wrong, reply: "有一句还拽着没松开。再想想它是谁说的，是亲眼看见的，还是后来听别人讲的；先把拿得准的放下，剩下的再一句一句看过去，不用着急。"))
        case .offline: return .offline
        case .silent:
            guard kind == .story else { return .verdict(QZVerdict(.ended)) }
            return .verdict(QZVerdict(.next(QZStoryStep(id: "s9", title: "灯亮着", text: "椅子空着，灯下多了一双湿脚印。", options: [], terminal: true))))
        default: return .verdict(QZVerdict(kind == .story ? .ended : .right, reply: reply))
        }
    }

    var body: some View {
        QZQuestionScreen(question: question, scope: "预览", look: look, palette: palette, pet: .douya, hearts: 3,
                         passed: way == .passed ? QZVerdict(.right, reply: reply) : nil,
                         answer: way == .passed ? QZSamples.answer(question.body) : nil,
                         glyphs: glyphs, sentenceEnd: CGPoint(x: 230, y: 560), reducedMotion: reduced, outbox: outbox(),
                         host: QZQuestionHost(submit: { await answer($0) }, hint: { "先看灯" }, slot: { CGRect(x: 28, y: 200, width: 334, height: 160) }),
                         petVisit: { visit, speaks in Text(speaks ? visit.line : "").padding(8).frame(width: 196, height: 160, alignment: .bottomTrailing) },
                         feel: { _ in EmptyView() })
            .background(Color(QZContext(look: look, palette: palette).skin.ground))
    }
}

#Preview("星尘 打开") { QZShellDemo(look: .stardust) }
#Preview("纸本 打开") { QZShellDemo(look: .paper) }
#Preview("末世 打开") { QZShellDemo(look: .survival) }
#Preview("城市 打开") { QZShellDemo(look: .cyber) }
#Preview("没有字的位置") { QZShellDemo(look: .paper, letters: false) }
#Preview("等回执") { QZShellDemo(kind: .match, look: .paper, way: .waiting) }
// 圆形句号：打开后把一个圆拨到最底下、松手
#Preview("句号 星尘 对") { QZShellDemo(kind: .choice, look: .stardust) }
#Preview("句号 末世 对") { QZShellDemo(kind: .choice, look: .survival) }
#Preview("句号 星尘 错和冷却") { QZShellDemo(kind: .choice, look: .stardust, way: .wrong) }
#Preview("句号 末世 错和冷却") { QZShellDemo(kind: .choice, look: .survival, palette: .blue, way: .wrong) }
#Preview("句号 等回执") { QZShellDemo(kind: .choice, look: .survival, way: .waiting) }
#Preview("句号 没送到") { QZShellDemo(kind: .choice, look: .stardust, way: .offline) }
#Preview("句号 杀掉重进") { QZShellDemo(kind: .choice, look: .survival, way: .restored) }
#Preview("句号 重交才判错") { QZShellDemo(kind: .choice, look: .stardust, way: .restoredWrong) }
#Preview("句号 看回应") { QZShellDemo(kind: .choice, look: .stardust, way: .passed) }
#Preview("句号 最长题") { QZShellDemo(kind: .choice, look: .survival, long: true) }
#Preview("句号 减弱动态") { QZShellDemo(kind: .choice, look: .stardust, reduced: true) }
#Preview("句号 没有字的位置") { QZShellDemo(kind: .choice, look: .stardust, letters: false) }
#Preview("竹简 重交才判错") { QZShellDemo(kind: .choice, look: .paper, way: .restoredWrong) }
#Preview("竹简 城市 对") { QZShellDemo(kind: .choice, look: .cyber) }
#Preview("剧情选择 没有回应") { QZShellDemo(kind: .story, look: .paper, way: .silent) }
#Preview("剧情选择 杀掉重进") { QZShellDemo(kind: .story, look: .paper, way: .restored) }
#Preview("剧情选择 减弱动态") { QZShellDemo(kind: .story, look: .cyber, way: .silent, reduced: true) }
#Preview("没做对就结束") { QZShellDemo(kind: .image, look: .paper, way: .silent) }
#Preview("最长题 小屏", traits: .fixedLayout(width: 375, height: 667)) { QZShellDemo(kind: .order, look: .stardust, long: true) }
#Preview("答错和冷却") { QZShellDemo(kind: .choice, look: .cyber, way: .wrong) }
// 四行的话：题往下让，宠物不压最后一行；减弱动态直接到位
#Preview("答错四行 排序") { QZShellDemo(kind: .order, look: .paper, way: .wrongLong) }
#Preview("答错四行 连线 最长题") { QZShellDemo(kind: .match, look: .cyber, way: .wrongLong, long: true) }
#Preview("答错四行 分类 末世") { QZShellDemo(kind: .sorting, look: .survival, way: .wrongLong) }
#Preview("答错四行 选图 减弱动态") { QZShellDemo(kind: .image, look: .stardust, way: .wrongLong, reduced: true) }
#Preview("分类太满 题面缩小") { QZShellDemo(kind: .sorting, look: .paper, long: true) }
#Preview("没送到") { QZShellDemo(kind: .spell, look: .survival, way: .offline) }
#Preview("杀掉重进") { QZShellDemo(kind: .order, look: .paper, way: .restored) }
#Preview("答对看回应") { QZShellDemo(kind: .order, look: .stardust, way: .passed) }
#Preview("最长题") { QZShellDemo(kind: .match, look: .paper, long: true) }
#Preview("减弱动态") { QZShellDemo(kind: .order, look: .cyber, reduced: true) }
#Preview("剧情选择") { QZShellDemo(kind: .story, look: .paper) }
#endif
