import Foundation

/// 十二栋楼和街尽头三栋，一栋一栋照网页 in-cyber.js 的 street() 盖；数字和先后都没改。
extension SREntranceCyberStreet {
    func buildHouses() {
        group = 0
        flats(); gate(); glass(); arcade(); timber(); shed()
        group = 1
        brick(); scaffold(); noodles(); deco(); tiles(); stairs()
        wires()
        for e in SREntranceCyberPath.ends { group += 1; endHouse(e) }
    }
    private func front(_ i: Int) -> (Frame, SREntranceCyberPath.House) {
        let q = SREntranceCyberPath.houses[i], dx = q.x1 - q.x0, dy = q.y1 - q.y0, l = (dx * dx + dy * dy).squareRoot(), U = V(q.side * dx / l, dy / l, 0)
        return (Frame(o: V(q.side * q.x0, q.y0, 0), U: U, D: q.side > 0 ? V(U.y, -U.x, 0) : V(-U.y, U.x, 0), w: l, s: q.side), q)
    }

    // MARK: 左边，由近到远

    /// 带阳台的老公房，六层，外墙涂料起皮。
    private func flats() {
        let (F, q) = front(0), t = q.tint
        var tall: [Hole] = [], small: [Hole] = []
        for f in 1...5 {
            let z = Double(f) * 2.85 + 0.2
            tall.append(Hole(0.75, z + 0.1, 1.5, 1.95, 0.2)); small.append(Hole(3.6, z + 0.75, 1.2, 1.35, 0.2))
        }
        wall(F, 0, F.w, 0, q.height, tall + small + [Hole(0.5, 0.14, 2.6, 2.4, 0.3), Hole(3.75, 0.1, 1.05, 2.15, 0.45)], q.wall, t)
        let tallLit: [Double] = [0, 0.75, 0, 1, 0], smallLit: [Double] = [0.9, 0, 0.55, 0.7, 0], colors = [Self.amber, Self.cream, Self.green, Self.warm, Self.cool]
        for f in 1...5 {
            win(F, tall[f - 1], Win(lit: tallLit[f - 1], c: colors[(f * 2) % 5], cu: Double(f % 4), n: 3, bare: true, drip: 0))
            win(F, small[f - 1], Win(lit: smallLit[f - 1], half: f == 4 ? 2 : 0, c: colors[(f * 2 + 1) % 5], cu: Double((f + 2) % 4), drip: 1.2, cage: f < 4))
        }
        let sill = V(0.46, 0.50, 0.44), lines: [Double] = [1.0, 1.9, 1.3, 2.2, 1.1]
        for f in 1...5 {
            let z = Double(f) * 2.85 + 0.3
            slab(F, 0.45, 2.65, z, 0.95, .block, V(0.52, 0.52, 0.48))
            if f % 2 == 1 {
                box(F, 0.45, 2.65, z, z + 0.9, -0.95, -0.87, .plaster, sill)
                box(F, 0.45, 0.53, z, z + 0.9, -0.9, 0, .plaster, sill)
            } else { rail(F, 0.45, 2.65, z, 0.95) }
            if f != 3 { laundry(F, lines[f - 1], z + 2.2, 1.45) }
        }
        // 三楼把阳台封了
        let z = 8.85
        sheet(true, F, 0.45, 2.65, z + 0.9, z + 2.4, -0.94, .glass, .red)
        for u in [0.45, 1.15, 1.9, 2.6] { box(F, u, u + 0.05, z + 0.9, z + 2.4, -0.95, -0.9, .shutter, V(0.6, 0.6, 0.6)) }
        box(F, 0.4, 2.7, z + 2.4, z + 2.5, -1.02, 0, .shutter)
        shop(F, 0.5, 2.6, 2.4, Shop(rt: V(0.42, 0.50, 0.56)))
        box(F, 3.75, 4.8, 0.1, 2.25, 0.42, 0.5, .wood, V(0.36, 0.40, 0.34))
        bulb(F, 4.3, 2.55, 0.32, Self.green, 0.8)
        cooler(F, 2.75, 6.2); cooler(F, 4.7, 9.2, 0.75)
        pipe(F, 3.2, 0, 17.6)
        box(F, -0.1, F.w + 0.1, 17.3, 17.75, -0.25, 0.1, .block, V(0.5, 0.5, 0.47))
        mark()
    }

    /// 石库门：青砖，黑漆门，石头门框和三角门头，低。
    private func gate() {
        let (F, q) = front(1), t = q.tint, st = V(0.60, 0.57, 0.50), c = 3.5, shut = V(0.44, 0.24, 0.18)
        let wn = [Hole(0.7, 4.0, 1.05, 1.6, 0.24), Hole(c - 0.55, 4.0, 1.1, 1.75, 0.24), Hole(5.0, 4.0, 0.95, 1.6, 0.24), Hole(0.75, 1.3, 0.9, 1.2, 0.24)]
        wall(F, 0, F.w, 0, q.height, wn + [Hole(c - 0.75, 0.3, 1.5, 2.65, 0.42)], q.wall, t)
        win(F, wn[0], Win(lit: 0.85, c: Self.amber, cu: 2, shut: shut))
        win(F, wn[1], Win(cu: 1, shut: shut))
        win(F, wn[2], Win(lit: 0.8, half: 1, c: Self.cream, shut: shut))
        win(F, wn[3], Win(cage: true))
        sheet(false, F, c - 0.75, c + 0.75, 0.3, 2.95, 0.40, .solid, .part, Self.part(1), V(0.62, 0.56, 0.54))
        for u in [c - 1.08, c + 0.75] { box(F, u, u + 0.33, 0, 3.0, -0.16, 0.1, .wash, st); box(F, u - 0.05, u + 0.38, 0, 0.35, -0.22, 0.1, .wash, st) }
        box(F, c - 1.2, c + 1.2, 2.95, 3.28, -0.22, 0.1, .wash, st)
        box(F, c - 1.3, c + 1.3, 3.28, 3.38, -0.34, 0.05, .wash, st)
        let top = F.at(c, 4.0, -0.20), tip = Self.uv(.wash, 0.5, 0.4)
        quad(false, [F.at(c - 1.25, 3.38, -0.20), F.at(c + 1.25, 3.38, -0.20), top, top], Self.neg(F.D), [Self.uv(.wash, 0, 0), Self.uv(.wash, 1, 0), tip, tip], .solid, st, Self.dark, 1)
        for i in 0..<2 { let k = Double(i); box(F, c - 1.1 + k * 0.12, c + 1.1 - k * 0.12, k * 0.15, 0.15 + k * 0.15, -0.72 + k * 0.3, 0.3, .wash, st) }
        for z in [3.55, 6.1] { box(F, 0, F.w, z, z + 0.16, -0.05, 0.02, .red, V(0.62, 0.5, 0.46)) }
        // 山墙一级一级高上去
        for (a, b, z) in [(1.7, 5.3, 7.4), (2.4, 4.6, 8.0), (2.9, 4.1, 8.4)] {
            wall(F, a, b, z - 0.75, z, [], .grey, t)
            box(F, a - 0.08, b + 0.08, z, z + 0.1, -0.12, 0.12, .roof, V(0.6, 0.6, 0.6))
        }
        for (a, b) in [(-0.1, 1.7), (5.3, F.w)] { awning(F, a, b, 7.05, 0.62, V(0.6, 0.62, 0.64), 0.42, .roof) }
        bulb(F, c + 1.45, 3.2, 0.42, Self.amber, 1.5, far: 6)
        patch(F, 1.9, 0.3, 0.9, 1.1, 1, V(0.6, 0.58, 0.55)); patch(F, 5.2, 0, 1.1, 1.2, 2)
        pipe(F, 5.95, 0, 6.6, 0.08, V(0.34, 0.36, 0.36))
        box(F, 5.0, 5.5, 0.1, 0.95, -0.32, 0, .wood, V(0.34, 0.42, 0.4))
        mark()
    }

    /// 窄的玻璃门面，四层，黑铁框；朝人那面是邻居拆掉后露出来的旧墙。
    private func glass() {
        let (F, q) = front(2), E = F.end, black = q.tint, h = q.height, wn = [Hole(0.5, 9.6, 0.62, 0.8, 0.2), Hole(2.1, 8.6, 0.8, 1.1, 0.2)]
        wall(E, 0, 5, 0, h, wn, .plaster, V(0.50, 0.46, 0.42), 1, 0.7)
        win(E, wn[0], Win(lit: 0.75, c: Self.green, cu: 3, n: 1))
        win(E, wn[1], Win(cage: true))
        patch(E, 0.1, 5.2, 1.7, 1.6, 1, V(0.36, 0.35, 0.33)); patch(E, 1.0, 10.6, 1.4, 3, 3)
        cooler(E, 0.25, 7.6)
        pipe(E, 1.62, 0, h, 0.1, V(0.36, 0.38, 0.38))
        box(F, 0, 0.16, 0, h, 0, 0.3, .flat, black); box(F, F.w - 0.16, F.w, 0, h, 0, 0.3, .flat, black)
        for z in [3.3, 6.5, 9.7, 12.9] { box(F, 0, F.w, z, z + 0.34, -0.04, 0.3, .flat, black) }
        let floors: [(z: Double, c: V, lit: Double, cu: Double)] = [(3.64, Self.cool, 0, 1), (6.84, Self.cream, 0.85, 1), (10.04, Self.cool, 0.25, 2)]
        for f in floors { win(F, Hole(0.16, f.z, F.w - 0.32, 2.86, 0.12), Win(lit: f.lit, c: f.c, cu: f.cu, n: 3, t: 0.82, fm: V(0.16, 0.17, 0.18), bare: true, drip: 0)) }
        shop(F, 0.2, F.w - 0.4, 3.0, Shop(open: 1, k: 3, c: Self.cool, lit: 0.95, bars: [0.36, 0.70], v: 0.1, d: 1.0, bx: black))
        wall(F, 0, F.w, 13.24, 13.9, [], .flat, black)
        sign(F, 0.1, 4.3, 1.25, 1, V(0.16, 0.86, 0.80), 0.10)
        mark()
    }

    /// 骑楼：水刷石，底下一条廊，柱子落在街边。
    private func arcade() {
        let (F, q) = front(3), t = q.tint, n = 3, bw = F.w / 3, K = F.moved(0, 0, 2.3, w: F.w, s: -1)
        var wn: [Hole] = []
        for i in 0..<n { for z in [4.7, 8.0] { wn.append(Hole(Double(i) * bw + 0.62, z, bw - 1.24, 2.1, 0.24)) } }
        wall(F, 0, F.w, 3.65, q.height, wn, q.wall, t)
        let lit: [Double] = [0.9, 0, 0, 0.7, 0.65, 0], cu: [Double] = [0, 1, 2, 2, 1, 0], colors = [Self.cream, Self.warm, Self.warm, Self.rose, Self.amber, Self.warm]
        for (i, h) in wn.enumerated() { win(F, h, Win(lit: lit[i], half: i == 4 ? 1 : 0, c: colors[i], cu: cu[i], t: 0.72, shut: V(0.26, 0.40, 0.36))) }
        for i in 0...n {
            let x = Double(i) * bw, u = min(F.w - 0.52, max(0, x - 0.26))
            box(F, u, u + 0.52, 0, 3.65, 0, 0.5, .wash, t)
            box(F, u - 0.07, u + 0.59, 0, 0.45, -0.07, 0.55, .wash, Self.mul(t, 0.8))
            box(F, u - 0.07, u + 0.59, 3.0, 3.18, -0.07, 0.55, .wash, t)
            if i < n { for (k, e) in [(0.26, 0.42), (0.68, 0.22), (1.0, 0.1)] {
                box(F, x + 0.26, x + 0.26 + k, 3.65 - e, 3.66, 0, 0.4, .wash, t)
                box(F, x + bw - 0.26 - k, x + bw - 0.26, 3.65 - e, 3.66, 0, 0.4, .wash, t)
            } }
        }
        plane(F.at(0, 3.62, 0), F.U, F.w, F.D, 2.3, V(0, 0, -1), .plaster, V(0.5, 0.46, 0.4), 0.5)
        wall(K, 0, F.w, 0, 3.65, [Hole(0.5, 0.14, 2.1, 2.5, 0.3), Hole(3.1, 0.14, 1.7, 2.5, 0.3), Hole(5.4, 0.14, 1.9, 2.4, 0.3)], .red, V(0.5, 0.46, 0.44), 0.5)
        shop(K, 0.5, 2.1, 2.5, Shop(open: 0.5, k: 2, c: Self.warm))
        shop(K, 3.1, 1.7, 2.5, Shop(rt: V(0.36, 0.44, 0.38)))
        shop(K, 5.4, 1.9, 2.4, Shop(open: 1, k: 0, c: Self.amber, lit: 0.95))
        bulb(K, bw / 2, 2.75, 1.4, Self.amber, 1.5, far: 4.5, r: 0.7)
        bulb(K, 2 * bw + bw / 2, 2.75, 1.4, Self.rose, 1.5, far: 4.5, r: 0.7, isDry: true)
        for z in [3.65, 7.25, 10.7] { box(F, 0, F.w, z, z + 0.2, -0.16, 0.02, .wash, t) }
        slab(F, bw + 0.2, 2 * bw - 0.2, 7.85, 0.7, .wash, t)
        rail(F, bw + 0.2, 2 * bw - 0.2, 7.85, 0.7, 0.9, V(0.4, 0.44, 0.44))
        for (a, b, z) in [(0.9, 6.8, 11.7), (2.6, 5.1, 12.4)] { wall(F, a, b, z - 0.6, z, [], .wash, t); box(F, a - 0.1, b + 0.1, z, z + 0.12, -0.14, 0.1, .wash, t) }
        mark()
    }

    /// 木板楼：二层挑出来，一排格子窗。
    private func timber() {
        let (F, q) = front(4), t = q.tint, G = F.moved(0, 0, -0.5, w: F.w, s: -1)
        var wn: [Hole] = []
        for i in 0..<5 { wn.append(Hole(0.35 + Double(i) * 1.2, 3.75, 1.0, 1.35, 0.12)) }
        wall(G, 0, F.w, 3.0, q.height, wn, q.wall, t)
        let lit: [Double] = [0.9, 0.75, 0, 0.95, 0], cu: [Double] = [0, 2, 1, 0, 3]
        for (i, h) in wn.enumerated() { win(G, h, Win(lit: lit[i], half: i == 1 ? 2 : 0, c: Self.amber, cu: cu[i], n: 3, t: 0.5, fm: V(0.30, 0.17, 0.12), bare: true, drip: 0)) }
        plane(G.at(0, 3.0), F.U, F.w, F.D, 0.5, V(0, 0, -1), .wood, t, 0.5)
        plane(G.at(0, 3.0), F.D, 0.6, Self.up, 2.7, Self.neg(F.U), .wood, t)
        var u = 0.1
        while u < F.w { box(F, u, u + 0.12, 2.72, 3.0, -0.5, 0, .wood, V(0.36, 0.26, 0.22)); u += 1.2 }
        wall(F, 0, F.w, 0, 3.0, [Hole(0.4, 0.14, 1.9, 2.3, 0.2), Hole(3.0, 0.14, 1.0, 2.2, 0.3), Hole(4.6, 0.9, 1.4, 1.3, 0.2)], .wood, Self.mul(t, 0.8))
        shop(F, 0.4, 1.9, 2.3, Shop(open: 1, k: 1, c: Self.warm, lit: 0.8, bx: V(0.4, 0.28, 0.22)))
        box(F, 3.0, 4.0, 0.14, 2.34, 0.27, 0.32, .wood, V(0.6, 0.28, 0.2))
        win(F, Hole(4.6, 0.9, 1.4, 1.3, 0.08), Win(lit: 0.55, half: 1, c: Self.cream, cu: 1))
        awning(F, -0.2, F.w + 0.1, 6.2, 1.05, V(0.62, 0.62, 0.62), 0.5, .roof)
        bulb(F, 2.65, 2.45, 0.35, Self.warm, 1.8, isDry: true)
        mark()
    }

    /// 铁皮仓库：高窗，大卷帘门。
    private func shed() {
        let (F, q) = front(5), t = q.tint
        var hs: [Hole] = []
        for i in 0..<4 { hs.append(Hole(0.8 + Double(i) * 2.3, 5.2, 1.6, 0.9, 0.15)) }
        wall(F.end, 0, 5, 0, 8.4, [], q.wall, t)
        wall(F, 0, F.w, 0, q.height, hs + [Hole(1.4, 0.14, 3.4, 3.6, 0.3)], q.wall, t)
        for (i, h) in hs.enumerated() { win(F, h, Win(lit: i == 1 || i == 2 ? 0.7 : 0, c: Self.green, cu: 1, n: 4, drip: 0.9)) }
        shop(F, 1.4, 3.4, 3.6, Shop(rt: V(0.56, 0.42, 0.34)))
        bulb(F, 5.5, 3.9, 0.7, Self.cream, 3.2, far: 8, r: 0.8, isDry: true)
        box(F, 0, F.w, 7.5, 7.7, -0.2, 0, .flat, Self.iron)
        mark()
    }

    // MARK: 右边，由近到远

    /// 红砖小楼：白石腰线，拱窗，底下一家亮着的店。
    private func brick() {
        let (F, q) = front(6), t = q.tint, st = V(0.62, 0.60, 0.54), wedge = V(0.72, 0.55, 0.5)
        var wn: [Hole] = []
        for z in [4.4, 7.7] { for u in [0.6, 2.45, 4.3] { wn.append(Hole(u, z, 1.0, 1.75, 0.28)) } }
        wall(F, 0, F.w, 0, q.height, wn + [Hole(0.45, 0.14, 2.9, 2.6, 0.3), Hole(4.1, 0.14, 1.1, 2.5, 0.4)], q.wall, t)
        let lit: [Double] = [0, 0.95, 0.5, 0.8, 0, 0], cu: [Double] = [0, 1, 3, 2, 0, 1], arch: [Double] = [0, 0.08, 0.12, 0.08, 0], colors = [Self.warm, Self.cream, Self.cool, Self.amber, Self.warm, Self.warm]
        for (i, h) in wn.enumerated() {
            win(F, h, Win(lit: lit[i], half: i == 2 ? 1 : 0, c: colors[i], cu: cu[i], fm: V(0.62, 0.60, 0.54), sm: .wash))
            // 拱：五块楔子石
            let d = (h.w + 0.16) / 5
            for k in 0..<5 {
                let x = h.u - 0.08 + Double(k) * d, y = h.v + h.h + arch[k], isKey = k == 2
                box(F, x + 0.01, x + d - 0.01, y - 0.06, y + 0.24, isKey ? -0.10 : -0.06, 0.02, isKey ? .wash : .red, isKey ? st : wedge)
            }
        }
        for z in [3.45, 6.95, 10.2] { box(F, 0, F.w, z, z + 0.22, -0.14, 0.02, .wash, st) }
        shop(F, 0.45, 2.9, 2.6, Shop(open: 1, k: 2, c: Self.warm, bars: [0.33, 0.66]))
        awning(F, 0.3, 3.5, 3.3, 1.05, V(0.34, 0.46, 0.42), 0.5, .plaster)
        box(F, 4.1, 5.2, 0.14, 2.64, 0.36, 0.42, .wood, V(0.28, 0.40, 0.38))
        for (a, b, z) in [(1.4, 4.5, 11.1), (2.2, 3.7, 11.7)] { wall(F, a, b, z - 0.7, z, [], .red, t); box(F, a - 0.08, b + 0.08, z, z + 0.12, -0.14, 0.1, .wash, st) }
        pipe(F, 3.75, 0, 10.2, 0.1, V(0.30, 0.34, 0.33))
        patch(F, 3.5, 5.0, 0.7, 1.0, 1, V(0.62, 0.5, 0.46))
        mark()
    }

    /// 正在修：砌块露着，搭着架子和绿网，一盏工作灯。
    private func scaffold() {
        let (F, q) = front(7), t = q.tint
        var hs: [Hole] = []
        for f in 0..<4 { for u in [0.7, 2.7, 4.6] { hs.append(Hole(u, Double(f) * 3.1 + (f > 0 ? 0.95 : 0.1), 1.25, f > 0 ? 1.55 : 2.3, 0.3)) } }
        wall(F, 0, F.w, 0, q.height, hs, q.wall, t)
        for h in hs { sheet(false, F, h.u, h.u + h.w, h.v, h.v + h.h, h.d + 0.5, .solid, .block, SIMD4(0.1, 0.1, 0.5, 0.7), V(0.10, 0.10, 0.10), Self.dark, 0.4) }
        wall(F, 0, 2.3, 12.2, 13.4, [], .block, t); wall(F, 4.4, F.w, 12.2, 12.9, [], .block, t)
        for f in 1...4 { let z = Double(f) * 3.1; box(F, 0, F.w, z - 0.15, z + 0.12, -0.04, 0.02, .plaster, V(0.5, 0.5, 0.48)) }
        let ti = V(0.40, 0.36, 0.29), o = 0.95, board = V(0.62, 0.50, 0.38), net = V(0.6, 0.62, 0.58)
        var u = 0.1
        while u < F.w {
            for d in [-o, -0.12] { box(F, u, u + 0.055, 0, u > 3 ? 13.2 : 14.4, d, d + 0.055, .flat, ti) }
            u += 1.55
        }
        var z = 1.9
        while z < 14 {
            for e in [0.0, 1.0] where z + e < 13.6 { box(F, -0.2, F.w + 0.1, z + e, z + e + 0.045, -o - 0.05, -o, .flat, ti) }
            if z < 12 { box(F, 0, F.w, z - 0.06, z, -o, -0.18, .wood, board) }
            u = 0.1
            while u < F.w { box(F, u + 0.06, u + 0.10, z - 0.1, z - 0.05, -o - 0.1, 0, .flat, ti); u += 1.55 }
            z += 1.95
        }
        // 斜撑
        for (a, b) in [(0.1, 0.0), (3.2, 3.9)] { for k in 0..<8 {
            let x = a + Double(k) * 0.39, y = b + Double(k) * 0.49
            box(F, x, x + 0.39, y, y + 0.06, -o - 0.1, -o - 0.06, .flat, ti)
        } }
        for (a, b, low, high) in [(0.0, 1.65, 7.7, 13.7), (1.65, 3.2, 5.8, 13.4), (3.2, 4.75, 9.7, 12.6), (4.75, F.w, 7.7, 12.6)] {
            var y = low
            while y < high - 0.5 { sheet(true, F, a, b, y, min(high, y + 2), -o - 0.07, .lace, .wire, Self.part(2), net); y += 2 }
        }
        let side = Frame(o: F.o, U: F.D, D: F.U)
        for y in [7.7, 9.7, 11.7] { sheet(true, side, -o, 0, y, y + 2, 0, .lace, .wire, Self.part(2), net) }
        bulb(F, 2.0, 5.2, 0.7, V(1, 0.90, 0.70), 2.6, far: 7.5, r: 0.9, g: 0.8)
        box(F, 3.4, 4.6, 0, 0.5, -0.8, -0.2, .block); box(F, 3.6, 4.4, 0.5, 0.85, -0.75, -0.25, .red)
        mark()
    }

    /// 平房面馆：条纹雨棚，屋顶上搭了一间铁皮屋。
    private func noodles() {
        let (F, q) = front(8), E = F.end, t = q.tint, h = q.height, tin = V(0.40, 0.52, 0.58), side = Hole(0.35, 1.3, 0.55, 0.9, 0.2)
        wall(E, 0, 5, 0, h, [side], q.wall, t)
        win(E, side, Win(lit: 0.9, c: Self.amber, cu: 3, n: 1))
        wall(F, 0, F.w, 0, h, [Hole(0.4, 0.14, 3.5, 2.5, 0.3), Hole(4.35, 0.14, 0.8, 2.2, 0.3)], q.wall, t)
        shop(F, 0.4, 3.5, 2.5, Shop(open: 1, k: 0, c: V(1, 0.74, 0.44), lit: 1.1))
        box(F, 4.35, 5.15, 0.14, 2.34, 0.26, 0.32, .wood, V(0.40, 0.46, 0.44))
        for i in 0..<9 {
            let a = 0.2 + Double(i) * 3.9 / 9, b = 0.2 + Double(i + 1) * 3.9 / 9
            awning(F, a, b, 3.35, 1.2, i % 2 == 1 ? V(0.72, 0.68, 0.60) : V(0.62, 0.22, 0.17), 0.55, .plaster, i % 8 == 0)
        }
        box(F, -0.1, F.w, 4.2, 4.4, -0.22, 5, .block, V(0.46, 0.45, 0.42))
        let P = F.moved(1.0, 4.4, 0.7, w: 3.4, s: 1), wn = [Hole(0.5, 0.8, 1.0, 0.9, 0.1), Hole(2.0, 0.8, 0.9, 0.9, 0.1)]
        wall(P, 0, 3.4, 0, 2.3, wn, .shutter, tin)
        plane(P.o, F.D, 3, Self.up, 2.3, Self.neg(F.U), .shutter, tin)
        win(P, wn[0], Win(lit: 0.8, c: Self.cool, cu: 3)); win(P, wn[1], Win())
        awning(P, -0.2, 3.6, 2.5, 0.45, Self.iron, 0.15)
        box(F, 4.5, 5.3, 4.4, 5.7, 0.3, 1.1, .shutter, V(0.62, 0.64, 0.64))
        sign(F, 0.25, 4.75, 1.45, 0, V(1, 0.34, 0.18), 0)
        // 门口一张矮桌两张凳
        table(F, 1.3, -0.42, 0.62, 0.62, V(0.56, 0.42, 0.32)); table(F, 0.75, -0.55, 0.30, 0.40, V(0.62, 0.26, 0.20)); table(F, 2.2, -0.60, 0.30, 0.40, V(0.62, 0.26, 0.20))
        mark()
    }
    private func table(_ F: Frame, _ u: Double, _ d: Double, _ w: Double, _ z: Double, _ c: V) {
        box(F, u, u + w, z - 0.05, z, d - w, d, .wood, c)
        for a in [0.03, w - 0.07] { for b in [0.03, w - 0.07] { box(F, u + a, u + a + 0.04, 0, z - 0.05, d - b - 0.04, d - b, .flat, V(0.20, 0.13, 0.10)) } }
    }

    /// 装饰艺术的水刷石大楼：竖线条，圆阳台，朝人的山墙褪了色。
    private func deco() {
        let (F, q) = front(9), E = F.end, t = q.tint, ew = [Hole(0.8, 7.4, 0.7, 1.1, 0.22), Hole(0.8, 10.6, 0.7, 1.1, 0.22), Hole(2.4, 9.0, 0.7, 1.1, 0.22)]
        wall(E, 0, 5, 0, q.height, ew, .red, V(0.42, 0.40, 0.40), 1, 1)
        win(E, ew[0], Win()); win(E, ew[1], Win(lit: 0.8, c: Self.warm, cu: 1)); win(E, ew[2], Win())
        patch(E, 1.6, 5.4, 2.0, 2.2, 1, V(0.5, 0.48, 0.45)); patch(E, 0, 12.4, 1.8, 3.6, 3); patch(E, 2.2, 10.5, 1.6, 4, 0)
        var wn: [Hole] = []
        for f in 1...4 { for u in [0.75, 2.6, 4.5] { wn.append(Hole(u, Double(f) * 3.15 + 1.1, u == 2.6 ? 1.1 : 0.95, 1.7, 0.26)) } }
        wall(F, 0, F.w, 0, q.height, wn + [Hole(0.5, 0.14, 2.3, 2.6, 0.3), Hole(3.6, 0.14, 1.7, 2.6, 0.3)], q.wall, t)
        let lit: [Double] = [0, 0.8, 0, 0.7, 0, 0.9, 0, 0.6, 0, 0, 0, 0.5], colors = [Self.cream, Self.warm, Self.cool, Self.rose]
        for (i, h) in wn.enumerated() { win(F, h, Win(lit: lit[i], half: i == 3 ? 2 : 0, c: colors[i % 4], cu: Double(i % 4), t: 0.5, fm: V(0.22, 0.26, 0.26), drip: 0.8)) }
        shop(F, 0.5, 2.3, 2.6, Shop(open: 0.5, k: 1, c: Self.green, rt: V(0.52, 0.48, 0.44)))
        shop(F, 3.6, 1.7, 2.6, Shop(rt: V(0.40, 0.36, 0.36)))
        for u in [0.2, 1.95, 2.2, 3.95, 4.15, 5.7] { box(F, u, u + 0.16, 3.6, 17.0, -0.20, 0.02, .wash, t) }
        for (a, b, z) in [(1.8, 4.3, 17.4), (2.4, 3.7, 18.4)] { wall(F, a, b, z - 1.25, z, [], .wash, t) }
        // 圆阳台：九折
        let skin = [Self.uv(.wash, 0, 0), Self.uv(.wash, 0.4, 0), Self.uv(.wash, 0.2, 0.4), Self.uv(.wash, 0.2, 0.4)]
        for z in [7.2, 10.35] {
            let c = F.at(3.15, z - 0.16)
            func rim(_ k: Int) -> V { let a = Double.pi * Double(k) / 9; return F.at(3.15 - cos(a) * 0.95, z - 0.16, -sin(a) * 0.85) }
            for k in 0..<9 {
                let p = rim(k), e = rim(k + 1), dx = e.x - p.x, dy = e.y - p.y, l = (dx * dx + dy * dy).squareRoot(), A = V(dx / l, dy / l, 0)
                plane(p, A, l, Self.up, 0.75, F.s > 0 ? V(-A.y, A.x, 0) : V(A.y, -A.x, 0), .wash, t)
                quad(false, [p, e, c, c], V(0, 0, -1), skin, .solid, t, Self.dark, 0.7)
            }
        }
        box(F, 0.1, F.w, 3.35, 3.55, -0.75, 0.02, .wash, t)
        lightbox(F, 4.6, 4.1, 0.62, 3, V(0.80, 0.94, 0.92), 0.72)
        mark()
    }

    /// 贴小瓷砖的楼：防盗窗、空调、蓝玻璃。
    private func tiles() {
        let (F, q) = front(10), t = q.tint
        wall(F.end, 0, 5, 0, q.height, [], q.wall, t)
        var wn: [Hole] = []
        for f in 1...4 { for u in [0.6, 3.4] { wn.append(Hole(u, Double(f) * 2.75 + 0.95, 1.7, 1.35, 0.14)) } }
        wall(F, 0, F.w, 0, q.height, wn + [Hole(0.4, 0.14, 2.4, 2.5, 0.3), Hole(3.3, 0.14, 2.3, 2.5, 0.3)], q.wall, t)
        let lit: [Double] = [0, 0.75, 0.9, 0, 0, 0.65, 0.55, 0], colors = [Self.cool, Self.green, Self.amber, Self.warm]
        for (i, h) in wn.enumerated() { win(F, h, Win(lit: lit[i], half: i == 5 ? 1 : 0, c: colors[i % 4], cu: Double((i + 2) % 4), fm: V(0.56, 0.58, 0.58), drip: 1.1, cage: i % 3 != 2)) }
        for (u, v) in [(2.4, 5.0), (2.45, 7.9), (5.1, 6.2), (2.4, 10.4)] { cooler(F, u, v) }
        shop(F, 0.4, 2.4, 2.5, Shop(rt: V(0.46, 0.52, 0.54)))
        shop(F, 3.3, 2.3, 2.5, Shop(open: 1, k: 3, c: Self.cool, bars: [0.5]))
        awning(F, 3.1, 5.8, 3.3, 0.8, V(0.36, 0.44, 0.56), 0.3)
        pipe(F, 3.05, 0, 13.6, 0.1, V(0.62, 0.62, 0.58))
        wall(F, 3.2, 6, 13.6, 14.7, [], .tile, t)
        laundry(F, 4.0, 10.9, 1.3)
        mark()
    }

    /// 矮院子：抹灰墙，外头一条楼梯，门口一盏灯。灯杆也在这里，手臂伸到阿蓬头顶。
    private func stairs() {
        let (F, q) = front(11), t = q.tint, hs = [Hole(1.2, 0.14, 1.1, 2.2, 0.3), Hole(6.2, 3.7, 1.0, 2.0, 0.3), Hole(2.2, 4.0, 1.2, 1.2, 0.2), Hole(8, 3.9, 1.2, 1.3, 0.2)], stone = V(0.5, 0.5, 0.47)
        wall(F, 0, F.w, 0, q.height, hs, q.wall, t)
        box(F, 1.2, 2.3, 0.14, 2.34, 0.26, 0.3, .wood, V(0.5, 0.24, 0.18)); box(F, 6.2, 7.2, 3.7, 5.7, 0.26, 0.3, .wood, V(0.34, 0.4, 0.38))
        win(F, hs[2], Win(lit: 0.8, c: Self.amber)); win(F, hs[3], Win())
        for k in 0..<14 { let u = 2.8 + Double(k) * 0.25, z = Double(k) * 0.26; box(F, u, u + 0.25, z, z + 0.24, -0.9, 0, .block, stone) }
        box(F, 6.3, 7.6, 3.45, 3.65, -0.9, 0, .block, stone)
        rail(F, 6.3, 7.6, 3.65, 0.9)
        awning(F, -0.1, F.w, 7.1, 0.7, V(0.6, 0.6, 0.6), 0.4, .roof)
        bulb(F, 2.55, 2.9, 0.5, Self.amber, 3, far: 8, r: 0.8, isDry: true)
        mark()
        let P = Frame(o: V(2.95, 6.9, 0), U: V(0, 1, 0), D: V(1, 0, 0))
        box(P, 0, 0.1, 0, 6.9, -0.05, 0.05, .flat, Self.iron)
        box(P, 0, 0.08, 6.78, 6.86, -3.05, 0.05, .flat, Self.iron)
        box(P, -0.12, 0.2, 6.6, 6.78, -3.33, -2.81, .flat, Self.iron)
        mark()
    }

    /// 拉过街的电线：垂下来一段一段接，两头钉在墙上。
    private func wires() {
        let lines: [(from: V, to: V, dip: Double)] = [
            (V(-3.3, -28.6, 6.5), V(3.2, -27.4, 8.3), 0.5), (V(-3.0, -24.2, 6.3), V(2.3, -20.6, 4.9), 0.45), (V(-2.2, -21.0, 9.6), V(3, -19.6, 7.0), 0.6), (V(-2.2, -21.4, 8.2), V(2.7, -16.0, 9.3), 0.5),
            (V(-2.5, -15, 7.2), V(2.5, -12.6, 8.6), 0.5), (V(-2.9, -9.8, 5.6), V(2.3, -10.6, 7.0), 0.35), (V(-2.9, -9.2, 5.4), V(2.3, -7.6, 9.0), 0.5),
        ]
        let skin = Self.uv(.shutter, 0.5, 0.02)
        for l in lines {
            func hang(_ k: Int) -> V {
                let q = Double(k) / 14, p = Self.add(Self.mul(l.from, 1 - q), l.to, q)
                return V(p.x, p.y, p.z - l.dip * 4 * q * (1 - q))
            }
            for k in 0..<14 {
                let a = hang(k), b = hang(k + 1)
                quad(false, [a, b, Self.add(b, Self.up, 0.022), Self.add(a, Self.up, 0.022)], V(0, -1, 0), [skin, skin, skin, skin], .solid, V(0.1, 0.1, 0.1), Self.dark, 0.5)
            }
        }
        mark()
    }

    // MARK: 街尽头

    /// 横在路上的一栋，照立着的样子盖，掀起来的角度由着色器转。
    private func endHouse(_ e: SREntranceCyberPath.EndHouse) {
        let f = e.turn, w = e.width, H = e.height, F = Frame(o: V(-w / 2, 0, 0), U: V(1, 0, 0), D: V(0, 1, 0), w: w, s: 1)
        let m = [Material.tile, .red, .wash][f], t = [V(0.44, 0.48, 0.50), V(0.50, 0.43, 0.41), V(0.46, 0.44, 0.40)][f]
        let floors = Int((H - 3.4) / 3), n = [2, 4, 5][f], g = w / Double(n), chance: Double = [0.34, 0.46, 0.36][f], colors = [Self.warm, Self.amber, Self.cream, Self.cool, Self.green]
        var hs: [Hole] = [], looks: [Win] = []
        for k in 0..<floors { for i in 0..<n {
            let x = Double(i) * g, z = Double(k) * 3
            switch f {
            case 1: hs.append(Hole(x + 0.35, 3.8 + z, g - 0.7, 1.7, 0.25))
            case 2: hs.append(Hole(x + 0.28, 3.7 + z, g - 0.56, 1.3, 0.25))
            default: hs.append(Hole(x + 0.4, 3.5 + z, g - 0.8, 2.2, 0.25))
            }
            // 随机数取的先后和网页一样
            let lit = random.next() < chance ? random.next(0.5, 1) : 0
            var half = 0
            if random.next() < 0.25 { half = random.next() < 0.5 ? 2 : 1 }
            let c = colors[Int(random.next(0, 5))], cu = random.next(0, 4)
            looks.append(Win(lit: lit, half: half, c: c, cu: cu, bare: true, drip: 0))
        } }
        wall(F, 0, w, 0, H, hs, m, t)
        for (i, h) in hs.enumerated() { win(F, h, looks[i]) }
        plane(V(e.x < 0 ? w / 2 : -w / 2, 0, 0), V(0, 1, 0), 3, Self.up, H, V(e.x < 0 ? 1 : -1, 0, 0), m, t)
        if f == 1 {
            for k in Swift.stride(from: 0, to: floors, by: 2) { let z = 3.6 + Double(k) * 3; slab(F, 0.2, 3.0, z, 0.8, .block, t); rail(F, 0.2, 3.0, z, 0.8) }
            box(F, 3.6, 5.2, H, H + 1.6, 0.5, 2, .wood, V(0.4, 0.36, 0.32))
            for u in [3.7, 5.0] { box(F, u, u + 0.1, H - 0.1, H + 0.5, 0.4, 0.5, .flat, Self.iron) }
        } else if f == 2 {
            for i in 0...n { let x = Double(i) * g; box(F, min(w - 0.24, max(0, x - 0.12)), min(w, max(0.24, x + 0.12)), 3.2, H + 0.5, -0.25, 0, m, t) }
            wall(F, 1.4, 5.4, H, H + 1.8, [], m, t); wall(F, 2.6, 4.2, H + 1.8, H + 3.2, [], m, t)
        } else {
            box(F, 0.9, 1.8, H, H + 2.4, 0.6, 1.5, m, t); box(F, 1.3, 1.4, H + 2.4, H + 6, 1, 1.1, .flat, Self.iron)
        }
        box(F, -0.15, w + 0.15, H - 0.4, H, -0.2, 0.2, m, t)
        mark()
    }
}
