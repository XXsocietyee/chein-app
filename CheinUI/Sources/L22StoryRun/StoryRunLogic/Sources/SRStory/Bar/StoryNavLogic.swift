import Foundation

/// 下一个转弯：往哪边，还有几米，进哪条街（不知道就空着）。
public struct StoryNavTurn: Equatable, Sendable {
    public enum Way: Equatable, Sendable { case left, right, straight, arrive }
    public var way: Way, metres: Int, street: String?
    public init(_ way: Way, metres: Int, street: String? = nil) { self.way = way; self.metres = metres; self.street = street }
}

/// 导航卡要的几样，都是主机手上已经有的。没有就是 nil，卡里那一处不写，不编。
public struct StoryNavGuide: Equatable, Sendable {
    public var turn: StoryNavTurn?
    /// 离这一站还有几米、约几分钟；站名。
    public var metres: Int?, minutes: Int?, name: String?
    public init(turn: StoryNavTurn? = nil, metres: Int? = nil, minutes: Int? = nil, name: String? = nil) {
        self.turn = turn; self.metres = metres; self.minutes = minutes; self.name = name
    }
    /// 主机没单独给的，用故事页本来就有的那一份。
    public func filled(metres: Int?, name: String?) -> StoryNavGuide {
        StoryNavGuide(turn: turn, metres: self.metres ?? metres, minutes: minutes, name: self.name ?? name)
    }
}

/// 卡上的字，和左边那个箭头。
public struct StoryNavWords: Equatable, Sendable {
    public let way: StoryNavTurn.Way, title: String, detail: String?
    /// 地图下面：「140 米」，「约 2 分钟 · 站名」。
    public let left: String?, rest: String?

    public init(_ guide: StoryNavGuide, english: Bool) {
        func clean(_ text: String?) -> String? {
            let text = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return text.isEmpty ? nil : text
        }
        let name = clean(guide.name), turn = guide.turn
        let isLast = turn.map { $0.way == .arrive } ?? true
        let metres = (guide.metres ?? (isLast ? turn?.metres : nil)).map { max(0, $0) }
        if let turn, !isLast {
            let far = max(0, turn.metres)
            way = turn.way
            title = switch turn.way {
            case .left: english ? "Left in \(far) m" : "\(far) 米后左转"
            case .right: english ? "Right in \(far) m" : "\(far) 米后右转"
            default: english ? "Straight on in \(far) m" : "\(far) 米后直行"
            }
            detail = clean(turn.street).map { english ? "Onto \($0)" : "进入 \($0)" } ?? name
        } else if let metres {
            way = .arrive; title = english ? "Arrive in \(metres) m" : "\(metres) 米后到达"; detail = name
        } else {
            way = .straight; title = english ? "To the next stop" : "前往下一站"; detail = name
        }
        // 一点距离都没有，下面整行不写
        guard metres != nil || !isLast else { left = nil; rest = nil; return }
        left = metres.map { english ? "\($0) m" : "\($0) 米" }
        let minutes = guide.minutes.map { english ? "About \(max(1, $0)) min" : "约 \(max(1, $0)) 分钟" }
        rest = clean([minutes, name].compactMap { $0 }.joined(separator: " · "))
    }

    public static func heading(_ number: Int, english: Bool) -> String { english ? "Navigation · Stop \(number)" : "导航 · 第 \(number) 站" }
}

public enum StoryNavMode: Equatable, Sendable {
    case follow, whole
    public var other: StoryNavMode { self == .follow ? .whole : .follow }
    public func text(english: Bool) -> String { self == .follow ? (english ? "Follow" : "跟随") : (english ? "Whole leg" : "全段") }
}

/// 卡里那张图怎么取景。点都是离图正中多远，已经转好了，界面照着画就行。
public struct StoryNavFrame: Equatable, Sendable {
    public let centre: StoryGeo
    /// 一米几个点。
    public let scale: Double
    /// 哪边朝上：度，正北是 0。交给地图自己的镜头。
    public let heading: Double
    public let player: StoryRadarPoint, stop: StoryRadarPoint, line: [StoryRadarPoint]
    /// 扇形在屏幕上朝哪边；不知道是 nil。
    public let facing: Double?

    public init?(_ spot: StoryRadarSpot, mode: StoryNavMode, width: Double, height: Double) {
        guard width > 0, height > 0, let scene = StoryRadarScene(spot) else { return nil }
        // 先都换成离玩家几米
        func metres(_ p: StoryRadarPoint) -> StoryRadarPoint {
            StoryRadarPoint(x: p.x / StoryRadarLayout.pointsPerMetre, y: p.y / StoryRadarLayout.pointsPerMetre)
        }
        let unit = StoryRadarLayout.metresPerUnit, stop = metres(scene.stop)
        let up: Double, scale: Double, middle: StoryRadarPoint
        switch mode {
        case .follow:
            up = scene.facing ?? 0
            scale = StoryNavLayout.followZoom / unit
            let a = up * .pi / 180, ahead = StoryNavLayout.followAhead * unit
            middle = StoryRadarPoint(x: sin(a) * ahead, y: -cos(a) * ahead)
        case .whole:
            let all = spot.route.filter(\.isValid).map { metres(StoryRadarScene.place($0, around: scene.player)) } + [stop, StoryRadarPoint(x: 0, y: 0)]
            let xs = all.map(\.x), ys = all.map(\.y)
            let west = xs.min() ?? 0, east = xs.max() ?? 0, top = ys.min() ?? 0, bottom = ys.max() ?? 0
            let web = min(StoryNavLayout.wholeMost, width / ((east - west) / unit + StoryNavLayout.wholePad), height / ((bottom - top) / unit + StoryNavLayout.wholePad)) / unit
            // 很长的一段：两头再远，针、名字、蓝点也要整个在图里
            let wide = east - west > 0 ? max(1, width - StoryNavLayout.keepX * 2) / (east - west) : .infinity
            let tall = bottom - top > 0 ? max(1, height - StoryNavLayout.keepY * 2) / (bottom - top) : .infinity
            up = 0; scale = min(web, wide, tall)
            middle = StoryRadarPoint(x: (west + east) / 2, y: (top + bottom) / 2)
        }
        let turn = -up * .pi / 180
        func place(_ p: StoryRadarPoint) -> StoryRadarPoint {
            let x = (p.x - middle.x) * scale, y = (p.y - middle.y) * scale
            return StoryRadarPoint(x: x * cos(turn) - y * sin(turn), y: x * sin(turn) + y * cos(turn))
        }
        self.scale = scale; heading = up
        centre = Self.geo(middle, around: scene.player)
        player = place(StoryRadarPoint(x: 0, y: 0)); self.stop = place(stop); line = scene.line.map { place(metres($0)) }
        facing = scene.facing.map { $0 - up }
    }

    /// 线多粗，照网页的式子算；一段很长时不细过 `leastLine`。
    public var pen: StoryRadarPen { StoryRadarPen(zoom: scale * StoryRadarLayout.metresPerUnit, least: StoryNavLayout.leastLine) }

    /// 针离图边不到 40 才画。
    public func showsStop(width: Double, height: Double) -> Bool { abs(stop.x) <= width / 2 + 40 && abs(stop.y) <= height / 2 + 40 }

    /// 名字的正中，左右至少离图边 6。
    public func tagX(_ tag: Double, width: Double) -> Double {
        let room = max(0, width / 2 - StoryNavLayout.tagEdge - tag / 2)
        return min(room, max(-room, stop.x))
    }

    static func geo(_ metres: StoryRadarPoint, around centre: StoryGeo) -> StoryGeo {
        let degree = 6_378_137 * Double.pi / 180
        var east = centre.longitude + metres.x / (degree * cos(centre.latitude * .pi / 180))
        if east > 180 { east -= 360 } else if east < -180 { east += 360 }
        return StoryGeo(latitude: centre.latitude - metres.y / degree, longitude: east)
    }
}

/// 数字最多多久换一次。
public enum StoryNavPace {
    public static let least = 0.3
    /// 上一次换是 `ago` 秒以前，还要等多久。
    public static func wait(ago: Double?) -> Double { ago.map { min(least, max(0, least - $0)) } ?? 0 }
}

/// 往下拖着关。
public enum StoryNavDrag {
    /// 往下跟着手，往上越拉越沉。
    public static func pull(_ raw: Double) -> Double { raw > 0 ? raw : -pow(-raw, 0.7) }
    public static func closes(pull: Double, speed: Double) -> Bool { pull > 140 || speed > 700 }
    /// 后面那层黑剩几成。
    public static func shade(pull: Double) -> Double { min(1, max(0, 1 - pull / 400)) }
}

/// 网页 390 宽上量的数。
public enum StoryNavLayout {
    public static let edge = 8.0, radius = 34.0, above = 100.0, side = 22.0
    public static let map = 440.0, mapRadius = 20.0, arrow = 52.0
    /// 跟随：放大 1.05，正中在人前面 70 格。全段：四边一共留 240 格，最多放大 1.6。
    static let followZoom = 1.05, followAhead = 70.0, wholePad = 240.0, wholeMost = 1.6
    static let keepX = 44.0, keepY = 76.0, leastLine = 4.0
    public static let tagEdge = 6.0, tagRise = 49.0, tagLetters = 12
    /// 苹果地图的标志和「法律信息」：离图边多远；左下角这一块不许画别的。
    public static let creditX = 12.0, creditY = 8.0, creditWidth = 150.0, creditHeight = 36.0

    public struct Spring: Equatable, Sendable {
        public let stiffness: Double, damping: Double
        /// 网页上高比宽软一点：劲是 .78，阻尼是 .88。
        public var tall: Spring { Spring(stiffness: stiffness * 0.78, damping: damping * 0.88) }
    }
    public static let open = Spring(stiffness: 230, damping: 21), close = Spring(stiffness: 520, damping: 46)
    /// 雷达不在时从屏幕下边进出；拖了一点又松开。
    public static let rise = Spring(stiffness: 220, damping: 22), sink = Spring(stiffness: 200, damping: 24), back = Spring(stiffness: 300, damping: 22)
}
