import Foundation
import SRCore

/// 宠物站哪：离屏幕右边、底边多远（点，可以是负的），多大，往下藏多少。
public struct QZPetSpot: Equatable, Sendable {
    public var right: Double, bottom: Double, scale: Double, sink: Double
    public init(right: Double = 4, bottom: Double = 0, scale: Double = 0.9, sink: Double = 46) {
        self.right = right; self.bottom = bottom; self.scale = scale; self.sink = sink
    }
    /// 150 × 159 那一格的右边离屏幕右边多远。网页的盒子绕 88% 处缩放、图在盒子里再往左 26（site/pet.css:1、:5），
    /// 所以图的右边不在盒子的右边上：换大小时脚下那一点不动。
    public var edge: Double { right + 18 + 8 * scale }
    /// 头顶在屏幕上多高（垂着头时）。原型 sad.webp 十六帧叠起来，最高处离脚底 96。
    public func headTop(screen: Double) -> Double { screen - bottom - (96 - sink) * scale }
}

/// 宠物来一趟：什么时候说、说什么、什么时候走。对和错是两种来法（原型 proto/run/src/buddy.js）。
public struct QZPetVisit: Equatable, Sendable {
    public enum Entrance: String, Equatable, Sendable {
        /// 从右边走进来，0.62 秒，匀速。
        case fromRight
        /// 从底下探出来，0.5 秒，带回弹。
        case fromBelow
    }
    /// 到了某一刻换成某个动作。
    public struct Beat: Equatable, Sendable {
        /// 从进来那一刻算，秒。
        public var at: Double, act: PetAct
        public init(at: Double, act: PetAct) { self.at = at; self.act = act }
    }
    /// `act` 永远是「现在该做的动作」：外壳到点就换它，插槽照着画就行，不用自己记时间。
    public var entrance: Entrance, spot: QZPetSpot, act: PetAct, cue: PetCue?
    /// 空就不说话。`{pet}` 已经换成名字。
    public var line: String
    /// 站定以后身子多做的那一下（kinds/*/pet.js 的 onok、onbad）。换哪张图在 `beats` 里，这里只管跳、压扁、翻面。
    public enum Move: Equatable, Sendable {
        case none
        /// 连跳两下。
        case hops
        /// 选择：像句子一样被压扁，再弹起来。
        case press
        /// 选图：原地转一圈，方向和玩家画的圈一样。
        case spin(clockwise: Bool)
        /// 分类答错：帮着拽两下。
        case tug
    }
    public var move = Move.none
    /// 那一下从进来以后第几秒开始算。
    public var moveAt: Double { if case .tug = move { 0 } else { sayAt } }
    /// 从进来那一刻算：几秒后说、说多久、几秒后走（nil 不走，一直陪到点「继续」）。
    public var sayAt: Double, saySeconds: Double, leaveAt: Double?
    /// 站在「继续」右边时，气泡的下沿离屏幕底边多远。
    public var bubbleBottom: Double?
    /// 那时候气泡最宽多少。
    public var bubbleWidth = 327.0
    /// 点它就给提示。
    public var offersHint: Bool
    /// 「继续」要让开右边。
    public var asideButton: Bool
    /// 进来以后还要换哪些动作，按时间排好。外壳照它改 `act`；减弱动态时是空的。
    public var beats: [Beat] = []
    /// 玩家把工具拿回去再动手，它就不垂头了，抬起来看着。只有排序有，底下没地方、只露一点头的时候也没有。
    public var canLookUp = false
    /// 哪种题、是不是圆形句号：气泡照它换样子。外壳放它进来时填。
    public var kind = QZKind.choice, isDot = false
    /// 底下放不下气泡，这句话贴到「提示」旁边。
    public var besideHint = false
    /// 屏幕多宽：气泡再宽也不出去。外壳放它进来时填。
    public var screen = 390.0

    /// 抬头。抬过了、没有这回事就返回 false。
    public mutating func lookUp() -> Bool {
        guard canLookUp, act == .sad else { return false }
        act = .idle; canLookUp = false
        return true
    }
}

public enum QZShellPet {
    public static let hintLine = "我闻到一条线索"
    public static let lastHeartLine = "HP 只剩 1 了，慢慢来。"
    /// 工具拿回去以后多久抬头（kinds/order/pet.js:15，每 0.1 秒看一眼）。换了图头就起来，前后约 0.2 秒。
    public static let lookUpDelay = 0.1
    /// 底下不够这么高就缩小；缩到多小（kinds/match/pet.js:10、pet.css:2）。
    public static let tightRoom = 46.0, tightScale = 0.54

    /// 走进来以后一件一件做什么（buddy.js:20、kinds/match/pet.js:12）：走 0.7 秒，站定，等到 `sayAt` 欢呼或点头，做完站着。
    /// 连线还多一下：欢呼完转过身，背对着看合好的那一整张 1.3 秒，再转回来。
    /// 选图一次就圈对：欢呼到 1.25 秒，原地转一圈，每张 0.105 秒（kinds/image/pet.js）。
    static let spin: [PetAct] = [.walkf, .walk, .walks, .walkq, .walkb, .walkq, .walks, .walk, .walkf]
    static func move(_ kind: QZKind, first: Bool, clockwise: Bool) -> QZPetVisit.Move {
        guard first else { return .none }
        return switch kind { case .image: .spin(clockwise: clockwise); case .choice: .press; case .story: .none; default: .hops }
    }
    static func beats(_ kind: QZKind, first: Bool, sayAt: Double) -> [QZPetVisit.Beat] {
        let long: Double = first ? 2.6 : 1.7
        var out: [QZPetVisit.Beat] = sayAt > 0.7 ? [QZPetVisit.Beat(at: 0.7, act: .idle)] : []
        if kind == .image, first {
            out.append(QZPetVisit.Beat(at: sayAt, act: .cheer))
            out += spin.enumerated().map { QZPetVisit.Beat(at: sayAt + 1.25 + Double($0.offset) * 0.105, act: $0.element) }
            return out + [QZPetVisit.Beat(at: sayAt + 1.25 + Double(spin.count) * 0.105, act: .idle)]
        }
        out += [QZPetVisit.Beat(at: sayAt, act: first ? .cheer : .talk), QZPetVisit.Beat(at: sayAt + long, act: .idle)]
        if kind == .match { out += [QZPetVisit.Beat(at: sayAt + long + 0.1, act: .walkq), QZPetVisit.Beat(at: sayAt + long + 1.4, act: .idle)] }
        return out
    }

    /// 题整块让过位、或者底下本来就挤：宠物不盖住最后一行字。底下不够 46 点先缩到 0.54，还碰着就再往下藏。
    /// `lowest` 是最下面一行字的底边。
    public static func clear(_ spot: QZPetSpot, lowest: Double, screen: Double) -> QZPetSpot {
        var s = spot
        if screen - lowest < tightRoom { s.scale = min(s.scale, tightScale); s.bottom = min(s.bottom, 0) }
        let over = lowest - s.headTop(screen: screen)
        if over > 0 { s.sink += over / s.scale }
        return s
    }
    /// 答错时站哪。`box` 是题这一块现在的上下沿，`shift` 是外壳让它挪了多少；没让过的，除了连线都照各题自己说的；
    /// 分类在小屏上最后一句会伸到它头上，也查一遍（网页那么高的屏碰不着，不变）。
    /// 选字的宠物站在字块盘上，盘挪了、缩了它跟着。
    public static func placed(_ spot: QZPetSpot, _ kind: QZKind, box: QZShellYield.Box?, shift: QZShellYield, screen: Double) -> QZPetSpot {
        guard let box, shift != QZShellYield() || kind == .match || kind == .sorting else { return spot }
        if kind == .spell {
            var s = spot
            s.bottom = (screen - shift.place(screen - spot.bottom, in: box)).rounded(); s.scale *= shift.scale
            return s
        }
        // 连线：大小只看最后那行字离底边多远
        return clear(kind == .match ? QZPetSpot() : spot, lowest: shift.place(box.lowest, in: box), screen: screen)
    }

    /// 句号最底下那个圆跟着题的下沿走，宠物跟着屏幕底走。原型里两者差 44 点；没有底部横条的小屏只差 20，宠物也要跟着低 24，不然压住圆。
    /// `bottom` 是题的下沿（`QZContext.bottom`）。
    public static func lowered(_ spot: QZPetSpot, screen: Double, bottom: Double) -> QZPetSpot {
        var s = spot
        s.bottom += min(0, screen - bottom - 44)
        return s
    }

    /// 一句话停多久：看得完，最短 2.6 秒。
    static func reading(_ line: String) -> Double { max(2.6, 1.7 + Double(line.count) * 0.09) }

    /// 答错。`hearts` 是扣完还剩几颗：0 不来（恢复球那一场里见），nil 是没有生命这回事。
    /// `misses` 是这一次打开以后第几次错，`turn` 是这种台词轮到第几句。
    public static func wrong(_ cue: QZPetCue, spot: QZPetSpot, pet: Pet, hearts: Int?, misses: Int, canHint: Bool, turn: Int, canLookUp: Bool = false, tugs: Bool = false) -> QZPetVisit? {
        if let hearts, hearts < 1 { return nil }
        let hint = misses > 1 && canHint
        guard hint || !cue.wrong.isEmpty else { return nil }
        let line: String = hint ? hintLine : hearts == 1 ? lastHeartLine : cue.wrong[turn % cue.wrong.count]
        let said = pet.fill(line), say = hint ? 6.7 : reading(said)
        var visit = QZPetVisit(entrance: .fromBelow, spot: spot, act: .sad, cue: .wrong(hpLeft: hearts ?? 5, times: misses), line: said,
                               sayAt: 0, saySeconds: say, leaveAt: hint ? 7 : say + 0.5, offersHint: hint, asideButton: false, canLookUp: canLookUp)
        if tugs, !hint, hearts != 1 { visit.move = .tug }
        return visit
    }

    /// 答对：走进来站在「继续」上面；回复太长就缩小，站到按钮右边。`replyBottom` 是回应最后一行的底边，没有就是 nil。
    public static func right(_ kind: QZKind, _ cue: QZPetCue, pet: Pet, first: Bool, replyBottom: Double?, layout: QZShellLayout, turn: Int, clockwise: Bool = true, reduced: Bool = false, textScale: Double = 1, hasTable: Bool = false) -> QZPetVisit {
        let drop = layout.buttonTop - 748
        let y = replyBottom.map { min(732, $0 - drop) } ?? 560
        let size = max(0.5, min(0.92, (740 - y) / 150)), room = size > 0.7
        let scale = room ? size : 0.5
        let base = layout.buttonBottom - 44
        let spot = QZPetSpot(right: 4, bottom: base + (room ? 96 - scale * 9 : 40), scale: scale, sink: 0)
        let lines = first ? cue.right : cue.rightAfterMiss
        let line = lines.isEmpty ? "" : lines[turn % lines.count]
        // 排序：试过才对的，不用等星星落下，早一点说。
        let wait = kind == .order && !first ? 0.8 : cue.waitRight
        var visit = QZPetVisit(entrance: .fromRight, spot: spot, act: !reduced ? .walk : first ? .cheer : .talk,
                          cue: .right(first: first), line: pet.fill(line),
                          sayAt: wait, saySeconds: first ? 2.6 : 2.2, leaveAt: nil, offersHint: false, asideButton: !room,
                          beats: reduced ? [] : beats(kind, first: first, sayAt: wait))
        if !reduced { visit.move = move(kind, first: first, clockwise: clockwise) }
        // 证据表没有被压扁的句子，照别的题跳两下
        if hasTable, visit.move == .press { visit.move = .hops }
        if !room {
            visit.bubbleBottom = QZPetBubble.above(visit.line, base: base, replyBottom: replyBottom, layout: layout, scale: textScale)
            visit.bubbleWidth = QZPetBubble.lowWidth(layout)
            if visit.bubbleBottom == nil { visit.line = "" }
        }
        return visit
    }

    /// 剧情选择写完：不说话、不欢呼，找一块头顶空着的地方走过去，低头闻闻刚写的字。没地方站就不来。
    /// `lines` 是屏幕上要读的每一行字：写过的几句（`written`）和回应（`replies`）。
    public static func story(_ cue: QZPetCue, lines: [QZRect], layout: QZShellLayout, reduced: Bool = false) -> QZPetVisit? {
        guard let spot = QZStoryPet.floor(lines: lines, width: layout.width, height: layout.height, button: layout.buttonTop) else { return nil }
        return QZPetVisit(entrance: .fromRight, spot: spot, act: reduced ? .idle : .walk, cue: nil, line: "", sayAt: cue.waitRight, saySeconds: 0, leaveAt: nil, offersHint: false, asideButton: false,
                          beats: reduced ? [] : [.init(at: 1.15, act: .sniff), .init(at: 2.75, act: .idle)])
    }

    /// 写过的几句停好以后每一行在哪，四周多留 6 点（原型 floor()）。`place` 是成品停的地方，成品的上沿对着 `keep.top`。
    public static func written(_ keep: QZStoryKeep, place: QZShellLayout.Reading) -> [QZRect] {
        let k = place.scale
        return keep.scene.runs.flatMap { run in
            run.lines.map { line in
                QZRect(x: place.x + run.x * k - 6, y: place.y + (line.y - keep.top) * k - 6, width: line.width * k + 12, height: run.lineHeight * k + 12)
            }
        }
    }

    /// 回应每一行字在哪。原型量的是字，不是行，所以上下各收掉补出来的那一点。`room` 是回应能露出来多高。
    public static func replies(_ lines: [String], top: Double, room: Double, layout: QZShellLayout, scale: Double = 1) -> [QZRect] {
        let type = QZShellType.reply, size = type.size * scale, line = type.line(scale), tall = size * 1.2
        func measure(_ text: String) -> Double { text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * size } }
        var y = top, out: [QZRect] = []
        for text in lines {
            for row in QZText.wrap(text, layout.width - QZShellLayout.side * 2, measure) {
                if y + line <= top + room + 1 { out.append(QZRect(x: QZShellLayout.side, y: y + (line - tall) / 2, width: measure(row), height: tall)) }
                y += line
            }
            y += QZShellType.replyGap
        }
        return out
    }

    /// 答对以后几秒进来。剧情选择等字都显出来再慢慢走进来，其他题马上来。
    public static func rightDelay(_ kind: QZKind, replyLines: Int, reduced: Bool) -> Double {
        kind == .story && !reduced ? 1.05 + 0.28 * Double(max(0, replyLines - 1)) : 0
    }
}
