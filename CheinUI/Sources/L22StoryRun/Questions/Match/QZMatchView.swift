import Observation
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 连线：左边是底，右边是撕下来的几条，把一条推到左边的茬口上。
/// 推上去就问服务器这一对；等的时候一直贴着、绷着劲，对了咬住长合，错了弹开。
public struct QZMatchView: View {
    public static let petCue: QZPetCue = QZMatchPet.cue

    private let question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: (QZEvent) -> Void
    @State private var model = QZMatchModel()
    @GestureState private var pressing = false

    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {
        self.question = question; self.phase = phase; self.context = context; self.onEvent = onEvent
    }

    /// 宠物站哪。`height` 是屏幕高。
    public nonisolated static func petSpot(_ question: QZQuestion, _ context: QZContext, height: Double) -> QZPetSpot {
        guard let layout = QZMatchModel.layout(question, context) else { return QZPetSpot() }
        return QZMatchPet.petSpot(layout, height: height)
    }

    /// 合好以后那一整张的上沿：外壳从这里接过成品，不跳。
    static func keepsakeTop(question: QZQuestion, context: QZContext) -> Double? {
        QZMatchModel.layout(question, context).map { $0.top - QZMatchPiece.margin(context.look) }
    }

    public var body: some View {
        GeometryReader { geo in
            table
                .onAppear { model.screen = Double(geo.size.height); sync() }
                .onChange(of: geo.size.height) { _, height in model.screen = Double(height); sync() }
        }
        .task(id: QZMatchModel.Key(context)) { await model.prepare(question, context) }
        .onChange(of: phase) { sync() }
        .onChange(of: question.confirmed) { sync() }
        .onChange(of: context.refusals) { sync() }
        .onChange(of: model.isReady) { sync() }
        .onChange(of: pressing) { _, on in
            // 手势被系统收走时没有 onEnded：当作没推
            if !on, model.isTouching { send(model.up(cancelled: true)) }
        }
        .onDisappear { if model.isTouching { send(model.up(cancelled: true)) } }
    }

    private var table: some View {
        ZStack(alignment: .topLeading) {
            if let layout = model.layout, model.isReady {
                TimelineView(.animation(minimumInterval: model.isQuiet ? 0.1 : 1.0 / 60, paused: model.isSettled)) { timeline in
                    QZMatchLive(model: model, skin: context.skin)
                        .onChange(of: timeline.date) { _, now in send(model.tick(now)) }
                }
                .offset(y: layout.top)
                .allowsHitTesting(false)
                voices(layout)
                hand(layout)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func sync() { send(model.sync(phase: phase, confirmed: question.confirmed, context: context)) }
    private func send(_ events: [QZEvent]) { for event in events { onEvent(event) } }

    // MARK: 手

    private func hand(_ layout: QZMatchLayout) -> some View {
        Color.clear
            // 整张会往下让，手的这一层不动，多留出让开的那一截；点落在哪由 `QZMatchDesk` 换算
            .frame(width: context.width, height: layout.row * Double(model.rowCount) + QZMatchYield.target(layout, message: QZShellLayout.messageHeight, screen: model.screen).y)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .updating($pressing) { _, state, _ in state = true }
                    .onChanged { value in
                        if model.isTouching {
                            send(model.move(value.steady))
                        } else {
                            send(model.down(value.startLocation, phase: phase))
                        }
                    }
                    .onEnded { _ in send(model.up(cancelled: false)) }
            )
            .offset(y: layout.top)
            .allowsHitTesting(QZMatchDesk.canTouch(phase))
            .accessibilityHidden(true)
    }

    // MARK: 旁白

    /// 每一行、每一条各是一个元素：点一下条拿起，再点一行放过去；也可以直接选推到哪一行。
    private func voices(_ layout: QZMatchLayout) -> some View {
        let place = model.place, middle = context.width / 2
        return ForEach(model.voices) { voice in
            let x = voice.strip == nil ? layout.left : layout.seam
            let wide = voice.strip == nil ? layout.seam - layout.left : layout.left + layout.sheet - layout.seam
            Color.clear
                .frame(width: wide * place.scale, height: layout.row * place.scale)
                .contentShape(Rectangle())
                .accessibilityElement()
                .accessibilityLabel(voice.label)
                .accessibilityValue(voice.value)
                .accessibilityAddTraits(voice.isSelected ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction {
                    if let i = voice.strip { send(model.choose(strip: i, phase: phase)) } else { send(model.choose(row: voice.place, phase: phase)) }
                }
                .accessibilityActions {
                    if let i = voice.strip {
                        ForEach(voice.targets) { target in
                            Button("推到“\(target.name)”") { send(model.send(strip: i, to: target.id, phase: phase)) }
                        }
                    }
                }
                .accessibilitySortPriority(voice.priority)
                .offset(x: middle + (x - middle) * place.scale, y: layout.top + place.y + Double(voice.place) * layout.row * place.scale)
        }
    }
}

/// 只有这一层每一帧重画。
private struct QZMatchLive: View {
    let model: QZMatchModel, skin: Skin
    var body: some View {
        if let desk = model.desk, let art = model.art {
            QZMatchTable(desk: desk, art: art, skin: skin)
                .scaleEffect(CGFloat(desk.given.scale), anchor: .top)
                .offset(y: CGFloat(desk.given.y))
        }
    }
}

/// 旁白念的一个元素。
struct QZMatchVoice: Identifiable, Equatable {
    struct Target: Identifiable, Equatable { let id: Int, name: String }
    let id: String
    /// 第几条；nil 是左边的一行。
    let strip: Int?
    let place: Int, label: String, value: String, isSelected: Bool, targets: [Target], priority: Double
}

@MainActor @Observable
final class QZMatchModel {
    /// 换了这些才要重新排版。没收的次数、配色不算。
    struct Key: Equatable {
        let look: Look, reduced: Bool, width: Double, top: Double, bottom: Double
        init(_ c: QZContext) { look = c.look; reduced = c.reduced; width = c.width; top = c.top; bottom = c.bottom }
    }

    private(set) var desk: QZMatchDesk?
    private(set) var art: QZMatchArt?
    private(set) var layout: QZMatchLayout?
    private(set) var voices: [QZMatchVoice] = []
    private(set) var isReady = false
    private(set) var isQuiet = false
    private(set) var isSettled = false
    /// 整张要让到哪：旁白的框跟着它。
    private(set) var place = QZMatchYield()
    /// 屏幕多高。画面量到以前先当成网页那么高。
    @ObservationIgnored var screen = 844.0
    /// 题面底下那句话多高。
    @ObservationIgnored private var message = 0.0
    @ObservationIgnored private(set) var isTouching = false
    @ObservationIgnored private var question: QZQuestion?
    @ObservationIgnored private var made: Key?
    @ObservationIgnored private var last: Date?
    /// 题面高度变了、但手里或服务器那边还有一对：等牌面静下来再换。
    @ObservationIgnored private var waiting: (question: QZQuestion, context: QZContext)?
    @ObservationIgnored private var toldSettled = false

    var rowCount: Int { desk.map { max($0.board.rows.count, $0.board.strips.count) } ?? 0 }

    nonisolated static func layout(_ question: QZQuestion, _ context: QZContext) -> QZMatchLayout? {
        guard case let .match(left, right) = question.body else { return nil }
        return QZMatchLayout(left: left.map(\.text), right: right.map(\.text), context: context, measure: QZMatchFont.measure(context.look))
    }

    func prepare(_ question: QZQuestion, _ context: QZContext) async {
        if isTouching || !(desk?.isCalm ?? true) { waiting = (question, context); return }
        waiting = nil
        guard let fresh = Self.layout(question, context) else { return }
        let key = Key(context)
        // 只是往下挪了一点：摆好的不动
        if let layout, let made, QZMatchArt.same(layout, fresh), made.look == key.look, made.reduced == key.reduced, made.width == key.width {
            self.layout = fresh; self.made = key; self.question = question
            return
        }
        guard let art = await QZMatchArt.load(fresh, context.look, screen: context.width), !Task.isCancelled else { return }
        if isTouching || !(desk?.isCalm ?? true) { waiting = (question, context); return }
        self.question = question; made = key; layout = fresh; self.art = art; last = nil
        var table = QZMatchDesk(question: question, layout: fresh, context: context)
        table.make(room: message, layout: fresh, screen: screen)
        desk = table
        refresh()
        isReady = true
    }

    // MARK: 动静

    func tick(_ now: Date) -> [QZEvent] {
        let dt = last.map { min(0.12, max(0, now.timeIntervalSince($0))) } ?? 0
        last = now
        return change { $0.tick(dt) }
    }
    func down(_ at: CGPoint, phase: QZSession.Phase) -> [QZEvent] {
        guard QZMatchDesk.canTouch(phase) else { return [] }
        isTouching = true
        return change { $0.down(x: at.x, y: at.y, phase: phase) }
    }
    func move(_ at: CGPoint) -> [QZEvent] { change { $0.move(x: at.x, y: at.y) } }
    func up(cancelled: Bool) -> [QZEvent] { isTouching = false; return change { $0.up(cancelled: cancelled) } }
    func choose(strip i: Int, phase: QZSession.Phase) -> [QZEvent] { change { $0.choose(strip: i, phase: phase) } }
    func choose(row k: Int, phase: QZSession.Phase) -> [QZEvent] { change { $0.choose(row: k, phase: phase) } }
    func send(strip i: Int, to k: Int, phase: QZSession.Phase) -> [QZEvent] { change { $0.send(strip: i, to: k, phase: phase) } }

    func sync(phase: QZSession.Phase, confirmed: QZPayload?, context: QZContext) -> [QZEvent] {
        let delay: Double
        switch phase {
        // 外壳过这么久才写出来
        case let .wrong(v): message = QZMatchYield.height(v.reply, width: context.width, measure: QZMatchFont.measure(context.look)); delay = QZShellTime.wrongReplyDelay(.match, context.look)
        // 「再交一次」占的也是那一处
        case .unsent: message = QZShellLayout.messageHeight; delay = 0
        default: message = 0; delay = 0
        }
        var events = change { desk in
            let events = desk.sync(phase: phase, confirmed: confirmed, refusals: context.refusals)
            if let layout = self.layout { desk.make(room: message, layout: layout, screen: screen, after: delay) }
            return events
        }
        // 打开就已经全合上了：没有收尾可演，直接说演完了
        if case .right = phase, isSettled, !toldSettled { toldSettled = true; events.append(.settled) }
        return events
    }

    private func change(_ work: (inout QZMatchDesk) -> [QZEvent]) -> [QZEvent] {
        guard var next = desk else { return [] }
        let events = work(&next)
        desk = next
        if events.contains(.settled) { toldSettled = true }
        refresh()
        if let waiting, !isTouching, next.isCalm {
            self.waiting = nil
            var newer = waiting.question
            newer.confirmed = joined(next)
            let asked = newer, room = waiting.context
            Task { await self.prepare(asked, room) }
        }
        return events
    }

    private func joined(_ desk: QZMatchDesk) -> QZPayload? {
        let pairs = desk.board.rows.compactMap { row -> QZPair? in
            guard row.bond == .right, let i = row.strip else { return nil }
            return QZPair(left: row.id, right: desk.board.strips[i].id)
        }
        return pairs.isEmpty ? nil : .pairs(pairs)
    }

    /// 旁白和省电的那几样只在变了的时候写，不然整个画面每一帧都要重来。
    private func refresh() {
        guard let desk, let question, case let .match(left, right) = question.body else { return }
        if isQuiet != desk.isQuiet { isQuiet = desk.isQuiet }
        if place != desk.goal { place = desk.goal }
        if isSettled != desk.board.isSettled { isSettled = desk.board.isSettled }
        let next = QZMatchModel.voices(desk, left, right)
        if voices != next { voices = next }
    }

    static func voices(_ desk: QZMatchDesk, _ left: [QZItem], _ right: [QZItem]) -> [QZMatchVoice] {
        let board = desk.board, total = Double(max(left.count, right.count) + 1)
        let open = board.rows.indices.filter { board.rows[$0].bond == .open || board.rows[$0].bond == .springing }
        func state(_ k: Int) -> String {
            let row = board.rows[k]
            guard let i = row.strip else { return "还空着" }
            switch row.bond {
            case .right: return "接上了：\(right[i].text)"
            case .waiting: return desk.isUnsent ? "\(right[i].text)，没送到" : "\(right[i].text)，等结果"
            case .wrong, .springing: return "\(right[i].text)，没接上"
            case .open: return "还空着"
            }
        }
        let rows = board.rows.indices.map { k in
            QZMatchVoice(id: "左" + left[k].id, strip: nil, place: k, label: left[k].text, value: state(k), isSelected: false, targets: [], priority: total * 2 - Double(k))
        }
        let strips = board.strips.indices.filter { !board.strips[$0].done && board.finaleRow == nil }.map { i -> QZMatchVoice in
            let bond = board.rows.first { $0.strip == i }?.bond ?? .open, picked = board.selected == i
            let value: String = switch bond {
            case .waiting: desk.isUnsent ? "没送到" : "等结果"
            case .wrong, .springing: "没接上"
            default: picked ? "拿起来了" : "第 \(board.strips[i].slot + 1) 条"
            }
            return QZMatchVoice(id: "右" + right[i].id, strip: i, place: board.strips[i].slot, label: right[i].text, value: value, isSelected: picked,
                                targets: bond == .waiting ? [] : open.map { .init(id: $0, name: left[$0].text) }, priority: total - Double(board.strips[i].slot))
        }
        return rows + strips
    }
}

/// 做完以后留在故事里的那一整张。静态。
public struct QZMatchKeepsake: View {
    private let question: QZQuestion, context: QZContext
    @State private var art: QZMatchArt?

    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {
        var q = question
        // 还没认下的那一对（没送到、等着重交）也摆上，外壳会把整张画淡
        if case let .pairs(new) = answer {
            var all: [QZPair] = []
            if case let .pairs(old)? = question.confirmed { all = old }
            for pair in new where !all.contains(where: { $0.left == pair.left || $0.right == pair.right }) { all.append(pair) }
            q.confirmed = .pairs(all)
        }
        self.question = q
        var c = context; c.reduced = true; self.context = c
    }

    public var body: some View {
        if let layout = QZMatchModel.layout(question, context) {
            let desk = still(layout), pad = QZMatchPiece.margin(context.look)
            let rows = desk.board.isSettled ? desk.board.rows.count : max(desk.board.rows.count, desk.board.strips.count)
            ZStack(alignment: .topLeading) {
                if let art = art ?? QZMatchArt.cached(layout, context.look, screen: context.width) {
                    QZMatchTable(desk: desk, art: art, skin: context.skin).offset(y: pad)
                }
            }
            .frame(width: context.width, height: layout.row * Double(rows) + pad * 2, alignment: .topLeading)
            .clipped()
            .task { art = await QZMatchArt.load(layout, context.look, screen: context.width) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label(desk))
            .accessibilityAddTraits(.isImage)
        }
    }

    /// 走两步：没认下的条也显出来、停到原位。
    private func still(_ layout: QZMatchLayout) -> QZMatchDesk {
        var desk = QZMatchDesk(question: question, layout: layout, context: context)
        for _ in 0..<4 { _ = desk.tick(0.1) }
        return desk
    }

    private func label(_ desk: QZMatchDesk) -> String {
        guard case let .match(left, right) = question.body else { return "" }
        return desk.board.rows.indices.compactMap { k in desk.board.rows[k].strip.map { "\(left[k].text)：\(right[$0].text)" } }.joined(separator: "；")
    }
}
