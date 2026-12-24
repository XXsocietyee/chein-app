import Foundation
import SRCore
import SRSkins

/// 没看过的样子按这张图自己的明暗来提：最暗、最亮、弯度。照 kind.js 的 tone。
public struct QZImageTone: Equatable, Sendable {
    public var low: Double, high: Double, gamma: Double
    public init(low: Double = 0, high: Double = 1, gamma: Double = 1) { self.low = low; self.high = high; self.gamma = gamma }
    /// - lights: 缩成 48 见方以后每一格的明暗，0 到 1。
    public init(lights: [Double]) {
        guard lights.count > 1 else { self.init(); return }
        let a = lights.sorted(), n = Double(a.count)
        var lo = a[Int(n * 0.02)], hi = a[Int(n * 0.98)], middle = a[a.count / 2]
        if hi - lo < 0.12 { lo = max(0, middle - 0.06); hi = lo + 0.12 }
        middle = min(0.9, max(0.06, (middle - lo) / (hi - lo)))
        self.init(low: lo, high: hi, gamma: min(1.7, max(0.45, log(0.46) / log(middle))))
    }
}

/// 几张图拼成一张，下面接两块噪点。照 kind.js 的图集：两张以内一列，再多两列。
public struct QZImageAtlasMap: Equatable, Sendable {
    public static let noise = QZImageGrain.side + 2
    /// 图片周围多画一圈，取边上的点不会漏底。
    public static let bleed = 10.0
    public var photos: [QZRect], width: Int, height: Int
    public var noiseY: Int { height - QZImageAtlasMap.noise }

    public init(ratios: [Double], side: Int = 2048) {
        let n = max(1, ratios.count), columns = n <= 2 ? 1 : 2, rows = (n + columns - 1) / columns
        width = max(side, QZImageAtlasMap.noise * 2)
        let cw = Double(side / columns), ch = Double(side / rows)
        photos = ratios.enumerated().map { i, ar in
            let h = min((cw - 24) / ar, ch - 24)
            return QZRect(x: Double(i % columns) * cw + 12, y: Double(i / columns) * ch + 12, width: h * ar, height: h)
        }
        // 只有一张时，下面空着的不要
        let used = n == 1 ? Int(((photos.first?.height ?? 0) + 24).rounded(.up)) : side
        height = used + QZImageAtlasMap.noise
    }
}

/// 着色器的数怎么排。位置和 QZImage.metal 开头那一串 #define 对着。
public struct QZImageScene: Equatable, Sendable {
    static let first = 36, each = 13
    public private(set) var values: [Float]

    /// - alone: 只画圈着的那一张（留在故事里的成品）。
    init(photos: [QZImageLayout.Photo], spoiled: [Double], tones: [QZImageTone], map: QZImageAtlasMap, spots: [Int], field: QZImageField,
         time: Double, ink: Double, won: Double, broken: Double, others: Double, shown: Double, lens: QZImageBoard.Lens, camera: QZImageBoard.Camera,
         join: QZPoint, tip: QZPoint, touch: Double, tube: Double, picked: Int?, skin: Skin, width: Double, height: Double, pixel: Double) {
        var v = [Double](repeating: 0, count: QZImageScene.first + photos.count * QZImageScene.each)
        let clocks: [Double] = [time.truncatingRemainder(dividingBy: 600), max(0, ink), won, broken, others, shown]
        let glass: [Double] = [lens.x, lens.y, lens.atY, lens.radius, camera.x, camera.y, camera.zoom, lens.atX]
        let marks: [Double] = [join.x, join.y, tip.x, tip.y, touch, Double(picked ?? -1), tube, skin.isLight ? 1 : 0]
        let sheet: [Double] = [field.originX, field.originY, Double(field.width), Double(field.height), width / 2, height / 2]
        let art: [Double] = [Double(map.width), Double(map.height), Double(map.noiseY), pixel, Double(photos.count)]
        let head: [Double] = clocks + glass + marks + sheet + art
        for i in head.indices { v[i] = head[i] }
        let w = Double(map.width), h = Double(map.height)
        for (i, p) in photos.enumerated() {
            let k = QZImageScene.first + i * QZImageScene.each, s = spots[i]
            guard map.photos.indices.contains(s) else { continue }
            let r = map.photos[s], tone = tones.indices.contains(s) ? tones[s] : QZImageTone()
            let one: [Double] = [p.x, p.y, p.halfWidth, p.halfHeight, r.x / w, r.y / h, r.width / w, r.height / h, p.tilt, spoiled[i], tone.gamma, tone.low, tone.high]
            for j in one.indices { v[k + j] = one[j] }
        }
        values = v.map { Float($0) }
    }

    /// 图还没下来时垫在下面的灰：底色往字色走一半不到。
    public static func blank(_ skin: Skin) -> RGBA { skin.ground.mixed(skin.ink, 0.47) }

    /// 笔的颜色：主题强调色；和底色太近就换成金色。照 kind.js 的 pen。
    public static func pen(_ skin: Skin) -> RGBA {
        switch skin.look {
        case .cyber: return skin.neon
        case .survival: return skin.accent
        case .stardust: if skin.isLight { return RGBA(0xD8371E) }
        case .paper: if skin.isLight, skin.accent.r * 0.3 + skin.accent.g * 0.59 + skin.accent.b * 0.11 < 0.2 { return RGBA(0xA8321F) }
        }
        let a = skin.accent, b = skin.ground, far = abs(a.r - b.r) + abs(a.g - b.g) + abs(a.b - b.b)
        return far * 255 < 150 ? skin.gold : a
    }
}

/// 圈出来的那一张：玩家自己的笔迹、当时图摆在哪。留在故事里的成品靠它画得和做题时一样。
public struct QZImageLoop: Codable, Equatable, Sendable {
    public var optionID: String, index: Int, x: Double, y: Double, halfWidth: Double, halfHeight: Double, tilt: Double
    /// 一个点三个数：横、竖、粗细。
    public var dots: [Double]
    /// 圈对时那句回应大概多高，图停在哪、多大都跟着它。以前存的没有这一项。
    public var reply: Double?

    public init(optionID: String, index: Int, photo: QZImageLayout.Photo, stroke: [QZLoop.Dot], reply: Double? = nil) {
        self.reply = reply
        self.optionID = optionID; self.index = index; x = photo.x; y = photo.y; halfWidth = photo.halfWidth; halfHeight = photo.halfHeight; tilt = photo.tilt
        dots = stroke.flatMap { [$0.x, $0.y, $0.r].map { ($0 * 100).rounded() / 100 } }
    }
    public var photo: QZImageLayout.Photo { .init(x: x, y: y, halfWidth: halfWidth, halfHeight: halfHeight, tilt: tilt) }
    public var stroke: [QZLoop.Dot] { stride(from: 0, to: dots.count - 2, by: 3).map { QZLoop.Dot(dots[$0], dots[$0 + 1], dots[$0 + 2]) } }
    /// 屏幕上看是不是顺时针画的（竖着往下是正的，绕出来的面积也是正的）。
    public var isClockwise: Bool {
        let all = stroke
        return all.indices.reduce(0.0) { sum, i in let a = all[i], b = all[(i + 1) % all.count]; return sum + a.x * b.y - b.x * a.y } > 0
    }
    /// 存坏了的不用。
    public var isSound: Bool { halfWidth > 1 && halfHeight > 1 && dots.count >= 9 && (dots + [x, y, halfWidth, halfHeight, tilt]).allSatisfy(\.isFinite) && index >= 0 && index < 64 }
}

/// 留在故事里的那件：一张图、一个圈，四边化开。静态。
public struct QZImageStill: Equatable, Sendable {
    /// 图和圈以外多留多少，边上化开多宽。照 kind.js 的 finish。
    public static let margin = 12.0, fade = 16.0
    public let loop: QZImageLoop, width: Double, height: Double, camera: QZImageBoard.Camera
    /// 左右从哪开始化开。
    public let inset: Double
    public private(set) var field: QZImageField

    /// 推近以后多大、停在哪（kind.js 的 frame0）：有回应就贴着上沿，给回应让出地方；没有就在正中。`bottom` 是题能画到哪。
    static func frame(_ photo: QZImageLayout.Photo, _ stroke: [QZLoop.Dot], width: Double, bottom: Double, reply: Double) -> (box: QZRect, zoom: Double, top: Double) {
        let b = photo.bounds
        var x0 = b.x - 6, y0 = b.y - 6, x1 = b.x + b.width + 6, y1 = b.y + b.height + 6
        for p in stroke { x0 = min(x0, p.x - 5); x1 = max(x1, p.x + 5); y0 = min(y0, p.y - 5); y1 = max(y1, p.y + 5) }
        let w = x1 - x0, h = y1 - y0, low = bottom - 78, roof = max(100, low - 616), room = low - roof - (reply > 0 ? reply + 28 : 0)
        let zoom = max(0.3, min((width - 36) / w, min(460, room) / h, 2.6))
        return (QZRect(x: x0, y: y0, width: w, height: h), zoom, reply > 0 ? roof : max(roof, (roof + low - h * zoom) / 2))
    }
    /// 回应大概多高：照网页按字数估，一行 330 宽、28.4 高，每段多 9。没有字是 0。
    static func replyHeight(_ text: String) -> Double {
        QZShellTime.replyLines(text).reduce(0) { $0 + (Double($1.count) * 16.6 / 330).rounded(.up) * 28.4 + 9 }
    }
    /// 成品在屏幕上的那一块，边上多留 `margin`。做题时停在这里，外壳就从这里接过去。
    public static func place(_ loop: QZImageLoop, context: QZContext) -> QZRect {
        let f = frame(loop.photo, loop.stroke, width: context.width, bottom: context.bottom, reply: loop.reply ?? 0)
        let w = f.box.width * f.zoom, h = f.box.height * f.zoom
        return QZRect(x: (context.width - w) / 2 - margin, y: f.top - margin, width: w + margin * 2, height: h + margin * 2)
    }

    public init(_ loop: QZImageLoop, context: QZContext) {
        self.loop = loop; width = context.width
        let stroke = loop.stroke, f = QZImageStill.frame(loop.photo, stroke, width: context.width, bottom: context.bottom, reply: loop.reply ?? 0)
        height = f.box.height * f.zoom + QZImageStill.margin * 2
        let left = (width - f.box.width * f.zoom) / 2
        camera = .init(x: left - f.box.x * f.zoom, y: QZImageStill.margin - f.box.y * f.zoom, zoom: f.zoom)
        inset = max(0, left - QZImageStill.margin)
        let around = 24.0
        field = QZImageField(originX: (f.box.x - around).rounded(.down), originY: (f.box.y - around).rounded(.down), width: Int((f.box.width + around * 2).rounded(.up)), height: Int((f.box.height + around * 2).rounded(.up)),
                             look: context.look, reduced: true)
        field.close(stroke)
    }
    public func scene(tone: QZImageTone, map: QZImageAtlasMap, skin: Skin, pixel: Double) -> QZImageScene {
        // 前面空几格：纹理跟着第几张走，和做题时才一样
        let none = QZImageLayout.Photo(x: 0, y: 0, halfWidth: 0, halfHeight: 0, tilt: 0), dots = loop.stroke, n = loop.index + 1
        return QZImageScene(photos: Array(repeating: none, count: loop.index) + [loop.photo], spoiled: Array(repeating: 0, count: n), tones: [tone], map: map,
                            spots: Array(repeating: -1, count: loop.index) + [0], field: field, time: 0, ink: 1, won: 3, broken: 0, others: 0, shown: 1, lens: .init(), camera: camera,
                            join: dots.first.map(\.p) ?? QZPoint(0, 0), tip: QZPoint(0, 0), touch: 0, tube: 0, picked: loop.index, skin: skin, width: width, height: height, pixel: pixel)
    }
}

/// 宠物：台词照 pet.js；答错时只在图底下那条空里露头，空得多就多露一点，不压图。
public enum QZImagePet {
    public static let cue = QZPetCue(right: ["你眼睛真尖。", "我也是看的这张！", "圈得真圆。"], rightAfterMiss: ["嗯，就是它。", "我就说再看看嘛。"],
                                     wrong: ["我也看花眼了。", "凑近点，再瞧瞧。", "我刚也盯着它看。"], waitRight: 0.64, waitWrong: 1.7)
    /// 0.72 倍的宠物按图下面有 44 点空来摆；`screen` 是屏高，没有底部横条的小屏只有 20，少多少就再往下藏多少。
    public static func petSpot(_ layout: QZImageLayout, screen: Double? = nil) -> QZPetSpot {
        let low = layout.photos.map { $0.y + $0.halfHeight }.max() ?? layout.bottom
        let short = max(0, (44 - ((screen ?? layout.bottom + 44) - layout.bottom)) / 0.72)
        return QZPetSpot(right: 8, bottom: 0, scale: 0.72, sink: 50 - min(50, max(0, (layout.bottom - low) / 0.72)) + short)
    }
}
