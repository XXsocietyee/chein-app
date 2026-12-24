import Observation
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 图、桌面和一帧一帧的时间放在一起。规则都在 `QZImageDesk`。
@MainActor @Observable
final class QZImageModel {
    /// 换了这些才要重新排版。没收的次数、配色不算。
    struct Key: Equatable {
        let look: Look, reduced: Bool, width: Double, top: Double, bottom: Double, height: Double
        init(_ c: QZContext, height: Double) { look = c.look; reduced = c.reduced; width = c.width; top = c.top; bottom = c.bottom; self.height = height }
    }
    /// 还没有图的那几格：在等，还是没下来。
    struct Gap: Identifiable, Equatable { let id: Int, isFailed: Bool, frame: QZRect, tilt: Double }

    /// 画面每变一次加一：只有画布读它，别的地方不用跟着重来。
    private(set) var frame = 0
    private(set) var isReady = false
    private(set) var isQuiet = false
    private(set) var isSettled = false
    private(set) var voices: [QZImageDesk.Voice] = []
    private(set) var gaps: [Gap] = []

    @ObservationIgnored private(set) var desk: QZImageDesk?
    @ObservationIgnored private(set) var atlas: QZImageAtlas?
    @ObservationIgnored private(set) var sheet: CGImage?
    @ObservationIgnored private(set) var isTouching = false
    @ObservationIgnored private var question: QZQuestion?
    @ObservationIgnored private var items: [QZItem] = []
    @ObservationIgnored private var pictures: [QZImagePicture] = []
    /// 定下来就不再变：后到的图裁成这个形状，位置不跳。
    @ObservationIgnored private var ratios: [Double] = []
    @ObservationIgnored private var made: Key?
    @ObservationIgnored private var wanted: (key: Key, context: QZContext)?
    @ObservationIgnored private var phase = QZSession.Phase.entering
    @ObservationIgnored private var last: Date?
    @ObservationIgnored private var isAsking = false
    /// 拼图的第几次：先拼的后到，不盖掉新的。
    @ObservationIgnored private var round = 0
    @ObservationIgnored private var blank: RGBA?

    // MARK: 开桌

    func prepare(_ question: QZQuestion, _ context: QZContext, height: Double) {
        guard case let .image(items) = question.body, !items.isEmpty, context.width > 0, height > 0 else { return }
        wanted = (Key(context, height: height), context)
        if isReady {
            refit()
            // 换了主题：占位的灰也跟着换
            if blank != QZImageScene.blank(context.skin) { Task { await compose() } }
            return
        }
        guard !isAsking else { return }
        isAsking = true
        self.question = question; self.items = items
        Task { await open() }
    }

    private func open() async {
        pictures = items.map { QZImageShelf.now($0) }
        for i in items.indices { if case .waiting = pictures[i] { fetch(i) } }
        // 图都到了再摆；等太久就先摆，没到的占一格 4:3
        let start = Date()
        while pictures.contains(where: { if case .waiting = $0 { true } else { false } }), Date().timeIntervalSince(start) < 2.5 {
            try? await Task.sleep(for: .seconds(0.04))
        }
        ratios = items.map { QZImageShelf.ratio($0) ?? 4.0 / 3 }
        await compose()
        refit()
        isReady = desk != nil && atlas != nil
    }

    private func fetch(_ i: Int) {
        let item = items[i]
        Task { [weak self] in
            let got = await QZImageShelf.load(item)
            guard let self else { return }
            self.pictures[i] = got
            if self.isReady { await self.compose() }
            self.refresh()
        }
    }
    /// 点一下没下来的那张。
    func retry(_ i: Int) {
        guard pictures.indices.contains(i), case .failed = pictures[i] else { return }
        pictures[i] = .waiting
        fetch(i)
        refresh()
    }
    func isFailed(_ i: Int) -> Bool { if pictures.indices.contains(i), case .failed = pictures[i] { true } else { false } }

    private func compose() async {
        round += 1
        let mine = round
        let color = QZImageScene.blank((wanted?.context ?? QZContext(look: .stardust)).skin)
        blank = color
        guard let next = await QZImageAtlas.take(pictures, ratios: ratios, blank: color), mine == round else { return }
        atlas = next
        frame += 1
    }

    /// 题面量好高度、换了屏幕宽：还没圈过才重新摆，圈过了就不动。
    private func refit() {
        guard let wanted, wanted.key != made, desk?.canRefit ?? true, !ratios.isEmpty else { return }
        made = wanted.key
        desk = QZImageDesk(items: items, ratios: ratios, context: wanted.context, height: wanted.key.height, phase: phase)
        last = nil
        redraw()
    }

    // MARK: 动静

    func tick(_ now: Date) -> [QZEvent] {
        let dt = last.map { min(0.12, max(0, now.timeIntervalSince($0))) } ?? 0
        last = now
        if wanted?.key != made { refit() }
        return change { $0.tick(dt) }
    }
    func down(_ at: CGPoint) -> [QZEvent] {
        guard phase.canTouch else { return [] }
        isTouching = true
        return change { $0.down(x: at.x, y: at.y) }
    }
    func move(_ at: CGPoint) -> [QZEvent] { change { $0.move(x: at.x, y: at.y) } }
    func up(cancelled: Bool) -> [QZEvent] { isTouching = false; return change { $0.up(cancelled: cancelled) } }
    /// 轻轻点了一下：点在没下来的图上就重试。
    func tapped(_ at: CGPoint) {
        if let i = desk?.layout.hit(QZPoint(at.x, at.y)) { retry(i) }
    }
    func choose(_ i: Int) -> [QZEvent] { change { $0.choose(i) } }

    func sync(phase: QZSession.Phase, refusals: Int) -> [QZEvent] {
        self.phase = phase
        return change { $0.sync(phase: phase, refusals: refusals) }
    }

    private func change(_ work: (inout QZImageDesk) -> [QZEvent]) -> [QZEvent] {
        guard desk != nil else { return [] }
        let events = work(&desk!)
        if events.contains(.feel(.right)), let loop = desk?.loop, let question {
            QZImageLoops.keep(loop, for: question.id)
            // 没开掷骰的照旧
            if let context = wanted?.context, context.isDice, items.indices.contains(loop.index) { QZImageStillArt.prepare(loop, items[loop.index], question: question.id, context: context) }
        }
        redraw()
        return events
    }

    private func redraw() {
        guard let now = desk else { return }
        if now.field.isDirty || sheet == nil {
            sheet = QZImageSheet.picture(now.field)
            desk?.cleanField()
        }
        frame += 1
        refresh()
    }

    /// 旁白和省电的那几样只在变了的时候写，不然整个画面每一帧都要重来。
    private func refresh() {
        guard let desk else { return }
        if isQuiet != desk.isQuiet { isQuiet = desk.isQuiet }
        if isSettled != desk.isSettled { isSettled = desk.isSettled }
        let said = desk.voices
        if voices != said { voices = said }
        let photos = desk.layout.photos, isOpen = desk.board.picked == nil
        let empty: [Gap] = pictures.indices.compactMap { i in
            guard isOpen, photos.indices.contains(i) else { return nil }
            let p = photos[i], box = QZRect(x: p.x - p.halfWidth, y: p.y - p.halfHeight, width: p.halfWidth * 2, height: p.halfHeight * 2)
            switch pictures[i] {
            case .waiting: return Gap(id: i, isFailed: false, frame: box, tilt: p.tilt)
            case .failed: return Gap(id: i, isFailed: true, frame: box, tilt: p.tilt)
            case .ready, .plain: return nil
            }
        }
        if gaps != empty { gaps = empty }
    }
}
