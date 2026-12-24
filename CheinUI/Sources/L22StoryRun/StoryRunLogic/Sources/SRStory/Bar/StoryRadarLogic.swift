import Foundation

/// 地图上的一点。用 App 现有地图直接能画的那一套坐标（内地是 GCJ-02），换算由主机做，这里和雷达都不再换。
public struct StoryGeo: Equatable, Sendable {
    public var latitude: Double, longitude: Double
    public init(latitude: Double, longitude: Double) { self.latitude = latitude; self.longitude = longitude }
    var isValid: Bool { latitude.isFinite && longitude.isFinite && abs(latitude) < 85 && abs(longitude) <= 180 }
}

/// 小雷达要的几样，都是主机手上已经有的。没有就是 nil，不为它定位、不为它请求路线。
public struct StoryRadarSpot: Equatable, Sendable {
    public var player: StoryGeo?, stop: StoryGeo?
    /// 这一段路，从上一站（或者起点）到下一站。没有就空着，雷达不画线。
    public var route: [StoryGeo]
    /// 手机朝着哪边：度，正北是 0，顺时针。
    public var heading: Double?
    public init(player: StoryGeo? = nil, stop: StoryGeo? = nil, route: [StoryGeo] = [], heading: Double? = nil) {
        self.player = player; self.stop = stop; self.route = route; self.heading = heading
    }
    /// 两个点都有才出雷达。
    public var isReady: Bool { player?.isValid == true && hasStop }
    /// 这一站在哪儿知道，才能导航过去。
    public var hasStop: Bool { stop?.isValid == true }
}

public enum StoryRadarRule {
    public enum Tap: Equatable, Sendable { case grow, sheet, map }
    /// 罗盘点一下长成雷达；已经是雷达就出导航卡（`hasSheet`：下一站在这一章）；两个坐标不全，直接出导航卡，卡里不画图。
    public static func tap(isOpen: Bool, spot: StoryRadarSpot?, hasSheet: Bool = false) -> Tap {
        if spot?.isReady == true, !isOpen { return .grow }
        return hasSheet ? .sheet : .map
    }
    public static func spoken(_ label: StoryHudLabel?, english: Bool) -> String {
        let map = english ? "Map" : "地图"
        return label.map { map + (english ? ", " : "，") + $0.spoken(english: english) } ?? map
    }
}

/// 离圆心多远，界面上的点数，往右、往下为正。
public struct StoryRadarPoint: Equatable, Sendable {
    public var x: Double, y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

/// 雷达里画什么。先按正北朝上摆好，玩家在圆心，整个再转 `turn`。
public struct StoryRadarScene: Equatable, Sendable {
    public let player: StoryGeo, stop: StoryRadarPoint
    /// 从玩家脚下到下一站。
    public let line: [StoryRadarPoint]
    /// 前进方向，0 到 360。手机的朝向优先，没有就用这一段路往前的方向；都没有是 nil，正北朝上，也不画扇形。
    public let facing: Double?

    public init?(_ spot: StoryRadarSpot) {
        guard spot.isReady, let player = spot.player, let stop = spot.stop else { return nil }
        self.player = player
        self.stop = Self.place(stop, around: player)
        let ahead = Self.ahead(spot.route.filter(\.isValid).map { Self.place($0, around: player) })
        line = ahead.line
        facing = (spot.heading.flatMap { $0.isFinite ? $0 : nil } ?? ahead.facing).map(Self.wrap)
    }

    /// 图和 N 转多少度，前进方向才朝上。
    public var turn: Double { -(facing ?? 0) }
    /// 针离圆边还远，画了也看不见。
    public var isStopNear: Bool { hypot(stop.x, stop.y) < StoryRadarLayout.size / 2 + 40 }

    static func place(_ geo: StoryGeo, around centre: StoryGeo) -> StoryRadarPoint {
        let degree = 6_378_137 * Double.pi / 180 * StoryRadarLayout.pointsPerMetre
        var east = geo.longitude - centre.longitude
        if east > 180 { east -= 360 } else if east < -180 { east += 360 }
        return StoryRadarPoint(x: east * cos(centre.latitude * .pi / 180) * degree, y: (centre.latitude - geo.latitude) * degree)
    }

    /// 走过的那一截不画：从离玩家（圆心）最近的地方开始。正好在拐角上，算下一截的。
    static func ahead(_ route: [StoryRadarPoint]) -> (line: [StoryRadarPoint], facing: Double?) {
        var path: [StoryRadarPoint] = []
        for p in route where path.last != p { path.append(p) }
        guard path.count > 1 else { return ([], nil) }
        var best = (at: 0, far: Double.infinity, point: path[0])
        for i in 0..<path.count - 1 {
            let a = path[i], dx = path[i + 1].x - a.x, dy = path[i + 1].y - a.y
            let t = min(1, max(0, -(a.x * dx + a.y * dy) / (dx * dx + dy * dy)))
            let p = StoryRadarPoint(x: a.x + dx * t, y: a.y + dy * t), far = hypot(p.x, p.y)
            if far < best.far - 1e-6 || (i == best.at + 1 && far <= best.far + 1e-6 && hypot(best.point.x - a.x, best.point.y - a.y) < 1e-6) { best = (i, far, p) }
        }
        let a = path[best.at], b = path[best.at + 1]
        let rest = Array(path[(best.at + 1)...])
        return (rest.first == best.point ? rest : [best.point] + rest, atan2(b.x - a.x, a.y - b.y) * 180 / .pi)
    }

    private static func wrap(_ degrees: Double) -> Double {
        let d = degrees.truncatingRemainder(dividingBy: 360)
        return d < 0 ? d + 360 : d
    }
}

/// 路画多粗：外边、里面、白点。网页按放大几倍算，雷达和导航卡同一条式子。
public struct StoryRadarPen: Equatable, Sendable {
    public let line: Double, casing: Double, dot: Double, dash: [Double]
    public init(zoom: Double, least: Double = 0) {
        line = max(least, max(7, 9 / max(zoom, 0.5)) * 0.9 * zoom)
        casing = line + 3 * zoom; dot = line * 0.35; dash = [zoom, line * 1.6]
    }
}

/// 网页上量的数。网页的图按 .55 缩，真实路线一格 1.6 米。
public enum StoryRadarLayout {
    public static let size = 132.0
    static let zoom = 0.55, metresPerUnit = 1.6
    public static let pointsPerMetre = zoom / metresPerUnit
    /// 底下的图比圆大一圈，转到哪都盖得满。
    public static let ground = 188.0

    /// 从罗盘的大小长出来：132 的 .35 倍正好是 46。
    public static let from = 0.35, seconds = 0.45
    public static let curve = (0.2, 0.9, 0.25, 1.2)

    /// 线：外边、里面、白点。
    public static let pen = StoryRadarPen(zoom: zoom)
    public static let line = pen.line, casing = pen.casing, dot = pen.dot, dash = pen.dash

    /// 收起钮：看得见的 28，圆心在哪。
    public static let fold = 28.0, foldX = size + 6 - 14, foldY = size + 5 + 12 - 14 - 14

    /// 针外面那一圈：1.3 秒一次，从 10 散到 32，边散边淡。
    public static func pulse(at seconds: Double) -> (radius: Double, alpha: Double) {
        let share = (seconds / 1.3).truncatingRemainder(dividingBy: 1)
        return (10 + share * 22, 1 - share)
    }
}
