import Observation
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

private struct QZMessageHeightKey: EnvironmentKey { static let defaultValue = 0.0 }
extension EnvironmentValues {
    /// 题面底下那句话现在多高，没有就是 0。只有竹简多选看：按钮不能跟着让，所以它自己让。
    var qzMessageHeight: Double {
        get { self[QZMessageHeightKey.self] }
        set { self[QZMessageHeightKey.self] = newValue }
    }
}

/// 竹简多选：一根竹简往右抽，抽出一半停住，再点一下推回去；底下的按钮才算交。照小程序 q-choice 的 `q.multi` 那几处。
/// 坐标从屏幕左上角算，和 `QZContext` 的 top、bottom 一致。
struct QZChoiceBambooMultiView: View {
    private let question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: (QZEvent) -> Void
    @State private var model: QZChoiceBambooMultiModel?
    @State private var yielded = QZChoiceBambooMultiYield()
    @Environment(\.qzQuestionReady) private var ready
    @Environment(\.qzStoryScope) private var scope
    @Environment(\.qzMessageHeight) private var message
    /// 换了这些就重新摆：哪道题、多大的屏。
    private struct Job: Equatable { let id: String, body: QZBody, look: Look, reduced: Bool, width: Double, top: Double, bottom: Double }
    private var job: Job {
        Job(id: question.id, body: question.body, look: context.look, reduced: context.reduced, width: context.width, top: context.top, bottom: context.bottom)
    }

    init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {
        self.question = question; self.phase = phase; self.context = context; self.onEvent = onEvent
    }

    /// 站住以后那一张的上沿：外壳从这里接过成品，不跳。
    static func keepsakeTop(question: QZQuestion, answer: QZPayload, context: QZContext) -> Double? {
        QZChoiceBambooMultiKeepsake.finished(question, answer, context).map { $0.stack.top - QZChoiceBambooCrop.margin(context.look) }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            if let model {
                QZChoiceBambooMultiBench(model: model, context: context, yielded: yielded)
                if !model.button.isEmpty {
                    QZChoiceGo(text: model.button, look: context.look, ground: context.skin.deep, ink: context.skin.ground, width: context.width) { model.submit() }
                        .offset(x: QZShellLayout.side, y: context.bottom - QZShellLayout.buttonHeight)
                }
            }
        }
        .onAppear(perform: open)
        .task(id: job) {
            open()
            await model?.prepare(context)
            follow()
            if model?.map != nil { ready?() }
        }
        .onChange(of: phase) { _, value in model?.update(value) }
        .onChange(of: context.refusals) { _, value in model?.refused(value) }
        .onChange(of: message) { follow() }
        .onDisappear { model?.letGo() }
    }

    private func open() {
        if let old = model, !QZChoiceAgain.isAnother(old.question, question) { return }
        // 六句是材料画得下的上限，也是编辑器允许的上限
        guard case let .choice(items) = question.body, (1...6).contains(items.count) else { return }
        let made = QZChoiceBambooMultiModel(question: question, items: items, phase: phase, context: context, scope: scope)
        made.send = onEvent
        model = made
    }

    /// 那句话有几行就让几行，手一碰话收起来，也就回到原位。
    private func follow() {
        guard let layout = model?.bench?.layout, let first = layout.slats.first, let last = layout.slats.last else { return }
        let cap = QZChoiceBambooLayout.cap
        let goal = QZChoiceBambooMultiYield.target(top: first.top - cap, bottom: last.top + last.extent + cap, message: message, context: context)
        guard goal != yielded else { return }
        if context.reduced { yielded = goal } else { withAnimation(.timingCurve(0.2, 0.8, 0.4, 1, duration: QZShellYield.seconds)) { yielded = goal } }
    }
}

private struct QZChoiceBambooMultiBench: View {
    let model: QZChoiceBambooMultiModel, context: QZContext, yielded: QZChoiceBambooMultiYield
    @GestureState private var isPressing = false

    var body: some View {
        if let map = model.map {
            let height = max(0, context.bottom - QZShellLayout.buttonHeight - map.origin), pivot = model.restTop - map.origin
            ZStack(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    TimelineView(.animation(minimumInterval: model.isQuiet ? 0.1 : 1.0 / 60, paused: model.isStill)) { timeline in
                        QZChoiceBambooMultiScene(model: model, context: context)
                            .onChange(of: timeline.date) { _, now in model.tick(now) }
                    }
                    .allowsHitTesting(false)
                    voices(map)
                }
                .frame(width: map.width, height: map.height, alignment: .topLeading)
                .scaleEffect(yielded.scale, anchor: UnitPoint(x: 0.5, y: pivot / max(1, map.height)))
                .offset(y: map.origin + yielded.y)
                .allowsHitTesting(false)
                // 收手的一层不跟着让：按现在让到哪换算
                Color.clear
                    .frame(width: map.width, height: height)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .local)
                            .updating($isPressing) { _, state, _ in state = true }
                            .onChanged { value in
                                if !model.isPressing { model.down(x: Double(value.startLocation.x), y: inside(value.startLocation.y, map)) }
                                let at = value.steady
                                model.move(x: Double(at.x), dy: Double(at.y - value.startLocation.y))
                            }
                            .onEnded { _ in model.up(cancelled: false) }
                    )
                    .offset(y: map.origin)
                    .allowsHitTesting(!model.isUnsent)
                    .accessibilityHidden(true)
                    // 手势被系统收走时没有 onEnded：当作没碰
                    .onChange(of: isPressing) { _, on in if !on { model.letGo() } }
            }
        }
    }

    private func inside(_ y: CGFloat, _ map: QZChoiceBambooMap) -> Double { yielded.inside(Double(y) + map.origin, top: model.restTop) }

    /// 每一句一个元素，念它的字、选没选；双击抽出来，再双击推回去。
    private func voices(_ map: QZChoiceBambooMap) -> some View {
        ForEach(model.voices) { voice in
            Color.clear
                .frame(width: context.width - 24, height: max(44, voice.height))
                .accessibilityElement()
                .accessibilityLabel(voice.label)
                .accessibilityValue(voice.value)
                .accessibilityAddTraits(voice.isSelected ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { model.toggle(voice.index) }
                .accessibilitySortPriority(Double(model.voices.count - voice.index))
                .offset(x: 12, y: voice.top - map.origin)
        }
    }
}

/// 只有这一层每一帧重画。
private struct QZChoiceBambooMultiScene: View {
    let model: QZChoiceBambooMultiModel, context: QZContext

    var body: some View {
        if let bench = model.bench {
            let skin = Skin.of(bench.art.look, context.palette)
            QZChoiceBambooSheet(art: bench.art, skin: skin, values: bench.stack.values(bench.layout, map: bench.art.map, light: skin.isLight))
        }
    }
}

/// 把手势、时间和外壳的状态接到 `QZChoiceBambooMulti` 上。对错只从 `phase` 来，这里不判。
@MainActor @Observable
final class QZChoiceBambooMultiModel {
    struct Bench { var stack: QZChoiceBambooMulti; let layout: QZChoiceBambooLayout, art: QZChoiceBambooArt }

    private(set) var bench: Bench?
    private(set) var map: QZChoiceBambooMap?
    private(set) var voices: [QZChoiceBambooVoiceItem] = []
    /// 按钮上的字，空就是没有。
    private(set) var button = ""
    private(set) var isUnsent = false
    private(set) var isQuiet = false
    private(set) var isStill = false
    /// 摊开时整叠的上沿，让位绕着它缩。
    private(set) var restTop = 0.0

    @ObservationIgnored var send: (QZEvent) -> Void = { _ in }
    @ObservationIgnored let question: QZQuestion
    @ObservationIgnored private(set) var isPressing = false
    @ObservationIgnored private let items: [QZItem]
    @ObservationIgnored private let scope: String
    @ObservationIgnored private var phase: QZSession.Phase
    @ObservationIgnored private var refusals: Int
    @ObservationIgnored private var made: QZChoiceBambooModel.Key?
    @ObservationIgnored private var waiting: QZContext?
    @ObservationIgnored private var last: Date?
    @ObservationIgnored private var askedAt: Double?
    @ObservationIgnored private var isDragging = false
    @ObservationIgnored private var pressedY = 0.0
    @ObservationIgnored private var toldSettled = false
    /// 绷着的是杀掉重进找回来的那几根，还没有回执。
    @ObservationIgnored private var isPutBack = false

    init(question: QZQuestion, items: [QZItem], phase: QZSession.Phase, context: QZContext, scope: String) {
        self.question = question; self.items = items; self.phase = phase; self.scope = scope; refusals = context.refusals
    }

    // MARK: 摆

    private var isBusy: Bool {
        guard let stack = bench?.stack, !isPutBack else { return false }
        return stack.isTouching || stack.stage != .open
    }

    /// 题面量好高度、换了屏幕宽、换了主题：重新摆一叠，抽着的还抽着。手里正拖着、等着结果的时候先不换。
    func prepare(_ context: QZContext) async {
        let texts = items.map(\.text), key = QZChoiceBambooModel.Key(context, hintLines: 0)
        guard key != made else { waiting = nil; return }
        if isBusy { waiting = context; return }
        waiting = nil
        let layout = QZChoiceBambooFace.layout(texts, context, hintLines: 0, isMulti: true)
        let map = QZChoiceBambooMap(layout: layout, context: context, left: QZChoiceBambooMulti.left, density: QZChoiceBambooArt.density)
        guard let art = await QZChoiceBambooArt.load(map, context.look), !Task.isCancelled else { return }
        if isBusy { waiting = context; return }
        let old = bench?.stack
        let on = old?.picks ?? question.multiStart(sent: context.lastPicks, draft: QZChoiceDraft.picks(question, scope: scope))
        var stack = QZChoiceBambooMulti(layout: layout, look: context.look, reduced: context.reduced, on: on)
        if isPutBack || (old == nil && !context.lastPicks.isEmpty && phase.waitsForPick) {
            // 杀掉重进：交过的那几根直接绷着等，回执来了就在它们身上演
            isPutBack = true
            stack.putBack()
            if phase == .unsent { stack.setUnsent(true) }
        } else if let old {
            stack.carry(old)
        }
        bench = Bench(stack: stack, layout: layout, art: art)
        self.map = map
        restTop = (layout.slats.first?.top ?? 0) - QZChoiceBambooLayout.cap
        made = key; last = nil; askedAt = nil; isStill = false
        refresh()
        // 打开时已经做完了：没有收尾可演
        if phase.isOver, !toldSettled { toldSettled = true; send(.settled) }
    }

    // MARK: 外壳

    func update(_ next: QZSession.Phase) {
        let was = phase
        phase = next
        if QZChoiceAgain.clears(from: was, to: next) { startOver() }
        if next != .unsent, next != .sending { isPutBack = false }
        switch next {
        case let .right(verdict), let .wrong(verdict), let .ended(verdict):
            askedAt = nil
            bench?.stack.receive(verdict)
        case .unsent: bench?.stack.setUnsent(true)
        case .sending: bench?.stack.setUnsent(false)
        case .playing:
            // 服务器明确没收：放开，还能改
            if was == .sending || was == .unsent { release() }
        case .entering: break
        }
        isQuiet = false
        drain()
        refresh()
    }

    /// 「重新来过」：从开场再来。
    private func startOver() {
        guard let old = bench else { return }
        bench = Bench(stack: QZChoiceBambooMulti(layout: old.layout, look: old.art.look, reduced: old.stack.isReduced), layout: old.layout, art: old.art)
        isPressing = false; isPutBack = false; toldSettled = false; askedAt = nil; last = nil; isStill = false; isQuiet = false
    }

    /// 交上来没收（冷却没完之类）。
    func refused(_ count: Int) {
        guard count != refusals else { return }
        refusals = count
        release()
        refresh()
    }
    private func release() { isPutBack = false; askedAt = nil; bench?.stack.release() }

    // MARK: 手

    private var canTouch: Bool { phase.canTouch && (bench?.stack.canTouch ?? false) }
    /// 答错以后玩家又动手了。
    private func announceTouch() { if case .wrong = phase { send(.touched) } }

    func down(x: Double, y: Double) {
        isPressing = true; pressedY = y
        guard canTouch else { return }
        announceTouch()
        isQuiet = false
        bench?.stack.down(x: x, y: y)
        drain(); refresh()
    }
    /// `dy`：比按下时低多少。按下以后话会收起、竹简会挪回去，所以不看绝对的高度。
    func move(x: Double, dy: Double) {
        bench?.stack.move(x: x, y: pressedY + dy)
        let on = bench?.stack.isDragging ?? false
        if on != isDragging { isDragging = on; send(.dragging(on)) }
    }
    func up(cancelled: Bool) {
        isPressing = false
        bench?.stack.up(cancelled: cancelled)
        if isDragging { isDragging = false; send(.dragging(false)) }
        drain(); refresh()
    }
    func letGo() { if isPressing { up(cancelled: true) } }

    /// 旁白：点一下抽出来，再点一下推回去。
    func toggle(_ index: Int) {
        guard canTouch else { return }
        announceTouch()
        isQuiet = false
        bench?.stack.toggle(index)
        drain(); refresh()
    }
    func submit() {
        guard canTouch else { return }
        announceTouch()
        isQuiet = false
        bench?.stack.submit()
        drain(); refresh()
    }

    // MARK: 每一帧

    func tick(_ now: Date) {
        guard var next = bench else { return }
        let dt = last.map { min(0.12, max(0.001, now.timeIntervalSince($0))) } ?? 1.0 / 60
        last = now
        let isMoving = next.stack.step(dt)
        bench = next
        drain()
        // 交上去了外壳却没接：别一直等下去
        if let askedAt, phase.canTouch, next.stack.time - askedAt > 0.6 { release() }
        // 城市的灯一直在微微地闪；没送到时停着
        let quiet = isUnsent || (!isMoving && (next.art.look != .cyber || next.stack.isReduced))
        if quiet != isQuiet { isQuiet = quiet }
        let still = next.stack.isStopped
        if still != isStill { isStill = still }
        refresh()
        if let context = waiting, !isBusy { waiting = nil; Task { await self.prepare(context) } }
    }

    private func drain() {
        guard let cues = bench?.stack.takeCues(), !cues.isEmpty, let time = bench?.stack.time else { return }
        for cue in cues {
            switch cue {
            case .touch: send(.feel(.tick))
            case .snap: send(.feel(.snap))
            case .changed: QZChoiceDraft.set((bench?.stack.picks ?? []).map { items[$0].id }, question, scope: scope)
            case let .submit(list):
                askedAt = time
                send(.submit(.picks(list.map { items[$0].id })))
            case .crushed: send(.feel(.wrong))
            case .won:
                QZChoiceDraft.set([], question, scope: scope)
                send(.feel(.right))
            case .settled:
                if !toldSettled { toldSettled = true; send(.settled) }
            }
        }
    }

    /// 外层看的几样只在变了的时候写，不然每一帧都要重来。
    private func refresh() {
        guard let bench else { return }
        let stack = bench.stack, unsent = stack.isUnsent, text = phase.canTouch ? stack.button : ""
        if unsent != isUnsent { isUnsent = unsent }
        if text != button { button = text }
        let isDone = stack.stage == .win || stack.stage == .done, isWaiting = stack.stage == .hold
        let next = items.indices.map { i -> QZChoiceBambooVoiceItem in
            let slat = bench.layout.slats[i], on = stack.slats[i].isOn
            return QZChoiceBambooVoiceItem(id: items[i].id, index: i, label: items[i].text, value: QZChoiceMultiVoice.state(isOn: on, isWaiting: isWaiting, isUnsent: unsent, isDone: isDone),
                                           canChoose: stack.canTouch, isSelected: on, top: slat.top, height: slat.extent)
        }
        if next != voices { voices = next }
    }
}

/// 做完以后留在故事里的那一张，静态：没选的压扁了，选的几根撑着。
struct QZChoiceBambooMultiKeepsake: View {
    private struct Need: Equatable { let map: QZChoiceBambooMap, look: Look }
    struct Finished { let stack: QZChoiceBambooMulti, layout: QZChoiceBambooLayout, map: QZChoiceBambooMap }
    private let context: QZContext, done: Finished?, spoken: String
    @State private var art: QZChoiceBambooArt?

    init(question: QZQuestion, answer: QZPayload, context: QZContext) {
        self.context = context
        done = Self.finished(question, answer, context)
        spoken = question.chosen(answer) ?? ""
    }

    static func finished(_ question: QZQuestion, _ answer: QZPayload, _ context: QZContext) -> Finished? {
        guard case let .choice(items) = question.body, (1...6).contains(items.count), case let .picks(ids) = answer else { return nil }
        let on = items.indices.filter { ids.contains(items[$0].id) }
        guard !on.isEmpty else { return nil }
        let layout = QZChoiceBambooFace.layout(items.map(\.text), context, hintLines: 0, isMulti: true)
        return Finished(stack: .finished(on, layout: layout, look: context.look), layout: layout, map: QZChoiceBambooMap(layout: layout, context: context, left: QZChoiceBambooMulti.left, density: QZChoiceBambooArt.density))
    }

    var body: some View {
        if let done {
            let margin = QZChoiceBambooCrop.margin(context.look), top = done.stack.top - margin - done.map.origin
            ZStack(alignment: .topLeading) {
                Color.clear
                if let art = art ?? QZChoiceBambooArt.cached(done.map, context.look) {
                    QZChoiceBambooSheet(art: art, skin: context.skin, values: done.stack.values(done.layout, map: done.map, light: context.skin.isLight))
                        .offset(y: -top)
                }
            }
            .frame(width: context.width, height: done.stack.bottom - done.stack.top + margin * 2, alignment: .topLeading)
            .clipped()
            .task(id: Need(map: done.map, look: context.look)) { art = await QZChoiceBambooArt.load(done.map, context.look) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityAddTraits(.isImage)
        } else {
            Color.clear.frame(height: 1)
        }
    }
}
