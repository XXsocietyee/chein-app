import Foundation
import SRSkins

/// 纪念卡背面地图上的一站：站号和坐标。坐标照服务器给的（国内是 GCJ-02），苹果地图在国内画的也是这一套，所以不换算。
public struct StoryCardStop: Hashable, Sendable {
    public var number: Int, latitude: Double, longitude: Double
    public init(number: Int, latitude: Double, longitude: Double) { self.number = number; self.latitude = latitude; self.longitude = longitude }

    /// 能画在地图上的坐标。0, 0 是「没填」。
    public var isPlaced: Bool {
        latitude.isFinite && longitude.isFinite && abs(latitude) <= 85 && abs(longitude) <= 180 && !(latitude == 0 && longitude == 0)
    }
}

/// 背面那张 268 × 190 的路线图：取哪一块地、线走哪、圆点放哪。数照网页 `drawFlat`、`overviewView`、`drawMarks`。
public struct StoryCardRoute: Equatable, Sendable {
    public struct Point: Equatable, Sendable {
        public var x: Double, y: Double
        public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    }
    /// 整个世界摊平成 1 × 1（墨卡托，左上角是 0, 0）以后，图占的那一块。
    public struct Area: Equatable, Sendable { public var x: Double, y: Double, width: Double, height: Double }

    public static let width = 268.0, height = 190.0
    /// 最靠边的站离图边多远。网页四周各留 110 格，乘上缩放是 17.4。
    public static let edge = 17.4
    /// 一点最少代表几米：站都挤在一处时，图宽也有四百米，看得出在哪。
    public static let closest = 1.5
    /// 线宽 16.2 × 1.15 格乘缩放；光是画布的 24、18 像素，两倍屏上减半，再减半成模糊半径。
    public static let line = 2.96, lineGlow = 6.0, dot = 11.0, dotGlow = 4.5, digits = 10.5, digitsDown = 0.5

    /// 按站号排好、坐标能用的站。
    public let stops: [StoryCardStop]
    public let area: Area
    /// 站真正的位置，画线用。
    public let path: [Point]
    /// 圆点的位置：和 `path` 一一对应，挤在一起的挪开过。
    public let dots: [Point]
    /// 站太多排不下时圆点整体缩小，平时是 1。
    public let dotScale: Double

    /// 坐标能用的站不到两个就没有这张图。
    public init?(_ all: [StoryCardStop]) {
        let stops = all.enumerated().filter { $0.element.isPlaced }
            .sorted { ($0.element.number, $0.offset) < ($1.element.number, $1.offset) }.map(\.element)
        guard stops.count > 1 else { return nil }
        let world = stops.map(Self.world), xs = world.map(\.x), ys = world.map(\.y)
        let left = xs.min()!, right = xs.max()!, top = ys.min()!, bottom = ys.max()!
        let middle = Point((left + right) / 2, (top + bottom) / 2)
        // 赤道一圈 40075016.686 米，越往两极一格代表的米数越少。
        let metres = 40_075_016.686 * cos(Self.latitude(middle.y) * .pi / 180)
        let scale = min(metres / Self.closest,
                        (Self.width - 2 * Self.edge) / max(right - left, 1e-12), (Self.height - 2 * Self.edge) / max(bottom - top, 1e-12))
        self.stops = stops
        area = Area(x: middle.x - Self.width / 2 / scale, y: middle.y - Self.height / 2 / scale, width: Self.width / scale, height: Self.height / scale)
        path = world.map { Point((($0.x - middle.x) * scale) + Self.width / 2, (($0.y - middle.y) * scale) + Self.height / 2) }
        dotScale = Self.dotScale(count: stops.count)
        dots = Self.spread(path, gap: 2 * Self.dot * dotScale)
    }

    static func world(_ stop: StoryCardStop) -> Point {
        let s = sin(stop.latitude * .pi / 180)
        return Point((stop.longitude + 180) / 360, 0.5 - log((1 + s) / (1 - s)) / (4 * .pi))
    }
    static func latitude(_ y: Double) -> Double { atan(sinh(.pi * (1 - 2 * y))) * 180 / .pi }

    // MARK: 圆点不互相盖住

    /// 圆点的中心离图边至少这么远。
    static let dotEdge = 13.0

    /// 圆点最多占能放的地方的一半，再多就一起缩小。
    static func dotScale(count: Int) -> Double {
        let room = (width - 2 * dotEdge) * (height - 2 * dotEdge), one = 4 * dot * dot
        return min(1, (room * 0.5 / (Double(max(1, count)) * one)).squareRoot())
    }

    /// 两两靠得比 `gap` 近的，沿连线各让一半，直到谁也不盖谁。本来就不挤的一个都不动；同样的站每次算出来都一样。
    public static func spread(_ at: [Point], gap: Double) -> [Point] {
        func inside(_ p: Point) -> Point { Point(min(width - dotEdge, max(dotEdge, p.x)), min(height - dotEdge, max(dotEdge, p.y))) }
        var p = at.map(inside)
        for round in 0..<800 {
            var moved = false
            for i in p.indices {
                for j in p.indices where j > i {
                    var dx = p[j].x - p[i].x, dy = p[j].y - p[i].y
                    let d = (dx * dx + dy * dy).squareRoot()
                    guard d < gap else { continue }
                    moved = true
                    if d < 0.001 {
                        // 同一个地方的几站：各朝一个方向散开。
                        let turn = Double(i * 7 + j) * 2.399963
                        dx = cos(turn); dy = sin(turn)
                    } else { dx /= d; dy /= d }
                    if round >= 60 {
                        // 一条直线上排不下，光沿着线推推不开：往旁边偏一点。
                        let lean = (i + j) % 2 == 0 ? 0.3 : -0.3
                        (dx, dy) = (dx * cos(lean) - dy * sin(lean), dx * sin(lean) + dy * cos(lean))
                    }
                    let push = (gap + 0.1 - d) / 2
                    p[i] = inside(Point(p[i].x - dx * push, p[i].y - dy * push))
                    p[j] = inside(Point(p[j].x + dx * push, p[j].y + dy * push))
                }
            }
            if !moved { break }
        }
        return p
    }

    // MARK: 颜色

    /// 没有底图时的底：主题的底色掺一成字色，和卡面分得开。
    public static func paper(_ skin: Skin) -> RGBA { StoryCardLook.mix(skin.ground, skin.ink, 0.1) }
}
