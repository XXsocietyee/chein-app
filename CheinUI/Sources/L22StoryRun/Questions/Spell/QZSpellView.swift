import Observation
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 选字：匾上缺了字，手摸过去笔画显出来；从下面挑一个字放进缺口，再摸一遍就交。
/// 摸出来的样子从不说对错；服务器说对了，缺口才长合。
public struct QZSpellView: View {
    public static let petCue: QZPetCue = QZSpellPet.cue

    private let question: QZQuestion, phase: QZSession.Phase, given: QZContext, onEvent: (QZEvent) -> Void
    @Environment(\.feelIsDice) private var isDice
    /// 外壳给的，加上这一局开没开掷骰。
    private var context: QZContext { var c = given; c.isDice = c.isDice || isDice; return c }
    @State private var model = QZSpellModel()
    @GestureState private var pressing = false
    @Environment(\.qzQuestionReady) private var ready
    @Environment(\.feelIsDice) private var isDice

    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {
        self.question = question; self.phase = phase; given = context; self.onEvent = onEvent
    }

    /// 宠物站哪。`height` 是屏幕高。
    public nonisolated static func petSpot(_ question: QZQuestion, _ context: QZContext, height: Double) -> QZPetSpot {
        guard let layout = QZSpellDesk.layout(question, context) else { return QZPetSpot() }
        return QZSpellPet.petSpot(layout, width: context.width, height: height)
    }

    /// 收尾时成品的上沿停在哪（外壳坐标），外壳从这里接过去。
    public nonisolated static func keepsakeTop(question: QZQuestion, context: QZContext) -> Double? {
        guard let desk = QZSpellDesk(question: question, context: context) else { return nil }
        return desk.layout.canvas.y + desk.crop.y
    }
    public nonisolated static func keepsakeWidth(question: QZQuestion, context: QZContext) -> Double? {
        QZSpellDesk(question: question, context: context)?.crop.width
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            if let layout = model.layout {
                TimelineView(.animation(minimumInterval: model.isQuiet ? 1.0 / 15 : nil, paused: model.isSettled)) { timeline in
                    QZSpellLive(model: model, skin: context.skin)
                        .onChange(of: timeline.date) { _, now in send(model.tick(now)) }
                }
                .allowsHitTesting(false)
                hand(layout)
                voices
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task(id: QZSpellModel.Key(context)) { model.tips = isDice; await model.prepare(question, context) }
        .onChange(of: model.isReady) { sync(); if model.isReady { ready?() } }
        .onChange(of: phase) { sync() }
        .onChange(of: context.refusals) { sync() }
        .onChange(of: pressing) { _, on in
            // 手势被系统收走时没有 onEnded：拖着的放回去
            if !on, model.isTouching { send(model.up(cancelled: true)) }
        }
        .onDisappear { if model.isTouching { send(model.up(cancelled: true)) } }
    }

    private func sync() { send(model.sync(phase: phase, refusals: context.refusals)) }
    private func send(_ events: [QZEvent]) { for event in events { onEvent(event) } }

    // MARK: 手

    /// 匾和字块是一整块手感：从字块按下就是拿字，从匾按下就是摸。
    private func hand(_ layout: QZSpellLayout) -> some View {
        let top = layout.canvas.y, bottom = layout.tiles.map { $0.y + $0.height }.max() ?? (top + layout.canvas.height)
        return Color.clear
            .frame(width: context.width, height: max(0, bottom - top))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .updating($pressing) { _, state, _ in state = true }
                    .onChanged { value in
                        if model.isTouching {
                            send(model.move(x: value.steady.x, y: value.steady.y + top))
                        } else {
                            send(model.down(x: value.startLocation.x, y: value.startLocation.y + top, phase: phase))
                        }
                    }
                    .onEnded { value in
                        guard model.isTouching else { return }
                        send(model.move(x: value.steady.x, y: value.steady.y + top))
                        send(model.up(cancelled: false))
                    }
            )
            .offset(y: top)
            .allowsHitTesting(QZSpellDesk.canTouch(phase))
            .accessibilityHidden(true)
    }

    // MARK: 旁白

    /// 匾、每一格、每块字各是一个元素。字块点一下放进第一个空缺口，也可以直接选放进第几个；匾点一下是摸一遍，摸完就交。
    private var voices: some View {
        ForEach(Array(model.voices.enumerated()), id: \.element.id) { index, voice in
            Color.clear
                .frame(width: voice.frame.width, height: voice.frame.height)
                .contentShape(Rectangle())
                .accessibilityElement()
                .accessibilityLabel(voice.label)
                .accessibilityValue(voice.value)
                .accessibilityAddTraits(traits(voice))
                .accessibilityAction { choose(voice) }
                .accessibilityActions {
                    if voice.part == .board, voice.isButton { Button("摸一遍") { send(model.rubAll(phase: phase)) } }
                    if case let .tile(k) = voice.part {
                        ForEach(voice.targets) { target in
                            Button("放进\(target.name)") { send(model.choose(tile: k, cell: target.id, phase: phase)) }
                        }
                    }
                }
                .accessibilitySortPriority(Double(model.voices.count - index))
                .offset(x: voice.frame.x, y: voice.frame.y)
        }
        .allowsHitTesting(false)
    }
    private func traits(_ voice: QZSpellVoice) -> AccessibilityTraits {
        var all: AccessibilityTraits = voice.isButton ? .isButton : .isStaticText
        if voice.isSelected { _ = all.insert(.isSelected) }
        return all
    }
    private func choose(_ voice: QZSpellVoice) {
        guard voice.isButton else { return }
        switch voice.part {
        case .board: send(model.rubAll(phase: phase))
        case let .cell(i): send(model.take(cell: i, phase: phase))
        case let .tile(k): send(model.choose(tile: k, cell: nil, phase: phase))
        }
    }
}

/// 只有这一层每一帧重画：匾、字块、示范的手、拖着的字。
private struct QZSpellLive: View {
    let model: QZSpellModel, skin: Skin

    var body: some View {
        if let desk = model.desk, let art = model.art {
            let layout = desk.layout, tint = QZSpellTint(skin), stage = desk.board.stage
            let over = stage == .right || stage == .settled, waiting = desk.board.isWaiting
            ZStack(alignment: .topLeading) {
                // 没送到：褪色、淡下去，摆好的还在
                QZSpellBoardFace(desk: desk, art: art, skin: skin)
                    .saturation(desk.isUnsent ? 0 : 1)
                    .opacity(desk.isUnsent ? 0.55 : 1)
                    .offset(y: layout.canvas.y)
                ZStack(alignment: .topLeading) {
                    ForEach(model.pool.indices, id: \.self) { k in
                        let f = layout.tiles[k]
                        QZSpellTile(char: model.pool[k], side: f.width, tint: tint, look: desk.look)
                            .scaleEffect(model.pressed == k ? 0.95 : 1)
                            .animation(desk.reduced ? nil : .easeOut(duration: 0.12), value: model.pressed == k)
                            .opacity(desk.board.isUsed(k) ? 0.13 : 1)
                            .animation(desk.reduced ? nil : .easeOut(duration: 0.16), value: desk.board.isUsed(k))
                            .offset(x: f.x, y: f.y - desk.hop(k))
                    }
                }
                .opacity(over ? 0 : waiting ? 0.45 : 1)
                .animation(desk.reduced ? nil : .easeOut(duration: 0.35), value: over)
                .animation(desk.reduced ? nil : .easeOut(duration: 0.2), value: waiting)
                .offset(y: over && !desk.reduced ? 40 : 0)
                .animation(desk.reduced ? nil : .timingCurve(0.4, 0, 0.8, 0.4, duration: 0.5), value: over)
                if let glow = desk.tipGlow {
                    // 减弱动态：不演手，要擦的那一格亮一下
                    Circle().fill(RadialGradient(colors: [Color(tint.join).opacity(0.7), Color(tint.join).opacity(0)], center: .center, startRadius: 0, endRadius: min(glow.frame.width, glow.frame.height) * 0.35))
                        .frame(width: min(glow.frame.width, glow.frame.height), height: min(glow.frame.width, glow.frame.height))
                        .opacity(glow.shown).position(x: glow.frame.x + glow.frame.width / 2, y: glow.frame.y + glow.frame.height / 2)
                }
                if let hand = desk.hand { QZSpellHand(look: desk.look, ink: Color(skin.deep)).opacity(desk.handShown).position(x: hand.x, y: hand.y) }
                if let drag = desk.board.drag, layout.tiles.indices.contains(drag.tile) {
                    QZSpellTile(char: model.pool[drag.tile], side: layout.tiles[drag.tile].width, tint: tint, look: desk.look)
                        .shadow(color: .black.opacity(desk.look == .survival ? 0.3 : 0), radius: 11, y: 10) // 网页只有末世的块拿起来带影子
                        .scaleEffect(1.12)
                        .position(x: drag.x, y: drag.y)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityHidden(true)
        }
    }
}

/// 示范时的那只手：一团淡淡的印子，照 kind.css 的 .sp-p。
private struct QZSpellHand: View {
    let look: Look, ink: Color

    var body: some View {
        switch look {
        case .survival: Circle().fill(ink.opacity(0.2)).frame(width: 56, height: 56)
        case .paper: Circle().fill(Color(RGBA(0x5d7f96, 0.2))).frame(width: 56, height: 56)
        case .stardust: Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 1.5).frame(width: 56, height: 56)
        case .cyber: Circle().fill(Color.white.opacity(0.2)).frame(width: 30, height: 30)
        }
    }
}

@MainActor @Observable
final class QZSpellModel {
    /// 换了这些才要重新排版。没收的次数、配色不算。
    struct Key: Equatable {
        let look: Look, reduced: Bool, width: Double, top: Double, bottom: Double, isDice: Bool
        init(_ c: QZContext) { isDice = c.isDice; look = c.look; reduced = c.reduced; width = c.width; top = c.top; bottom = c.bottom }
    }

    private(set) var desk: QZSpellDesk?
    private(set) var art: QZSpellArt?
    private(set) var layout: QZSpellLayout?
    private(set) var pool: [String] = []
    private(set) var voices: [QZSpellVoice] = []
    private(set) var isReady = false
    private(set) var isQuiet = false
    private(set) var isSettled = false
    private(set) var pressed: Int?
    @ObservationIgnored private(set) var isTouching = false
    @ObservationIgnored private var at = CGPoint.zero
    @ObservationIgnored private var last: Date?
    /// 没开掷骰的主题不示范怎么擦。
    @ObservationIgnored var tips = false
    /// 题面高度变了，但正在等回执或手还按着：等静下来再换。
    @ObservationIgnored private var waiting: (question: QZQuestion, context: QZContext)?

    func prepare(_ question: QZQuestion, _ context: QZContext) async {
        if isTouching || !(desk?.isCalm ?? true) { waiting = (question, context); return }
        waiting = nil
        guard case let .spell(_, pool) = question.body, let fresh = make(question, context), let art = await QZSpellArt.load(fresh), !Task.isCancelled else { return }
        if isTouching || !(desk?.isCalm ?? true) { waiting = (question, context); return }
        // 后台画的那一会儿里手可能又摆了字：照现在的摆法来
        guard var next = make(question, context) else { return }
        var now = art
        let changed = now.plate.write(next.letters, QZSpellFace(), joined: next.isJoined)
        if !changed.isEmpty, let image = QZSpellArt.picture(now.plate) { now.image = image }
        next.rewire(all(now.plate), plate: now.plate)
        self.pool = pool; self.art = now; layout = next.layout; desk = next; last = nil
        refresh()
        isReady = true
    }
    private func make(_ question: QZQuestion, _ context: QZContext) -> QZSpellDesk? {
        var q = question
        if let desk, desk.board.stage == .settled { q.confirmed = .slots(desk.placed) }
        return QZSpellDesk(question: q, context: context, letters: desk?.placed ?? [:], isTipped: desk?.board.isTipped ?? false, tips: tips)
    }
    private func all(_ plate: QZSpellPlate) -> [Int: [Float]] { Dictionary(uniqueKeysWithValues: plate.letters.indices.map { ($0, plate.ink(of: $0)) }) }

    // MARK: 动静

    func tick(_ now: Date) -> [QZEvent] {
        let dt = last.map { min(0.12, max(0, now.timeIntervalSince($0))) } ?? 0
        last = now
        return change { $0.tick(dt) }
    }
    func down(x: Double, y: Double, phase: QZSession.Phase) -> [QZEvent] {
        guard QZSpellDesk.canTouch(phase) else { return [] }
        isTouching = true; at = CGPoint(x: x, y: y)
        pressed = layout?.tiles.firstIndex { x >= $0.x && x < $0.x + $0.width && y >= $0.y && y < $0.y + $0.height }
        return change { $0.down(x: x, y: y, phase: phase) }
    }
    func move(x: Double, y: Double) -> [QZEvent] { at = CGPoint(x: x, y: y); return change { $0.move(x: x, y: y) } }
    func up(cancelled: Bool) -> [QZEvent] {
        isTouching = false; pressed = nil
        let x = Double(at.x), y = Double(at.y)
        return change { $0.up(x: x, y: y, cancelled: cancelled) }
    }
    func choose(tile: Int, cell: Int?, phase: QZSession.Phase) -> [QZEvent] { change { $0.choose(tile: tile, cell: cell, phase: phase) } }
    func take(cell: Int, phase: QZSession.Phase) -> [QZEvent] { change { $0.take(cell: cell, phase: phase) } }
    func rubAll(phase: QZSession.Phase) -> [QZEvent] { change { $0.rubAll(phase: phase) } }
    func sync(phase: QZSession.Phase, refusals: Int) -> [QZEvent] { change { $0.sync(phase: phase, refusals: refusals) } }

    private func change(_ work: (inout QZSpellDesk) -> [QZEvent]) -> [QZEvent] {
        guard var next = desk else { return [] }
        let events = work(&next)
        redraw(&next)
        desk = next
        refresh()
        if let waiting, !isTouching, next.isCalm {
            self.waiting = nil
            Task { await prepare(waiting.question, waiting.context) }
        }
        return events
    }

    /// 换了字：只重写那一格。
    private func redraw(_ next: inout QZSpellDesk) {
        guard var now = art, now.plate.letters != next.letters || now.plate.isJoined != next.isJoined else { return }
        let fresh = now.plate.write(next.letters, QZSpellFace(), joined: next.isJoined)
        next.rewire(fresh, plate: now.plate)
        if let image = QZSpellArt.picture(now.plate) { now.image = image }
        art = now
    }

    /// 旁白和省电的那几样只在变了的时候写，不然整个画面每一帧都要重来。
    private func refresh() {
        guard let desk else { return }
        if isQuiet != desk.isQuiet { isQuiet = desk.isQuiet }
        let settled = desk.isSettled
        if isSettled != settled { isSettled = settled }
        let next = desk.voices
        if voices != next { voices = next }
    }
}

/// 做完以后留在故事里的那块匾。静态，四边留多少照 kind.js 的 finish()。
public struct QZSpellKeepsake: View {
    private let question: QZQuestion, context: QZContext
    @State private var made: (desk: QZSpellDesk, art: QZSpellArt)?

    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {
        var q = question
        if case .slots = answer { q.confirmed = answer }
        self.question = q
        var c = context; c.reduced = true; self.context = c
    }

    public var body: some View {
        if let desk = QZSpellDesk(question: question, context: context) {
            let crop = desk.crop
            ZStack(alignment: .topLeading) {
                if let made { QZSpellBoardFace(desk: made.desk, art: made.art, skin: context.skin).offset(y: -crop.y) }
            }
            .frame(width: context.width, height: crop.height, alignment: .topLeading)
            .clipped()
            .mask(alignment: .topLeading) { Rectangle().frame(width: crop.width, height: crop.height).offset(x: crop.x) }
            .task(id: QZSpellModel.Key(context)) { if let (d, a) = await QZSpellArt.make(desk), !Task.isCancelled { made = (d, a) } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("匾：" + desk.letters.map { $0 ?? "" }.joined())
            .accessibilityAddTraits(.isImage)
        }
    }
}
