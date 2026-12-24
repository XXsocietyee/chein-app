import Foundation
import SRCore
import SRSkins

// 竹简画成什么样：颜色、拼图的摆法、每一帧给着色器的数。照 kinds/choice/kind.js 的 build、draw、verdict。
// 规则和弹簧在 ChoiceBambooStack.swift，这里只读它。

/// 着色器要的颜色（原型 `G.col`、`--rc`）。
public struct QZChoiceBambooInk: Equatable, Sendable {
    public var ground: RGBA, deep: RGBA, glow: RGBA, sheet: RGBA, wire: RGBA
    /// 坏了以后写回应的颜色。
    public var reply: RGBA

    public init(_ skin: Skin) {
        let bg = skin.ground, light = skin.isLight
        ground = bg; deep = skin.deep
        glow = skin.look == .cyber ? skin.neon : skin.gold
        wire = skin.look == .cyber ? RGBA(0x7fd4ff) : skin.gold
        switch skin.look {
        case .paper: sheet = light ? bg.mixed(RGBA(0xfffdf4), 0.62) : bg.mixed(RGBA(0xffffff), 0.10); reply = skin.deep
        case .stardust: sheet = RGBA(0xf6f4ee).mixed(bg, light ? 0 : 0.05); reply = RGBA(0x1c1a18)
        case .cyber: sheet = RGBA(0x101219).mixed(light ? RGBA(0x2a2c36) : bg, 0.3); reply = RGBA(0xb9bfca)
        case .survival: sheet = RGBA(0x101219).mixed(light ? RGBA(0x2a2c36) : bg, 0.3); reply = skin.deep
        }
    }
}

/// 一张灰图里各块放哪（像素）。左上两块噪点（四边各多一圈，头尾才接得上），下面是一点 `density` 个像素的字，再下面是字的两圈晕，并排。
public struct QZChoiceBambooMap: Equatable, Sendable {
    public struct Line: Equatable, Sendable {
        public var text: String, font: QZChoiceBambooFont
        /// 从这一块的左上角算，点。
        public var x: Double, baseline: Double
    }
    /// 材料画在两倍的点上（原型的坐标）：纹路、刻痕、阴影按它算，不跟屏幕变。只有字那一块跟屏幕，见 `density`。
    public static let scale = 2.0, grain = 512
    /// 字一点画几个像素，三倍屏就是 3。着色器自己从 `glowY - inkY` 看得出来。
    public let density: Int
    /// 画布有多大，两倍的点。
    public let pageWidth: Int, pageHeight: Int
    /// 画布从屏幕的哪个高度起、多宽多高（点）。
    public let origin: Double, width: Double, height: Double
    public let inkWidth: Int, inkHeight: Int, glowWidth: Int, glowHeight: Int
    public let imageWidth: Int, imageHeight: Int
    public let inkY: Int, glowY: Int
    public let lines: [Line]

    /// `left`：左对齐时字从哪起。`density`：屏幕的倍数。
    public init(layout: QZChoiceBambooLayout, context: QZContext, left: Double = 44, density: Int = 2) {
        let from = ((layout.slats.first?.top ?? context.top) - QZChoiceBambooLayout.cap - 26).rounded(.down)
        origin = from; width = context.width
        height = max(1, (context.bottom + 44 - from).rounded(.up))
        self.density = max(1, density)
        pageWidth = Int((width * Self.scale).rounded(.up)); pageHeight = Int((height * Self.scale).rounded(.up))
        inkWidth = Int((width * Double(self.density)).rounded(.up)); inkHeight = Int((height * Double(self.density)).rounded(.up))
        let cell = self.density * 2
        glowWidth = inkWidth / cell; glowHeight = (inkHeight + cell - 1) / cell
        inkY = Self.grain + 3; glowY = inkY + inkHeight + 1
        imageWidth = max((Self.grain + 2) * 2, inkWidth); imageHeight = glowY + glowHeight
        var all: [Line] = []
        for slat in layout.slats {
            var y = slat.top + slat.extent / 2 - slat.height / 2 - from
            for line in slat.lines {
                let x: Double = layout.centered ? (context.width - line.width) / 2 : left
                all.append(Line(text: line.text, font: line.font, x: x, baseline: y + line.height * (line.font.big ? 0.80 : 0.74)))
                y += line.height
            }
        }
        lines = all
    }

    /// 字的两圈晕：缩到一格 2 点，糊两次。哪种屏幕都是这么大，晕才一样宽。
    public static func glows(_ ink: [UInt8], width: Int, height: Int, density: Int = 2) -> (near: [UInt8], far: [UInt8]) {
        let k = max(1, density) * 2, w = width / k, h = (height + k - 1) / k, full = Float(k * k * 255)
        var a = [Float](repeating: 0, count: w * h)
        for y in 0..<h {
            for x in 0..<w {
                var sum = 0
                for v in 0..<k {
                    let row = min(height - 1, y * k + v) * width + x * k
                    for u in 0..<k { sum += Int(ink[row + u]) }
                }
                a[y * w + x] = Float(sum) / full
            }
        }
        let near = blur(a, w, h, 2), far = blur(near, w, h, 8)
        return (near.map { UInt8(min(255, $0 * 330)) }, far.map { UInt8(min(255, $0 * 480)) })
    }

    /// 横竖各取一遍平均，走两轮（kit/mat.js 的 blur）。
    static func blur(_ from: [Float], _ w: Int, _ h: Int, _ r: Int) -> [Float] {
        guard w > 0, h > 0 else { return from }
        var a = from, b = from
        let k = Float(2 * r + 1)
        for _ in 0..<2 {
            for y in 0..<h {
                var s: Float = 0
                for x in -r...r { s += a[y * w + min(w - 1, max(0, x))] }
                for x in 0..<w {
                    b[y * w + x] = max(0, s / k)
                    s += a[y * w + min(w - 1, x + r + 1)] - a[y * w + max(0, x - r)]
                }
            }
            for x in 0..<w {
                var s: Float = 0
                for y in -r...r { s += b[min(h - 1, max(0, y)) * w + x] }
                for y in 0..<h {
                    a[y * w + x] = max(0, s / k)
                    s += b[min(h - 1, y + r + 1) * w + x] - b[max(0, y - r) * w + x]
                }
            }
        }
        return a
    }
}

/// 跟着 `QZChoiceBambooStack` 走，记下它没记的几样：显出来多少、金子灌到哪、压垮的那一下、等结果时一起一伏、水纹。
public struct QZChoiceBambooFrame: Equatable, Sendable {
    public struct Drop: Equatable, Sendable { public var x: Double, y: Double, born: Double, strength: Double }
    public static let count = 120
    let look: Look, reduced: Bool
    public private(set) var drops: [Drop] = []
    public private(set) var stage: QZChoiceBambooStack.Stage
    /// 等结果时压得更重一点再松一点，0…1。
    public private(set) var pulse = 0.0
    private var since: Double, time: Double, isWhole: Bool, waited = 0.0
    private var replyAt: [Int: Double] = [:]

    public init(stack: QZChoiceBambooStack) {
        look = stack.look; reduced = stack.reduced
        stage = stack.stage; since = stack.time; time = stack.time
        isWhole = stack.reduced
    }

    /// 手碰上来：不等它慢慢显出来了。
    public mutating func touched() { isWhole = true }

    public mutating func ripple(x: Double, y: Double, strength: Double) {
        guard look == .stardust, !reduced else { return }
        drops.append(Drop(x: x, y: y, born: time, strength: strength))
        if drops.count > 8 { drops.removeFirst() }
    }

    /// 每走一步 `stack.step` 之后调一次。
    public mutating func follow(_ stack: QZChoiceBambooStack, dt: Double, isUnsent: Bool) {
        time = stack.time
        if stack.stage != stage { stage = stack.stage; since = time }
        let isWaiting = stage == .hold && !isUnsent && time - since > 0.62
        waited = isWaiting ? waited + dt : 0
        let goal: Double = !isWaiting ? 0 : reduced ? 0.5 : 0.5 - 0.5 * cos(waited * 2.6)
        pulse = reduced ? goal : pulse + (goal - pulse) * min(1, dt * 9)
        for i in stack.slats.indices where stack.slats[i].fail >= 0.86 && replyAt[i] == nil { replyAt[i] = time }
        drops.removeAll { time - $0.born > 3 }
    }

    private var age: Double { time - since }
    /// 水、金、电走到几成。
    public var spread: Double {
        switch stage {
        case .win: min(1, max(0, age / (reduced ? 0.02 : look == .cyber ? 1.0 : 1.35)))
        case .done: 1
        default: 0
        }
    }
    /// 压垮的那一下：墨挤出来、火花、反光。
    public var burst: Double {
        switch stage {
        case .crush: return min(1, max(0, age / 0.12))
        case .open:
            let t = min(1, max(0, age / 0.5))
            return 1 - t * t * (3 - 2 * t)
        default: return 0
        }
    }
    public var shown: Double { isWhole ? 1 : min(1, max(0, time / (look == .stardust ? 1.5 : 0.8))) }

    /// 坏了的那一条，回应显出来多少。
    public func replyOpacity(_ index: Int, _ stack: QZChoiceBambooStack) -> Double {
        guard let at = replyAt[index], stack.slats.indices.contains(index) else { return 0 }
        let come = reduced ? 1 : min(1, max(0, (time - at) / 0.7)), room = max(0, 1 - stack.slats[index].squash * 5)
        let leave: Double = stage == .win ? max(0, 1 - age / 0.3) : stage == .done ? 0 : 1
        return come * room * leave
    }

    /// 等结果时往上加多少：纸压得更深，灯更亮。
    private var press: Double {
        switch look {
        case .paper: 1.4 * pulse
        case .survival: 0.6 * pulse
        case .cyber: 0.3 * pulse
        case .stardust: 0
        }
    }

    /// 着色器的 120 个数。0…1 画布多大；2…5 整叠的框；6…7 上下两道缝；8 时间；9 显出来多少；10 浅底；11 字多大；12 走到几成；
    /// 13 压了几成；14 掉灰；15…17 字放大多少、绕哪放大、压垮的一下；18…23 灰图的摆法；24 起每层在哪；56 起每层怎样；88 起水纹（只有相纸用；多选的纸和灯箱用来放每根抽出来多远）。全是两倍的点。
    public func values(_ stack: QZChoiceBambooStack, layout: QZChoiceBambooLayout, map: QZChoiceBambooMap, light: Bool) -> [Float] {
        let d = QZChoiceBambooMap.scale, n = stack.slats.count, cap = QZChoiceBambooLayout.cap
        var u = [Double](repeating: 0, count: Self.count)
        guard n > 0, n <= 6 else { return u.map { Float($0) } }
        func y(_ v: Double) -> Double { (v - map.origin) * d }
        // 等结果时别的层再往它身上压一点、松一点
        let held = stack.chosen ?? 0, dip = stack.chosen == nil ? 0 : pulse * stack.slats[held].height * 0.035
        let jaws = stack.jaws, size = layout.slats[0].lines.first?.font.size ?? 20, isIntro = stage == .intro
        u[0] = Double(map.pageWidth); u[1] = Double(map.pageHeight)
        u[2] = 12 * d; u[3] = y(stack.top + dip); u[4] = (map.width - 24) * d; u[5] = (stack.bottom - stack.top - dip * 2) * d
        u[6] = y(jaws.upper + dip); u[7] = y(jaws.lower - dip)
        u[8] = reduced ? 0 : time; u[9] = shown; u[10] = light ? 1 : 0; u[11] = min(1, max(0, (size - 12) / 24))
        u[12] = spread; u[13] = isIntro ? 0 : stack.progress + press; u[14] = min(1, stack.glow)
        u[15] = stack.textScale; u[16] = (layout.centered ? map.width / 2 : 44) * d; u[17] = burst
        u[18] = Double(map.imageWidth); u[19] = Double(map.imageHeight); u[20] = Double(map.inkY); u[21] = Double(map.glowY)
        u[22] = Double(map.glowWidth); u[23] = Double(map.glowHeight)
        let standing = stack.standing
        for (i, s) in stack.slats.enumerated() {
            let a = 24 + i * 4, b = 56 + i * 4
            u[a] = y(s.top + (i <= held ? dip : -dip)); u[a + 1] = y(s.top + s.height + (i < held ? dip : -dip)); u[a + 2] = y(s.home); u[a + 3] = s.extent * d
            u[b] = min(1, s.squash); u[b + 1] = s.fail; u[b + 2] = s.win
            u[b + 3] = standing == i ? stack.progress * (1 + pulse) : 0
        }
        // 两头各一层废的
        let first = stack.slats[0], last = stack.slats[n - 1], end = last.top + last.height
        for (k, edge) in [(first.top - cap + dip, first.top + dip), (end - dip, end + cap - dip)].enumerated() {
            let a = 24 + (n + k) * 4
            u[a] = y(edge.0); u[a + 1] = y(edge.1); u[a + 3] = cap * d
            u[a + 32] = 2
        }
        for (i, drop) in drops.prefix(8).enumerated() {
            let a = 88 + i * 4
            u[a] = drop.x * d; u[a + 1] = y(drop.y); u[a + 2] = drop.born; u[a + 3] = drop.strength
        }
        return u.map { Float($0) }
    }
}

public extension QZChoiceBambooStack {
    /// 把服务器说过不对的那几句先坏在原地：屏幕换了大小要重新摆一叠时用，不演。
    mutating func restore(broken: [(index: Int, reply: String)]) {
        for _ in 0..<200 where stage == .intro { step(0.05) }
        for item in broken where slats.indices.contains(item.index) {
            choose(item.index)
            for _ in 0..<200 {
                step(0.05)
                if stage == .hold { receive(QZVerdict(.wrong, reply: item.reply)) }
                if stage == .free { break }
            }
        }
        _ = takeCues()
    }

    /// 服务器说对以后停住的样子，不演。`layout` 和这一叠是同一份。
    static func finished(_ index: Int, layout: QZChoiceBambooLayout, look: Look) -> QZChoiceBambooStack {
        var stack = QZChoiceBambooStack(layout: layout, look: look, reduced: true)
        stack.choose(index)
        for _ in 0..<200 where stack.stage != .done {
            stack.step(0.05)
            if stack.stage == .hold { stack.receive(QZVerdict(.right)) }
        }
        _ = stack.takeCues()
        return stack
    }
}

/// 飞回故事的那一张四边留多少（原型 end()）：影子和光要留住。
public enum QZChoiceBambooCrop {
    public static func margin(_ look: Look) -> Double {
        switch look {
        case .paper, .stardust: 18
        case .survival: 8
        case .cyber: 20
        }
    }
}

public enum QZChoiceBambooPet {
    public static let cue = QZPetCue(right: ["我也想选它！", "嘿，跟我想的一样。", "就是它，我刚要说。"], rightAfterMiss: ["这回选稳了。", "绕了一圈，找着了。"],
                                     wrong: ["它装得真像。", "我差点也信了。", "少一个，更好挑了。"], waitRight: 1.3, waitWrong: 1.8)
    /// 答错时低着身子站在右下角，不碰最后一项。
    public static let spot = QZPetSpot(right: 4, bottom: -6)
}

/// 旁白念的话。只说玩家做了什么、服务器说了什么。
public enum QZChoiceBambooVoice {
    public static func state(_ index: Int, _ stack: QZChoiceBambooStack, isUnsent: Bool) -> String {
        guard stack.slats.indices.contains(index) else { return "" }
        let slat = stack.slats[index]
        if slat.isBroken { return slat.reply.isEmpty ? "不对，不能再选" : "不对，不能再选。" + slat.reply }
        guard stack.chosen == index else { return "" }
        switch stack.stage {
        case .fall, .hold: return isUnsent ? "没送到，还压着" : "选了这句，等结果"
        case .crush, .open: return "不对"
        case .win, .done: return "对了"
        case .intro, .free, .over: return ""
        }
    }
}
