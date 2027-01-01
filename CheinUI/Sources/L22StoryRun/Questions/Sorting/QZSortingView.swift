import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 分类：一笔从上划到下，句子从哪边绕过去就归哪边；划完按住往外拉，分成两半，就是交这一轮。
/// 坐标从屏幕左上角算，和 `QZContext` 的 top、bottom 一致。
public struct QZSortingView: View {
    private let question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: (QZEvent) -> Void
    @State private var model: QZSortingModel?

    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {
        self.question = question; self.phase = phase; self.context = context; self.onEvent = onEvent
    }

    public static let petCue: QZPetCue = QZSortingPet.cue
    /// 答错时宠物站哪：看这一轮的纸下面还剩多少地方。
    public static func petSpot(question: QZQuestion, context: QZContext, screen: Double) -> QZPetSpot {
        QZSortingPet.spot(bottom: layout(question, context)?.bottom ?? context.bottom, screen: screen)
    }
    /// 做完停下来的那一张的上沿：外壳从这里接过成品，不跳。
    static func keepsakeTop(question: QZQuestion, context: QZContext) -> Double? { context.sortingDesk.top + 18 - QZSortingPicture.margin }

    private static func layout(_ question: QZQuestion, _ context: QZContext) -> QZSortingLayout? {
        guard case let .sorting(bins, items) = question.body, bins.count > 1 else { return nil }
        var done: [String: String] = [:]
        if case let .placement(map)? = question.confirmed { done = map }
        return QZSortingBoard(bins: bins, items: items, confirmed: done, rounds: question.rounds, context: context.sortingDesk, measure: QZSortingFace.measure(context.look)).layout
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if let model { QZSortingBench(model: model, isUnsent: phase == .unsent) }
        }
        .onAppear(perform: open)
        .onChange(of: phase) { _, value in model?.update(value, question) }
        .onChange(of: context) { _, value in model?.fit(value) }
    }

    private func open() {
        guard model == nil, case let .sorting(bins, items) = question.body, bins.count > 1, !items.isEmpty else { return }
        let made = QZSortingModel(question: question, bins: bins, items: items, phase: phase, context: context)
        made.send = onEvent
        model = made
        // 重进时已经做完了，没有收尾可演
        if made.isDone { onEvent(.settled) }
    }
}

/// 桌面：每一帧画一遍，手势也收在这里。
private struct QZSortingBench: View {
    let model: QZSortingModel, isUnsent: Bool
    @GestureState private var isTouching = false

    var body: some View {
        let layout = model.board.layout
        TimelineView(.animation(minimumInterval: nil, paused: model.isStill)) { timeline in
            QZSortingScene(model: model, isUnsent: isUnsent)
                .onChange(of: timeline.date) { _, now in model.tick(now) }
        }
        // 只收题这一块的手，上面的返回、提示不挡
        .contentShape(Path(CGRect(x: 0, y: layout.top, width: model.context.width, height: layout.bottom - layout.top + 40)))
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .updating($isTouching) { _, state, _ in state = true }
                .onChanged { model.touch($0.startLocation, $0.steady) }
                .onEnded { _ in model.release() }
        )
        // 被系统打断时没有 onEnded，靠它松手；晚一拍，正常抬手让 onEnded 先到
        .onChange(of: isTouching) { _, on in
            guard !on else { return }
            let stroke = model.stroke
            Task { @MainActor in model.release(cancelled: true, stroke: stroke) }
        }
        .allowsHitTesting(!isUnsent)
    }
}

private struct QZSortingScene: View {
    let model: QZSortingModel, isUnsent: Bool
    /// 旁白停在第几句；-1 是最上面那块。
    @AccessibilityFocusState private var focused: Int?

    private var context: QZContext { model.context }
    /// 整张纸，位置是纸上的；屏幕上还要减去 `roll.y`。
    private var layout: QZSortingLayout { model.board.sheet }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if let ending = model.ending {
                let shown = model.isDone ? 1 : min(1, max(0, (model.time - model.endingAt) / QZSortingModel.showTime))
                QZSortingWhole(picture: ending, context: context)
                    .offset(y: context.sortingDesk.top + 18 - QZSortingPicture.margin)
                    .opacity(shown)
                    .accessibilityHidden(true)
            } else {
                let picture = model.picture
                paper(picture)
                    // 没送到：颜色褪掉、变淡，两半绷着不动
                    .saturation(isUnsent ? 0 : 1)
                    .opacity(model.leaving != nil ? 0 : isUnsent ? 0.5 : 1)
                    .accessibilityHidden(true)
                if context.reduced { guide }
                voices
                    .onChange(of: focused) { _, i in if let i { model.reveal(i) } }
            }
            if let leaving = model.leaving { depart(leaving) }
        }
    }

    /// 一张纸摆在屏幕上。放不下的长纸往上挪 `rolled`，从题面底下淡出去，下面那截伸到屏幕外面；垫在一层空的上面，不把外面撑大。
    @ViewBuilder private func paper(_ picture: QZSortingPicture) -> some View {
        if picture.isLong {
            Color.clear
                .overlay(alignment: .topLeading) { QZSortingSheet(picture: picture, context: context).offset(y: picture.canvasTop - picture.rolled) }
                .mask(alignment: .top) { window(picture) }
        } else {
            QZSortingSheet(picture: picture, context: context).offset(y: picture.canvasTop)
        }
    }
    /// 纸往上走以后，上沿那 16 点慢慢淡掉；没走时一点不淡。
    private func window(_ picture: QZSortingPicture) -> some View {
        VStack(spacing: 0) {
            Color.black.opacity(picture.rolled > 0 ? 0 : 1).frame(height: max(0, picture.canvasTop))
            LinearGradient(colors: [Color.black.opacity(1 - min(1, picture.rolled / QZSortingPicture.above)), Color.black], startPoint: .top, endPoint: .bottom)
                .frame(height: QZSortingPicture.above)
            Color.black
        }
    }

    /// 划走的那一张往左退、淡掉（kind.css 的 .cut.off）；最后一张原地淡掉。
    private func depart(_ picture: QZSortingPicture) -> some View {
        let t = max(0, model.time - model.leftAt), slide = min(1, t / QZSortingModel.leaveTime), fade = min(1, t / 0.34)
        return paper(picture)
            .opacity(1 - fade)
            .offset(x: model.ending != nil ? 0 : -46 * slide * slide * slide)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: 减弱动态时的示范：还没动手时，两股由粗到细的路；划完以后，顶上往两边的两个尖

    private var guide: some View {
        Canvas { canvas, _ in
            var c = canvas
            let color = Color(QZSortingInk(context.skin).text), roll = model.board.roll
            // 走上去的那截不画到题面上
            if roll.isOn { c.clip(to: Path(CGRect(x: 0, y: roll.shown.from, width: context.width, height: roll.tall + 40))) }
            let blank = model.board.stage == .draw && model.board.rows.allSatisfy { $0.side == 0 }
            if blank {
                for branch in QZSortingGuide.branches(layout) {
                    for i in 1..<branch.count {
                        var path = Path()
                        path.move(to: CGPoint(x: branch[i - 1].x, y: branch[i - 1].y)); path.addLine(to: CGPoint(x: branch[i].x, y: branch[i].y))
                        c.stroke(path, with: .color(color.opacity(i == 1 ? 0.5 : 0.25)), style: StrokeStyle(lineWidth: i == 1 ? 5 : 2.5, lineCap: .round))
                    }
                }
            } else if model.isPullable {
                for side in [-1.0, 1.0] {
                    let x = layout.middle + side * 14, y = layout.top + 14
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: y - 6)); path.addLine(to: CGPoint(x: x + side * 26, y: y)); path.addLine(to: CGPoint(x: x, y: y + 6)); path.closeSubpath()
                    c.fill(path, with: .linearGradient(Gradient(colors: [color.opacity(0.7), color.opacity(0.2)]), startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x + side * 26, y: y)))
                }
            }
        }
        .offset(y: -model.board.roll.y)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: 旁白：每句一个，最上面一个「分开」

    private var voices: some View {
        let board = model.board, bins = model.allBins, k = board.round, rows = board.rows, roll = board.roll
        return ZStack(alignment: .topLeading) {
            Color.clear
                .frame(width: layout.right - layout.left, height: max(44, layout.headHeight))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(model.isPullable ? QZSortingVoice.pull : QZSortingVoice.task(bins, k))
                .accessibilityValue(isUnsent ? QZSortingVoice.unsent : model.isWaiting ? QZSortingVoice.waiting : QZSortingVoice.progress(k, bins.count))
                .accessibilityAddTraits(model.isPullable ? .isButton : [])
                .accessibilityAction { model.pullApart() }
                .accessibilityFocused($focused, equals: -1)
                .accessibilitySortPriority(roll.isOn ? Double(rows.count + 1) : 0)
                .offset(x: layout.left, y: layout.top)
            ForEach(rows.indices, id: \.self) { i in
                let row = rows[i], pitch = i + 1 < rows.count ? rows[i + 1].top - row.top : 60, tall = max(row.bottom - row.top, min(44, pitch))
                Color.clear
                    .frame(width: layout.right - layout.left, height: tall)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(row.lines.joined())
                    .accessibilityValue(value(row.side, bins, k))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { model.toggle(i) }
                    .accessibilityActions {
                        if row.side <= 0 { Button("归到 \(bins[min(k, bins.count - 1)].text)") { model.put(i, side: 1) } }
                        if row.side >= 0, k + 1 < bins.count { Button("归到 \(QZSortingVoice.others(bins, k))") { model.put(i, side: -1) } }
                    }
                    .accessibilityFocused($focused, equals: i)
                    // 长纸：藏着的那几句贴着看得见的边上，次序照纸上的排，旁白划得到；一聚焦纸就走过去
                    .accessibilitySortPriority(roll.isOn ? Double(rows.count - i) : 0)
                    .offset(x: layout.left, y: place((row.top + row.bottom - tall) / 2, tall))
            }
        }
        .allowsHitTesting(false)
    }

    /// 纸上的一块在屏幕哪儿；整块藏着的，收到看得见的边上，至少露 44。
    private func place(_ y: Double, _ tall: Double) -> Double {
        let roll = model.board.roll
        guard roll.isOn else { return y }
        return min(roll.top + roll.tall - 44, max(roll.top + 44 - tall, y - roll.y))
    }

    private func value(_ side: Int, _ bins: [QZItem], _ k: Int) -> String {
        model.board.isDemonstrating ? QZSortingVoice.idle : QZSortingVoice.side(side, bins: bins, round: k)
    }
}
