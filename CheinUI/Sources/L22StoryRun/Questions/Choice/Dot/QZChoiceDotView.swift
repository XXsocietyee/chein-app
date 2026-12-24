import Observation
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 外壳才知道的三样，题的统一签名里没有，所以走环境：正在读的那几行字、句尾在哪、提示写了什么。
/// 都不给也能玩：句号从屏幕中间偏下开始胀，没有字往圆里掉，提示由外壳自己写。
public struct QZChoiceDotStory: Equatable {
    public var glyphs: [QZGlyph], end: CGPoint?, hint: String
    public init(glyphs: [QZGlyph] = [], end: CGPoint? = nil, hint: String = "") { self.glyphs = glyphs; self.end = end; self.hint = hint }
}
private struct QZChoiceDotStoryKey: EnvironmentKey { static let defaultValue = QZChoiceDotStory() }
public extension EnvironmentValues {
    var qzChoiceDotStory: QZChoiceDotStory {
        get { self[QZChoiceDotStoryKey.self] }
        set { self[QZChoiceDotStoryKey.self] = newValue }
    }
}

/// 圆形句号：把一个圆拨到最底下、松手，就是选它。整屏只有两种颜色，题目也由这里画。
/// 坐标从屏幕左上角算，和 `QZContext` 的 top、bottom 一致。
public struct QZChoiceDotView: View {
    public static let petCue: QZPetCue = QZChoiceDotPet.cue

    private let question: QZQuestion, phase: QZSession.Phase, given: QZContext, onEvent: (QZEvent) -> Void
    @Environment(\.feelIsDice) private var isDice
    /// 外壳给的，加上这一局开没开掷骰。
    private var context: QZContext { var c = given; c.isDice = c.isDice || isDice; return c }
    @State private var model = QZChoiceDotModel()
    @GestureState private var pressing = false
    @Environment(\.qzChoiceDotStory) private var story
    @Environment(\.qzQuestionReady) private var ready
    @Environment(\.qzStoryScope) private var scope
    @Environment(\.feelIsDice) private var isDice

    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {
        self.question = question; self.phase = phase; given = context; self.onEvent = onEvent
    }

    /// 答错时宠物站哪。
    public static func petSpot(question: QZQuestion, context: QZContext) -> QZPetSpot { QZChoiceDotPet.spot }
    /// 收尾时成品的上沿：外壳从这里接过去，不跳。
    static func keepsakeTop(question: QZQuestion, context: QZContext) -> Double? {
        QZChoiceDotModel.layout(question, context)?.keepsakeTop
    }
    /// 做题时整屏的底色和字色。外壳的「提示」、故事页的返回要跟着换，不然看不见。
    public static func page(_ context: QZContext) -> QZChoiceDotPage { .of(context.skin, 0) }

    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                TimelineView(.animation(minimumInterval: model.isQuiet ? 0.1 : nil, paused: model.isSettled)) { timeline in
                    QZChoiceDotLive(model: model, context: context, enter: enter(geo.size), size: geo.size)
                        .onChange(of: timeline.date) { _, now in send(model.tick(now)) }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                if model.isOpen { hand(geo.size) }
                voices
                if !model.button.isEmpty { go }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .onAppear {
            model.edge = isDice ? QZChoiceDotLayout.safeEdge : 0
            send(model.open(question, phase, context, scope: scope)); model.say(story.hint)
            if model.isOpen { ready?() }
        }
        .task(id: context.look) { await model.wear(context.look) }
        .onChange(of: question) { old, new in
            // 换了一道题：从头来，坏掉的不带过去
            guard QZChoiceAgain.isAnother(old, new) else { return }
            model.reset(); send(model.open(new, phase, context, scope: scope)); model.say(story.hint)
            if model.isOpen { ready?() }
        }
        .onChange(of: phase) { sync() }
        .onChange(of: context) { model.fit(question, context); sync() }
        .onChange(of: story.hint) { _, text in model.say(text) }
        .onChange(of: pressing) { _, on in
            // 手势被系统收走时没有 onEnded：当作没拨
            if !on, model.isTouching { send(model.up(cancelled: true)) }
        }
        .onDisappear { if model.isTouching { send(model.up(cancelled: true)) } }
    }

    /// 多选：交。按钮的下沿比题能画到的地方高 4。
    private var go: some View {
        let page = QZChoiceDotView.page(context)
        return QZChoiceGo(text: model.button, look: context.look, ground: page.ink, ink: page.ground, width: context.width) { send(model.submit(phase)) }
            .offset(x: QZShellLayout.side, y: context.bottom - 4 - QZShellLayout.buttonHeight)
    }

    private func enter(_ size: CGSize) -> QZChoiceDotEnter {
        QZChoiceDotEnter(glyphs: story.glyphs, end: story.end.map { QZPoint(Double($0.x), Double($0.y)) }, width: Double(size.width), height: Double(size.height))
    }
    private func sync() { send(model.sync(phase, context.refusals)) }
    private func send(_ events: [QZEvent]) { for event in events { onEvent(event) } }

    /// 只收圆那一块的手，上面的返回、提示不挡。
    private func hand(_ size: CGSize) -> some View {
        let top = model.handTop
        return Color.clear
            .frame(width: size.width, height: max(0, size.height - CGFloat(top)))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .updating($pressing) { _, state, _ in state = true }
                    .onChanged { value in
                        if !model.isTouching { send(model.down(value.startLocation, top, phase)) }
                        send(model.move(value.steady, top))
                    }
                    .onEnded { _ in send(model.up(cancelled: false)) }
            )
            .offset(y: top)
            .allowsHitTesting(phase.canTouch)
            .accessibilityHidden(true)
    }

    private func traits(_ voice: QZChoiceDotVoice) -> AccessibilityTraits {
        if voice.option == nil { return .isHeader }
        return voice.isSelected ? [.isButton, .isSelected] : .isButton
    }

    private var voices: some View {
        ForEach(model.voices) { voice in
            Color.clear
                .frame(width: voice.rect.width, height: voice.rect.height)
                .accessibilityElement()
                .accessibilityLabel(voice.label)
                .accessibilityValue(voice.value)
                .accessibilityAddTraits(traits(voice))
                .accessibilityAction { if let i = voice.option, voice.canChoose { send(model.choose(i, phase)) } }
                .accessibilitySortPriority(voice.priority)
                .offset(x: voice.rect.x, y: voice.rect.y)
                .allowsHitTesting(false)
        }
    }
}

/// 只有这一层每一帧重画。
private struct QZChoiceDotLive: View {
    let model: QZChoiceDotModel, context: QZContext, enter: QZChoiceDotEnter, size: CGSize
    var body: some View {
        if let desk = model.desk {
            Canvas { canvas, _ in
                QZChoiceDotPainter(desk: desk, skin: context.skin, enter: enter, width: Double(size.width), height: Double(size.height), wear: model.wearImage).draw(canvas)
            }
        }
    }
}

@MainActor @Observable
final class QZChoiceDotModel {
    private(set) var desk: QZChoiceDotDesk?
    private(set) var isOpen = false
    private(set) var voices: [QZChoiceDotVoice] = []
    private(set) var isQuiet = false
    private(set) var isSettled = false
    private(set) var handTop = 0.0
    /// 多选：按钮上的字，空就是没有。
    private(set) var button = ""
    private(set) var wearImage: Image?
    @ObservationIgnored private(set) var isTouching = false
    /// 停稳以后圆离屏边至少多远；没开掷骰的主题是 0，照旧。
    @ObservationIgnored var edge = 0.0
    @ObservationIgnored private var options: [QZItem] = []
    @ObservationIgnored private var draft: (question: QZQuestion, scope: String)?
    /// 上一次记到本机的是哪几颗。
    @ObservationIgnored private var noted: [Int]?
    @ObservationIgnored private var phase: QZSession.Phase = .entering
    @ObservationIgnored private var last: Date?
    @ObservationIgnored private var waiting: (question: QZQuestion, context: QZContext)?

    nonisolated static func layout(_ question: QZQuestion, _ context: QZContext, edge: Double = 0) -> QZChoiceDotLayout? {
        guard case let .choice(items) = question.body, !items.isEmpty else { return nil }
        return QZChoiceDotLayout(title: question.title, options: items.map(\.text), context: context, isMulti: question.isMulti, edge: edge, measure: QZChoiceDotFont.measure(context.look))
    }

    func reset() { desk = nil; isOpen = false; isTouching = false; last = nil; waiting = nil; options = []; voices = []; button = ""; draft = nil; noted = nil }

    func open(_ question: QZQuestion, _ phase: QZSession.Phase, _ context: QZContext, scope: String) -> [QZEvent] {
        guard desk == nil, case let .choice(items) = question.body, let layout = Self.layout(question, context, edge: edge) else { return [] }
        options = items; self.phase = phase
        var done: Int?
        if phase.isOver {
            // 重进时已经做完了，没有收尾可演
            if case let .pick(index, _)? = question.confirmed, items.indices.contains(index) { done = index } else { return [.settled] }
        }
        if question.isMulti {
            let on = question.multiStart(sent: context.lastPicks, draft: QZChoiceDraft.picks(question, scope: scope))
            var made = QZChoiceDotDesk(options: items, many: on, layout: layout, context: context)
            // 杀掉重进：交过没送到的那几颗直接绷着等
            let events = context.lastPicks.isEmpty ? made.sync(phase: phase, refusals: context.refusals) : made.putBack(phase: phase, refusals: context.refusals)
            draft = (question, scope); desk = made; isOpen = true
            refresh()
            return events
        }
        var made = QZChoiceDotDesk(options: items, confirmed: done, layout: layout, context: context)
        // 杀掉重进：上次选的那一个先胀回去，回执来了就在它身上演
        var events: [QZEvent]
        if done == nil, let last = context.lastPick {
            events = made.pickUp(last, phase: phase, refusals: context.refusals)
        } else {
            events = made.sync(phase: phase, refusals: context.refusals)
        }
        if done != nil { events.append(.settled) }
        desk = made; isOpen = true
        refresh()
        return events
    }

    func wear(_ look: Look) async {
        guard look == .survival, wearImage == nil else { return }
        wearImage = await QZChoiceDotWearArt.load()
    }

    /// 换了屏幕宽、题面高度、主题：等手里没东西了再重排。只换颜色、没收的次数就不排。
    func fit(_ question: QZQuestion, _ context: QZContext) {
        guard let old = desk?.context else { return }
        let same = old.look == context.look && old.reduced == context.reduced && old.width == context.width && old.top == context.top && old.bottom == context.bottom
        if same { waiting = nil; desk?.recolor(context); return }
        waiting = (question, context)
        refit()
    }
    private func refit() {
        guard let next = waiting, var now = desk, now.isCalm else { return }
        waiting = nil
        guard let layout = Self.layout(next.question, next.context, edge: edge) else { return }
        now.refit(layout, context: next.context)
        desk = now
        refresh()
    }

    // MARK: 动静

    func tick(_ now: Date) -> [QZEvent] {
        let dt = last.map { min(0.12, max(0, now.timeIntervalSince($0))) } ?? 0
        last = now
        refit()
        return change { $0.tick(dt) }
    }
    func down(_ at: CGPoint, _ top: Double, _ phase: QZSession.Phase) -> [QZEvent] {
        isTouching = true
        return change { $0.down(x: Double(at.x), y: Double(at.y) + top, phase: phase) }
    }
    func move(_ at: CGPoint, _ top: Double) -> [QZEvent] { change { $0.move(x: Double(at.x), y: Double(at.y) + top) } }
    func up(cancelled: Bool) -> [QZEvent] { isTouching = false; return change { $0.up(cancelled: cancelled) } }
    func submit(_ phase: QZSession.Phase) -> [QZEvent] { change { $0.submit(phase: phase) } }
    func choose(_ i: Int, _ phase: QZSession.Phase) -> [QZEvent] { change { $0.choose(i, phase: phase) } }
    func sync(_ phase: QZSession.Phase, _ refusals: Int) -> [QZEvent] {
        self.phase = phase
        return change { $0.sync(phase: phase, refusals: refusals) }
    }
    func say(_ text: String) { desk?.say(text) }

    private func change(_ work: (inout QZChoiceDotDesk) -> [QZEvent]) -> [QZEvent] {
        guard var next = desk else { return [] }
        let events = work(&next)
        desk = next
        refresh()
        return events
    }

    /// 外层看的几样只在变了的时候写，不然整个画面每一帧都要重来。
    private func refresh() {
        guard let desk else { return }
        if isQuiet != desk.isQuiet { isQuiet = desk.isQuiet }
        let over = desk.isStopped
        if isSettled != over { isSettled = over }
        let top = max(0, desk.ring.ring.headBottom - 20)
        if handTop != top, !isTouching { handTop = top }
        let text = desk.button(phase)
        if button != text { button = text }
        if let draft {
            let picks = phase.isOver ? [] : desk.picks
            if picks != noted { noted = picks; QZChoiceDraft.set(picks.map { options[$0].id }, draft.question, scope: draft.scope) }
        }
        let next = QZChoiceDotVoice.all(desk, options: options, phase: phase)
        if voices != next { voices = next }
    }
}

/// 做完以后留在故事里的那一件：答案，后面一个句号。静态。
public struct QZChoiceDotKeepsake: View {
    private let question: QZQuestion, context: QZContext, text: String?

    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {
        self.question = question; self.context = context
        text = question.chosen(answer)
    }

    public var body: some View {
        if let text, let layout = QZChoiceDotModel.layout(question, context) {
            let seal = layout.seal(text: text), skin = context.skin, top = layout.keepsakeTop
            Canvas { canvas, _ in
                var c = canvas
                c.translateBy(x: 0, y: -top)
                QZChoiceDotInk(look: skin.look, width: context.width).seal(c, seal, skin, 1)
            }
            .frame(width: context.width, height: QZChoiceDotLayout.keepsakeHeight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isImage)
        }
    }
}
