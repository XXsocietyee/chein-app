import CoreGraphics
import Foundation

private typealias Kit = SRPassportSurvivalKit
private typealias Fig = SRPassportSurvivalFigures

/// 两套外观一样的那部分：一共几面、每面放什么、排在哪、字怎么写。网页 book.js、tally.js、peel.js 的排法。
/// 单数的面是上页（y 是负的，中缝在下边），双数的面是下页。
struct SRPassportSurvivalSpread {
    enum Face { case visas(Int, upper: Bool), photos, stamped, stops, things, blank, ending }
    struct Visa { var spread: Int, upper: Bool, name: String, side: CGFloat, at: CGPoint, turn: Double, alpha: Double, seed: UInt32 }
    /// 平放在清点那两页上的一样东西。at 是左上角，turn 是度。
    struct Thing {
        enum Kind { case stop(Int, isBig: Bool), item(Int), echo([String], CGFloat), die(Int) }
        var kind: Kind, upper: Bool, at: CGPoint, size: CGSize, turn: Double
    }

    let content: SRPassportContent, page: CGSize, scale: CGFloat, seed: UInt32, faces: [Face], visas: [Visa], things: [Thing]
    var unit: CGFloat { page.width / 359 }
    /// 路线上圈出来的骰子只有三颗。
    var rolls: [Int] { Array(content.dice.prefix(3)) }

    init(_ content: SRPassportContent, _ page: CGSize, _ scale: CGFloat) {
        self.content = content; self.page = page; self.scale = scale
        seed = Kit.seed(content.title)
        // 网页固定翻六张，站不够就重复盖；这里有几站翻几张，不重复。
        let before = content.stops.dropLast().map(\.name), n = min(6, max(1, before.count))
        var all: [Face] = [.visas(0, upper: false)]
        for i in 1..<n { all += [.visas(i, upper: true), .visas(i, upper: false)] }
        all += [.photos, .stamped, .stops, .things]
        if !content.ending.isEmpty { all += [.blank, .ending] }
        faces = all
        visas = Self.visas(before, n, page, seed)
        things = Self.things(content, page, seed)
    }

    /// 一面的画布：中缝是 y = 0，和网页一个坐标。
    func face(_ upper: Bool, _ draw: (CGContext) -> Void) -> CGImage {
        Kit.picture(page, scale) { x in x.translateBy(x: 0, y: upper ? page.height : 0); draw(x) }
    }
    func rect(_ upper: Bool) -> CGRect { CGRect(x: 0, y: upper ? -page.height : 0, width: page.width, height: page.height) }

    private static func visas(_ names: [String], _ n: Int, _ page: CGSize, _ seed: UInt32) -> [Visa] {
        var r = SRGroundDice(seed &+ 63), all: [Visa] = []
        func one(_ i: Int, _ name: String, _ upper: Bool, _ a: Double) {
            let side = 0.45 * page.width * (0.92 + 0.2 * r.roll()), x = (upper ? 0.70 - 0.36 * a : 0.30 + 0.38 * a) + (r.roll() - 0.5) * 0.08, y = 0.5 + (r.roll() - 0.5) * 0.16
            // 印比页矮不了多少，歪一点也不许出纸边。
            let half = side / 2 + page.width * 0.012, middle = min(page.height - half, max(half, y * page.height))
            all.append(Visa(spread: i, upper: upper, name: name, side: side, at: CGPoint(x: x * page.width, y: upper ? middle - page.height : middle), turn: (r.roll() - 0.5) * 0.62, alpha: 0.62 + 0.3 * r.roll(), seed: seed &+ UInt32(i * 7 + (upper ? 1 : 0))))
        }
        for i in 0..<n where i < names.count {
            one(i, names[i], i % 2 == 1, i % 3 == 0 ? 0 : 1)
            // 第一张的背面是封皮里子，不算一面，多出来的那一枚并排盖在下页。
            if n + i < names.count { one(i, names[n + i], i > 0 && i % 2 == 0, i == 0 ? 1 : Double(i % 2)) }
        }
        return all
    }

    private static func things(_ c: SRPassportContent, _ page: CGSize, _ seed: UInt32) -> [Thing] {
        var r = SRGroundDice(seed &+ 41), all: [Thing] = []
        let w = page.width, u = w / 359, pad = w * 0.055, wide = w - pad * 2, high = page.height - pad * 2, gap = 9 * u, n = c.stops.count
        // 上页：最后一站放大压住右边，其余排成一格格，跟它同一条底边。
        if n > 0 {
            let hasBig = n > 2, rest = hasBig ? n - 1 : n, big = hasBig ? min(high / 1.2, wide * (n > 6 ? 0.36 : 0.44)) : 0, room = wide - (hasBig ? big + gap * 1.8 : 0)
            var best = (a: CGFloat(0), columns: 1, rows: 1)
            for k in 1...rest {
                let rows = (rest + k - 1) / k, a = min((room - gap * CGFloat(k - 1)) / CGFloat(k), (high - gap * CGFloat(rows - 1)) / CGFloat(rows) / 1.2, wide * 0.3)
                if a > best.a { best = (a, k, rows) }
            }
            let a = best.a, tall = CGFloat(best.rows) * a * 1.2 + CGFloat(best.rows - 1) * gap, bottom = pad + high - max(0, (high - max(big * 1.2, tall)) / 2) - page.height
            let gx = best.columns > 1 ? min(gap * 1.6, (room - CGFloat(best.columns) * a) / CGFloat(best.columns - 1)) : 0, across = CGFloat(best.columns) * a + CGFloat(best.columns - 1) * gx
            let from = pad + max(0, wide - across - (hasBig ? big + gap * 1.8 : 0)) / 2
            for i in 0..<rest {
                let up = CGFloat(best.rows - 1 - i / best.columns)
                all.append(Thing(kind: .stop(i, isBig: false), upper: true, at: CGPoint(x: from + CGFloat(i % best.columns) * (a + gx), y: bottom - (up + 1) * a * 1.2 - up * gap), size: CGSize(width: a, height: a * 1.2), turn: (r.roll() - 0.5) * 3.4))
            }
            if hasBig { all.append(Thing(kind: .stop(n - 1, isBig: true), upper: true, at: CGPoint(x: from + across + gap * 1.8, y: bottom - big * 1.2), size: CGSize(width: big, height: big * 1.2), turn: 1.4)) }
        }
        // 下页：一条底边，最大的那件是主角，纸条和点数在它上面。
        let hasTop = !c.echo.isEmpty || !c.dice.isEmpty, items = Array(c.items.prefix(6)), low = hasTop ? high * 0.64 : high
        let above = items.isEmpty ? high : high * 0.36
        if !c.echo.isEmpty {
            let cw = c.dice.isEmpty ? wide * 0.8 : wide * 0.62
            var lh = min(23 * u, high * 0.1), rows: [String] = []
            // 网页只留三行；这里写不下就缩小，一个字不丢。
            while true {
                rows = c.echo.split(separator: "\n").flatMap { Kit.wrap(String($0), Int((cw - 30 * u) / (lh * 15.5 / 23))) }
                if CGFloat(rows.count) * lh + 24 * lh / 23 <= above || lh < 4 * u { break }
                lh *= 0.94
            }
            all.append(Thing(kind: .echo(rows, lh), upper: false, at: CGPoint(x: pad, y: pad), size: CGSize(width: cw, height: CGFloat(rows.count) * lh + 24 * lh / 23), turn: -1.5))
        }
        let ratio = [1, 0.78, 0.68, 0.6, 0.56, 0.52].prefix(items.count), total = ratio.reduce(0, +), tight = -4 * u
        let z = min(low, (wide - tight * CGFloat(items.count - 1)) / CGFloat(max(0.5, total)))
        var x = pad + max(0, wide - z * CGFloat(total) - tight * CGFloat(items.count - 1)) / 2
        for (i, k) in ratio.enumerated() {
            let s = z * CGFloat(k)
            all.append(Thing(kind: .item(i), upper: false, at: CGPoint(x: x, y: page.height - pad - s * 0.95), size: CGSize(width: s, height: s), turn: (i % 2 == 1 ? 1 : -1) * (1 + r.roll() * 2)))
            x += s + tight
        }
        if !c.dice.isEmpty {
            let count = CGFloat(c.dice.count), s = min(54 * u, wide * 0.34 / (c.dice.count > 1 ? 1.7 : 1), above * (c.echo.isEmpty ? 1 : 1.25) / (1 + 0.44 * (count - 1)))
            let left = c.echo.isEmpty ? pad + wide / 2 - s * (count > 1 ? 0.91 : 0.5) : pad + wide * 0.66
            for (i, _) in c.dice.enumerated() { all.append(Thing(kind: .die(i), upper: false, at: CGPoint(x: left + (i % 2 == 1 ? s * 0.82 : 0), y: pad - 2 * u + CGFloat(i) * s * 0.44), size: CGSize(width: s, height: s), turn: (r.roll() - 0.5) * 26)) }
        }
        return all
    }

    // MARK: 字

    /// 一共走了多少：有公里写公里，没有就写用了几分钟，都没有不写。
    var distance: String? {
        if let km = content.kilometres, km > 0 { return "走了 \(String(format: "%.1f", km)) 公里" }
        let a = content.start.suffix(2), b = content.end.suffix(2)
        guard a.count == 2, b.count == 2 else { return nil }
        let minutes = ((b.first ?? 0) * 60 + (b.last ?? 0) - (a.first ?? 0) * 60 - (a.last ?? 0) + 1440) % 1440
        return minutes > 0 ? "走了 \(minutes) 分钟" : nil
    }
    /// 圆印左边那几行：第几站、从哪、到哪、走了多远。
    func words(_ color: CGColor, in x: CGContext) {
        let w = page.width, h = page.height, seal = Fig.seal, at = w * Fig.left, max = w * (seal.x - seal.r - 0.04) - at, n = content.stops.count
        func row(_ text: String, _ y: CGFloat, _ size: CGFloat, _ face: String, _ gap: CGFloat, _ height: CGFloat) { Kit.block(text, size, face, color, x: at, middle: h * y, width: max, height: h * height, least: size * 0.6, gap: gap, in: x) }
        if n > 0 { row("第 \(n) 站 / 共 \(n) 站", 0.16, w * 0.0235, Kit.medium, 0.01, 0.1) }
        let ends = [content.stops.first?.name, content.stops.last?.name].compactMap { $0 }, names = n > 1 && ends[0] != ends[1] ? ends : ends.isEmpty ? [content.title] : [ends[0]]
        let sizes = names.map { min(w * 0.071, max / (CGFloat($0.count) * 0.965)) }, least = sizes.min() ?? 0
        for (i, name) in names.enumerated() { row(name, names.count == 1 ? 0.44 : i == 0 ? 0.34 : 0.54, Swift.max(w * 0.036, min(sizes[i], least * 1.1)), Kit.bold, -0.035, 0.18) }
        if let distance { row(distance, 0.70, w * 0.0235, Kit.medium, 0.01, 0.1) }
    }
    func code(_ color: CGColor, in x: CGContext) {
        Fig.write(code: Fig.code(date: content.date, stops: content.stops.count, metres: Int(((content.kilometres ?? 0) * 1000).rounded()), dice: rolls), page: page, color: color, in: x)
    }
    /// 结局：第一行是题目，下面照原来的断行；只有一段长的就不当题目。
    func ending(_ color: CGColor, in x: CGContext) {
        var lines = content.ending.split(separator: "\n").map(String.init)
        let title = lines.count > 1 || content.ending.count <= 14 ? lines.removeFirst() : nil, w = page.width, width = w * 0.86
        var size = w * 0.0385, rows: [String] = []
        func big() -> CGFloat { title.map { min(w * 0.074, width / CGFloat($0.count)) } ?? 0 }
        func height() -> CGFloat { rows = lines.flatMap { Kit.wrap($0, Int(width / size)) }; return big() * 1.35 + CGFloat(rows.count) * size * 1.6 }
        while height() > page.height * 0.76, size > w * 0.008 { size *= 0.95 }
        var y = page.height * 0.5 - height() / 2
        if let title { y += big(); Kit.write(title, big(), Kit.bold, color, at: CGPoint(x: w * 0.07, y: y), in: x); y += big() * 0.35 }
        for row in rows { y += size * 1.6; Kit.write(row, size, Kit.medium, color, at: CGPoint(x: w * 0.07, y: y - size * 0.3), in: x) }
    }

    // MARK: 照片和路线

    /// 挑两张最有东西的：颜色多、反差大。先后照走的顺序，后走到的在左。
    func shots() -> [CGImage] {
        let all = content.stops.enumerated().compactMap { i, stop in stop.photo.map { (i: i, image: $0, score: Self.score($0)) } }
        return all.sorted { ($0.score, $1.i) > ($1.score, $0.i) }.prefix(2).sorted { $0.i > $1.i }.map(\.image)
    }
    private static func score(_ image: CGImage) -> Double {
        var vivid = 0.0, sum = 0.0, square = 0.0, hot = 0.0
        _ = Kit.picture(CGSize(width: 24, height: 24), 1, touch: { d, w, h in
            for i in 0..<(w * h) {
                let p = (0..<3).map { Double(d[i * 4 + $0]) }, high = p.max() ?? 0, low = p.min() ?? 0
                vivid += high - low; sum += high; square += high * high; if low > 232 { hot += 1 }
            }
        }) { Kit.put(image, CGRect(x: 0, y: 0, width: 24, height: 24), in: $0) }
        return vivid / 576 + max(0, square / 576 - sum * sum / 331_776).squareRoot() * 0.8 - hot / 576 * 130
    }

    /// 路线怎么铺在两页上。站的位置和网页一样是米，x 向东、y 向北；一站都没给就没有路线，也不画江和街。
    struct Road { var path: [CGPoint], stops: [CGPoint], place: (CGPoint) -> CGPoint, hasTown: Bool }
    /// high 占两页总高多少，x 是原点落在哪，y 是最低处（页宽的倍数）。
    func road(high: Double, x: Double, y: Double) -> Road? {
        let stops = content.stops.compactMap(\.point), town = SRPassportSurvivalTown.route
        guard !stops.isEmpty else { return nil }
        // 站都落在示范线上就沿街走，拐弯才对得上；别的路线一站连一站。
        let near = stops.map { p in town.indices.min { hypot(town[$0].x - p.x, town[$0].y - p.y) < hypot(town[$1].x - p.x, town[$1].y - p.y) } ?? 0 }
        let isTown = zip(stops, near).allSatisfy { hypot(town[$1].x - $0.x, town[$1].y - $0.y) < 2 }, path = isTown ? Array(town[(near.min() ?? 0)...(near.max() ?? 0)]) : stops
        let frame = isTown ? town : stops, low = frame.map(\.y).min() ?? 0, west = frame.map(\.x).min() ?? 0, east = frame.map(\.x).max() ?? 0
        // 东西向很长的路线按宽来放，不出纸边。
        let w = page.width, k = min(page.height * 2 * high / max(1, (frame.map(\.y).max() ?? 0) - low), w * 0.8 / max(1, east - west)), zero = isTown ? 0 : (west + east) / 2
        let place = { (p: CGPoint) in CGPoint(x: w * x + (p.x - zero) * k, y: w * y - (p.y - low) * k) }
        return Road(path: path.map(place), stops: stops.map(place), place: place, hasTown: isTown)
    }
    /// 掷过骰子的三站：头、中、尾。
    func roll(at stop: Int, of count: Int) -> Int? {
        guard let i = [0, (count - 1) / 2, count - 1].firstIndex(of: stop), i < rolls.count else { return nil }
        return rolls[i]
    }

    // MARK: 站牌和票上的图

    /// 没有照片的那一站：站名排满一张，挑让字最大的排法。
    func poster(_ name: String, _ r: CGRect, ground: CGColor, ink: CGColor, in x: CGContext) {
        x.saveGState(); x.clip(to: r); x.setFillColor(ground); x.fill(r)
        Kit.radial([Kit.rgb(255, 255, 255, 0.16), Kit.rgb(0, 0, 0, 0.26)], [0, 1], at: CGPoint(x: r.minX + r.width * 0.4, y: r.minY + r.height * 0.3), from: 0, to: max(r.width, r.height) * 0.8, in: x)
        x.setStrokeColor(ink.copy(alpha: 0.55) ?? ink); x.setLineWidth(r.width * 0.0117); x.stroke(r.insetBy(dx: r.width * 0.043, dy: r.width * 0.043))
        let t = Array(name.filter { !$0.isWhitespace && !$0.isPunctuation }), wide = r.width * 0.8, high = r.height - r.width * 0.2
        if !t.isEmpty {
            var best = (size: CGFloat(0), columns: 1, rows: 1)
            for rows in 1...t.count { let columns = (t.count + rows - 1) / rows, z = min(wide / CGFloat(columns) / 1.06, high / CGFloat(rows) / 1.14, min(wide, high) * 0.62); if z > best.size { best = (z, columns, rows) } }
            for (i, letter) in t.enumerated() {
                let row = i / best.columns, inRow = min(best.columns, t.count - row * best.columns), used = (t.count + best.columns - 1) / best.columns
                Kit.write(String(letter), best.size, Kit.bold, ink, at: CGPoint(x: r.midX + (CGFloat(i % best.columns) - CGFloat(inRow - 1) / 2) * best.size * 1.06, y: r.midY + (CGFloat(row) - CGFloat(used - 1) / 2) * best.size * 1.14 + best.size * 0.355), align: 0.5, in: x)
            }
        }
        x.restoreGState()
    }
    /// 贴在页上的一样东西：转好、带影子。z 是离纸多高，灯在左上。
    func lay(_ image: CGImage, _ thing: Thing, _ z: CGFloat, in x: CGContext) {
        let k = z / 0.636 * unit, r = CGRect(x: -thing.size.width / 2, y: -thing.size.height / 2, width: thing.size.width, height: thing.size.height)
        x.saveGState(); x.translateBy(x: thing.at.x + r.width / 2, y: thing.at.y + r.height / 2); x.rotate(by: thing.turn * .pi / 180)
        if z > 0 { Kit.shadow(0.46 * k, 0.62 * k, (1.5 + z * 0.85) * 1.6 * unit, Kit.rgb(24, 14, 10, 0.52 / (1 + z / 46)), scale, in: x) }
        Kit.put(image, r, in: x); x.restoreGState()
    }
    /// 一站的站牌（末世）或车票（城市）。
    struct Ticket { var isPlate: Bool, paper: CGColor, tint: CGColor, ink: CGColor, grounds: [CGColor], letters: CGColor }
    func ticket(_ i: Int, isBig: Bool, _ size: CGSize, _ look: Ticket) -> CGImage {
        var r = SRGroundDice(seed &+ UInt32(i * 31))
        let w = size.width, h = size.height, e = w * 0.1, stop = content.stops[i], high = h - e * 2 - (isBig ? h * 0.13 : 0)
        return Kit.picture(size, scale, touch: { Self.grain($0, $1, $2, &r) }) { x in
            x.setFillColor(look.paper)
            if look.isPlate {
                let q = w * 0.12
                Kit.trace(([(q, 0), (w - q, 0), (w, q), (w, h - q), (w - q, h), (q, h), (0, h - q), (0, q)] as [(CGFloat, CGFloat)]).map { CGPoint(x: $0.0, y: $0.1) }, close: true, in: x)
            } else { x.addPath(CGPath(roundedRect: CGRect(origin: .zero, size: size), cornerWidth: w * 0.05, cornerHeight: w * 0.05, transform: nil)) }
            x.fillPath(); x.setBlendMode(.destinationOut)
            if look.isPlate { Kit.dot(CGPoint(x: w / 2, y: h * 0.055), w * 0.035, in: x) } else { for side in [0, w] { Kit.dot(CGPoint(x: side, y: h * 0.74), w * 0.055, in: x) } }
            x.setBlendMode(.sourceAtop)
            let box = CGRect(x: e, y: e, width: w - 2 * e, height: high)
            if let photo = stop.photo { Kit.fill(photo, box, in: x); x.setFillColor(look.tint); x.fill(box) } else { poster(stop.name, box, ground: look.grounds[i % look.grounds.count], ink: look.letters, in: x) }
            if isBig {
                let y = h - e - h * 0.058, z = h * 0.062, number = String(i + 1), wide = Kit.line(number, z, Kit.bold, look.ink).width
                Kit.write(number, z, Kit.bold, look.ink, at: CGPoint(x: w - e, y: y + z * 0.355), align: 1, in: x)
                Kit.block(stop.name, z, Kit.bold, look.ink, x: e, middle: y, width: w - 2 * e - wide - z * 0.6, height: h * 0.13, least: z * 0.6, in: x)
            }
        }
    }
    /// 写着那句话的纸条。
    func slip(_ rows: [String], _ step: CGFloat, _ size: CGSize, paper: CGColor, rag: Double, ink: CGColor) -> CGImage {
        var r = SRGroundDice(seed &+ 9)
        let edge = Self.sheet(CGRect(origin: .zero, size: size).insetBy(dx: 2 * unit, dy: 2 * unit), &r, rag: rag), f = SRPassportSurvivalField(&r, 128), g = SRPassportSurvivalField(&r, 64), k = 2.4 / Double(scale)
        return Kit.picture(size, scale, touch: { d, w, h in
            for i in 0..<(w * h) where d[i * 4 + 3] > 0 {
                let u = Double(i % w) * k, v = Double(i / w) * k, stain = Double(Kit.step(0.6, 1, Float(g.value(u / 80, v / 80))))
                let m = min(1, 0.94 + f.value(u * 0.9, v * 0.12) * 0.05 + f.value(u * 0.15, v * 0.8 + 9) * 0.05 - stain * 0.06)
                for c in 0..<3 { d[i * 4 + c] = UInt8(Double(d[i * 4 + c]) * m) }
            }
        }) { x in
            x.setFillColor(paper); Kit.trace(edge, close: true, in: x); x.fillPath()
            for (i, row) in rows.enumerated() { Kit.write(row, step * 15.5 / 23, Kit.kai, ink, at: CGPoint(x: 15 * unit, y: 12 * step / 23 + step * (CGFloat(i) + 0.74)), in: x) }
        }
    }
    /// 一件东西的明暗和轮廓，铺在 n×n 里，占 part 那么大。没有图就用名字的头一个字。
    func relief(_ item: SRPassportContent.Item, _ n: Int, part: CGFloat) -> (light: [Float], alpha: [Float]) {
        let side = CGFloat(n), box = CGRect(x: side * (1 - part) / 2, y: side * (1 - part) / 2, width: side * part, height: side * part)
        var light = [Float](repeating: 0, count: n * n), alpha = light
        _ = Kit.picture(CGSize(width: n, height: n), 1, touch: { d, _, _ in
            for i in 0..<(n * n) {
                let a = Float(d[i * 4 + 3]) / 255
                alpha[i] = a
                if a > 0.01 { light[i] = (Float(d[i * 4]) * 0.3 + Float(d[i * 4 + 1]) * 0.59 + Float(d[i * 4 + 2]) * 0.11) / 255 / a }
            }
        }) { x in
            if let picture = item.picture {
                let k = min(box.width / CGFloat(picture.width), box.height / CGFloat(picture.height)), w = CGFloat(picture.width) * k, h = CGFloat(picture.height) * k
                Kit.put(picture, CGRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h), in: x)
            } else { Kit.write(String(item.name.prefix(1)), box.width * 0.7, Kit.bold, Kit.rgb(221, 221, 221), at: CGPoint(x: box.midX, y: box.midY + box.width * 0.25), align: 0.5, in: x) }
        }
        let solid = light.indices.filter { alpha[$0] > 0.9 }.map { light[$0] }, low = solid.min() ?? 0, high = solid.max() ?? 1
        for i in light.indices where alpha[i] > 0.01 { light[i] = Kit.clamp((light[i] - low) / (high - low + 0.01)) }
        return (light, alpha)
    }
    /// 照纸的纹路抖一下深浅。
    static func grain(_ data: UnsafeMutablePointer<UInt8>, _ w: Int, _ h: Int, _ r: inout SRGroundDice) {
        let f = SRPassportSurvivalField(&r, 128)
        for i in 0..<(w * h) {
            let x = Double(i % w), y = Double(i / w), v = (f.value(x * 0.8, y * 0.11) + f.value(x * 0.13, y * 0.8) - 1) * 15 + (r.roll() - 0.5) * 7, a = Double(data[i * 4 + 3])
            for c in 0..<3 { data[i * 4 + c] = UInt8(min(a, max(0, Double(data[i * 4 + c]) + v * a / 255))) }
        }
    }
    /// 骰子点数的那枚小印：六角、里面一个三角、连到角上的线，正中写数。
    static func dieInk(_ value: Int, side: CGFloat, color: CGColor, seed: UInt32, scale: CGFloat) -> CGImage {
        var r = SRGroundDice(seed)
        let a = SRPassportSurvivalField(&r, 64), b = SRPassportSurvivalField(&r, 128)
        return Kit.picture(CGSize(width: side, height: side), scale, touch: { data, w, h in
            let k = 160 / Double(w)
            for i in 0..<(w * h) where data[i * 4 + 3] > 0 {
                let u = Double(i % w) * k, v = Double(i / w) * k, m = min(1, (0.68 + a.value(u / 26, v / 26) * 0.4) * Double(1 - Kit.step(0.72, 0.84, Float(b.value(u * 0.55, v * 0.55)))))
                for c in 0..<4 { data[i * 4 + c] = UInt8(Double(data[i * 4 + c]) * m) }
            }
        }) { x in
            let c = CGPoint(x: side / 2, y: side / 2), p = Fig.hexagon(c, side * 0.43), q = Fig.hexagon(c, side * 0.258), t = [q[0], q[2], q[4]]
            x.setStrokeColor(color); x.setLineJoin(.round)
            x.setLineWidth(side * 0.036); Kit.trace(p, close: true, in: x); x.strokePath()
            x.setLineWidth(side * 0.022); Kit.trace(t, close: true, in: x); x.strokePath()
            x.setLineWidth(side * 0.016)
            for i in 0..<3 { for j in [2 * i, (2 * i + 1) % 6, (2 * i + 5) % 6] { Kit.trace([t[i], p[j]], in: x) } }
            x.strokePath()
            x.setBlendMode(.destinationOut); x.setFillColor(Kit.rgb(0, 0, 0)); Kit.dot(CGPoint(x: side / 2, y: side * 0.53), side * 0.22, in: x); x.setBlendMode(.normal)
            Kit.write(String(value), side * 0.36, "DINCondensed-Bold", color, at: CGPoint(x: side / 2, y: side * 0.67), align: 0.5, in: x)
        }
    }
    /// 撕出来的纸：四边各走一条略弯的线，rag 越大越毛。
    static func sheet(_ r: CGRect, _ dice: inout SRGroundDice, rag: Double) -> [CGPoint] {
        let f = SRPassportSurvivalField(&dice, 64), n = Double(max(r.width, r.height)), corners = [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
        return (0..<4).flatMap { k -> [CGPoint] in
            let a = corners[k], b = corners[(k + 1) % 4], dx = Double(b.y - a.y), dy = Double(a.x - b.x), l = max(1, hypot(dx, dy)), row = Double(k + 1) * 7
            return (0..<120).map { i in
                let u = Double(i) / 120, d = ((f.value(u * 5, row) - 0.5) * 0.02 + (f.value(u * 46, row + 3) - 0.5) * 0.016 * rag + (f.value(u * 150, row + 5) - 0.5) * 0.008 * rag) * n
                return CGPoint(x: Double(a.x) + Double(b.x - a.x) * u + dx / l * d, y: Double(a.y) + Double(b.y - a.y) * u + dy / l * d)
            }
        }
    }
}
