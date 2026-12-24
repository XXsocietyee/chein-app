import Foundation
import SRCore
import SRSkins

/// 一桌图：把手、时间、外壳的状态接到 `QZImageBoard`，把它的动静变成外壳要的事件，再给着色器备好数。
/// 对错只从 `phase` 来，这里不判。
public struct QZImageDesk: Sendable {
    public private(set) var board: QZImageBoard
    public private(set) var field: QZImageField
    private var phase: QZSession.Phase, refusals: Int, askedAt = 0.0, wasDragging = false
    /// 圈过一次以后就不再重新排版：错过的那几张上有旧样子。
    public private(set) var hasAnswered = false
    let context: QZContext, items: [QZItem]
    public var layout: QZImageLayout { board.layout }

    /// - ratios: 每张图的宽除以高；没下来的给 4:3，下来以后也按 4:3 裁，位置不跳。
    /// - height: 画面多高，场要盖满。
    public init(items: [QZItem], ratios: [Double], context: QZContext, height: Double, phase: QZSession.Phase) {
        self.items = items; self.context = context; self.phase = phase; refusals = context.refusals
        board = QZImageBoard(items: items, layout: QZImageLayout(ratios: ratios, context: context), look: context.look, reduced: context.reduced)
        board.isDice = context.isDice
        field = QZImageField(width: Int(context.width.rounded(.up)), height: Int(max(context.bottom, height).rounded(.up)), look: context.look, reduced: context.reduced)
    }

    // MARK: 手和时间

    public mutating func tick(_ dt: Double) -> [QZEvent] {
        guard phase != .entering else { return [] }
        board.step(dt); let events = settle(); field.step(dt, board)
        return events
    }
    public mutating func down(x: Double, y: Double) -> [QZEvent] {
        guard phase.canTouch else { return [] }
        board.down(x: x, y: y); return settle()
    }
    public mutating func move(x: Double, y: Double) -> [QZEvent] { board.move(x: x, y: y); return settle() }
    public mutating func up(cancelled: Bool = false) -> [QZEvent] { board.up(cancelled: cancelled); return settle() }
    /// 旁白：直接圈第几张。
    public mutating func choose(_ i: Int) -> [QZEvent] {
        guard phase.canTouch else { return [] }
        var events: [QZEvent] = []
        if case .wrong = phase { events.append(.touched) }
        board.choose(i); return events + settle()
    }

    /// 外壳那边变了。
    public mutating func sync(phase next: QZSession.Phase, refusals count: Int) -> [QZEvent] {
        let before = phase, isRefused = count != refusals
        phase = next; refusals = count
        guard board.isWaiting else { return [] }
        switch next {
        case let .right(verdict), let .wrong(verdict), let .ended(verdict): board.receive(verdict)
        case .unsent: board.setUnsent(true)
        case .sending: board.setUnsent(false)
        // 没收：圈自己退掉，不算错
        case .playing: if isRefused || before == .sending || before == .unsent { board.release() }
        case .entering: break
        }
        // 冷却里又交了一次：题的状态没变，只有没收的次数多了
        if isRefused, board.isWaiting, next.canTouch { board.release() }
        return settle()
    }

    private mutating func settle() -> [QZEvent] {
        field.follow(board)
        var events: [QZEvent] = []
        if board.isDragging != wasDragging {
            wasDragging = board.isDragging
            if wasDragging, case .wrong = phase { events.append(.touched) }
            events.append(.dragging(wasDragging))
        }
        for cue in board.takeCues() {
            switch cue {
            case .pen: events.append(.feel(.tick))
            case let .submit(i): askedAt = board.time; hasAnswered = true; events += [.feel(.snap), .submit(board.payload(i))]
            case .refused: events.append(.feel(.wrong))
            case .right: events.append(.feel(.right))
            case .settled: events.append(.settled)
            }
        }
        return events
    }

    // MARK: 给画面的

    public var isSettled: Bool { board.stage == .settled }
    /// 现在可以换一次排版：手没碰着，还没圈过。
    public var canRefit: Bool { board.stage == .play && !board.isDragging && !hasAnswered }
    /// 没有东西在动，慢点画就行。
    public var isQuiet: Bool {
        if board.isWaiting { return context.reduced || board.isUnsent }
        let isStill = context.reduced && board.isDemonstrating && !board.stroke.isEmpty
        return board.stage == .play && !board.isDragging && (isStill || !board.isDemonstrating && board.stroke.isEmpty) && board.lens.radius == 0 && board.touch == 0 && board.shown >= 1 && !field.isWet && field.tube == 0
    }
    public mutating func cleanField() { field.clean() }

    /// 等回执：圈慢慢呼吸；没送到：淡着不动；减弱动态：一直淡一点。看不出对错。
    public var ink: Double {
        guard board.isWaiting else { return board.ink }
        if board.isUnsent { return 0.42 }
        return context.reduced ? 0.72 : 1 - 0.19 * (1 - cos((board.time - askedAt) * 2.6))
    }
    /// 城市的灯管等回执时，一点光沿着圈一直走：电在找路，还没通。
    var spark: (at: QZPoint, tube: Double) {
        guard context.look == .cyber, board.isWaiting, !board.isUnsent, let first = board.stroke.first else { return (board.tip, field.tube) }
        if context.reduced { return (first.p, 0.6) }
        let n = board.stroke.count, along = ((board.time - askedAt) / 1.8).truncatingRemainder(dividingBy: 1) * Double(n)
        return (board.stroke[min(n - 1, max(0, Int(along)))].p, 0.75)
    }

    public func scene(tones: [QZImageTone], map: QZImageAtlasMap, height: Double, pixel: Double) -> QZImageScene {
        let camera = board.camera
        let u = min(1, max(0, (board.won - 0.1) / 0.8)), healed = u * u * (3 - 2 * u), light = spark
        let marks = board.spoiled.enumerated().map { $0.offset == board.picked && board.won > 0 ? $0.element * (1 - healed) : $0.element }
        return QZImageScene(photos: board.layout.photos, spoiled: marks, tones: tones, map: map, spots: Array(board.layout.photos.indices), field: field, time: board.time, ink: ink,
                            won: board.won, broken: board.broken, others: board.others, shown: board.shown, lens: board.lens, camera: camera, join: board.join, tip: light.at, touch: board.touch,
                            tube: light.tube, picked: board.picked, skin: context.skin, width: context.width, height: height, pixel: pixel)
    }
    /// 圈对了的那一圈，留给故事里的成品。
    public var loop: QZImageLoop? {
        guard board.stage == .right || board.stage == .settled, let i = board.picked else { return nil }
        return QZImageLoop(optionID: items[i].id, index: i, photo: board.layout.photos[i], stroke: board.stroke, reply: board.replyHeight > 0 ? board.replyHeight : nil)
    }

    // MARK: 旁白

    /// 一张图一个元素。
    public struct Voice: Identifiable, Equatable, Sendable {
        public var id: Int, label: String, value: String, frame: QZRect, isPicked: Bool
    }
    public var voices: [Voice] {
        items.indices.map { i in
            let text = items[i].text.trimmingCharacters(in: .whitespacesAndNewlines), isPicked = board.picked == i, value: String
            switch board.stage {
            case .asking where isPicked: value = board.isUnsent ? "圈着，没送到" : "圈着，等结果"
            case .wrong where isPicked: value = "圈错了"
            case .right where isPicked, .settled where isPicked: value = "圈对了"
            default: value = board.spoiled[i] > 0 ? "圈过，不是这张" : ""
            }
            return Voice(id: i, label: "第 \(i + 1) 张" + (text.isEmpty ? "" : "，" + text), value: value, frame: board.layout.photos[i].bounds, isPicked: isPicked)
        }
    }
}
