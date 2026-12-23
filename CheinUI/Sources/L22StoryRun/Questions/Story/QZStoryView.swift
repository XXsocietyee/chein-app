import Observation
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

private struct QZStoryHintKey: EnvironmentKey { static let defaultValue = "" }
private struct QZStoryScopeKey: EnvironmentKey { static let defaultValue = "" }
public extension EnvironmentValues {
    /// 字迹存在本机时归到哪个范围（哪一局）。调用方在外面放进来；空的就只按题的编号存。
    var qzStoryScope: String {
        get { self[QZStoryScopeKey.self] }
        set { self[QZStoryScopeKey.self] = newValue }
    }
    /// 剧情选择的提示要插在正文和选项之间，不能盖在字上。外壳拿到提示就放进来；空的就没有。
    var qzStoryHint: String {
        get { self[QZStoryHintKey.self] }
        set { self[QZStoryHintKey.self] = newValue }
    }
}

/// 剧情选择：每句话已经起了头，手指顺着这句往右写，印刷体一路变成自己的字，写到最后一个字就定了。
/// 没有对错，没有确定按钮；下一段由服务器给，从写完的句尾长出来。
public struct QZStoryView: View {
    public static let petCue: QZPetCue = QZStoryPet.cue

    private let question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: (QZEvent) -> Void
    @State private var model = QZStoryModel()
    @GestureState private var pressing = false
    @Environment(\.qzStoryHint) private var hint
    @Environment(\.qzStoryScope) private var scope
    @Environment(\.qzQuestionReady) private var ready

    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {
        self.question = question; self.phase = phase; self.context = context; self.onEvent = onEvent
    }

    /// 这种题没有答错，宠物只在写完以后走来坐下（`QZStoryPet.floor` 找地方），做题时不出来。
    public nonisolated static func petSpot(_ question: QZQuestion, _ context: QZContext, height: Double) -> QZPetSpot { QZPetSpot() }

    /// 写完以后那几句的上沿：外壳从这里接过成品，不跳。
    @MainActor static func keepsakeTop(question: QZQuestion, context: QZContext, scope: String = "") -> Double? {
        guard case .story = question.body, let r = QZStoryMemory.record(question.id, scope: scope), r.isDone, let top = r.top else { return nil }
        return top - QZStoryKeep.margin
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            if model.isReady {
                TimelineView(.animation(minimumInterval: model.isQuiet ? 0.1 : nil, paused: model.isSettled)) { timeline in
                    QZStoryLive(model: model, skin: context.skin, bottom: context.bottom)
                        .onChange(of: timeline.date) { _, now in send(model.tick(now)) }
                }
                .allowsHitTesting(false)
                hand
                voices
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task(id: QZStoryModel.Key(context, scope)) { await model.prepare(question, context, scope) }
        .onChange(of: model.isReady) { sync(); model.say(hint); if model.isReady { ready?() } }
        .onChange(of: phase) { sync() }
        .onChange(of: question.body) { sync() }
        .onChange(of: context.refusals) { sync() }
        .onChange(of: hint) { _, text in model.say(text) }
        .onChange(of: model.spoken) { _, text in
            if !text.isEmpty { AccessibilityNotification.Announcement(text).post() }
        }
        .onChange(of: pressing) { _, on in
            // 手势被系统收走时没有 onEnded：当作松手，写到一半的留着
            if !on, model.isTouching { send(model.up()) }
        }
        .onDisappear { if model.isTouching { send(model.up()) } }
    }

    private func sync() { send(model.sync(phase: phase, question: question, refusals: context.refusals, hint: hint)) }
    private func send(_ events: [QZEvent]) { for event in events { onEvent(event) } }

    // MARK: 手

    private var hand: some View {
        let top = max(0, context.top - 20)
        return Color.clear
            .frame(width: context.width, height: max(0, context.bottom + 20 - top))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .updating($pressing) { _, state, _ in state = true }
                    .onChanged { value in
                        if !model.isTouching { send(model.down(x: value.startLocation.x, y: value.startLocation.y + top, phase: phase)) }
                        send(model.move(x: value.location.x, y: value.location.y + top))
                    }
                    .onEnded { _ in if model.isTouching { send(model.up()) } }
            )
            .offset(y: top)
            .allowsHitTesting(QZStoryDesk.canTouch(phase))
            .accessibilityHidden(true)
    }

    // MARK: 旁白

    /// 正文、写过的、每一句各是一个元素。点两下一句，就替他写完并交上去。
    private var voices: some View {
        ForEach(Array(model.voices.enumerated()), id: \.element.id) { index, voice in
            Color.clear
                .frame(width: voice.frame.width, height: voice.frame.height)
                .contentShape(Rectangle())
                .accessibilityElement()
                .accessibilityLabel(voice.label)
                .accessibilityValue(voice.value)
                .accessibilityAddTraits(voice.isButton ? .isButton : .isStaticText)
                .accessibilityAction { if voice.isButton, let i = voice.option { send(model.write(i, phase: phase)) } }
                .accessibilitySortPriority(Double(model.voices.count - index))
                .offset(x: voice.frame.x, y: voice.frame.y)
        }
        .allowsHitTesting(false)
    }
}

/// 只有这一层每一帧重画。
private struct QZStoryLive: View {
    let model: QZStoryModel, skin: Skin, bottom: Double

    var body: some View {
        if let desk = model.desk, let art = model.art {
            let scene = desk.scene, map = art.map
            // 水纹会荡到字外面，星尘画整页；别的只画有字的那一截
            let whole = skin.look == .stardust
            let from = whole ? 0 : max(0, map.top - scene.scroll), to = whole ? bottom + 40 : min(bottom + 40, map.top + Double(map.rows * 2) - scene.scroll)
            ZStack(alignment: .topLeading) {
                // 没送到：褪色、淡下去，写好的还在
                QZStoryPaper(scene: scene, art: art, skin: skin, from: from, to: max(from + 1, to))
                    .saturation(desk.isUnsent ? 0 : 1)
                    .opacity(desk.isUnsent ? 0.55 : 1)
                    .animation(desk.reduced ? nil : .easeOut(duration: 0.25), value: desk.isUnsent)
                if !desk.sparks.isEmpty { QZStorySparks(sparks: desk.sparks, scroll: scene.scroll, skin: skin) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// 写到哪了，存在本机。成品的接口只给题面和最后一句，前几句从这里来。
@MainActor
enum QZStoryMemory {
    private static let key = "qz.story.records", limit = 60
    private struct Entry: Codable { var id: String, record: QZStoryRecord }
    private static var entries: [Entry] = {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([Entry].self, from: data)) ?? []
    }()
    /// 刚写完的那一页，成品直接拿来用。
    private static var fresh: (id: String, keep: QZStoryKeep, art: QZStoryArt)?

    static func record(_ id: String, scope: String = "") -> QZStoryRecord? {
        let name = QZStoryRecord.key(id, scope: scope)
        return entries.last { $0.id == name }?.record
    }
    static func save(_ record: QZStoryRecord, _ question: String) {
        let id = QZStoryRecord.key(question, scope: record.scope)
        guard entries.last(where: { $0.id == id })?.record != record else { return }
        entries.removeAll { $0.id == id }
        entries.append(Entry(id: id, record: record))
        if entries.count > limit { entries.removeFirst(entries.count - limit) }
        if let data = try? JSONEncoder().encode(entries) { UserDefaults.standard.set(data, forKey: key) }
    }
    static func finish(_ desk: QZStoryDesk, _ question: String, width: Double) {
        let id = QZStoryRecord.key(question, scope: desk.record.scope)
        let keep = QZStoryKeep(final: desk)
        guard let art = QZStoryArt.make(keep.scene.runs, look: desk.look, width: width) else { return }
        fresh = (id: id, keep: keep, art: art)
    }
    static func finished(_ id: String, _ look: Look, width: Double, scope: String = "") -> (keep: QZStoryKeep, art: QZStoryArt)? {
        guard let fresh, fresh.id == QZStoryRecord.key(id, scope: scope), fresh.art.page.look == look, fresh.art.page.width == width else { return nil }
        return (keep: fresh.keep, art: fresh.art)
    }
}

@MainActor @Observable
final class QZStoryModel {
    /// 换了这些才要重新排版。没收的次数、配色不算。
    struct Key: Equatable {
        let look: Look, reduced: Bool, width: Double, top: Double, bottom: Double, scope: String
        init(_ c: QZContext, _ scope: String) { self.scope = scope; look = c.look; reduced = c.reduced; width = c.width; top = c.top; bottom = c.bottom }
    }

    private(set) var desk: QZStoryDesk?
    private(set) var art: QZStoryArt?
    private(set) var voices: [QZStoryDesk.Voice] = []
    private(set) var spoken = ""
    private(set) var isReady = false
    private(set) var isQuiet = false
    private(set) var isSettled = false
    @ObservationIgnored private(set) var isTouching = false
    @ObservationIgnored private var id = ""
    @ObservationIgnored private var width = 390.0
    @ObservationIgnored private var hint = ""
    @ObservationIgnored private var last: Date?
    /// 版面变了，但手还按着、写到一半或正在等回执：等静下来再换。
    @ObservationIgnored private var waiting: (question: QZQuestion, context: QZContext, scope: String)?

    func prepare(_ question: QZQuestion, _ context: QZContext, _ scope: String) async {
        guard ready(question, context, scope) else { return }
        guard let first = make(question, context, scope) else { return }
        let runs = first.scene.runs, look = context.look, wide = context.width
        let made = await Task.detached(priority: .userInitiated) { QZStoryArt.make(runs, look: look, width: wide) }.value
        // 后台画的那一会儿里可能又写了字、翻了页：照现在的来
        guard !Task.isCancelled, let made, ready(question, context, scope), let next = make(question, context, scope) else { return }
        id = question.id; width = wide; art = made; desk = next; last = nil
        repaint(next)
        if !hint.isEmpty { say(hint) }
        refresh()
        isReady = true
    }
    private func ready(_ question: QZQuestion, _ context: QZContext, _ scope: String) -> Bool {
        if let desk, desk.isSettled { return false }
        if isTouching || !(desk?.isCalm ?? true) { waiting = (question, context, scope); return false }
        waiting = nil
        return true
    }
    private func make(_ question: QZQuestion, _ context: QZContext, _ scope: String) -> QZStoryDesk? {
        var q = question
        if let desk { q.body = .story(desk.board.scene) }
        return QZStoryDesk(question: q, record: desk?.record ?? QZStoryMemory.record(question.id, scope: scope), scope: scope, context: context, measure: QZStoryFace.measure(context.look))
    }

    // MARK: 动静

    func tick(_ now: Date) -> [QZEvent] {
        let dt = last.map { min(0.05, max(0, now.timeIntervalSince($0))) } ?? 0
        last = now
        return change { $0.tick(dt) }
    }
    func down(x: Double, y: Double, phase: QZSession.Phase) -> [QZEvent] {
        guard QZStoryDesk.canTouch(phase) else { return [] }
        isTouching = true
        return change { $0.down(x: x, y: y, phase: phase) }
    }
    func move(x: Double, y: Double) -> [QZEvent] { change { $0.move(x: x, y: y) } }
    func up() -> [QZEvent] { isTouching = false; return change { $0.up() } }
    func write(_ i: Int, phase: QZSession.Phase) -> [QZEvent] { change { $0.write(i, phase: phase) } }
    func say(_ text: String) {
        hint = text
        _ = change { $0.say(text); return [] }
    }
    func sync(phase: QZSession.Phase, question: QZQuestion, refusals: Int, hint now: String) -> [QZEvent] {
        let before = desk?.isWaiting ?? false
        let events = change { $0.sync(phase: phase, question: question, refusals: refusals) }
        if before, let desk, !desk.isWaiting { hint = now } // 上一段的提示不带到下一段；上一句换来的回应要带过去
        if before, let desk, !desk.isWaiting, let text = desk.record.said.last?.text { warm(question, desk, text) }
        return events
    }
    private func warm(_ question: QZQuestion, _ desk: QZStoryDesk, _ text: String) {
        guard case let .story(step) = question.body, step != desk.board.scene, !step.options.isEmpty else { return }
        let layout = desk.layout, scale = desk.board.sizes.scale, look = desk.look, wide = width
        Task.detached(priority: .userInitiated) { QZStoryArt.warm(step, after: text, layout: layout, scale: scale, look: look, width: wide) }
    }

    private func change(_ work: (inout QZStoryDesk) -> [QZEvent]) -> [QZEvent] {
        guard var next = desk else { return [] }
        let page = next.board.scene.id, events = work(&next)
        // 翻页那一会儿纸面不收提示，新的一段摆好了再放上去
        if next.board.scene.id != page, !hint.isEmpty { next.say(hint) }
        repaint(next)
        desk = next
        // 先存，再交：交到一半被杀掉，字迹也找得回来
        if !next.record.said.isEmpty || next.record.pending != nil { QZStoryMemory.save(next.record, id) }
        if events.contains(.settled) { QZStoryMemory.finish(next, id, width: width) }
        refresh()
        if let waiting, !isTouching, next.isCalm {
            self.waiting = nil
            Task { await prepare(waiting.question, waiting.context, waiting.scope) }
        }
        return events
    }

    /// 字换了、挪了才重画那张图。写字的时候图不变，只有那份小数据在变。
    private func repaint(_ next: QZStoryDesk) {
        let runs = next.scene.runs
        guard art?.page != QZStoryArt.Page(runs, look: next.look, width: width) else { return }
        if let made = QZStoryArt.make(runs, look: next.look, width: width) { art = made }
    }

    /// 旁白和省电的那几样只在变了的时候写，不然整个画面每一帧都要重来。
    private func refresh() {
        guard let desk else { return }
        if isQuiet != desk.isQuiet { isQuiet = desk.isQuiet }
        if isSettled != desk.isSettled { isSettled = desk.isSettled }
        if spoken != desk.spoken { spoken = desk.spoken }
        let next = desk.voices
        if voices != next { voices = next }
    }
}

/// 做完以后留在故事里的那几句，自己的字。静态。
public struct QZStoryKeepsake: View {
    private let question: QZQuestion, answer: QZPayload, context: QZContext
    @State private var made: (keep: QZStoryKeep, art: QZStoryArt)?
    @Environment(\.qzStoryScope) private var scope

    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {
        self.question = question; self.answer = answer; self.context = context
    }

    private struct Key: Equatable { var id: String, scope: String, look: Look, width: Double, top: Double, bottom: Double }

    public var body: some View {
        let done = QZStoryMemory.record(question.id, scope: scope)?.isDone == true ? QZStoryMemory.finished(question.id, context.look, width: context.width, scope: scope) : nil
        let now = done ?? made
        if let keep = now?.keep ?? plain {
            ZStack(alignment: .topLeading) {
                if let now { QZStoryPaper(scene: keep.scene, art: now.art, skin: context.skin, from: keep.top, to: keep.top + keep.height).offset(y: -keep.top) }
            }
            .frame(width: context.width, height: keep.height, alignment: .topLeading)
            .clipped()
            .task(id: Key(id: question.id, scope: scope, look: context.look, width: context.width, top: context.top, bottom: context.bottom)) {
                guard done == nil, let keep = plain else { return }
                let runs = keep.scene.runs, look = context.look, wide = context.width
                let art = await Task.detached(priority: .userInitiated) { QZStoryArt.make(runs, look: look, width: wide) }.value
                if let art, !Task.isCancelled { made = (keep: keep, art: art) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(keep.label)
            .accessibilityAddTraits(.isStaticText)
        }
    }

    private var plain: QZStoryKeep? {
        QZStoryKeep(question: question, answer: answer, record: QZStoryMemory.record(question.id, scope: scope), context: context, measure: QZStoryFace.measure(context.look))
    }
}
