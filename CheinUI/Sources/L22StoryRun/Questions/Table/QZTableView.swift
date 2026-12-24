import Observation
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

private struct QZTableResendKey: EnvironmentKey { static let defaultValue: (@MainActor @Sendable () -> Void)? = nil }
extension EnvironmentValues {
    /// 没送到时「重试」叫它：外壳重交同一份。
    var qzTableResend: (@MainActor @Sendable () -> Void)? {
        get { self[QZTableResendKey.self] }
        set { self[QZTableResendKey.self] = newValue }
    }
}

/// 带证据表的选择题：横着划掉不可能的行，点剩下的那一行，按「确认」才交。
/// 坐标从屏幕左上角算，和 `QZContext` 的 top、bottom 一致。
public struct QZTableView: View {
    public static let petCue: QZPetCue = QZTablePet.cue
    /// 答错时宠物站哪。
    public static let petSpot: QZPetSpot = QZTablePet.spot

    private let question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: (QZEvent) -> Void
    @State private var model = QZTableModel()
    @GestureState private var pressing = false
    @Environment(\.qzQuestionReady) private var ready
    @Environment(\.qzTableResend) private var resend
    @Environment(\.qzStoryScope) private var scope

    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {
        self.question = question; self.phase = phase; self.context = context; self.onEvent = onEvent
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            if let place = model.place {
                TimelineView(.animation(minimumInterval: model.isQuiet ? 0.1 : nil, paused: model.isStopped)) { timeline in
                    QZTableLive(model: model, skin: context.skin)
                        .onChange(of: timeline.date) { _, now in send(model.tick(now)) }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                hand(place)
                voices
                if model.canRestore { restore(place) }
                if let title = model.button { confirm(title) }
            }
        }
        .task(id: context.look) {
            await QZTableGrain.load(context.look)
            guard !Task.isCancelled else { return }
            model.wear(QZTableGrain.cached(context.look))
            start()
        }
        .onChange(of: question) { old, new in
            // 换了一道题：从头来
            guard old.id != new.id || old.body != new.body || old.table?.columns != new.table?.columns || old.table?.rows != new.table?.rows else { return }
            model.reset(); start()
        }
        .onChange(of: phase) { sync() }
        .onChange(of: context) { model.fit(question, context); sync() }
        .onChange(of: pressing) { _, on in
            // 手势被系统收走时没有 onEnded：当作没划
            if !on, model.isTouching { send(model.up(cancelled: true)) }
        }
        .onDisappear { if model.isTouching { send(model.up(cancelled: true)) } }
    }

    private func start() {
        send(model.open(question, phase, context, scope: scope))
        if model.place != nil { ready?() }
    }
    private func sync() { send(model.sync(phase, context.refusals)) }
    private func send(_ events: [QZEvent]) { for event in events { onEvent(event) } }

    /// 从规则到表的下沿收手，题面和底下的按钮不挡。
    private func hand(_ l: QZTableLayout) -> some View {
        let top = l.top - 8
        return Color.clear
            .frame(width: context.width, height: max(0, l.body + l.viewHeight - top))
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

    private func restore(_ l: QZTableLayout) -> some View {
        Button { send(model.act { $0.restoreAll(phase: phase) }) } label: {
            Text("全部恢复")
                .font(SkinFont.body(context.look, 13.5, weight: .medium))
                .foregroundStyle(Color(context.skin.ink))
                .lineLimit(1).minimumScaleFactor(0.6)
                .padding(.horizontal, 8)
                .frame(minWidth: 44, minHeight: 44, maxHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.storyPressSilent)  // 点了自己会震
        .frame(width: context.width - 12, alignment: .trailing)
        .offset(y: l.body + l.viewHeight + 1)
    }

    /// 和外壳的「继续」同一个样子、同一个位置。没送到时写「重试」，外壳收着点按，重交同一份。
    private func confirm(_ title: String) -> some View {
        Button { if phase == .unsent { resend?() } else { send(model.act { $0.submit(phase: phase) }) } } label: {
            Text(title)
                .font(SkinFont.body(context.look, 16, weight: .semibold))
                .foregroundStyle(Color(context.skin.ground))
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(width: context.width - QZShellLayout.side * 2, height: QZShellLayout.buttonHeight)
                .background(Color(context.skin.deep), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(phase == .unsent ? .storyPress : .storyPressSilent)  // 交的那一下自己会震
        .accessibilityLabel(phase == .unsent ? "没送到，再交一次" : title)
        .accessibilitySortPriority(-1)
        .offset(x: QZShellLayout.side, y: context.bottom - QZShellLayout.buttonHeight)
    }

    // MARK: 旁白

    /// 每条规则、每一行一个元素。滚到外面的行贴着表的上下沿放，照样停得到；选它时自己滚出来。
    private var voices: some View {
        ForEach(model.voices) { voice in
            Color.clear
                .frame(width: voice.rect.width, height: voice.rect.height)
                .accessibilityElement()
                .accessibilityLabel(voice.label)
                .accessibilityValue(voice.value)
                .accessibilityAddTraits(voice.isSelected ? [.isButton, .isSelected] : voice.canPress ? .isButton : .isStaticText)
                .accessibilityAction { press(voice) }
                .accessibilityActions {
                    if let name = voice.cut, let i = voice.row { Button(name) { send(model.act { $0.strike(i, phase: phase) }) } }
                }
                .accessibilitySortPriority(voice.priority)
                .offset(x: voice.rect.x, y: voice.rect.y)
                .allowsHitTesting(false)
        }
    }
    private func press(_ voice: QZTableVoiceItem) {
        guard voice.canPress else { return }
        if let i = voice.row { send(model.act { $0.choose(i, phase: phase) }) } else if let i = voice.rule { send(model.act { $0.toggle(rule: i, phase: phase) }) }
    }
}

/// 按下去淡一点。
private struct QZTablePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.6 : 1) }
}

/// 只有这一层每一帧重画。
private struct QZTableLive: View {
    let model: QZTableModel, skin: Skin
    var body: some View {
        if let board = model.desk?.board {
            Canvas { canvas, _ in QZTablePainter(board: board, skin: skin, grain: model.grain).draw(canvas) }
        }
    }
}

struct QZTableVoiceItem: Identifiable, Equatable {
    let id: String, row: Int?, rule: Int?, label: String, value: String, cut: String?, canPress: Bool, isSelected: Bool, rect: QZRect, priority: Double
}

/// 做到哪了，存在本机，只留最近几道。
@MainActor
enum QZTableMemory {
    private static let key = "qz.table.records", limit = 40
    private struct Entry: Codable { var id: String, record: QZTableRecord }
    private static var entries: [Entry] = {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([Entry].self, from: data)) ?? []
    }()
    static func load(_ id: String) -> QZTableRecord? { entries.last { $0.id == id }?.record }
    /// `nil` 是做完了，不用记。
    static func save(_ record: QZTableRecord?, _ id: String) {
        guard load(id) != record else { return }
        entries.removeAll { $0.id == id }
        if let record { entries.append(Entry(id: id, record: record)) }
        if entries.count > limit { entries.removeFirst(entries.count - limit) }
        if let data = try? JSONEncoder().encode(entries) { UserDefaults.standard.set(data, forKey: key) }
    }
}

@MainActor @Observable
final class QZTableModel {
    private(set) var desk: QZTableDesk?
    private(set) var grain: Image?
    /// 外层只看这几样，变了才写，不然整个画面每一帧都要重来。
    private(set) var place: QZTableLayout?
    private(set) var voices: [QZTableVoiceItem] = []
    private(set) var button: String?
    private(set) var canRestore = false
    private(set) var isQuiet = false
    private(set) var isStopped = false
    @ObservationIgnored private(set) var isTouching = false
    @ObservationIgnored private var table: QZTable?
    @ObservationIgnored private var fitted: QZContext?
    @ObservationIgnored private var key = ""
    @ObservationIgnored private var last: Date?

    nonisolated static func layout(_ question: QZQuestion, _ context: QZContext) -> QZTableLayout? {
        guard let table = question.table else { return nil }
        return QZTableLayout(table, context: context, measure: QZTableFont.measure(context.look))
    }

    func wear(_ image: Image?) { grain = image }
    func reset() { desk = nil; place = nil; voices = []; button = nil; canRestore = false; isTouching = false; last = nil; table = nil }

    func open(_ question: QZQuestion, _ phase: QZSession.Phase, _ context: QZContext, scope: String) -> [QZEvent] {
        guard desk == nil, let table = question.table, let layout = Self.layout(question, context) else { return [] }
        self.table = table; fitted = context
        key = QZTableRecord.key(table, question.id, scope: scope)
        desk = QZTableDesk(table, record: QZTableMemory.load(key) ?? QZTableRecord(), layout: layout, phase: phase, context: context)
        place = layout
        return change { $0.tick(0) }
    }
    /// 换了屏幕宽、题面高度、主题：重新排，手上做过的都在。
    func fit(_ question: QZQuestion, _ context: QZContext) {
        guard desk != nil, let old = fitted else { return }
        if old.look == context.look, old.width == context.width, old.top == context.top, old.bottom == context.bottom { return }
        guard let layout = Self.layout(question, context) else { return }
        fitted = context; place = layout
        _ = change { $0.refit(layout); return [] }
    }

    func tick(_ now: Date) -> [QZEvent] {
        let dt = last.map { min(0.12, max(0, now.timeIntervalSince($0))) } ?? 0
        last = now
        return change { $0.tick(dt) }
    }
    func down(_ at: CGPoint, _ top: Double, _ phase: QZSession.Phase) -> [QZEvent] {
        isTouching = true
        return change { $0.down(x: Double(at.x), y: Double(at.y) + top, phase: phase) }
    }
    func move(_ at: CGPoint, _ top: Double) -> [QZEvent] { change { $0.move(x: Double(at.x), y: Double(at.y) + top) } }
    func up(cancelled: Bool) -> [QZEvent] { isTouching = false; return change { $0.up(cancelled: cancelled) } }
    func sync(_ phase: QZSession.Phase, _ refusals: Int) -> [QZEvent] { change { $0.sync(phase: phase, refusals: refusals) } }
    func act(_ work: (inout QZTableDesk) -> [QZEvent]) -> [QZEvent] { change(work) }

    private func change(_ work: (inout QZTableDesk) -> [QZEvent]) -> [QZEvent] {
        guard var next = desk else { return [] }
        let events = work(&next)
        desk = next
        refresh()
        return events
    }

    private func refresh() {
        guard let desk, let table else { return }
        let b = desk.board
        if isQuiet != desk.isQuiet { isQuiet = desk.isQuiet }
        if isStopped != b.isStopped { isStopped = b.isStopped }
        if button != b.button { button = b.button }
        if canRestore != b.canRestore { canRestore = b.canRestore }
        // 手还拖着的时候不跟，松开再摆
        if voices.isEmpty || !b.isHeld {
            let next = Self.voices(b, table)
            if voices != next { voices = next }
        }
        QZTableMemory.save(b.stage == .win || b.isStopped ? nil : desk.record, key)
    }

    private static func voices(_ b: QZTableBoard, _ t: QZTable) -> [QZTableVoiceItem] {
        let l = b.layout, count = Double(t.rules.count + t.rows.count)
        var out: [QZTableVoiceItem] = []
        for i in t.rules.indices {
            let y = b.ruleY(i), rule = l.rules[i]
            let rect = l.isChips ? QZRect(x: rule.x, y: y - 6, width: rule.width, height: 44)
                : QZRect(x: l.x, y: y, width: l.width, height: Double(l.isFolded ? 1 : rule.lines.count) * l.ruleLineHeight)
            out.append(QZTableVoiceItem(id: "rule-\(i)", row: nil, rule: i, label: QZTableVoice.rule(i, t), value: b.hot == i + 1 ? "没对上" : "", cut: nil,
                                        canPress: b.canOpen(i), isSelected: false, rect: rect, priority: count - Double(i)))
        }
        for i in t.rows.indices {
            let r = l.rows[i], top = l.body + r.y - b.scroll, foot = l.body + l.viewHeight
            let y = max(l.body, min(foot - 8, top)), height = max(8, min(foot, top + r.height) - y), isFree = b.stage == .play && !b.rows[i].isBad
            out.append(QZTableVoiceItem(id: "row-" + t.rows[i].id, row: i, rule: nil, label: QZTableVoice.row(i, t), value: QZTableVoice.state(i, b),
                                        cut: b.stage == .play ? QZTableVoice.cut(b.rows[i].isStruck) : nil, canPress: isFree, isSelected: b.selected == i,
                                        rect: QZRect(x: l.x, y: y, width: l.width, height: height), priority: count - Double(t.rules.count + i)))
        }
        return out
    }
}

/// 做完以后留在故事里的那一件：表头和选的那一行。静态。
public struct QZTableKeepsake: View {
    private let question: QZQuestion, context: QZContext, board: QZTableBoard?, spoken: String
    @State private var grain: Image?

    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {
        self.question = question; self.context = context
        board = Self.finished(question, answer, context)
        if let i = board?.selected, let table = question.table { spoken = QZTableVoice.row(i, table) } else { spoken = "" }
    }
    private static func finished(_ question: QZQuestion, _ answer: QZPayload, _ context: QZContext) -> QZTableBoard? {
        guard case let .pick(index, id) = answer, let table = question.table, let i = table.rows.indices.contains(index) && table.rows[index].id == id ? index : table.rows.firstIndex(where: { $0.id == id }),
              let layout = QZTableModel.layout(question, context) else { return nil }
        return QZTableBoard.finished(i, layout)
    }
    /// 收尾时成品停在哪，外壳从这里接过去，不跳。
    static func place(_ question: QZQuestion, _ answer: QZPayload, _ context: QZContext) -> QZRect? {
        finished(question, answer, context).map { QZTableBoxes($0).keepsake(width: context.width) }
    }

    public var body: some View {
        if let board {
            let box = QZTableBoxes(board).keepsake(width: context.width), art = grain ?? QZTableGrain.cached(context.look)
            Canvas { canvas, _ in
                var c = canvas
                c.translateBy(x: 0, y: CGFloat(-box.y))
                QZTablePainter(board: board, skin: context.skin, grain: art, isBare: true).draw(c)
            }
            .frame(width: box.width, height: box.height)
            .task(id: context.look) { grain = await QZTableGrain.load(context.look) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityAddTraits(.isImage)
        } else {
            Color.clear.frame(height: 1)
        }
    }
}
