import Foundation

/// 路线图要的东西。坐标是经纬度；没有坐标的站是 nil。
/// 主机在另一个模块里造它，所以是 public。`hasRoll` 网页这一屏没有画，先只收着。
public struct SRRouteStop: Equatable, Sendable {
    public var id: Int, name: String, latitude: Double?, longitude: Double?, isDone: Bool, hasRoll: Bool
    public init(id: Int, name: String, latitude: Double?, longitude: Double?, isDone: Bool, hasRoll: Bool) {
        self.id = id; self.name = name; self.latitude = latitude; self.longitude = longitude; self.isDone = isDone; self.hasRoll = hasRoll
    }
}

struct SRRoutePoint: Equatable, Sendable {
    var x: Double, y: Double
    func mixed(_ to: SRRoutePoint, _ u: Double) -> SRRoutePoint { SRRoutePoint(x: x + (to.x - x) * u, y: y + (to.y - y) * u) }
    func distance(_ to: SRRoutePoint) -> Double { hypot(to.x - x, to.y - y) }
}

struct SRRouteBox: Equatable, Sendable {
    var left: Double, top: Double, right: Double, bottom: Double
    var width: Double { right - left }
    var height: Double { bottom - top }
    /// 点在框里是 0。
    func distance(_ p: SRRoutePoint) -> Double { hypot(max(left - p.x, p.x - right, 0), max(top - p.y, p.y - bottom, 0)) }
    func touches(_ o: SRRouteBox) -> Bool { left < o.right + 4 && o.left < right + 4 && top < o.bottom + 3 && o.top < bottom + 3 }
}

/// 一屏的摆放：站在哪、线怎么走、站名放哪。四套主题用同一份，单位是屏幕上的点，镜头拉到全景时一比一。
struct SRRouteMap: Equatable, Sendable {
    /// 站名：第几站、断好的行、框、字号。
    struct Name: Equatable, Sendable { var stop: Int, lines: [String], box: SRRouteBox, size: Double }

    static let fontSize = 13.0, lineHeight = 1.3
    /// 和 `stops` 一一对应，没有坐标的是 nil。
    private(set) var spots: [SRRoutePoint?]
    /// 每 2 点一个，走到第 i 个就是走了几分之几。
    private(set) var path: [SRRoutePoint] = []
    /// 有坐标的站：第几站、在线上的几分之几。
    private(set) var order: [Int] = [], stopAt: [Double] = []
    /// 地图上的站名；没坐标的、实在放不下的，排在底下那几行。
    private(set) var names: [Name] = [], listed: [Name] = []

    /// top 是标题的下沿。底下 100 点留给按钮。
    init(stops: [SRRouteStop], width: Double, height: Double, top: Double) {
        let labels = stops.map { stop in
            let lines = SRWrap.lines(stop.name, per: 9)
            return (lines: lines, width: (lines.map(SRWrap.width).max() ?? 0) * Self.fontSize + 4, height: Double(lines.count) * Self.fontSize * Self.lineHeight)
        }
        func name(_ i: Int, _ box: SRRouteBox, _ k: Double) -> Name { Name(stop: i, lines: labels[i].lines, box: box, size: Self.fontSize * k) }
        func size(_ i: Int, _ k: Double) -> (Double, Double) { (labels[i].width * k, labels[i].height * k) }
        let bottom = height - 100, scales = [1, 0.92, 0.85, 0.78]

        /// 底下那几行：一行放满再换，整行居中。
        func list(_ which: [Int], within room: Double) -> [Name] {
            var out: [Name] = []
            for k in scales {
                var rows: [(width: Double, height: Double, items: [(Int, Double)])] = []
                for i in which {
                    let (w, h) = size(i, k)
                    if let last = rows.last, last.width + 16 + w <= width - 48 {
                        rows[rows.count - 1].items.append((i, last.width + 16))
                        rows[rows.count - 1].width += 16 + w; rows[rows.count - 1].height = max(last.height, h)
                    } else { rows.append((w, h, [(i, 0)])) }
                }
                let tall = rows.reduce(-6) { $0 + $1.height + 6 }
                var y = bottom - tall
                out = []
                for row in rows {
                    for (i, x) in row.items {
                        let (w, h) = size(i, k), left = (width - row.width) / 2 + x
                        out.append(name(i, SRRouteBox(left: left, top: y, right: left + w, bottom: y + h), k))
                    }
                    y += row.height + 6
                }
                if tall <= room { break }
            }
            return out
        }

        spots = stops.map { _ in nil }
        let placed = stops.indices.filter { stops[$0].latitude != nil && stops[$0].longitude != nil }
        var out = stops.indices.filter { !placed.contains($0) }
        while !placed.isEmpty {
            let low = list(out, within: bottom - top), floor = low.map(\.box.top).min()
            let frame = SRRouteBox(left: 44, top: max(150, height * 0.185, top + 22), right: width - 44, bottom: floor.map { $0 - 40 } ?? height - 196)
            guard frame.height >= 60 else { break }
            let points = Self.spread(placed.map { (stops[$0].latitude!, stops[$0].longitude!) }, in: frame)
            let (path, at) = Self.curve(points), room = SRRouteBox(left: 8, top: top, right: width - 8, bottom: floor.map { $0 - 10 } ?? bottom)
            let wanted = placed.indices.filter { !out.contains(placed[$0]) }
            var best: (boxes: [SRRouteBox?], missing: Int, k: Double)?
            for k in scales {
                let boxes = Self.label(wanted, sizes: wanted.map { size(placed[$0], k) }, points: points, path: path, in: room)
                let missing = boxes.filter { $0 == nil }.count
                if missing < best?.missing ?? .max { best = (boxes, missing, k) }
                if missing == 0 { break }
            }
            guard let best else { break }
            if best.missing > 0 {   // 放不下的挪到底下，地图让出地方，重新摆
                out = (out + zip(wanted, best.boxes).filter { $0.1 == nil }.map { placed[$0.0] }).sorted()
                continue
            }
            for (i, p) in zip(placed, points) { spots[i] = p }
            self.path = path; order = placed; listed = low
            stopAt = at.map { path.count < 2 ? 0 : Double($0) / Double(path.count - 1) }
            names = zip(wanted, best.boxes).compactMap { i, box in box.map { name(placed[i], $0, best.k) } }
            return
        }
        // 一个坐标都没有，或者屏幕矮得放不下地图：只列站名，摆在正中
        let all = list(Array(stops.indices), within: bottom - top), lift = max(0, ((all.first?.box.top ?? top) - top) / 2)
        listed = all.map { var n = $0; n.box.top -= lift; n.box.bottom -= lift; return n }
    }

    /// 经纬度 → 屏幕：经度按纬度收窄，居中；特别扁、特别长的最多拉 1.35 倍。挨得太近的推开。照网页 map.js 的 `place`。
    static func spread(_ all: [(latitude: Double, longitude: Double)], in box: SRRouteBox) -> [SRRoutePoint] {
        guard let first = all.first else { return [] }
        let narrow = cos(first.latitude * .pi / 180) * 111_320
        let raw = all.map { SRRoutePoint(x: $0.longitude * narrow, y: -$0.latitude * 110_540) }
        let xs = raw.map(\.x), ys = raw.map(\.y), x0 = xs.min()!, x1 = xs.max()!, y0 = ys.min()!, y1 = ys.max()!
        let kx = box.width / max(1, x1 - x0), ky = box.height / max(1, y1 - y0), k = min(kx, ky), sx = min(kx, k * 1.35), sy = min(ky, k * 1.35)
        var p = raw.map { SRRoutePoint(x: (box.left + box.right) / 2 + ($0.x - (x0 + x1) / 2) * sx, y: (box.top + box.bottom) / 2 + ($0.y - (y0 + y1) / 2) * sy) }
        let gap = min(54, 420 / Double(p.count))
        for _ in 0..<60 {
            for i in p.indices { for j in p.indices where j > i {
                var dx = p[j].x - p[i].x, dy = p[j].y - p[i].y, d = hypot(dx, dy)
                if d >= gap { continue }
                if d < 0.01 { dx = cos(Double(i) * 2.4); dy = sin(Double(i) * 2.4); d = 1 }
                let m = (gap - d) / 2 / d * 0.6
                p[i].x -= dx * m; p[i].y -= dy * m; p[j].x += dx * m; p[j].y += dy * m
            } }
        }
        return p.map { SRRoutePoint(x: min(box.right, max(box.left, $0.x)), y: min(box.bottom, max(box.top, $0.y))) }
    }

    /// 过每个站、不打结的弧线（向心 Catmull-Rom），每 2 点取一个；`at` 是每个站在里面的下标。照网页 map.js 的 `arc`、`curve`。
    static func curve(_ s: [SRRoutePoint]) -> (path: [SRRoutePoint], at: [Int]) {
        guard s.count > 1 else { return (s, s.map { _ in 0 }) }
        let head = s[1].mixed(s[0], 2), tail = s[s.count - 2].mixed(s[s.count - 1], 2)
        func point(_ i: Int) -> SRRoutePoint { i < 0 ? head : i < s.count ? s[i] : tail }
        func knot(_ p: SRRoutePoint, _ q: SRRoutePoint) -> Double { max(1e-3, p.distance(q).squareRoot()) }
        var out = [s[0]], at = [0]
        for i in 0..<s.count - 1 {
            let a = point(i - 1), b = point(i), c = point(i + 1), d = point(i + 2), t1 = knot(a, b), t2 = t1 + knot(b, c), t3 = t2 + knot(c, d)
            var last = b, since = 0.0
            for k in 1...160 {
                let t = t1 + (t2 - t1) * Double(k) / 160
                let one = a.mixed(b, t / t1), two = b.mixed(c, (t - t1) / (t2 - t1)), three = c.mixed(d, (t - t2) / (t3 - t2))
                let q = one.mixed(two, t / t2).mixed(two.mixed(three, (t - t1) / (t3 - t1)), (t - t1) / (t2 - t1))
                var far = last.distance(q)
                while since + far >= 2 { last = last.mixed(q, (2 - since) / far); out.append(last); far = last.distance(q); since = 0 }
                since += far; last = q
            }
            if since > 0.6 || out.count - 1 == at[i] { out.append(c) } else { out[out.count - 1] = c }
            at.append(out.count - 1)
        }
        return (out, at)
    }

    /// 站名放哪：在站的四周试一圈圈的位置，压线、压站、出界的不要，挑离自己近、又不靠别的站更近的。放不下的是 nil。
    static func label(_ which: [Int], sizes: [(Double, Double)], points: [SRRoutePoint], path: [SRRoutePoint], in room: SRRouteBox) -> [SRRouteBox?] {
        let choices: [[SRRouteBox]] = zip(which, sizes).map { own, size in
            let c = points[own], (w, h) = size, near = path.filter { abs($0.x - c.x) < w + 75 && abs($0.y - c.y) < h + 75 }
            var all: [(cost: Double, box: SRRouteBox)] = []
            for gap in [12.0, 18, 26, 36, 48, 62] { for turn in 0..<24 {
                let a = Double(turn) / 12 * .pi, x = c.x + cos(a) * (gap + w / 2), y = c.y + sin(a) * (gap + h / 2)
                let box = SRRouteBox(left: x - w / 2, top: y - h / 2, right: x + w / 2, bottom: y + h / 2)
                guard box.left >= room.left, box.right <= room.right, box.top >= room.top, box.bottom <= room.bottom,
                      !near.contains(where: { box.distance($0) < 6 }), !points.contains(where: { box.distance($0) < 11 }) else { continue }
                let far = box.distance(c)
                all.append((far + 14 * Double(points.filter { box.distance($0) < far }.count), box))
            } }
            return all.sorted { $0.cost < $1.cost }.map(\.box)
        }
        var out = [SRRouteBox?](repeating: nil, count: which.count)
        func blockers(_ box: SRRouteBox) -> [Int] { out.indices.filter { out[$0]?.touches(box) == true } }
        // 能放的地方最少的先挑
        let order = which.indices.sorted { (choices[$0].count, $0) < (choices[$1].count, $1) }
        for i in order { out[i] = choices[i].first { blockers($0).isEmpty } }
        // 被挤掉的，请走唯一挡路的那个，前提是它还有别处可去
        for i in order where out[i] == nil {
            for box in choices[i] {
                let inWay = blockers(box)
                guard inWay.count == 1, let other = choices[inWay[0]].first(where: { !$0.touches(box) && blockers($0).allSatisfy { $0 == inWay[0] } }) else { continue }
                out[i] = box; out[inWay[0]] = other
                break
            }
        }
        return out
    }
}

extension SRRouteStop {
    /// Same condition as play-order.js. Missing points may be interpolated only
    /// after at least one real station can anchor the map.
    var hasPosition: Bool {
        guard let latitude, let longitude else { return false }
        return latitude.isFinite && longitude.isFinite && latitude != 0 && longitude != 0
    }
}
