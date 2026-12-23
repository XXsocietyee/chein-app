import SRCore
import SRQuestions
import SRSkins
import SwiftUI

#if DEBUG
/// 有残字的样例「渡口」：轮廓和 CheinUI/Checks/questions/node/Spell/stub.json 是同一份，服务器就是这么发的。
private enum QZSpellStubs {
    static let pair: [QZStub?] = [
        QZStub(box: [49, -796, 951, 89], o: [0.08, -0.08], d: [
            [190, -686, 190, -670, 193, -661, 234, -608, 256, -645, 281, -679, 261, -686, 222, -706, 215, -705, 200, -696],
            [49, -452, 55, -423, 97, -379, 113, -367, 122, -366, 138, -372, 162, -397, 165, -411, 164, -440, 159, -456, 151, -462, 58, -479, 53, -477, 50, -473],
            [302, -172, 286, -126, 276, -116, 232, -51, 148, 49, 125, 80, 121, 89, 136, 86, 166, 73, 240, 30, 333, -72, 365, -127, 338, -146, 304, -176],
            [142, -203, 92, -152, 63, -132, 58, -112, 61, -80, 66, -74, 70, -56, 81, -35, 101, -6, 112, 2, 122, 4, 149, 0, 162, -6, 173, -13, 181, -22, 187, -33, 191, -46, 190, -62, 167, -84, 164, -92, 164, -108, 186, -191, 216, -275, 224, -290, 220, -301, 180, -248],
            [531, -63, 488, -36, 444, -14, 371, 17, 366, 20, 366, 23, 375, 32, 390, 36, 429, 27, 444, 27, 460, 25, 500, 15, 550, -5, 629, -52, 636, -48, 679, -5, 725, 30, 789, 67, 834, 87, 841, 88, 856, 85, 896, 68, 923, 62, 933, 56, 947, 57, 950, 51, 949, 24, 941, 9, 907, -8, 813, -46, 732, -89, 688, -74, 647, -66, 607, -62, 565, -62, 534, -65],
        ]),
        QZStub(box: [194, -605, 872, -32], o: [0.1, 0.1], d: [
            [388, -588, 277, -559, 211, -536, 201, -528, 199, -514, 194, -500, 206, -470, 231, -314, 256, -202, 256, -171, 253, -159, 242, -140, 251, -128, 256, -116, 271, -56, 285, -43, 307, -32, 317, -33, 325, -37, 344, -66, 324, -103, 312, -133, 303, -165, 298, -197, 296, -230, 298, -262, 309, -318, 298, -372, 287, -452, 279, -468, 281, -479, 287, -484, 311, -497, 351, -512, 395, -525, 430, -532, 457, -534, 523, -528, 554, -536, 588, -541, 639, -542, 689, -536, 722, -527, 754, -515, 799, -492, 843, -459, 867, -509, 872, -527, 869, -537, 858, -543, 776, -564, 567, -602, 510, -605, 484, -604],
        ]),
    ]
    static var question: QZQuestion {
        QZQuestion(id: "spell-stub", title: "捡到的地方：□□，末班船，靠窗的座位。",
                   body: .spell(slots: pair.enumerated().map { QZSlot(index: $0.offset, kind: .blank, stub: $0.element) }, pool: ["渡", "口", "山", "上", "桥", "头", "车", "站"]), canHint: true)
    }
}

/// 预览用的假主机：不看对错，照设定回话。
private struct QZSpellDemo: View {
    enum Way { case right, wrong, waiting, offline, ended }
    var look: Look = .paper, palette: Palette = .standard, way: Way = .right, long = false, reduced = false, half = false, stubbed = false
    @State private var session: QZSession?

    private var context: QZContext { QZContext(look: look, palette: palette, pet: .gudu, reduced: reduced) }
    private func fresh() -> QZSession {
        var q = stubbed ? QZSpellStubs.question : long ? QZSamples.longest(.spell) : QZSamples.short(.spell)
        if half, case let .spell(slots, pool) = q.body {
            let filled: [QZSlot] = slots.enumerated().map { at, slot -> QZSlot in
                guard slot.isFillable else { return slot }
                return QZSlot(index: slot.index, kind: .filled, char: pool[(way == .right ? 0 : 1) + (stubbed ? at : 0)], stub: slot.stub)
            }
            q.body = .spell(slots: filled, pool: pool)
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
                case .ended: session?.receive(QZVerdict(.ended), for: request.id, now: 0)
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
#Preview("残字：末世") { QZSpellDemo(look: .survival, stubbed: true) }
#Preview("残字：纸本") { QZSpellDemo(look: .paper, stubbed: true) }
#Preview("残字：星尘") { QZSpellDemo(look: .stardust, stubbed: true) }
#Preview("残字：城市") { QZSpellDemo(look: .cyber, stubbed: true) }
#Preview("残字：对，合上") { QZSpellDemo(look: .cyber, way: .right, half: true, stubbed: true) }
#Preview("残字：错") { QZSpellDemo(look: .paper, way: .wrong, half: true, stubbed: true) }
#Preview("没做对就结束") { QZSpellDemo(look: .cyber, way: .ended, half: true, stubbed: true) }
#Preview("残字：减弱动态") { QZSpellDemo(look: .paper, reduced: true, stubbed: true) }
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
