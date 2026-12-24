import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 排序：几条拼成一张，拖着换位置；排好了拿工具从最上面一路捋到最下面，就是交。
/// 坐标从屏幕左上角算，和 `QZContext` 的 top、bottom 一致。
public struct QZOrderView: View {
    private let question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: (QZEvent) -> Void
    @State private var model: QZOrderModel?

    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {
        self.question = question; self.phase = phase; self.context = context; self.onEvent = onEvent
    }

    public static let petCue: QZPetCue = QZOrderPet.cue
    /// 答错时宠物站哪。`sag` 是缝裂开以后最下面那条掉了多少，不知道就按全裂开算。
    public static func petSpot(question: QZQuestion, context: QZContext, screen: Double, sag: Double? = nil) -> QZOrderPetSpot {
        guard case let .order(items, _) = question.body else { return QZOrderPetSpot(right: context.width - 118, bottom: 0, isTight: false) }
        let layout = QZOrderFace.layout(items.map(\.text), context, hasWord: question.hasWord)
        return QZOrderPet.spot(layout: layout, sag: sag ?? 7 * Double(items.count - 1), screen: screen, reduced: context.reduced)
    }

    /// 长合以后那一整张的上沿：外壳从这里接过成品，不跳。
    static func keepsakeTop(question: QZQuestion, context: QZContext) -> Double? {
        guard case let .order(items, _) = question.body else { return nil }
        return QZOrderFace.layout(items.map(\.text), context, hasWord: question.hasWord).top - QZOrderLayout.pad
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if let model { QZOrderBench(model: model, isUnsent: phase == .unsent) }
        }
        .onAppear(perform: open)
        .onChange(of: phase) { _, value in model?.update(value) }
        .onChange(of: context) { _, value in model?.fit(value) }
    }

    private func open() {
        guard model == nil, case let .order(items, word) = question.body, !items.isEmpty else { return }
        var done: [String]?
        if phase.isOver, case let .order(ids)? = question.confirmed, Set(ids) == Set(items.map(\.id)), ids.count == items.count { done = ids }
        let made = QZOrderModel(items: items, word: word, peek: question.peek, confirmed: done, hasWord: question.hasWord, phase: phase, context: context)
        made.send = onEvent
        model = made
        // 重进时已经做完了，没有收尾可演
        if done != nil { onEvent(.settled) } else if case .ended = phase { made.update(phase) }
    }
}

/// 桌面：每一帧画一遍，手势也收在这里。
private struct QZOrderBench: View {
    let model: QZOrderModel, isUnsent: Bool
    @GestureState private var isTouching = false

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: model.isStill)) { timeline in
            QZOrderScene(model: model, isUnsent: isUnsent)
                .onChange(of: timeline.date) { _, now in model.tick(now) }
        }
        // 只收题这一块的手，上面的返回、提示不挡
        .contentShape(Path(CGRect(x: 0, y: model.layout.top - 44, width: model.context.width, height: model.layout.height + 170)))
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .updating($isTouching) { _, state, _ in state = true }
                .onChanged { model.touch($0.startLocation, $0.steady) }
                .onEnded { _ in model.release() }
        )
        // 被系统打断时没有 onEnded，靠它松手
        .onChange(of: isTouching) { _, on in if !on { model.release() } }
        .allowsHitTesting(!isUnsent)
    }
}

private struct QZOrderScene: View {
    let model: QZOrderModel, isUnsent: Bool

    private var context: QZContext { model.context }
    private var look: Look { context.look }
    private var layout: QZOrderLayout { model.layout }
    private var time: Double { model.board.time }
    private var isWhole: Bool { model.board.stage == .fuse || model.board.stage == .settled }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if context.reduced, model.board.stage == .play, model.board.front < layout.top { guide }
            if model.board.stage != .settled {
                ForEach(model.board.strips, id: \.id) { strip in
                    QZOrderStripView(model: model, strip: strip, isUnsent: isUnsent)
                        .zIndex(model.held == strip.index ? 20 : strip.lift >= 0.05 ? 10 : Double(strip.slot) * 0.01)
                }
            }
            if isWhole { whole.zIndex(30) }
            if model.board.stage != .settled { Canvas { c, _ in air(&c) }.allowsHitTesting(false).accessibilityHidden(true).zIndex(40) }
            tool.zIndex(50)
        }
    }

    // MARK: 长合

    private var whole: some View {
        let p = model.board.fused, pad = QZOrderLayout.pad, board = model.board, t = time - model.stageAt
        let lines = board.strips.sorted { $0.slot < $1.slot }.map { layout.lines[$0.index] }
        // 城市：通电时闪两下；末世：很快显出来，再描金线；纸本、星尘：一点点长满
        let on = board.stage == .settled || p >= 1 || t < 0.08 || (t > 0.2 && t < 0.27) || t > 0.42
        let shown = look == .cyber ? (on ? 1 : 0.25) : look == .survival ? min(1, p * 3) : 1
        let art = QZOrderWhole(look: look, palette: context.palette, layout: layout, lines: lines, word: model.word, gold: p)
        let ink = QZOrderInk(context.skin)
        return Group {
            if p < 1, look == .paper || look == .stardust {
                art.compositingGroup().colorEffect(ShaderLibrary.bundle(.module).qz_order_fuse(
                    .float4(layout.width, layout.height, layout.row, layout.columnX), .float2(look.qzOrderCode, p), .image(QZOrderFace.noise)))
            } else if look == .cyber, p < 1 {
                art.shadow(color: Color(ink.rim).opacity(on ? 0.75 * (1 - min(1, max(0, (p - 0.7) / 0.3))) : 0), radius: 23)
            } else { art }
        }
        .opacity(shown)
        .offset(x: layout.left - pad, y: layout.top - pad)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.map { $0.joined() }.joined(separator: "，然后，"))
        .accessibilityHidden(board.stage != .settled)
    }

    // MARK: 减弱动态时的示范：从工具往下，一条由粗到细、由亮到暗的路

    private var guide: some View {
        Canvas { c, _ in
            let x = layout.left + layout.columnX, top = layout.top + 34, end = layout.top + layout.height - 6
            guard end > top else { return }
            var path = Path()
            path.move(to: CGPoint(x: x - 9, y: top)); path.addLine(to: CGPoint(x: x + 9, y: top))
            path.addLine(to: CGPoint(x: x + 1, y: end)); path.addLine(to: CGPoint(x: x - 1, y: end)); path.closeSubpath()
            let color = Color(QZOrderInk(context.skin).text)
            c.fill(path, with: .linearGradient(Gradient(colors: [color.opacity(0.5), color.opacity(0.12)]), startPoint: CGPoint(x: x, y: top), endPoint: CGPoint(x: x, y: end)))
        }
        .allowsHitTesting(false).accessibilityHidden(true).zIndex(35)
    }

    // MARK: 水纹、渣、火星、电弧

    private func air(_ c: inout GraphicsContext) {
        let board = model.board, ink = QZOrderInk(context.skin)
        if !model.bits.rings.isEmpty {
            var inner = c
            inner.clip(to: Path(CGRect(x: layout.left, y: layout.top - 2, width: layout.width, height: layout.height + 16)))
            for ring in model.bits.rings {
                let t = (time - ring.born) / QZOrderBits.ringLife
                for k in 0..<3 {
                    let r = 14 + t * 190 - Double(k) * 15
                    guard r >= 3 else { continue }
                    let fade = ring.strength * (1 - t) * (1 - Double(k) * 0.28)
                    let box = CGRect(x: ring.x - r, y: ring.y - r * 0.62, width: r * 2, height: r * 1.24)
                    inner.stroke(Path(ellipseIn: box), with: .color(.white.opacity(max(0, 0.4 * fade))), lineWidth: 1.5)
                    inner.stroke(Path(ellipseIn: box.offsetBy(dx: 0, dy: 2)), with: .color(.black.opacity(max(0, 0.28 * fade))), lineWidth: 1.5)
                }
            }
        }
        let dust = Color(context.skin.deep), spark = Color(ink.tube.mixed(RGBA(0xffffff), 0.5))
        for bit in model.bits.bits {
            if bit.isSpark {
                var tail = Path()
                tail.move(to: CGPoint(x: bit.x, y: bit.y)); tail.addLine(to: CGPoint(x: bit.x - bit.vx * 0.025, y: bit.y - bit.vy * 0.025))
                c.stroke(tail, with: .color(spark.opacity(bit.fade)), lineWidth: bit.size)
            } else {
                c.fill(Path(CGRect(x: bit.x, y: bit.y, width: bit.size, height: bit.size)), with: .color(dust.opacity(bit.fade * 0.8)))
            }
        }
        guard look == .cyber, !context.reduced, board.stage == .play || board.stage == .fallen else { return }
        c.blendMode = .plusLighter
        let frame = (time * 60).rounded(.down), x0 = layout.left + layout.columnX - layout.column * 0.42, wide = layout.column * 0.84
        for (slot, since) in board.cracks where time - since < 0.5 || QZOrderNoise.white(frame, Double(slot * 11)) < 0.06 {
            let y = layout.top + Double(slot) * layout.row + (board.strips.first { $0.slot == slot }?.dropY ?? 0) + 1.5
            for n in 0..<2 {
                var arc = Path()
                arc.move(to: CGPoint(x: x0, y: y))
                for i in 1...14 { arc.addLine(to: CGPoint(x: x0 + wide * Double(i) / 14, y: y + (QZOrderNoise.white(frame * 3 + Double(i), Double(slot * 20 + n)) - 0.5) * 13)) }
                c.stroke(arc, with: .color(n == 1 ? .white : Color(ink.tube).opacity(0.55)), lineWidth: n == 1 ? 1 : 4)
            }
        }
    }

    // MARK: 工具

    private var tool: some View {
        let board = model.board, t = time - model.stageAt, waits = model.isWaiting && !isUnsent, works = model.isWorking
        let seen: Double = switch board.stage {
        case .enter: min(1, max(0, (t - 0.35) / 0.3))
        case .show, .play, .fallen, .over: 1
        case .right: context.reduced ? 0 : min(1, max(0, 1 - t / 0.3))
        case .fuse, .settled: 0
        }
        var x = board.toolX, y = model.toolY
        if look == .survival, !context.reduced { y -= 7 * (1 - min(1, model.hit)) * (works && board.stage != .show ? 1 : 0.4) }
        // 等回执：停在最底下，手没闲着
        if waits, !context.reduced {
            x += look == .cyber ? 0 : sin(time * 5) * 5
            if look == .survival { y -= abs(sin(time * 6)) * 5 }
        }
        if isUnsent { y -= 10 }
        let art = QZOrderToolArt(look: look, palette: context.palette, column: layout.column)
        let bright: Double = context.reduced ? 1 : isUnsent ? 0.25 : works ? 0.85 + 0.15 * sin(time * 61) : 0.72 + 0.28 * sin(time * 2.4)
        return ZStack {
            art.equatable()
            if look == .cyber {
                QZOrderSpark(color: QZOrderInk(context.skin).tube, isOn: works, brightness: bright)
                    .offset(y: QZOrderToolArt.contact - QZOrderToolArt.height / 2)
            }
        }
        .frame(width: art.width, height: QZOrderToolArt.height)
        .rotationEffect(.radians(isUnsent ? -0.122 : look == .paper && !context.reduced ? max(-0.12, min(0.12, board.toolLag * 0.01)) : 0), anchor: UnitPoint(x: 0.5, y: QZOrderToolArt.contact / QZOrderToolArt.height))
        .opacity(seen * (isUnsent ? 0.6 : 1))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(QZOrderVoice.tool)
        .accessibilityValue(isUnsent ? QZOrderVoice.unsent : waits ? QZOrderVoice.sending : "")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.wipeAll() }
        .accessibilityHidden(board.stage == .right || isWhole)
        .offset(x: x - art.width / 2, y: y - QZOrderToolArt.contact)
        .allowsHitTesting(false)
    }
}

/// 一条。
private struct QZOrderStripView: View {
    let model: QZOrderModel, strip: QZOrderBoard.Strip, isUnsent: Bool

    var body: some View {
        let context = model.context, look = context.look, layout = model.layout, board = model.board, skin = context.skin, ink = QZOrderInk(skin)
        let pad = QZOrderLayout.pad, wide = layout.width + pad * 2, tall = layout.row + pad * 2, shift = board.shift(strip)
        let last = max(board.wordAt, model.trace.rows[strip.index].filter { $0 < QZOrderTrace.never }.max() ?? 0)
        let flick = board.time - last < 0.3 && !context.reduced ? 0.6 + 0.4 * sin(board.time * 50) : 1
        let rows = model.trace.rows[strip.index].count, touched = model.trace.rows[strip.index].contains { $0 < QZOrderTrace.never }
        let shows = board.wordAt >= 0, shape = QZOrderShape(look: look, width: layout.width, height: layout.row)
        ZStack {
            if look != .cyber {
                shape.fill(Color.black).blur(radius: 9)
                    .opacity((look == .paper ? 0.13 : look == .survival ? 0.34 : 0.36) + strip.lift * 0.2)
                    .offset(x: strip.lift * 3, y: 2 + strip.lift * 8)
            }
            QZOrderPaper(look: look, palette: context.palette, width: layout.width, height: layout.row, index: strip.index).equatable()
            if touched {
                QZOrderReveal(look: look, skin: skin, layout: layout, word: model.word, height: layout.row, shift: shift, index: strip.index,
                              time: board.time, wordAt: board.wordAt, tornTop: strip.tornTop, tornBottom: strip.tornBottom, isDead: strip.dead,
                              reduced: context.reduced, data: model.trace.packed(strip.index), rows: rows)
                    .opacity(board.trace * (isUnsent ? 0.45 : 1))
                    .saturation(isUnsent ? 0 : 1)
            }
            if look == .cyber, shows, touched, !strip.dead {
                QZOrderHalo(word: model.word, layout: layout, height: layout.row, shift: shift, color: ink.tube).equatable()
                    .blendMode(.plusLighter)
                    .opacity(0.75 * flick * min(1, max(0, (board.front - strip.y) / layout.row)) * min(1, max(0, (board.time - board.wordAt) / 0.35)))
            }
            QZOrderWords(rows: [layout.lines[strip.index]], look: look, layout: layout, color: ink.text).equatable()
            if look == .cyber, strip.lift > 0.01 { shape.stroke(Color(skin.ink).opacity(0.7 * strip.lift), lineWidth: 1.4) }
        }
        .frame(width: wide, height: tall)
        .rotationEffect(.radians(strip.turn + tilt(look, board)))
        .opacity(strip.alpha)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.items[strip.index].text)
        .accessibilityValue(QZOrderVoice.place(slot: strip.slot, count: model.count, isBroken: board.cracks[strip.slot] != nil))
        .accessibilityAddTraits(model.held == strip.index ? .isSelected : [])
        .accessibilityActions {
            if strip.slot > 0 { Button("上移") { model.place(strip.index, at: strip.slot - 1) } }
            if strip.slot < model.count - 1 { Button("下移") { model.place(strip.index, at: strip.slot + 1) } }
            ForEach(0..<model.count, id: \.self) { slot in
                if slot != strip.slot { Button("放到第 \(slot + 1) 条") { model.place(strip.index, at: slot) } }
            }
        }
        .accessibilitySortPriority(Double(model.count - strip.slot))
        .accessibilityHidden(board.stage == .fuse || board.stage == .settled)
        .offset(x: layout.left - pad + strip.x + strip.dropX, y: strip.y - pad + strip.dropY + rise(look, board, context.reduced))
    }

    /// 城市：裂开的那一条歪一点。
    private func tilt(_ look: Look, _ board: QZOrderBoard) -> Double {
        guard look == .cyber, let since = board.cracks[strip.slot] else { return 0 }
        return 0.012 * min(1, max(0, (board.time - since) / 0.08))
    }

    /// 拎起来往上抬；末世还会震。示范时第二条自己抬一下：条也能动。
    private func rise(_ look: Look, _ board: QZOrderBoard, _ reduced: Bool) -> Double {
        var y = -strip.lift * (look == .survival ? 2 : 5)
        guard !reduced else { return y }
        if look == .survival { y += sin(board.time * 90 + Double(strip.index)) * model.jolt * 1.1 }
        if look == .stardust { y += sin(board.time * 1.5 + Double(strip.slot) * 1.1) * strip.lift * 1.6 }
        return y - board.hop(strip)
    }
}
